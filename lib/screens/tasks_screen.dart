import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../logic/search.dart';
import '../services/contact.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';

Widget statusChip(AppPalette p, TaskItem t) {
  final late = t.status != TaskStatus.done && t.due.isBefore(today());
  if (late) return Pill('متأخرة', bg: p.redSoft, fg: p.red);
  switch (t.status) {
    case TaskStatus.newTask:
      return Pill('جديدة', bg: p.golds, fg: p.goldt);
    case TaskStatus.doing:
      return Pill('جارية', bg: p.dark ? p.chip : const Color(0xFFE4ECF7), fg: p.dark ? const Color(0xFF8FB4F0) : const Color(0xFF1F4E9C));
    case TaskStatus.done:
      return Pill('تمت', bg: p.wab, fg: p.grn);
  }
}

Widget taskRing(AppPalette p, TaskItem t, double size) {
  if (t.status == TaskStatus.done) return DoneDot(size: size);
  final left = daysLeft(t.due);
  if (left < 0) return LateDot(days: -left, size: size);
  final total = t.due.difference(dayOnly(t.createdAt)).inDays.clamp(1, 999);
  return Ring(days: left, total: total, color: urgencyColor(p, left), size: size);
}

class TaskMiniTile extends StatelessWidget {
  const TaskMiniTile({super.key, required this.task});
  final TaskItem task;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    return AppCard(
      onTap: () => push(context, task.assigneeId == s.me?.id ? const MyTasksScreen() : const AssignedTasksScreen()),
      child: Row(
        children: [
          taskRing(p, task, 44),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: txt(FS.body, p.ink, w: FontWeight.w600)),
                Text('${s.member(task.assigneeId)?.name} · ${wdm(task.due)}', style: txt(FS.cap, p.mut)),
              ],
            ),
          ),
          statusChip(p, task),
        ],
      ),
    );
  }
}

/// إسناد مهمة (المالك ومدير المكتب).
class AssignTaskScreen extends StatefulWidget {
  const AssignTaskScreen({super.key, this.fileId, this.taskId});
  final String? fileId;
  final String? taskId; // إعادة الإسناد
  @override
  State<AssignTaskScreen> createState() => _AssignTaskScreenState();
}

class _AssignTaskScreenState extends State<AssignTaskScreen> {
  String? assignee;
  String? fileId;
  late final TextEditingController title, details;
  DateTime? due;
  final reminders = <String>{'يوم الإسناد', 'منتصف المدة', 'قبل الميعاد بيوم'};
  String? err;
  final fc = FormCheck();
  TaskItem? existing;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    existing = s.tasks.where((t) => t.id == widget.taskId).firstOrNull;
    fileId = existing?.fileId ?? widget.fileId;
    assignee = existing?.assigneeId;
    title = TextEditingController(text: existing?.title ?? '');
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
    if (assignee == null) fc.add('assignee', 'اختر العضو الذي تُسند إليه المهمة');
    if (title.text.trim().isEmpty) fc.add('title', 'عنوان المهمة إلزامي: اكتب المطلوب في سطر واحد، مثل «إعداد مذكرة الطعن»');
    if (due == null) fc.add('due', 'ميعاد التنفيذ إلزامي: اختر التاريخ، ومنه تُحسب التذكيرات');
    setState(() => err = null);
    if (!fc.report(context)) return;
    final s = context.read<AppState>();
    if (existing != null) {
      existing!
        ..assigneeId = assignee!
        ..title = title.text.trim()
        ..details = details.text.trim()
        ..due = due!
        ..fileId = fileId
        ..reminders = reminders.toList()
        ..assignedById = s.me!.id;
      await s.assignTask(existing!, reassign: true);
    } else {
      await s.assignTask(TaskItem(id: newId(), fileId: fileId, title: title.text.trim(), details: details.text.trim(), assigneeId: assignee!, assignedById: s.me!.id, due: due!, reminders: reminders.toList()));
    }
    if (mounted) {
      popSelf(context);
      doneToast('تم إسناد المهمة إلى ${s.member(assignee)?.name}', context: context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(fileId);
    final people = s.activeMembers.where((m) => m.id != s.me?.id).toList();
    final a = s.member(assignee);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: existing != null ? 'إعادة الإسناد' : 'إسناد مهمة', sub: f != null ? 'ملف ${f.codeLabel} · ${f.title}' : 'مهمة عامة'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                fc.wrap('assignee', AppField(
                  label: 'إسناد إلى',
                  required: true,
                  error: fc.err('assignee'),
                  icon: 'users',
                  dropdown: true,
                  value: a == null ? '' : '${a.name} · ${a.job}',
                  placeholder: 'اختر العضو',
                  onTap: () async {
                    final r = await pickFromList(context, title: 'إسناد إلى', options: people.map((m) => '${m.name} · ${m.job}').toList(), selected: a == null ? null : '${a.name} · ${a.job}');
                    if (r != null) setState(() => assignee = people.firstWhere((m) => '${m.name} · ${m.job}' == r).id);
                  },
                )),
                const Gap(12),
                AppField(
                  label: 'الملف',
                  icon: 'folder',
                  dropdown: true,
                  value: f == null ? '' : 'ملف ${f.codeLabel} · ${f.title}',
                  placeholder: 'بدون ملف (مهمة عامة)',
                  onTap: () async {
                    final r = await chooseFile(context, title: 'المهمة على أي ملف؟');
                    if (r != null) setState(() => fileId = r.id);
                  },
                ),
                const Gap(12),
                fc.wrap('title', AppField(label: 'عنوان المهمة', controller: title, required: true, error: fc.err('title'))),
                const Gap(12),
                AppField(label: 'تفاصيل المهمة', controller: details, multiline: true),
                const Gap(12),
                fc.wrap('due', AppField(
                  label: 'ميعاد التنفيذ',
                  required: true,
                  error: fc.err('due'),
                  icon: 'cal',
                  dropdown: true,
                  value: due == null ? '' : wdmy(due!),
                  placeholder: 'اختر الميعاد',
                  onTap: () async {
                    final r = await pickDate(context, initial: due ?? today().add(const Duration(days: 3)), first: today());
                    if (r != null) setState(() => due = r);
                  },
                )),
                const Gap(12),
                Text('تذكيرات خلال المدة', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                const Gap(6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in const ['يوم الإسناد', 'منتصف المدة', 'قبل الميعاد بيوم', 'يوم الميعاد'])
                      GestureDetector(
                        onTap: () => setState(() => reminders.contains(r) ? reminders.remove(r) : reminders.add(r)),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: reminders.contains(r) ? p.golds : p.surf,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: reminders.contains(r) ? p.gold : p.line, width: reminders.contains(r) ? 1.5 : 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (reminders.contains(r)) ...[AppIcon('check', color: p.goldt, size: 14, weight: 2.4), const Gap(5)],
                              Text(r, style: txt(FS.meta, reminders.contains(r) ? p.goldt : p.mut, w: reminders.contains(r) ? FontWeight.w600 : FontWeight.w400)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const Gap(10),
                Text('تظهر المهمة في «مهامي» عند ${a?.name ?? 'العضو'}، ويصله إشعار وتذكيرات', style: txt(FS.meta, p.mut)),
                if (err != null) ...[const Gap(8), Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600))],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(existing != null ? 'إعادة الإسناد' : 'إسناد المهمة', icon: 'assign', onTap: _save),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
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
    var list = s.myTasks;
    if (filter == 'جديدة') list = list.where((t) => t.status == TaskStatus.newTask).toList();
    if (filter == 'جارية') list = list.where((t) => t.status == TaskStatus.doing).toList();
    if (filter == 'تمت') list = list.where((t) => t.status == TaskStatus.done).toList();
    if (filter == 'الكل') list = [...list.where((t) => t.status != TaskStatus.done), ...list.where((t) => t.status == TaskStatus.done)];
    final q = _q.text.trim();
    if (q.isNotEmpty) list = list.where((t) => textMatches(t.title, q) || textMatches(t.details, q) || textMatches(s.member(t.assigneeId)?.name ?? '', q) || textMatches(s.file(t.fileId)?.title ?? '', q)).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'مهامي',
            sub: '${s.me?.name} · ${s.me?.job}',
            extra: FilterChips(options: const ['الكل', 'جديدة', 'جارية', 'تمت'], selected: filter, onChanged: (v) => setState(() => filter = v)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                BodySearch(controller: _q, hint: 'بحث في المهام: عنوان، موظف، ملف', onChanged: (_) => setState(() {})),
                const Gap(12),
                if (list.isEmpty) const EmptyState(text: 'لا توجد مهام هنا', icon: 'assign'),
                for (final t in list) ...[_card(context, s, t), const Gap(10)],
              ],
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
                        if (urged) Pill('استعجال', bg: p.redSoft, fg: p.red, icon: 'urgent'),
                        statusChip(p, t),
                      ],
                    ),
                    const Gap(3),
                    Text(t.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                    Text('${f != null ? 'ملف ${f.codeLabel} · ${f.title} · ' : ''}ميعاد ${wdm(t.due)}', style: txt(FS.meta, p.mut)),
                  ],
                ),
              ),
            ],
          ),
          if (t.details.isNotEmpty) ...[const Gap(8), Text(t.details, style: txt(FS.body, p.ink, height: 1.6))],
          const Gap(6),
          Text('أسندها ${s.member(t.assignedById)?.name ?? ''}${urged ? ' · استعجال ${relative(t.urgedAt!)}' : ''}', style: txt(FS.meta, p.mut)),
          if (t.status == TaskStatus.done && t.doneNote.isNotEmpty) ...[const Gap(6), NoteBox(icon: 'check', text: t.doneNote, bg: p.wab, fg: p.wai)],
          if (t.status == TaskStatus.newTask) ...[
            const Gap(10),
            Row(
              children: [
                Expanded(child: PBtn('بدء التنفيذ', onTap: () => s.setTaskStatus(t, TaskStatus.doing))),
                const Gap(8),
                Expanded(
                  child: OBtn('تم التنفيذ', icon: 'check', onTap: () => s.setTaskStatus(t, TaskStatus.done)),
                ),
              ],
            ),
          ],
          if (t.status == TaskStatus.doing) ...[
            const Gap(10),
            AppField(label: 'ما تم (اختياري)', controller: note, multiline: true, minLines: 2, placeholder: 'اكتب أو اضغط الميكروفون واحكِ ما تم'),
            const Gap(10),
            PBtn(
              'تأكيد تم التنفيذ',
              icon: 'check',
              onTap: () => s.setTaskStatus(t, TaskStatus.done, note: note.text.trim()),
            ),
            const Gap(6),
            Text('يصل إشعار للمالك ومدير المكتب بأنه تم التنفيذ', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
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
    var list = s.assignedTasks;
    final t0 = today();
    if (filter == 'جارية') list = list.where((t) => t.status != TaskStatus.done && !t.due.isBefore(t0)).toList();
    if (filter == 'متأخرة') list = list.where((t) => t.status != TaskStatus.done && t.due.isBefore(t0)).toList();
    if (filter == 'تمت') list = list.where((t) => t.status == TaskStatus.done).toList();
    final q = _q.text.trim();
    if (q.isNotEmpty) list = list.where((t) => textMatches(t.title, q) || textMatches(t.details, q) || textMatches(s.member(t.assigneeId)?.name ?? '', q) || textMatches(s.file(t.fileId)?.title ?? '', q)).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'المهام المسندة',
            sub: 'تتابعها أنت ومدير المكتب',
            right: [HBtn(icon: 'export', label: 'تصدير المهام المسندة', onTap: () => showExportSheet(context, tasksReport(s, list)))],
            extra: FilterChips(options: const ['الكل', 'جارية', 'متأخرة', 'تمت'], selected: filter, onChanged: (v) => setState(() => filter = v)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                BodySearch(controller: _q, hint: 'بحث في المهام: عنوان، موظف، ملف', onChanged: (_) => setState(() {})),
                const Gap(12),
                if (list.isEmpty) const EmptyState(text: 'لا توجد مهام هنا', icon: 'assign'),
                for (final t in list) ...[_card(context, s, t), const Gap(10)],
              ],
            ),
          ),
          BottomActions(
            children: [PBtn('إسناد مهمة جديدة', icon: 'assign', onTap: () => pushFull(context, const AssignTaskScreen()))],
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, AppState s, TaskItem t) {
    final p = AppPalette.of(context);
    final m = s.member(t.assigneeId);
    final f = s.file(t.fileId);
    Widget b(String icon, String label, VoidCallback onTap) => Expanded(
      child: Material(
        color: p.surf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(icon, color: p.ink, size: 15),
                const Gap(5),
                Flexible(
                  child: Text(label, style: txt(FS.meta, p.ink, w: FontWeight.w600), maxLines: 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
                        Text(m?.name ?? '', style: txt(FS.body, p.ink, w: FontWeight.w600)),
                        const Gap(6),
                        Text(m?.job ?? '', style: txt(FS.cap, p.mut)),
                        const Spacer(),
                        statusChip(p, t),
                      ],
                    ),
                    Text(t.title, style: txt(13.5, p.ink, w: FontWeight.w600)),
                    Text('${f != null ? 'ملف ${f.codeLabel} · ' : ''}ميعاد ${wdm(t.due)}', style: txt(FS.meta, p.mut)),
                    Text('آخر تحديث: ${t.lastUpdate} ${relative(t.updatedAt)}', style: txt(FS.cap, p.mut)),
                  ],
                ),
              ),
            ],
          ),
          if (t.doneNote.isNotEmpty) ...[const Gap(6), NoteBox(icon: 'check', text: t.doneNote, bg: p.wab, fg: p.wai)],
          if (t.status != TaskStatus.done) ...[
            const Gap(10),
            Row(
              children: [
                b('urgent', 'استعجال', () => push(context, UrgeTaskScreen(taskId: t.id))),
                const Gap(6),
                b('assign', 'إعادة الإسناد', () => pushFull(context, AssignTaskScreen(taskId: t.id))),
                const Gap(6),
                b('check', 'تنفيذ بنفسه', () async {
                  if (await confirm(context, 'تنفيذ المهمة بنفسك؟', 'المهمة هتتسجل باسمك وتتعلم «تمت».', yes: 'تم')) await s.doMyself(t);
                }),
              ],
            ),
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
    final msg = 'الأستاذ ${m.firstTwo}،\nبخصوص ${f != null ? 'ملف رقم ${f.codeLabel} (${f.title}): ' : ''}${t.title}.\nيرجى سرعة الإنجاز في الميعاد المحدد ${wdmy(t.due)}، أو سرعة اتخاذ اللازم.';
    Widget opt(bool isWa, String icon, String title, String sub, Color ic) {
      final sel = wa == isWa;
      return Expanded(
        child: Material(
          color: sel ? p.ch : p.surf,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: sel ? p.gold : p.line, width: sel ? 1.5 : 1),
          ),
          child: InkWell(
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
                    decoration: BoxDecoration(color: sel ? p.ch2 : p.chip, borderRadius: BorderRadius.circular(10)),
                    alignment: Alignment.center,
                    child: AppIcon(icon, color: ic, size: 18),
                  ),
                  const Gap(6),
                  Text(title, style: txt(13.5, sel ? p.onch : p.ink, w: FontWeight.w600)),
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
          TopHeader(title: 'استعجال المهمة', sub: f != null ? 'ملف ${f.codeLabel} · ${f.title}' : null),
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
                            Text(t.title, style: txt(13.5, p.ink, w: FontWeight.w600)),
                            Text('مسندة إلى ${m.name} · ميعاد ${wdm(t.due)}', style: txt(FS.meta, p.mut)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                Text('طريقة الاستعجال', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                const Gap(6),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [opt(false, 'bell', 'إشعار على الموبايل', 'يظهر عنده فوراً', wa ? p.ink : p.gold), const Gap(8), opt(true, 'wa', 'واتساب', 'يفتح المحادثة برسالة جاهزة', const Color(0xFF6FD39B))]),
                const Gap(12),
                if (wa) ...[
                  Text('معاينة الرسالة', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                  const Gap(6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: p.wab,
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(4)),
                    ),
                    child: Text(msg, style: txt(FS.body, p.dark ? p.ink : const Color(0xFF173B28), height: 1.85)),
                  ),
                  const Gap(6),
                  Text('إلى ${m.name} · ${m.phone} · تقدر تعدّل الرسالة في واتساب قبل الإرسال', style: txt(FS.cap, p.mut)),
                ] else
                  NoteBox(icon: 'bell', text: 'يصل ${m.name} إشعار «استعجال من ${s.me?.name}» على التطبيق فوراً.${s.repo.isRemote ? '' : ' (في النسخة التجريبية يظهر على هذا الجهاز عند دخوله، وبعد ربط الخادم يصل على موبايله)'}'),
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
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  if (wa) {
                    await s.markUrged(t);
                    await openWhatsApp(m.phone, msg);
                  } else {
                    await s.urgeByNotice(t);
                    if (context.mounted) {
                      doneToast('تم إرسال الاستعجال إلى ${m.name}', context: context);
                      popSelf(context);
                    }
                  }
                },
                child: SizedBox(
                  height: 50,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(wa ? 'wa' : 'bell', color: wa ? const Color(0xFF6FD39B) : p.gold, size: 19),
                      const Gap(8),
                      Text(wa ? 'فتح واتساب بالرسالة' : 'إرسال الإشعار', style: txt(14.5, p.onch, w: FontWeight.w600)),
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
