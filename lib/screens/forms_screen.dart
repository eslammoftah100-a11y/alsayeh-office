import '../core/platform.dart';
import '../widgets/law6_badge.dart';
import '../widgets/desktop.dart';
import 'package:flutter/services.dart';

import 'v121_screens.dart';
import 'request_screens.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/permissions.dart';
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../logic/search.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll, kUndoNever;
import 'file_screen.dart';
import 'docs_screen.dart';
import 'tasks_screen.dart';

/// النماذج والمواعيد (تبويب «المواعيد» أو نماذج ملف واحد).
class FormsScreen extends StatefulWidget {
  const FormsScreen({
    super.key,
    this.fileId,
    this.initialFilter = 'كل النماذج',
    this.standalone = false,
  });
  final String? fileId;
  final String initialFilter;
  final bool standalone;
  @override
  State<FormsScreen> createState() => _FormsScreenState();
}

class _FormsScreenState extends State<FormsScreen> {
  late String filter = widget.fileId != null ? 'الكل' : widget.initialFilter;
  final _q = TextEditingController();

  // ترتيب الأقسام (قراره 2026-12-21): كل النماذج افتراضياً، ثم مواعيد تقترب، ثم الأحكام والقرارات ونماذج الفحص؛
  // والسحب يميناً ويساراً ينقل بينها.
  static const _mainTabs = [
    'كل النماذج',
    'مواعيد تقترب',
    'أحكام المحاكم',
    'قرارات اللجان',
    'نماذج الفحص',
    'تم الطعن',
  ];
  static const _fileTabs = ['الكل', 'مواعيد تقترب', 'تم الطعن'];

  // 1.15: تقليب صفحات حقيقي؛ الصفحة كلها تتبع الإصبع وتنزلق بسلاسة، والشريحة فوق تتبعها.
  late final PageController _pages = PageController(
    initialPage: (_tabs.indexOf(filter)).clamp(0, _tabs.length - 1),
  );
  List<String> get _tabs => widget.fileId != null ? _fileTabs : _mainTabs;

  @override
  void dispose() {
    _pages.dispose();
    _q.dispose();
    super.dispose();
  }

  void _goTo(String v) {
    final i = _tabs.indexOf(v);
    if (i < 0) return;
    setState(() => filter = v);
    _pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  List<TaxForm> _listFor(AppState s, String filter) {
    final ids = s.visibleFiles.map((f) => f.id).toSet();
    var list = s.forms
        .where(
          (f) =>
              ids.contains(f.fileId) &&
              (widget.fileId == null || f.fileId == widget.fileId),
        )
        .toList();
    if (filter == 'مواعيد تقترب')
      list = list.where((f) => !f.done && f.appealable).toList();
    if (filter == 'قرارات اللجان')
      list = list.where((f) => f.isDecision).toList();
    if (filter == 'أحكام المحاكم')
      list = list.where((f) => f.isRuling).toList();
    if (filter == 'نماذج الفحص') list = list.where((f) => f.isExam).toList();
    if (filter == 'تم الطعن')
      list = list.where((f) => f.done && !f.isExam).toList();
    final q = _q.text.trim();
    if (q.isNotEmpty) {
      list = list.where((f) {
        final fl = s.file(f.fileId);
        return [
              f.name,
              f.decisionNo,
              f.outgoingNo,
              f.caseNo,
              f.court,
              f.taxType,
              fl?.title ?? '',
            ].any((h) => textMatches(h, q)) ||
            (fl != null && digitsOf(q).length >= 2 && digitsMatch(fl.regNo, q));
      }).toList();
    }
    int rank(TaxForm f) => f.done ? 2 : (f.appealable ? 0 : 1);
    list.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      return a.appealable && b.appealable
          ? s.formDue(a).effective.compareTo(s.formDue(b).effective)
          : b.noticeDate.compareTo(a.noticeDate);
    });
    return list;
  }

  static final _sections = [
    (kCatForm, categoryLabel(kCatForm), 'doc'),
    (kCatExam, categoryLabel(kCatExam), 'search'),
    (kCatDecision, categoryLabel(kCatDecision), 'scale'),
    (kCatRuling, categoryLabel(kCatRuling), 'scale'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId);
    final list = _listFor(s, filter);
    final perFile = file != null;
    final canAdd = !(file?.archived ?? false) && s.canAny(['forms.add', 'exams.add', 'decisions.add', 'rulings.add']);
    Future<void> add() async {
      final f = file ?? await chooseFile(context, taxOnly: true, title: 'التسجيل لأي ملف؟');
      if (f != null && context.mounted) pushFull(context, AddFormTypeScreen(fileId: f.id));
    }

    return SearchScope(query: _q.text, section: 'forms', child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: isDesktop
                ? '${perFile ? (filter == 'الكل' ? 'النماذج والقرارات والأحكام' : filter) : (filter == 'كل النماذج' ? 'النماذج والمواعيد' : filter)} (${list.length})'
                : (perFile ? 'النماذج والقرارات والأحكام' : 'النماذج والمواعيد'),
            sub: perFile
                ? 'ملف ${file.codeLabel} · ${file.title}'
                : (isDesktop ? null : 'مرتبة حسب أقرب ميعاد · اسحب الصفحة يميناً ويساراً'),
            badge: Law6Badge(file?.id, padding: const EdgeInsets.only(top: 6)),
            showBack: widget.standalone || perFile,
            right: [
              if (!isDesktop && s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير المواعيد',
                  onTap: () => showExportSheet(context, formsReport(s, list)),
                ),
              if (isDesktop && canAdd) AddWord('تسجيل نموذج أو قرار أو حكم', key: const Key('add-form'), onTap: add),
            ],
            extra: isDesktop
                ? HeaderTools(
                    section: 'forms',
                    options: perFile ? _fileTabs : _mainTabs,
                    selected: filter,
                    onChanged: _goTo,
                    controller: _q,
                    hint: 'اسم، رقم قرار أو دعوى، رقم تسجيل',
                    onSearch: (_) => setState(() {}),
                    exportLabel: 'تصدير المواعيد',
                    onExport: s.can('export.lists') ? () => showExportSheet(context, formsReport(s, list)) : null,
                  )
                : FilterChips(
                    options: perFile ? _fileTabs : _mainTabs,
                    selected: filter,
                    onChanged: _goTo,
                  ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _tabs.length,
              onPageChanged: (i) {
                HapticFeedback.selectionClick();
                setState(() => filter = _tabs[i]);
              },
              itemBuilder: (context, pi) {
                final list = _listFor(s, _tabs[pi]);
                return ListView(
                  key: PageStorageKey('forms-${_tabs[pi]}'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  children: [
                    if (!isDesktop) BodySearch(
                      section: 'forms',
                      controller: _q,
                      hint:
                          'بحث في هذا القسم: اسم، رقم قرار أو دعوى، رقم تسجيل',
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!isDesktop) const Gap(12),
                    if (perFile)
                      for (final sec in _sections) ...[
                        SectionTitle(
                          sec.$2,
                          size: FS.sub,
                          trailing: !s.can('${formSection(sec.$1)}.add')
                              ? null
                              : LinkText(
                                  'إضافة',
                                  icon: 'plus',
                                  onTap: () => pushFull(
                                    context,
                                    AddFormTypeScreen(
                                      fileId: file.id,
                                      focus: sec.$1,
                                    ),
                                  ),
                                ),
                        ),
                        const Gap(6),
                        if (!list.any((f) => f.category == sec.$1))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              'لا يوجد ${sec.$2 == 'النماذج'
                                  ? 'نماذج'
                                  : sec.$2 == 'نماذج الفحص'
                                  ? 'نماذج فحص'
                                  : sec.$2 == 'قرارات اللجان'
                                  ? 'قرارات لجان'
                                  : 'أحكام'} مسجلة',
                              style: txt(FS.meta, p.mut),
                            ),
                          ),
                        for (final f in list.where(
                          (f) => f.category == sec.$1,
                        )) ...[FormCard(form: f), const Gap(10)],
                        const Gap(6),
                      ]
                    else ...[
                      if (list.isEmpty)
                        const EmptyState(
                          text: 'لا توجد نماذج أو قرارات أو أحكام هنا',
                          icon: 'cal',
                        ),
                      for (final f in list) ...[
                        FormCard(form: f),
                        const Gap(10),
                      ],
                    ],
                  ],
                );
              },
            ),
          ),
          if (file?.archived ?? false)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: NoteBox(
                icon: 'archive',
                text:
                    'الملف في الأرشيف للعرض فقط. أرجعه من الأرشيف لتسجيل جديد.',
              ),
            )
          else if (!isDesktop && canAdd)
            BottomActions(
              children: [
                PBtn(
                  'تسجيل نموذج أو قرار أو حكم',
                  icon: 'plus',
                  onTap: add,
                ),
              ],
            ),
        ],
      ),
    ));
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
        child: AppIcon(
          f.isRuling ? 'scale' : (f.isExam ? 'search' : 'lock'),
          color: p.gold,
          size: 20,
        ),
      );
    } else if (left < 0) {
      lead = LateDot(days: -left, size: 52);
    } else {
      lead = Ring(
        days: left,
        total: f.days,
        color: urgencyColor(p, left),
        size: 52,
      );
    }
    final ref = f.isExam
        ? [
            if (f.examNotice) 'فحص ${f.examMode}',
            f.sap ? 'ساب' : 'ورقي',
            if (f.examiner.isNotEmpty) 'المأمور: ${f.examiner}',
          ].join(' · ')
        : f.isRuling
        ? [
            if (f.court.isNotEmpty) f.court,
            if (f.caseNo.isNotEmpty)
              'دعوى ${f.caseNo}${f.judicialYear.isNotEmpty ? ' لسنة ${f.judicialYear} ق' : ''}',
          ].join(' · ')
        : [
            if (f.isDecision && f.decisionNo.isNotEmpty)
              'قرار رقم ${f.decisionNo}',
            if (f.done && f.suitNo.isNotEmpty)
              'دعوى ${f.suitNo}${f.suitYear.isNotEmpty ? ' لسنة ${f.suitYear} ق' : ''}',
            if (f.done && f.suitHearing != null)
              'الجلسة ${wdm(f.suitHearing!)}',
          ].join(' · ');
    return PreviewMark(id: 'form-${f.id}', child: AppCard(
      opacity: f.done ? 0.75 : 1,
      border: (d != null && !f.done && left < 0)
          ? Border.all(color: p.red, width: 1.5)
          : null,
      onTap: () => showFormDetail(context, f),
      child: LayoutBuilder(builder: (context, box) {
        final head = Row(
            children: [
              lead,
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // الكمبيوتر: شارة ق6 بجوار الاسم كما في شاشة الملفات.
                    if (isDesktop)
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          HiText(
                            '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
                            style: txt(FS.data, p.ink, w: FontWeight.w600),
                          ),
                          Law6Badge(f.fileId),
                        ],
                      )
                    else
                      Text(
                        '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                    HiText(
                      'ملف ${file?.codeLabel} · ${file?.title}${ref.isNotEmpty ? ' · $ref' : ''}',
                      style: txt(FS.meta, p.mut),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!isDesktop) Law6Badge(f.fileId, left: true, padding: const EdgeInsets.only(top: 4)),
                    if (d != null && d.extended && !f.done) ...[
                      const Gap(3),
                      ExtBadge(
                        f.manualDue != null
                            ? 'مد الميعاد إلى ${wdm(d.effective)}'
                            : 'اتمد من ${wdm(d.original)} إلى ${wdm(d.effective)}',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        final cells = <Widget>[
              Expanded(child: Kv(f.baseDateLabel, dm(f.noticeDate))),
              Expanded(
                child: d == null
                    ? Kv(
                        f.isExam ? 'المهلة' : 'الطعن',
                        f.isExam ? 'بلا مهلة' : daysText(f.days),
                      )
                    : Kv(
                        f.isExam ? 'آخر يوم في المهلة' : 'آخر ميعاد',
                        wdm(d.effective),
                        vColor: !f.done && left < 0 ? p.red : null,
                      ),
              ),
              Expanded(
                child: f.isExam
                    ? Kv(
                        f.examNotice ? 'موعد الفحص' : 'نوع الفحص',
                        f.examNotice
                            ? (f.examDate == null ? '' : wdm(f.examDate!))
                            : (f.sap ? 'ساب' : 'ورقي'),
                      )
                    : f.isRuling
                    ? Kv('المنطوق', f.verdict)
                    : Kv(
                        'الأثر المالي',
                        f.impact.isEmpty
                            ? ''
                            : '${f.impact}${RegExp(r'^[0-9,.]+$').hasMatch(f.impact) ? ' ج' : ''}',
                      ),
              ),
        ];
        // الكمبيوتر العريض: التواريخ بجوار الاسم في سطر واحد بارتفاع سطور العملاء والملفات.
        if (isDesktop && box.maxWidth >= 760) {
          return recordBox(Row(children: [Expanded(flex: 4, child: head), for (final c in cells) c]));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            const Gap(8),
            Divider(color: p.line, height: 1),
            const Gap(8),
            Row(children: cells),
          ],
        );
      }),
    ));
  }
}

/// تفاصيل النموذج أو القرار أو الحكم في صفحة كاملة، وزر «خيارات» أعلى اليسار.
/// [readOnly]: للعضو الذي أُسندت إليه مهمة من هذا السجل (عرض فقط بلا تعديل).
Future<void> showFormDetail(
  BuildContext context,
  TaxForm f, {
  bool readOnly = false,
}) => openPreview(context, FormDetailScreen(formId: f.id, readOnly: readOnly), id: 'form-${f.id}');

/// بيانات السجل كما تظهر في صفحته وفي المهمة المسندة منه.
List<(String, String)> formFacts(AppState s, TaxForm f) {
  final d = f.appealable ? s.formDue(f) : null;
  final creator = s.member(f.createdBy);
  return [
    if (f.isRuling) ...[
      ('المحكمة', f.court),
      ('رقم الدائرة', f.circuit),
      ('رقم الدعوى', f.caseNo),
      ('السنة القضائية', f.judicialYear),
    ],
    if (f.isExam && f.examNotice) ...[
      ('موعد الفحص', f.examDate == null ? '—' : wdmy(f.examDate!)),
      ('نوع الفحص', '${f.examMode} · ${f.sap ? 'ساب' : 'ورقي'}'),
    ],
    if (f.isExam && !f.examNotice) ('نوع الفحص', f.sap ? 'ساب' : 'ورقي'),
    (f.baseDateLabel, wdmy(f.noticeDate)),
    (
      f.isExam ? 'آخر يوم في مهلة المأمورية' : 'آخر ميعاد',
      d == null ? '—' : wdmy(d.effective),
    ),
    (
      f.isExam ? 'مهلة المأمورية' : 'مدة الطعن',
      f.isExam
          ? (f.days > 0 ? daysCount(f.days) : 'بلا مهلة')
          : daysText(f.days),
    ),
    if (f.isForm) ('طريقة الملف', f.sap ? 'ساب' : 'ورقي'),
    if (f.isExam && f.examiner.isNotEmpty) ('المأمور المختص', f.examiner),
    if (f.periodFrom.isNotEmpty || f.periodTo.isNotEmpty)
      ('الفترة', '${f.periodFrom} ← ${f.periodTo}'),
    if (f.outgoingNo.isNotEmpty) ('رقم الصادر', f.outgoingNo),
    if (f.outgoingDate != null) ('تاريخ الصادر', dmy(f.outgoingDate!)),
    if (f.isDecision && f.decisionNo.isNotEmpty) ('رقم القرار', f.decisionNo),
    if (f.issueDate != null) ('تاريخ الصدور', dmy(f.issueDate!)),
    if (!f.isRuling && !f.isExam) ('الأثر المالي', f.impact),
    if (!f.isExam && f.tax.isNotEmpty)
      (
        'الضريبة المستحقة',
        '${f.tax}${RegExp(r'^[0-9,.]+$').hasMatch(f.tax) ? ' ج' : ''}',
      ),
    if (creator != null) ('سجّله', creator.name),
    if (f.extendedBy != null)
      (
        f.isExam ? 'مد مهلة المأمورية' : 'مد الميعاد',
        s.member(f.extendedBy)?.name ?? '',
      ),
  ];
}

/// بطاقة بيانات السجل (للقراءة).
class FormFactsCard extends StatelessWidget {
  const FormFactsCard({super.key, required this.form});
  final TaxForm form;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (c, box) => Wrap(
              runSpacing: 10,
              children: [
                for (final kv in formFacts(s, f))
                  SizedBox(
                    width: (box.maxWidth - 2) / 2,
                    child: Kv(kv.$1, kv.$2),
                  ),
              ],
            ),
          ),
        ),
        if (f.isRuling && f.verdict.isNotEmpty) ...[
          const Gap(10),
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Kv('منطوق الحكم', f.verdict),
          ),
        ],
        if (f.notes.isNotEmpty) ...[
          const Gap(10),
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Kv('ملاحظات', f.notes),
          ),
        ],
        if (f.isRuling && f.days == 0) ...[
          const Gap(10),
          NoteBox(
            icon: 'lock',
            text: 'حكم نهائي غير قابل للطعن',
            bg: p.ch,
            fg: p.onch,
          ),
        ],
      ],
    );
  }
}

class FormDetailScreen extends StatefulWidget {
  const FormDetailScreen({
    super.key,
    required this.formId,
    this.readOnly = false,
  });
  final String formId;
  final bool readOnly;
  @override
  State<FormDetailScreen> createState() => _FormDetailScreenState();
}

class _FormDetailScreenState extends State<FormDetailScreen> {
  String? upState;
  var upCount = 1;

  List<MenuAction> _menu(BuildContext context, AppState s, TaxForm f) => [
    ...assignMenu(context, form: f),
    if (s.can('${formSection(f.category)}.delete'))
      MenuAction('trash', 'حذف', 'يُحذف من الملف والمواعيد نهائياً', () async {
        if (await confirm(
          context,
          'حذف ${f.name}؟',
          'سيُحذف من الملف والمواعيد، ومعه مواعيد الطعن وتنبيهاتها. مرفقاته تبقى في مستندات الملف.',
          yes: 'حذف',
          who: kWhoAll,
          undo: kUndoNever,
          danger: true,
        )) {
          await s.deleteForm(f);
          if (context.mounted) popSelf(context);
        }
      }, danger: true),
  ];

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.forms.where((x) => x.id == widget.formId).firstOrNull;
    if (f == null)
      return const Scaffold(body: EmptyState(text: 'هذا السجل لم يعد موجوداً'));
    final file = s.file(f.fileId);
    final d = f.appealable ? s.formDue(f) : null;
    final ro = widget.readOnly;
    final atts = s.attachmentsOfForm(f.id);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
            sub: file == null ? null : 'ملف ${file.codeLabel} · ${file.title}',
            badge: Law6Badge(file?.id, padding: const EdgeInsets.only(top: 6)),
            titleLines: 3,
            right: ro
                ? const []
                : [
                    if (s.can('export.lists'))
                      HBtn(
                        icon: 'export',
                        label: 'تصدير',
                        onTap: () =>
                            showExportSheet(context, formsReport(s, [f])),
                      ),
                    OptionsBtn(
                      title: 'خيارات',
                      sub: f.name,
                      actions: () => _menu(context, s, f),
                    ),
                  ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (ro) ...[
                  NoteBox(
                    icon: 'eye',
                    text: 'بيانات للاطلاع فقط: اتخذ اللازم حسب المهمة المسندة إليك',
                    bg: p.golds,
                    fg: p.goldt,
                  ),
                  const Gap(10),
                ],
                FormFactsCard(form: f),
                // 1.21: «أضف لتقويمي» لمواعيد النموذج (الميعاد، الفحص، الجلسة).
                if (calendarDatesOf(s, f).isNotEmpty) ...[
                  const Gap(10),
                  FormCalendarButton(form: f),
                ],
                if (d != null && d.extended && f.manualDue == null) ...[
                  const Gap(10),
                  ExtBadge(
                    'آخر يوم ${wdm(d.original)} يوافق عطلة، والميعاد اتمد لـ${wdm(d.effective)}',
                  ),
                ],
                if (d != null && d.expected && !f.done && f.manualDue == null) ...[
                  const Gap(10),
                  ExtBadge('آخر يوم ${wdm(d.original)} قد يوافق إجازة لم يُثبَّت تاريخها، والميعاد كما هو حتى تثبيتها'),
                ],
                if (f.done) ...[
                  const Gap(10),
                  NoteBox(
                    icon: 'check',
                    text:
                        '${f.doneLabel}${f.doneNote.isNotEmpty ? ' · ${f.doneNote}' : ''}',
                    bg: p.wab,
                    fg: p.wai,
                  ),
                ],
                if (f.done && f.suitOnAppeal) ...[
                  const Gap(10),
                  SuitCard(form: f, canEdit: !ro && s.can('decisions.suit')),
                ],
                if (!ro &&
                    s.can(formSpecial(f.category)) &&
                    (d != null || (f.isExam && f.examNotice))) ...[
                  const Gap(10),
                  Row(
                    children: [
                      Expanded(
                        flex: 14,
                        child: PBtn(
                          f.done ? 'إعادة فتح' : f.doneLabel,
                          icon: 'check',
                          goldBorder: true,
                          onTap: () async {
                            // الطعن على قرار لجنة الطعن يكون بدعوى: تُسجَّل بياناتها مع «تم الطعن».
                            if (!f.done && f.suitOnAppeal) {
                              await pushFull<bool>(
                                context,
                                SuitScreen(formId: f.id),
                              );
                              return;
                            }
                            f.done = !f.done;
                            await s.saveForm(f);
                          },
                        ),
                      ),
                      if (d != null) ...[
                        const Gap(8),
                        Expanded(
                          flex: 10,
                          child: OBtn(
                            f.isExam ? 'مد مهلة المأمورية' : 'مد الميعاد',
                            icon: 'cal',
                            onTap: () async {
                              final r = await pickDate(
                                context,
                                initial: d.effective,
                                first: f.noticeDate,
                                help: f.isExam
                                    ? 'المهلة الجديدة من المأمورية'
                                    : 'المد الرسمي المعلن',
                              );
                              if (r == null) return;
                              f.manualDue = r;
                              f.extendedBy = s.me?.id;
                              await s.saveForm(f);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (d != null) ...[
                    const Gap(4),
                    Text(
                      f.isExam
                          ? '«مد مهلة المأمورية» إذا منحت المأمورية مهلة أطول، ويُسجَّل من مدّها ولأي تاريخ'
                          : '«مد الميعاد» للمد الرسمي المعلن، ويُسجَّل من مدّه ولأي تاريخ',
                      textAlign: TextAlign.center,
                      style: txt(FS.cap, p.mut),
                    ),
                  ],
                ],
                if (!ro && s.openTasksOf(formId: f.id).isNotEmpty) ...[
                  const Gap(14),
                  const SectionTitle('المهام المسندة منه', size: FS.sub),
                  const Gap(6),
                  for (final t in s.openTasksOf(formId: f.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TaskMiniTile(task: t),
                    ),
                ],
                // 1.23: الطلبات المقدمة المرتبطة بهذا السجل (مثل صحيفة الطعن على النموذج).
                if (!ro)
                  RecordRequestsSection(recordId: f.id, fileId: f.fileId),
                const Gap(14),
                SectionTitle(
                  'المرفقات',
                  size: FS.sub,
                  trailing: Text(
                    docsCount(atts.length),
                    style: txt(FS.meta, p.mut),
                  ),
                ),
                const Gap(6),
                for (final a in atts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AttachmentTile(
                      a: a,
                      onDelete: !ro && s.can('docs.delete')
                          ? () => deleteAttachmentFlow(context, a)
                          : null,
                    ),
                  ),
                if (upState != null)
                  UploadStatus(done: upState == 'done', count: upCount),
                if (!ro && s.can('docs.upload'))
                  OBtn(
                    'إضافة مرفق',
                    icon: 'plus',
                    onTap: () async {
                      final docs = await chooseDocs(context, sub: f.name);
                      if (docs.isEmpty || !mounted) return;
                      upCount = docs.length;
                      setState(() => upState = 'busy');
                      await s.addFormAttachments(f, docs);
                      if (!mounted) return;
                      setState(() => upState = 'done');
                      await Future<void>.delayed(
                        const Duration(milliseconds: 1600),
                      );
                      if (mounted) setState(() => upState = null);
                    },
                  ),
              ],
            ),
          ),
          BottomActions(
            children: [
              if (file != null && (!ro || s.canSeeFile(file)))
                OBtn(
                  'فتح الملف',
                  icon: 'folder',
                  onTap: () => push(context, FileScreen(fileId: file.id)),
                ),
              if (!ro && s.can('${formSection(f.category)}.edit'))
                OBtn(
                  'تعديل',
                  icon: 'edit',
                  onTap: () => pushFull(
                    context,
                    AddFormScreen(
                      fileId: f.fileId,
                      kind: FormKind(
                        f.name,
                        f.days,
                        category: f.category,
                        taxType: f.taxType,
                        court: f.court,
                        examNotice: f.examNotice,
                      ),
                      formId: f.id,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// مدة الطعن بالأيام: رقم، أو صفر = غير قابل للطعن، أو فارغ = بلا ميعاد طعن.
int parseDays(String v) =>
    v.trim().isEmpty ? -1 : (int.tryParse(v.trim()) ?? -1);
String daysField(int days) => days < 0 ? '' : '$days';

/// إضافة نوع جديد باسم حر مع مدة الطعن الخاصة به.
Future<FormKind?> askNewKind(
  BuildContext context, {
  required String category,
}) async {
  final name = TextEditingController();
  final days = TextEditingController();
  final title = category == kCatExam
      ? 'نموذج فحص آخر باسم حر'
      : category == kCatRuling
      ? 'نوع محكمة آخر'
      : category == kCatDecision
      ? 'نوع لجنة آخر'
      : 'نموذج آخر باسم حر';
  final label = category == kCatExam
      ? 'اسم النموذج'
      : category == kCatRuling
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
              AppField(
                label: label,
                controller: name,
                required: true,
                error: err,
              ),
              const Gap(10),
              if (category == kCatExam)
                Text(
                  'المهلة تُكتب عند التسجيل حسب خطاب المأمورية',
                  style: txt(FS.cap, p.mut),
                )
              else ...[
                AppField(
                  label: 'مدة الطعن بالأيام',
                  controller: days,
                  keyboard: TextInputType.number,
                  digitsOnly: true,
                  maxLength: 4,
                  ltr: true,
                  mic: false,
                ),
                const Gap(4),
                Text(
                  'اكتب صفر إذا كان غير قابل للطعن، أو اتركها فارغة إذا لم يكن له ميعاد طعن',
                  style: txt(FS.cap, p.mut),
                ),
              ],
              const Gap(10),
              if (category == kCatForm) ...[
                Text(
                  'نوع الضريبة في هذا النموذج',
                  style: txt(
                    FS.meta,
                    taxErr != null ? p.red : p.ink,
                    w: FontWeight.w600,
                  ),
                ),
                const Gap(6),
                Seg(
                  options: const ['ثابت', 'متعدد'],
                  selected: taxMode,
                  onChanged: (v) => set(() => taxMode = v),
                ),
                const Gap(6),
                if (taxMode == 'ثابت') ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in kTaxTypes)
                        Tap(
                          onTap: () => set(() {
                            fixedTax = t;
                            taxErr = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: fixedTax == t ? p.ch : p.surf,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: fixedTax == t ? p.gold : p.line,
                                width: fixedTax == t ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              t,
                              style: txt(
                                FS.meta,
                                fixedTax == t ? p.onch : p.ink,
                                w: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Gap(4),
                  Text(
                    taxErr ?? 'يثبت هذا النوع داخل شاشة الإدخال ولا يُعدَّل',
                    style: txt(
                      FS.cap,
                      taxErr != null ? p.red : p.mut,
                      w: taxErr != null ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ] else
                  Text(
                    'يُختار نوع الضريبة عند التسجيل، ويمكن اختيار أكثر من نوع بالضغط المطوّل',
                    style: txt(FS.cap, p.mut),
                  ),
                const Gap(10),
              ],
              NoteBox(
                key: const Key('kind-edit-window-note'),
                icon: 'info',
                text: kKindWindowNote,
              ),
              const Gap(10),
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
                        if (category == kCatForm &&
                            taxMode == 'ثابت' &&
                            fixedTax.isEmpty) {
                          set(
                            () => taxErr =
                                'اختر نوع الضريبة الثابت، أو اجعله «متعدد»',
                          );
                          return;
                        }
                        final n = name.text.trim();
                        popSelf(
                          c,
                          FormKind(
                            category == kCatDecision && !n.startsWith('قرار')
                                ? 'قرار $n'
                                : n,
                            category == kCatExam ? -1 : parseDays(days.text),
                            category: category,
                            court: category == kCatRuling ? n : '',
                            taxType: category == kCatForm && taxMode == 'ثابت'
                                ? fixedTax
                                : '',
                            custom: true,
                          ),
                        );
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
    return s.kinds.firstWhere(
      (k) => k.name == r.name && k.category == r.category,
    );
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
      AppField(
        label: 'مدة الطعن بالأيام',
        controller: days,
        keyboard: TextInputType.number,
        digitsOnly: true,
        maxLength: 4,
        ltr: true,
        mic: false,
      ),
      Text(
        'صفر = غير قابل للطعن · فارغ = بلا ميعاد طعن',
        style: txt(FS.cap, AppPalette.of(c).mut),
      ),
      Row(
        children: [
          Expanded(
            child: PBtn(
              'حفظ',
              icon: 'check',
              onTap: () => popSelf(c, days.text),
            ),
          ),
          const Gap(8),
          Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c))),
        ],
      ),
    ],
  );
  if (r != null && context.mounted)
    await context.read<AppState>().setKindDays(k, parseDays(r));
}

/// 1.44: تعديل اسم نوع مضاف خلال مهلته.
Future<void> renameKindFlow(BuildContext context, FormKind k) async {
  final s = context.read<AppState>();
  final n = s.recordsOfKind(k);
  final left = s.kindEditLeftOf(k);
  final r = await askText(
    context,
    title: 'تعديل اسم «${k.name}»',
    label: 'الاسم الجديد',
    initial: k.name,
    note: [
      if (n > 0)
        'يتعدل الاسم أيضاً في ${n == 1 ? 'سجل واحد' : '$n سجلات'} سبق تسجيلها بهذا النوع، وفي أسماء مرفقاتها.',
      if (left != null)
        'بعد ${kindEditLeftText(left).replaceFirst('خلال ', '')} يصبح الاسم نهائياً.',
    ].join(' '),
  );
  if (r == null || !context.mounted) return;
  final err = await s.renameKind(k, r);
  if (err != null && context.mounted) toast(context, err);
}

/// 1.44: حذف نوع مضاف خلال مهلته (يختفي من القائمة فقط).
Future<void> deleteKindFlow(BuildContext context, FormKind k) async {
  final s = context.read<AppState>();
  final n = s.recordsOfKind(k);
  final ok = await confirm(
    context,
    'حذف «${k.name}» من القائمة؟',
    n > 0
        ? 'يختفي من قائمة الأنواع، و${n == 1 ? 'السجل المسجل به يبقى' : 'الـ$n سجلات المسجلة به تبقى'} باسمه كما هو.'
        : 'يختفي من قائمة الأنواع، ولا يوجد ما سُجّل به.',
    yes: 'حذف',
    danger: true,
    who: kWhoAll,
    undo: 'لا يمكن التراجع، ويمكن إضافته من جديد',
  );
  if (!ok || !context.mounted) return;
  final err = await s.deleteKind(k);
  if (err != null && context.mounted) toast(context, err);
}

/// تسجيل نموذج أو قرار أو حكم: اختيار النوع.
class AddFormTypeScreen extends StatefulWidget implements EntryScreen {
  const AddFormTypeScreen({super.key, required this.fileId, this.focus});
  final String fileId;
  final String? focus;
  @override
  State<AddFormTypeScreen> createState() => _AddFormTypeScreenState();
}

class _AddFormTypeScreenState extends State<AddFormTypeScreen> {
  FormKind? sel;
  final _keys = {
    kCatForm: GlobalKey(),
    kCatExam: GlobalKey(),
    kCatDecision: GlobalKey(),
    kCatRuling: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final f = s.file(widget.fileId);
    final pool = s.kindsOf(widget.focus ?? kCatForm);
    sel = pool.firstWhere(
      (k) => f?.typeNames.contains(k.taxType) ?? false,
      orElse: () => pool.first,
    );
    if (widget.focus != null && widget.focus != kCatForm) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.focus]?.currentContext;
        if (ctx != null)
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 250),
          );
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
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => sel = k),
          onDoubleTap: () =>
              pushFull(context, AddFormScreen(fileId: widget.fileId, kind: k)),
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
                    border: Border.all(
                      color: on ? p.gold : const Color(0xFFB8B8B2),
                      width: on ? 6 : 1.5,
                    ),
                  ),
                ),
                const Gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(k.name, style: txt(13.5, p.ink, w: FontWeight.w600)),
                      Text(
                        k.ruling && k.court.isNotEmpty && k.court != k.name
                            ? '${k.court} · ${k.subtitle}'
                            : k.subtitle,
                        style: txt(FS.cap, p.mut),
                      ),
                      if (s.canEditKindName(k))
                        Text(
                          kindLeftLine(s.kindEditLeftOf(k)!),
                          key: Key('kind-left-${k.name}'),
                          style: txt(FS.cap, p.goldt, w: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                if (s.canEditKindName(k))
                  CardOptionsBtn(
                    key: Key('kind-opts-${k.name}'),
                    title: k.name,
                    sub: kindLeftLine(s.kindEditLeftOf(k)!),
                    actions: () => [
                      MenuAction(
                        'edit',
                        'تعديل الاسم',
                        'يسري على ما سُجّل به من قبل',
                        () async {
                          await renameKindFlow(context, k);
                          if (mounted) setState(() {});
                        },
                      ),
                      MenuAction(
                        'trash',
                        'حذف من القائمة',
                        'ما سُجّل به يبقى كما هو',
                        () async {
                          await deleteKindFlow(context, k);
                          if (mounted)
                            setState(() {
                              if (sel == k) sel = null;
                            });
                        },
                        danger: true,
                      ),
                    ],
                  ),
                if (k.exam)
                  Pill(
                    k.examNotice ? 'موعد فحص' : 'مهلة حسب الخطاب',
                    bg: p.chip,
                    fg: p.ink,
                  )
                else
                  InkWell(
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    borderRadius: BorderRadius.circular(999),
                    onTap: s.can('deadlines.edit')
                        ? () async {
                            await editKindDays(context, k);
                            if (mounted) setState(() {});
                          }
                        : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Pill(
                          daysText(k.days),
                          bg: strong ? p.ch : p.chip,
                          fg: strong ? p.gold : p.ink,
                        ),
                        if (s.can('deadlines.edit')) ...[
                          const Gap(4),
                          AppIcon('edit', color: p.mut, size: 14),
                        ],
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

  Widget _section(
    BuildContext context,
    String cat,
    String title,
    String sub,
    String addLabel,
  ) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    // قسم لا يملك العضو صلاحية الإضافة فيه لا يظهر.
    if (!s.can('${formSection(cat)}.add')) return SizedBox(key: _keys[cat]);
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
          TopHeader(
            title: 'تسجيل نموذج أو قرار أو حكم',
            sub: 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f.id, padding: const EdgeInsets.only(top: 6)),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _section(
                    context,
                    kCatForm,
                    'النماذج',
                    'قائمة مبدئية، وتقدر تضيف نوع باسم حر',
                    'نموذج آخر باسم حر',
                  ),
                  _section(
                    context,
                    kCatExam,
                    'نماذج الفحص',
                    'إخطار بموعد الفحص أو بتجهيز المستندات، والمهلة حسب خطاب المأمورية',
                    'نموذج فحص آخر باسم حر',
                  ),
                  _section(
                    context,
                    kCatDecision,
                    'قرارات اللجان',
                    'رقم القرار وتاريخ صدوره وإعلانه',
                    'نوع لجنة آخر',
                  ),
                  _section(
                    context,
                    kCatRuling,
                    'أحكام المحاكم',
                    'المحكمة والدائرة ورقم الدعوى وتاريخ جلسة الحكم ومنطوقه',
                    'نوع محكمة آخر',
                  ),
                  NoteBox(
                    icon: 'info',
                    bg: p.surf,
                    fg: p.mut,
                    border: p.line,
                    text: s.can('deadlines.edit')
                        ? 'مدة الطعن لكل نوع قابلة للتعديل بالضغط عليها. صفر = غير قابل للطعن.'
                        : 'مدد الطعن يعدّلها المالك ومدير المكتب.',
                  ),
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
                          MaterialPageRoute(
                            builder: (_) =>
                                AddFormScreen(fileId: f.id, kind: sel!),
                          ),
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
class AddFormScreen extends StatefulWidget implements EntryScreen {
  const AddFormScreen({
    super.key,
    required this.fileId,
    required this.kind,
    this.formId,
  });
  final String fileId;
  final FormKind kind;
  final String? formId;
  @override
  State<AddFormScreen> createState() => _AddFormScreenState();
}

class _AddFormScreenState extends State<AddFormScreen> {
  late TaxForm form;
  late final TextEditingController outNo,
      impact,
      tax,
      notes,
      decNo,
      fromD,
      fromM,
      fromY,
      toD,
      toM,
      toY,
      circuit,
      caseNo,
      jYear,
      verdict,
      days,
      examiner;
  bool noticeSet = false;
  String? err;
  final fc = FormCheck();
  bool isEdit = false;
  Set<String> taxSel = {};
  bool multiTax = false;
  final Set<String> _extraTax = {}; // أنواع أُضيفت باسم حر من «نوع آخر»
  final List<PickedDoc> pending = []; // مرفقات مختارة تُحفظ بعد حفظ السجل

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
            taxType:
                widget.kind.category == kCatForm &&
                    widget.kind.taxType.isNotEmpty
                ? widget.kind.taxType
                : file.typeNames.contains(widget.kind.taxType)
                ? widget.kind.taxType
                : (file.typeNames.isNotEmpty ? file.typeNames.first : ''),
            sap:
                file.combined &&
                (file.taxTypes
                        .where((t) => t.name == widget.kind.taxType)
                        .firstOrNull
                        ?.sap ??
                    true),
            noticeDate: today(),
            createdBy: s.me?.id ?? '',
            examNotice: widget.kind.examNotice,
          );
    noticeSet = isEdit;
    taxSel = form.taxList.toSet();
    multiTax = taxSel.length > 1;
    outNo = TextEditingController(text: form.outgoingNo);
    impact = TextEditingController(text: form.impact);
    tax = TextEditingController(text: form.tax);
    notes = TextEditingController(text: form.notes);
    decNo = TextEditingController(text: form.decisionNo);
    circuit = TextEditingController(text: form.circuit);
    caseNo = TextEditingController(text: form.caseNo);
    jYear = TextEditingController(text: form.judicialYear);
    verdict = TextEditingController(text: form.verdict);
    days = TextEditingController(text: daysField(form.days));
    examiner = TextEditingController(text: form.examiner);
    List<String> parts(String v, int d, int m, int y) {
      final x = v.split('/');
      return x.length == 3 ? x : ['$d', '$m', '$y'];
    }

    final y = today().year - 1;
    final fp = parts(form.periodFrom, file.fyStartDay, file.fyStartMonth, y);
    final fyEnd = DateTime(
      y + 1,
      file.fyStartMonth,
      file.fyStartDay - 1,
    );
    final tp = parts(form.periodTo, fyEnd.day, fyEnd.month, fyEnd.year);
    fromD = TextEditingController(text: fp[0]);
    fromM = TextEditingController(text: fp[1]);
    fromY = TextEditingController(text: fp[2]);
    toD = TextEditingController(text: tp[0]);
    toM = TextEditingController(text: tp[1]);
    toY = TextEditingController(text: tp[2]);
  }

  /// قسم «المرفقات»: كاميرا أو معرض أو PDF (متعددة)، وتُسمّى تلقائياً باسم السجل وسنواته، وتُحفظ بعد حفظ السجل.
  Widget _attachmentsSection(BuildContext context, AppState s) {
    final p = AppPalette.of(context);
    final saved = isEdit ? s.attachmentsOfForm(form.id) : <Attachment>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'المرفقات',
          size: FS.sub,
          trailing: Text(
            docsCount(saved.length + pending.length),
            style: txt(FS.meta, p.mut),
          ),
        ),
        const Gap(8),
        for (final a in saved) ...[
          AttachmentTile(
            a: a,
            onDelete: s.can('docs.delete')
                ? () async {
                    if (await deleteAttachmentFlow(context, a) && mounted)
                      setState(() {});
                  }
                : null,
          ),
          const Gap(8),
        ],
        for (var i = 0; i < pending.length; i++) ...[
          PendingDocTile(
            doc: pending[i],
            onRemove: () => setState(() => pending.removeAt(i)),
          ),
          const Gap(8),
        ],
        if (saved.isEmpty && pending.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'اختياري: صور أو PDF أو Word للنموذج. الاسم يمتلئ باسم الملف الحقيقي وتعدّله قبل الحفظ، وصور الكاميرا تُسمّى تلقائياً باسم السجل وسنواته. تظهر أيضاً في مستندات الملف.',
              style: txt(FS.cap, p.mut, height: 1.6),
            ),
          ),
        OBtn(
          'إضافة مرفق',
          icon: 'plus',
          onTap: () async {
            final d = await chooseDocs(context, sub: form.name);
            if (mounted && d.isNotEmpty) setState(() => pending.addAll(d));
          },
        ),
      ],
    );
  }

  Future<void> _save() async {
    fc.clear();
    if (form.hasPeriod) {
      for (final y in [fromY, toY]) {
        if (!validYear(y.text))
          fc.add(
            'period',
            'سنة الفترة 4 أرقام، مثل ${DateTime.now().year - 1}، في «من» و«إلى»',
          );
      }
      if (fc.ok) {
        DateTime? dt(
          TextEditingController d,
          TextEditingController m,
          TextEditingController y,
        ) => DateTime.tryParse(
          '${y.text.padLeft(4, '0')}-${m.text.padLeft(2, '0')}-${d.text.padLeft(2, '0')}',
        );
        final a = dt(fromD, fromM, fromY), b = dt(toD, toM, toY);
        if (a != null && b != null && a.isAfter(b))
          fc.add('period', 'بداية الفترة بعد نهايتها: راجع «من» و«إلى»');
      }
    }
    if (form.isRuling &&
        jYear.text.trim().isNotEmpty &&
        !RegExp(r'^[0-9]{1,4}$').hasMatch(jYear.text.trim()))
      fc.add('jYear', 'السنة القضائية أرقام فقط، مثل 78');
    if (form.isExam) {
      if (form.examNotice && form.examDate == null)
        fc.add(
          'examDate',
          'موعد الفحص إلزامي: اختر اليوم الذي حددته المأمورية للفحص',
        );
      if (form.sap && form.outgoingDate == null)
        fc.add(
          'outDate',
          'تاريخ الصادر إلزامي في الساب، ومنه تبدأ المهلة لأن الخطاب يظهر على حساب الممول في نفس اليوم',
        );
      if (!form.sap && !noticeSet)
        fc.add(
          'notice',
          'تاريخ استلام الخطاب إلزامي في الورقي، ومنه تبدأ المهلة',
        );
      if (!form.sap &&
          noticeSet &&
          form.outgoingDate != null &&
          form.noticeDate.isBefore(dayOnly(form.outgoingDate!)))
        fc.add('notice', 'تاريخ الاستلام قبل تاريخ الصادر: راجع التاريخين');
      if (!form.examNotice && parseDays(days.text) <= 0)
        fc.add(
          'days',
          'المهلة بالأيام إلزامية كما حددتها المأمورية في الخطاب، مثل 15',
        );
    } else if (!noticeSet)
      fc.add(
        'notice',
        form.isRuling
            ? 'تاريخ جلسة الحكم إلزامي، ومنه يبدأ احتساب ميعاد الطعن'
            : form.isDecision
            ? 'تاريخ الإعلان إلزامي، ومنه يبدأ احتساب الميعاد'
            : 'تاريخ العلم إلزامي، ومنه يبدأ احتساب ميعاد الطعن',
      );
    if (impact.text.trim().isNotEmpty &&
        !form.isRuling &&
        !form.isExam &&
        !RegExp(r'^[0-9.,٠-٩]+$').hasMatch(impact.text.trim()))
      fc.add('impact', 'الأثر المالي رقم بالجنيه فقط، بدون حروف');
    if (tax.text.trim().isNotEmpty &&
        !form.isExam &&
        !RegExp(r'^[0-9.,٠-٩]+$').hasMatch(tax.text.trim()))
      fc.add('taxAmt', 'الضريبة المستحقة رقم بالجنيه فقط، بدون حروف');
    final s = context.read<AppState>();
    final file = s.file(widget.fileId)!;
    if ((form.isForm || form.isExam) && _fixedTax(s).isEmpty && taxSel.isEmpty)
      fc.add(
        'tax',
        'اختر نوع ضريبة واحداً على الأقل، أو اضغط مطولاً لاختيار أكثر من نوع',
      );
    setState(() => err = fc.err('notice'));
    if (form.isExam && form.sap && form.outgoingDate != null) {
      form.noticeDate = dayOnly(form.outgoingDate!);
      noticeSet = true;
    }
    if (!fc.report(context)) return;
    form
      ..outgoingNo = outNo.text.trim()
      ..impact = impact.text.trim()
      ..tax = form.isExam ? '' : tax.text.trim()
      ..notes = notes.text.trim()
      ..decisionNo = decNo.text.trim()
      ..circuit = circuit.text.trim()
      ..caseNo = caseNo.text.trim()
      ..judicialYear = jYear.text.trim()
      ..verdict = verdict.text.trim()
      ..periodFrom = form.hasPeriod
          ? '${fromD.text}/${fromM.text}/${fromY.text}'
          : ''
      ..periodTo = form.hasPeriod ? '${toD.text}/${toM.text}/${toY.text}' : '';
    if (s.can('deadlines.edit') || form.isExam)
      form.days = parseDays(days.text);
    form.examiner = examiner.text.trim();
    final fixedTax = _fixedTax(s);
    if (fixedTax.isNotEmpty) {
      form.taxType = fixedTax;
    } else {
      final order = [...kTaxTypes, ...file.typeNames];
      final l = taxSel.toList()
        ..sort(
          (a, b) => (order.contains(a) ? order.indexOf(a) : 99).compareTo(
            order.contains(b) ? order.indexOf(b) : 99,
          ),
        );
      form.taxType = l.join(kTaxJoin);
    }
    final existing = s.forms.where((x) => x.id == form.id).firstOrNull;
    if (existing != null) {
      s.forms[s.forms.indexOf(existing)] = form;
    }
    await s.saveForm(form);
    if (pending.isNotEmpty) await s.addFormAttachments(form, List.of(pending));
    if (mounted) popSelf(context, true);
  }

  Widget _datePart(
    BuildContext context,
    TextEditingController c,
    List<String> opts,
  ) {
    final p = AppPalette.of(context);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: () async {
        final r = await pickFromList(
          context,
          title: 'اختر',
          options: opts,
          selected: c.text,
        );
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
              child: Text(
                c.text,
                textDirection: TextDirection.ltr,
                style: txt(13.5, p.ink),
              ),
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
      onChanged: (_) => FieldEdited().dispatch(context),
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

  Widget _dgroup(
    BuildContext context,
    String lab,
    TextEditingController d,
    TextEditingController m,
    TextEditingController y,
  ) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(lab, style: txt(FS.cap, p.ink, w: FontWeight.w600)),
        const Gap(4),
        Row(
          children: [
            Expanded(
              flex: 4,
              child: _datePart(context, d, [
                for (var i = 1; i <= 31; i++) '$i',
              ]),
            ),
            const Gap(4),
            Expanded(
              flex: 4,
              child: _datePart(context, m, [
                for (var i = 1; i <= 12; i++) '$i',
              ]),
            ),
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
            Expanded(
              child: Text(
                'نوع الضريبة',
                style: txt(
                  FS.meta,
                  e != null ? p.red : p.ink,
                  w: FontWeight.w600,
                ),
              ),
            ),
            if (multiTax)
              InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() {
                  multiTax = false;
                  if (taxSel.length > 1) taxSel = {taxSel.first};
                }),
                child: Pill(
                  'اختيار متعدد · إلغاء',
                  icon: 'x',
                  bg: p.golds,
                  fg: p.goldt,
                ),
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
                child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
                  onTap: () => tap(t),
                  onLongPress: () => hold(t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: taxSel.contains(t) ? p.ch : p.surf,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: taxSel.contains(t) ? p.gold : p.line,
                        width: taxSel.contains(t) ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (taxSel.contains(t)) ...[
                          AppIcon(
                            'check',
                            color: p.gold,
                            size: 14,
                            weight: 2.4,
                          ),
                          const Gap(6),
                        ],
                        Text(
                          t,
                          style: txt(
                            FS.body,
                            taxSel.contains(t) ? p.onch : p.ink,
                            w: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
              ),
            Semantics(
              button: true,
              child: Tap(
                onTap: () async {
                  final n = (await askText(
                    context,
                    title: 'نوع ضريبة آخر',
                    label: 'اسم النوع',
                  ))?.trim();
                  if (n == null || n.isEmpty) return;
                  setState(() {
                    _extraTax.add(n);
                    if (multiTax) {
                      taxSel.add(n);
                    } else {
                      taxSel = {n};
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: p.surf,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon('plus', color: p.gold, size: 14, weight: 2.2),
                      const Gap(6),
                      Text(
                        'نوع آخر',
                        style: txt(FS.body, p.ink, w: FontWeight.w600),
                      ),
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
          Text(
            multiTax
                ? 'المس الأنواع لإضافتها أو إزالتها من النموذج'
                : 'اضغط مطولاً على نوع لاختيار أكثر من نوع ضريبة',
            style: txt(FS.cap, p.mut),
          ),
      ],
    );
  }

  /// نوع الضريبة الثابت للنموذج حسب الكتالوج (19 أرباح تجارية، 38 كسب عمل، ...). فارغ = يُختار.
  String _fixedTax(AppState s) {
    if (!form.isForm) return '';
    final k = s.kinds
        .where((k) => k.category == kCatForm && k.name == form.name)
        .firstOrNull;
    return k?.taxType ?? (isEdit ? '' : widget.kind.taxType);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(widget.fileId)!;
    final fixedTax = _fixedTax(s);
    final lockName = form.isRuling || form.isForm || form.isExam;
    // كل أنواع الضريبة دائماً (1.13): نماذج السداد ومحاضر الحجز وقرارات اللجان والأحكام قد تصدر في أي نوع،
    // ولو لم يُسجَّل في الملف. ومعها أي نوع آخر للملف أو محفوظ على النموذج، أو يُضاف باسم حر.
    final taxOptions = <String>{
      ...kTaxTypes,
      ...file.typeNames,
      ...form.taxList,
      ..._extraTax,
    }.toList();
    final curDays = s.can('deadlines.edit') || form.isExam
        ? parseDays(days.text)
        : form.days;
    // نماذج الفحص: الساب من تاريخ الصادر، والورقي من تاريخ الاستلام (قراره 07:14).
    final base = form.isExam && form.sap
        ? form.outgoingDate
        : (noticeSet ? form.noticeDate : null);
    final due = base != null && curDays > 0
        ? s.calendar.fromNotice(dayOnly(base), curDays)
        : null;
    final baseLabel = form.baseDateLabel;
    final catWord = form.isRuling
        ? 'الحكم'
        : form.isDecision
        ? 'القرار'
        : 'النموذج';
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: form.name,
            sub: 'ملف ${file.codeLabel} · ${file.title}',
            badge: Law6Badge(file.id, padding: const EdgeInsets.only(top: 6)),
          ),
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
                                final r = await pickFromList(
                                  context,
                                  title: 'نوع $catWord',
                                  options: kinds.map((k) => k.name).toList(),
                                  selected: form.name,
                                );
                                if (r != null) {
                                  final k = kinds.firstWhere(
                                    (k) => k.name == r,
                                  );
                                  setState(() {
                                    form.name = k.name;
                                    form.days = k.days;
                                    days.text = daysField(k.days);
                                    if (k.court.isNotEmpty)
                                      form.court = k.court;
                                    if (k.taxType.isNotEmpty) {
                                      form.taxType = k.taxType;
                                      taxSel = {k.taxType};
                                      multiTax = false;
                                    }
                                  });
                                }
                              },
                      ),
                    ),
                    if (fixedTax.isNotEmpty) ...[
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
                                  final r = await pickFromList(
                                    context,
                                    title: 'نوع الضريبة',
                                    options: taxOptions,
                                    selected: form.taxType,
                                  );
                                  if (r != null)
                                    setState(() => form.taxType = r);
                                },
                        ),
                      ),
                    ],
                  ],
                ),
                const Gap(10),
                if (fixedTax.isEmpty) ...[
                  fc.wrap('tax', _taxPicker(context, taxOptions)),
                  const Gap(10),
                ],
                if (form.isForm || form.isExam) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          form.isExam ? 'نوع الفحص' : 'طريقة الملف',
                          style: txt(FS.meta, p.ink, w: FontWeight.w600),
                        ),
                      ),
                      Text(
                        'حسب نوع الملف: ${file.combined ? 'مدمجة' : 'غير مدمجة'}',
                        style: txt(FS.cap, p.mut),
                      ),
                    ],
                  ),
                  const Gap(6),
                  Seg(
                    options: file.combined
                        ? const ['ساب', 'ورقي']
                        : const ['ورقي'],
                    selected: form.sap && file.combined ? 'ساب' : 'ورقي',
                    onChanged: (v) => setState(() => form.sap = v == 'ساب'),
                  ),
                  const Gap(10),
                ],
                if (form.isExam && form.examNotice) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: fc.wrap(
                          'examDate',
                          AppField(
                            label: 'موعد الفحص',
                            required: true,
                            icon: 'cal',
                            dropdown: true,
                            compact: true,
                            labelColor: p.goldt,
                            value: form.examDate == null
                                ? ''
                                : wdmy(form.examDate!),
                            placeholder: 'يوم ... الموافق ...',
                            error: fc.err('examDate'),
                            onTap: () async {
                              final r = await pickDate(
                                context,
                                initial: form.examDate ?? today(),
                                help: 'اليوم الذي حددته المأمورية للفحص',
                              );
                              if (r != null) setState(() => form.examDate = r);
                            },
                          ),
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'الفحص',
                              style: txt(FS.meta, p.ink, w: FontWeight.w600),
                            ),
                            const Gap(6),
                            Seg(
                              options: const ['مكتبي', 'ميداني'],
                              selected: form.examMode,
                              onChanged: (v) =>
                                  setState(() => form.examMode = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                ],
                if (form.hasPeriod) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'الفترة (السنوات)',
                          style: txt(FS.meta, p.ink, w: FontWeight.w600),
                        ),
                      ),
                      Text('يوم / شهر / سنة', style: txt(FS.cap, p.mut)),
                    ],
                  ),
                  const Gap(6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _dgroup(context, 'من', fromD, fromM, fromY),
                      ),
                      const Gap(8),
                      Expanded(child: _dgroup(context, 'إلى', toD, toM, toY)),
                    ],
                  ),
                  const Gap(4),
                  fc.err('period') != null
                      ? fc.wrap(
                          'period',
                          Text(
                            fc.err('period')!,
                            style: txt(FS.cap, p.red, w: FontWeight.w600),
                          ),
                        )
                      : Text(
                          'السنة 4 أرقام بحد أقصى · اليوم والشهر من السنة المالية ويُعدَّلان',
                          style: txt(FS.cap, p.mut),
                        ),
                  const Gap(10),
                ],
                if (form.isForm || form.isExam) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(
                          label: 'رقم الصادر من المأمورية',
                          controller: outNo,
                          compact: true,
                          keyboard: TextInputType.number,
                          ltr: true,
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        child: fc.wrap(
                          'outDate',
                          AppField(
                            label: 'تاريخ الصادر من المأمورية',
                            required: form.isExam && form.sap,
                            labelColor: form.isExam && form.sap
                                ? p.goldt
                                : null,
                            icon: 'cal',
                            dropdown: true,
                            compact: true,
                            value: form.outgoingDate == null
                                ? ''
                                : wdm(form.outgoingDate!),
                            placeholder: form.isExam && form.sap
                                ? 'اختر التاريخ (إلزامي)'
                                : '[التاريخ]',
                            error: fc.err('outDate'),
                            onTap: () async {
                              final r = await pickDate(
                                context,
                                initial: form.outgoingDate,
                              );
                              if (r != null)
                                setState(() => form.outgoingDate = r);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else if (form.isDecision) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(
                          label: 'رقم القرار',
                          controller: decNo,
                          compact: true,
                          // لوحة أرقام فيها «/» (1.17): أرقام القرارات أحياناً مثل 123/2025.
                          keyboard: TextInputType.datetime,
                          ltr: true,
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        child: AppField(
                          label: 'تاريخ الصدور',
                          icon: 'cal',
                          dropdown: true,
                          compact: true,
                          value: form.issueDate == null
                              ? ''
                              : wdm(form.issueDate!),
                          placeholder: '[التاريخ]',
                          onTap: () async {
                            final r = await pickDate(
                              context,
                              initial: form.issueDate,
                            );
                            if (r != null) setState(() => form.issueDate = r);
                          },
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // المحكمة تتبع درجة الحكم المختارة من الخارج تلقائياً، ولا تُعدَّل هنا.
                  AppField(
                    label: 'المحكمة',
                    icon: 'scale',
                    compact: true,
                    value: form.court,
                    lock: true,
                    onTap: () {},
                  ),
                  const Gap(10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppField(
                          label: 'رقم الدائرة',
                          controller: circuit,
                          compact: true,
                          keyboard: TextInputType.number,
                          ltr: true,
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        child: AppField(
                          label: 'رقم الدعوى',
                          controller: caseNo,
                          compact: true,
                          keyboard: TextInputType.number,
                          ltr: true,
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        child: fc.wrap(
                          'jYear',
                          AppField(
                            label: 'السنة القضائية',
                            controller: jYear,
                            compact: true,
                            keyboard: TextInputType.number,
                            digitsOnly: true,
                            maxLength: 4,
                            ltr: true,
                            mic: false,
                            error: fc.err('jYear'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const Gap(10),
                if (!(form.isExam && form.sap))
                  fc.wrap(
                    'notice',
                    AppField(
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
                        final r = await pickDate(
                          context,
                          initial: form.noticeDate,
                          last: addDays(today(), 30),
                        );
                        if (r != null)
                          setState(() {
                            form.noticeDate = r;
                            noticeSet = true;
                            err = null;
                          });
                      },
                    ),
                  ),
                const Gap(6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: p.golds,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon('info', color: p.goldt, size: 15, weight: 2),
                      const Gap(6),
                      Expanded(
                        child: Text(
                          form.isExam
                              ? (form.sap
                                    ? 'في الساب تبدأ المهلة من تاريخ الصادر، لأن الخطاب يظهر على حساب الممول في نفس اليوم'
                                    : 'في الورقي تبدأ المهلة من تاريخ استلام الخطاب، لأنه يصل بالبريد')
                              : '$baseLabel هو التاريخ اللي يبدأ منه احتساب ميعاد الطعن',
                          style: txt(
                            FS.meta,
                            p.goldt,
                            w: FontWeight.w600,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(10),
                if (form.isExam)
                  AppField(
                    label: 'المأمور المختص بالفحص (اختياري)',
                    controller: examiner,
                    icon: 'users',
                    compact: true,
                  )
                else if (form.isRuling)
                  AppField(
                    label: 'منطوق الحكم',
                    controller: verdict,
                    multiline: true,
                    minLines: 2,
                    compact: true,
                  )
                else
                  fc.wrap(
                    'impact',
                    AppField(
                      label: 'الأثر المالي (بالجنيه)',
                      controller: impact,
                      compact: true,
                      keyboard: TextInputType.number,
                      ltr: true,
                      error: fc.err('impact'),
                    ),
                  ),
                if (!form.isExam) ...[
                  const Gap(10),
                  fc.wrap(
                    'taxAmt',
                    AppField(
                      label:
                          'الضريبة المستحقة من واقع ${form.isRuling ? 'الحكم' : (form.isDecision ? 'القرار' : 'النموذج')} (بالجنيه)',
                      controller: tax,
                      compact: true,
                      keyboard: TextInputType.number,
                      ltr: true,
                      error: fc.err('taxAmt'),
                    ),
                  ),
                ],
                const Gap(10),
                if (form.isExam) ...[
                  fc.wrap(
                    'days',
                    AppField(
                      label: form.examNotice
                          ? 'مهلة طلب تحديد موعد آخر (بالأيام)'
                          : 'مهلة توفير البيانات والمستندات (بالأيام)',
                      required: !form.examNotice,
                      controller: days,
                      keyboard: TextInputType.number,
                      digitsOnly: true,
                      maxLength: 4,
                      ltr: true,
                      mic: false,
                      compact: true,
                      error: fc.err('days'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const Gap(4),
                  Text(
                    form.examNotice
                        ? 'كما في الخطاب: «يجوز تقديم طلب لتحديد موعد آخر خلال ... يوم». اتركها فارغة إذا لم يذكر الخطاب مهلة'
                        : 'كما حددتها المأمورية في الخطاب: «في موعد غايته ... يوم»',
                    style: txt(FS.cap, p.mut),
                  ),
                ] else
                  AppField(
                    label: s.can('deadlines.edit')
                        ? 'مدة الطعن بالأيام (تعديل للمالك ومدير المكتب)'
                        : 'مدة الطعن',
                    controller: s.can('deadlines.edit') ? days : null,
                    value: s.can('deadlines.edit') ? null : daysText(form.days),
                    lock: !s.can('deadlines.edit'),
                    onTap: s.can('deadlines.edit') ? null : () {},
                    keyboard: TextInputType.number,
                    digitsOnly: true,
                    maxLength: 4,
                    ltr: true,
                    mic: false,
                    compact: true,
                    onChanged: (_) => setState(() {}),
                  ),
                if (s.can('deadlines.edit') && !form.isExam) ...[
                  const Gap(4),
                  Text(
                    'صفر = غير قابل للطعن · فارغ = بلا ميعاد طعن · يُعاد حساب الميعاد عند التعديل',
                    style: txt(FS.cap, p.mut),
                  ),
                ],
                const Gap(10),
                if (curDays > 0)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.ch,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Ring(
                          days: due == null
                              ? curDays
                              : daysLeft(due.effective).clamp(0, 999),
                          total: curDays,
                          color: p.gold,
                          track: p.ch2,
                          textColor: p.onch,
                        ),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${form.dueWord} · ${daysCount(curDays)} من $baseLabel (يُحسب تلقائياً)',
                                style: txt(FS.cap, p.onch2),
                              ),
                              const Gap(3),
                              Text(
                                due == null
                                    ? 'اختر التاريخ لحساب ${form.isExam ? 'آخر يوم في المهلة' : 'آخر ميعاد'}'
                                    : '${form.isExam ? 'آخر يوم في المهلة' : 'آخر ميعاد'}: ${wdmy(due.effective)}',
                                style: txt(FS.sub, p.onch, w: FontWeight.w700),
                              ),
                              if (due != null && due.extended) ...[
                                const Gap(3),
                                ExtBadge(
                                  'اتمد من ${wdm(due.original)} إلى ${wdm(due.effective)}',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  NoteBox(
                    icon: form.isExam && !form.examNotice ? 'info' : 'lock',
                    text: form.isExam
                        ? (form.examNotice
                              ? 'بلا مهلة لطلب موعد آخر، ويبقى تنبيه موعد الفحص'
                              : 'اكتب المهلة بالأيام لحساب آخر يوم فيها')
                        : curDays == 0
                        ? (form.isRuling
                              ? 'حكم نهائي غير قابل للطعن'
                              : 'غير قابل للطعن، ولا يُحسب له ميعاد ولا تنبيه')
                        : 'بلا ميعاد طعن، ولا يُحسب له ميعاد ولا تنبيه',
                    bg: p.ch,
                    fg: p.onch,
                  ),
                const Gap(10),
                if (form.isExam && (curDays > 0 || form.examNotice))
                  NoteBox(
                    text: [
                      if (curDays > 0)
                        'تنبيه قبل نهاية المهلة بأسبوع وبـ3 أيام وفي آخر يوم',
                      if (form.examNotice)
                        'تنبيه بموعد الفحص قبله بيوم وفي يومه',
                    ].join('، و'),
                  )
                else if (curDays > 0)
                  NoteBox(
                    text: form.isRuling && form.court == kCourtAdmin
                        ? 'الطعن على حكم القضاء الإداري خلال $curDays يوماً من تاريخ جلسة الحكم، مع تنبيه قبل الميعاد بأسبوع وبـ3 أيام وفي آخر يوم'
                        : 'تنبيه قبل الميعاد بأسبوع وبـ3 أيام وفي آخر يوم',
                  ),
                const Gap(14),
                const Gap(10),
                AppField(
                  label: 'ملاحظات (اختياري)',
                  controller: notes,
                  multiline: true,
                  minLines: 2,
                ),
                const Gap(10),
                _attachmentsSection(context, s),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                isEdit ? 'حفظ التعديل' : 'حفظ $catWord',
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

/// بيانات الدعوى المقامة طعناً على قرار لجنة الطعن (تظهر في صفحة القرار بعد «تم الطعن»).
class SuitCard extends StatelessWidget {
  const SuitCard({super.key, required this.form, this.canEdit = true});
  final TaxForm form;
  final bool canEdit;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final f = form;
    final facts = <(String, String)>[
      if (f.suitNo.isNotEmpty) ('رقم الدعوى', f.suitNo),
      if (f.suitYear.isNotEmpty) ('السنة القضائية', f.suitYear),
      if (f.suitFiled != null) ('إيداع العريضة', wdmy(f.suitFiled!)),
      if (f.suitCourt.isNotEmpty) ('المحكمة المختصة', f.suitCourt),
      if (f.suitCircuit.isNotEmpty) ('رقم الدائرة', f.suitCircuit),
      if (f.suitHearing != null) ('تاريخ الجلسة', wdmy(f.suitHearing!)),
    ];
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon('scale', color: p.gold, size: 18),
              const Gap(8),
              Expanded(
                child: Text(
                  'بيانات الدعوى',
                  style: txt(FS.title, p.ink, w: FontWeight.w700),
                ),
              ),
            ],
          ),
          const Gap(10),
          if (!f.hasSuit)
            Text('لم تُسجَّل بيانات الدعوى بعد', style: txt(FS.meta, p.mut))
          else
            LayoutBuilder(
              builder: (c, box) => Wrap(
                runSpacing: 10,
                children: [
                  for (final kv in facts)
                    SizedBox(
                      width: (box.maxWidth - 2) / 2,
                      child: Kv(kv.$1, kv.$2),
                    ),
                ],
              ),
            ),
          if (f.suitNotes.isNotEmpty) ...[
            const Gap(10),
            Kv('ملاحظات', f.suitNotes),
          ],
          if (canEdit) ...[
            const Gap(12),
            OBtn(
              f.hasSuit ? 'تعديل بيانات الدعوى' : 'إضافة بيانات الدعوى',
              icon: 'edit',
              onTap: () => pushFull<bool>(context, SuitScreen(formId: f.id)),
            ),
          ],
        ],
      ),
    );
  }
}

/// شاشة بيانات الدعوى: تُفتح عند «تم الطعن» على قرار لجنة الطعن، وللتعديل بعده.
/// كل الخانات اختيارية؛ والحفظ يسجّل «تم الطعن» إن لم يكن مسجلاً.
class SuitScreen extends StatefulWidget implements EntryScreen {
  const SuitScreen({super.key, required this.formId});
  final String formId;
  @override
  State<SuitScreen> createState() => _SuitScreenState();
}

class _SuitScreenState extends State<SuitScreen> {
  late final TaxForm f;
  late final TextEditingController no, year, circuit, notes;
  DateTime? filed, hearing;
  String court = kCourtAdmin;

  @override
  void initState() {
    super.initState();
    f = context.read<AppState>().forms.firstWhere((x) => x.id == widget.formId);
    no = TextEditingController(text: f.suitNo);
    year = TextEditingController(text: f.suitYear);
    circuit = TextEditingController(text: f.suitCircuit);
    notes = TextEditingController(text: f.suitNotes);
    filed = f.suitFiled;
    hearing = f.suitHearing;
    if (f.suitCourt.isNotEmpty) court = f.suitCourt;
  }

  @override
  void dispose() {
    for (final c in [no, year, circuit, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _court(AppState s) async {
    final opts = [...s.courts, if (!s.courts.contains(court)) court];
    final r = await pickFromList(
      context,
      title: 'المحكمة المختصة',
      options: opts,
      selected: court,
      addLabel: 'إضافة محكمة',
    );
    if (r == null || !mounted) return;
    if (r == '__add__') {
      final n = await askText(
        context,
        title: 'محكمة أخرى',
        label: 'اسم المحكمة',
      );
      if (n == null || n.trim().isEmpty) return;
      await s.addCourt(n);
      setState(() => court = n.trim());
    } else {
      setState(() => court = r);
    }
  }

  Future<void> _save(AppState s) async {
    final wasDone = f.done;
    f
      ..suitNo = no.text.trim()
      ..suitYear = year.text.trim()
      ..suitFiled = filed
      ..suitCourt = court.trim()
      ..suitCircuit = circuit.text.trim()
      ..suitHearing = hearing
      ..suitNotes = notes.text.trim()
      ..done = true;
    await s.saveForm(f);
    if (!wasDone)
      s.log(
        'تم الطعن بدعوى: ${f.name}${f.suitNo.isNotEmpty ? ' · دعوى ${f.suitNo}' : ''}',
      );
    if (mounted) popSelf(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final file = s.file(f.fileId);
    Widget date(
      String label,
      DateTime? v,
      ValueChanged<DateTime?> set, {
      DateTime? first,
    }) => AppField(
      label: label,
      icon: 'cal',
      compact: true,
      value: v == null ? null : wdm(v),
      placeholder: '[التاريخ]',
      onTap: () async {
        final r = await pickDate(context, initial: v, first: first);
        if (r != null) setState(() => set(r));
      },
    );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'بيانات الدعوى',
            sub: '${f.name}${file == null ? '' : ' · ملف ${file.codeLabel}'}',
            badge: Law6Badge(file?.id, padding: const EdgeInsets.only(top: 6)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!f.done) ...[
                  NoteBox(
                    icon: 'scale',
                    text: 'الطعن على قرار لجنة الطعن يكون بدعوى أمام المحكمة. اكتب ما لديك من بياناتها، وكل الخانات اختيارية.',
                    bg: p.golds,
                    fg: p.goldt,
                  ),
                  const Gap(12),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppField(
                        label: 'رقم الدعوى',
                        controller: no,
                        compact: true,
                        keyboard: TextInputType.number,
                        ltr: true,
                      ),
                    ),
                    const Gap(8),
                    Expanded(
                      child: AppField(
                        label: 'السنة القضائية',
                        controller: year,
                        compact: true,
                        keyboard: TextInputType.number,
                        digitsOnly: true,
                        maxLength: 4,
                        ltr: true,
                        mic: false,
                      ),
                    ),
                  ],
                ),
                const Gap(10),
                date('تاريخ إيداع عريضة الدعوى', filed, (d) => filed = d),
                const Gap(10),
                AppField(
                  label: 'المحكمة المختصة',
                  icon: 'scale',
                  compact: true,
                  dropdown: true,
                  value: court,
                  onTap: () => _court(s),
                ),
                const Gap(10),
                AppField(
                  label: 'رقم الدائرة',
                  controller: circuit,
                  compact: true,
                  keyboard: TextInputType.number,
                  ltr: true,
                ),
                const Gap(10),
                date('تاريخ الجلسة', hearing, (d) => hearing = d, first: filed),
                if (hearing != null) ...[
                  const Gap(6),
                  Text(
                    'تظهر الجلسة في المواعيد، مع تنبيه قبلها بأسبوع وبيوم وفي يومها',
                    style: txt(FS.meta, p.mut),
                  ),
                ],
                const Gap(10),
                AppField(
                  label: 'ملاحظات',
                  controller: notes,
                  multiline: true,
                  minLines: 3,
                ),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                f.done ? 'حفظ' : 'حفظ وتسجيل «تم الطعن»',
                icon: 'check',
                onTap: () => _save(s),
              ),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}
