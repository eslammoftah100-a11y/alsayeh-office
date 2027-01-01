// شاشات نسخة 1.21: سجل التواصل، تقرير الموقف الضريبي، الخط الزمني للملف، الحجز والتحصيل،
// ما وفّره المكتب، الملخص الأسبوعي، و«أضف لتقويمي».
import '../widgets/law6_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../services/calendar.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll, kUndoNever;
import 'clients_screen.dart';
import 'docs_screen.dart';
import 'file_screen.dart';
import 'forms_screen.dart';
import 'returns_screen.dart';
import 'tasks_screen.dart';

// ======================= أضف لتقويمي =======================

/// زر صغير «أضف لتقويمي»: يفتح موعداً جديداً في تقويم الموبايل مملوءاً بالبيانات.
class AddToCalendarBtn extends StatelessWidget {
  const AddToCalendarBtn({
    super.key,
    required this.title,
    required this.day,
    this.details = '',
    this.size = 38,
  });
  final String title;
  final DateTime day;
  final String details;
  final double size;
  @override
  Widget build(BuildContext context) => IBtn(
    icon: 'calplus',
    label: 'أضف لتقويمي',
    size: size,
    onTap: () =>
        addToMyCalendar(context, title: title, day: day, details: details),
  );
}

Future<void> addToMyCalendar(
  BuildContext context, {
  required String title,
  required DateTime day,
  String details = '',
}) async {
  final ok = await addToCalendar(title: title, day: day, details: details);
  if (!ok && context.mounted) toast(context, 'لم نجد تطبيق تقويم على الموبايل');
}

/// المواعيد التي يمكن إضافتها للتقويم من نموذج أو قرار أو حكم.
List<(String, DateTime)> calendarDatesOf(AppState s, TaxForm f) {
  final out = <(String, DateTime)>[];
  final file = s.file(f.fileId);
  final tag = file == null ? '' : ' · ملف ${file.codeLabel} ${file.title}';
  if (f.appealable && !f.done) {
    final d = s.formDue(f).effective;
    out.add((
      '${f.isExam ? 'آخر يوم في مهلة' : 'آخر ميعاد للطعن على'} ${f.name}$tag',
      d,
    ));
  }
  if (f.isExam && f.examDate != null && !f.done)
    out.add(('موعد الفحص ${f.examMode} · ${f.name}$tag', f.examDate!));
  if (f.suitHearing != null)
    out.add(('${s.hearingTitle(f)}$tag', f.suitHearing!));
  return out;
}

/// زر «أضف لتقويمي» في صفحة النموذج: موعد واحد يُضاف مباشرة، وأكثر يُختار منها.
class FormCalendarButton extends StatelessWidget {
  const FormCalendarButton({super.key, required this.form});
  final TaxForm form;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final dates = calendarDatesOf(s, form);
    if (dates.isEmpty) return const SizedBox.shrink();
    return OBtn(
      'أضف لتقويمي',
      icon: 'calplus',
      onTap: () async {
        if (dates.length == 1) {
          await addToMyCalendar(
            context,
            title: dates.first.$1,
            day: dates.first.$2,
            details: 'من تطبيق السايح',
          );
          return;
        }
        await showAppSheet<void>(
          context,
          title: 'أضف لتقويمي',
          sub: 'اختر الموعد، ثم اضغط «حفظ» في التقويم',
          children: (c) => [
            for (final d in dates) ...[
              OptRow(
                icon: 'calplus',
                title: d.$1,
                sub: wdmy(d.$2),
                onTap: () {
                  popSelf(c);
                  addToMyCalendar(
                    context,
                    title: d.$1,
                    day: d.$2,
                    details: 'من تطبيق السايح',
                  );
                },
              ),
              const Gap(8),
            ],
          ],
        );
      },
    );
  }
}

// ======================= سجل التواصل =======================

/// قسم «سجل التواصل» في صفحة العميل.
class ContactLogSection extends StatelessWidget {
  const ContactLogSection({super.key, required this.clientId});
  final String clientId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = s.contactsOf(clientId);
    final shown = list.take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'سجل التواصل',
          size: FS.sub,
          trailing: list.length > 5
              ? LinkText(
                  'عرض الكل (${list.length})',
                  onTap: () =>
                      push(context, ContactLogScreen(clientId: clientId)),
                )
              : null,
        ),
        const Gap(6),
        if (list.isEmpty)
          const EmptyState(
            text: 'يُسجَّل هنا كل اتصال أو واتساب مع العميل تؤكّد أنه تم',
            icon: 'phone',
          ),
        for (final x in shown) ...[ContactTile(log: x), const Gap(8)],
        if (list.isNotEmpty)
          Text(
            'يُسجَّل التواصل بعد تأكيدك «تم» عند الرجوع للتطبيق. اكتب النتيجة في الملاحظة.',
            style: txt(FS.cap, p.mut),
          ),
      ],
    );
  }
}

class ContactLogScreen extends StatelessWidget {
  const ContactLogScreen({super.key, required this.clientId});
  final String clientId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final c = s.client(clientId);
    final list = s.contactsOf(clientId);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'سجل التواصل', sub: c?.name),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (list.isEmpty)
                  const EmptyState(text: 'لا يوجد تواصل مسجّل', icon: 'phone'),
                for (final x in list) ...[ContactTile(log: x), const Gap(8)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ContactTile extends StatelessWidget {
  const ContactTile({super.key, required this.log});
  final ContactLog log;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final who = s.member(log.memberId)?.name ?? '';
    final canEdit = s.canEditContact(log);
    final t = log.at;
    final time =
        '${'${t.hour > 12 ? t.hour - 12 : (t.hour == 0 ? 12 : t.hour)}'}:${'${t.minute}'.padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: canEdit ? () => editContactNote(context, log) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: log.isCall ? p.chip : p.wab,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: AppIcon(
              log.isCall ? 'phone' : 'wa',
              color: log.isCall ? p.ink : p.wai,
              size: 18,
            ),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${log.kindLabel} · ${wdm(t)} · $time',
                  style: txt(FS.data, p.ink, w: FontWeight.w600),
                ),
                Text('$who · ${log.phone}', style: txt(FS.cap, p.mut)),
                const Gap(2),
                Text(
                  log.note.isEmpty
                      ? (canEdit ? 'اضغط لكتابة النتيجة' : 'بلا ملاحظة')
                      : log.note,
                  style: txt(FS.meta, log.note.isEmpty ? p.mut : p.ink),
                ),
              ],
            ),
          ),
          if (canEdit) ...[
            AppIcon('edit', color: p.mut, size: 16),
            const Gap(4),
            // 1.22: حذف السطر لصاحبه وللمالك والمدير، بتأكيد قبل الحذف.
            Tooltip(
              message: 'حذف التواصل',
              child: InkResponse(
                mouseCursor: WidgetStateMouseCursor.clickable,
                radius: 20,
                onTap: () => deleteContactAsk(context, log),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AppIcon('trash', color: p.red, size: 17),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> editContactNote(BuildContext context, ContactLog x) async {
  final s = context.read<AppState>();
  final r = await askText(
    context,
    title: 'نتيجة ${x.kindLabel}',
    label: 'الملاحظة (مثلاً: لم يرد، أو اتفقنا على موعد)',
    initial: x.note,
  );
  if (r == null) return;
  await s.setContactNote(x, r);
}

Future<void> deleteContactAsk(BuildContext context, ContactLog x) async {
  final s = context.read<AppState>();
  final ok = await confirm(
    context,
    'حذف هذا التواصل؟',
    'سيُحذف ${x.kindLabel} بتاريخ ${wdm(x.at)} من سجل التواصل ومن كل الأجهزة.',
    yes: 'حذف',
    who: kWhoAll,
    undo: kUndoNever,
    danger: true,
  );
  if (ok) await s.deleteContact(x);
}

/// 1.22: يسأل «هل تم التواصل؟» عند الرجوع للتطبيق بعد اتصال أو واتساب بدأ منه.
/// لا يُسجَّل شيء إلا عند «تم»؛ «لم يتم» أو إغلاق السؤال لا يسجّل شيئاً.
class ContactAskHost extends StatefulWidget {
  const ContactAskHost({super.key, required this.child});
  final Widget child;
  @override
  State<ContactAskHost> createState() => _ContactAskHostState();
}

class _ContactAskHostState extends State<ContactAskHost>
    with WidgetsBindingObserver {
  bool _left = false;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    final s = context.read<AppState>();
    if (st == AppLifecycleState.paused || st == AppLifecycleState.hidden) {
      if (s.pendingContact != null) _left = true;
    } else if (st == AppLifecycleState.resumed && _left) {
      _left = false;
      _ask();
    }
  }

  Future<void> _ask() async {
    if (_asking || !mounted) return;
    final s = context.read<AppState>();
    final x = s.takePendingContact();
    if (x == null) return;
    _asking = true;
    try {
      await askContactDone(context, x);
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> askContactDone(BuildContext context, PendingContact x) async {
  final s = context.read<AppState>();
  final p = AppPalette.of(context);
  final name = s.client(x.clientId)?.name ?? '';
  final kind = x.isCall ? 'المكالمة' : 'رسالة الواتساب';
  final ctl = TextEditingController();
  final done = await showAppSheet<bool>(
    context,
    title: 'هل تم التواصل؟',
    sub: '$kind مع $name',
    children: (c) => [
      AppField(label: 'الملاحظة (اختيارية)', controller: ctl),
      const Gap(4),
      Text(
        'لا يُسجَّل شيء في سجل التواصل إلا عند «تم».',
        style: txt(FS.cap, p.mut),
      ),
      const Gap(10),
      Row(
        children: [
          Expanded(
            child: PBtn('تم', icon: 'check', onTap: () => popSelf(c, true)),
          ),
          const Gap(8),
          Expanded(child: OBtn('لم يتم', onTap: () => popSelf(c, false))),
        ],
      ),
    ],
  );
  if (done == true) await s.confirmContact(x, note: ctl.text);
}

// ======================= الخط الزمني =======================

class TimelineScreen extends StatelessWidget {
  const TimelineScreen({super.key, required this.fileId});
  final String fileId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(fileId);
    if (f == null)
      return const Scaffold(body: EmptyState(text: 'الملف غير موجود'));
    final ev = s.timelineOf(f);
    String? lastMonth;
    final children = <Widget>[];
    for (var i = 0; i < ev.length; i++) {
      final e = ev[i];
      final month = '${kMonths[e.at.month - 1]} ${e.at.year}';
      if (month != lastMonth) {
        if (lastMonth != null) children.add(const Gap(6));
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              month,
              style: txt(FS.meta, p.goldt, w: FontWeight.w700),
            ),
          ),
        );
        lastMonth = month;
      }
      children.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: p.ch,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: AppIcon(e.icon, color: p.gold, size: 14),
                    ),
                    if (i < ev.length - 1)
                      Expanded(child: Container(width: 2, color: p.line)),
                  ],
                ),
              ),
              const Gap(10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    onTap: e.ref.isEmpty
                        ? null
                        : () => openTimelineRef(context, e.ref),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.title,
                                style: txt(FS.data, p.ink, w: FontWeight.w600),
                              ),
                              Text(
                                [
                                  wdmy(e.at),
                                  if (e.sub.isNotEmpty) e.sub,
                                ].join(' · '),
                                style: txt(FS.cap, p.mut),
                              ),
                            ],
                          ),
                        ),
                        if (e.ref.isNotEmpty)
                          AppIcon('chev', color: p.mut, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الخط الزمني',
            sub: 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f.id, padding: const EdgeInsets.only(top: 6)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'كل ما سُجّل على الملف من الأحدث للأقدم. اضغط أي حدث لفتح مصدره.',
                  style: txt(FS.cap, p.mut),
                ),
                const Gap(10),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// يفتح مصدر حدث في الخط الزمني.
void openTimelineRef(BuildContext context, String ref) {
  final s = context.read<AppState>();
  final parts = ref.split(':');
  final id = parts.length > 1 ? parts[1] : '';
  switch (parts.first) {
    case 'form':
      final f = s.forms.where((x) => x.id == id).firstOrNull;
      if (f != null) showFormDetail(context, f);
    case 'task':
      final t = s.tasks.where((x) => x.id == id).firstOrNull;
      if (t != null)
        push(
          context,
          t.assigneeId == s.me?.id
              ? const MyTasksScreen()
              : const AssignedTasksScreen(),
        );
    case 'doc':
      final a = s.attachments.where((x) => x.id == id).firstOrNull;
      if (a != null) push(context, DocsScreen(fileId: a.fileId));
    case 'returns':
      push(context, ReturnsScreen(fileId: id));
    case 'debt':
      push(context, DebtDetailScreen(debtId: id));
  }
}

// ======================= الحجز والتحصيل =======================

String _amt(String v) {
  final m = money(v);
  return m == null ? (v.isEmpty ? '—' : v) : egp(m);
}

/// كل المديونيات المفتوحة في المكتب (من الخيارات).
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  String tab = 'مفتوحة';

  Future<void> _addDebt(BuildContext context) async {
    final f = await chooseFile(context, taxOnly: true, title: 'مديونية على أي ملف؟');
    if (f != null && context.mounted) pushFull(context, DebtFormScreen(fileId: f.id));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('collection.view'))
      return const NoAccessScreen(title: 'الحجز والتحصيل');
    final all = s.visibleDebts;
    final open = all.where((d) => !d.closed).toList();
    final total = open.fold<double>(0, (a, d) => a + (money(d.amount) ?? 0));
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الحجز والتحصيل',
            sub: '${open.length} مديونية مفتوحة · ${egp(total)}',
            right: [
              if (s.can('collection.add'))
                isDesktop
                    ? AddWord('مديونية جديدة', key: const Key('add-debt'), onTap: () => _addDebt(context))
                    : HBtn(icon: 'plus', label: 'مديونية جديدة', onTap: () => _addDebt(context)),
            ],
          ),
          Expanded(
            child: SwipeSections(
              tabs: const ['مفتوحة', 'منتهية'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
              builder: (c, t) {
                final list = t == 'مفتوحة'
                    ? open
                    : all.where((d) => d.closed).toList();
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (list.isEmpty)
                      EmptyState(
                        text: t == 'مفتوحة'
                            ? 'لا توجد مديونيات مفتوحة'
                            : 'لا توجد مديونيات منتهية',
                        icon: 'money',
                      ),
                    for (final d in list) ...[
                      DebtTile(debt: d, showFile: true),
                      const Gap(8),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// قسم «الحجز والتحصيل» داخل الملف الضريبي.
class FileDebtsSection extends StatelessWidget {
  const FileDebtsSection({super.key, required this.file});
  final OfficeFile file;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.can('collection.view')) return const SizedBox.shrink();
    final list = s.debtsOf(file.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(14),
        SectionTitle(
          'الحجز والتحصيل',
          size: FS.sub,
          trailing: s.can('collection.add') && !file.archived
              ? LinkText(
                  'مديونية جديدة',
                  icon: 'plus',
                  onTap: () =>
                      pushFull(context, DebtFormScreen(fileId: file.id)),
                )
              : null,
        ),
        const Gap(6),
        if (list.isEmpty)
          const EmptyState(
            text: 'لا توجد مديونيات على هذا الملف',
            icon: 'money',
          ),
        for (final d in list) ...[DebtTile(debt: d), const Gap(8)],
      ],
    );
  }
}

class DebtTile extends StatelessWidget {
  const DebtTile({super.key, required this.debt, this.showFile = false});
  final DebtCase debt;
  final bool showFile;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final d = debt;
    final f = s.file(d.fileId);
    final next = d.unpaid.firstOrNull;
    final late = d.unpaid.where((i) => dayOnly(i.due).isBefore(today())).length;
    final seized = d.activeSeizures.length;
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => push(context, DebtDetailScreen(debtId: d.id)),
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
            child: AppIcon('money', color: p.gold, size: 20),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showFile && f != null) ...[
                  Text(_amt(d.amount), style: txt(FS.data, p.ink, w: FontWeight.w700)),
                  Law6Line(
                    fileId: f.id,
                    start: 66,
                    end: 28,
                    name: Text('ملف ${f.codeLabel} · ${f.title}', style: txt(FS.meta, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ] else
                  Law6Line(
                    fileId: f?.id,
                    start: 66,
                    end: 28,
                    name: Text(_amt(d.amount), style: txt(FS.data, p.ink, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                Text(
                  [
                    if (d.taxType.isNotEmpty) d.taxType,
                    if (d.period.isNotEmpty) d.period,
                    if (seized > 0) 'حجز قائم ($seized)',
                    if (d.installments.isNotEmpty)
                      'أقساط ${d.installments.length - d.unpaid.length} من ${d.installments.length}',
                    if (d.closed) 'منتهية',
                  ].join(' · '),
                  style: txt(FS.cap, p.mut),
                ),
                if (next != null && !d.closed)
                  Text(
                    late > 0
                        ? 'متأخر $late ${late == 1 ? 'قسط' : 'أقساط'}'
                        : 'القسط القادم ${_amt(next.amount)} · ${wdm(next.due)}',
                    style: txt(
                      FS.cap,
                      late > 0 ? p.red : p.goldt,
                      w: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          const Gap(6),
          AppIcon('chev', color: p.mut, size: 16),
        ],
      ),
    );
  }
}

class DebtDetailScreen extends StatelessWidget {
  const DebtDetailScreen({super.key, required this.debtId});
  final String debtId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final d = s.debt(debtId);
    if (d == null || !s.can('collection.view'))
      return const Scaffold(
        body: EmptyState(text: 'هذه المديونية لم تعد موجودة'),
      );
    final f = s.file(d.fileId);
    final canEdit = s.can('collection.edit');
    final paid = d.installments
        .where((i) => i.paid)
        .fold<double>(0, (a, i) => a + (money(i.amount) ?? 0));
    final rest = d.installments
        .where((i) => !i.paid)
        .fold<double>(0, (a, i) => a + (money(i.amount) ?? 0));
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'مديونية ${_amt(d.amount)}',
            sub: f == null ? null : 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f?.id, padding: const EdgeInsets.only(top: 6)),
            right: [
              OptionsBtn(
                title: 'خيارات المديونية',
                sub: _amt(d.amount),
                actions: () => [
                  if (canEdit)
                    MenuAction(
                      'edit',
                      'تعديل البيانات',
                      'المبلغ والنوع والفترة والملاحظات',
                      () => pushFull(
                        context,
                        DebtFormScreen(fileId: d.fileId, debtId: d.id),
                      ),
                    ),
                  if (canEdit)
                    MenuAction(
                      d.closed ? 'refresh' : 'check',
                      d.closed ? 'إعادة فتح' : 'تم السداد أو انتهت',
                      d.closed
                          ? 'تعود للمديونيات المفتوحة وتنبيهاتها'
                          : 'تتوقف تنبيهات أقساطها',
                      () async {
                        d.closed = !d.closed;
                        await s.saveDebt(d);
                      },
                    ),
                  if (s.can('collection.delete'))
                    MenuAction(
                      'trash',
                      'حذف المديونية',
                      'بمحاضرها وأقساطها، ولا يمكن استرجاعها',
                      () async {
                        if (await confirm(
                          context,
                          'حذف المديونية؟',
                          'تُحذف المديونية بمحاضر الحجز وجدول الأقساط وتنبيهاتها نهائياً.',
                          yes: 'حذف',
                          who: kWhoAll,
                          undo: kUndoNever,
                          danger: true,
                        )) {
                          await s.deleteDebt(d);
                          if (context.mounted) popSelf(context);
                        }
                      },
                      danger: true,
                    ),
                ],
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Kv('المديونية', _amt(d.amount))),
                          Expanded(child: Kv('نوع الضريبة', d.taxType)),
                        ],
                      ),
                      const Gap(8),
                      Row(
                        children: [
                          Expanded(child: Kv('الفترة', d.period)),
                          Expanded(
                            child: Kv('الحالة', d.closed ? 'منتهية' : 'مفتوحة'),
                          ),
                        ],
                      ),
                      if (d.installments.isNotEmpty) ...[
                        const Gap(8),
                        Row(
                          children: [
                            Expanded(child: Kv('المسدد من الأقساط', egp(paid))),
                            Expanded(child: Kv('المتبقي', egp(rest))),
                          ],
                        ),
                      ],
                      if (d.notes.isNotEmpty) ...[
                        const Gap(8),
                        Kv('ملاحظات', d.notes),
                      ],
                    ],
                  ),
                ),
                const Gap(14),
                SectionTitle(
                  'محاضر الحجز',
                  size: FS.sub,
                  trailing: canEdit
                      ? LinkText(
                          'محضر حجز',
                          icon: 'plus',
                          onTap: () => editSeizure(context, d, null),
                        )
                      : null,
                ),
                const Gap(6),
                if (d.seizures.isEmpty)
                  const EmptyState(text: 'لا توجد محاضر حجز', icon: 'lock'),
                for (final z in d.seizures) ...[
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: canEdit ? () => editSeizure(context, d, z) : null,
                    child: Row(
                      children: [
                        AppIcon(
                          z.lifted ? 'check' : 'lock',
                          color: z.lifted ? p.grn : p.red,
                          size: 18,
                        ),
                        const Gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'محضر حجز${z.no.isEmpty ? '' : ' رقم ${z.no}'}${z.kind.isEmpty ? '' : ' · ${z.kind}'}',
                                style: txt(FS.data, p.ink, w: FontWeight.w600),
                              ),
                              Text(
                                z.lifted
                                    ? '${wdmy(z.date)} · رُفع ${wdmy(z.liftedAt!)}${z.liftNotes.isEmpty ? '' : ' · ${z.liftNotes}'}'
                                    : '${wdmy(z.date)} · قائم${z.notes.isEmpty ? '' : ' · ${z.notes}'}',
                                style: txt(FS.cap, p.mut),
                              ),
                            ],
                          ),
                        ),
                        if (canEdit && !z.lifted)
                          TextButton(
                            onPressed: () async {
                              final r = await pickDate(
                                context,
                                initial: DateTime.now(),
                                help: 'تاريخ رفع الحجز',
                              );
                              if (r == null) return;
                              z.liftedAt = r;
                              await s.saveDebt(d);
                            },
                            child: Text(
                              'رفع الحجز',
                              style: txt(FS.meta, p.goldt, w: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Gap(8),
                ],
                const Gap(8),
                SectionTitle(
                  'جدول الأقساط',
                  size: FS.sub,
                  trailing: canEdit
                      ? LinkText(
                          d.installments.isEmpty ? 'تقسيط' : 'إعادة التقسيط',
                          icon: 'plus',
                          onTap: () => pushFull(
                            context,
                            InstallmentPlanScreen(debtId: d.id),
                          ),
                        )
                      : null,
                ),
                const Gap(6),
                if (d.installments.isEmpty)
                  const EmptyState(text: 'لا يوجد تقسيط', icon: 'cal'),
                for (final i in [
                  ...d.installments,
                ]..sort((a, b) => a.due.compareTo(b.due))) ...[
                  _InstallmentRow(debt: d, inst: i, canEdit: canEdit),
                  const Gap(8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallmentRow extends StatelessWidget {
  const _InstallmentRow({
    required this.debt,
    required this.inst,
    required this.canEdit,
  });
  final DebtCase debt;
  final Installment inst;
  final bool canEdit;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final i = inst;
    final left = daysLeft(i.due);
    final late = !i.paid && left < 0;
    final f = s.file(debt.fileId);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          i.paid
              ? const DoneDot(size: 36)
              : Ring(
                  days: left.clamp(0, 999),
                  total: 30,
                  color: urgencyColor(p, left),
                  size: 36,
                ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _amt(i.amount),
                  style: txt(FS.data, p.ink, w: FontWeight.w600),
                ),
                Text(
                  i.paid
                      ? 'سُدد ${wdmy(i.paidAt!)}${s.member(i.paidBy) == null ? '' : ' · سجّله ${s.member(i.paidBy)!.name}'}'
                      : '${late ? 'متأخر · ' : ''}${wdmy(i.due)}',
                  style: txt(FS.cap, late ? p.red : p.mut),
                ),
              ],
            ),
          ),
          if (!i.paid)
            AddToCalendarBtn(
              title: 'قسط ${_amt(i.amount)} · ملف ${f?.codeLabel} ${f?.title}',
              day: i.due,
              size: 34,
            ),
          if (canEdit) ...[
            const Gap(4),
            TextButton(
              onPressed: () => s.setInstallmentPaid(debt, i, !i.paid),
              child: Text(
                i.paid ? 'إلغاء' : 'تم السداد',
                style: txt(
                  FS.meta,
                  i.paid ? p.mut : p.goldt,
                  w: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> editSeizure(BuildContext context, DebtCase d, Seizure? z) async {
  final s = context.read<AppState>();
  final no = TextEditingController(text: z?.no ?? '');
  final kind = TextEditingController(text: z?.kind ?? '');
  final notes = TextEditingController(text: z?.notes ?? '');
  var date = z?.date ?? DateTime.now();
  await showAppSheet<void>(
    context,
    title: z == null ? 'محضر حجز جديد' : 'تعديل محضر الحجز',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          children: [
            AppField(
              label: 'رقم المحضر',
              controller: no,
              keyboard: TextInputType.number,
              mic: false,
            ),
            const Gap(10),
            AppField(
              label: 'نوع الحجز',
              controller: kind,
              placeholder: 'تحت يد الغير، على المنقولات، على العقار…',
            ),
            const Gap(10),
            AppField(
              label: 'تاريخ المحضر',
              value: wdmy(date),
              dropdown: true,
              onTap: () async {
                final r = await pickDate(c, initial: date);
                if (r != null) set(() => date = r);
              },
            ),
            const Gap(10),
            AppField(
              label: 'ملاحظات',
              controller: notes,
              multiline: true,
              minLines: 2,
            ),
            const Gap(14),
            Row(
              children: [
                if (z != null) ...[
                  Expanded(
                    child: OBtn(
                      'حذف المحضر',
                      icon: 'trash',
                      color: AppPalette.of(c).red,
                      onTap: () async {
                        d.seizures.removeWhere((x) => x.id == z.id);
                        popSelf(c);
                        await s.saveDebt(d);
                      },
                    ),
                  ),
                  const Gap(8),
                ],
                Expanded(
                  child: PBtn(
                    'حفظ',
                    icon: 'check',
                    onTap: () async {
                      final x = z ?? Seizure(id: newId());
                      x
                        ..no = no.text.trim()
                        ..kind = kind.text.trim()
                        ..notes = notes.text.trim()
                        ..date = date;
                      if (z == null) d.seizures.add(x);
                      popSelf(c);
                      await s.saveDebt(d);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

/// إضافة مديونية أو تعديلها.
class DebtFormScreen extends StatefulWidget implements EntryScreen {
  const DebtFormScreen({super.key, required this.fileId, this.debtId});
  final String fileId;
  final String? debtId;
  @override
  State<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends State<DebtFormScreen> {
  late final DebtCase d;
  late final TextEditingController amount, period, notes;
  String taxType = '';
  String? err;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final ex = s.debt(widget.debtId);
    d = ex ?? DebtCase(id: newId(), fileId: widget.fileId);
    amount = TextEditingController(text: d.amount);
    period = TextEditingController(text: d.period);
    notes = TextEditingController(text: d.notes);
    taxType = d.taxType;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(widget.fileId);
    final isEdit = s.debt(widget.debtId) != null;
    final types = <String>{...?f?.typeNames, ...kTaxTypes}.toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: isEdit ? 'تعديل المديونية' : 'مديونية جديدة',
            sub: f == null ? null : 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f?.id, padding: const EdgeInsets.only(top: 6)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppField(
                  label: 'المديونية (بالجنيه)',
                  controller: amount,
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  required: true,
                  error: err,
                  mic: false,
                ),
                const Gap(10),
                AppField(
                  label: 'نوع الضريبة',
                  value: taxType.isEmpty ? null : taxType,
                  placeholder: 'اختر النوع',
                  dropdown: true,
                  onTap: () async {
                    final r = await pickFromList(
                      context,
                      title: 'نوع الضريبة',
                      options: types,
                      selected: taxType,
                    );
                    if (r != null) setState(() => taxType = r);
                  },
                ),
                const Gap(10),
                AppField(
                  label: 'الفترة',
                  controller: period,
                  placeholder: 'مثلاً 2019 - 2021',
                ),
                const Gap(10),
                AppField(
                  label: 'ملاحظات',
                  controller: notes,
                  multiline: true,
                  minLines: 2,
                ),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'حفظ',
                icon: 'check',
                onTap: () async {
                  if (money(amount.text) == null) {
                    setState(() => err = 'اكتب مبلغ المديونية بالأرقام');
                    return;
                  }
                  d
                    ..amount = amount.text.trim()
                    ..taxType = taxType
                    ..period = period.text.trim()
                    ..notes = notes.text.trim();
                  await s.saveDebt(d);
                  if (context.mounted) {
                    popSelf(context);
                    if (!isEdit) push(context, DebtDetailScreen(debtId: d.id));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// جدول تقسيط: المبلغ، عدد الأقساط الشهرية، وتاريخ أول قسط.
class InstallmentPlanScreen extends StatefulWidget {
  const InstallmentPlanScreen({super.key, required this.debtId});
  final String debtId;
  @override
  State<InstallmentPlanScreen> createState() => _InstallmentPlanScreenState();
}

class _InstallmentPlanScreenState extends State<InstallmentPlanScreen> {
  late final TextEditingController total, count;
  DateTime first = DateTime(DateTime.now().year, DateTime.now().month + 1, 1);
  String? err;

  @override
  void initState() {
    super.initState();
    final d = context.read<AppState>().debt(widget.debtId);
    final unpaid =
        d?.unpaid.fold<double>(0, (a, i) => a + (money(i.amount) ?? 0)) ?? 0;
    final base = d == null
        ? ''
        : (d.installments.isEmpty
              ? d.amount
              : (unpaid == unpaid.roundToDouble()
                    ? '${unpaid.round()}'
                    : '$unpaid'));
    total = TextEditingController(text: base);
    count = TextEditingController(text: '12');
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final d = s.debt(widget.debtId);
    if (d == null) return const Scaffold();
    final t = money(total.text) ?? 0;
    final n = int.tryParse(count.text.trim()) ?? 0;
    final preview = t > 0 && n > 0 && n <= 120
        ? AppState.splitInstallments(t, n, first)
        : <Installment>[];
    final paidCount = d.installments.where((i) => i.paid).length;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'جدول التقسيط', sub: 'مديونية ${_amt(d.amount)}'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (paidCount > 0) ...[
                  NoteBox(
                    text:
                        'الأقساط المسددة ($paidCount) تبقى كما هي، والجدول الجديد يحل محل غير المسدد فقط.',
                    icon: 'info',
                  ),
                  const Gap(10),
                ],
                AppField(
                  label: 'المبلغ المقسط (بالجنيه)',
                  controller: total,
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  error: err,
                  mic: false,
                ),
                const Gap(10),
                AppField(
                  label: 'عدد الأقساط الشهرية',
                  controller: count,
                  keyboard: TextInputType.number,
                  digitsOnly: true,
                  onChanged: (_) => setState(() {}),
                  mic: false,
                ),
                const Gap(10),
                AppField(
                  label: 'تاريخ أول قسط',
                  value: wdmy(first),
                  dropdown: true,
                  onTap: () async {
                    final r = await pickDate(context, initial: first);
                    if (r != null) setState(() => first = r);
                  },
                ),
                const Gap(14),
                if (preview.isNotEmpty) ...[
                  SectionTitle('الأقساط (${preview.length})', size: FS.sub),
                  const Gap(6),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (var k = 0; k < preview.length; k++) ...[
                          if (k > 0) Divider(color: p.line, height: 12),
                          Row(
                            children: [
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '${k + 1}',
                                  style: txt(FS.meta, p.mut),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  wdmy(preview[k].due),
                                  style: txt(FS.meta, p.ink),
                                ),
                              ),
                              Text(
                                _amt(preview[k].amount),
                                style: txt(FS.meta, p.ink, w: FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(6),
                  Text(
                    'تصلك تنبيهات قبل كل قسط بأسبوع و3 أيام ويومه، وتنبيه لو تأخر.',
                    style: txt(FS.cap, p.mut),
                  ),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'حفظ الجدول',
                icon: 'check',
                onTap: () async {
                  if (preview.isEmpty) {
                    setState(
                      () => err = 'اكتب المبلغ وعدد الأقساط (من 1 إلى 120)',
                    );
                    return;
                  }
                  d.installments = [
                    ...d.installments.where((i) => i.paid),
                    ...preview,
                  ];
                  await s.saveDebt(d);
                  if (context.mounted) popSelf(context);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================= ما وفّره المكتب =======================

/// كارت «ما وفّره المكتب» في الرئيسية (للمالك ومدير المكتب).
class SavingsHomeCard extends StatelessWidget {
  const SavingsHomeCard({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('reports.view')) return const SizedBox.shrink();
    final rows = s.savingsOfFiles(s.visibleFiles);
    if (rows.isEmpty) return const SizedBox.shrink();
    final total = s.savingsTotal(rows);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: () => push(context, const SavingsScreen()),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.wab,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: AppIcon('chart', color: p.wai, size: 20),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ما وفّره المكتب للعملاء', style: txt(FS.meta, p.mut)),
                  Text(egp(total), style: head(FS.h2, p.ink)),
                  Text(
                    'الفرق بين الربط الأصلي وآخر قرار أو حكم · ${rows.length} ${rows.length == 1 ? 'ربط' : 'ربوط'}',
                    style: txt(FS.cap, p.mut),
                  ),
                ],
              ),
            ),
            AppIcon('chev', color: p.mut, size: 18),
          ],
        ),
      ),
    );
  }
}

class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('reports.view'))
      return const NoAccessScreen(title: 'ما وفّره المكتب');
    final rows = s.savingsOfFiles(s.visibleFiles);
    final total = s.savingsTotal(rows);
    final byClient = <String, List<SavingRow>>{};
    for (final r in rows) {
      final id = r.file.clientIds.firstOrNull ?? '';
      (byClient[id] ??= []).add(r);
    }
    final clientIds = byClient.keys.toList()
      ..sort(
        (a, b) => s
            .savingsTotal(byClient[b]!)
            .compareTo(s.savingsTotal(byClient[a]!)),
      );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'ما وفّره المكتب',
            sub: 'الإجمالي ${egp(total)}',
            right: [
              if (s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير',
                  onTap: () => showExportSheet(context, savingsReport(s, rows)),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'الربط الأصلي = أثر نموذج الربط، والنهائي = أثر آخر قرار أو حكم لنفس الملف والفترة ونوع الضريبة.',
                  style: txt(FS.cap, p.mut),
                ),
                const Gap(10),
                if (rows.isEmpty)
                  const EmptyState(
                    text: 'لا توجد ربوط لها قرار أو حكم بأثر مالي بعد',
                    icon: 'chart',
                  ),
                for (final id in clientIds) ...[
                  SectionTitle(
                    s.client(id)?.name ?? 'بلا عميل',
                    size: FS.sub,
                    trailing: Text(
                      egp(s.savingsTotal(byClient[id]!)),
                      style: txt(FS.meta, p.wai, w: FontWeight.w700),
                    ),
                  ),
                  const Gap(6),
                  for (final r in byClient[id]!) ...[
                    SavingTile(row: r),
                    const Gap(8),
                  ],
                  const Gap(6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SavingTile extends StatelessWidget {
  const SavingTile({super.key, required this.row});
  final SavingRow row;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final r = row;
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => showFormDetail(context, r.last),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${r.binding.name}${r.binding.taxType.isEmpty ? '' : ' · ${r.binding.taxType}'} · ${r.binding.periodFrom}${r.binding.periodTo.isEmpty ? '' : ' - ${r.binding.periodTo}'}',
            style: txt(FS.data, p.ink, w: FontWeight.w600),
          ),
          Law6Line(
            fileId: r.file.id,
            start: 12,
            name: Text('ملف ${r.file.codeLabel} · ${r.file.title}', style: txt(FS.cap, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Text(r.last.name, style: txt(FS.cap, p.mut)),
          const Gap(6),
          Row(
            children: [
              Expanded(child: Kv('الربط الأصلي', egp(r.original))),
              Expanded(child: Kv('النهائي', egp(r.finalAmount))),
              Expanded(
                child: Kv(
                  r.saved >= 0 ? 'التخفيض' : 'الزيادة',
                  egp(r.saved.abs()),
                  vColor: r.saved >= 0 ? p.wai : p.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================= الملخص الأسبوعي =======================

class WeeklySummaryScreen extends StatelessWidget {
  const WeeklySummaryScreen({super.key, this.slot});
  final DateTime? slot;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.canManage) return const NoAccessScreen(title: 'الملخص الأسبوعي');
    final at = slot ?? DateTime.now();
    final w = s.weeklySummary(at);
    Widget line((String, String, DateTime) x, Color c) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(x.$1, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                  if (x.$2.isNotEmpty) Text(x.$2, style: txt(FS.cap, p.mut)),
                ],
              ),
            ),
            Text(dm(x.$3), style: txt(FS.meta, c, w: FontWeight.w700)),
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الملخص الأسبوعي',
            sub: 'من ${dm(w.from)} إلى ${dm(w.to)}',
            right: [
              HBtn(
                icon: 'export',
                label: 'تصدير',
                onTap: () => showExportSheet(context, weeklyReport(s, w)),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Stat('${w.overdue.length}', 'متأخر', p.red),
                    ),
                    const Gap(8),
                    Expanded(
                      child: _Stat(
                        '${w.coming.length}',
                        'الأسبوع القادم',
                        p.goldt,
                      ),
                    ),
                    const Gap(8),
                    Expanded(
                      child: _Stat(
                        '${w.perMember.fold<int>(0, (a, m) => a + m.$2)}',
                        'مهام أُنجزت',
                        p.wai,
                      ),
                    ),
                  ],
                ),
                const Gap(14),
                SectionTitle('المتأخر', size: FS.sub),
                const Gap(6),
                if (w.overdue.isEmpty)
                  const EmptyState(text: 'لا يوجد متأخر', icon: 'check'),
                for (final x in w.overdue) line(x, p.red),
                const Gap(8),
                SectionTitle('مواعيد الأسبوع القادم', size: FS.sub),
                const Gap(6),
                if (w.coming.isEmpty)
                  const EmptyState(text: 'لا توجد مواعيد', icon: 'cal'),
                for (final x in w.coming) line(x, p.goldt),
                const Gap(8),
                SectionTitle('إنجاز كل عضو', size: FS.sub),
                const Gap(6),
                if (w.perMember.isEmpty)
                  const EmptyState(
                    text: 'لا يوجد إنجاز مسجل هذا الأسبوع',
                    icon: 'users',
                  ),
                for (final m in w.perMember)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Row(
                        children: [
                          Avatar(text: m.$1.initial, size: 34),
                          const Gap(10),
                          Expanded(
                            child: Text(
                              m.$1.name,
                              style: txt(FS.data, p.ink, w: FontWeight.w600),
                            ),
                          ),
                          Text(
                            '${m.$2} ${m.$2 == 1 ? 'مهمة' : 'مهام'} · ${m.$3} إجراء',
                            style: txt(FS.meta, p.mut),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, this.color);
  final String value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: head(FS.h2, color)),
          Text(label, style: txt(FS.cap, p.mut)),
        ],
      ),
    );
  }
}

// ======================= تقرير الموقف الضريبي =======================

/// زر «تقرير الموقف» في صفحة العميل.
void showClientReport(BuildContext context, Client c) {
  final s = context.read<AppState>();
  showExportSheet(context, clientPositionReport(s, c));
}

/// يفتح صفحة العميل (للاستخدام من شاشات أخرى).
void openClient(BuildContext context, String id) =>
    push(context, ClientDetailScreen(clientId: id));

/// يفتح الملف (للاستخدام من شاشات أخرى).
void openFile(BuildContext context, String id) =>
    push(context, FileScreen(fileId: id));
