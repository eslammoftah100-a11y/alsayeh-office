// 1.60: الإجازات لعشر سنوات، ومطابقة التواريخ المحسوبة للجداول المنشورة، وشريط التحديث في شاشة الدخول.
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/holidays_expected.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/logic/dates.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;
import 'v159_ui_test.dart' show size, wait;
import 'frame_seam_test.dart' show grab;

String d(DateTime x) => '${x.year}-${'${x.month}'.padLeft(2, '0')}-${'${x.day}'.padLeft(2, '0')}';
Holiday h(String name, DateTime at) => Holiday(id: name, date: at, name: name);

void main() {
  setUpAll(loadFonts);

  test('1.60: عيد القيامة القبطي وشم النسيم يطابقان المنشور', () {
    // wikipedia «List of dates for Easter»، وcopticchurch.net (2027)، وtruecalendar.com (2031 و2034).
    const pub = {2026: '04-12', 2027: '05-02', 2028: '04-16', 2029: '04-08', 2030: '04-28', 2031: '04-13', 2032: '05-02', 2033: '04-24', 2034: '04-09', 2035: '04-29', 2036: '04-20', 2037: '04-05'};
    pub.forEach((y, v) => expect(d(copticEaster(y)), '$y-$v'));
    for (var y = 2027; y < 2099; y++) {
      expect(copticEaster(y).weekday, DateTime.sunday);
      expect(expectedIn(y).singleWhere((e) => e.name == 'شم النسيم').first.weekday, DateTime.monday);
    }
  });

  test('1.60: الأعياد الهجرية 2027 إلى 2036 تطابق جداول أم القرى المنشورة، و2027 كما كانت', () {
    List<String> of(String k) => [for (var y = 2027; y < 2037; y++) for (final e in expectedIn(y)) if (e.keys.contains(k)) d(e.first)];
    expect(of('الفطر'), ['2027-03-09', '2028-02-26', '2029-02-14', '2030-02-04', '2031-01-24', '2032-01-14', '2033-01-02', '2033-12-23', '2034-12-12', '2035-12-01', '2036-11-19']);
    // وقفة عرفات: اليوم السابق لعيد الأضحى المنشور.
    expect(of('الأضحى'), ['2027-05-15', '2028-05-04', '2029-04-23', '2030-04-12', '2031-04-01', '2032-03-21', '2033-03-10', '2034-02-28', '2035-02-17', '2036-02-06']);
    expect(of('الهجرية'), ['2027-06-06', '2028-05-25', '2029-05-14', '2030-05-03', '2031-04-23', '2032-04-11', '2033-04-01', '2034-03-21', '2035-03-11', '2036-02-28']);
    expect(of('المولد'), ['2027-08-14', '2028-08-03', '2029-07-24', '2030-07-13', '2031-07-02', '2032-06-20', '2033-06-09', '2034-05-30', '2035-05-20', '2036-05-08']);
    expect([for (final e in expectedIn(2027)) if (!e.fixed) (e.name, d(e.first), e.days, '${e.id}-0')], [
      ('عيد الفطر', '2027-03-09', 3, 'exp-2027-0-0'),
      ('شم النسيم', '2027-05-03', 1, 'exp-2027-1-0'),
      ('وقفة عرفات وعيد الأضحى', '2027-05-15', 4, 'exp-2027-2-0'),
      ('رأس السنة الهجرية', '2027-06-06', 1, 'exp-2027-3-0'),
      ('المولد النبوي', '2027-08-14', 1, 'exp-2027-4-0'),
    ]);
    // الجداول تكفي كل سنة قادمة حتى 2075: كل الأعياد موجودة وبلا معرّف مكرر.
    for (var y = 2027; y <= 2075; y++) {
      for (final k in ['الفطر', 'الأضحى', 'الهجرية', 'المولد']) {
        expect(expectedIn(y).any((e) => e.keys.contains(k)), isTrue, reason: '$k $y');
      }
      expect(expectedIn(y).map((e) => e.id).toSet().length, expectedIn(y).length);
    }
  });

  test('1.60: المسجل في المكتب يبقى كما هو ولا يتكرر، وغير المثبت ينبّه ولا يمد', () {
    final saved = [
      h('عيد الميلاد المجيد', DateTime(2027, 1, 7)), h('عيد الشرطة وثورة 25 يناير', DateTime(2027, 1, 25)), h('عيد تحرير سيناء', DateTime(2027, 4, 25)),
      h('عيد العمال', DateTime(2027, 4, 29)), // رُحّلت
      h('ذكرى ثورة ٣٠ يونيو', DateTime(2027, 6, 30)), h('عيد ثورة 23 يوليو', DateTime(2027, 7, 23)), h('عيد القوات المسلحة', DateTime(2027, 10, 6)),
    ];
    final left = pendingExpected(saved, from: 2027);
    expect(left.where((e) => e.year == 2027 && e.fixed), isEmpty);
    expect(left.where((e) => e.year == 2027).length, 5);
    expect(left.map((e) => e.year).toSet(), {for (var y = 2027; y < 2037; y++) y});
    expect(left.where((e) => e.year == 2028 && e.fixed).length, 7);
    expect(left.where((e) => e.year == 2033 && e.keys.contains('الفطر')).length, 2);
    // تثبيت الفطر الأول في 2033 لا يخفي الثاني.
    expect(pendingExpected([h('عيد الفطر', DateTime(2033, 1, 3))], from: 2033, years: 1).where((e) => e.keys.contains('الفطر')).length, 1);

    final cal = HolidayCalendar(saved.map((x) => x.date), expected: left.expand((e) => e.dates));
    // المسجل يمد كما كان: 25 يناير 2027 إثنين.
    final a = cal.adjust(DateTime(2027, 1, 25));
    expect((d(a.effective), a.expected), ('2027-01-26', false));
    // نفس اليوم في 2028 (ثلاثاء) لم يُثبَّت: تنبيه بلا مد.
    final b = cal.adjust(DateTime(2028, 1, 25));
    expect((d(b.effective), b.alert, b.expected, b.extended), ('2028-01-25', true, true, false));
    final c = HolidayCalendar([DateTime(2028, 1, 25)]).adjust(DateTime(2028, 1, 25));
    expect(d(c.effective), '2028-01-26');
  });

  for (final desk in [false, true]) {
    final k = desk ? 'desk' : 'mob';
    testWidgets('1.60 $k: شاشة الإجازات: 10 سنوات، والتثبيت يحفظ ويمد، والتذكير قبلها', (t) async {
      await size(t, desk);
      await u.boot(t, 'navy_day');
      final y = today().year;
      // التذكير لمن يسجل الإجازات، مرة واحدة.
      final soon = ExpectedHoliday(const ['تجربة'], 'إجازة تجربة', addDays(today(), 6), 1, id: 'exp-$y-t');
      expectedIn(y).add(soon);
      addTearDown(() => expectedIn(y).remove(soon));
      await t.runAsync(() async {
        await u.s.prefs.remove('alerts-${u.s.me!.id}');
        await u.s.generateDailyAlerts();
        await u.s.prefs.remove('alerts-${u.s.me!.id}');
        await u.s.generateDailyAlerts();
      });
      if (addDays(today(), 6).year == y) expect(u.s.notices.where((x) => x.ref == 'hday:exp-$y-t:7').length, 1);
      // بيانات المكتب كما هي: الثابتة لهذه السنة مسجلة وحدها.
      u.s.holidays.removeWhere((x) => x.date.year != y);
      await t.pumpWidget(u.host(const HolidaysScreen(), 1));
      await wait(t, 2);
      for (var i = 0; i < 10; i++) {
        expect(find.text('${y + i}'), findsOneWidget);
      }
      await grab(t, 'holidays_${k}_1');
      await t.ensureVisible(find.text('${y + 1}'));
      await t.tap(find.text('${y + 1}'));
      await wait(t, 2);
      await grab(t, 'holidays_${k}_2');
      final n = u.s.holidays.length;
      final e = expectedIn(y + 1).first;
      await t.ensureVisible(find.text(e.name));
      await t.tap(find.text(e.name));
      await wait(t, 2);
      await grab(t, 'holidays_${k}_3');
      await t.tap(find.text('تثبيت التاريخ').last);
      await wait(t, 3);
      expect(u.s.holidays.length, n + 1);
      expect(u.s.holidays.last.id, '${e.id}-0');
      expect(u.s.calendar.adjust(e.first).expected, isFalse);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await wait(t, 10);
    });

    testWidgets('1.60 $k: شريط التحديث في شاشة الدخول يظهر فقط مع إصدار أحدث', (t) async {
      await size(t, desk);
      await u.boot(t, 'navy_day');
      await t.pumpWidget(u.host(const LoginScreen(), 1));
      await wait(t);
      expect(find.textContaining('تحديث'), findsNothing);
      await grab(t, 'login_${k}_none');
      UpdateController.I.debugSetAvailable(UpdateInfo(version: '1.61.0', build: 61, url: 'https://example.com/x', notes: const ['بند']));
      addTearDown(() {
        UpdateController.I.debugSetAvailable(null);
        UpdateController.I.debugSet(UpdStage.idle);
      });
      await wait(t, 2);
      expect(find.text('يوجد تحديث جديد · الإصدار 1.61'), findsOneWidget);
      await grab(t, 'login_${k}_update');
      await t.tap(find.byKey(const Key('login-update')));
      await wait(t, 3);
      expect(find.text('يوجد تحديث جديد'), findsWidgets);
      expect(find.text('الإصدار 1.61.0'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  test('1.60: «ما الجديد»: بنود الكمبيوتر لا تظهر على الموبايل', () {
    final n = kReleases.firstWhere((r) => r.version == '1.60');
    expect(n.build, 60);
    debugDesktop = false;
    expect(n.shown, hasLength(3));
    expect(n.shown.join(), isNot(contains('Tab')));
    debugDesktop = true;
    expect(n.shown, hasLength(11));
    debugDesktop = null;
  });
}
