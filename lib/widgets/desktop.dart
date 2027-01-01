import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import 'nav.dart';
import 'ui.dart';

/// لوحة المعاينة على اليسار: من داخل القائمة يُفتح العنصر فيها بدل شاشة فوقها.
class PreviewScope extends InheritedWidget {
  const PreviewScope({super.key, required this.open, required this.selected, required super.child});
  final void Function(Widget page, String? id) open;

  /// العنصر المعروض الآن في المعاينة، ليظهر مظللاً في القائمة.
  final ValueNotifier<String?> selected;

  static PreviewScope? of(BuildContext context) => context.getInheritedWidgetOfExactType<PreviewScope>();

  @override
  bool updateShouldNotify(PreviewScope old) => false;
}

/// يفتح العنصر في المعاينة على الكمبيوتر، وكشاشة عادية على الموبايل أو من داخل المعاينة نفسها.
Future<void> openPreview(BuildContext context, Widget page, {String? id}) async {
  final scope = isDesktop ? PreviewScope.of(context) : null;
  if (scope == null) {
    await push(context, page);
    return;
  }
  scope.open(page, id);
}

/// تظليل العنصر المعروض في المعاينة.
class PreviewMark extends StatefulWidget {
  const PreviewMark({super.key, required this.id, required this.child, this.radius = 16});
  final String id;
  final Widget child;
  final double radius;

  /// وقت آخر فتح للمعاينة: القائمة تضيق، فيُمرَّر العنصر المختار ليبقى ظاهراً.
  static DateTime openedAt = DateTime(0);

  @override
  State<PreviewMark> createState() => _PreviewMarkState();
}

class _PreviewMarkState extends State<PreviewMark> {
  ValueNotifier<String?>? _sel;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sel = isDesktop ? PreviewScope.of(context)?.selected : null;
    if (sel == _sel) return;
    _sel?.removeListener(_changed);
    _sel = sel?..addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sel?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    _timer?.cancel();
    if (_sel?.value != widget.id || DateTime.now().difference(PreviewMark.openedAt) > const Duration(seconds: 1)) return;
    _timer = Timer(const Duration(milliseconds: 460), () async {
      for (final policy in [ScrollPositionAlignmentPolicy.keepVisibleAtEnd, ScrollPositionAlignmentPolicy.keepVisibleAtStart]) {
        if (!mounted) return;
        await Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 200), alignmentPolicy: policy);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sel = _sel;
    if (sel == null) return widget.child;
    final p = AppPalette.of(context);
    return ValueListenableBuilder<String?>(
      valueListenable: sel,
      child: widget.child,
      builder: (_, v, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: v == widget.id
            ? BoxDecoration(
                color: p.gold.withValues(alpha: 0.12),
                border: Border.all(color: p.gold, width: 2),
                borderRadius: BorderRadius.circular(widget.radius),
              )
            : const BoxDecoration(),
        child: child,
      ),
    );
  }
}

/// المعاينة قبل اختيار أي عنصر.
class PreviewPlaceholder extends StatelessWidget {
  const PreviewPlaceholder({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ColoredBox(
      color: p.bg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon('eye', color: p.mut, size: 44),
            const Gap(10),
            Text('المعاينة', style: head(FS.h2, p.ink)),
            const Gap(4),
            Text('اختر عنصراً من القائمة ليظهر هنا', style: txt(FS.meta, p.mut)),
          ],
        ),
      ),
    );
  }
}

/// محتوى بعرض محدود في المنتصف على الكمبيوتر (بلا تمديد).
Widget desktopCenter(Widget child, {double width = 760}) =>
    !isDesktop ? child : Center(child: SizedBox(width: width, child: child));

/// قائمة تتحرك بعجلة الماوس، وCtrl + العجلة تكبير وتصغير. بديل InteractiveViewer على الكمبيوتر.
class WheelZoomList extends StatefulWidget {
  const WheelZoomList({
    super.key,
    this.listKey,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.padding = const EdgeInsets.all(10),
    this.onZoom,
  });
  final Key? listKey;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController? controller;
  final EdgeInsets padding;
  final ValueChanged<double>? onZoom;
  @override
  State<WheelZoomList> createState() => _WheelZoomListState();
}

class _WheelZoomListState extends State<WheelZoomList> {
  double _zoom = 1;
  final _side = ScrollController();

  @override
  void dispose() {
    _side.dispose();
    super.dispose();
  }

  void _signal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !HardwareKeyboard.instance.isControlPressed) return;
    // التسجيل من داخل القائمة يسبق تسجيلها هي، فلا تتحرك أثناء التكبير.
    GestureBinding.instance.pointerSignalResolver.register(e, (e) {
      final d = (e as PointerScrollEvent).scrollDelta.dy;
      if (d == 0) return;
      setState(() => _zoom = (_zoom * (d < 0 ? 1.15 : 1 / 1.15)).clamp(0.5, 4.0));
      widget.onZoom?.call(_zoom);
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth * _zoom;
      return Scrollbar(
        controller: _side,
        child: SingleChildScrollView(
          controller: _side,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: w < c.maxWidth ? c.maxWidth : w,
            height: c.maxHeight,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: w,
                child: ListView.builder(
                  key: widget.listKey,
                  controller: widget.controller,
                  padding: widget.padding,
                  itemCount: widget.itemCount,
                  itemBuilder: (context, i) => Listener(onPointerSignal: _signal, child: widget.itemBuilder(context, i)),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// «إغلاق المعاينة»: يغلق المعاينة وحدها من زر في رأسها.
class PaneClose extends InheritedWidget {
  const PaneClose({super.key, required this.close, required super.child});
  final VoidCallback close;
  static PaneClose? of(BuildContext context) => context.getInheritedWidgetOfExactType<PaneClose>();
  @override
  bool updateShouldNotify(PaneClose old) => false;
}

/// أقل عرض للمعاينة وللقائمة عند سحب الفاصل. 1.62: القائمة تسع اسم الممول وشارة قانون 6 على سطر واحد.
const double kPaneMin = 400, kListMin = 545;

/// عرض المعاينة من نسبتها، بحد أدنى لكل جانب.
double paneWidthFor(double total, double ratio) {
  final most = total - kListMin;
  if (most <= kPaneMin) return most < 0 ? 0 : most;
  return (total * ratio).clamp(kPaneMin, most);
}

/// الفاصل بين السجل والمعاينة: يُسحب يميناً ويساراً، ونقرتان ترجعان المقاس الأصلي.
class PaneSplitter extends StatefulWidget {
  const PaneSplitter({super.key, required this.onDrag, required this.onEnd, required this.onReset});

  /// موجب = المعاينة (يساراً) أعرض.
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd, onReset;
  @override
  State<PaneSplitter> createState() => _PaneSplitterState();
}

class _PaneSplitterState extends State<PaneSplitter> {
  bool _over = false, _drag = false;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final on = _over || _drag;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: GestureDetector(
        key: const Key('pane-splitter'),
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (_) => setState(() => _drag = true),
        onHorizontalDragUpdate: (d) => widget.onDrag(d.delta.dx),
        onHorizontalDragEnd: (_) {
          setState(() => _drag = false);
          widget.onEnd();
        },
        onDoubleTap: widget.onReset,
        child: Container(
          width: snapPx(10, MediaQuery.devicePixelRatioOf(context)),
          height: double.infinity,
          // 1.59: بلون الإطار، فتبدو القائمة والمعاينة صفحتين داخل إطار واحد.
          color: p.ch,
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (on) Container(width: 3, color: p.gold),
              Container(width: 6, height: 46, decoration: BoxDecoration(color: on ? p.gold : Colors.white.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(3))),
            ],
          ),
        ),
      ),
    );
  }
}
