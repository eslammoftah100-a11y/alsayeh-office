import '../widgets/law6_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';
import '../widgets/nav.dart';

Future<void> extendReturnDialog(BuildContext context, ReturnDue r) async {
  final s = context.read<AppState>();
  final d = await pickDate(
    context,
    initial: r.effectiveDue,
    first: r.due.original,
    help: 'المد الرسمي المعلن',
  );
  if (d != null) await s.extendReturn(r, d);
}

/// الإقرارات داخل الملف.
class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({super.key, required this.fileId});
  final String fileId;
  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  String filter = 'هذا الشهر';

  Widget _row(BuildContext context, ReturnDue r, bool first) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final late = s.isLateReturn(r);
    Widget lead = r.submitted
        ? Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.wab,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: AppIcon('check', color: p.grn, size: 17, weight: 2.4),
          )
        : Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: late ? p.redSoft : p.chip,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: AppIcon('cal', color: late ? p.red : p.mut, size: 17),
          );
    String sub;
    if (r.submitted) {
      sub =
          'قُدّم ${dm(r.record!.submittedAt!)} · سجّله ${s.member(r.record!.submittedBy)?.name ?? ''}';
    } else if (r.manuallyExtended) {
      sub =
          'مد الميعاد إلى ${wdmy(r.effectiveDue)} · ${s.member(r.record?.extendedBy)?.name ?? ''}';
    } else if (r.due.extended) {
      sub =
          '${dm(r.due.original)} ${weekday(r.due.original)}، اتمد لـ${wdm(r.due.effective)}';
    } else {
      sub = 'آخر ميعاد ${dmy(r.effectiveDue)}';
    }
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap:
          context.read<AppState>().canAny(['returns.submit', 'returns.extend'])
          ? () => _actions(context, r)
          : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: p.line)),
        ),
        child: Row(
          children: [
            lead,
            const Gap(10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title, style: txt(FS.body, p.ink, w: FontWeight.w600)),
                  Text(sub, style: txt(FS.cap, late ? p.red : p.mut)),
                ],
              ),
            ),
            if (!r.submitted)
              (r.due.extended || r.manuallyExtended)
                  ? Pill('اتمد', bg: p.extb, fg: p.extt)
                  : Pill(
                      late ? 'متأخر' : kMonths[r.effectiveDue.month - 1],
                      bg: late ? p.redSoft : p.chip,
                      fg: late ? p.red : p.ink,
                    ),
          ],
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, ReturnDue r) => showAppSheet(
    context,
    title: r.title,
    sub: '${r.file.title} · آخر ميعاد ${wdmy(r.effectiveDue)}',
    children: (c) => [
      if (context.read<AppState>().can('returns.submit'))
        PBtn(
          r.submitted ? 'إلغاء «تم التقديم»' : 'تم تقديم الإقرار',
          icon: 'check',
          goldBorder: true,
          onTap: () async {
            await context.read<AppState>().setReturnSubmitted(r, !r.submitted);
            if (c.mounted) popSelf(c);
          },
        ),
      if (!r.submitted && context.read<AppState>().can('returns.extend'))
        OBtn(
          'مد الميعاد',
          icon: 'cal',
          onTap: () async {
            popSelf(c);
            await extendReturnDialog(context, r);
          },
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('returns.view')) return const NoAccessScreen(title: 'الإقرارات');
    final f = s.file(widget.fileId)!;
    final t = today();
    final all = s.returnsOf(
      f,
      DateTime(t.year - 1, t.month, 1),
      DateTime(t.year + 1, t.month + 1, 0),
    );
    final thisMonth = all
        .where(
          (r) =>
              r.effectiveDue.year == t.year &&
              r.effectiveDue.month == t.month &&
              (r.submitted || !r.effectiveDue.isBefore(t) || s.isLateReturn(r)),
        )
        .toList();
    final late = all.where(s.isLateReturn).toList();
    final open = all
        .where((r) => !r.submitted && !r.effectiveDue.isBefore(t))
        .toList();
    final upcoming = open
        .where((r) => r.effectiveDue.isAfter(lastDayOfMonth(t.year, t.month)))
        .take(6)
        .toList();
    final done = all
        .where((r) => r.submitted)
        .toList()
        .reversed
        .take(8)
        .toList();
    final focus = [...late, ...open].where((r) => !r.submitted).firstOrNull;
    List<ReturnDue> shownFor(String filter) => switch (filter) {
      'القادمة' => upcoming,
      'تم تقديمها' => done,
      _ => [...late, ...thisMonth.where((r) => !late.contains(r))],
    };
    const tabs = ['هذا الشهر', 'القادمة', 'تم تقديمها'];
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الإقرارات',
            sub: 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f.id, padding: const EdgeInsets.only(top: 6)),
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
                final shown = shownFor(tab);
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (f.taxTypes.every(
                      (t) => ![
                        'قيمة مضافة',
                        'كسب عمل',
                        'أرباح تجارية',
                      ].contains(t.name),
                    ))
                      const NoteBox(
                        icon: 'info',
                        text: 'أنواع الضريبة في هذا الملف ليس لها مواعيد إقرارات حالياً.',
                      ),
                    if (focus != null) ...[
                      AppCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                focus.effectiveDue.isBefore(t)
                                    ? LateDot(
                                        days: daysBetween(focus.effectiveDue, t),
                                        size: 60,
                                      )
                                    : Ring(
                                        days: daysLeft(focus.effectiveDue),
                                        total: 30,
                                        color: urgencyColor(
                                          p,
                                          daysLeft(focus.effectiveDue),
                                        ),
                                        size: 60,
                                      ),
                                const Gap(12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        focus.title,
                                        style: txt(
                                          FS.data,
                                          p.ink,
                                          w: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'آخر ميعاد ${dm(focus.effectiveDue)} · لم يُقدَّم بعد',
                                        style: txt(FS.meta, p.mut),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Gap(10),
                            Row(
                              children: [
                                if (s.can('returns.submit'))
                                  Expanded(
                                    flex: 14,
                                    child: PBtn(
                                      'تم تقديم الإقرار',
                                      icon: 'check',
                                      goldBorder: true,
                                      height: 46,
                                      onTap: () =>
                                          s.setReturnSubmitted(focus, true),
                                    ),
                                  ),
                                const Gap(8),
                                if (s.can('returns.extend'))
                                  Expanded(
                                    flex: 10,
                                    child: OBtn(
                                      'مد الميعاد',
                                      icon: 'cal',
                                      height: 46,
                                      color: p.ink,
                                      onTap: () =>
                                          extendReturnDialog(context, focus),
                                    ),
                                  ),
                              ],
                            ),
                            const Gap(6),
                            Text(
                              '«مد الميعاد» للمد الرسمي المعلن، ويُسجَّل من مدّه ولأي تاريخ',
                              textAlign: TextAlign.center,
                              style: txt(FS.cap, p.mut),
                            ),
                          ],
                        ),
                      ),
                      const Gap(12),
                    ],
                    SectionTitle(filter, size: FS.sub),
                    const Gap(6),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      child: shown.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Text(
                                'لا توجد إقرارات هنا',
                                style: txt(FS.body, p.mut),
                              ),
                            )
                          : Column(
                              children: [
                                for (var i = 0; i < shown.length; i++)
                                  _row(context, shown[i], i == 0),
                              ],
                            ),
                    ),
                    if (filter == 'هذا الشهر' && upcoming.isNotEmpty) ...[
                      const Gap(12),
                      const SectionTitle('القادمة', size: FS.sub),
                      const Gap(6),
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < upcoming.take(3).length; i++)
                              _row(context, upcoming[i], i == 0),
                          ],
                        ),
                      ),
                    ],
                    const Gap(12),
                    const NoteBox(
                      text:
                          'التنبيه أول الشهر، ثم قبل الميعاد بأسبوع وبـ3 أيام',
                    ),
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

/// التزامات الإقرارات لكل العملاء.
class ObligationsScreen extends StatefulWidget {
  const ObligationsScreen({super.key});
  @override
  State<ObligationsScreen> createState() => _ObligationsScreenState();
}

class _ObligationsScreenState extends State<ObligationsScreen> {
  String filter = 'هذا الشهر';
  String type = 'الكل';

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('returns.view'))
      return const NoAccessScreen(title: 'التزامات الإقرارات');
    final t = today();
    final month = s.returnsThisMonth;
    final late = s.lateReturns;
    List<ReturnDue> listFor(String filter) {
      List<ReturnDue> list;
      switch (filter) {
        case 'المتأخرة':
          list = late;
        case 'المقدمة':
          list = [
            ...month,
            ...s.allReturns(
              DateTime(t.year, t.month - 2, 1),
              DateTime(t.year, t.month, 0),
            ),
          ].where((r) => r.submitted).toSet().toList();
        default:
          list = [
            ...late,
            ...month.where((r) => !r.submitted),
            ...month.where((r) => r.submitted),
          ];
      }
      if (type != 'الكل') list = list.where((r) => r.taxType == type).toList();
      return list;
    }

    final list = listFor(filter);
    const tabs = ['هذا الشهر', 'المتأخرة', 'المقدمة'];
    final remaining = month.where((r) => !r.submitted).length;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'التزامات الإقرارات',
            sub: 'كل العملاء · مرتبة بأقرب ميعاد',
            right: [
              if (s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير التزامات الإقرارات',
                  onTap: () => showExportSheet(
                    context,
                    obligationsReport(s, list, '$filter · ${monthYear(t)}'),
                  ),
                ),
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
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        InkWell(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          onTap: () async {
                            final r = await pickFromList(
                              context,
                              title: 'نوع الضريبة',
                              options: const [
                                'الكل',
                                'قيمة مضافة',
                                'كسب عمل',
                                'أرباح تجارية',
                              ],
                              selected: type,
                            );
                            if (r != null) setState(() => type = r);
                          },
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: p.surf,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'نوع الضريبة: $type',
                                  style: txt(FS.meta, p.ink),
                                ),
                                const Gap(6),
                                AppIcon('down', color: p.mut, size: 16),
                              ],
                            ),
                          ),
                        ),
                        const Gap(8),
                        Expanded(
                          child: Text(
                            '${monthYear(t)} · متبقي $remaining · متأخر ${late.length}',
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: txt(FS.meta, p.mut),
                          ),
                        ),
                      ],
                    ),
                    const Gap(10),
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا توجد إقرارات هنا',
                        icon: 'doc',
                      ),
                    for (final r in list) ...[
                      _ObligationCard(r: r),
                      const Gap(8),
                    ],
                    const Gap(4),
                    const NoteBox(
                      text:
                          'التنبيه أول الشهر، ثم قبل الميعاد بأسبوع وبـ3 أيام',
                    ),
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

/// سطر واحد يصغر قليلاً ليسع حتى تبقى الكروت بارتفاع واحد؛ لو احتاج أصغر من 80% ينزل لسطر ثانٍ.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text, this.style);
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final t = TextPainter(text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)), textDirection: TextDirection.rtl, textScaler: MediaQuery.textScalerOf(context))..layout();
      final w = t.width;
      t.dispose();
      if (w * 0.8 > c.maxWidth) return Text(text, style: style);
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, style: style, maxLines: 1, softWrap: false),
      );
    },
  );
}

class _ObligationCard extends StatelessWidget {
  const _ObligationCard({required this.r});
  final ReturnDue r;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final t = today();
    final late = !r.submitted && r.effectiveDue.isBefore(t);
    final lateDays = daysBetween(r.effectiveDue, t);
    // 1.62: الشارة على سطر الاسم، و«تم التقديم» تحتها على سطر البيانات، وكل الكروت بارتفاع واحد.
    final badge = Law6Badge.shows(context.watch<AppState>(), r.file.id);
    final k = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final btn = OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: p.ch,
        side: BorderSide(color: p.gold, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () => s.setReturnSubmitted(r, true),
      child: Text('تم التقديم', style: txt(FS.meta, p.onch, w: FontWeight.w600)),
    );
    final name = Text(r.file.title, style: txt(FS.body, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis);
    final details = [
      _OneLine('كود ${r.file.codeLabel} · ${r.title}', txt(FS.cap, p.mut)),
      late
          ? Text(
              'كان آخر ميعاد ${dm(r.effectiveDue)} · متأخر ${daysWord(lateDays)}',
              style: txt(FS.cap, p.red, w: FontWeight.w600),
            )
          : Text(
              r.submitted
                  ? 'قُدّم ${dm(r.record!.submittedAt!)}'
                  : 'آخر ميعاد ${dm(r.effectiveDue)}${r.due.extended ? ' (اتمد)' : ''}',
              style: txt(FS.cap, r.submitted ? p.grn : p.mut),
            ),
    ];
    final undo = IconButton(
      tooltip: 'إلغاء التقديم',
      onPressed: () => s.setReturnSubmitted(r, false),
      icon: AppIcon('refresh', color: p.mut, size: 18),
    );
    final lead = r.submitted
        ? const DoneDot()
        : (late
              ? LateDot(days: lateDays)
              : Ring(
                  days: daysLeft(r.effectiveDue),
                  total: 30,
                  color: urgencyColor(p, daysLeft(r.effectiveDue)),
                  size: 48,
                ));
    // الكمبيوتر: الزر على يسار الكارت كما هو. الموبايل بشارة: الزر أقصر تحت الشارة، والضغط يشمل ما حوله حتى حافة الكارت.
    final below = badge && !isDesktop;
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(0, 0, 12, 0),
      opacity: r.submitted ? 0.75 : 1,
      border: late ? Border.all(color: p.red, width: 1.5) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 18 + 56 * k),
        child: Row(
          children: [
            lead,
            const Gap(10),
            Expanded(
              child: below
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Gap(8),
                        Padding(padding: const EdgeInsets.only(left: 12), child: Law6Line(fileId: r.file.id, name: name)),
                        Row(
                          children: [
                            Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: details))),
                            r.submitted
                                ? Padding(padding: const EdgeInsets.only(left: 2), child: SizedBox(height: 44, child: undo))
                                : GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    excludeFromSemantics: true,
                                    onTap: () => s.setReturnSubmitted(r, true),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(12, 3, 6, 8),
                                      child: SizedBox(height: 33 * k, child: btn),
                                    ),
                                  ),
                          ],
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Law6Line(fileId: r.file.id, start: 70, end: r.submitted ? 60 : 110, name: name), ...details],
                      ),
                    ),
            ),
            if (!below) Padding(padding: const EdgeInsets.only(left: 12, right: 8), child: r.submitted ? undo : SizedBox(height: 44, child: btn)),
          ],
        ),
      ),
    );
  }
}
