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

  bool isListening(Object owner) => activeOwner == owner && _stt.isListening;

  Future<bool> _ensure() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(onStatus: (s) {
        if (s == 'done' || s == 'notListening') {
          activeOwner = null;
          notifyListeners();
        }
      }, onError: (e) {
        lastError = e.errorMsg;
        activeOwner = null;
        notifyListeners();
      });
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  Future<String?> toggle(Object owner, void Function(String text, bool isFinal) onText) async {
    if (activeOwner == owner) {
      await _stt.stop();
      activeOwner = null;
      notifyListeners();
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
        locale = locales.firstWhere((l) => l.localeId.startsWith('ar'), orElse: () => locales.first).localeId;
      }
    } catch (_) {}
    await _stt.listen(
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(localeId: locale, partialResults: true, cancelOnError: true, listenMode: ListenMode.dictation, pauseFor: const Duration(seconds: 4), listenFor: const Duration(minutes: 2)),
    );
    return null;
  }
}
