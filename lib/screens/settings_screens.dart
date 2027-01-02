import '../data/holidays_expected.dart';
import '../services/window.dart';
import '../core/platform.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/gate.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart';
import 'mail_screen.dart';
import 'devices_screen.dart';
import 'more_screen.dart';
import '../widgets/nav.dart';

/// المظهر: 3 ثيمات × نهاري وليلي.
class ThemesScreen extends StatelessWidget {
  const ThemesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: isDesktop ? 'المظهر والعرض' : 'المظهر', sub: s.palette.name),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (isDesktop) ...[
                  const SectionTitle('حجم النافذة', size: FS.sub),
                  const Gap(6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in kWindowSizes.entries)
                        ChoiceChip(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          label: Text(e.value),
                          selected: s.windowSize == e.key,
                          onSelected: (_) {
                            s.setWindowSize(e.key);
                            applyWindowSize(e.key);
                          },
                        ),
                    ],
                  ),
                  const Gap(14),
                  const SectionTitle('عرض المعاينة', size: FS.sub),
                  const Gap(6),
                  Seg(
                    options: AppState.paneNames,
                    selected: AppState.paneNames[s.paneStep],
                    onChanged: (v) => s.setPaneStep(AppState.paneNames.indexOf(v)),
                  ),
                  const Gap(14),
                  const SectionTitle('شاشة الدخول', size: FS.sub),
                  const Gap(2),
                  Text('لون شاشة فتح البرنامج وتسجيل الدخول واستعادة كلمة السر، ويُحفظ على هذا الجهاز وحده.', style: txt(FS.meta, p.mut, height: 1.6)),
                  const Gap(8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final (i, name) in AppState.gateNames.indexed)
                        GateThumb(
                          key: Key('gate-$i'),
                          name: name,
                          navy: i == 1,
                          selected: s.gateNavy == (i == 1),
                          onTap: () => s.setGateNavy(i == 1),
                        ),
                    ],
                  ),
                  const Gap(16),
                  const SectionTitle('المظهر', size: FS.sub),
                  const Gap(6),
                ],
                Text(
                  'كل مظهر في سطر: النهاري يميناً وبجواره الليلي. الذهبي للتفاعل في كل المظاهر، وفي «أزرق وأخضر» الأخضر مكانه، بألوان شعار مصلحة الضرائب. العداد الدائري أحمر وبرتقالي وأخضر حسب قرب الميعاد.',
                  style: txt(FS.meta, p.mut, height: 1.6),
                ),
                const Gap(12),
                GridView.count(
                  crossAxisCount: isDesktop ? (MediaQuery.sizeOf(context).width / 420).floor().clamp(2, 4) : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.62,
                  children: [
                    for (final t in AppPalette.all.where((t) => isDesktop || !t.id.startsWith('navy')))
                      _ThemeMini(
                        t: t,
                        selected: t.id == s.themeId,
                        onTap: () => s.setTheme(t.id),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// حجم الخط: أربع درجات فقط، تكبير بصري لكل النصوص دون تغيير ترتيب الأرقام والملفات والبيانات.
class FontSizeScreen extends StatelessWidget {
  const FontSizeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'حجم الخط', sub: AppState.fontNames[s.fontStep]),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'اختر الحجم الأنسب لعينك. يتغير شكل النصوص فقط، ولا يتغير ترتيب الأرقام ولا الملفات ولا البيانات، ويُحفظ على هذا الهاتف.',
                  style: txt(FS.meta, p.mut, height: 1.6),
                ),
                const Gap(12),
                for (var i = 0; i < AppState.fontNames.length; i++) ...[
                  OptRow(
                    icon: 'edit',
                    title: AppState.fontNames[i],
                    sub: i == 0
                        ? 'الحجم الأصلي للتطبيق'
                        : 'أكبر بنحو ${((AppState.fontScales[i] - 1) * 100).round()}%',
                    selected: s.fontStep == i,
                    tint: p.ch,
                    iconColor: p.gold,
                    onTap: () => s.setFontStep(i),
                  ),
                  const Gap(8),
                ],
                const Gap(6),
                Text('معاينة', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
                const Gap(6),
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('شركة النور للتجارة', style: head(FS.h2, p.ink)),
                      const Gap(4),
                      Text(
                        'ملف 12 · أرباح تجارية · آخر ميعاد 25/12/2026',
                        style: txt(FS.body, p.mut),
                      ),
                      const Gap(4),
                      Text(
                        'الضريبة المستحقة 125,000 ج',
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                    ],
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

class _ThemeMini extends StatelessWidget {
  const _ThemeMini({
    required this.t,
    required this.selected,
    required this.onTap,
  });
  final AppPalette t;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget line(int d, Color c) => Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: t.surf,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              value: d / 30,
              strokeWidth: 4,
              color: c,
              backgroundColor: t.chip,
            ),
          ),
          const Gap(8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 7,
                  width: 70,
                  decoration: BoxDecoration(
                    color: t.ink.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Gap(4),
                Container(
                  height: 6,
                  width: 46,
                  decoration: BoxDecoration(
                    color: t.mut.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Tap(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  t.name,
                  style: head(FS.body, p.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (t.id == AppState.defaultTheme) ...[
                const Gap(4),
                Pill(
                  'الافتراضي',
                  bg: p.gold,
                  fg: const Color(0xFF17191C),
                  size: 10,
                ),
              ],
            ],
          ),
          const Gap(6),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: t.bg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selected ? p.gold : p.line,
                  width: selected ? 2.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.ch,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(14),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'صباح الخير',
                          style: txt(FS.cap, Colors.white, w: FontWeight.w600),
                        ),
                        const Gap(6),
                        Container(
                          height: 22,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: t.gold, width: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          line(3, t.red),
                          const Gap(6),
                          line(21, t.grn),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    color: t.navBg,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        for (var i = 0; i < 4; i++)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == 0 ? t.gold : t.navMut,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selected)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: AppIcon('check', color: p.goldt, size: 18, weight: 2.4),
            ),
        ],
      ),
    );
  }
}

/// الإجازات الرسمية.
class HolidaysScreen extends StatefulWidget {
  const HolidaysScreen({super.key, this.year});
  final int? year;
  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  late int year = widget.year ?? today().year;

  Future<void> _edit(BuildContext context, [Holiday? h]) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: h?.name ?? '');
    DateTime? date = h?.date;
    await showAppSheet(
      context,
      title: h == null ? 'إضافة إجازة' : 'تعديل إجازة',
      sub: 'يُمد أي ميعاد يوافقها لأول يوم عمل',
      children: (c) => [
        AppField(label: 'اسم الإجازة', controller: name, compact: true),
        StatefulBuilder(
          builder: (c, set) => AppField(
            label: 'التاريخ',
            icon: 'cal',
            dropdown: true,
            compact: true,
            value: date == null ? '' : wdmy(date!),
            placeholder: 'اختر التاريخ',
            onTap: () async {
              final r = await pickDate(
                c,
                initial: date ?? DateTime(year, today().month, today().day),
              );
              if (r != null) set(() => date = r);
            },
          ),
        ),
        Row(
          children: [
            if (h == null || s.can('holidays.edit'))
              Expanded(
                child: PBtn(
                  'حفظ',
                  icon: 'check',
                  onTap: () async {
                    if (name.text.trim().isEmpty || date == null) return;
                    if (h != null) {
                      h
                        ..name = name.text.trim()
                        ..date = date!;
                      await s.saveHoliday(h);
                    } else {
                      await s.saveHoliday(
                        Holiday(
                          id: newId(),
                          date: date!,
                          name: name.text.trim(),
                        ),
                      );
                    }
                    if (c.mounted) popSelf(c);
                  },
                ),
              ),
            if (h != null && s.can('holidays.delete')) ...[
              const Gap(8),
              Expanded(
                child: OBtn(
                  'حذف',
                  color: AppPalette.of(c).red,
                  onTap: () async {
                    await s.deleteHoliday(h);
                    if (c.mounted) popSelf(c);
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// عيد متوقع: يُثبَّت بتاريخه المعلن وعدد أيامه.
  Future<void> _confirmExpected(BuildContext context, ExpectedHoliday e) async {
    final s = context.read<AppState>();
    var first = e.first;
    var days = e.days;
    await showAppSheet(
      context,
      title: e.name,
      sub: '${e.fixed ? 'تاريخها ثابت كل سنة، وقد تُرحَّل الإجازة بقرار' : 'تاريخ متوقع بالحساب الفلكي'}. عدّله حسب الإعلان الرسمي ثم ثبّته، فتُمد به المواعيد',
      children: (c) => [
        StatefulBuilder(
          builder: (c, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(
                label: 'أول يوم',
                icon: 'cal',
                dropdown: true,
                compact: true,
                value: wdmy(first),
                onTap: () async {
                  final r = await pickDate(c, initial: first);
                  if (r != null) set(() => first = r);
                },
              ),
              const Gap(12),
              Seg(
                options: [for (var i = 1; i <= 6; i++) '$i'],
                selected: '$days',
                onChanged: (v) => set(() => days = int.parse(v)),
              ),
              const Gap(6),
              Text('عدد أيام الإجازة', style: txt(FS.cap, AppPalette.of(c).mut)),
            ],
          ),
        ),
        PBtn(
          'تثبيت التاريخ',
          key: const Key('confirm-expected'),
          icon: 'check',
          onTap: () async {
            popSelf(c);
            await s.confirmExpected(e, first, days);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final expected = pendingExpected(s.holidays).where((e) => e.year == year).toList();
    final list = s.holidays.where((h) => h.date.year == year).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final years = {
      ...s.holidays.map((h) => h.date.year),
      for (var i = 0; i < kHolidayYears; i++) today().year + i,
    }.toList()..sort();
    return Scaffold(
      backgroundColor: p.deep,
      body: Column(
        children: [
          DeepHeader(
            title: 'الإجازات الرسمية',
            sub: 'يضيفها المالك أو مدير المكتب',
            right: [if (isDesktop && s.can('holidays.add')) AddWord('إضافة إجازة', key: const Key('add-holiday'), onTap: () => _edit(context))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.chl),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.ch2,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: AppIcon('lock', color: p.gold, size: 18),
                      ),
                      const Gap(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'العطلة الأسبوعية لمصلحة الضرائب',
                              style: txt(FS.cap, p.onch2),
                            ),
                            Text(
                              'الجمعة والسبت',
                              style: txt(FS.sub, p.onch, w: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      Pill('ثابتة', bg: p.ch2, fg: p.onch),
                    ],
                  ),
                ),
                const Gap(12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.chl),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon('info', color: p.gold, size: 18),
                      const Gap(10),
                      Expanded(
                        child: Text(
                          'إذا وافق آخر يوم في أي ميعاد عطلة، يُمد تلقائياً لأول يوم عمل بعده. وإذا وافق آخر يوم أو اليوم السابق له عطلة، يصل تنبيه للمسؤول عن الملف.',
                          style: txt(FS.meta, p.onch, height: 1.7),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                _YearStrip(years: years, selected: year, onPick: (y) => setState(() => year = y)),
                const Gap(12),
                Text('إجازات $year', style: head(FS.sub, p.onch)),
                const Gap(4),
                Text(
                  'تُعدَّل حسب إعلان الحكومة',
                  style: txt(FS.cap, p.onch2),
                ),
                const Gap(8),
                Container(
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.chl),
                  ),
                  child: list.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'لم يُثبَّت تاريخ أي إجازة في هذه السنة بعد',
                            style: txt(FS.body, p.onch2),
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < list.length; i++)
                              InkWell(
                                mouseCursor: WidgetStateMouseCursor.clickable,
                                onTap:
                                    s.canAny([
                                      'holidays.edit',
                                      'holidays.delete',
                                    ])
                                    ? () => _edit(context, list[i])
                                    : null,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 46,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    border: i > 0
                                        ? Border(top: BorderSide(color: p.chl))
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 78,
                                        child: Text(
                                          dm(list[i].date),
                                          style: txt(
                                            FS.body,
                                            p.gold,
                                            w: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          list[i].name,
                                          style: txt(FS.body, p.onch),
                                        ),
                                      ),
                                      Text(
                                        weekday(list[i].date),
                                        style: txt(FS.cap, p.onch2),
                                      ),
                                      if (s.canAny([
                                        'holidays.edit',
                                        'holidays.delete',
                                      ])) ...[
                                        const Gap(6),
                                        AppIcon(
                                          'chev',
                                          color: p.onch2,
                                          size: 16,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
                if (expected.isNotEmpty) ...[
                  const Gap(14),
                  Text('إجازات لم يُثبَّت تاريخها', style: head(FS.sub, p.onch)),
                  const Gap(2),
                  Text(
                    'تنبّه على الميعاد الذي يوافقها ولا تمدّه حتى يُثبَّت تاريخها المعلن${s.can('holidays.add') ? '. اضغط على الإجازة لتثبيتها' : ''}',
                    style: txt(FS.cap, p.onch2, height: 1.6),
                  ),
                  const Gap(8),
                  Container(
                    key: const Key('expected-holidays'),
                    decoration: BoxDecoration(
                      color: p.ch,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.chl),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < expected.length; i++)
                          InkWell(
                            mouseCursor: WidgetStateMouseCursor.clickable,
                            onTap: s.can('holidays.add') ? () => _confirmExpected(context, expected[i]) : null,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(border: i > 0 ? Border(top: BorderSide(color: p.chl)) : null),
                              child: Row(
                                children: [
                                  SizedBox(width: 78, child: Text(dm(expected[i].first), style: txt(FS.body, p.gold, w: FontWeight.w600))),
                                  Expanded(
                                    child: Text(
                                      '${expected[i].name}${expected[i].days > 1 ? ' (${daysCount(expected[i].days)})' : ''}',
                                      style: txt(FS.body, p.onch),
                                    ),
                                  ),
                                  const Gap(6),
                                  Text(weekday(expected[i].first), style: txt(FS.cap, p.onch2)),
                                  const Gap(8),
                                  Pill(expected[i].fixed ? 'لم تُثبَّت' : 'متوقع', bg: p.ch2, fg: expected[i].fixed ? p.onch2 : p.gold),
                                  if (s.can('holidays.add')) ...[const Gap(6), AppIcon('chev', color: p.onch2, size: 16)],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!isDesktop && s.can('holidays.add'))
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: OBtn(
                'إضافة إجازة',
                icon: 'plus',
                height: 48,
                onTap: () => _edit(context),
              ),
            ),
        ],
      ),
    );
  }
}

/// السنوات في سطر واحد يُمرَّر، والمختارة ظاهرة دائماً.
class _YearStrip extends StatefulWidget {
  const _YearStrip({required this.years, required this.selected, required this.onPick});
  final List<int> years;
  final int selected;
  final ValueChanged<int> onPick;
  @override
  State<_YearStrip> createState() => _YearStripState();
}

class _YearStripState extends State<_YearStrip> {
  final _now = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _now.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SingleChildScrollView(
      key: const Key('holiday-years'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final y in widget.years)
            Padding(
              key: y == widget.selected ? _now : null,
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Tap(
                onTap: () => widget.onPick(y),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.ch2,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: y == widget.selected ? p.gold : Colors.transparent, width: 1.3),
                  ),
                  child: Text('$y', style: txt(FS.meta, y == widget.selected ? p.gold : p.onch2, w: y == widget.selected ? FontWeight.w700 : FontWeight.w400)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false});

  /// أول دخول بكلمة مرور مؤقتة: لا رجوع قبل التغيير (يوجد خروج من الحساب فقط).
  final bool forced;
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final old = TextEditingController(),
      nw = TextEditingController(),
      again = TextEditingController();
  String? err;
  bool busy = false;
  bool get match => again.text.isNotEmpty && nw.text == again.text;
  @override
  Widget build(BuildContext context) => widget.forced ? GateTheme(child: Builder(builder: _build)) : _build(context);

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final title = widget.forced ? 'اختر كلمة مرور جديدة' : 'تغيير كلمة المرور';
    final sub = widget.forced ? 'كلمة المرور الحالية مؤقتة، ولا يمكن المتابعة قبل تغييرها' : null;
    final children = <Widget>[
                AppField(
                  label: 'كلمة المرور الحالية',
                  controller: old,
                  icon: 'lock',
                  obscure: true,
                  mic: false,
                ),
                const Gap(12),
                AppField(
                  label: 'كلمة المرور الجديدة',
                  controller: nw,
                  icon: 'lock',
                  obscure: true,
                  mic: false,
                  hint: context.read<AppState>().isOwner ? '8 خانات على الأقل، فيها حروف وأرقام' : '6 خانات على الأقل، وليست سهلة التخمين',
                  onChanged: (_) => setState(() => err = null),
                ),
                const Gap(12),
                AppField(
                  label: 'تأكيد كلمة المرور الجديدة',
                  controller: again,
                  icon: 'lock',
                  obscure: true,
                  mic: false,
                  matchOk: match,
                  onChanged: (_) => setState(() => err = null),
                  hint: again.text.isEmpty
                      ? null
                      : (match ? 'متطابقتان ✓' : 'غير متطابقتين بعد'),
                ),
                if (err != null) ...[
                  const Gap(10),
                  Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600)),
                ],
    ];
    final actions = <Widget>[
              if (widget.forced)
                OBtn(
                  'تسجيل الخروج',
                  icon: 'back',
                  onTap: () => context.read<AppState>().logout(),
                ),
              PBtn(
                busy ? 'لحظة…' : 'حفظ',
                icon: 'check',
                onTap: () async {
                  if (busy) return;
                  if (old.text.isEmpty)
                    return setState(
                      () => err = 'اكتب كلمة المرور الحالية أولاً، للتأكد أنك صاحب الحساب',
                    );
                  if (nw.text.length < 6)
                    return setState(
                      () => err =
                          'كلمة المرور الجديدة 6 أحرف على الأقل، والمكتوب ${nw.text.length}',
                    );
                  if (nw.text != again.text)
                    return setState(
                      () => err = 'كلمتا المرور الجديدة والتأكيد غير متطابقتين، اكتبهما مرة أخرى',
                    );
                  final s = context.read<AppState>();
                  // الكلمة المؤقتة: هذه الشاشة تختفي فور التغيير، والسؤال عن الأجهزة في الرئيسية.
                  if (widget.forced) s.askDevices = true;
                  setState(() => busy = true);
                  final e = await s.changePassword(old.text, nw.text);
                  if (e != null) {
                    s.askDevices = false;
                    if (mounted) setState(() {
                      busy = false;
                      err = e;
                    });
                    return;
                  }
                  if (widget.forced || !context.mounted) return;
                  await askOtherDevices(context); // 1.64
                  if (context.mounted) popSelf(context);
                },
              ),
    ];
    if (isDesktop && widget.forced) return GateForm(title: title, sub: sub, actions: actions, children: children);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: title, showBack: !widget.forced, sub: sub),
          Expanded(child: ListView(padding: const EdgeInsets.all(16), children: children)),
          BottomActions(children: actions),
        ],
      ),
    );
  }
}

/// النسخ الاحتياطي: تلقائي يومياً 11 مساءً + يدوي، آخر 15 نسخة (المالك ومدير المكتب).
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<BackupInfo> list = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await context.read<AppState>().listBackups();
    if (mounted) setState(() => list = l);
  }

  Future<void> _restore(File f) async {
    final s = context.read<AppState>();
    final imp = await s.backupImpact(f);
    if (!mounted) return;
    if (imp == null) {
      toast(context, 'الملف ليس نسخة احتياطية لتطبيق السايح');
      return;
    }
    // 1.36 (قراره): تنبيه بالآثار، ثم البصمة أو كلمة المرور.
    if (!await confirm(
      context,
      'استرجاع النسخة؟',
      [
        'بيانات المكتب كلها ترجع كما كانت${imp.at != null ? ' يوم ${wdmy(imp.at!)} الساعة ${hm(imp.at!)}' : ''}.',
        if (imp.removed > 0)
          'يُحذف ${opsCount(imp.removed)} أُضيفت بعد النسخة (عملاء وملفات ونماذج ومهام وغيرها)، ويرجع ${opsCount(imp.replaced)} لحالتها وقت النسخة.',
        'الأعضاء وكلمات مرورهم لا يتغيرون.',
        'قبل الاسترجاع تُعمل نسخة احتياطية من الحالية، فيمكن الرجوع إليها.',
      ].join('\n\n'),
      yes: 'استرجاع',
      danger: true,
      who: kWhoAll,
      undo: 'نعم: باسترجاع النسخة التي تُعمل قبله',
    ))
      return;
    if (!mounted || !await verifyIdentity(context, reason: 'استرجاع نسخة احتياطية')) return;
    if (!mounted) return;
    final e = await context.read<AppState>().restoreBackup(f);
    if (mounted)
      e == null
          ? doneToast('تم استرجاع النسخة', context: context)
          : toast(context, e);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(
            title: 'النسخ الاحتياطي',
            sub: 'تلقائي كل يوم 11 مساءً · آخر 15 نسخة',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                NoteBox(
                  icon: 'info',
                  bg: p.golds,
                  fg: p.goldt,
                  text:
                      'نسخة تلقائية كل يوم الساعة 11 مساءً، ولو كان التطبيق مقفولاً وقتها تُعمل عند أول فتح بعده. يُحتفظ بآخر 15 نسخة، والأقدم تُحذف تلقائياً. القادمة ${wdm(AppState.nextBackupSlot(DateTime.now()))} 11 مساءً. ${s.repo.isRemote ? 'البيانات نفسها محفوظة على حساب المكتب، والنسخ على هذا الهاتف.' : 'تُحفظ على هذا الجهاز، فاحفظ نسخة خارجه بزر «مشاركة».'}',
                ),
                const OwnerHint(
                  'النسخ محفوظة على هذا الهاتف، وتضيع بحذف التطبيق أو مسح بياناته. يُستحسن حفظ نسخة أسبوعياً خارجه، كدرايف المكتب. وهي تضم كل بيانات المكتب، فاحتفظ بها لنفسك.',
                  managers: true,
                ),
                const Gap(12),
                if (list.isEmpty)
                  const EmptyState(text: 'لا توجد نسخ بعد', icon: 'backup'),
                for (final b in list) ...[
                  AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.ch,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: AppIcon('backup', color: p.gold, size: 19),
                        ),
                        const Gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${wdmy(b.at)} · ${hm(b.at)}',
                                style: txt(FS.body, p.ink, w: FontWeight.w600),
                              ),
                              Text(
                                b.file.path.contains('_auto')
                                    ? 'تلقائية'
                                    : 'يدوية',
                                style: txt(FS.cap, p.mut),
                              ),
                            ],
                          ),
                        ),
                        IBtn(
                          icon: 'export',
                          label: 'مشاركة النسخة',
                          onTap: () async {
                            final res = await SharePlus.instance.share(
                              ShareParams(files: [XFile(b.file.path)]),
                            );
                            if (res.status == ShareResultStatus.success)
                              doneToast('تم إرسال النسخة');
                          },
                        ),
                        const Gap(6),
                        IBtn(
                          icon: 'refresh',
                          label: 'استرجاع',
                          onTap: () => _restore(b.file),
                        ),
                      ],
                    ),
                  ),
                  const Gap(8),
                ],
                const Gap(4),
                OBtn(
                  'استرجاع من ملف',
                  icon: 'download',
                  onTap: () async {
                    try {
                      final r = await FilePicker.pickFiles(type: FileType.any);
                      if (r.isEmpty) return;
                      final tmp = File(
                        '${Directory.systemTemp.path}/restore_${DateTime.now().millisecondsSinceEpoch}.json',
                      );
                      await tmp.writeAsBytes(await r.first.xFile.readAsBytes());
                      await _restore(tmp);
                    } catch (_) {
                      if (context.mounted) toast(context, 'تعذّر فتح الملف');
                    }
                  },
                ),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                busy ? 'جارٍ النسخ…' : 'نسخ احتياطي الآن',
                icon: 'backup',
                onTap: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        await s.backupNow();
                        await _load();
                        if (mounted) setState(() => busy = false);
                        if (context.mounted)
                          doneToast('تم النسخ الاحتياطي', context: context);
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// التقارير (المالك ومدير المكتب).
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('reports.view')) return const NoAccessScreen(title: 'التقارير');
    final t = today();
    final items = <(String, String, String, Report Function())>[
      (
        'doc',
        'التزامات الإقرارات',
        'إقرارات الشهر والمتأخرة لكل العملاء',
        () => obligationsReport(s, [
          ...s.lateReturns,
          ...s.returnsThisMonth,
        ], monthYear(t)),
      ),
      (
        'cal',
        'المواعيد والنماذج',
        'كل النماذج والقرارات المفتوحة بأقرب ميعاد',
        () => formsReport(s, s.openForms),
      ),
      (
        'assign',
        'المهام المسندة',
        'حالة كل المهام ومن ينفذها',
        () => tasksReport(s, s.assignedTasks),
      ),
      (
        'users',
        'سجل العملاء',
        'كل العملاء وملفاتهم',
        () => clientsReport(s, s.clients, 'الكل'),
      ),
      (
        'folder',
        'الملفات',
        'كل الملفات الضريبية والقانونية',
        () => filesReport(s, s.visibleFiles),
      ),
      (
        'chart',
        'ملخص المكتب',
        'أرقام سريعة عن الملفات والمواعيد والمهام',
        () => summaryReport(s),
      ),
    ];
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(title: 'التقارير', sub: 'تصدير Excel أو PDF'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final i in items) ...[
                  OptRow(
                    icon: i.$1,
                    title: i.$2,
                    sub: i.$3,
                    tint: p.ch,
                    iconColor: p.gold,
                    onTap: () => showExportSheet(context, i.$4()),
                  ),
                  const Gap(8),
                ],
                if (s.isOwner) ...[
                  const Gap(6),
                  OptRow(
                    icon: 'list',
                    title: 'سجل النظام',
                    sub: 'كل العمليات ومن قام بها (للمالك فقط)',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SystemLogScreen(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الإعدادات (للمالك فقط).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(title: 'الإعدادات', sub: 'للمالك فقط'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SectionTitle('الوظائف', size: FS.sub),
                const Gap(6),
                AppCard(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final j in s.jobs) Pill(j),
                      Tap(
                        onTap: () async {
                          final n = await askText(
                            context,
                            title: 'وظيفة جديدة',
                            label: 'اسم الوظيفة',
                          );
                          if (n != null) await s.addJob(n);
                        },
                        child: Pill('+ إضافة', bg: p.golds, fg: p.goldt),
                      ),
                    ],
                  ),
                ),
                const Gap(14),
                const SectionTitle('الصلاحيات', size: FS.sub),
                const Gap(6),
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final l in const [
                        'المالك: كل الصلاحيات، والإعدادات وسجل النظام.',
                        'مدير المكتب: كل الصلاحيات ما عدا الإعدادات وسجل النظام، ويرى كل الملفات السرية.',
                        'باقي الأعضاء: ما يحدده المالك أو المدير في «الصلاحيات ولوحة التحكم».',
                        'الملف السري يظهر للمالك ومدير المكتب ومن تختاره فقط.',
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '• $l',
                            style: txt(FS.body, p.ink, height: 1.6),
                          ),
                        ),
                    ],
                  ),
                ),
                for (final h in const [
                  'الخادم يفرض الصلاحيات: ما ليس للعضو «عرض» فيه لا يصل لهاتفه، وسحب الصلاحية يمسحه من هاتفه.',
                  'كلمة مرور كل عضو تبقى على هاتفه هو فقط، فدخول عضو آخر على نفس الهاتف يحتاج إنترنت.',
                  'سجل النظام لك وحدك، ويسجل كل إضافة وتعديل وحذف ومن قام به.',
                  'لا تحذف مشروع Apps Script على حساب المكتب ولا تعمل نسخة بديلة منه: فيه سر تشفير «حسابات المنظومات»، وضياعه يعني ضياع كل كلمات المرور المحفوظة.',
                  'قبل كل حذف أو تعديل كبير يظهر تنبيه بما سيحدث ومن يتأثر وهل يمكن التراجع، فاقرأه قبل التأكيد.',
                ])
                  OwnerHint(h),
                const Gap(14),
                OptRow(
                  icon: 'list',
                  title: 'سجل النظام',
                  sub: '${opsCount(s.logEntries.length)} مسجلة',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SystemLogScreen()),
                  ),
                ),
                const Gap(8),
                OptRow(
                  icon: 'backup',
                  title: 'النسخ الاحتياطي',
                  sub: 'تلقائي يومياً 11 مساءً + يدوي',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BackupScreen()),
                  ),
                ),
                const Gap(10),
                OptRow(
                  icon: 'mail',
                  title: 'عنوان مرسل المنظومة',
                  sub: s.mailSender.isEmpty
                      ? 'لم يُحدَّد بعد · لبريد الضرائب'
                      : s.mailSender,
                  onTap: () => showMailSettings(context),
                ),
                const Gap(14),
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'الخادم',
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                      const Gap(4),
                      ValueListenableBuilder(
                        valueListenable: s.syncTick,
                        builder: (context, _, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              s.repo.isRemote
                                  ? 'مربوط بحساب المكتب على جوجل. ${s.repo.syncSummary}'
                                  : 'غير مربوط: البيانات على هذا الجهاز فقط.',
                              style: txt(FS.meta, p.mut, height: 1.6),
                            ),
                            if (s.repo.isRemote) ...[
                              const Gap(8),
                              OBtn(
                                s.repo.syncing ? 'جارٍ المزامنة…' : 'مزامنة الآن',
                                icon: 'refresh',
                                onTap: () async {
                                  await s.repo.sync();
                                  if (!context.mounted) return;
                                  doneToast(
                                    s.repo.syncSummary,
                                    context: context,
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(14),
                const FreshStartCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SystemLogScreen extends StatelessWidget {
  const SystemLogScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = s.logEntries.toList()..sort((a, b) => b.at.compareTo(a.at));
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'سجل النظام',
            sub: opsCount(list.length),
            right: [
              HBtn(
                icon: 'export',
                label: 'تصدير السجل',
                onTap: () => showExportSheet(context, logReport(s, list)),
              ),
            ],
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) return _LogHead(empty: list.isEmpty);
                final e = list[i - 1];
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: i == 1
                        ? null
                        : Border(top: BorderSide(color: p.line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Avatar(
                        text: s.member(e.userId)?.initial ?? '؟',
                        size: 30,
                      ),
                      const Gap(10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.action, style: txt(FS.body, p.ink)),
                            Text(
                              '${s.member(e.userId)?.name ?? ''} · ${dm(e.at)} ${hm(e.at)}',
                              style: txt(FS.cap, p.mut),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 1.43 (قراره 2026-12-26): أعلى سجل النظام: «سجل الحذف» (لا يُحذف)، ومدة الاحتفاظ، وحذف السجل كله.
class _LogHead extends StatelessWidget {
  const _LogHead({required this.empty});
  final bool empty;

  String _when(DateTime t) => '${wdm(t)} ${hm(t)}';

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final lp = s.logPurge;
    Widget line(String k, String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: txt(FS.meta, p.mut, w: FontWeight.w600)),
          ),
          Expanded(
            child: Text(
              value,
              key: Key(k),
              style: txt(FS.meta, p.ink, height: 1.5),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          key: const Key('log-purge'),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('سجل الحذف', style: txt(FS.data, p.ink, w: FontWeight.w600)),
              line(
                'log-purge-manual',
                'آخر حذف يدوي',
                lp.manualAt == null
                    ? 'لم يُحذف السجل يدوياً حتى الآن'
                    : '${_when(lp.manualAt!)} · ${s.member(lp.manualBy)?.name ?? 'المالك'} · ${opsCount(lp.manualCount)}',
              ),
              line(
                'log-purge-auto',
                'آخر حذف تلقائي',
                lp.autoAt == null
                    ? 'لم يُحذف شيء تلقائياً حتى الآن'
                    : '${_when(lp.autoAt!)} · ${opsCount(lp.autoCount)} أقدم من مدة الاحتفاظ',
              ),
              const Gap(6),
              Text(
                'هذان السطران لا يُحذفان مع السجل.',
                style: txt(FS.cap, p.mut),
              ),
            ],
          ),
        ),
        const Gap(10),
        AppCard(
          key: const Key('log-keep'),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'مدة الاحتفاظ بالسجل',
                style: txt(FS.data, p.ink, w: FontWeight.w600),
              ),
              const Gap(8),
              Seg(
                key: const Key('log-keep-seg'),
                options: [for (final d in kLogKeepOptions) daysText(d)],
                selected: daysText(s.logKeepDays),
                onChanged: (v) => s.setLogKeepDays(
                  kLogKeepOptions.firstWhere((d) => daysText(d) == v),
                ),
              ),
              const Gap(8),
              Text(
                'يُحذف تلقائياً ما مضى عليه أكثر من ${daysText(s.logKeepDays)}، من الخادم ومن هاتفك.',
                style: txt(FS.cap, p.mut, height: 1.6),
              ),
              if (!empty) ...[
                const Gap(10),
                OBtn(
                  'حذف سجل النظام بالكامل',
                  key: const Key('log-clear'),
                  icon: 'trash',
                  color: p.red,
                  onTap: () => clearLogFlow(context),
                ),
              ],
            ],
          ),
        ),
        const Gap(12),
        if (empty)
          const Padding(
            padding: EdgeInsets.only(top: 20),
            child: EmptyState(text: 'لا توجد عمليات مسجلة', icon: 'list'),
          ),
      ],
    );
  }
}

/// 1.43: حذف سجل النظام كله بعد تنبيه بالأثر ثم البصمة أو كلمة المرور (المالك وحده).
Future<void> clearLogFlow(BuildContext context) async {
  final s = context.read<AppState>();
  if (!s.isOwner) return;
  final n = s.logEntries.length;
  if (!await confirm(
    context,
    'حذف سجل النظام بالكامل؟',
    'تُحذف كل العمليات المسجلة (${opsCount(n)}) من الخادم ومن هذا الهاتف، ويبقى في «سجل الحذف» وقت الحذف واسم من قام به وعدد ما حُذف.',
    yes: 'متابعة',
    danger: true,
    who: 'سجل النظام، وهو عند المالك وحده',
    undo: 'لا يمكن التراجع، فصدّر السجل PDF قبل الحذف لو احتجته',
  ))
    return;
  if (!context.mounted ||
      !await verifyIdentity(
        context,
        reason: 'حذف سجل النظام',
        note: 'يحذف كل العمليات المسجلة من الخادم ومن هذا الهاتف',
      ))
    return;
  final err = await s.clearSystemLog();
  if (!context.mounted) return;
  err == null
      ? doneToast('تم حذف سجل النظام', context: context)
      : toast(context, err);
}


/// 1.36: «بداية جديدة للمكتب» للمالك، 90 يوماً من التسليم (حتى 26 مارس 2027)، ثم تُقفل.
/// تمسح بيانات العملاء والملفات وما يتبعها من الخادم ومن كل الهواتف، وتُبقي الأعضاء والمكتبة والأدلة
/// وقوالب الطلبات والعطلات والإعدادات، ورقم الملف يرجع إلى 0001. قبلها نسخة احتياطية والبصمة أو كلمة المرور.
class FreshStartCard extends StatelessWidget {
  const FreshStartCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.isOwner) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    final until = DateTime(2027, 3, 26);
    final open = s.canFreshStart;
    return AppCard(
      key: const Key('fresh-start'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('بداية جديدة للمكتب', style: txt(FS.data, p.ink, w: FontWeight.w600)),
          const Gap(4),
          Text(
            open
                ? 'يمسح كل العملاء والملفات وما فيها والطلبات والمهام، لبدء العمل الفعلي بعد التجربة. متاح حتى ${wdmy(until)}.'
                : 'انتهت مدته يوم ${wdmy(until)}، ولم يعد متاحاً.',
            style: txt(FS.meta, p.mut, height: 1.6),
          ),
          const OwnerHint('يُمسح: العملاء، والملفات بنماذجها وقراراتها وأحكامها ومستنداتها، والطلبات، والمهام، والإقرارات، والحجز والتحصيل، وحسابات منظومات الممولين، وسجل التواصل، والإشعارات، وسجل النظام، والسلة. ورقم الملف يرجع إلى 0001.'),
          const OwnerHint('يبقى: الأعضاء وصلاحياتهم، والمكتبة، ودليل المأموريات ودليل مصلحة الضرائب، وقوالب الطلبات، والإجازات، والإعدادات. ويمكن حذف أي عضو من شاشة الأعضاء.'),
          const OwnerHint('حدّث كل هواتف المكتب للنسخة الجديدة قبل الضغط، فالهاتف بنسخة أقدم يبقى عليه القديم حتى يُحدَّث.'),
          if (open) ...[
            const Gap(10),
            OBtn(
              'بداية جديدة للمكتب',
              key: const Key('fresh-start-btn'),
              icon: 'trash',
              color: p.red,
              onTap: () => freshStartFlow(context),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> freshStartFlow(BuildContext context) async {
  final s = context.read<AppState>();
  final imp = s.freshStartImpact();
  final what = imp.isEmpty
      ? 'لا توجد بيانات عملاء أو ملفات لمسحها.'
      : imp.map((x) => '• ${x.$1}: ${x.$2}').join('\n');
  if (!await confirm(
    context,
    'بداية جديدة للمكتب؟',
    'يُمسح من الخادم ومن كل الهواتف:\n$what\n\nورقم الملف يرجع إلى 0001. الأعضاء والمكتبة والأدلة وقوالب الطلبات والإجازات والإعدادات تبقى. تُعمل نسخة احتياطية على هذا الهاتف قبل المسح.',
    yes: 'متابعة',
    danger: true,
    who: 'كل أعضاء المكتب على كل الهواتف، فوراً مع المزامنة التالية',
    undo: 'فقط باسترجاع النسخة الاحتياطية التي تُعمل قبل المسح، من هذا الهاتف',
  ))
    return;
  if (!context.mounted) return;
  if (!await confirm(
    context,
    'تأكيد أخير',
    'هل أنت متأكد؟ هذا الإجراء يمسح العملاء والملفات وكل ما فيها والطلبات والمهام عند كل الأعضاء. الأعضاء والمكتبة والأدلة والإعدادات تبقى.',
    yes: 'امسح وابدأ من جديد',
    danger: true,
  ))
    return;
  if (!context.mounted || !await verifyIdentity(context, reason: 'بداية جديدة للمكتب', destructive: true, note: 'يمسح بيانات العملاء والملفات عند كل الأعضاء')) return;
  final err = await s.freshStart();
  if (!context.mounted) return;
  err == null
      ? doneToast('تمت البداية الجديدة للمكتب، والنسخة الاحتياطية محفوظة', context: context)
      : toast(context, err);
}
