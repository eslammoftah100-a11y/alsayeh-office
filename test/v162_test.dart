// 1.62: مكان واحد لشارة قانون 6، وشاشات ما قبل الدخول على الكمبيوتر، والمظهر الكحلي الافتراضي، وتنسيق التقارير.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/main.dart' show SplashScreen;
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/forms_screen.dart';
import 'package:alsayeh_office/screens/home_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/mail_screen.dart';
import 'package:alsayeh_office/screens/recovery_screens.dart';
import 'package:alsayeh_office/screens/request_screens.dart';
import 'package:alsayeh_office/screens/returns_screen.dart';
import 'package:alsayeh_office/screens/search_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/setup_screen.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
import 'package:alsayeh_office/screens/v121_screens.dart';
import 'package:alsayeh_office/screens/welcome_screen.dart';
import 'package:alsayeh_office/services/export_service.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/widgets/desktop.dart';
import 'package:alsayeh_office/widgets/gate.dart';
import 'package:alsayeh_office/widgets/keyboard_nav.dart';
import 'package:alsayeh_office/widgets/law6_badge.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:archive/archive.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;

const shots = bool.fromEnvironment('SHOTS162');

Future<void> save(WidgetTester t, String name) async {
  if (!shots) return;
  await t.runAsync(() async {
    for (final e in t.allElements.toList()) {
      if (e.widget is Image) await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
    }
  });
  debugDisableShadows = false;
  for (final o in t.allRenderObjects) {
    o.markNeedsPaint();
  }
  await t.pump(const Duration(milliseconds: 100));
  final view = t.binding.renderViews.first;
  await t.runAsync(() async {
    final img = await (view.debugLayer! as OffsetLayer).toImage(Offset.zero & view.configuration.toPhysicalSize(view.size));
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File('build/screens/v162/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png.buffer.asUint8List());
    img.dispose();
  });
  debugDisableShadows = true;
}

void view(WidgetTester t, {required bool desk, required Size size, double dpr = 1}) {
  debugDesktop = desk;
  t.view.physicalSize = size * dpr;
  t.view.devicePixelRatio = dpr;
  addTearDown(() {
    debugDesktop = null;
    customTitleBar.value = false;
    t.view.reset();
  });
}

Future<void> settle(WidgetTester t, [int n = 5]) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 300));
  }
}

Future<void> show(WidgetTester t, Widget w, [double scale = 1]) async {
  await t.pumpWidget(u.host(KeyedSubtree(key: UniqueKey(), child: w), scale));
  await settle(t);
}

/// بيانات توضيحية: ملفات على قانون 6 (مقبول ومقدَّم) بأسماء قصيرة وطويلة، وما يخصها من مهام ومديونيات.
Future<void> data(WidgetTester t, {String theme = 'charcoal_day'}) async {
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true, 'themeId': theme, 'sessionUserId': 'm1', 'lastBackupAt': DateTime.now().toIso8601String(), 'lastSeenBuild-m1': 99});
    u.s = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('v162')), demoMode: true);
    await u.s.init();
    final tax = u.s.files.where((f) => f.isTax && !f.closed).toList();
    const names = ['مؤسسة الندى للتوريدات', 'شركة الفجر للمقاولات العمومية والتوريدات الهندسية', 'شركة السلام للأغذية', 'مصنع الأمل للبلاستيك'];
    for (final (i, f) in tax.indexed) {
      if (i < names.length) f.title = names[i];
      if (i < 4) {
        f.law6 = true;
        f.law6Status = i == 2 ? ReqStatus.submitted : ReqStatus.accepted;
      }
    }
    for (final (i, k) in u.s.tasks.indexed) {
      k.fileId = tax[i % tax.length].id;
      if (i.isOdd) k.assigneeId = 'm1';
    }
    for (final (i, f) in tax.take(3).indexed) {
      u.s.debts.add(DebtCase.fromMap({...DebtCase(id: 'd$i', fileId: f.id).toMap(), 'amount': '${i + 1}25000', 'taxType': 'قيمة مضافة', 'period': '2020/2023'}));
    }
  });
}

/// الشارات الظاهرة في القوائم.
List<(Rect, Rect, String)> badges(WidgetTester t) {
  final out = <(Rect, Rect, String)>[];
  for (final e in find.byType(Law6Badge).evaluate()) {
    final text = find.descendant(of: find.byWidget(e.widget), matching: find.byType(Text));
    if (text.evaluate().isEmpty) continue;
    final card = find.ancestor(of: find.byWidget(e.widget), matching: find.byType(AppCard));
    if (card.evaluate().isEmpty) continue;
    out.add((t.getRect(find.byWidget(e.widget)), t.getRect(card.first), (text.evaluate().first.widget as Text).data!));
  }
  return out;
}

void main() {
  setUpAll(loadFonts);

  final lists = <String, Widget Function()>{
    'files': () => const FilesScreen(),
    'forms': () => const FormsScreen(),
    'obligations': () => const ObligationsScreen(),
    'assigned': () => const AssignedTasksScreen(),
    'mytasks': () => const MyTasksScreen(),
    'search': () => const SearchScreen(initialQuery: 'شركة'),
    'debts': () => const DebtsScreen(),
  };

  for (final (w, k) in [(393.0, 1.0), (360.0, 1.0), (360.0, 1.24)]) {
    testWidgets('1.62: الموبايل $w×$k: الشارة أقصى يسار سطر الاسم، مرة واحدة، والكروت بارتفاع واحد', (t) async {
      view(t, desk: false, size: Size(w, 1400), dpr: shots ? 2 : 1);
      await data(t);
      var seen = 0;
      for (final e in {...lists, 'home': () => const HomeScreen()}.entries) {
        await show(t, e.value(), k);
        expect(t.takeException(), isNull, reason: e.key);
        final b = badges(t);
        seen += b.length;
        final perCard = <Rect, int>{};
        for (final (r, card, _) in b) {
          if (e.key != 'home') perCard[card] = (perCard[card] ?? 0) + 1;
          // أقصى اليسار: المسافة من حافة الكارت صغيرة (زر أو سهم أو حالة بجوارها على الأكثر).
          expect(r.left - card.left, lessThan(e.key == 'assigned' || e.key == 'home' ? 130 : 38), reason: e.key);
          // على سطر فيه كلام إلى يمينها، لا سطر وحدها.
          final beside = find.descendant(of: find.byType(AppCard), matching: find.byType(Text)).evaluate().where((x) {
            final box = t.getRect(find.byWidget(x.widget).first);
            return box.left >= r.right - 1 && box.center.dy > r.top - 3 && box.center.dy < r.bottom + 3;
          });
          expect(beside, isNotEmpty, reason: '${e.key}: $r');
        }
        expect(perCard.values.where((n) => n > 1), isEmpty, reason: e.key);
        if (e.key == 'files' && w == 393) {
          final cards = find.byType(AppCard).evaluate().map((x) => (x.renderObject! as RenderBox).size.height).toSet();
          expect(cards.reduce((a, b) => a > b ? a : b) - cards.reduce((a, b) => a < b ? a : b), lessThan(0.6), reason: '${e.key} $cards');
        }
        if (w == 393) await save(t, 'mobile_${e.key}');
      }
      expect(seen, greaterThan(14));
    });
  }

  testWidgets('1.62: «تم التقديم» تحت الشارة يعمل من حافة الكارت أيضاً', (t) async {
    view(t, desk: false, size: const Size(393, 1400));
    await data(t);
    await show(t, const ObligationsScreen());
    final (badge, card, _) = badges(t).first;
    final before = u.s.returnRecords.where((r) => r.submittedAt != null).length;
    await t.tapAt(Offset(card.left + 4, (badge.bottom + card.bottom) / 2));
    await settle(t);
    expect(u.s.returnRecords.where((r) => r.submittedAt != null).length, before + 1);
  });

  for (final w in [1426.0, 1000.0, kListMin]) {
    testWidgets('1.62: الكمبيوتر بعرض $w: كل الشارات تحت بعضها، والاسم له مكانه', (t) async {
      view(t, desk: true, size: Size(w, 900));
      await data(t, theme: 'navy_day');
      for (final e in lists.entries) {
        await show(t, e.value());
        expect(t.takeException(), isNull, reason: e.key);
        final b = badges(t);
        expect(b, isNotEmpty, reason: e.key);
        final perCard = <Rect, int>{};
        for (final (_, card, _) in b) {
          perCard[card] = (perCard[card] ?? 0) + 1;
        }
        expect(perCard.values.where((n) => n > 1), isEmpty, reason: e.key);
        final centers = b.map((x) => x.$1.center.dx).toList();
        final spread = centers.reduce((a, b) => a > b ? a : b) - centers.reduce((a, b) => a < b ? a : b);
        expect(spread, lessThan(e.key == 'search' ? 30 : 2), reason: '${e.key} $centers');
        if (e.key == 'files') {
          expect(b.first.$1.center.dx, w >= 1000 ? closeTo(b.first.$2.center.dx, 1) : lessThan(b.first.$2.center.dx));
          // «شركة الفجر للمقاولات العمومية والتوريدات الهندسية» كاملة حتى في أضيق قائمة.
          final name = t.renderObject<RenderParagraph>(find.descendant(of: find.text('شركة الفجر للمقاولات العمومية والتوريدات الهندسية').first, matching: find.byType(RichText)));
          expect(name.didExceedMaxLines, isFalse);
          expect(name.size.width, greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity) - 0.5));
        }
        await save(t, 'desk_${w.round()}_${e.key}');
      }
    });
  }

  // ---------------- شاشات ما قبل الدخول
  Widget app(Widget home) => ChangeNotifierProvider.value(
    value: u.s,
    child: Consumer<AppState>(
      builder: (_, s, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(s.palette),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => TitleFrame(palette: gatePalette, child: KeyboardNav(child: child!)),
        home: home,
      ),
    ),
  );
  final gates = <String, Widget Function()>{
    'splash': () => const SplashScreen(),
    'login': () => const LoginScreen(),
    'forgot': () => const ForgotPasswordScreen(),
    'emergency': () => const ForgotPasswordScreen(emergency: true),
    'newpw': () => const ChangePasswordScreen(forced: true),
    'setup': () => const OwnerSetupScreen(),
    'welcome': () => const WelcomeScreen(),
  };
  for (final navy in [true, false]) {
    for (final size in [const Size(1536, 825.6), const Size(1100, 700)]) {
      testWidgets('1.62: شاشات ما قبل الدخول ${navy ? 'كحلي' : 'فاتح'} $size', (t) async {
        view(t, desk: true, size: size, dpr: 1.25);
        await data(t, theme: navy ? 'navy_day' : 'green_night');
        u.s.gateNavy = navy;
        customTitleBar.value = true;
        for (final e in gates.entries) {
          await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: app(e.value())));
          await settle(t, 6);
          expect(t.takeException(), isNull, reason: e.key);
          expect((t.widget<CustomPaint>(find.byKey(const Key('gate-art'))).painter! as GateArt).navy, navy);
          final card = find.byKey(const Key('gate-card'));
          if (e.key != 'splash' && e.key != 'welcome') {
            expect(t.getRect(card).width, kGateCard);
            expect(t.getRect(card).center.dx, closeTo(size.width / 2, 0.6));
            // لا رسمة تحت البطاقة.
            for (final (_, at, z, _) in GateArt.layout(Size(size.width, size.height - kTitleBarHeight))) {
              expect((at.dx - size.width / 2).abs() - z / 2, greaterThan(kGateCard / 2), reason: '$at');
            }
          }
          if (e.key == 'login') {
            // المؤشر جاهز في خانة التليفون.
            expect(t.widget<EditableText>(find.byType(EditableText).first).focusNode.hasFocus, isTrue);
          }
          await save(t, 'gate_${navy ? 'navy' : 'light'}_${size.width.round()}_${e.key}');
        }
      });
    }
  }

  testWidgets('1.62: اختيار «شاشة الدخول» يُحفظ على الجهاز ولا يغيّر لون البرنامج', (t) async {
    view(t, desk: true, size: const Size(1426, 790), dpr: shots ? 1.25 : 1);
    await data(t, theme: 'blue_day');
    await show(t, const ThemesScreen());
    expect(find.text('شاشة الدخول'), findsOneWidget);
    await save(t, 'desk_themes');
    await t.tap(find.byKey(const Key('gate-0')));
    await settle(t);
    expect(u.s.gateNavy, isFalse);
    expect(u.s.themeId, 'blue_day');
    await t.runAsync(() async => expect((await SharedPreferences.getInstance()).getBool('gateNavy'), isFalse));
    debugDesktop = false;
    await show(t, const ThemesScreen());
    expect(find.text('شاشة الدخول'), findsNothing);
  });

  test('1.62: المظهر الافتراضي: كحلي على الكمبيوتر لمن لم يختر، وفحمي على الموبايل، والمختار يبقى', () async {
    Future<AppState> open(bool desk, Map<String, Object> prefs) async {
      debugDesktop = desk;
      SharedPreferences.setMockInitialValues({'firstOpenDone': true, ...prefs});
      final s = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('th')), demoMode: true);
      await s.init();
      return s;
    }

    expect((await open(true, {})).themeId, 'navy_day');
    expect((await open(true, {})).gateNavy, isFalse); // 1.63
    expect((await open(true, {'gateNavy': true})).gateNavy, isTrue);
    expect((await open(true, {'themeId': 'charcoal_day'})).themeId, 'charcoal_day');
    expect((await open(false, {})).themeId, 'charcoal_day');
    debugDesktop = null;
  });

  // ---------------- الخيارات المفتوحة داخل البرنامج بالمعاينة
  testWidgets('1.62: القائمة مع المعاينة: الشارات تنزلق معاً يساراً وتبقى تحت بعضها', (t) async {
    view(t, desk: true, size: const Size(1536, 825), dpr: shots ? 1.25 : 1);
    await data(t, theme: 'navy_day');
    await show(t, const MainShell());
    await t.tap(find.byKey(const Key('rail-2')));
    await settle(t);
    await save(t, 'desk_shell_files');
    await t.tap(find.byType(FileTile).at(1));
    await settle(t);
    final b = badges(t).where((x) => x.$1.left > 400).toList();
    expect(b.length, greaterThan(2));
    // فرق التقريب بين عرض الشارتين أقل من نقطة واحدة.
    final xs = [for (final x in b) x.$1.center.dx]..sort();
    expect(xs.last - xs.first, lessThan(1));
    await save(t, 'desk_shell_files_preview');
  });

  // ---------------- التقارير
  test('1.62: التاريخ داخل التقرير أرقام: يوم/شهر/سنة', () {
    expect(reportCell('الاثنين 21\u00A0ديسمبر\u00A02026'), '21/12/2026');
    expect(reportCell('آخر ميعاد: الخميس 1 يناير 2026 · ساب'), 'آخر ميعاد: 1/1/2026 · ساب');
    expect(reportCell('21 ديسمبر 2026 - 22 يناير 2027'), '21/12/2026\n22/1/2027');
    expect(reportCell('2026-01-05'), '5/1/2026');
    expect(reportCell('05/01/2026'), '5/1/2026');
    expect(reportCell('ديسمبر 2026'), 'ديسمبر 2026');
    expect(reportCell('1 يناير'), '1 يناير');
    expect(reportCell('5 / 210 / 37 / 1204 / 9'), '5 / 210 / 37 / 1204 / 9');
    expect(reportCell('2022 / 2023'), '2022 / 2023');
    for (final x in ['9999', '0011', '01111058099', '180,000 جنيه', '21/12/2026', '2/1/2027 3:05 م', '5 / 210 / 37']) {
      expect(reportAtomic(x), isTrue, reason: x);
    }
    for (final x in ['—', 'كسب عمل', 'ملف 0003']) {
      expect(reportAtomic(x), isFalse, reason: x);
    }
  });

  testWidgets('1.62: كل التقارير: لا رقم ولا تاريخ على سطرين، ولا كلمة مقسومة، حتى مسلسل 9999', (t) async {
    await data(t);
    final s = u.s;
    await t.runAsync(() => s.addDemoRequests());
    final now = DateTime.now();
    final sent = s.visibleRequests;
    final binding = s.forms.where((f) => f.isForm).first;
    final reports = <String, Report>{
      'العملاء': clientsReport(s, s.clients, 'الكل'),
      'الطلبات المقدمة': requestsReport(s, sent, 'الكل', type: (r) => requestTypeName(s, r), period: requestPeriod),
      'المأموريات': taxOfficesReport(s.taxOffices, 'الكل'),
      'الملفات': filesReport(s, s.visibleFiles),
      'المواعيد والنماذج': formsReport(s, s.forms),
      'التزامات الإقرارات': obligationsReport(s, s.allReturns(DateTime(now.year, now.month - 2, 1), DateTime(now.year, now.month + 2, 0)), 'كل الشهور'),
      'المهام': tasksReport(s, s.assignedTasks),
      'الملف': fileReport(s, s.files.firstWhere((f) => f.law6)),
      'الملف القانوني': fileReport(s, s.files.firstWhere((f) => !f.isTax)),
      'ملخص المكتب': summaryReport(s),
      'سجل النظام': logReport(s, s.logEntries),
      'الموقف الضريبي': clientPositionReport(s, s.clients.first),
      'ما وفره المكتب': savingsReport(s, [for (final v in [12500.0, 1234567.5]) SavingRow(file: s.files.first, binding: binding, last: binding, original: v * 2, finalAmount: v)]),
      'الملخص الأسبوعي': weeklyReport(s, s.weeklySummary(now)),
      'ربط البريد': mailGuideReport(s, null),
      'كود الطوارئ': emergencyReport('ABCD-EFGH-2345-JKLM-6789'),
    };
    // نفس التقرير بمسلسل طويل وأرقام كبيرة.
    final r = reports['الطلبات المقدمة']!;
    reports['مسلسل 9999'] = Report(title: r.title, subtitle: r.subtitle, headers: r.headers, widths: r.widths, rows: [
      for (var i = 0; i < 30; i++) ['${9970 + i}', ...r.rows[i % r.rows.length].skip(1).take(4), '21 ديسمبر 2026 - 22 نوفمبر 2027', '31 ديسمبر 2026', r.rows[i % r.rows.length].last],
    ]);
    final out = Directory('build/exports/v162')..createSync(recursive: true);
    for (final e in reports.entries) {
      final rep = e.value;
      expect(rep.rows, isNotEmpty, reason: e.key);
      expect(rep.rows.expand((x) => x).where((v) => RegExp(r'\d{1,2}[ \u00A0](يناير|فبراير|مارس|أبريل|مايو|يونيو|يوليو|أغسطس|سبتمبر|أكتوبر|نوفمبر|ديسمبر)[ \u00A0]\d{4}').hasMatch(v)), isEmpty, reason: e.key);
      final cols = reportColumns(rep, kReportRoom(rep.headers.length));
      expect(cols.widths.reduce((a, b) => a + b), lessThanOrEqualTo(kReportRoom(rep.headers.length) + 0.5), reason: e.key);
      expect(cols.sizes.reduce((a, b) => a < b ? a : b), greaterThanOrEqualTo(8.5), reason: '${e.key} ${cols.sizes}');
      final lines = reportLines(rep);
      for (final (i, row) in rep.rows.indexed) {
        for (final (c, v) in row.indexed) {
          final parts = v.split('\n');
          if (parts.every((p) => reportAtomic(p) || p == '—')) expect(lines[i + 1][c], parts.length, reason: '${e.key}: $v');
          for (final w in reportSplitWords(rep, cols, i, c)) {
            fail('${e.key}: انقسمت «$w»');
          }
        }
      }
      final (pdf, xlsx) = (await t.runAsync(() async => (await buildPdf(rep, 'أ. إسلام السايح'), buildExcel(rep, 'أ. إسلام السايح'))))!;
      File('${out.path}/${e.key}.pdf').writeAsBytesSync(pdf);
      File('${out.path}/${e.key}.xlsx').writeAsBytesSync(xlsx);
      // Excel: البيانات موسَّطة، والعمود يسع أطول رقم أو تاريخ.
      final zip = ZipDecoder().decodeBytes(xlsx);
      String part(String n) => utf8.decode(zip.findFile(n)!.content as List<int>);
      final styles = RegExp('<xf .*?</xf>').allMatches(RegExp('<cellXfs.*</cellXfs>').firstMatch(part('xl/styles.xml'))![0]!).map((m) => m[0]!).toList();
      final body = part('xl/worksheets/sheet1.xml');
      for (final m in RegExp(r'<c r="[A-Z]+(\d+)" s="(\d+)"').allMatches(body)) {
        final row = int.parse(m[1]!);
        if (row >= 6 && row < 7 + rep.rows.length) expect(styles[int.parse(m[2]!)], allOf(contains('horizontal="center"'), contains('vertical="center"')), reason: '${e.key} ${m[0]}');
      }
      for (var c = 0; c < rep.headers.length; c++) {
        expect(excelWidth(rep, c), greaterThan(rep.rows.expand((x) => c < x.length ? x[c].split('\n') : const <String>[]).where(reportAtomic).fold<int>(0, (a, l) => l.length > a ? l.length : a)));
      }
    }
  }, timeout: const Timeout(Duration(minutes: 8)));

  test('1.62: «ما الجديد»: بنود الكمبيوتر لا تظهر على الموبايل', () {
    final n = kReleases.firstWhere((r) => r.version == '1.62');
    expect(n.mobile, hasLength(4));
    expect(n.mobile!.join(), isNot(contains('الدخول')));
    expect(n.mobile!.join(), isNot(contains('كحلي')));
  });
}
