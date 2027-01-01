import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'clients_screen.dart';
import 'file_screen.dart';
import 'shell.dart';

enum LegalKind { text, number, date, choice }

class LegalFieldDef {
  const LegalFieldDef(
    this.name, [
    this.kind = LegalKind.text,
    this.options = const [],
  ]);
  final String name;
  final LegalKind kind;
  final List<String> options;
}

/// أنواع الأعمال القانونية (اعتمد القائمة 19:19).
const List<(String, List<String>)> kLegalGroups = [
  ('قضايا', ['مدني', 'تجاري', 'عمالي', 'أحوال شخصية', 'إداري (مجلس الدولة)']),
  ('جنائي', ['جنح وجنايات', 'محاضر وشكاوى']),
  (
    'إجراءات',
    ['تنفيذ أحكام', 'توكيلات', 'الشهر العقاري وإثبات التاريخ وصحة التوقيع'],
  ),
  (
    'الشركات',
    [
      'تأسيس شركة',
      'تغيير الشكل القانوني',
      'إضافة نشاط',
      'تعديل سجل تجاري',
      'هيئة الاستثمار',
    ],
  ),
  ('أخرى', ['الجمارك', 'عمل آخر (باسم حر)']),
];

String legalGroupOf(String type) => kLegalGroups
    .firstWhere(
      (g) => g.$2.contains(type),
      orElse: () => ('أخرى', const <String>[]),
    )
    .$1;

List<LegalFieldDef> legalFieldDefs(String type) {
  switch (legalGroupOf(type)) {
    case 'قضايا':
      return const [
        LegalFieldDef('المحكمة'),
        LegalFieldDef('الدائرة'),
        LegalFieldDef('رقم الدعوى', LegalKind.number),
        LegalFieldDef('السنة', LegalKind.number),
        LegalFieldDef('صفة الموكل', LegalKind.choice, [
          'مدعٍ',
          'مدعى عليه',
          'متدخل',
          'طاعن',
          'مطعون ضده',
        ]),
        LegalFieldDef('الجلسة القادمة', LegalKind.date),
        LegalFieldDef('الخصم'),
      ];
    case 'جنائي':
      return type == 'محاضر وشكاوى'
          ? const [
              LegalFieldDef('الجهة (القسم أو النيابة)'),
              LegalFieldDef('رقم المحضر', LegalKind.number),
              LegalFieldDef('السنة', LegalKind.number),
              LegalFieldDef('تاريخ المحضر', LegalKind.date),
              LegalFieldDef('صفة الموكل', LegalKind.choice, [
                'شاكٍ',
                'مشكو في حقه',
                'شاهد',
              ]),
              LegalFieldDef('الميعاد القادم', LegalKind.date),
              LegalFieldDef('الموضوع'),
            ]
          : const [
              LegalFieldDef('المحكمة أو النيابة'),
              LegalFieldDef('رقم القضية', LegalKind.number),
              LegalFieldDef('السنة', LegalKind.number),
              LegalFieldDef('صفة الموكل', LegalKind.choice, [
                'متهم',
                'مجني عليه',
                'مدعٍ بالحق المدني',
              ]),
              LegalFieldDef('الجلسة القادمة', LegalKind.date),
              LegalFieldDef('التهمة'),
            ];
    case 'إجراءات':
      if (type == 'توكيلات') {
        return const [
          LegalFieldDef('نوع التوكيل', LegalKind.choice, [
            'عام',
            'خاص',
            'قضايا',
            'رسمي عام في القضايا',
          ]),
          LegalFieldDef('رقم التوكيل'),
          LegalFieldDef('مكتب التوثيق'),
          LegalFieldDef('تاريخ التوكيل', LegalKind.date),
          LegalFieldDef('الموكِّل'),
        ];
      }
      if (type == 'تنفيذ أحكام') {
        return const [
          LegalFieldDef('رقم الحكم'),
          LegalFieldDef('المحكمة'),
          LegalFieldDef('تاريخ الحكم', LegalKind.date),
          LegalFieldDef('المنفَّذ ضده'),
          LegalFieldDef('إجراء التنفيذ'),
          LegalFieldDef('الميعاد القادم', LegalKind.date),
        ];
      }
      return const [
        LegalFieldDef('نوع الإجراء', LegalKind.choice, [
          'شهر عقاري',
          'إثبات تاريخ',
          'صحة توقيع',
        ]),
        LegalFieldDef('المكتب'),
        LegalFieldDef('رقم الطلب'),
        LegalFieldDef('تاريخ التقديم', LegalKind.date),
        LegalFieldDef('الميعاد القادم', LegalKind.date),
      ];
    case 'الشركات':
      return const [
        LegalFieldDef('اسم الشركة'),
        LegalFieldDef('الجهة', LegalKind.choice, [
          'هيئة الاستثمار',
          'السجل التجاري',
          'الغرفة التجارية',
          'أخرى',
        ]),
        LegalFieldDef('رقم الطلب'),
        LegalFieldDef('تاريخ التقديم', LegalKind.date),
        LegalFieldDef('الميعاد القادم', LegalKind.date),
      ];
    default:
      if (type == 'الجمارك') {
        return const [
          LegalFieldDef('الجهة الجمركية'),
          LegalFieldDef('رقم الشهادة أو البيان'),
          LegalFieldDef('تاريخه', LegalKind.date),
          LegalFieldDef('الموضوع'),
          LegalFieldDef('الميعاد القادم', LegalKind.date),
        ];
      }
      return const [
        LegalFieldDef('اسم العمل'),
        LegalFieldDef('الجهة'),
        LegalFieldDef('الميعاد القادم', LegalKind.date),
      ];
  }
}

/// ملف جديد: أعمال ضريبية أو قانونية، بنفس العد المستمر، مع ربطه بعميل.
class NewFileScreen extends StatefulWidget implements EntryScreen {
  const NewFileScreen({super.key, this.clientId, this.editFileId});
  final String? clientId;
  final String? editFileId;
  @override
  State<NewFileScreen> createState() => _NewFileScreenState();
}

class _NewFileScreenState extends State<NewFileScreen> {
  bool legal = false;
  late TaxFileDraft tax;
  final clientIds = <String>[];
  String legalType = '';
  final ctrls = <String, TextEditingController>{};
  final dates = <String, DateTime?>{};
  final choices = <String, String>{};
  final notes = TextEditingController();
  final title = TextEditingController();
  final freeType = TextEditingController();
  String? err;
  final fc = FormCheck();
  OfficeFile? editing;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    editing = s.file(widget.editFileId);
    tax = TaxFileDraft(
      OfficeFile(
        id: newId(),
        code: 0,
        kind: FileKind.tax,
        clientIds: [],
        title: '',
        taxTypes: [TaxTypeEntry(name: 'أرباح تجارية')],
      ),
    );
    // ملف جديد لمن يملك إضافة القانونية فقط يبدأ قانونياً.
    if (editing == null && !s.can('taxFiles.add') && s.can('legalFiles.add'))
      legal = true;
    if (editing != null) {
      final f = editing!;
      legal = !f.isTax;
      clientIds.addAll(f.clientIds);
      legalType = f.legalType;
      notes.text = f.notes;
      title.text = f.title;
      if (!kLegalGroups.any((g) => g.$2.contains(legalType)) &&
          legalType.isNotEmpty) {
        freeType.text = legalType;
        legalType = 'عمل آخر (باسم حر)';
      }
      for (final e in f.legalFields.entries) {
        final dt = DateTime.tryParse(e.value);
        if (dt != null && e.value.contains('T')) {
          dates[e.key] = dt;
        } else {
          ctrls[e.key] = TextEditingController(text: e.value);
          choices[e.key] = e.value;
        }
      }
    } else if (widget.clientId != null) {
      clientIds.add(widget.clientId!);
    }
  }

  TextEditingController _c(String name) =>
      ctrls.putIfAbsent(name, () => TextEditingController());

  Future<void> _pickClient({bool add = false}) async {
    final s = context.read<AppState>();
    final others = s.clients.where((c) => !clientIds.contains(c.id)).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final r = await pickFromList(
      context,
      title: add ? 'إضافة عميل آخر للملف' : 'العميل',
      options: others.map((c) => c.name).toList(),
      addLabel: context.read<AppState>().can('clients.add')
          ? 'عميل جديد'
          : null,
    );
    if (r == null || !mounted) return;
    String? id;
    if (r == '__add__') {
      final c = await pushFull<Client?>(
        context,
        const ClientFormScreen(pickMode: true),
      );
      id = c?.id;
    } else {
      id = others.firstWhere((c) => c.name == r).id;
    }
    if (id == null) return;
    setState(() {
      if (!add) clientIds.clear();
      clientIds.add(id!);
      if (title.text.isEmpty || !add) title.text = s.client(id)?.name ?? '';
    });
  }

  Future<void> _pickLegalType() async {
    final opts = <String>[
      for (final g in kLegalGroups) ...['§${g.$1}', ...g.$2],
    ];
    final r = await pickFromList(
      context,
      title: 'نوع العمل القانوني',
      options: opts,
      selected: legalType,
    );
    if (r != null) setState(() => legalType = r);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    fc.clear();
    // 1.23 (قراره 2026-12-23): فتح الملف لا يشترط عميلاً؛ الربط بعميل اختياري.
    if (title.text.trim().isEmpty && clientIds.isEmpty)
      fc.add(
        'title',
        legal
            ? 'عنوان الملف إلزامي: اكتبه، أو اختر العميل ليُملأ تلقائياً'
            : 'اسم الممول إلزامي: اكتبه، أو اختر العميل ليُملأ تلقائياً',
      );
    if (legal) {
      if (legalType.isEmpty)
        fc.add(
          'legalType',
          'نوع العمل القانوني إلزامي: اختر من القائمة (قضايا، جنائي، إجراءات، شركات، أخرى)',
        );
      if (legalType == 'عمل آخر (باسم حر)' && freeType.text.trim().isEmpty)
        fc.add(
          'freeType',
          'اكتب اسم نوع العمل، لأنك اخترت «عمل آخر (باسم حر)»',
        );
      for (final d in legalFieldDefs(legalType)) {
        if (d.kind == LegalKind.number &&
            _c(d.name).text.trim().isNotEmpty &&
            !RegExp(r'^[0-9/ ]+$').hasMatch(_c(d.name).text.trim()))
          fc.add('lf-${d.name}', '${d.name}: أرقام فقط');
        if (d.name == 'السنة' &&
            _c(d.name).text.trim().isNotEmpty &&
            !validYear(_c(d.name).text))
          fc.add('lf-${d.name}', 'السنة 4 أرقام، مثل ${DateTime.now().year}');
      }
    } else {
      tax.validate(fc, requireTitle: false, requireTypes: true);
    }
    setState(() => err = null);
    if (!fc.report(context)) return;
    final type =
        legalType == 'عمل آخر (باسم حر)' && freeType.text.trim().isNotEmpty
        ? freeType.text.trim()
        : legalType;
    final fields = <String, String>{};
    for (final d in legal ? legalFieldDefs(legalType) : <LegalFieldDef>[]) {
      if (d.kind == LegalKind.date) {
        if (dates[d.name] != null)
          fields[d.name] = dates[d.name]!.toIso8601String();
      } else if (d.kind == LegalKind.choice) {
        if ((choices[d.name] ?? '').isNotEmpty)
          fields[d.name] = choices[d.name]!;
      } else {
        final v = _c(d.name).text.trim();
        if (v.isNotEmpty) fields[d.name] = v;
      }
    }
    final name = title.text.trim().isEmpty
        ? (s.client(clientIds.first)?.name ?? '')
        : title.text.trim();
    if (editing != null) {
      editing!
        ..clientIds = List.of(clientIds)
        ..title = name
        ..legalType = type
        ..legalFields = fields
        ..notes = notes.text.trim();
      await s.saveFile(editing!);
      if (mounted) popSelf(context);
      return;
    }
    OfficeFile f;
    if (legal) {
      f = OfficeFile(
        id: newId(),
        code: s.nextFileCode,
        kind: FileKind.legal,
        clientIds: List.of(clientIds),
        title: name,
        legalType: type,
        legalFields: fields,
        notes: notes.text.trim(),
      );
    } else {
      tax.title.text = name;
      tax.apply();
      final m = tax.f.toMap()
        ..['code'] = s.nextFileCode
        ..['clientIds'] = List.of(clientIds)
        ..['title'] = name;
      f = OfficeFile.fromMap(m);
    }
    await s.saveFile(f);
    if (!mounted) return;
    final shell = MainShell.of(context);
    popSelf(context);
    shell?.openHere(FileScreen(fileId: f.id));
  }

  Widget _typeCard(
    BuildContext context,
    String icon,
    String t,
    String sub,
    bool sel,
    VoidCallback onTap,
  ) {
    final p = AppPalette.of(context);
    return Expanded(
      child: Material(
        color: sel ? p.ch : p.surf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: sel ? p.gold : p.line, width: sel ? 1.5 : 1),
        ),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: sel ? p.ch2 : p.chip,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: AppIcon(icon, color: sel ? p.gold : p.ink, size: 20),
                ),
                const Gap(8),
                Text(t, style: head(FS.sub, sel ? p.onch : p.ink)),
                const Gap(4),
                Text(
                  sub,
                  style: txt(FS.cap, sel ? p.onch2 : p.mut, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legalField(BuildContext context, LegalFieldDef d) {
    switch (d.kind) {
      case LegalKind.date:
        return AppField(
          label: d.name,
          icon: 'cal',
          dropdown: true,
          compact: true,
          value: dates[d.name] == null ? '' : wdmy(dates[d.name]!),
          placeholder: '[التاريخ]',
          onTap: () async {
            final r = await pickDate(context, initial: dates[d.name]);
            if (r != null) setState(() => dates[d.name] = r);
          },
        );
      case LegalKind.choice:
        return AppField(
          label: d.name,
          dropdown: true,
          compact: true,
          value: choices[d.name] ?? '',
          onTap: () async {
            final r = await pickFromList(
              context,
              title: d.name,
              options: d.options,
              selected: choices[d.name],
            );
            if (r != null) setState(() => choices[d.name] = r);
          },
        );
      case LegalKind.number:
        return fc.wrap(
          'lf-${d.name}',
          AppField(
            label: d.name,
            controller: _c(d.name),
            compact: true,
            // لوحة أرقام فيها «/» لأن هذه الخانات تقبل مثل 123/2025.
            keyboard: TextInputType.datetime,
            ltr: true,
            error: fc.err('lf-${d.name}'),
          ),
        );
      case LegalKind.text:
        return AppField(label: d.name, controller: _c(d.name), compact: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final defs = legal && legalType.isNotEmpty
        ? legalFieldDefs(legalType)
        : <LegalFieldDef>[];
    final code = codeStr(editing?.code ?? s.nextFileCode);
    final rows = <Widget>[];
    for (var i = 0; i < defs.length; i += 2) {
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _legalField(context, defs[i])),
            const Gap(8),
            Expanded(
              child: i + 1 < defs.length
                  ? _legalField(context, defs[i + 1])
                  : const SizedBox(),
            ),
          ],
        ),
      );
      rows.add(const Gap(10));
    }
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: editing != null ? 'تعديل الملف' : 'ملف جديد',
            sub: editing != null
                ? 'كود ${editing!.codeLabel}'
                : 'اختر نوع الملف ثم نوع العمل',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (editing == null) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (s.can('taxFiles.add'))
                        _typeCard(
                          context,
                          'doc',
                          'أعمال ضريبية',
                          'دخل، قيمة مضافة، دمغة، كسب عمل',
                          !legal,
                          () => setState(() => legal = false),
                        ),
                      if (s.can('taxFiles.add') && s.can('legalFiles.add'))
                        const Gap(10),
                      if (s.can('legalFiles.add'))
                        _typeCard(
                          context,
                          'scale',
                          'أعمال قانونية',
                          'قضايا، جنح، توكيلات، شركات وغيرها',
                          legal,
                          () => setState(() => legal = true),
                        ),
                    ],
                  ),
                  const Gap(12),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 10,
                      child: AppField(
                        label: 'رقم الملف (تلقائي)',
                        value: '$code',
                        lock: true,
                        compact: true,
                        onTap: () {},
                      ),
                    ),
                    const Gap(8),
                    Expanded(
                      flex: 18,
                      child: fc.wrap(
                        'client',
                        AppField(
                          label: 'العميل',
                          icon: 'users',
                          dropdown: true,
                          compact: true,
                          error: fc.err('client'),
                          value: clientIds.isEmpty
                              ? ''
                              : s.client(clientIds.first)?.name,
                          placeholder: 'اختياري',
                          onTap: () => _pickClient(),
                        ),
                      ),
                    ),
                  ],
                ),
                if (clientIds.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final id in clientIds.skip(1))
                          InputChip(
                            label: Text(
                              s.client(id)?.name ?? '',
                              style: txt(FS.meta, p.ink),
                            ),
                            onDeleted: () =>
                                setState(() => clientIds.remove(id)),
                            backgroundColor: p.chip,
                            side: BorderSide.none,
                          ),
                      ],
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LinkText(
                    'عميل جديد أو إضافة عميل آخر للملف',
                    icon: 'plus',
                    onTap: () => _pickClient(add: clientIds.isNotEmpty),
                  ),
                ),
                fc.wrap(
                  'title',
                  AppField(
                    label: legal ? 'عنوان الملف' : 'اسم الممول',
                    controller: title,
                    compact: true,
                    required: true,
                    error: fc.err('title'),
                    placeholder: 'يُملأ باسم العميل تلقائياً',
                  ),
                ),
                if (!legal) ExistingFileHint(controller: title, excludeId: widget.editFileId),
                const Gap(12),
                if (!legal) ...[
                  TaxFileFields(
                    d: tax,
                    fc: fc,
                    refresh: () => setState(() {}),
                    showTitle: false,
                    showTypes: true,
                  ),
                ] else ...[
                  fc.wrap(
                    'legalType',
                    AppField(
                      label: 'نوع العمل',
                      icon: 'scale',
                      dropdown: true,
                      compact: true,
                      required: true,
                      error: fc.err('legalType'),
                      value: legalType.isEmpty
                          ? ''
                          : '${legalGroupOf(legalType)} · $legalType',
                      placeholder: 'اختر نوع العمل القانوني',
                      onTap: _pickLegalType,
                    ),
                  ),
                  if (legalType == 'عمل آخر (باسم حر)') ...[
                    const Gap(10),
                    fc.wrap(
                      'freeType',
                      AppField(
                        label: 'اسم نوع العمل',
                        controller: freeType,
                        compact: true,
                        required: true,
                        error: fc.err('freeType'),
                      ),
                    ),
                  ],
                  const Gap(10),
                  ...rows,
                  AppField(
                    label: 'ملاحظات',
                    controller: notes,
                    multiline: true,
                    compact: true,
                    hint: 'الكلام يتحول لنص ويُكتب كما هو بدون تعديل',
                  ),
                ],
                if (err != null) ...[
                  const Gap(10),
                  Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                editing != null ? 'حفظ التعديل' : 'حفظ الملف',
                icon: 'check',
                onTap: _save,
              ),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}
