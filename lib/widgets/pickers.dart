import 'law6_badge.dart';
import '../core/platform.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/search.dart';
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

/// 1.59: اختيار مأمورية من الدليل: [first] مأموريات الملف أولاً، ثم الباقي حسب نوعه، ببحث، أو كتابة اسم آخر.
Future<String?> pickTaxOffice(BuildContext context, {List<String> first = const [], String selected = ''}) async {
  final s = context.read<AppState>();
  final p = AppPalette.of(context);
  final q = TextEditingController();
  Widget body(BuildContext c) => SizedBox(
    height: MediaQuery.sizeOf(c).height * (isDesktop ? 0.7 : 0.8),
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: StatefulBuilder(
        builder: (c, set) {
          final t = q.text.trim();
          final mine = [for (final o in first) if (t.isEmpty || textMatches(o, t)) o];
          Widget row(String name, {String sub = ''}) => InkWell(
            key: Key('office-opt-$name'),
            mouseCursor: WidgetStateMouseCursor.clickable,
            onTap: () => popSelf(c, name),
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              color: name == selected ? p.golds : null,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HText(name, t, style: txt(FS.data, p.ink, w: name == selected ? FontWeight.w600 : FontWeight.w400)),
                        if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.cap, p.mut)),
                      ],
                    ),
                  ),
                  if (name == selected) AppIcon('check', color: p.goldt, size: 16, weight: 2.4),
                ],
              ),
            ),
          );
          Widget title(String t) => Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 2),
            child: Text(t, style: txt(FS.cap, p.mut, w: FontWeight.w700)),
          );
          final groups = [
            for (final k in TaxOfficeKind.values)
              (taxOfficeKindLabel[k]!, [
                for (final o in s.taxOffices)
                  if (o.kind == k && !first.contains(o.name) && (t.isEmpty || textMatches(o.name, t) || textMatches(o.region, t))) o,
              ]..sort((a, b) => a.sortKey.compareTo(b.sortKey))),
          ];
          final none = mine.isEmpty && groups.every((g) => g.$2.isEmpty);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Text('المأمورية', style: head(FS.h2, p.ink)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: AppField(
                  key: const Key('office-search'),
                  label: 'بحث بالاسم أو المنطقة',
                  controller: q,
                  icon: 'search',
                  compact: true,
                  mic: false,
                  onChanged: (_) => set(() {}),
                ),
              ),
              const Gap(4),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 12),
                  children: [
                    if (mine.isNotEmpty) ...[title('مأمورية الملف'), for (final o in mine) row(o)],
                    for (final (g, list) in groups)
                      if (list.isNotEmpty) ...[title(g), for (final o in list) row(o.name, sub: o.region)],
                    if (none) Padding(padding: const EdgeInsets.all(18), child: Text('لا توجد مأمورية بهذا الاسم في الدليل', style: txt(FS.body, p.mut))),
                  ],
                ),
              ),
              Divider(color: p.line, height: 1),
              InkWell(
                key: const Key('office-other'),
                mouseCursor: WidgetStateMouseCursor.clickable,
                onTap: () async {
                  final t = await askText(c, title: 'مأمورية أخرى', label: 'اسم المأمورية', initial: q.text.trim());
                  if (t != null && t.trim().isNotEmpty && c.mounted) popSelf(c, t.trim());
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  child: Row(
                    children: [
                      AppIcon('edit', color: p.goldt, size: 18),
                      const Gap(8),
                      Text('كتابة مأمورية أخرى', style: txt(FS.data, p.goldt, w: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  if (isDesktop) return desktopDialog<String>(context, bg: p.surf, builder: body);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.surf,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: body,
  );
}
