import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import 'ui.dart';

const kRailItems = [('home', 'الرئيسية'), ('users', 'العملاء'), ('folder', 'الملفات'), ('cal', 'المواعيد'), ('grid', 'الخيارات')];

/// الكمبيوتر: شريط التنقل رأسياً يمين الشاشة، والقسم المختار بلون فاتح.
class SideRail extends StatelessWidget {
  const SideRail({super.key, required this.selected, required this.onTap});
  final int selected;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    const light = Color(0xFFF6EFE0);
    return Container(
      width: 100,
      color: p.ch,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 9),
      child: SingleChildScrollView(
        child: Column(
          children: [
            for (var i = 0; i < kRailItems.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  selected: i == selected,
                  button: true,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: Key('rail-$i'),
                      mouseCursor: WidgetStateMouseCursor.clickable,
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        height: 76,
                        width: 82,
                        decoration: BoxDecoration(
                          color: i == selected ? light : light.withValues(alpha: 0),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: i == selected ? p.gold : Colors.transparent, width: 1.5),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppIcon(kRailItems[i].$1, color: i == selected ? p.ch : p.onch, size: 25),
                            const Gap(6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(kRailItems[i].$2, maxLines: 1, style: txt(FS.cap, i == selected ? p.ch : p.onch, w: i == selected ? FontWeight.w700 : FontWeight.w400)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
