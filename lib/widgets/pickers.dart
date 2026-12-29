import 'law6_badge.dart';
import '../core/platform.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'ui.dart';
import 'nav.dart';

/// اختيار ملف من القائمة مع بحث (لتصوير مستند أو تسجيل نموذج من الرئيسية).
Future<OfficeFile?> chooseFile(
  BuildContext context, {
  bool taxOnly = false,
  String title = 'اختر الملف',
}) {
  final p = AppPalette.of(context);
  final s = context.read<AppState>();
  final q = TextEditingController();
  final Widget Function(BuildContext) body = (c) => StatefulBuilder(
      builder: (c, set) {
        final text = q.text.trim();
        final list = s.visibleFiles
            .where(
              (f) =>
                  (!taxOnly || f.isTax) &&
                  !f.closed &&
                  (text.isEmpty ||
                      f.title.contains(text) ||
                      f.code == int.tryParse(text) ||
                      s.clientNames(f).contains(text)),
            )
            .toList();
        return SizedBox(
          height: MediaQuery.sizeOf(c).height * 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Gap(10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9C9C4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Text(title, style: head(FS.h2, p.ink)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppField(
                  label: 'بحث',
                  controller: q,
                  icon: 'search',
                  placeholder: 'اسم العميل أو رقم الملف',
                  mic: false,
                  onChanged: (_) => set(() {}),
                ),
              ),
              const Gap(8),
              Expanded(
                child: list.isEmpty
                    ? const EmptyState(text: 'لا توجد ملفات مطابقة')
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Gap(8),
                        itemBuilder: (_, i) {
                          final f = list[i];
                          return AppCard(
                            onTap: () => popSelf(c, f),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: p.ch,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${f.codeLabel}',
                                    style: txt(
                                      FS.data,
                                      p.gold,
                                      w: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Gap(12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // الشارة جنب اسم الممول في سطر واحد، وتنزل تحته لو الاسم طويل.
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(f.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                                          Law6Badge(f.id),
                                        ],
                                      ),
                                      Text(
                                        f.isTax
                                            ? f.typeNames.join(' · ')
                                            : 'قانوني · ${f.legalType}',
                                        style: txt(FS.meta, p.mut),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  if (isDesktop) return desktopDialog<OfficeFile>(context, bg: p.bg, builder: body);
  return showModalBottomSheet<OfficeFile>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: body,
  );
}
