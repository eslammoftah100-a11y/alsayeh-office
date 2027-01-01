import '../widgets/law6_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'file_screen.dart';
import 'forms_screen.dart';
import 'home_screen.dart' show showNotifications;
import 'returns_screen.dart';
import 'search_screen.dart';
import 'settings_screens.dart';
import 'shell.dart';
import 'tasks_screen.dart';
import 'v121_screens.dart';

/// يزيد كلما فُتحت الرئيسية من القائمة الجانبية: ترجع لأولها.
final homeToTop = ValueNotifier<int>(0);

/// رئيسية الكمبيوتر (التصميم المعتمد 2026-12-29): ترحيب وشعار أكبر، ثلاثة أرقام تُفتح،
/// أزرار سريعة تصغر مع النزول، ثم المواعيد والمهام والإقرارات والتقويم وأحدث الملفات.
class DesktopHome extends StatefulWidget {
  const DesktopHome({super.key, required this.actions});

  /// الإجراءات السريعة حسب الصلاحية: (الأيقونة، الاسم، الفعل).
  final List<(String, String, VoidCallback)> actions;
  @override
  State<DesktopHome> createState() => _DesktopHomeState();
}

class _DesktopHomeState extends State<DesktopHome> {
  final _scroll = ScrollController();

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    homeToTop.addListener(_top);
  }

  @override
  void dispose() {
    homeToTop.removeListener(_top);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final me = s.me!;
    final now = DateTime.now();
    final greet = now.hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final name = me.name.startsWith('أ.') || me.name.startsWith('المستشار') ? me.name : 'أ. ${me.name}';
    final up = s.upcoming();
    final weekEnd = addDays(today(), 7);
    final open = s.myTasks.where((t) => t.status != TaskStatus.done).toList();
    final late = open.where((t) => daysLeft(t.due) < 0).length;
    final thisWeek = up.where((u) => !u.due.isAfter(weekEnd)).length + open.where((t) => !t.due.isAfter(weekEnd)).length;
    final decisions = s.openForms.where((f) => f.isDecision).length;
    final files = s.visibleFiles.where((f) => !f.closed).toList();
    final canReturns = s.can('returns.view');
    final rets = canReturns ? s.returnsThisMonth : const [];
    final remaining = rets.where((r) => !r.submitted).toList();
    final nearest = up.where((u) => daysLeft(u.due) >= 0).map((u) => daysLeft(u.due)).fold<int?>(null, (m, d) => m == null || d < m ? d : m);
    final summary = [
      if (nearest != null) nearest == 0 ? 'عندك ميعاد اليوم' : 'أقرب ميعاد بعد $nearest ${nearest >= 3 && nearest <= 10 ? 'أيام' : 'يوم'}',
      if (remaining.isNotEmpty) 'إقرارات الشهر المتبقية ${remaining.length}',
      if (late > 0) 'مهام متأخرة $late',
    ].join(' · ');

    final header = HeaderFrame(
      radius: 30,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      // الشعار انتقل إلى أعلى الشريط الجانبي.
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${weekday(now)}، ${dm(now)} ${now.year}', style: txt(FS.meta, p.gold)),
                Text('$greet، $name', key: const Key('greeting'), style: head(FS.title + 3, p.onch), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (summary.isNotEmpty) Text(summary, style: txt(FS.meta, p.onch2), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const Gap(14),
          Expanded(
            flex: 4,
            child: HeaderSearch(
              controller: TextEditingController(),
              hint: 'ابحث باسم العميل أو رقم التسجيل أو الملف',
              readOnly: true,
              onTap: () => push(context, const SearchScreen()),
            ),
          ),
          const Gap(14),
          HBtn(icon: s.isNight ? 'sun' : 'moon', label: s.isNight ? 'الوضع النهاري' : 'الوضع الليلي', onTap: s.toggleDayNight),
          const Gap(8),
          HBtn(
            icon: 'bell',
            label: 'الإشعارات${s.unreadCount > 0 ? '، ${s.unreadCount} جديدة' : ''}',
            badge: s.unreadCount > 0 ? '${s.unreadCount}' : null,
            onTap: () => showNotifications(context),
          ),
          const Gap(8),
          HBtn(icon: 'grid', label: 'القائمة', onTap: () => MainShell.of(context)?.toggleMenu()),
        ],
      ),
    );
    final stats = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stat(p, 'folder', '${files.length}', 'ملف نشط', 'اضغط لعرض الملفات', () => MainShell.of(context)?.select(2, reset: true)),
        const Gap(14),
        _stat(p, 'cal', '$thisWeek', 'مواعيد هذا الأسبوع', 'اضغط لعرض المواعيد', () => MainShell.of(context)?.select(3, reset: true, filter: 'مواعيد تقترب')),
        const Gap(14),
        _stat(p, 'doc', '$decisions', 'قرارات لجان مفتوحة', 'اضغط لعرض القرارات', () => push(context, const FormsScreen(initialFilter: 'قرارات اللجان', standalone: true))),
      ],
    );

    // ===== العمود الأول: المواعيد =====
    final deadlines = _card(
      context,
      icon: 'cal',
      title: 'مواعيد تقترب',
      link: ('عرض الكل', () => MainShell.of(context)?.select(3, reset: true, filter: 'مواعيد تقترب')),
      children: [
        if (up.isEmpty) const EmptyState(text: 'لا توجد مواعيد مفتوحة', icon: 'cal'),
        for (final u in up.take(4))
          _row(
            p,
            onTap: () {
              if (u.formId != null) {
                showFormDetail(context, s.forms.firstWhere((x) => x.id == u.formId));
              } else if (s.file(u.fileId) != null) {
                push(context, FileScreen(fileId: u.fileId));
              }
            },
            lead: Ring(days: daysLeft(u.due).clamp(0, 999), total: u.total, color: urgencyColor(p, daysLeft(u.due))),
            title: u.title,
            sub: '${u.sub} · ${wdm(u.due)}',
            fileId: u.fileId,
            trail: AddToCalendarBtn(title: '${u.title} · ${u.sub}', day: u.due, details: 'من تطبيق السايح', size: 36),
          ),
      ],
    );

    // ===== العمود الثاني: المهام والإقرارات =====
    final tasks = _card(
      context,
      icon: 'brief',
      title: 'مهامي',
      link: ('عرض الكل', () => push(context, const MyTasksScreen())),
      children: [
        if (open.isEmpty) Text('لا توجد مهام مفتوحة', style: txt(FS.meta, p.mut)),
        for (final t in open.take(3))
          _row(
            p,
            bg: daysLeft(t.due) < 0 ? p.redSoft : null,
            onTap: () => push(context, const MyTasksScreen()),
            title: t.title,
            sub: 'ميعادها ${wdm(t.due)}',
            trail: daysLeft(t.due) < 0 ? Pill('متأخرة', bg: p.red, fg: Colors.white) : null,
          ),
      ],
    );
    final returns = !canReturns
        ? null
        : _card(
            context,
            icon: 'doc',
            title: 'إقرارات هذا الشهر',
            link: ('التزامات الإقرارات', () => push(context, const ObligationsScreen())),
            children: [
              if (remaining.isEmpty) Text(rets.isEmpty ? 'لا توجد إقرارات مستحقة هذا الشهر' : 'كل إقرارات الشهر اتقدمت', style: txt(FS.meta, p.mut)),
              for (final r in remaining.take(3))
                _row(
                  p,
                  onTap: () => push(context, const ObligationsScreen()),
                  title: r.file.title,
                  fileId: r.file.id,
                  sub: r.title,
                  trail: Pill('متبقي ${daysLeft(r.effectiveDue).clamp(0, 999)}', bg: p.golds, fg: p.goldt),
                ),
            ],
          );

    // ===== العمود الثالث: 4 أسابيع وأحدث الملفات =====
    final latest = [...files]..sort((a, b) => b.code.compareTo(a.code));
    final calendar = _card(
      context,
      icon: 'cal',
      title: 'خلال 4 أسابيع',
      children: [_FourWeeks(due: [for (final u in up) dayOnly(u.due)], onDay: () => MainShell.of(context)?.select(3, reset: true, filter: 'مواعيد تقترب'))],
    );
    final newest = _card(
      context,
      icon: 'folder',
      title: 'أحدث الملفات',
      link: ('عرض الكل', () => MainShell.of(context)?.select(2, reset: true)),
      children: [
        for (final f in latest.take(3))
          _row(
            p,
            onTap: () => push(context, FileScreen(fileId: f.id)),
            lead: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(8)),
              child: Text(f.codeLabel, style: txt(FS.cap, p.gold, w: FontWeight.w700)),
            ),
            title: f.title,
            fileId: f.id,
          ),
      ],
    );

    // ===== أسفل الصفحة =====
    final byType = <String, int>{};
    for (final f in files) {
      for (final t in f.typeNames) {
        byType[t] = (byType[t] ?? 0) + 1;
      }
    }
    final types = byType.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final chart = types.isEmpty
        ? null
        : _card(
            context,
            icon: 'chart',
            title: 'الملفات حسب نوع الضريبة',
            link: s.can('reports.view') ? ('التقارير', () => push(context, const ReportsScreen())) : null,
            children: [
              for (final e in types.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(width: 110, child: Text(e.key, style: txt(FS.meta, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(value: e.value / types.first.value, minHeight: 10, color: p.gold, backgroundColor: p.chip),
                        ),
                      ),
                      const Gap(10),
                      Text('${e.value}', style: txt(FS.meta, p.ink, w: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          );
    final notices = _card(
      context,
      icon: 'bell',
      title: 'آخر الإشعارات',
      link: ('عرض الكل', () => showNotifications(context)),
      children: [
        if (s.myNotices.isEmpty) Text('لا توجد إشعارات', style: txt(FS.meta, p.mut)),
        for (final n in s.myNotices.take(3)) _row(p, onTap: () => showNotifications(context), title: n.title, sub: n.body),
      ],
    );
    final dues = [
      if (s.can('collection.view'))
        for (final d in s.openDebts)
          for (final i in d.unpaid) (dayOnly(i.due), i, d),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final next = dues.where((x) => !x.$1.isBefore(today())).firstOrNull;
    final collection = !s.can('collection.view')
        ? null
        : _card(
            context,
            icon: 'money',
            title: 'الحجز والتحصيل',
            link: ('عرض الكل', () => push(context, const DebtsScreen())),
            children: [
              if (next == null)
                Text('لا توجد أقساط قادمة', style: txt(FS.meta, p.mut))
              else ...[
                Text('قسط ${egp(money(next.$2.amount) ?? 0)}', style: head(FS.h2, p.ink)),
                Law6Line(
                  fileId: next.$3.fileId,
                  slot: false,
                  name: Text('ملف ${s.file(next.$3.fileId)?.codeLabel ?? ''} · ${s.file(next.$3.fileId)?.title ?? ''}', style: txt(FS.cap, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Text(wdm(next.$1), style: txt(FS.cap, p.mut)),
              ],
            ],
          );

    Widget columns(List<List<Widget?>> cols, List<int> flex) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < cols.length; i++) ...[
          if (i > 0) const Gap(14),
          Expanded(
            flex: flex[i],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final w in cols[i].whereType<Widget>()) ...[w, const Gap(14)],
              ],
            ),
          ),
        ],
      ],
    );

    const full = 74.0, small = 58.0;
    // 1.61: المستطيلات الثلاثة أول الصفحة الفاتحة، وارتفاعها يتبع حجم الخط.
    final statH = 10 + 54 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          header,
          Expanded(
            child: Stack(
              children: [
                ListView(
                  key: const Key('desktop-home'),
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(16, 12 + statH + (widget.actions.isEmpty ? 12 : full + 22), 16, 16),
                  children: [
                    columns([
                      [deadlines],
                      [tasks, returns],
                      [calendar, newest],
                    ], const [4, 4, 3]),
                    columns([
                      [chart],
                      [notices],
                      [const SavingsHomeCard(), collection],
                    ], const [4, 4, 3]),
                  ],
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ListenableBuilder(
                    listenable: _scroll,
                    builder: (context, _) {
                      final off = _scroll.hasClients ? _scroll.offset : 0.0;
                      final t = (off / 70).clamp(0.0, 1.0);
                      // ركنا الصفحة ملفوفان كباقي الشاشات، وخلفهما لون الرأس فلا يظهر ما يمر تحتهما.
                      return Stack(
                        children: [
                          Positioned(top: 0, left: 0, right: 0, height: kPageCurve, child: ColoredBox(color: p.ch)),
                          Container(
                          decoration: BoxDecoration(color: p.bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(kPageCurve))),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Column(
                            children: [
                              SizedBox(height: statH, child: stats),
                              if (widget.actions.isNotEmpty) ...[
                                const Gap(12),
                                SizedBox(
                                  height: full + (small - full) * t,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: t > 0.5 ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < widget.actions.length; i++) ...[
                                        if (i > 0) const Gap(14),
                                        if (t > 0.5) _small(p, widget.actions[i]) else Expanded(child: _big(p, widget.actions[i])),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(AppPalette p, String icon, String n, String label, String hint, VoidCallback onTap) => Expanded(
    child: Material(
      color: p.ch2,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                child: AppIcon(icon, color: p.gold, size: 23),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$n  ', style: head(FS.num + 8, p.onch)),
                        TextSpan(text: label, style: txt(FS.body, p.onch, w: FontWeight.w600)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(hint, style: txt(FS.cap, p.onch2), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _big(AppPalette p, (String, String, VoidCallback) a) => Material(
    color: p.surf,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      borderRadius: BorderRadius.circular(18),
      onTap: a.$3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(13)),
              alignment: Alignment.center,
              child: AppIcon(a.$1, color: p.gold, size: 20),
            ),
            const Gap(12),
            Expanded(child: Text(a.$2, style: txt(FS.data, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
            Text('+', style: head(FS.h2, p.goldt)),
          ],
        ),
      ),
    ),
  );

  Widget _small(AppPalette p, (String, String, VoidCallback) a) => Tooltip(
    message: a.$2,
    child: Material(
      color: p.surf,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(18),
        onTap: a.$3,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: p.ch, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon(a.$1, color: p.gold, size: 19),
          ),
        ),
      ),
    ),
  );

  Widget _card(BuildContext context, {required String icon, required String title, (String, VoidCallback)? link, required List<Widget> children}) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: p.golds, borderRadius: BorderRadius.circular(10)),
                alignment: Alignment.center,
                child: AppIcon(icon, color: p.goldt, size: 16),
              ),
              const Gap(10),
              Expanded(child: Text(title, style: head(FS.sub, p.ink), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (link != null) LinkText(link.$1, onTap: link.$2),
            ],
          ),
          const Gap(10),
          ...children,
        ],
      ),
    );
  }

  Widget _row(AppPalette p, {required String title, String? sub, String? fileId, Widget? lead, Widget? trail, Color? bg, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: bg ?? p.bg,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              if (lead != null) ...[lead, const Gap(10)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: txt(FS.body, p.ink, w: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (sub != null && sub.isNotEmpty) Text(sub, style: txt(FS.cap, p.mut), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Law6Badge(fileId, padding: const EdgeInsetsDirectional.only(start: 8)),
              if (trail != null) ...[const Gap(8), trail],
            ],
          ),
        ),
      ),
    ),
  );
}

/// أربعة أسابيع من أول الأسبوع الحالي، وأيام المواعيد معلَّمة بنقطة.
class _FourWeeks extends StatelessWidget {
  const _FourWeeks({required this.due, required this.onDay});
  final List<DateTime> due;
  final VoidCallback onDay;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = today();
    final start = DateTime(t.year, t.month, t.day - (t.weekday % 7));
    const names = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];
    Widget day(DateTime d) {
      final n = due.where((x) => x == d).length;
      final isToday = d == t;
      return Expanded(
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          onTap: n > 0 ? onDay : null,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 40,
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: isToday ? p.ch : (n > 0 ? p.golds : null),
              borderRadius: BorderRadius.circular(10),
              border: n > 0 && !isToday ? Border.all(color: p.gold) : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${d.day}', style: txt(FS.cap, isToday ? p.gold : p.ink, w: FontWeight.w600, height: 1.1)),
                if (n > 0)
                  Container(width: 5, height: 5, decoration: BoxDecoration(color: p.red, shape: BoxShape.circle)),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [for (final n in names) Expanded(child: Center(child: Text(n, style: txt(FS.cap, p.mut), maxLines: 1)))]),
        for (var w = 0; w < 4; w++) Row(children: [for (var i = 0; i < 7; i++) day(DateTime(start.year, start.month, start.day + w * 7 + i))]),
      ],
    );
  }
}
