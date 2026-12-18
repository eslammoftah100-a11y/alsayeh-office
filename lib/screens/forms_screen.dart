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
  late String filter = widget.initialFilter;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId);
    final ids = s.visibleFiles.map((f) => f.id).toSet();
    var list = s.forms.where((f) => ids.contains(f.fileId) && (widget.fileId == null || f.fileId == widget.fileId)).toList();
    if (filter == 'مواعيد تقترب') list = list.where((f) => !f.done).toList();
    if (filter == 'قرارات اللجان') list = list.where((f) => f.isDecision).toList();
    if (filter == 'تم الطعن') list = list.where((f) => f.done).toList();
    list.sort((a, b) => a.done != b.done ? (a.done ? 1 : -1) : s.formDue(a).effective.compareTo(s.formDue(b).effective));
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(children: [
        TopHeader(
          title: file != null ? 'النماذج والقرارات' : 'النماذج والمواعيد',
          sub: file != null ? 'ملف ${file.code} · ${file.title}' : 'مرتبة حسب أقرب ميعاد',
          showBack: widget.standalone || file != null,
          right: [HBtn(icon: 'export', label: 'تصدير المواعيد', onTap: () => showExportSheet(context, formsReport(s, list)))],
          extra: FilterChips(options: const ['مواعيد تقترب', 'قرارات اللجان', 'كل النماذج', 'تم الطعن'], selected: filter, onChanged: (v) => setState(() => filter = v)),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
            if (list.isEmpty) const EmptyState(text: 'لا توجد نماذج أو قرارات هنا', icon: 'cal'),
            for (final f in list) ...[FormCard(form: f), const Gap(10)],
          ]),
        ),
        BottomActions(children: [
          PBtn('تسجيل نموذج أو قرار', icon: 'plus', onTap: () async {
            final f = file ?? await chooseFile(context, taxOnly: true, title: 'تسجيل نموذج لأي ملف؟');
            if (f != null && context.mounted) pushFull(context, AddFormTypeScreen(fileId: f.id));
          }),
        ]),
      ]),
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
    final d = s.formDue(f);
    final left = daysLeft(d.effective);
    final file = s.file(f.fileId);
    Widget lead;
    if (f.done) {
      lead = const DoneDot(size: 52);
    } else if (left < 0) {
      lead = LateDot(days: -left, size: 52);
    } else {
      lead = Ring(days: left, total: f.days, color: urgencyColor(p, left), size: 52);
    }
    return AppCard(
      opacity: f.done ? 0.75 : 1,
      border: (!f.done && left < 0) ? Border.all(color: p.red, width: 1.5) : null,
      onTap: () => showFormDetail(context, f),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          lead,
          const Gap(12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}', style: txt(FS.data, p.ink, w: FontWeight.w600)),
              Text('ملف ${file?.code} · ${file?.title}${f.isDecision && f.decisionNo.isNotEmpty ? ' · قرار رقم ${f.decisionNo}' : ''}', style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (d.extended && !f.done) ...[const Gap(3), ExtBadge(f.manualDue != null ? 'مد الميعاد إلى ${wdm(d.effective)}' : 'اتمد من ${wdm(d.original)} إلى ${wdm(d.effective)}')],
            ]),
          ),
        ]),
        const Gap(8),
        Divider(color: p.line, height: 1),
        const Gap(8),
        Row(children: [
          Expanded(child: Kv(f.isDecision ? 'تاريخ الإعلان' : 'تاريخ العلم', dm(f.noticeDate))),
          Expanded(child: Kv('آخر ميعاد', wdm(d.effective), vColor: !f.done && left < 0 ? p.red : null)),
          Expanded(child: Kv('الأثر المالي', f.impact.isEmpty ? '' : '${f.impact}${RegExp(r'^[0-9,.]+$').hasMatch(f.impact) ? ' ج' : ''}')),
        ]),
      ]),
    );
  }
}

/// تفاصيل النموذج: تم الطعن، مد الميعاد، تعديل، حذف.
Future<void> showFormDetail(BuildContext context, TaxForm f) {
  final s = context.read<AppState>();
  final file = s.file(f.fileId);
  return showAppSheet(context, title: '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}', sub: 'ملف ${file?.code} · ${file?.title}', children: (c) {
    final p = AppPalette.of(c);
    final d = s.formDue(f);
    final creator = s.member(f.createdBy);
    return [
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Wrap(runSpacing: 10, children: [
          for (final kv in [
            (f.isDecision ? 'تاريخ الإعلان' : 'تاريخ العلم', wdmy(f.noticeDate)),
            ('آخر ميعاد', wdmy(d.effective)),
            ('مدة الطعن', '${f.days} يوماً'),
            if (!f.isDecision) ('طريقة الملف', f.sap ? 'ساب' : 'ورقي'),
            if (f.periodFrom.isNotEmpty || f.periodTo.isNotEmpty) ('الفترة', '${f.periodFrom} ← ${f.periodTo}'),
            if (f.outgoingNo.isNotEmpty) ('رقم الصادر', f.outgoingNo),
            if (f.outgoingDate != null) ('تاريخ الصادر', dmy(f.outgoingDate!)),
            if (f.isDecision && f.decisionNo.isNotEmpty) ('رقم القرار', f.decisionNo),
            if (f.issueDate != null) ('تاريخ الصدور', dmy(f.issueDate!)),
            ('الأثر المالي', f.impact),
            if (creator != null) ('سجّله', creator.name),
            if (f.extendedBy != null) ('مد الميعاد', s.member(f.extendedBy)?.name ?? ''),
          ])
            SizedBox(width: (MediaQuery.sizeOf(c).width - 70) / 2, child: Kv(kv.$1, kv.$2)),
        ]),
      ),
      if (d.extended && f.manualDue == null) ExtBadge('آخر يوم ${wdm(d.original)} يوافق عطلة، والميعاد اتمد لـ${wdm(d.effective)}'),
      if (f.done) NoteBox(icon: 'check', text: 'تم الطعن${f.doneNote.isNotEmpty ? ' · ${f.doneNote}' : ''}', bg: p.wab, fg: p.wai),
      Row(children: [
        Expanded(
          flex: 14,
          child: PBtn(f.done ? 'إعادة فتح' : 'تم الطعن', icon: 'check', goldBorder: true, onTap: () async {
            f.done = !f.done;
            await s.saveForm(f);
            if (c.mounted) Navigator.pop(c);
          }),
        ),
        const Gap(8),
        Expanded(
          flex: 10,
          child: OBtn('مد الميعاد', icon: 'cal', onTap: () async {
            final r = await pickDate(c, initial: d.effective, first: f.noticeDate, help: 'المد الرسمي المعلن');
            if (r == null) return;
            f.manualDue = r;
            f.extendedBy = s.me?.id;
            await s.saveForm(f);
            if (c.mounted) Navigator.pop(c);
          }),
        ),
      ]),
      Text('«مد الميعاد» للمد الرسمي المعلن، ويُسجَّل من مدّه ولأي تاريخ', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
      Row(children: [
        if (file != null) Expanded(child: OBtn('فتح الملف', onTap: () {
          Navigator.pop(c);
          push(context, FileScreen(fileId: file.id));
        })),
        if (file != null) const Gap(8),
        Expanded(child: OBtn('تعديل', icon: 'edit', onTap: () {
          Navigator.pop(c);
          pushFull(context, AddFormScreen(fileId: f.fileId, kind: FormKind(f.name, f.days, decision: f.isDecision, taxType: f.taxType), formId: f.id));
        })),
        if (s.canManage) ...[
          const Gap(8),
          IBtn(icon: 'trash', label: 'حذف', bg: p.redSoft, fg: p.red, onTap: () async {
            if (await confirm(c, 'حذف ${f.name}؟', 'سيُحذف من المواعيد نهائياً.', yes: 'حذف', danger: true)) {
              await s.deleteForm(f);
              if (c.mounted) Navigator.pop(c);
            }
          }),
        ],
      ]),
    ];
  });
}

/// تسجيل نموذج: اختيار النوع.
class AddFormTypeScreen extends StatefulWidget {
  const AddFormTypeScreen({super.key, required this.fileId});
  final String fileId;
  @override
  State<AddFormTypeScreen> createState() => _AddFormTypeScreenState();
}

class _AddFormTypeScreenState extends State<AddFormTypeScreen> {
  FormKind? sel;

  @override
  void initState() {
    super.initState();
    final f = context.read<AppState>().file(widget.fileId);
    sel = kFormKinds.firstWhere((k) => f?.typeNames.contains(k.taxType) ?? false, orElse: () => kFormKinds.first);
  }

  Widget _row(BuildContext context, FormKind k) {
    final p = AppPalette.of(context);
    final on = sel?.name == k.name;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: on ? p.golds : p.surf,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? p.gold : p.line, width: on ? 1.5 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => sel = k),
          onDoubleTap: () => pushFull(context, AddFormScreen(fileId: widget.fileId, kind: k)),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(children: [
              Container(width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? p.gold : const Color(0xFFB8B8B2), width: on ? 6 : 1.5))),
              const Gap(10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k.name, style: txt(13.5, p.ink, w: FontWeight.w600)), Text(k.subtitle, style: txt(FS.cap, p.mut))])),
              Pill('${k.days} يوماً', bg: k.days == 60 ? p.ch : p.chip, fg: k.days == 60 ? p.gold : p.ink),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(widget.fileId)!;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(children: [
        TopHeader(title: 'تسجيل نموذج', sub: 'ملف ${f.code} · ${f.title}'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const SectionTitle('نوع النموذج', size: FS.sub),
            Text('قائمة مبدئية، وتقدر تضيف نوع باسم حر', style: txt(FS.meta, p.mut)),
            const Gap(10),
            for (final k in kFormKinds) _row(context, k),
            DashedButton(text: 'نموذج آخر باسم حر', onTap: () async {
              final n = await askText(context, title: 'نموذج باسم حر', label: 'اسم النموذج');
              if (n != null && context.mounted) pushFull(context, AddFormScreen(fileId: f.id, kind: FormKind(n, 30)));
            }),
            const Gap(16),
            const SectionTitle('قرارات اللجان', size: FS.sub),
            Text('رقم القرار وتاريخ صدوره وإعلانه', style: txt(FS.meta, p.mut)),
            const Gap(10),
            for (final k in kDecisionKinds) _row(context, k),
          ]),
        ),
        BottomActions(children: [
          PBtn('التالي', onTap: sel == null ? null : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AddFormScreen(fileId: f.id, kind: sel!)))),
          OBtn('إلغاء', onTap: () => Navigator.pop(context)),
        ]),
      ]),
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
  late final TextEditingController outNo, impact, decNo, fromD, fromM, fromY, toD, toM, toY;
  bool noticeSet = false;
  String? err;
  bool isEdit = false;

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
            isDecision: widget.kind.decision,
            name: widget.kind.name,
            days: widget.kind.days,
            taxType: file.typeNames.contains(widget.kind.taxType) ? widget.kind.taxType : (file.typeNames.isNotEmpty ? file.typeNames.first : ''),
            sap: file.combined && (file.taxTypes.where((t) => t.name == widget.kind.taxType).firstOrNull?.sap ?? true),
            noticeDate: today(),
            createdBy: s.me?.id ?? '',
          );
    noticeSet = isEdit;
    outNo = TextEditingController(text: form.outgoingNo);
    impact = TextEditingController(text: form.impact);
    decNo = TextEditingController(text: form.decisionNo);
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
    if (!noticeSet) {
      setState(() => err = form.isDecision ? 'تاريخ الإعلان إلزامي' : 'تاريخ العلم إلزامي، ومنه يبدأ احتساب ميعاد الطعن');
      return;
    }
    final s = context.read<AppState>();
    form
      ..outgoingNo = outNo.text.trim()
      ..impact = impact.text.trim()
      ..decisionNo = decNo.text.trim()
      ..periodFrom = form.isDecision ? '' : '${fromD.text}/${fromM.text}/${fromY.text}'
      ..periodTo = form.isDecision ? '' : '${toD.text}/${toM.text}/${toY.text}';
    final existing = s.forms.where((x) => x.id == form.id).firstOrNull;
    if (existing != null) {
      s.forms[s.forms.indexOf(existing)] = form;
    }
    await s.saveForm(form);
    if (mounted) Navigator.pop(context);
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
        decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.line)),
        child: Row(children: [Expanded(child: Text(c.text, textDirection: TextDirection.ltr, style: txt(13.5, p.ink))), AppIcon('down', color: p.mut, size: 14)]),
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
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: p.gold, width: 1.5)),
      ),
    );
  }

  Widget _dgroup(BuildContext context, String lab, TextEditingController d, TextEditingController m, TextEditingController y) {
    final p = AppPalette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(lab, style: txt(FS.cap, p.ink, w: FontWeight.w600)),
      const Gap(4),
      Row(children: [
        Expanded(flex: 4, child: _datePart(context, d, [for (var i = 1; i <= 31; i++) '$i'])),
        const Gap(4),
        Expanded(flex: 4, child: _datePart(context, m, [for (var i = 1; i <= 12; i++) '$i'])),
        const Gap(4),
        Expanded(flex: 5, child: _year(context, y)),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId)!;
    final due = noticeSet ? s.calendar.fromNotice(form.noticeDate, form.days) : null;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(children: [
        TopHeader(title: form.name, sub: 'ملف ${file.code} · ${file.title}'),
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                child: AppField(label: form.isDecision ? 'نوع القرار' : 'نوع النموذج', value: form.name, dropdown: true, compact: true, onTap: () async {
                  final kinds = form.isDecision ? kDecisionKinds : kFormKinds;
                  final r = await pickFromList(context, title: form.isDecision ? 'نوع القرار' : 'نوع النموذج', options: kinds.map((k) => k.name).toList(), selected: form.name);
                  if (r != null) {
                    final k = kinds.firstWhere((k) => k.name == r);
                    setState(() {
                      form.name = k.name;
                      form.days = k.days;
                      if (file.typeNames.contains(k.taxType)) form.taxType = k.taxType;
                    });
                  }
                }),
              ),
              if (file.typeNames.isNotEmpty) ...[
                const Gap(8),
                Expanded(
                  child: AppField(label: 'نوع الضريبة', value: form.taxType, dropdown: true, compact: true, onTap: () async {
                    final r = await pickFromList(context, title: 'نوع الضريبة', options: file.typeNames, selected: form.taxType);
                    if (r != null) setState(() => form.taxType = r);
                  }),
                ),
              ],
            ]),
            const Gap(10),
            if (!form.isDecision) ...[
              Row(children: [Expanded(child: Text('طريقة الملف', style: txt(FS.meta, p.ink, w: FontWeight.w600))), Text('حسب نوع الملف: ${file.combined ? 'مدمجة' : 'غير مدمجة'}', style: txt(FS.cap, p.mut))]),
              const Gap(6),
              Seg(options: file.combined ? const ['ساب', 'ورقي'] : const ['ورقي'], selected: form.sap && file.combined ? 'ساب' : 'ورقي', onChanged: (v) => setState(() => form.sap = v == 'ساب')),
              const Gap(10),
              Row(children: [Expanded(child: Text('الفترة (السنوات)', style: txt(FS.meta, p.ink, w: FontWeight.w600))), Text('يوم / شهر / سنة', style: txt(FS.cap, p.mut))]),
              const Gap(6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _dgroup(context, 'من', fromD, fromM, fromY)), const Gap(8), Expanded(child: _dgroup(context, 'إلى', toD, toM, toY))]),
              const Gap(4),
              Text('السنة 4 أرقام بحد أقصى · اليوم والشهر من السنة المالية ويُعدَّلان', style: txt(FS.cap, p.mut)),
              const Gap(10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: AppField(label: 'رقم الصادر من المأمورية', controller: outNo, compact: true, keyboard: TextInputType.number, ltr: true)),
                const Gap(8),
                Expanded(
                  child: AppField(label: 'تاريخ الصادر من المأمورية', icon: 'cal', dropdown: true, compact: true, value: form.outgoingDate == null ? '' : wdm(form.outgoingDate!), placeholder: '[التاريخ]', onTap: () async {
                    final r = await pickDate(context, initial: form.outgoingDate);
                    if (r != null) setState(() => form.outgoingDate = r);
                  }),
                ),
              ]),
            ] else ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: AppField(label: 'رقم القرار', controller: decNo, compact: true, ltr: true)),
                const Gap(8),
                Expanded(
                  child: AppField(label: 'تاريخ الصدور', icon: 'cal', dropdown: true, compact: true, value: form.issueDate == null ? '' : wdm(form.issueDate!), placeholder: '[التاريخ]', onTap: () async {
                    final r = await pickDate(context, initial: form.issueDate);
                    if (r != null) setState(() => form.issueDate = r);
                  }),
                ),
              ]),
            ],
            const Gap(10),
            AppField(
              label: form.isDecision ? 'تاريخ الإعلان' : 'تاريخ العلم',
              icon: 'cal',
              dropdown: true,
              compact: true,
              labelColor: p.goldt,
              value: noticeSet ? wdmy(form.noticeDate) : '',
              placeholder: 'اختر التاريخ (إلزامي)',
              error: err,
              onTap: () async {
                final r = await pickDate(context, initial: form.noticeDate, last: today().add(const Duration(days: 30)));
                if (r != null) setState(() {
                  form.noticeDate = r;
                  noticeSet = true;
                  err = null;
                });
              },
            ),
            const Gap(6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(color: p.golds, borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [AppIcon('info', color: p.goldt, size: 15, weight: 2), const Gap(6), Expanded(child: Text(form.isDecision ? 'تاريخ الإعلان هو التاريخ اللي يبدأ منه احتساب الميعاد' : 'تاريخ العلم هو التاريخ اللي يبدأ منه احتساب ميعاد الطعن', style: txt(FS.meta, p.goldt, w: FontWeight.w600, height: 1.5)))]),
            ),
            const Gap(10),
            AppField(label: 'الأثر المالي (بالجنيه)', controller: impact, compact: true, keyboard: TextInputType.number, ltr: true),
            const Gap(10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                Ring(days: due == null ? form.days : daysLeft(due.effective).clamp(0, 999), total: form.days, color: p.gold, track: p.ch2, textColor: p.onch),
                const Gap(12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${form.isDecision ? 'الميعاد' : 'ميعاد الطعن'} · ${form.days} يوماً من ${form.isDecision ? 'تاريخ الإعلان' : 'تاريخ العلم'} (يُحسب تلقائياً)', style: txt(FS.cap, p.onch2)),
                    const Gap(3),
                    Text(due == null ? 'اختر التاريخ لحساب آخر ميعاد' : 'آخر ميعاد: ${wdmy(due.effective)}', style: txt(FS.sub, p.onch, w: FontWeight.w700)),
                    if (due != null && due.extended) ...[const Gap(3), ExtBadge('اتمد من ${wdm(due.original)} إلى ${wdm(due.effective)}')],
                  ]),
                ),
              ]),
            ),
            const Gap(10),
            const NoteBox(text: 'تنبيه قبل الميعاد بأسبوع وبـ3 أيام وفي آخر يوم'),
          ]),
        ),
        BottomActions(children: [PBtn(isEdit ? 'حفظ التعديل' : 'حفظ النموذج', icon: 'check', onTap: _save), OBtn('إلغاء', onTap: () => Navigator.pop(context))]),
      ]),
    );
  }
}
