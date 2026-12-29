import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import 'nav.dart';
import 'ui.dart';

/// لوحة المعاينة على اليسار: من داخل القائمة يُفتح العنصر فيها بدل شاشة فوقها.
class PreviewScope extends InheritedWidget {
  const PreviewScope({super.key, required this.open, required super.child});
  final void Function(Widget page) open;

  static PreviewScope? of(BuildContext context) => context.getInheritedWidgetOfExactType<PreviewScope>();

  @override
  bool updateShouldNotify(PreviewScope old) => false;
}

/// يفتح العنصر في المعاينة على الكمبيوتر، وكشاشة عادية على الموبايل أو من داخل المعاينة نفسها.
Future<void> openPreview(BuildContext context, Widget page) async {
  final scope = isDesktop ? PreviewScope.of(context) : null;
  if (scope == null) {
    await push(context, page);
    return;
  }
  scope.open(page);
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
