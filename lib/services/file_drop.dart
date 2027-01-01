import 'dart:io';

import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';

import '../state/app_state.dart' show PickedDoc, mimeOfName;
import '../widgets/ui.dart';

/// 1.59 الكمبيوتر: سحب الملفات من ويندوز وإفلاتها في مكان يقبلها (windows/runner/drop_target.cpp).
const fileDropChannel = MethodChannel('alsayeh/drop');

final _over = ValueNotifier<_RenderDrop?>(null);
bool _listening = false;

void _listen() {
  if (_listening) return;
  _listening = true;
  fileDropChannel.setMethodCallHandler((call) async {
    final a = Map<String, dynamic>.from(call.arguments as Map? ?? const {});
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final at = Offset((a['x'] as num? ?? 0).toDouble(), (a['y'] as num? ?? 0).toDouble()) / view.devicePixelRatio;
    final zone = call.method == 'leave' ? null : _zoneAt(at, view.viewId);
    if (call.method == 'drop') {
      _over.value = null;
      if (zone != null) zone.onDrop([for (final x in (a['files'] as List? ?? const [])) '$x']);
      return;
    }
    if (_over.value != zone || call.method == 'over') {
      _over.value = zone;
      fileDropChannel.invokeMethod<void>('accept', zone != null).catchError((_) {});
    }
  });
}

/// المكان الظاهر فعلاً تحت المؤشر: شاشة مغطاة بنافذة أو تبويب آخر لا تستقبل.
_RenderDrop? _zoneAt(Offset at, int viewId) {
  final r = HitTestResult();
  WidgetsBinding.instance.hitTestInView(r, at, viewId);
  for (final e in r.path) {
    if (e.target case final _RenderDrop d) return d;
  }
  return null;
}

/// المقبول: PDF وWord والصور، بنفس حدود الإضافة العادية.
const _images = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'};

/// يقرأ الملفات المُفلتة. يرجع المقبول، وسبب رفض غيره.
Future<(List<PickedDoc>, List<String>)> readDropped(List<String> paths) async {
  final ok = <PickedDoc>[], no = <String>[];
  for (final path in paths) {
    final name = path.split(RegExp(r'[\\/]')).last;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    try {
      if (await FileSystemEntity.isDirectory(path)) {
        no.add('«$name» مجلد: افتحه واسحب الملفات نفسها');
      } else if (_images.contains(ext)) {
        ok.add(PickedDoc(name, await File(path).readAsBytes(), 'image'));
      } else if (const {'pdf', 'doc', 'docx'}.contains(ext)) {
        ok.add(PickedDoc(name, await File(path).readAsBytes(), mimeOfName(name)));
      } else {
        no.add('«$name» نوعه غير مدعوم. المقبول: PDF وWord والصور');
      }
    } catch (_) {
      no.add('«$name» تعذّرت قراءته، أغلقه لو كان مفتوحاً ثم أعد السحب');
    }
  }
  return (ok, no);
}

/// مكان يستقبل الملفات: يظهر إطار ذهبي وعبارة [label] عند السحب فوقه.
class DropZone extends StatefulWidget {
  const DropZone({super.key, required this.label, required this.enabled, required this.onDocs, required this.child});
  final String label;
  final bool enabled;
  final Future<void> Function(List<PickedDoc> docs) onDocs;
  final Widget child;
  @override
  State<DropZone> createState() => _DropZoneState();
}

class _DropZoneState extends State<DropZone> {
  final _key = GlobalKey();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (isDesktop) _listen();
  }

  Future<void> _drop(List<String> paths) async {
    if (_busy || paths.isEmpty) return;
    _busy = true;
    try {
      final (ok, no) = await readDropped(paths);
      if (!mounted) return;
      if (no.isNotEmpty) toast(context, no.length == 1 ? no.first : '${no.take(3).join('\n')}${no.length > 3 ? '\nو${no.length - 3} غيرها' : ''}');
      if (ok.isNotEmpty) await widget.onDocs(ok);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktop || !widget.enabled) return widget.child;
    final p = AppPalette.of(context);
    return _DropBox(
      key: _key,
      onDrop: _drop,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          ValueListenableBuilder<_RenderDrop?>(
            valueListenable: _over,
            builder: (context, zone, _) {
              if (zone == null || zone != _key.currentContext?.findRenderObject()) return const SizedBox();
              return IgnorePointer(
                child: Container(
                  key: const Key('drop-frame'),
                  margin: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.bg.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: p.gold, width: 3),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon('download', color: p.goldt, size: 46),
                      const Gap(12),
                      Text(widget.label, textAlign: TextAlign.center, style: head(FS.h2 + 2, p.ink)),
                      const Gap(4),
                      Text('PDF أو Word أو صور، ملف أو أكثر', style: txt(FS.meta, p.mut)),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DropBox extends SingleChildRenderObjectWidget {
  const _DropBox({super.key, required this.onDrop, required super.child});
  final void Function(List<String> paths) onDrop;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDrop(onDrop);
  @override
  void updateRenderObject(BuildContext context, _RenderDrop r) => r.onDrop = onDrop;
}

class _RenderDrop extends RenderProxyBoxWithHitTestBehavior {
  _RenderDrop(this.onDrop) : super(behavior: HitTestBehavior.translucent);
  void Function(List<String> paths) onDrop;
}
