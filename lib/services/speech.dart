import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// تحويل الكلام لنص ويُكتب كما هو بدون تعديل (قرار 19:18).
class Speech extends ChangeNotifier {
  Speech._();
  static final Speech instance = Speech._();
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  Object? activeOwner;
  String? lastError;

  /// مستوى الصوت أثناء الاستماع من 0 إلى 1، لتتحرك موجة الميكروفون مع الكلام.
  final ValueNotifier<double> level = ValueNotifier(0);
  AudioPlayer? _player;

  /// نغمة قصيرة + اهتزاز خفيف: صاعدة عند الجاهزية للكلام، ونازلة عند التوقف (قرار 2026-12-19 01:22).
  Future<void> _cue(bool on) async {
    try {
      on
          ? await HapticFeedback.mediumImpact()
          : await HapticFeedback.lightImpact();
    } catch (_) {}
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      _player ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await _player!.stop();
      await _player!.play(
        AssetSource(on ? 'sounds/mic_on.wav' : 'sounds/mic_off.wav'),
        volume: 0.9,
      );
    } catch (_) {}
  }

  void _ended() {
    if (activeOwner == null) return;
    activeOwner = null;
    level.value = 0;
    _cue(false);
    notifyListeners();
  }

  bool isListening(Object owner) => activeOwner == owner && _stt.isListening;

  Future<bool> _ensure() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onStatus: (s) {
          if (s == 'done' || s == 'notListening') _ended();
        },
        onError: (e) {
          lastError = e.errorMsg;
          _ended();
        },
      );
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  Future<String?> toggle(
    Object owner,
    void Function(String text, bool isFinal) onText,
  ) async {
    if (activeOwner == owner) {
      await _stt.stop();
      _ended();
      return null;
    }
    if (!await _ensure()) return 'الإدخال بالصوت غير متاح على هذا الجهاز';
    if (activeOwner != null) await _stt.stop();
    activeOwner = owner;
    notifyListeners();
    String locale = 'ar_EG';
    try {
      final locales = await _stt.locales();
      if (!locales.any((l) => l.localeId == 'ar_EG')) {
        locale = locales
            .firstWhere(
              (l) => l.localeId.startsWith('ar'),
              orElse: () => locales.first,
            )
            .localeId;
      }
    } catch (_) {}
    // النغمة أولاً ثم الاستماع، حتى لا يلتقطها الميكروفون.
    await _cue(true);
    await Future<void>.delayed(const Duration(milliseconds: 230));
    if (activeOwner != owner) return null;
    await _stt.listen(
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
      onSoundLevelChange: (db) => level.value = ((db + 2) / 12).clamp(0.0, 1.0),
      listenOptions: SpeechListenOptions(
        localeId: locale,
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(minutes: 2),
      ),
    );
    return null;
  }
}
