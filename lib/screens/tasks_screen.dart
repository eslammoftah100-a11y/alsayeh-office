import '../widgets/law6_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../data/models.dart';
import '../data/permissions.dart';
import '../logic/dates.dart';
import '../logic/search.dart';
import '../services/contact.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kUndoNever;
import 'docs_screen.dart';
import 'forms_screen.dart';

Widget statusChip(AppPalette p, TaskItem t) {
  final late = t.status != TaskStatus.done && t.due.isBefore(today());
  if (late) return Pill('متأخرة', bg: p.redSoft, fg: p.red);
  switch (t.status) {
    case TaskStatus.newTask:
      return Pill('جديدة', bg: p.golds, fg: p.goldt);
    case TaskStatus.doing:
      return Pill(
        'جارية',
        bg: p.dark ? p.chip : const Color(0xFFE4ECF7),
        fg: p.dark ? const Color(0xFF8FB4F0) : const Color(0xFF1F4E9C),
      );
    case TaskStatus.done:
      return Pill('تمت', bg: p.wab, fg: p.grn);
  }
}

Widget taskRing(AppPalette p, TaskItem t, double size) {
  if (t.status == TaskStatus.done) return DoneDot(size: size);
  final left = daysLeft(t.due);
  if (left < 0) return LateDot(days: -left, size: size);
  final total = daysBetween(t.createdAt, t.due).clamp(1, 999);
  return Ring(
    days: left,
    total: total,
    color: urgencyColor(p, left),
    size: size,
  );
}

class TaskMiniTile extends StatelessWidget {
  const TaskMiniTile({super.key, required this.task});
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    return AppCard(
      onTap: () => push(
        context,
        task.assigneeId == s.me?.id
            ? const MyTasksScreen()
            : const AssignedTasksScreen(),
      ),
      child: Row(
        children: [
          taskRing(p, task, 44),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: txt(FS.body, p.ink, w: FontWeight.w600),
                ),
                Text(
                  '${s.member(task.assigneeId)?.name} · ${wdm(task.due)}',
                  style: txt(FS.cap, p.mut),
                ),
              ],
            ),
          ),
          statusChip(p, task),
        ],
      ),
    );
  }
}

/// خيارات الإسناد في زر «خيارات» بالملف أو النموذج أو القرار أو الحكم (للمالك ومدير المكتب).
/// كلمة «المهلة» تُستخدم هنا فقط: مهلة تنفيذ المهمة المسندة.
List<MenuAction> assignMenu(
  BuildContext context, {
  OfficeFile? file,
  TaxForm? form,
}) {
  final s = context.read<AppState>();
  if (!s.canAny(['tasks.assign', 'tasks.reassign', 'tasks.deadline']))
    return const [];
  final fileId = form?.fileId ?? file?.id;
  final f = s.file(fileId);
  if (f != null && f.archived) return const [];
  final open = form != null
      ? s.openTasksOf(formId: form.id)
      : s.openTasksOf(fileId: fileId);
  return [
    if (s.can('tasks.assign'))
      MenuAction(
        'assign',
        'إسناد',
        form != null
            ? 'مهمة تحمل بيانات ${form.name}، مع تحديد المهلة'
            : 'مهمة على الملف بعنوان حر، مع تحديد المهلة',
        () => pushFull(
          context,
          AssignTaskScreen(fileId: fileId, formId: form?.id),
        ),
      ),
    if (open.isNotEmpty && s.can('tasks.reassign'))
      MenuAction(
        'refresh',
        'إعادة الإسناد',
        open.length == 1
            ? '«${open.first.title}» · ${s.member(open.first.assigneeId)?.name ?? ''}'
            : '${open.length} مهام مفتوحة',
        () => pickOpenTask(
          context,
          open,
          (t) => pushFull(context, AssignTaskScreen(taskId: t.id)),
        ),
      ),
    if (open.isNotEmpty && s.can('tasks.deadline')) ...[
      MenuAction(
        'clock',
        'زيادة المهلة',
        'أيام إضافية على مهلة التنفيذ',
        () => pickOpenTask(context, open, (t) => extendTaskDue(context, t)),
      ),
      MenuAction(
        'cal',
        'تعديل المهلة',
        'اختيار تاريخ جديد لآخر يوم في المهلة',
        () => pickOpenTask(context, open, (t) => editTaskDue(context, t)),
      ),
    ],
  ];
}

/// مهمة واحدة = تُفتح مباشرة، وأكثر = اختيار من قائمة.
Future<void> pickOpenTask(
  BuildContext context,
  List<TaskItem> open,
  void Function(TaskItem t) then,
) async {
  if (open.length == 1) return then(open.first);
  final s = context.read<AppState>();
  final t = await showAppSheet<TaskItem>(
    context,
    title: 'أي مهمة؟',
    sub: '${open.length} مهام مفتوحة',
    children: (c) {
      final p = AppPalette.of(c);
      return [
        for (final t in open)
          OptRow(
            icon: 'assign',
            title: t.title,
            sub:
                '${s.member(t.assigneeId)?.name ?? ''} · المهلة حتى ${wdm(t.due)}',
            tint: p.ch,
            iconColor: p.gold,
            onTap: () => popSelf(c, t),
          ),
        OBtn('إلغاء', onTap: () => popSelf(c)),
      ];
    },
  );
  if (t != null) then(t);
}

/// زيادة المهلة بعدد أيام.
Future<void> extendTaskDue(BuildContext context, TaskItem t) async {
  final s = context.read<AppState>();
  final r = await showAppSheet<int>(
    context,
    title: 'زيادة المهلة',
    sub:
        '«${t.title}» · ${s.member(t.assigneeId)?.name ?? ''} · المهلة الحالية حتى ${wdmy(t.due)}',
    children: (c) {
      final p = AppPalette.of(c);
      return [
        for (final d in const [1, 2, 3, 7, 15])
          OptRow(
            icon: 'clock',
            title: d == 1 ? 'يوم واحد' : (d == 2 ? 'يومان' : daysCount(d)),
            sub: 'المهلة الجديدة حتى ${wdmy(addDays(t.due, d))}',
            tint: p.ch,
            iconColor: p.gold,
            onTap: () => popSelf(c, d),
          ),
        OBtn('إلغاء', onTap: () => popSelf(c)),
      ];
    },
  );
  if (r != null)
    await s.setTaskDue(t, addDays(t.due, r), extend: true);
}

/// تعديل المهلة بتاريخ جديد.
Future<void> editTaskDue(BuildContext context, TaskItem t) async {
  final s = context.read<AppState>();
  final r = await pickDate(
    context,
    initial: t.due.isBefore(today()) ? today() : t.due,
    first: today(),
    help: 'آخر يوم في المهلة',
  );
  if (r != null) await s.setTaskDue(t, r, extend: r.isAfter(t.due));
}

/// إسناد مهمة (المالك ومدير المكتب)، من الملف أو من نموذج/قرار/حكم أو مهمة عامة.
class AssignTaskScreen extends StatefulWidget implements EntryScreen {
  const AssignTaskScreen({super.key, this.fileId, this.taskId, this.formId});
  final String? fileId;
  final String? taskId; // إعادة الإسناد
  final String? formId; // إسناد من نموذج أو قرار أو حكم: تنتقل بياناته للمهمة
  @override
  State<AssignTaskScreen> createState() => _AssignTaskScreenState();
}

const kTaskTitleChips = [
  'اتخاذ اللازم نحو الطعن',
  'تقديم المستندات',
  'إعداد مذكرة',
  'حضور جلسة',
  'متابعة لدى المأمورية',
  'السداد',
  'التواصل مع العميل',
];
const kTaskNoteChips = [
  'عاجل',
  'يرجى الإفادة بما تم',
  'المستندات مرفقة',
  'التنسيق مع العميل',
  'مراجعة الملف أولاً',
];

class _AssignTaskScreenState extends State<AssignTaskScreen> {
  String? assignee;
  String? fileId;
  String formId = '';
  late final TextEditingController title, details;
  DateTime? due;
  final reminders = <String>{'يوم الإسناد', 'منتصف المدة', 'قبل الميعاد بيوم'};
  String? err;
  final fc = FormCheck();
  TaskItem? existing;
  final pending = <PickedDoc>[];

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    existing = s.tasks.where((t) => t.id == widget.taskId).firstOrNull;
    formId = existing?.formId ?? widget.formId ?? '';
    final form = s.forms.where((x) => x.id == formId).firstOrNull;
    fileId = existing?.fileId ?? form?.fileId ?? widget.fileId;
    assignee = existing?.assigneeId;
    title = TextEditingController(
      text: existing?.title ?? (form == null ? '' : defaultTaskTitle(form)),
    );
    details = TextEditingController(text: existing?.details ?? '');
    due = existing?.due;
    if (existing != null) {
      reminders
        ..clear()
        ..addAll(existing!.reminders);
    }
  }

  Future<void> _save() async {
    fc.clear();
    if (assignee == null)
      fc.add('assignee', 'اختر العضو الذي تُسند إليه المهمة');
    if (title.text.trim().isEmpty)
      fc.add(
        'title',
        'عنوان المهمة إلزامي: اكتب المطلوب في سطر واحد، أو اختر من الاختيارات تحته',
      );
    if (due == null)
      fc.add(
        'due',
        'المهلة إلزامية: اختر المدة أو التاريخ، ومنها تُحسب التذكيرات',
      );
    setState(() => err = null);
    if (!fc.report(context)) return;
    final s = context.read<AppState>();
    TaskItem t;
    if (existing != null) {
      t = existing!
        ..assigneeId = assignee!
        ..title = title.text.trim()
        ..details = details.text.trim()
        ..due = due!
        ..fileId = fileId
        ..reminders = reminders.toList()
        ..assignedById = s.me!.id;
      await s.assignTask(t, reassign: true);
    } else {
      t = TaskItem(
        id: newId(),
        fileId: fileId,
        formId: formId,
        title: title.text.trim(),
        details: details.text.trim(),
        assigneeId: assignee!,
        assignedById: s.me!.id,
        due: due!,
        reminders: reminders.toList(),
      );
      await s.assignTask(t);
    }
    if (pending.isNotEmpty) await s.addTaskAttachments(t, pending);
    if (mounted) popSelf(context);
  }

  Widget _dueChips(AppPalette p, TaxForm? form, AppState s) {
    final now = today();
    final opts = <(String, DateTime)>[
      ('3 أيام', addDays(now, 3)),
      ('أسبوع', addDays(now, 7)),
      ('15 يوماً', addDays(now, 15)),
      ('30 يوماً', addDays(now, 30)),
    ];
    final fd = form != null && form.appealable
        ? s.formDue(form).effective
        : null;
    if (fd != null && fd.isAfter(addDays(now, 2)))
      opts.add(('قبل آخر ميعاد بيومين', addDays(fd, -2)));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in opts)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Material(
                color: due != null && dayOnly(due!) == dayOnly(o.$2)
                    ? p.golds
                    : p.chip,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: due != null && dayOnly(due!) == dayOnly(o.$2)
                        ? p.gold
                        : Colors.transparent,
                  ),
                ),
                child: InkWell(
                  mouseCursor: WidgetStateMouseCursor.clickable,
                  customBorder: const StadiumBorder(),
                  onTap: () => setState(() => due = o.$2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Text(o.$1, style: txt(FS.meta, p.ink)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(fileId);
    final form = s.forms.where((x) => x.id == formId).firstOrNull;
    final people = s.activeMembers.where((m) => m.id != s.me?.id).toList();
    final a = s.member(assignee);
    final saved = existing == null
        ? const <Attachment>[]
        : s.attachmentsOfTask(existing!.id);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: existing != null ? 'إعادة الإسناد' : 'إسناد مهمة',
            sub: form != null
                ? '${form.name} · ملف ${f?.codeLabel ?? ''}'
                : (f != null ? 'ملف ${f.codeLabel} · ${f.title}' : 'مهمة عامة'),
            badge: Law6Badge(f?.id, padding: const EdgeInsets.only(top: 6)),
            titleLines: 1,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (form != null) ...[
                  SectionTitle(
                    'بيانات ${form.name}',
                    size: FS.sub,
                    trailing: Text(
                      'تنتقل للمهمة كما هي',
                      style: txt(FS.cap, p.mut),
                    ),
                  ),
                  const Gap(6),
                  FormFactsCard(form: form),
                  const Gap(4),
                  Text(
                    'يراها العضو للاطلاع فقط، ولا يعدّل بيانات السجل',
                    style: txt(FS.cap, p.mut),
                  ),
                  const Gap(14),
                ],
                fc.wrap(
                  'assignee',
                  AppField(
                    label: 'إسناد إلى',
                    required: true,
                    error: fc.err('assignee'),
                    icon: 'users',
                    dropdown: true,
                    value: a == null ? '' : '${a.name} · ${a.job}',
                    placeholder: 'اختر العضو',
                    onTap: () async {
                      final r = await pickFromList(
                        context,
                        title: 'إسناد إلى',
                        options: people
                            .map((m) => '${m.name} · ${m.job}')
                            .toList(),
                        selected: a == null ? null : '${a.name} · ${a.job}',
                      );
                      if (r == null) return;
                      final m = people.firstWhere(
                        (m) => '${m.name} · ${m.job}' == r,
                      );
                      // الملف السري: لا تُسند المهمة إلا لمن يرى الملف (قراره 3)، والتطبيق يقترح إضافته.
                      if (f != null && !s.memberSeesFile(m, f)) {
                        if (!context.mounted) return;
                        if (!s.canSetConfidential ||
                            !await confirm(
                              context,
                              'إضافة ${m.name} لمن يرى الملف؟',
                              f.confidential
                                  ? 'الملف ${f.codeLabel} سري و${m.name} لا يراه. لا تُسند المهمة إلا لمن يرى الملف.'
                                  : '${m.name} ليس لديه صلاحية عرض هذا النوع من الملفات.',
                              yes: f.confidential ? 'إضافة' : 'حسناً',
                            ) ||
                            !f.confidential) {
                          if (context.mounted && !s.canSetConfidential)
                            toast(
                              context,
                              '${m.name} لا يرى هذا الملف، فلا تُسند له المهمة',
                            );
                          return;
                        }
                        await s.setFileConfidential(f, true, {
                          for (final x in s.activeMembers)
                            if (x.role == Role.staff && s.memberSeesFile(x, f))
                              x.id,
                          m.id,
                        });
                      }
                      setState(() => assignee = m.id);
                    },
                  ),
                ),
                const Gap(12),
                if (form == null) ...[
                  AppField(
                    label: 'الملف',
                    icon: 'folder',
                    dropdown: true,
                    value: f == null ? '' : 'ملف ${f.codeLabel} · ${f.title}',
                    placeholder: 'بدون ملف (مهمة عامة)',
                    onTap: () async {
                      final r = await chooseFile(
                        context,
                        title: 'المهمة على أي ملف؟',
                      );
                      if (r != null) setState(() => fileId = r.id);
                    },
                  ),
                  const Gap(12),
                ],
                fc.wrap(
                  'title',
                  AppField(
                    label: 'المطلوب (عنوان المهمة)',
                    controller: title,
                    required: true,
                    error: fc.err('title'),
                  ),
                ),
                const Gap(6),
                QuickChips(
                  controller: title,
                  options: kTaskTitleChips,
                  onChanged: () => setState(() {}),
                ),
                const Gap(12),
                AppField(
                  label: 'ملاحظات للعضو',
                  controller: details,
                  multiline: true,
                ),
                const Gap(6),
                QuickChips(
                  controller: details,
                  options: kTaskNoteChips,
                  append: true,
                  onChanged: () => setState(() {}),
                ),
                const Gap(12),
                fc.wrap(
                  'due',
                  AppField(
                    label: 'المهلة (آخر يوم للتنفيذ)',
                    required: true,
                    error: fc.err('due'),
                    icon: 'clock',
                    dropdown: true,
                    value: due == null
                        ? ''
                        : '${wdmy(due!)} · ${daysCount(daysBetween(today(), due!).clamp(0, 9999))}',
                    placeholder: 'اختر المهلة',
                    onTap: () async {
                      final r = await pickDate(
                        context,
                        initial: due ?? addDays(today(), 3),
                        first: today(),
                        help: 'آخر يوم في المهلة',
                      );
                      if (r != null) setState(() => due = r);
                    },
                  ),
                ),
                const Gap(6),
                _dueChips(p, form, s),
                const Gap(12),
                Text(
                  'تذكيرات خلال المهلة',
                  style: txt(FS.meta, p.ink, w: FontWeight.w600),
                ),
                const Gap(6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in const [
                      'يوم الإسناد',
                      'منتصف المدة',
                      'قبل الميعاد بيوم',
                      'يوم الميعاد',
                    ])
                      Tap(
                        onTap: () => setState(
                          () => reminders.contains(r)
                              ? reminders.remove(r)
                              : reminders.add(r),
                        ),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: reminders.contains(r) ? p.golds : p.surf,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: reminders.contains(r) ? p.gold : p.line,
                              width: reminders.contains(r) ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (reminders.contains(r)) ...[
                                AppIcon(
                                  'check',
                                  color: p.goldt,
                                  size: 14,
                                  weight: 2.4,
                                ),
                                const Gap(5),
                              ],
                              Text(
                                r.replaceAll('الميعاد', 'نهاية المهلة'),
                                style: txt(
                                  FS.meta,
                                  reminders.contains(r) ? p.goldt : p.mut,
                                  w: reminders.contains(r)
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const Gap(14),
                SectionTitle(
                  'مرفقات للعضو',
                  size: FS.sub,
                  trailing: Text(
                    docsCount(saved.length + pending.length),
                    style: txt(FS.meta, p.mut),
                  ),
                ),
                const Gap(6),
                for (final x in saved)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AttachmentTile(
                      a: x,
                      onDelete: () => deleteAttachmentFlow(context, x),
                    ),
                  ),
                for (final d in pending)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PendingDocTile(
                      doc: d,
                      onRemove: () => setState(() => pending.remove(d)),
                    ),
                  ),
                OBtn(
                  'إضافة مرفق',
                  icon: 'plus',
                  onTap: () async {
                    final docs = await chooseDocs(
                      context,
                      sub: 'تُحفظ مع المهمة ويراها العضو',
                      nameHint: 'مرفق المهمة',
                    );
                    if (docs.isNotEmpty && mounted)
                      setState(() => pending.addAll(docs));
                  },
                ),
                const Gap(10),
                Text(
                  'تظهر المهمة في «مهامي» عند ${a?.name ?? 'العضو'}، ويصله إشعار وتذكيرات',
                  style: txt(FS.meta, p.mut),
                ),
                if (err != null) ...[
                  const Gap(8),
                  Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                existing != null ? 'إعادة الإسناد' : 'إسناد المهمة',
                icon: 'assign',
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

/// النص الافتراضي للمهمة المسندة من سجل: نماذج الفحص = تقديم المستندات، وغيرها = اتخاذ اللازم نحو الطعن.
String defaultTaskTitle(TaxForm f) =>
    f.isExam ? 'تقديم المستندات' : 'اتخاذ اللازم نحو الطعن';

/// ما يُعرض في بطاقة المهمة: بيانات السجل الذي أُسندت منه (للقراءة) ومرفقات المهمة.
List<Widget> taskExtras(BuildContext context, AppState s, TaskItem t) {
  final p = AppPalette.of(context);
  final form = t.formId.isEmpty
      ? null
      : s.forms.where((x) => x.id == t.formId).firstOrNull;
  final atts = s.attachmentsOfTask(t.id);
  return [
    if (form != null) ...[
      const Gap(8),
      OBtn(
        'بيانات ${form.name}${form.taxType.isNotEmpty ? ' · ${form.taxType}' : ''}',
        icon: 'eye',
        onTap: () => showFormDetail(
          context,
          form,
          readOnly:
              t.assigneeId == s.me?.id &&
              !s.can('${formSection(form.category)}.edit'),
        ),
      ),
    ],
    if (atts.isNotEmpty) ...[
      const Gap(8),
      Text('مرفقات المهمة', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
      const Gap(4),
      for (final a in atts)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: AttachmentTile(a: a),
        ),
    ],
  ];
}

/// مهامي (عند العضو). العضو لا يحوّل المهمة لزميل.
class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});
  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  String filter = 'الكل';
  final _q = TextEditingController();
  final notes = <String, TextEditingController>{};

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    List<TaskItem> listFor(String filter) {
      var list = s.myTasks;
      if (filter == 'جديدة')
        list = list.where((t) => t.status == TaskStatus.newTask).toList();
      if (filter == 'جارية')
        list = list.where((t) => t.status == TaskStatus.doing).toList();
      if (filter == 'تمت')
        list = list.where((t) => t.status == TaskStatus.done).toList();
      if (filter == 'الكل')
        list = [
          ...list.where((t) => t.status != TaskStatus.done),
          ...list.where((t) => t.status == TaskStatus.done),
        ];
      final q = _q.text.trim();
      if (q.isNotEmpty)
        list = list
            .where(
              (t) =>
                  textMatches(t.title, q) ||
                  textMatches(t.details, q) ||
                  textMatches(s.member(t.assigneeId)?.name ?? '', q) ||
                  textMatches(s.file(t.fileId)?.title ?? '', q),
            )
            .toList();
      return list;
    }

    const tabs = ['الكل', 'جديدة', 'جارية', 'تمت'];
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'مهامي',
            sub: '${s.me?.name} · ${s.me?.job}',
            extra: FilterChips(
              options: tabs,
              selected: filter,
              onChanged: (v) => setState(() => filter = v),
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: tabs,
              selected: filter,
              onChanged: (v) => setState(() => filter = v),
              builder: (context, tab) {
                final list = listFor(tab);
                return SearchScope(query: _q.text, section: 'tasks', child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    BodySearch(
                      section: 'tasks',
                      controller: _q,
                      hint: 'بحث في المهام: عنوان، موظف، ملف',
                      onChanged: (_) => setState(() {}),
                    ),
                    const Gap(12),
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا توجد مهام هنا',
                        icon: 'assign',
                      ),
                    for (final t in list) ...[
                      _card(context, s, t),
                      const Gap(10),
                    ],
                  ],
                ));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, AppState s, TaskItem t) {
    final p = AppPalette.of(context);
    final f = s.file(t.fileId);
    final urged = t.urgedAt != null && t.status != TaskStatus.done;
    final note = notes.putIfAbsent(t.id, () => TextEditingController());
    return AppCard(
      padding: const EdgeInsets.all(12),
      opacity: t.status == TaskStatus.done ? 0.75 : 1,
      border: urged ? Border.all(color: p.red, width: 1.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              taskRing(p, t, 56),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (urged)
                          Pill(
                            'استعجال',
                            bg: p.redSoft,
                            fg: p.red,
                            icon: 'urgent',
                          ),
                        statusChip(p, t),
                      ],
                    ),
                    const Gap(3),
                    HiText(
                      t.title,
                      style: txt(FS.data, p.ink, w: FontWeight.w600),
                    ),
                    if (f != null)
                      Law6Line(
                        fileId: f.id,
                        start: 80,
                        name: HiText('ملف ${f.codeLabel} · ${f.title}', style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    Text('المهلة حتى ${wdm(t.due)}', style: txt(FS.meta, p.mut)),
                  ],
                ),
              ),
            ],
          ),
          if (t.details.isNotEmpty) ...[
            const Gap(8),
            Text(t.details, style: txt(FS.body, p.ink, height: 1.6)),
          ],
          ...taskExtras(context, s, t),
          const Gap(6),
          Text(
            'أسندها ${s.member(t.assignedById)?.name ?? ''}${urged ? ' · استعجال ${relative(t.urgedAt!)}' : ''}',
            style: txt(FS.meta, p.mut),
          ),
          if (t.status == TaskStatus.done && t.doneNote.isNotEmpty) ...[
            const Gap(6),
            NoteBox(icon: 'check', text: t.doneNote, bg: p.wab, fg: p.wai),
          ],
          if (t.status == TaskStatus.newTask) ...[
            const Gap(10),
            Row(
              children: [
                Expanded(
                  child: PBtn(
                    'بدء التنفيذ',
                    onTap: () => s.setTaskStatus(t, TaskStatus.doing),
                  ),
                ),
                const Gap(8),
                Expanded(
                  child: OBtn(
                    'تم التنفيذ',
                    icon: 'check',
                    onTap: () => s.setTaskStatus(t, TaskStatus.done),
                  ),
                ),
              ],
            ),
          ],
          if (t.status == TaskStatus.doing) ...[
            const Gap(10),
            AppField(
              label: 'ما تم (اختياري)',
              controller: note,
              multiline: true,
              minLines: 2,
              placeholder: 'اكتب أو اضغط الميكروفون واحكِ ما تم',
            ),
            const Gap(10),
            PBtn(
              'تأكيد تم التنفيذ',
              icon: 'check',
              onTap: () =>
                  s.setTaskStatus(t, TaskStatus.done, note: note.text.trim()),
            ),
            const Gap(6),
            Text(
              'يصل إشعار للمالك ومدير المكتب بأنه تم التنفيذ',
              textAlign: TextAlign.center,
              style: txt(FS.cap, p.mut),
            ),
          ],
        ],
      ),
    );
  }
}

/// المهام المسندة (المالك ومدير المكتب).
class AssignedTasksScreen extends StatefulWidget {
  const AssignedTasksScreen({super.key});
  @override
  State<AssignedTasksScreen> createState() => _AssignedTasksScreenState();
}

class _AssignedTasksScreenState extends State<AssignedTasksScreen> {
  String filter = 'الكل';
  final _q = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    List<TaskItem> listFor(String filter) {
      var list = s.assignedTasks;
      final t0 = today();
      if (filter == 'جارية')
        list = list
            .where((t) => t.status != TaskStatus.done && !t.due.isBefore(t0))
            .toList();
      if (filter == 'متأخرة')
        list = list
            .where((t) => t.status != TaskStatus.done && t.due.isBefore(t0))
            .toList();
      if (filter == 'تمت')
        list = list.where((t) => t.status == TaskStatus.done).toList();
      final q = _q.text.trim();
      if (q.isNotEmpty)
        list = list
            .where(
              (t) =>
                  textMatches(t.title, q) ||
                  textMatches(t.details, q) ||
                  textMatches(s.member(t.assigneeId)?.name ?? '', q) ||
                  textMatches(s.file(t.fileId)?.title ?? '', q),
            )
            .toList();
      return list;
    }

    final list = listFor(filter);
    const tabs = ['الكل', 'جارية', 'متأخرة', 'تمت'];
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'المهام المسندة',
            sub: 'تتابعها أنت ومدير المكتب',
            right: [
              if (s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير المهام المسندة',
                  onTap: () => showExportSheet(context, tasksReport(s, list)),
                ),
              if (isDesktop) AddWord('إسناد مهمة جديدة', key: const Key('add-task'), onTap: () => pushFull(context, const AssignTaskScreen())),
            ],
            extra: FilterChips(
              options: tabs,
              selected: filter,
              onChanged: (v) => setState(() => filter = v),
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: tabs,
              selected: filter,
              onChanged: (v) => setState(() => filter = v),
              builder: (context, tab) {
                final list = listFor(tab);
                return SearchScope(query: _q.text, section: 'tasks', child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    BodySearch(
                      section: 'tasks',
                      controller: _q,
                      hint: 'بحث في المهام: عنوان، موظف، ملف',
                      onChanged: (_) => setState(() {}),
                    ),
                    const Gap(12),
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا توجد مهام هنا',
                        icon: 'assign',
                      ),
                    for (final t in list) ...[
                      _card(context, s, t),
                      const Gap(10),
                    ],
                  ],
                ));
              },
            ),
          ),
          if (!isDesktop) BottomActions(
            children: [
              PBtn(
                'إسناد مهمة جديدة',
                icon: 'assign',
                onTap: () => pushFull(context, const AssignTaskScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static double _chipW(BuildContext context) => 84 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);

  Widget _card(BuildContext context, AppState s, TaskItem t) {
    final p = AppPalette.of(context);
    final m = s.member(t.assigneeId);
    final f = s.file(t.fileId);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              taskRing(p, t, 48),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // 1.62: شارة واحدة على السطر الأول بجوار الحالة، فلا يزيد ارتفاع الكارت.
                        Expanded(
                          child: Law6Line(
                            fileId: f?.id,
                            end: (isDesktop ? _chipW(context) + 18 : 12) + (s.canAny(kTaskManagePerms) && (isDesktop || t.status != TaskStatus.done) ? 44 : 0),
                            name: Row(
                              children: [
                                Flexible(child: HiText(m?.name ?? '', style: txt(FS.body, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                // الموبايل بشارة: الوظيفة تُترك لاسم العضو حتى يُقرأ.
                                if ((m?.job ?? '').isNotEmpty && (isDesktop || !Law6Badge.shows(s, f?.id))) ...[
                                  const Gap(6),
                                  Flexible(child: Text(m!.job, style: txt(FS.cap, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const Gap(6),
                        // الكمبيوتر: عرض ثابت للحالة حتى تبقى الشارات تحت بعضها.
                        isDesktop ? SizedBox(width: _chipW(context), child: Align(alignment: AlignmentDirectional.centerEnd, child: statusChip(p, t))) : statusChip(p, t),
                      ],
                    ),
                    HiText(t.title, style: txt(13.5, p.ink, w: FontWeight.w600)),
                    Text(
                      '${f != null ? 'ملف ${f.codeLabel} · ' : ''}المهلة حتى ${wdm(t.due)}',
                      style: txt(FS.meta, p.mut),
                    ),
                    Text(
                      'آخر تحديث: ${t.lastUpdate} ${relative(t.updatedAt)}',
                      style: txt(FS.cap, p.mut),
                    ),
                  ],
                ),
              ),
              // الكمبيوتر: مكان زر الخيارات محفوظ في المهمة المنتهية، فتبقى الشارات تحت بعضها.
              if (isDesktop && t.status == TaskStatus.done && s.canAny(kTaskManagePerms)) const SizedBox(width: 44),
              if (t.status != TaskStatus.done &&
                  s.canAny(kTaskManagePerms)) ...[
                const Gap(8),
                CardOptionsBtn(
                  title: t.title,
                  sub:
                      '${m?.name ?? ''}${f != null ? ' · ملف ${f.codeLabel}' : ''}',
                  actions: () => [
                    if (s.can('tasks.deadline')) ...[
                      MenuAction(
                        'clock',
                        'زيادة المهلة',
                        'أيام إضافية على المهلة الحالية',
                        () => extendTaskDue(context, t),
                      ),
                      MenuAction(
                        'cal',
                        'تعديل المهلة',
                        'تاريخ جديد لآخر يوم في المهلة',
                        () => editTaskDue(context, t),
                      ),
                    ],
                    if (s.can('tasks.urge') && m?.deleted != true)
                      MenuAction(
                        'urgent',
                        'استعجال',
                        'إشعار أو رسالة واتساب جاهزة لـ ${m?.name ?? 'المسؤول'}',
                        () => push(context, UrgeTaskScreen(taskId: t.id)),
                      ),
                    if (s.can('tasks.reassign'))
                      MenuAction(
                        'assign',
                        'إعادة الإسناد',
                        'لعضو آخر أو بتعديل البيانات',
                        () => pushFull(context, AssignTaskScreen(taskId: t.id)),
                      ),
                    if (s.can('tasks.reassign'))
                      MenuAction(
                        'check',
                        'تنفيذ بنفسه',
                        'تتسجل المهمة باسمك وتتعلم «تمت»',
                        () async {
                          if (await confirm(
                            context,
                            'تنفيذ المهمة بنفسك؟',
                            'المهمة هتتسجل باسمك وتتعلم «تمت».',
                            yes: 'تم',
                          ))
                            await s.doMyself(t);
                        },
                      ),
                    if (s.can('tasks.delete'))
                      MenuAction(
                        'trash',
                        'حذف المهمة',
                        'تُحذف نهائياً من مهام ${m?.name ?? 'العضو'}',
                        () async {
                          if (await confirm(
                            context,
                            'حذف المهمة؟',
                            '«${t.title}» تُحذف نهائياً، ومعها مرفقاتها ومتابعتها.',
                            yes: 'حذف',
                            who: 'صاحب المهمة ومن أسندها، وكل أعضاء المكتب مع المزامنة التالية',
                            undo: kUndoNever,
                            danger: true,
                          ))
                            await s.deleteTask(t);
                        },
                        danger: true,
                      ),
                  ],
                ),
              ],
            ],
          ),
          ...taskExtras(context, s, t),
          if (t.doneNote.isNotEmpty) ...[
            const Gap(6),
            NoteBox(icon: 'check', text: t.doneNote, bg: p.wab, fg: p.wai),
          ],
        ],
      ),
    );
  }
}

/// الاستعجال: إشعار على الموبايل أو واتساب برسالة جاهزة.
class UrgeTaskScreen extends StatefulWidget {
  const UrgeTaskScreen({super.key, required this.taskId});
  final String taskId;
  @override
  State<UrgeTaskScreen> createState() => _UrgeTaskScreenState();
}

class _UrgeTaskScreenState extends State<UrgeTaskScreen> {
  bool wa = true;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final t = s.tasks.firstWhere((x) => x.id == widget.taskId);
    final m = s.member(t.assigneeId)!;
    final f = s.file(t.fileId);
    final msg =
        'الأستاذ ${m.firstTwo}،\nبخصوص ${f != null ? 'ملف رقم ${f.codeLabel} (${f.title}): ' : ''}${t.title}.\nيرجى سرعة الإنجاز في الميعاد المحدد ${wdmy(t.due)}، أو سرعة اتخاذ اللازم.';
    Widget opt(bool isWa, String icon, String title, String sub, Color ic) {
      final sel = wa == isWa;
      return Expanded(
        child: Material(
          color: sel ? p.ch : p.surf,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: sel ? p.gold : p.line,
              width: sel ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => wa = isWa),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: sel ? p.ch2 : p.chip,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(icon, color: ic, size: 18),
                  ),
                  const Gap(6),
                  Text(
                    title,
                    style: txt(13.5, sel ? p.onch : p.ink, w: FontWeight.w600),
                  ),
                  Text(sub, style: txt(FS.cap, sel ? p.onch2 : p.mut)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'استعجال المهمة',
            sub: f != null ? 'ملف ${f.codeLabel} · ${f.title}' : null,
            badge: Law6Badge(f?.id, padding: const EdgeInsets.only(top: 6)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Row(
                    children: [
                      taskRing(p, t, 52),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              style: txt(13.5, p.ink, w: FontWeight.w600),
                            ),
                            Text(
                              'مسندة إلى ${m.name} · ميعاد ${wdm(t.due)}',
                              style: txt(FS.meta, p.mut),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                Text(
                  'طريقة الاستعجال',
                  style: txt(FS.meta, p.ink, w: FontWeight.w600),
                ),
                const Gap(6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    opt(
                      false,
                      'bell',
                      'إشعار على الموبايل',
                      'يظهر عنده فوراً',
                      wa ? p.ink : p.gold,
                    ),
                    const Gap(8),
                    opt(
                      true,
                      'wa',
                      'واتساب',
                      'يفتح المحادثة برسالة جاهزة',
                      const Color(0xFF6FD39B),
                    ),
                  ],
                ),
                const Gap(12),
                if (wa) ...[
                  Text(
                    'معاينة الرسالة',
                    style: txt(FS.meta, p.ink, w: FontWeight.w600),
                  ),
                  const Gap(6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: p.wab,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(4),
                      ),
                    ),
                    child: Text(
                      msg,
                      style: txt(
                        FS.body,
                        p.dark ? p.ink : const Color(0xFF173B28),
                        height: 1.85,
                      ),
                    ),
                  ),
                  const Gap(6),
                  Text(
                    'إلى ${m.name} · ${m.phone} · تقدر تعدّل الرسالة في واتساب قبل الإرسال',
                    style: txt(FS.cap, p.mut),
                  ),
                ] else
                  NoteBox(
                    icon: 'bell',
                    text:
                        'يصل ${m.name} إشعار «استعجال من ${s.me?.name}» على التطبيق فوراً.${s.repo.isRemote ? '' : ' (في النسخة التجريبية يظهر على هذا الجهاز عند دخوله، وبعد ربط الخادم يصل على موبايله)'}',
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Material(
              color: p.ch,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: p.gold, width: 1.5),
              ),
              child: InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  if (wa) {
                    await s.markUrged(t);
                    await openWhatsApp(m.phone, msg);
                  } else {
                    await s.urgeByNotice(t);
                    if (context.mounted) {
                      doneToast(
                        'تم إرسال الاستعجال إلى ${m.name}',
                        context: context,
                      );
                      popSelf(context);
                    }
                  }
                },
                child: SizedBox(
                  height: 50,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(
                        wa ? 'wa' : 'bell',
                        color: wa ? const Color(0xFF6FD39B) : p.gold,
                        size: 19,
                      ),
                      const Gap(8),
                      Text(
                        wa ? 'فتح واتساب بالرسالة' : 'إرسال الإشعار',
                        style: txt(14.5, p.onch, w: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
