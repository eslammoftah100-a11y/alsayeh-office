import '../widgets/law6_badge.dart';
import '../core/platform.dart';
import '../widgets/desktop.dart';
import '../core/platform.dart';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'home_desktop.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/logo.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../services/update_service.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll, kUndoNever;
import '../widgets/update_sheet.dart';
import 'clients_screen.dart';
import 'docs_screen.dart';
import 'file_screen.dart';
import 'forms_screen.dart';
import 'recovery_screens.dart';
import 'login_screen.dart';
import 'new_file_screen.dart';
import 'search_screen.dart';
import 'settings_screens.dart' show HolidaysScreen;
import 'returns_screen.dart';
import 'shell.dart';
import 'tasks_screen.dart';
import 'v121_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// ارتفاع شريط الإجراءات السريعة كاملاً ومصغّراً (بدون جزء الزوايا تحت القائمة العليا).
const double _kQuickFull = 94;
const double _kQuickMin = 54;

class _HomeScreenState extends State<HomeScreen> {
  final _q = TextEditingController();
  final _scroll = ScrollController();
  final _hk = GlobalKey();
  double _headerH = 0;

  void _measure() {
    final h = _hk.currentContext?.size?.height;
    if (h != null && (h - _headerH).abs() > 0.5) setState(() => _headerH = h);
  }

  List<Widget> _columns(List<Widget> main, List<Widget> side) => !isDesktop
      ? [...main, ...side]
      : [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: main)),
              const Gap(16),
              Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: side)),
            ],
          ),
        ];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = context.read<AppState>();
      // 1.39: «مرحباً [الاسم]، تم تسجيل الدخول بنجاح» أسفل الرئيسية بعد فتحها.
      final w = s.takeWelcome();
      if (w != null) doneToast(w, context: context);
      if (!s.biometricAsked && !isDesktop) {
        showFingerprintSetup(context).whenComplete(_startAccount);
      } else {
        _autoUpdateCheck().whenComplete(_startAccount);
      }
    });
  }

  /// 1.59: تذكير تسجيل البريد وكود الطوارئ، بعد رسائل البداية وأول اتصال بالخادم.
  bool _accountReady = false, _accountBusy = false;
  void _startAccount() {
    _accountReady = true;
    _account();
  }

  Future<void> _account() async {
    if (!mounted || !_accountReady || _accountBusy) return;
    final s = context.read<AppState>();
    final due = s.askDevices || s.emergencyPw != null || (s.needsEmail ? !s.emailPrompted : (s.needsEmergency && !s.emergencyPrompted));
    if (s.me == null || s.me!.mustChangePassword || !due || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _accountBusy = true;
    await accountReminders(context);
    _accountBusy = false;
  }

  /// عند فتح التطبيق: يتحقق مرة واحدة من وجود تحديث، ويُظهر رسالة «يوجد تحديث» للتنزيل والتثبيت من داخل التطبيق.
  Future<void> _autoUpdateCheck() async {
    if (UpdateService.autoChecked ||
        Platform.environment.containsKey('FLUTTER_TEST'))
      return;
    UpdateService.autoChecked = true;
    final c = UpdateController.I;
    // نسخة منزّلة من قبل: «جاهز للتثبيت» مباشرة، وتنزيل لم يكتمل يُستكمل من حيث توقف.
    // بدأ التحديث من شاشة الدخول: يُكمل كما هو.
    if (c.ready || c.downloading) return;
    await c.restore();
    if (c.ready || c.downloading) return;
    try {
      // 1.33: التحقق يحفظ «يوجد تحديث جديد» حتى التثبيت، وتظهر في «الخيارات» و«عن التطبيق».
      final info = await c.check();
      if (info != null && mounted && !c.downloading && !c.ready) {
        await showUpdateSheet(context, info);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final me = s.me!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measure();
      _account();
    });
    final now = DateTime.now();
    final greet = now.hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final up = s.upcoming();
    final weekEnd = addDays(today(), 7);
    final thisWeek =
        up.where((u) => !u.due.isAfter(weekEnd)).length +
        s.myTasks
            .where(
              (t) => t.status != TaskStatus.done && !t.due.isAfter(weekEnd),
            )
            .length;
    final newDecisions = s.openForms.where((f) => f.isDecision).length;
    final activeFiles = s.visibleFiles.where((f) => !f.closed).length;
    final rets = s.returnsThisMonth;
    final remaining = rets.where((r) => !r.submitted).toList();
    final alert = up.where((u) => u.alert && daysLeft(u.due) <= 10).firstOrNull;
    // بسبب إجازة لم يُثبَّت تاريخها: الميعاد كما هو.
    final maybe = alert?.formId != null && s.formDue(s.forms.firstWhere((f) => f.id == alert!.formId)).expected;
    final openMine = s.myTasks
        .where((t) => t.status != TaskStatus.done)
        .toList();

    Widget stat(String n, String t, VoidCallback onTap) => Expanded(
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.ch2,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(n, style: txt(FS.num + 2, p.onch, w: FontWeight.w700)),
              Text(
                t,
                style: txt(FS.cap, p.onch2),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );

    final actions = <(String, String, VoidCallback)>[
      if (s.can('clients.add'))
        (
          'useradd',
          'عميل جديد',
          () => pushFull(context, const ClientFormScreen()),
        ),
      if (s.canAny(['taxFiles.add', 'legalFiles.add']))
        ('folder', 'ملف جديد', () => pushFull(context, const NewFileScreen())),
      if (s.can('docs.upload'))
        (
          'cam',
          'إضافة مستند',
          () async {
            final f = await chooseFile(context, title: 'إضافة مستند لأي ملف؟');
            if (f != null && context.mounted)
              await showAddAttachment(context, f);
          },
        ),
      if (s.canAny(['forms.add', 'exams.add', 'decisions.add', 'rulings.add']))
        (
          'cal',
          'تسجيل نموذج',
          () async {
            final f = await chooseFile(
              context,
              taxOnly: true,
              title: 'تسجيل نموذج لأي ملف؟',
            );
            if (f != null && context.mounted)
              pushFull(context, AddFormTypeScreen(fileId: f.id));
          },
        ),
    ];
    final hasQuick = actions.isNotEmpty;
    if (isDesktop) return DesktopHome(actions: actions);

    // الإجراءات السريعة: نفس الأزرار تصغر وترتفع بالتدريج مع النزول حتى تلتصق تحت القائمة العليا
    // بنفس شكلها (أيقونة فقط)، وتعود كاملة عند الصعود. الضغط المطوّل يُظهر الاسم.
    Widget tile(String icon, String label, VoidCallback onTap, double t) =>
        Expanded(
          flex: 2,
          child: Tooltip(
            message: label,
            triggerMode: TooltipTriggerMode.longPress,
            child: Container(
              decoration: BoxDecoration(
                color: Color.lerp(p.surf, p.bg, t),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(0, 0, 0, 0.06 * (1 - t)),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  mouseCursor: WidgetStateMouseCursor.clickable,
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8 * (1 - t),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.ch,
                            borderRadius: BorderRadius.circular(12 + 8 * t),
                          ),
                          alignment: Alignment.center,
                          child: AppIcon(icon, color: p.gold, size: 19 - t),
                        ),
                        SizedBox(height: 6 * (1 - t)),
                        SizedBox(
                          height: 18 * (1 - t),
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: 18,
                              child: Opacity(
                                opacity: (1 - 2 * t).clamp(0.0, 1.0),
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: txt(
                                    FS.meta,
                                    p.ink,
                                    w: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                SizedBox(height: _headerH),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    // بلا أزرار سريعة (عضو بلا صلاحيات إضافة) لا يُحجز لها مكان.
                    padding: EdgeInsets.fromLTRB(
                      16,
                      hasQuick ? _kQuickFull + 16 : 16,
                      16,
                      16,
                    ),
                    // الكمبيوتر: المواعيد يميناً، والمهام والإقرارات وما وفّره المكتب في عمود بجوارها.
                    children: _columns(<Widget>[
                      if (!isDesktop) const SavingsHomeCard(),
                      SectionTitle(
                        'مواعيد تقترب',
                        trailing: LinkText(
                          'عرض الكل',
                          onTap: () => MainShell.of(context)?.select(3),
                        ),
                      ),
                      const Gap(4),
                      if (alert != null) ...[
                        NoteBox(
                          text: maybe
                              ? 'آخر ميعاد ${alert.title.replaceFirst('آخر ميعاد للطعن على ', '')} (${alert.sub.split(' · ').first}) قد يوافق إجازة لم يُثبَّت تاريخها، والميعاد ${wdm(alert.due)} كما هو'
                              : alert.original != alert.due
                              ? 'آخر يوم لـ${alert.title.replaceFirst('آخر ميعاد للطعن على ', '')} (${alert.sub.split(' · ').first}) يوافق ${wdm(alert.original)}، والميعاد اتمد لـ${wdm(alert.due)}'
                              : 'اليوم السابق لآخر ميعاد ${alert.title.replaceFirst('آخر ميعاد للطعن على ', '')} (${alert.sub.split(' · ').first}) عطلة، والميعاد ${wdm(alert.due)}',
                          bg: p.extb,
                          fg: p.extt,
                        ),
                        const Gap(10),
                      ],
                      if (up.isEmpty)
                        const EmptyState(
                          text: 'لا توجد مواعيد مفتوحة',
                          icon: 'cal',
                        ),
                      for (final u in up.take(3)) ...[
                        AppCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () {
                            final f = s.file(u.fileId);
                            if (u.formId != null) {
                              final form = s.forms.firstWhere(
                                (x) => x.id == u.formId,
                              );
                              showFormDetail(context, form);
                            } else if (f != null) {
                              openPreview(context, FileScreen(fileId: f.id));
                            }
                          },
                          child: Row(
                            children: [
                              Ring(
                                days: daysLeft(u.due).clamp(0, 999),
                                total: u.total,
                                color: urgencyColor(p, daysLeft(u.due)),
                              ),
                              const Gap(12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      u.title,
                                      style: txt(
                                        FS.data,
                                        p.ink,
                                        w: FontWeight.w600,
                                      ),
                                    ),
                                    Law6Line(
                                      fileId: u.fileId,
                                      slot: false,
                                      name: Text(u.sub, style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    Text(wdm(u.due), style: txt(FS.meta, p.mut)),
                                  ],
                                ),
                              ),
                              const Gap(6),
                              // 1.21: «أضف لتقويمي» على كل موعد.
                              AddToCalendarBtn(
                                title: '${u.title} · ${u.sub}',
                                day: u.due,
                                details: 'من تطبيق السايح',
                                size: 36,
                              ),
                            ],
                          ),
                        ),
                        const Gap(10),
                      ],
                    ], <Widget>[
                      if (isDesktop) const SavingsHomeCard(),
                      if (openMine.isNotEmpty) ...[
                        const Gap(4),
                        SectionTitle(
                          'مهامي',
                          trailing: LinkText(
                            'عرض الكل',
                            onTap: () => push(context, const MyTasksScreen()),
                          ),
                        ),
                        const Gap(4),
                        AppCard(
                          onTap: () => push(context, const MyTasksScreen()),
                          child: Row(
                            children: [
                              Ring(
                                days: daysLeft(openMine.first.due)
                                    .clamp(0, 999),
                                total: daysBetween(openMine.first.createdAt, openMine.first.due)
                                    .clamp(1, 999),
                                color: urgencyColor(
                                  p,
                                  daysLeft(openMine.first.due),
                                ),
                              ),
                              const Gap(12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      openMine.first.title,
                                      style: txt(
                                        FS.data,
                                        p.ink,
                                        w: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${openMine.length == 1
                                          ? 'مهمة واحدة مفتوحة'
                                          : openMine.length == 2
                                          ? 'مهمتان مفتوحتان'
                                          : '${tasksCount(openMine.length)} مفتوحة'} · ميعاد الأقرب ${wdm(openMine.first.due)}',
                                      style: txt(FS.meta, p.mut),
                                    ),
                                  ],
                                ),
                              ),
                              if (openMine.first.urgedAt != null)
                                Pill(
                                  'استعجال',
                                  bg: p.redSoft,
                                  fg: p.red,
                                  icon: 'urgent',
                                ),
                            ],
                          ),
                        ),
                        const Gap(14),
                      ],
                      const Gap(4),
                      SectionTitle(
                        'إقرارات هذا الشهر',
                        trailing: Text(
                          'متبقي ${remaining.length} من ${rets.length}',
                          style: txt(FS.meta, p.mut),
                        ),
                      ),
                      const Gap(8),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: remaining.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  rets.isEmpty
                                      ? 'لا توجد إقرارات مستحقة هذا الشهر'
                                      : 'كل إقرارات الشهر اتقدمت',
                                  style: txt(FS.body, p.mut),
                                ),
                              )
                            : Column(
                                children: [
                                  for (
                                    var i = 0;
                                    i < remaining.take(3).length;
                                    i++
                                  )
                                    InkWell(
                                      mouseCursor: WidgetStateMouseCursor.clickable,
                                      onTap: () => push(
                                        context,
                                        const ObligationsScreen(),
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          border: i > 0
                                              ? Border(
                                                  top: BorderSide(
                                                    color: p.line,
                                                  ),
                                                )
                                              : null,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: p.ch,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              alignment: Alignment.center,
                                              child: AppIcon(
                                                'doc',
                                                color: p.gold,
                                                size: 17,
                                              ),
                                            ),
                                            const Gap(10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                                children: [
                                                  Law6Line(
                                                    fileId: remaining[i].file.id,
                                                    slot: false,
                                                    name: Text(
                                                      remaining[i].file.title,
                                                      style: txt(FS.body, p.ink, w: FontWeight.w600),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const Gap(2),
                                                  Row(
                                                    children: [
                                                      Expanded(child: Text(remaining[i].title, style: txt(FS.cap, p.mut), maxLines: 2, overflow: TextOverflow.ellipsis)),
                                                      const Gap(8),
                                                      Pill(
                                                        'متبقي ${daysLeft(remaining[i].effectiveDue).clamp(0, 999)}',
                                                        bg: p.golds,
                                                        fg: p.goldt,
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (remaining.length > 3)
                                    LinkText(
                                      'عرض الكل (${remaining.length})',
                                      onTap: () => push(
                                        context,
                                        const ObligationsScreen(),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          // الإجراءات السريعة تحت القائمة العليا، والقائمة تبقى في المقدمة.
          if (hasQuick)
            Positioned(
              top: _headerH > 26 ? _headerH - 26 : 0,
              left: 0,
              right: 0,
              child: ListenableBuilder(
                listenable: _scroll,
                builder: (context, _) {
                  final off = _scroll.hasClients ? _scroll.offset : 0.0;
                  final t = Curves.easeOut.transform(
                    (off / (_kQuickFull - _kQuickMin)).clamp(0.0, 1.0),
                  );
                  return Container(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      26 + 14 - 7 * t,
                      16,
                      7 * t,
                    ),
                    decoration: BoxDecoration(
                      color: p.bg,
                      boxShadow: [
                        BoxShadow(
                          color: Color.fromRGBO(0, 0, 0, 0.12 * t),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    // كل زر بعرض ربع الشاشة دائماً؛ إن كانت الأزرار أقل من أربعة تتوسط الصف.
                    child: Row(
                      children: [
                        if (actions.length < 4)
                          Spacer(flex: 4 - actions.length),
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) const Gap(8),
                          tile(actions[i].$1, actions[i].$2, actions[i].$3, t),
                        ],
                        if (actions.length < 4)
                          Spacer(flex: 4 - actions.length),
                      ],
                    ),
                  );
                },
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: KeyedSubtree(
              key: _hk,
              child: Container(
                decoration: BoxDecoration(
                  color: p.ch,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(26),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  18,
                  MediaQuery.paddingOf(context).top + 16,
                  18,
                  18,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const LogoTile(size: 48, shadow: false),
                        const Gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${weekday(now)}، ${dm(now)}',
                                style: txt(FS.meta, p.onch2),
                              ),
                              Text(
                                '$greet، ${me.name.startsWith('أ.') ? me.name.split(' ').take(2).join(' ') : me.name.split(' ').first}',
                                style: head(FS.title, p.onch),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        HBtn(
                          icon: s.isNight ? 'sun' : 'moon',
                          label: s.isNight ? 'الوضع النهاري' : 'الوضع الليلي',
                          onTap: s.toggleDayNight,
                        ),
                        const Gap(8),
                        HBtn(
                          icon: 'bell',
                          label:
                              'الإشعارات${s.unreadCount > 0 ? '، ${s.unreadCount} جديدة' : ''}',
                          badge: s.unreadCount > 0 ? '${s.unreadCount}' : null,
                          onTap: () => showNotifications(context),
                        ),
                      ],
                    ),
                    const Gap(14),
                    HeaderSearch(
                      controller: _q,
                      hint: 'ابحث باسم العميل أو رقم التسجيل أو الملف',
                      readOnly: true,
                      onTap: () => push(context, const SearchScreen()),
                    ),
                    const Gap(14),
                    Row(
                      children: [
                        stat(
                          '$activeFiles',
                          'ملف نشط',
                          () => MainShell.of(context)?.select(2),
                        ),
                        const Gap(8),
                        stat(
                          '$thisWeek',
                          'مواعيد هذا الأسبوع',
                          () => MainShell.of(context)?.select(3),
                        ),
                        const Gap(8),
                        stat(
                          '$newDecisions',
                          'قرارات لجان مفتوحة',
                          () => push(
                            context,
                            const FormsScreen(
                              initialFilter: 'قرارات اللجان',
                              standalone: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// لوحة الإشعارات.
Future<void> showNotifications(BuildContext context) {
  final s = context.read<AppState>();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق',
    barrierColor: const Color(0x800A0B0D),
    pageBuilder: (c, _, _) {
      final p = AppPalette.of(c);
      return ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final list = s.myNotices.take(30).toList();
          return Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                MediaQuery.paddingOf(c).top + 70,
                12,
                24,
              ),
              child: Material(
                color: p.surf,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                elevation: 12,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(c).height * 0.7,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'الإشعارات',
                                style: head(FS.sub, p.ink),
                              ),
                            ),
                            LinkText(
                              'تعليم الكل كمقروء',
                              onTap: s.unreadCount > 0 ? s.markAllRead : null,
                            ),
                            if (s.can('notices.deleteAll') &&
                                list.isNotEmpty) ...[
                              const Gap(12),
                              InkWell(
                                mouseCursor: WidgetStateMouseCursor.clickable,
                                onTap: () async {
                                  if (await confirm(
                                    c,
                                    'حذف كل الإشعارات؟',
                                    'تُحذف هذه الإشعارات عند كل أعضاء المكتب، ولا يمكن استرجاعها.',
                                    yes: 'حذف الكل',
                                    who: kWhoAll,
                                    undo: kUndoNever,
                                    danger: true,
                                  ))
                                    await s.deleteAllNoticesForAll();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'حذف الكل',
                                    style: txt(
                                      FS.meta,
                                      p.red,
                                      w: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (list.isEmpty)
                        const EmptyState(text: 'لا توجد إشعارات', icon: 'bell'),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final n = list[i];
                            Future<bool> askDelete() => confirm(
                              c,
                              'حذف الإشعار؟',
                              'يُحذف عند كل أعضاء المكتب، ولا يمكن استرجاعه.',
                              yes: 'حذف',
                              who: kWhoAll,
                              undo: kUndoNever,
                              danger: true,
                            );
                            final item = InkWell(
                              mouseCursor: WidgetStateMouseCursor.clickable,
                              onTap: () {
                                s.markRead(n);
                                popSelf(c);
                                if (n.ref.startsWith('task:')) {
                                  final t = s.tasks
                                      .where((x) => 'task:${x.id}' == n.ref)
                                      .firstOrNull;
                                  if (t != null)
                                    push(
                                      context,
                                      t.assigneeId == s.me?.id
                                          ? const MyTasksScreen()
                                          : const AssignedTasksScreen(),
                                    );
                                } else if (n.ref.startsWith('form:') ||
                                    n.ref.startsWith('holiday:')) {
                                  final id = n.ref.split(':')[1];
                                  final f = s.forms
                                      .where((x) => x.id == id)
                                      .firstOrNull;
                                  if (f != null) showFormDetail(context, f);
                                } else if (n.ref.startsWith('ret') ||
                                    n.ref.startsWith('returns')) {
                                  push(context, const ObligationsScreen());
                                } else if (n.ref.startsWith('weekly:')) {
                                  final d = n.ref.substring(7).split('-');
                                  push(
                                    context,
                                    WeeklySummaryScreen(
                                      slot: DateTime(
                                        int.parse(d[0]),
                                        int.parse(d[1]),
                                        int.parse(d[2]),
                                        22,
                                      ),
                                    ),
                                  );
                                } else if (n.ref.startsWith('hday:')) {
                                  push(context, HolidaysScreen(year: int.tryParse(n.ref.split('-').elementAtOrNull(1) ?? '')));
                                } else if (n.ref.startsWith('inst:')) {
                                  push(
                                    context,
                                    DebtDetailScreen(
                                      debtId: n.ref.split(':')[1],
                                    ),
                                  );
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: n.read ? null : p.golds,
                                  border: Border(
                                    top: BorderSide(color: p.line),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: p.ch,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      alignment: Alignment.center,
                                      child: AppIcon(
                                        n.kind == 'done' ? 'check' : n.kind,
                                        color: p.gold,
                                        size: 17,
                                      ),
                                    ),
                                    const Gap(10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            n.title,
                                            style: txt(
                                              FS.body,
                                              p.ink,
                                              w: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            n.body,
                                            style: txt(FS.meta, p.mut),
                                          ),
                                          Text(
                                            relative(n.at),
                                            style: txt(10.5, p.mut),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!n.read)
                                      Container(
                                        margin: const EdgeInsets.only(top: 6),
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: p.red,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    if (s.can('notices.deleteAll'))
                                      InkWell(
                                        mouseCursor: WidgetStateMouseCursor.clickable,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        onTap: () async {
                                          if (await askDelete())
                                            await s.deleteNoticeForAll(n);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: AppIcon(
                                            'trash',
                                            color: p.mut,
                                            size: 16,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                            // الحذف بالسحب للمالك ومدير المكتب فقط، ويمسح الإشعار عند الجميع.
                            if (!s.can('notices.deleteAll')) return item;
                            return Dismissible(
                              key: ValueKey(n.id),
                              direction: DismissDirection.horizontal,
                              background: Container(
                                color: p.redSoft,
                                alignment: AlignmentDirectional.centerStart,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                child: AppIcon('trash', color: p.red, size: 18),
                              ),
                              secondaryBackground: Container(
                                color: p.redSoft,
                                alignment: AlignmentDirectional.centerEnd,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                child: AppIcon('trash', color: p.red, size: 18),
                              ),
                              confirmDismiss: (_) => askDelete(),
                              onDismissed: (_) => s.deleteNoticeForAll(n),
                              child: item,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
