import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';
import 'file_screen.dart';

/// النماذج والمواعيد (تبويب «المواعيد» أو نماذج ملف واحد).
class FormsScreen extends StatefulWidget {
  const FormsScreen({super.key, this.fileId, this.initialFilter = 'مواعيد تقترب', this.standalone = false});
  final String? fileId;
  final String initialFilter;
  final bool standalone;
  @override
  State<FormsScreen> createState() => _FormsScreenState();
}

class _FormsScreenState extends State<FormsScreen> {
  late String filter = widget.fileId != null ? 'الكل' : widget.initialFilter;

  static const _sections = [(kCatForm, 'النماذج', 'doc'), (kCatDecision, 'قرارات اللجان', 'scale'), (kCatRuling, 'أحكام المحاكم', 'scale')];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId);
    final ids = s.visibleFiles.map((f) => f.id).toSet();
    var list = s.forms.where((f) => ids.contains(f.fileId) && (widget.fileId == null || f.fileId == widget.fileId)).toList();
    if (filter == 'مواعيد تقترب') list = list.where((f) => !f.done && f.appealable).toList();
    if (filter == 'قرارات اللجان') list = list.where((f) => f.isDecision).toList();
    if (filter == 'أحكام المحاكم') list = list.where((f) => f.isRuling).toList();
    if (filter == 'تم الطعن') list = list.where((f) => f.done).toList();
    int rank(TaxForm f) => f.done ? 2 : (f.appealable ? 0 : 1);
    list.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      return a.appealable && b.appealable ? s.formDue(a).effective.compareTo(s.formDue(b).effective) : b.noticeDate.compareTo(a.noticeDate);
    });
    final perFile = file != null;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: perFile ? 'النماذج والقرارات والأحكام' : 'النماذج والمواعيد',
            sub: perFile ? 'ملف ${file.codeLabel} · ${file.title}' : 'مرتبة حسب أقرب ميعاد',
            showBack: widget.standalone || perFile,
            right: [HBtn(icon: 'export', label: 'تصدير المواعيد', onTap: () => showExportSheet(context, formsReport(s, list)))],
            extra: FilterChips(options: perFile ? const ['الكل', 'مواعيد تقترب', 'تم الطعن'] : const ['مواعيد تقترب', 'قرارات اللجان', 'أحكام المحاكم', 'كل النماذج', 'تم الطعن'], selected: filter, onChanged: (v) => setState(() => filter = v)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                if (perFile)
                  for (final sec in _sections) ...[
                    SectionTitle(
                      sec.$2,
                      size: FS.sub,
                      trailing: LinkText(
                        'إضافة',
                        icon: 'plus',
                        onTap: () => pushFull(context, AddFormTypeScreen(fileId: file.id, focus: sec.$1)),
                      ),
                    ),
                    const Gap(6),
                    if (!list.any((f) => f.category == sec.$1))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(
                          'لا يوجد ${sec.$2 == 'النماذج'
                              ? 'نماذج'
                              : sec.$2 == 'قرارات اللجان'
                              ? 'قرارات لجان'
                              : 'أحكام'} مسجلة',
                          style: txt(FS.meta, p.mut),
                        ),
                      ),
                    for (final f in list.where((f) => f.category == sec.$1)) ...[FormCard(form: f), const Gap(10)],
                    const Gap(6),
                  ]
                else ...[
                  if (list.isEmpty) const EmptyState(text: 'لا توجد نماذج أو قرارات أو أحكام هنا', icon: 'cal'),
                  for (final f in list) ...[FormCard(form: f), const Gap(10)],
                ],
              ],
            ),
          ),
          if (file?.archived ?? false)
            const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: NoteBox(icon: 'archive', text: 'الملف في الأرشيف للعرض فقط. أرجعه من الأرشيف لتسجيل جديد.'))
          else
          BottomActions(
            children: [
              PBtn(
                'تسجيل نموذج أو قرار أو حكم',
                icon: 'plus',
                onTap: () async {
                  final f = file ?? await chooseFile(context, taxOnly: true, title: 'التسجيل لأي ملف؟');
                  if (f != null && context.mounted) pushFull(context, AddFormTypeScreen(fileId: f.id));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FormCard extends StatelessWidget {
  const FormCard({super.key, required this.form});
  final TaxForm form;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = form;
    final file = s.file(f.fileId);
    final d = f.appealable ? s.formDue(f) : null;
    final left = d == null ? 0 : daysLeft(d.effective);
    Widget lead;
    if (f.done) {
      lead = const DoneDot(size: 52);
    } else if (d == null) {
      lead = Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: p.ch, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: AppIcon(f.isRuling ? 'scale' : 'lock', color: p.gold, size: 20),
      );
    } else if (left < 0) {
      lead = LateDot(days: -left, size: 52);
    } else {
      lead = Ring(days: left, total: f.days, color: urgencyColor(p, left), size: 52);
    }
    final ref = f.isRuling ? [if (f.court.isNotEmpty) f.court, if (f.caseNo.isNotEmpty) 'دعوى ${f.caseNo}${f.judicialYear.isNotEmpty ? ' لسنة ${f.judicialYear} ق' : ''}'].join(' · ') : (f.isDecision && f.decisionNo.isNotEmpty ? 'قرار رقم ${f.decisionNo}' : '');
    return AppCard(
      opacity: f.done ? 0.75 : 1,
      border: (d != null && !f.done && left < 0) ? Border.all(color: p.red, width: 1.5) : null,
      onTap: () => showFormDetail(context, f),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              lead,
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}', style: txt(FS.data, p.ink, w: FontWeight.w600)),
                    Text('ملف ${file?.codeLabel} · ${file?.title}${ref.isNotEmpty ? ' · $ref' : ''}', style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (d != null && d.extended && !f.done) ...[const Gap(3), ExtBadge(f.manualDue != null ? 'مد الميعاد إلى ${wdm(d.effective)}' : 'اتمد من ${wdm(d.original)} إلى ${wdm(d.effective)}')],
                  ],
                ),
              ),
            ],
          ),
          const Gap(8),
          Divider(color: p.line, height: 1),
          const Gap(8),
          Row(
            children: [
              Expanded(child: Kv(f.baseDateLabel, dm(f.noticeDate))),
              Expanded(child: d == null ? Kv('الطعن', daysText(f.days)) : Kv('آخر ميعاد', wdm(d.effective), vColor: !f.done && left < 0 ? p.red : null)),
              Expanded(child: f.isRuling ? Kv('المنطوق', f.verdict) : Kv('الأثر المالي', f.impact.isEmpty ? '' : '${f.impact}${RegExp(r'^[0-9,.]+$').hasMatch(f.impact) ? ' ج' : ''}')),
            ],
          ),
        ],
      ),
    );
  }
}

/// تفاصيل النموذج أو القرار أو الحكم: تم الطعن، مد الميعاد، تعديل، حذف.
Future<void> showFormDetail(BuildContext context, TaxForm f) {
  final s = context.read<AppState>();
  final file = s.file(f.fileId);
  return showAppSheet(
    context,
    title: '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
    sub: 'ملف ${file?.codeLabel} · ${file?.title}',
    children: (c) {
      final p = AppPalette.of(c);
      final d = f.appealable ? s.formDue(f) : null;
      final creator = s.member(f.createdBy);
      return [
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            runSpacing: 10,
            children: [
              for (final kv in [
                if (f.isRuling) ...[('المحكمة', f.court), ('رقم الدائرة', f.circuit), ('رقم الدعوى', f.caseNo), ('السنة القضائية', f.judicialYear)],
                (f.baseDateLabel, wdmy(f.noticeDate)),
                ('آخر ميعاد', d == null ? '—' : wdmy(d.effective)),
                ('مدة الطعن', daysText(f.days)),
                if (f.isForm) ('طريقة الملف', f.sap ? 'ساب' : 'ورقي'),
                if (f.periodFrom.isNotEmpty || f.periodTo.isNotEmpty) ('الفترة', '${f.periodFrom} ← ${f.periodTo}'),
                if (f.outgoingNo.isNotEmpty) ('رقم الصادر', f.outgoingNo),
                if (f.outgoingDate != null) ('تاريخ الصادر', dmy(f.outgoingDate!)),
                if (f.isDecision && f.decisionNo.isNotEmpty) ('رقم القرار', f.decisionNo),
                if (f.issueDate != null) ('تاريخ الصدور', dmy(f.issueDate!)),
                if (!f.isRuling) ('الأثر المالي', f.impact),
                if (creator != null) ('سجّله', creator.name),
                if (f.extendedBy != null) ('مد الميعاد', s.member(f.extendedBy)?.name ?? ''),
              ])
                SizedBox(width: (MediaQuery.sizeOf(c).width - 70) / 2, child: Kv(kv.$1, kv.$2)),
            ],
          ),
        ),
        if (f.isRuling && f.verdict.isNotEmpty) AppCard(padding: const EdgeInsets.all(12), child: Kv('منطوق الحكم', f.verdict)),
        if (f.isRuling && f.days == 0) NoteBox(icon: 'lock', text: 'حكم نهائي غير قابل للطعن', bg: p.ch, fg: p.onch),
        if (d != null && d.extended && f.manualDue == null) ExtBadge('آخر يوم ${wdm(d.original)} يوافق عطلة، والميعاد اتمد لـ${wdm(d.effective)}'),
        if (f.done) NoteBox(icon: 'check', text: 'تم الطعن${f.doneNote.isNotEmpty ? ' · ${f.doneNote}' : ''}', bg: p.wab, fg: p.wai),
        if (d != null) ...[
          Row(
            children: [
              Expanded(
                flex: 14,
                child: PBtn(
                  f.done ? 'إعادة فتح' : 'تم الطعن',
                  icon: 'check',
                  goldBorder: true,
                  onTap: () async {
                    f.done = !f.done;
                    await s.saveForm(f);
                    if (c.mounted) popSelf(c);
                  },
                ),
              ),
              const Gap(8),
              Expanded(
                flex: 10,
                child: OBtn(
                  'مد الميعاد',
                  icon: 'cal',
                  onTap: () async {
                    final r = await pickDate(c, initial: d.effective, first: f.noticeDate, help: 'المد الرسمي المعلن');
                    if (r == null) return;
                    f.manualDue = r;
                    f.extendedBy = s.me?.id;
                    await s.saveForm(f);
                    if (c.mounted) popSelf(c);
                  },
                ),
              ),
            ],
          ),
          Text('«مد الميعاد» للمد الرسمي المعلن، ويُسجَّل من مدّه ولأي تاريخ', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
        ],
        Row(
          children: [
            if (file != null)
              Expanded(
                child: OBtn(
                  'فتح الملف',
                  onTap: () {
                    popSelf(c);
                    push(context, FileScreen(fileId: file.id));
                  },
                ),
              ),
            if (file != null) const Gap(8),
            Expanded(
              child: OBtn(
                'تعديل',
                icon: 'edit',
                onTap: () {
                  popSelf(c);
                  pushFull(
                    context,
                    AddFormScreen(
                      fileId: f.fileId,
                      kind: FormKind(f.name, f.days, category: f.category, taxType: f.taxType, court: f.court),
                      formId: f.id,
                    ),
                  );
                },
              ),
            ),
            if (s.canManage) ...[
              const Gap(8),
              IBtn(
                icon: 'trash',
                label: 'حذف',
                bg: p.redSoft,
                fg: p.red,
                onTap: () async {
                  if (await confirm(c, 'حذف ${f.name}؟', 'سيُحذف من الملف والمواعيد نهائياً.', yes: 'حذف', danger: true)) {
                    await s.deleteForm(f);
                    if (c.mounted) popSelf(c);
                  }
                },
              ),
            ],
          ],
        ),
      ];
    },
  );
}

/// مدة الطعن بالأيام: رقم، أو صفر = غير قابل للطعن، أو فارغ = بلا ميعاد طعن.
int parseDays(String v) => v.trim().isEmpty ? -1 : (int.tryParse(v.trim()) ?? -1);
String daysField(int days) => days < 0 ? '' : '$days';

/// إضافة نوع جديد باسم حر مع مدة الطعن الخاصة به.
Future<FormKind?> askNewKind(BuildContext context, {required String category}) async {
  final name = TextEditingController();
  final days = TextEditingController();
  final title = category == kCatRuling
      ? 'نوع محكمة آخر'
      : category == kCatDecision
      ? 'نوع لجنة آخر'
      : 'نموذج آخر باسم حر';
  final label = category == kCatRuling
      ? 'اسم المحكمة (مثل المحكمة الابتدائية)'
      : category == kCatDecision
      ? 'اسم اللجنة (مثل لجنة ...)'
      : 'اسم النموذج';
  String? err, taxErr;
  var taxMode = 'متعدد';
  String fixedTax = '';
  final r = await showAppSheet<FormKind>(
    context,
    title: title,
    sub: 'يُحفظ للاستخدام لاحقاً في كل الملفات',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(label: label, controller: name, required: true, error: err),
              const Gap(10),
              AppField(label: 'مدة الطعن بالأيام', controller: days, keyboard: TextInputType.number, digitsOnly: true, maxLength: 4, ltr: true, mic: false),
              const Gap(4),
              Text('اكتب صفر إذا كان غير قابل للطعن، أو اتركها فارغة إذا لم يكن له ميعاد طعن', style: txt(FS.cap, p.mut)),
              const Gap(10),
              if (category == kCatForm) ...[
                Text('نوع الضريبة في هذا النموذج', style: txt(FS.meta, taxErr != null ? p.red : p.ink, w: FontWeight.w600)),
                const Gap(6),
                Seg(options: const ['ثابت', 'متعدد'], selected: taxMode, onChanged: (v) => set(() => taxMode = v)),
                const Gap(6),
                if (taxMode == 'ثابت') ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in kTaxTypes)
                        GestureDetector(
                          onTap: () => set(() {
                            fixedTax = t;
                            taxErr = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: fixedTax == t ? p.ch : p.surf,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: fixedTax == t ? p.gold : p.line, width: fixedTax == t ? 1.5 : 1),
                            ),
                            child: Text(t, style: txt(FS.meta, fixedTax == t ? p.onch : p.ink, w: FontWeight.w600)),
                          ),
                        ),
                    ],
                  ),
                  const Gap(4),
                  Text(taxErr ?? 'يثبت هذا النوع داخل شاشة الإدخال ولا يُعدَّل', style: txt(FS.cap, taxErr != null ? p.red : p.mut, w: taxErr != null ? FontWeight.w600 : FontWeight.w400)),
                ] else
                  Text('يُختار نوع الضريبة عند التسجيل، ويمكن اختيار أكثر من نوع بالضغط المطوّل', style: txt(FS.cap, p.mut)),
                const Gap(10),
              ],
              Row(
                children: [
                  Expanded(
                    child: PBtn(
                      'حفظ النوع',
                      icon: 'check',
                      onTap: () {
                        if (name.text.trim().isEmpty) {
                          set(() => err = 'اكتب الاسم');
                          return;
                        }
                        if (category == kCatForm && taxMode == 'ثابت' && fixedTax.isEmpty) {
                          set(() => taxErr = 'اختر نوع الضريبة الثابت، أو اجعله «متعدد»');
                          return;
                        }
                        final n = name.text.trim();
                        popSelf(c, FormKind(category == kCatDecision && !n.startsWith('قرار') ? 'قرار $n' : n, parseDays(days.text), category: category, court: category == kCatRuling ? n : '', taxType: category == kCatForm && taxMode == 'ثابت' ? fixedTax : '', custom: true));
                      },
                    ),
                  ),
                  const Gap(8),
                  Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c))),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
  if (r != null && context.mounted) {
    final s = context.read<AppState>();
    await s.addKind(r);
    if (r.ruling) await s.addCourt(r.court);
    return s.kinds.firstWhere((k) => k.name == r.name && k.category == r.category);
  }
  return null;
}

/// تعديل مدة الطعن لنوع محفوظ (للمالك ومدير المكتب فقط).
Future<void> editKindDays(BuildContext context, FormKind k) async {
  final days = TextEditingController(text: daysField(k.days));
  final r = await showAppSheet<String>(
    context,
    title: 'مدة الطعن · ${k.name}',
    sub: 'تُطبَّق على ما يُسجَّل من هذا النوع بعد ذلك',
    children: (c) => [
      AppField(label: 'مدة الطعن بالأيام', controller: days, keyboard: TextInputType.number, digitsOnly: true, maxLength: 4, ltr: true, mic: false),
      Text('صفر = غير قابل للطعن · فارغ = بلا ميعاد طعن', style: txt(FS.cap, AppPalette.of(c).mut)),
      Row(
        children: [
          Expanded(
            child: PBtn('حفظ', icon: 'check', onTap: () => popSelf(c, days.text)),
          ),
          const Gap(8),
          Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c))),
        ],
      ),
    ],
  );
  if (r != null && context.mounted) await context.read<AppState>().setKindDays(k, parseDays(r));
}

/// تسجيل نموذج أو قرار أو حكم: اختيار النوع.
class AddFormTypeScreen extends StatefulWidget {
  const AddFormTypeScreen({super.key, required this.fileId, this.focus});
  final String fileId;
  final String? focus;
  @override
  State<AddFormTypeScreen> createState() => _AddFormTypeScreenState();
}

class _AddFormTypeScreenState extends State<AddFormTypeScreen> {
  FormKind? sel;
  final _keys = {kCatForm: GlobalKey(), kCatDecision: GlobalKey(), kCatRuling: GlobalKey()};

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final f = s.file(widget.fileId);
    final pool = s.kindsOf(widget.focus ?? kCatForm);
    sel = pool.firstWhere((k) => f?.typeNames.contains(k.taxType) ?? false, orElse: () => pool.first);
    if (widget.focus != null && widget.focus != kCatForm) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.focus]?.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250));
      });
    }
  }

  Widget _row(BuildContext context, FormKind k) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final on = sel == k;
    final strong = k.days >= 60 || k.days == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: on ? p.golds : p.surf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: on ? p.gold : p.line, width: on ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => sel = k),
          onDoubleTap: () => pushFull(context, AddFormScreen(fileId: widget.fileId, kind: k)),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: on ? p.gold : const Color(0xFFB8B8B2), width: on ? 6 : 1.5),
                  ),
                ),
                const Gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(k.name, style: txt(13.5, p.ink, w: FontWeight.w600)),
                      Text(k.ruling && k.court.isNotEmpty && k.court != k.name ? '${k.court} · ${k.subtitle}' : k.subtitle, style: txt(FS.cap, p.mut)),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: s.canManage
                      ? () async {
                          await editKindDays(context, k);
                          if (mounted) setState(() {});
                        }
                      : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Pill(daysText(k.days), bg: strong ? p.ch : p.chip, fg: strong ? p.gold : p.ink),
                      if (s.canManage) ...[const Gap(4), AppIcon('edit', color: p.mut, size: 14)],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String cat, String title, String sub, String addLabel) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Column(
      key: _keys[cat],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(title, size: FS.sub),
        Text(sub, style: txt(FS.meta, p.mut)),
        const Gap(10),
        for (final k in s.kindsOf(cat)) _row(context, k),
        DashedButton(
          text: addLabel,
          onTap: () async {
            final k = await askNewKind(context, category: cat);
            if (k != null && mounted) setState(() => sel = k);
          },
        ),
        const Gap(16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(widget.fileId)!;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'تسجيل نموذج أو قرار أو حكم', sub: 'ملف ${f.codeLabel} · ${f.title}'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _section(context, kCatForm, 'النماذج', 'قائمة مبدئية، وتقدر تضيف نوع باسم حر', 'نموذج آخر باسم حر'),
                  _section(context, kCatDecision, 'قرارات اللجان', 'رقم القرار وتاريخ صدوره وإعلانه', 'نوع لجنة آخر'),
                  _section(context, kCatRuling, 'أحكام المحاكم', 'المحكمة والدائرة ورقم الدعوى وتاريخ جلسة الحكم ومنطوقه', 'نوع محكمة آخر'),
                  NoteBox(icon: 'info', bg: p.surf, fg: p.mut, border: p.line, text: s.canManage ? 'مدة الطعن لكل نوع قابلة للتعديل بالضغط عليها. صفر = غير قابل للطعن.' : 'مدد الطعن يعدّلها المالك ومدير المكتب.'),
                ],
              ),
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'التالي',
                onTap: sel == null
                    ? null
                    : () async {
                        // الرجوع من التسجيل يعود لاختيار النوع؛ وبعد الحفظ يعود للملف مباشرة.
                        final saved = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(builder: (_) => AddFormScreen(fileId: f.id, kind: sel!)),
                        );
                        if (saved == true && context.mounted) popSelf(context);
                      },
              ),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// بيانات النموذج وحساب ميعاد الطعن تلقائياً.
class AddFormScreen extends StatefulWidget {
  const AddFormScreen({super.key, required this.fileId, required this.kind, this.formId});
  final String fileId;
  final FormKind kind;
  final String? formId;
  @override
  State<AddFormScreen> createState() => _AddFormScreenState();
}

class _AddFormScreenState extends State<AddFormScreen> {
  late TaxForm form;
  late final TextEditingController outNo, impact, decNo, fromD, fromM, fromY, toD, toM, toY, circuit, caseNo, jYear, verdict, days;
  bool noticeSet = false;
  String? err;
  final fc = FormCheck();
  bool isEdit = false;
  Set<String> taxSel = {};
  bool multiTax = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final file = s.file(widget.fileId)!;
    final existing = s.forms.where((x) => x.id == widget.formId).firstOrNull;
    isEdit = existing != null;
    form = existing != null
        ? TaxForm.fromMap(existing.toMap())
        : TaxForm(
            id: newId(),
            fileId: file.id,
            category: widget.kind.category,
            name: widget.kind.name,
            days: widget.kind.days,
            court: widget.kind.court,
            taxType: widget.kind.category == kCatForm && widget.kind.taxType.isNotEmpty
                ? widget.kind.taxType
                : file.typeNames.contains(widget.kind.taxType)
                ? widget.kind.taxType
                : (file.typeNames.isNotEmpty ? file.typeNames.first : ''),
            sap: file.combined && (file.taxTypes.where((t) => t.name == widget.kind.taxType).firstOrNull?.sap ?? true),
            noticeDate: today(),
            createdBy: s.me?.id ?? '',
          );
    noticeSet = isEdit;
    taxSel = form.taxList.toSet();
    multiTax = taxSel.length > 1;
    outNo = TextEditingController(text: form.outgoingNo);
    impact = TextEditingController(text: form.impact);
    decNo = TextEditingController(text: form.decisionNo);
    circuit = TextEditingController(text: form.circuit);
    caseNo = TextEditingController(text: form.caseNo);
    jYear = TextEditingController(text: form.judicialYear);
    verdict = TextEditingController(text: form.verdict);
    days = TextEditingController(text: daysField(form.days));
    List<String> parts(String v, int d, int m, int y) {
      final x = v.split('/');
      return x.length == 3 ? x : ['$d', '$m', '$y'];
    }

    final y = today().year - 1;
    final fp = parts(form.periodFrom, file.fyStartDay, file.fyStartMonth, y);
    final fyEnd = DateTime(y + 1, file.fyStartMonth, file.fyStartDay).subtract(const Duration(days: 1));
    final tp = parts(form.periodTo, fyEnd.day, fyEnd.month, fyEnd.year);
    fromD = TextEditingController(text: fp[0]);
    fromM = TextEditingController(text: fp[1]);
    fromY = TextEditingController(text: fp[2]);
    toD = TextEditingController(text: tp[0]);
    toM = TextEditingController(text: tp[1]);
    toY = TextEditingController(text: tp[2]);
  }

  Future<void> _save() async {
    fc.clear();
    if (form.hasPeriod) {
      for (final y in [fromY, toY]) {
        if (!validYear(y.text)) fc.add('period', 'سنة الفترة 4 أرقام، مثل ${DateTime.now().year - 1}، في «من» و«إلى»');
      }
      if (fc.ok) {
        DateTime? dt(TextEditingController d, TextEditingController m, TextEditingController y) => DateTime.tryParse('${y.text.padLeft(4, '0')}-${m.text.padLeft(2, '0')}-${d.text.padLeft(2, '0')}');
        final a = dt(fromD, fromM, fromY), b = dt(toD, toM, toY);
        if (a != null && b != null && a.isAfter(b)) fc.add('period', 'بداية الفترة بعد نهايتها: راجع «من» و«إلى»');
      }
    }
    if (form.isRuling && jYear.text.trim().isNotEmpty && !RegExp(r'^[0-9]{1,4}$').hasMatch(jYear.text.trim())) fc.add('jYear', 'السنة القضائية أرقام فقط، مثل 78');
    if (!noticeSet) fc.add('notice', form.isRuling ? 'تاريخ جلسة الحكم إلزامي، ومنه يبدأ احتساب ميعاد الطعن' : form.isDecision ? 'تاريخ الإعلان إلزامي، ومنه يبدأ احتساب الميعاد' : 'تاريخ العلم إلزامي، ومنه يبدأ احتساب ميعاد الطعن');
    if (impact.text.trim().isNotEmpty && !form.isRuling && !RegExp(r'^[0-9.,٠-٩]+$').hasMatch(impact.text.trim())) fc.add('impact', 'الأثر المالي رقم بالجنيه فقط، بدون حروف');
    final s = context.read<AppState>();
    final file = s.file(widget.fileId)!;
    if (form.isForm && _fixedTax(s).isEmpty && file.typeNames.isNotEmpty && taxSel.isEmpty) fc.add('tax', 'اختر نوع ضريبة واحداً على الأقل، أو اضغط مطولاً لاختيار أكثر من نوع');
    setState(() => err = fc.err('notice'));
    if (!fc.report(context)) return;
    form
      ..outgoingNo = outNo.text.trim()
      ..impact = impact.text.trim()
      ..decisionNo = decNo.text.trim()
      ..circuit = circuit.text.trim()
      ..caseNo = caseNo.text.trim()
      ..judicialYear = jYear.text.trim()
      ..verdict = verdict.text.trim()
      ..periodFrom = form.hasPeriod ? '${fromD.text}/${fromM.text}/${fromY.text}' : ''
      ..periodTo = form.hasPeriod ? '${toD.text}/${toM.text}/${toY.text}' : '';
    if (s.canManage) form.days = parseDays(days.text);
    final fixedTax = _fixedTax(s);
    if (fixedTax.isNotEmpty) {
      form.taxType = fixedTax;
    } else if (form.isForm) {
      final order = [...file.typeNames, ...kTaxTypes];
      final l = taxSel.toList()..sort((a, b) => (order.contains(a) ? order.indexOf(a) : 99).compareTo(order.contains(b) ? order.indexOf(b) : 99));
      form.taxType = l.join(kTaxJoin);
    }
    final existing = s.forms.where((x) => x.id == form.id).firstOrNull;
    if (existing != null) {
      s.forms[s.forms.indexOf(existing)] = form;
    }
    await s.saveForm(form);
    if (mounted) popSelf(context, true);
  }

  Widget _datePart(BuildContext context, TextEditingController c, List<String> opts) {
    final p = AppPalette.of(context);
    return InkWell(
      onTap: () async {
        final r = await pickFromList(context, title: 'اختر', options: opts, selected: c.text);
        if (r != null) setState(() => c.text = r);
      },
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: p.surf,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(c.text, textDirection: TextDirection.ltr, style: txt(13.5, p.ink)),
            ),
            AppIcon('down', color: p.mut, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _year(BuildContext context, TextEditingController c) {
    final p = AppPalette.of(context);
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      maxLength: 4,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: txt(FS.data, p.ink, w: FontWeight.w600),
      cursorColor: p.goldt,
      decoration: InputDecoration(
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: p.surf,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.gold, width: 1.5),
        ),
      ),
    );
  }

  Widget _dgroup(BuildContext context, String lab, TextEditingController d, TextEditingController m, TextEditingController y) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lab, style: txt(FS.cap, p.ink, w: FontWeight.w600)),
        const Gap(4),
        Row(
          children: [
            Expanded(flex: 4, child: _datePart(context, d, [for (var i = 1; i <= 31; i++) '$i'])),
            const Gap(4),
            Expanded(flex: 4, child: _datePart(context, m, [for (var i = 1; i <= 12; i++) '$i'])),
            const Gap(4),
            Expanded(flex: 5, child: _year(context, y)),
          ],
        ),
      ],
    );
  }

  /// اختيار نوع الضريبة لنماذج السداد والطعن والنماذج الحرة: لمسة = نوع واحد، ضغط مطوّل = اختيار متعدد.
  Widget _taxPicker(BuildContext context, List<String> options) {
    final p = AppPalette.of(context);
    final e = fc.err('tax');
    void tap(String t) => setState(() {
      if (multiTax) {
        if (taxSel.contains(t)) {
          if (taxSel.length > 1) taxSel.remove(t);
        } else {
          taxSel.add(t);
        }
      } else {
        taxSel = {t};
      }
    });
    void hold(String t) => setState(() {
      multiTax = true;
      taxSel.add(t);
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('نوع الضريبة', style: txt(FS.meta, e != null ? p.red : p.ink, w: FontWeight.w600))),
            if (multiTax)
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() {
                  multiTax = false;
                  if (taxSel.length > 1) taxSel = {taxSel.first};
                }),
                child: Pill('اختيار متعدد · إلغاء', icon: 'x', bg: p.golds, fg: p.goldt),
              ),
          ],
        ),
        const Gap(6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in options)
              Semantics(
                button: true,
                selected: taxSel.contains(t),
                child: GestureDetector(
                  onTap: () => tap(t),
                  onLongPress: () => hold(t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: taxSel.contains(t) ? p.ch : p.surf,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: taxSel.contains(t) ? p.gold : p.line, width: taxSel.contains(t) ? 1.5 : 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (taxSel.contains(t)) ...[AppIcon('check', color: p.gold, size: 14, weight: 2.4), const Gap(6)],
                        Text(t, style: txt(FS.body, taxSel.contains(t) ? p.onch : p.ink, w: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const Gap(4),
        if (e != null)
          Text(e, style: txt(FS.cap, p.red, w: FontWeight.w600))
        else
          Text(multiTax ? 'المس الأنواع لإضافتها أو إزالتها من النموذج' : 'اضغط مطولاً على نوع لاختيار أكثر من نوع ضريبة', style: txt(FS.cap, p.mut)),
      ],
    );
  }

  /// نوع الضريبة الثابت للنموذج حسب الكتالوج (19 أرباح تجارية، 38 كسب عمل، ...). فارغ = يُختار.
  String _fixedTax(AppState s) {
    if (!form.isForm) return '';
    final k = s.kinds.where((k) => k.category == kCatForm && k.name == form.name).firstOrNull;
    return k?.taxType ?? (isEdit ? '' : widget.kind.taxType);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId)!;
    final fixedTax = _fixedTax(s);
    final lockName = form.isRuling || form.isForm;
    // أنواع الملف، ومعها ضريبة الدمغة دائماً (نماذج السداد مثل 3 و3/1 قد تصدر عنها ولو لم تُسجَّل في الملف)،
    // وأي نوع محفوظ على النموذج نفسه.
    final taxOptions = <String>{...file.typeNames, kStampTax, ...form.taxList}.toList();
    final curDays = s.canManage ? parseDays(days.text) : form.days;
    final due = noticeSet && curDays > 0 ? s.calendar.fromNotice(form.noticeDate, curDays) : null;
    final catWord = form.isRuling
        ? 'الحكم'
        : form.isDecision
        ? 'القرار'
        : 'النموذج';
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: form.name, sub: 'ملف ${file.codeLabel} · ${file.title}'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppField(
                        label: form.isRuling ? 'درجة الحكم' : 'نوع $catWord',
                        value: form.name,
                        dropdown: !lockName,
                        lock: lockName,
                        compact: true,
                        onTap: lockName
                            ? () {}
                            : () async {
                                final kinds = s.kindsOf(form.category);
                                final r = await pickFromList(context, title: 'نوع $catWord', options: kinds.map((k) => k.name).toList(), selected: form.name);
                                if (r != null) {
                                  final k = kinds.firstWhere((k) => k.name == r);
                                  setState(() {
                                    form.name = k.name;
                                    form.days = k.days;
                                    days.text = daysField(k.days);
                                    if (k.court.isNotEmpty) form.court = k.court;
                                    if (file.typeNames.contains(k.taxType)) form.taxType = k.taxType;
                                  });
                                }
                              },
                      ),
                    ),
                    if (fixedTax.isNotEmpty || (!form.isForm && taxOptions.isNotEmpty)) ...[
                      const Gap(8),
                      Expanded(
                        child: AppField(
                          label: 'نوع الضريبة',
                          value: fixedTax.isNotEmpty ? fixedTax : form.taxType,
                          dropdown: fixedTax.isEmpty,
                          lock: fixedTax.isNotEmpty,
                          compact: true,
                          onTap: fixedTax.isNotEmpty
                              ? () {}
                              : () async {
                                  final r = await pickFromList(context, title: 'نوع الضريبة', options: taxOptions, selected: form.taxType);
                                  if (r != null) setState(() => form.taxType = r);
                                },
                        ),
                      ),
                    ],
                  ],
                ),
                const Gap(10),
                if (form.isForm && fixedTax.isEmpty && taxOptions.isNotEmpty) ...[
                  fc.wrap('tax', _taxPicker(context, taxOptions)),
                  const Gap(10),
                ],
                if (form.isForm) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text('طريقة الملف', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                      ),
                      Text('حسب نوع الملف: ${file.combined ? 'مدمجة' : 'غير مدمجة'}', style: txt(FS.cap, p.mut)),
                    ],
                  ),
                  const Gap(6),
                  Seg(options: file.combined ? const ['ساب', 'ورقي'] : const ['ورقي'], selected: form.sap && file.combined ? 'ساب' : 'ورقي', onChanged: (v) => setState(() => form.sap = v == 'ساب')),
                  const Gap(10),
                ],
                if (form.hasPeriod) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text('الفترة (السنوات)', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                      ),
                      Text('يوم / شهر / سنة', style: txt(FS.cap, p.mut)),
                    ],
                  ),
                  const Gap(6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _dgroup(context, 'من', fromD, fromM, fromY)),
                      const Gap(8),
                      Expanded(child: _dgroup(context, 'إلى', toD, toM, toY)),
                    ],
                  ),
                  const Gap(4),
                  fc.err('period') != null ? fc.wrap('period', Text(fc.err('period')!, style: txt(FS.cap, p.red, w: FontWeight.w600))) : Text('السنة 4 أرقام بحد أقصى · اليوم والشهر من السنة المالية ويُعدَّلان', style: txt(FS.cap, p.mut)),
                  const Gap(10),
                ],
                if (form.isForm) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(label: 'رقم الصادر من المأمورية', controller: outNo, compact: true, keyboard: TextInputType.number, ltr: true),
                      ),
                      const Gap(8),
                      Expanded(
                        child: AppField(
                          label: 'تاريخ الصادر من المأمورية',
                          icon: 'cal',
                          dropdown: true,
                          compact: true,
                          value: form.outgoingDate == null ? '' : wdm(form.outgoingDate!),
                          placeholder: '[التاريخ]',
                          onTap: () async {
                            final r = await pickDate(context, initial: form.outgoingDate);
                            if (r != null) setState(() => form.outgoingDate = r);
                          },
                        ),
                      ),
                    ],
                  ),
                ] else if (form.isDecision) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(label: 'رقم القرار', controller: decNo, compact: true, ltr: true),
                      ),
                      const Gap(8),
                      Expanded(
                        child: AppField(
                          label: 'تاريخ الصدور',
                          icon: 'cal',
                          dropdown: true,
                          compact: true,
                          value: form.issueDate == null ? '' : wdm(form.issueDate!),
                          placeholder: '[التاريخ]',
                          onTap: () async {
                            final r = await pickDate(context, initial: form.issueDate);
                            if (r != null) setState(() => form.issueDate = r);
                          },
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // المحكمة تتبع درجة الحكم المختارة من الخارج تلقائياً، ولا تُعدَّل هنا.
                  AppField(label: 'المحكمة', icon: 'scale', compact: true, value: form.court, lock: true, onTap: () {}),
                  const Gap(10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(label: 'رقم الدائرة', controller: circuit, compact: true, ltr: true),
                      ),
                      const Gap(8),
                      Expanded(
                        child: AppField(label: 'رقم الدعوى', controller: caseNo, compact: true, keyboard: TextInputType.number, ltr: true),
                      ),
                      const Gap(8),
                      Expanded(
                        child: fc.wrap('jYear', AppField(label: 'السنة القضائية', controller: jYear, compact: true, keyboard: TextInputType.number, digitsOnly: true, maxLength: 4, ltr: true, mic: false, error: fc.err('jYear'))),
                      ),
                    ],
                  ),
                ],
                const Gap(10),
                fc.wrap('notice', AppField(
                  label: form.baseDateLabel,
                  required: true,
                  icon: 'cal',
                  dropdown: true,
                  compact: true,
                  labelColor: p.goldt,
                  value: noticeSet ? wdmy(form.noticeDate) : '',
                  placeholder: 'اختر التاريخ (إلزامي)',
                  error: err,
                  onTap: () async {
                    final r = await pickDate(context, initial: form.noticeDate, last: today().add(const Duration(days: 30)));
                    if (r != null)
                      setState(() {
                        form.noticeDate = r;
                        noticeSet = true;
                        err = null;
                      });
                  },
                )),
                const Gap(6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(color: p.golds, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon('info', color: p.goldt, size: 15, weight: 2),
                      const Gap(6),
                      Expanded(
                        child: Text('${form.baseDateLabel} هو التاريخ اللي يبدأ منه احتساب ميعاد الطعن', style: txt(FS.meta, p.goldt, w: FontWeight.w600, height: 1.5)),
                      ),
                    ],
                  ),
                ),
                const Gap(10),
                if (form.isRuling) AppField(label: 'منطوق الحكم', controller: verdict, multiline: true, minLines: 2, compact: true) else fc.wrap('impact', AppField(label: 'الأثر المالي (بالجنيه)', controller: impact, compact: true, keyboard: TextInputType.number, ltr: true, error: fc.err('impact'))),
                const Gap(10),
                AppField(label: s.canManage ? 'مدة الطعن بالأيام (تعديل للمالك ومدير المكتب)' : 'مدة الطعن', controller: s.canManage ? days : null, value: s.canManage ? null : daysText(form.days), lock: !s.canManage, onTap: s.canManage ? null : () {}, keyboard: TextInputType.number, digitsOnly: true, maxLength: 4, ltr: true, mic: false, compact: true, onChanged: (_) => setState(() {})),
                if (s.canManage) ...[const Gap(4), Text('صفر = غير قابل للطعن · فارغ = بلا ميعاد طعن · يُعاد حساب الميعاد عند التعديل', style: txt(FS.cap, p.mut))],
                const Gap(10),
                if (curDays > 0)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(18)),
                    child: Row(
                      children: [
                        Ring(days: due == null ? curDays : daysLeft(due.effective).clamp(0, 999), total: curDays, color: p.gold, track: p.ch2, textColor: p.onch),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('ميعاد الطعن · ${daysCount(curDays)} من ${form.baseDateLabel} (يُحسب تلقائياً)', style: txt(FS.cap, p.onch2)),
                              const Gap(3),
                              Text(due == null ? 'اختر التاريخ لحساب آخر ميعاد' : 'آخر ميعاد: ${wdmy(due.effective)}', style: txt(FS.sub, p.onch, w: FontWeight.w700)),
                              if (due != null && due.extended) ...[const Gap(3), ExtBadge('اتمد من ${wdm(due.original)} إلى ${wdm(due.effective)}')],
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  NoteBox(icon: 'lock', text: curDays == 0 ? (form.isRuling ? 'حكم نهائي غير قابل للطعن' : 'غير قابل للطعن، ولا يُحسب له ميعاد ولا تنبيه') : 'بلا ميعاد طعن، ولا يُحسب له ميعاد ولا تنبيه', bg: p.ch, fg: p.onch),
                const Gap(10),
                if (curDays > 0) NoteBox(text: form.isRuling && form.court == kCourtAdmin ? 'الطعن على حكم القضاء الإداري خلال $curDays يوماً من تاريخ جلسة الحكم، مع تنبيه قبل الميعاد بأسبوع وبـ3 أيام وفي آخر يوم' : 'تنبيه قبل الميعاد بأسبوع وبـ3 أيام وفي آخر يوم'),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(isEdit ? 'حفظ التعديل' : 'حفظ $catWord', icon: 'check', onTap: _save),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}
