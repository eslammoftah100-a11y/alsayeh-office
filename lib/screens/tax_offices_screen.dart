import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/platform.dart';
import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/tax_offices.dart';
import '../logic/dates.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll;

/// «دليل المأموريات الضريبية بالإسكندرية» (قرار 2026-12-19 00:44): نفس بيانات دليل مصلحة الضرائب
/// (المأمورية، المنطقة الضريبية، العنوان، الموقع) بتصميم التطبيق، مع بحث وتصفية وتصدير Excel وPDF.
/// متاح لكل الأعضاء، والتعديل والإضافة للمالك ومدير المكتب.
class TaxOfficesScreen extends StatefulWidget {
  const TaxOfficesScreen({super.key});
  @override
  State<TaxOfficesScreen> createState() => _TaxOfficesScreenState();
}

const _filters = ['الكل', 'دخل', 'قيمة مضافة', 'مدمجة'];

class _TaxOfficesScreenState extends State<TaxOfficesScreen> {
  final _q = TextEditingController();
  String _filter = 'الكل';

  List<TaxOffice> _listFor(AppState s, String filter) {
    final q = _q.text.trim();
    return s.taxOffices.where((o) {
      if (filter != 'الكل' && taxOfficeKindLabel[o.kind] != filter)
        return false;
      if (q.isEmpty) return true;
      return o.name.contains(q) ||
          o.address.contains(q) ||
          o.region.contains(q);
    }).toList()..sort((a, b) {
      final c = a.sortKey.compareTo(b.sortKey);
      return c != 0 ? c : a.kind.index.compareTo(b.kind.index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('offices.view'))
      return const NoAccessScreen(title: 'دليل المأموريات');
    final q = _q.text.trim();
    final list = _listFor(s, _filter);
    return SearchScope(query: q, section: 'offices', child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'دليل المأموريات',
            sub: 'الإسكندرية · ${officesCount(list.length)}',
            right: [
              if (s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير الدليل',
                  onTap: () =>
                      showExportSheet(context, taxOfficesReport(list, _filter)),
                ),
              if (isDesktop && s.can('offices.add')) AddWord('إضافة مأمورية', key: const Key('add-office'), onTap: () => editTaxOffice(context)),
            ],
            extra: HeaderSearch(
              section: 'offices',
              height: isDesktop ? 36 : 46,
              controller: _q,
              hint: 'اسم المأمورية أو العنوان أو المنطقة',
              active: q.isNotEmpty,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: FilterChips(
              options: _filters,
              selected: _filter,
              onHeader: false,
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: _filters,
              selected: _filter,
              onChanged: (v) => setState(() => _filter = v),
              builder: (context, tab) {
                final list = _listFor(s, tab);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  children: [
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا توجد مأموريات مطابقة',
                        icon: 'map',
                      ),
                    for (final o in list) ...[
                      OfficeCard(
                        office: o,
                        onEdit: s.canAny(['offices.edit', 'offices.delete'])
                            ? () => editTaxOffice(context, o)
                            : null,
                      ),
                      const Gap(10),
                    ],
                    const Gap(4),
                    Text(
                      'المصدر: $kOfficesSource. يُستحسن التأكد من العنوان قبل الذهاب، فالمصلحة تنقل المقرات تباعاً.',
                      style: txt(FS.cap, p.mut, height: 1.6),
                    ),
                  ],
                );
              },
            ),
          ),
          if (!isDesktop && s.can('offices.add'))
            BottomActions(
              children: [
                PBtn(
                  'إضافة مأمورية',
                  icon: 'plus',
                  onTap: () => editTaxOffice(context),
                ),
              ],
            ),
        ],
      ),
    ));
  }
}

class OfficeCard extends StatelessWidget {
  const OfficeCard({super.key, required this.office, this.onEdit});
  final TaxOffice office;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final o = office;
    final kindColor = switch (o.kind) {
      TaxOfficeKind.income => p.ch,
      TaxOfficeKind.vat => p.goldt,
      TaxOfficeKind.combined => p.grn,
    };
    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: kindColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon('map', color: kindColor, size: 19),
              ),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HiText(
                      o.name,
                      style: txt(
                        FS.data,
                        p.ink,
                        w: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const Gap(3),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        Pill(
                          taxOfficeKindLabel[o.kind]!,
                          bg: kindColor.withValues(alpha: 0.12),
                          fg: kindColor,
                        ),
                        if (o.region.isNotEmpty) Pill(o.region),
                        if (o.custom) const Pill('أضافها المكتب'),
                      ],
                    ),
                  ],
                ),
              ),
              if (onEdit != null) AppIcon('edit', color: p.mut, size: 16),
            ],
          ),
          const Gap(10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Kv(
                  'العنوان',
                  o.address.isEmpty ? 'غير متوفر' : o.address,
                ),
              ),
              if (o.address.isNotEmpty) ...[
                const Gap(8),
                Tap(
                  onTap: () => openOfficeMap(o),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.chip,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon('pin', color: p.goldt, size: 16),
                        const Gap(6),
                        Text(
                          'فتح الخريطة',
                          style: txt(FS.meta, p.ink, w: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// يفتح خرائط جوجل على عنوان المأمورية.
Future<void> openOfficeMap(TaxOffice o) async {
  final query =
      '${o.kind == TaxOfficeKind.combined ? o.name : 'مأمورية ضرائب ${o.name}'} ${o.address}${o.address.contains('الإسكندرية') ? '' : ' الإسكندرية'}';
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query,
  });
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// إضافة مأمورية أو تعديلها أو حذفها (المالك ومدير المكتب).
Future<void> editTaxOffice(BuildContext context, [TaxOffice? o]) async {
  final s = context.read<AppState>();
  if (o == null
      ? !s.can('offices.add')
      : !s.canAny(['offices.edit', 'offices.delete']))
    return;
  final name = TextEditingController(text: o?.name ?? '');
  final region = TextEditingController(text: o?.region ?? '');
  final address = TextEditingController(text: o?.address ?? '');
  var kind = o?.kind ?? TaxOfficeKind.income;
  String? err;
  await showAppSheet(
    context,
    title: o == null ? 'إضافة مأمورية' : 'تعديل مأمورية',
    sub: 'تظهر في قوائم المأمورية داخل الملفات',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppField(
              label: 'اسم المأمورية',
              controller: name,
              compact: true,
              required: true,
              error: err,
            ),
            const Gap(10),
            Text(
              'النوع',
              style: txt(FS.meta, AppPalette.of(c).ink, w: FontWeight.w600),
            ),
            const Gap(6),
            Seg(
              options: taxOfficeKindLabel.values.toList(),
              selected: taxOfficeKindLabel[kind]!,
              onChanged: (v) => set(
                () => kind = taxOfficeKindLabel.entries
                    .firstWhere((e) => e.value == v)
                    .key,
              ),
            ),
            const Gap(10),
            AppField(
              label: 'المنطقة الضريبية (اختياري)',
              controller: region,
              compact: true,
            ),
            const Gap(10),
            AppField(
              label: 'العنوان (اختياري)',
              controller: address,
              compact: true,
              multiline: true,
              minLines: 2,
            ),
            const Gap(12),
            Row(
              children: [
                if (o == null || s.can('offices.edit'))
                  Expanded(
                    child: PBtn(
                      'حفظ',
                      icon: 'check',
                      onTap: () async {
                        final n = name.text.trim();
                        if (n.isEmpty)
                          return set(() => err = 'اكتب اسم المأمورية');
                        if (s.taxOffices.any(
                          (x) => x.id != o?.id && x.kind == kind && x.name == n,
                        ))
                          return set(
                            () => err =
                                'توجد مأمورية ${taxOfficeKindLabel[kind]} بنفس الاسم',
                          );
                        final t =
                            o ??
                            TaxOffice(
                              id: newId(),
                              name: n,
                              kind: kind,
                              custom: true,
                            );
                        t
                          ..name = n
                          ..kind = kind
                          ..region = region.text.trim()
                          ..address = address.text.trim();
                        await s.saveTaxOffice(t);
                        if (c.mounted) popSelf(c);
                      },
                    ),
                  ),
                if (o != null && s.can('offices.delete')) ...[
                  const Gap(8),
                  Expanded(
                    child: OBtn(
                      'حذف',
                      color: AppPalette.of(c).red,
                      onTap: () async {
                        final ok = await confirm(
                          c,
                          'حذف المأمورية؟',
                          'ستُحذف «${o.name}» من الدليل والقوائم. الملفات المسجلة عليها تبقى كما هي.',
                          yes: 'حذف',
                          who: kWhoAll,
                          undo: 'بإضافتها من جديد فقط',
                          danger: true,
                        );
                        if (!ok) return;
                        await s.deleteTaxOffice(o);
                        if (c.mounted) popSelf(c);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
