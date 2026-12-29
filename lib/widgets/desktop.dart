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
class PreviewMark extends StatelessWidget {
  const PreviewMark({super.key, required this.id, required this.child, this.radius = 16});
  final String id;
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final scope = isDesktop ? PreviewScope.of(context) : null;
    if (scope == null) return child;
    final p = AppPalette.of(context);
    return ValueListenableBuilder<String?>(
      valueListenable: scope.selected,
      child: child,
      builder: (_, sel, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: sel == id
            ? BoxDecoration(
                color: p.gold.withValues(alpha: 0.12),
                border: Border.all(color: p.gold, width: 2),
                borderRadius: BorderRadius.circular(radius),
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
