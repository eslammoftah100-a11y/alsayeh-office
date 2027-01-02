import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/widgets/nav.dart';
import 'package:alsayeh_office/widgets/keyboard_nav.dart';
import 'dart:async';
import 'dart:io';

import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/request_screens.dart';
import 'package:alsayeh_office/screens/more_screen.dart';
import 'package:alsayeh_office/screens/library_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/widgets/desktop.dart';
import 'package:alsayeh_office/widgets/side_rail.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/vault_screens.dart';

import 'package:alsayeh_office/widgets/logo.dart';
import 'package:alsayeh_office/main.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نسخة الكمبيوتر: المعاينة على اليسار، وأزرار التحميل، وإخفاء ما لا يعمل على ويندوز.
void main() {
  late AppState state;
  Directory('build/screens').createSync(recursive: true);

  setUpAll(() async {
    Future<void> fam(String name, List<String> files) async {
      final l = FontLoader(name);
      for (final f in files) {
        l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
      }
      await l.load();
    }

    await fam('IBMPlexSansArabic', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'IBMPlexSansArabic-$w.ttf']);
    await fam('ReadexPro', [for (final w in ['Medium', 'SemiBold', 'Bold']) 'ReadexPro-$w.ttf']);
  });

  setUp(() => debugDesktop = true);
  tearDown(() => debugDesktop = null);

  Future<void> boot(WidgetTester tester, Widget home, {bool backspace = false}) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'sessionUserId': 'm1', 'themeId': 'charcoal_day', 'lastBackupAt': DateTime.now().toIso8601String()});
      state = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('alsayeh_desk')), demoMode: true);
      await state.init();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(state.palette),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          navigatorKey: backspace ? appNavigator : null,
          builder: backspace
              ? (_, child) => customTitleBar.value ? TitleFrame(palette: state.palette, child: KeyboardNav(child: child!)) : KeyboardNav(child: child!)
              : null,
          home: home,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> snap(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      for (final e in tester.allElements.toList()) {
        if (e.widget is Image) await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/desktop_$name.png'));
    expect(tester.takeException(), isNull);
  }

  testWidgets('home: side rail on the right, no preview until something opens', (t) async {
    await boot(t, const MainShell());
    final rail = t.getRect(find.byType(SideRail));
    expect(rail.right, 1600);
    expect(rail.width, 100);
    expect(find.byKey(const Key('pane-splitter')).hitTestable(), findsNothing);
    await snap(t, '01_home');
  });

  testWidgets('1.53: logo fixed on the rail, icons start under the top bar, version at the bottom, calm page change', (t) async {
    await boot(t, const MainShell());
    final rail = find.byType(SideRail);
    expect(find.descendant(of: rail, matching: find.byType(LogoTile)), findsOneWidget);
    expect(find.byType(LogoTile), findsOneWidget);
    // 1.61: المجموعة متوسطة بين أول الصفحة وآخر النافذة.
    expect(t.getRect(find.byKey(const Key('rail-0'))).top - kDesktopHeader, closeTo(900 - t.getRect(find.byKey(const Key('rail-4'))).bottom, 1));
    expect(t.getRect(find.byKey(const Key('rail-0'))).top - kDesktopHeader, greaterThan(kPageCurve + kTabCurve));
    expect(find.descendant(of: rail, matching: find.text('الإصدار 1.64')), findsOneWidget);
    expect(t.getRect(find.text('الإصدار 1.64')).top, greaterThan(t.getRect(find.byKey(const Key('rail-4'))).bottom));
    await t.tap(find.byKey(const Key('rail-2')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // صورة الشاشة السابقة تبقى تحت الجديدة أثناء الظهور.
    expect(find.byWidgetPredicate((w) => w is RawImage && w.fit == BoxFit.none && w.image != null), findsOneWidget);
    await settle(t);
    await snap(t, '02_files');
    // أصغر نافذة: الأيقونات والإصدار بلا تداخل.
    t.view.physicalSize = const Size(1100, 700);
    await settle(t);
    expect(t.getRect(find.text('الإصدار 1.64')).top, greaterThan(t.getRect(find.byKey(const Key('rail-4'))).bottom));
    expect(t.takeException(), isNull);
  });

  testWidgets('1.53: the splash holds with its logo already decoded, then the app fades in over it', (t) async {
    await t.runAsync(precacheSplashLogo);
    splashHold.value = true;
    addTearDown(() => splashHold.value = false);
    await boot(t, const RootGate());
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(t.widget<RawImage>(find.descendant(of: find.byType(SplashScreen), matching: find.byType(RawImage))).image, isNotNull);
    splashHold.value = false;
    await t.pump();
    await t.pump(const Duration(milliseconds: 140));
    expect(find.byType(SplashScreen), findsOneWidget);
    await settle(t);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('1.54: one layout for the three lists, counts follow the chosen section', (t) async {
    await boot(t, const MainShell());
    Future<void> go(int i) async {
      await t.tap(find.byKey(Key('rail-$i')));
      await settle(t);
    }

    double header() => t.getSize(find.byType(TopHeader).hitTestable().first).height;
    double card() => t.getSize(find.byType(AppCard).hitTestable().first).height;
    final heights = <double>{}, cards = <double>{};
    await go(1);
    expect(find.text('سجل العملاء (${state.clients.length})'), findsOneWidget);
    heights.add(header());
    cards.add(card());
    await snap(t, '03_clients_list');
    await t.tap(find.text('شركات').hitTestable());
    await settle(t);
    expect(find.text('الشركات (${state.clients.where((c) => c.type == ClientType.company).length})'), findsOneWidget);
    await go(2);
    final open = state.visibleFiles.where((f) => !f.archived);
    expect(find.text('سجل الملفات (${open.length})'), findsOneWidget);
    heights.add(header());
    cards.add(card());
    await snap(t, '02_files_list');
    await t.tap(find.text('ضريبية').hitTestable());
    await settle(t);
    expect(find.text('الملفات الضريبية (${open.where((f) => f.isTax).length})'), findsOneWidget);
    await t.enterText(find.descendant(of: find.byType(HeaderTools), matching: find.byType(TextField)).hitTestable(), 'zzzz');
    await settle(t);
    expect(find.text('الملفات الضريبية (0)'), findsOneWidget);
    await go(3);
    final ids = state.visibleFiles.map((f) => f.id).toSet();
    final forms = state.forms.where((f) => ids.contains(f.fileId));
    expect(find.text('النماذج والمواعيد (${forms.length})'), findsOneWidget);
    expect(find.textContaining('اسحب الصفحة'), findsNothing);
    heights.add(header());
    cards.add(card());
    await snap(t, '06_dates_list');
    await t.tap(find.text('مواعيد تقترب').hitTestable());
    await settle(t);
    expect(find.text('مواعيد تقترب (${forms.where((f) => !f.done && f.appealable).length})'), findsOneWidget);
    expect(heights, hasLength(1));
    expect(cards, hasLength(1));
    // أضيق نافذة: لا تراكب ولا فيض.
    t.view.physicalSize = const Size(1100, 700);
    await settle(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.54: Backspace goes back one step, never from a text field, never on repeat', (t) async {
    await boot(t, const MainShell(), backspace: true);
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    pushFull(t.element(find.byType(MainShell)), const Scaffold(body: Center(child: TextField(key: Key('field')))));
    await settle(t);
    pushFull(t.element(find.byKey(const Key('field'))), const Scaffold(body: Text('second')));
    await settle(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.backspace);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
    await t.sendKeyUpEvent(LogicalKeyboardKey.backspace);
    await settle(t);
    expect(find.text('second'), findsNothing);
    expect(find.byKey(const Key('field')), findsOneWidget);
    await t.tap(find.byKey(const Key('field')));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await settle(t);
    expect(find.byKey(const Key('field')), findsOneWidget);
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await settle(t);
    expect(find.byKey(const Key('field')), findsNothing);
    // داخل القسم: يغلق المعاينة مثل Esc.
    await t.tap(find.byKey(const Key('rail-2')));
    await settle(t);
    await t.tap(find.byType(FileTile).first);
    await settle(t);
    expect(find.byType(FileScreen), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await settle(t);
    expect(find.byType(FileScreen), findsNothing);
  });

  testWidgets('1.54: arrows move the mark and Enter opens, on every section and inside a file', (t) async {
    await boot(t, const MainShell(), backspace: true);
    Future<void> key(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await settle(t);
    }

    Rect mark() => t.getRect(find.byKey(KeyboardNav.markKey));
    // لا إطار لمن يستعمل الماوس فقط.
    expect(find.byKey(KeyboardNav.markKey), findsNothing);
    for (final i in [1, 2, 3, 4, 0]) {
      await t.tap(find.byKey(Key('rail-$i')));
      await settle(t);
      expect(find.byKey(KeyboardNav.markKey), findsNothing, reason: 'section $i');
      await key(LogicalKeyboardKey.arrowDown);
      expect(find.byKey(KeyboardNav.markKey), findsOneWidget, reason: 'section $i');
      var before = mark();
      expect(before.right, lessThanOrEqualTo(1500), reason: 'starts in the content, section $i');
      await key(LogicalKeyboardKey.arrowDown);
      expect(mark().top, greaterThan(before.top), reason: 'down, section $i');
    }
    // الملفات: Enter يفتح المحدد، والأسهم يميناً تصل للشريط، وBackspace يغلق المعاينة.
    await t.tap(find.byKey(const Key('rail-2')));
    await settle(t);
    await key(LogicalKeyboardKey.arrowDown);
    final row = mark();
    await snap(t, '07_keyboard_files');
    await key(LogicalKeyboardKey.enter);
    expect(find.byType(FileScreen), findsOneWidget);
    await snap(t, '08_keyboard_open');
    await key(LogicalKeyboardKey.arrowDown);
    await key(LogicalKeyboardKey.arrowLeft);
    final inside = mark();
    expect(inside.left, lessThan(row.right), reason: 'inside the file');
    await key(LogicalKeyboardKey.backspace);
    expect(find.byType(FileScreen), findsNothing);
    await key(LogicalKeyboardKey.arrowDown);
    expect(find.byKey(KeyboardNav.markKey), findsOneWidget);
    await key(LogicalKeyboardKey.arrowRight);
    // على الشريط لا إطار (1.56)، بل تظليل الزر نفسه.
    expect(find.byKey(KeyboardNav.markKey), findsNothing);
    expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<SideRail>(), isNotNull, reason: 'right reaches the rail');
    // القوائم العلوية: يمين يعني يمين الشاشة.
    await t.tap(find.byKey(const Key('rail-1')));
    await settle(t);
    await key(LogicalKeyboardKey.arrowDown);
    // صعوداً حتى أزرار القوائم.
    for (var i = 0; i < 12 && mark().height > 40; i++) {
      await key(LogicalKeyboardKey.arrowUp);
    }
    expect(mark().height, 36, reason: 'reaches the header lists');
    for (var i = 0; i < 3; i++) {
      await key(LogicalKeyboardKey.arrowRight);
    }
    final chip = mark();
    await key(LogicalKeyboardKey.arrowLeft);
    expect(mark().center.dx, lessThan(chip.center.dx));
    await key(LogicalKeyboardKey.enter);
    expect(find.textContaining('سجل العملاء ('), findsNothing);
  });

  testWidgets('1.54: Tab walks every field of a long request in order, then preview, then save', (t) async {
    await boot(t, const MainShell(), backspace: true);
    final def = state.requestTemplates.reduce((a, b) => a.inputs.length >= b.inputs.length ? a : b);
    MainShellState.current!.openIn(4, RequestFillScreen(templateId: def.id));
    await settle(t);
    String label() {
      final c = FocusManager.instance.primaryFocus!.context!;
      final f = c.findAncestorWidgetOfExactType<AppField>();
      if (f != null) return f.label;
      String? b;
      c.visitAncestorElements((e) {
        if (e.widget is OBtn) b = (e.widget as OBtn).text;
        if (e.widget is PBtn) b = (e.widget as PBtn).text;
        return b == null;
      });
      return b ?? '${c.widget}';
    }

    Future<String> tab({bool back = false}) async {
      if (back) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      if (back) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      return label();
    }

    final seen = <String>[];
    for (var i = 0; i < 80; i++) {
      final l = await tab();
      seen.add(l);
      if (l == 'حفظ في الملف') break;
    }
    debugPrint('TAB ${def.title}: ${seen.join(' | ')}');
    expect(seen.first, 'اسم الطلب');
    expect(seen.sublist(seen.length - 3), ['ملاحظات', 'معاينة', 'حفظ في الملف']);
    // كل خانة في القالب مرّ عليها Tab.
    for (final i in def.inputs.where((i) => i.when == null)) {
      expect(seen, contains(i.label), reason: i.label);
    }
    expect(await tab(back: true), 'معاينة');
    expect(await tab(back: true), 'ملاحظات');
    final rest = <String>[];
    for (var i = 0; i < seen.length - 3; i++) {
      rest.add(await tab(back: true));
    }
    expect(rest, seen.sublist(0, seen.length - 3).reversed.toList());
    expect(find.byType(RequestFillScreen), findsOneWidget);
  });

  testWidgets('1.54: on every request template Tab reaches each field, then preview and save', (t) async {
    // 1.56: ومعه شريط العنوان، ويُقاس إطار التحديد على كل خانة وقائمة وزر.
    customTitleBar.value = true;
    addTearDown(() => customTitleBar.value = false);
    var framed = 0;
    final off = <String>[];
    await boot(t, const MainShell(), backspace: true);
    final bad = <String>[];
    for (final def in state.requestTemplates) {
      MainShellState.current!.openIn(4, RequestFillScreen(key: ValueKey(def.id), templateId: def.id));
      await settle(t);
      final seen = <String>[];
      for (var i = 0; i < 320; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        for (var k = 0; k < 6; k++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        final c = FocusManager.instance.primaryFocus!.context!;
        final f = c.findAncestorWidgetOfExactType<AppField>();
        String? b = f?.label;
        if (b == null) {
          c.visitAncestorElements((e) {
            if (e.widget is OBtn) b = (e.widget as OBtn).text;
            if (e.widget is PBtn) b = (e.widget as PBtn).text;
            return b == null;
          });
        }
        seen.add(b ?? '?');
        final n = FocusManager.instance.primaryFocus!;
        final isText = c.widget is EditableText || c.findAncestorWidgetOfExactType<EditableText>() != null;
        final mark = find.byKey(KeyboardNav.markKey);
        if (isText) {
          if (mark.evaluate().isNotEmpty) off.add('${def.title}/$b: إطار على خانة كتابة');
        } else {
          final ro = c.findRenderObject() as RenderBox;
          var want = ro.localToGlobal(Offset.zero) & ro.size;
          PBtn? main;
          c.visitAncestorElements((e) {
            if (e.widget is PBtn) main = e.widget as PBtn;
            return main == null;
          });
          // الزر الأساسي: الإطار حول الزر كله.
          if (main != null) want = t.getRect(find.byWidget(main!));
          if (mark.evaluate().isEmpty) {
            off.add('${def.title}/$b: بلا إطار');
          } else {
            final got = t.getRect(mark);
            framed++;
            if ((got.topLeft - want.topLeft).distance > 1 || (got.bottomRight - want.bottomRight).distance > 1) {
              off.add('${def.title}/$b: $got بدل $want');
            }
          }
          expect(n.context, isNotNull);
        }
        if (b == 'حفظ في الملف') break;
      }
      final missing = [for (final i in def.inputs) if (i.when == null && !seen.contains(i.label)) i.label];
      final end = seen.length > 2 ? seen.sublist(seen.length - 2).join(',') : seen.join(',');
      if (missing.isNotEmpty || end != 'معاينة,حفظ في الملف') bad.add('${def.title}: ناقص $missing، النهاية $end');
      MainShellState.current!.back();
      await settle(t);
    }
    debugPrint('TEMPLATES ${state.requestTemplates.length} BAD ${bad.join(' / ')} FRAMED $framed');
    expect(bad, isEmpty);
    expect(off, isEmpty);
    expect(framed, greaterThan(state.requestTemplates.length * 2));
  });

  testWidgets('files: the file opens in the left pane, the splitter resizes and remembers, close button hides it', (t) async {
    await boot(t, const MainShell());
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.digit3);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    expect(find.byKey(const Key('pane-splitter')).hitTestable(), findsNothing);
    await t.tap(find.byType(FileTile).first);
    await settle(t);
    expect(find.byType(FileScreen), findsOneWidget);
    expect(find.byType(FilesScreen), findsOneWidget);
    expect(t.getCenter(find.byType(FileScreen)).dx, lessThan(t.getCenter(find.byType(FilesScreen)).dx));
    await snap(t, '02_files');

    final splitter = find.byKey(const Key('pane-splitter'));
    final start = t.getRect(splitter).right;
    await t.drag(splitter, const Offset(150, 0), kind: PointerDeviceKind.mouse);
    await settle(t);
    expect(t.getRect(splitter).right, closeTo(start + 150, 2));
    // الحد الأدنى للقائمة وللمعاينة.
    await t.drag(splitter, const Offset(2000, 0), kind: PointerDeviceKind.mouse);
    await settle(t);
    expect(t.getRect(splitter).right, closeTo(1500 - kListMin, 1));
    await t.drag(splitter, const Offset(-2000, 0), kind: PointerDeviceKind.mouse);
    await settle(t);
    expect(t.getRect(splitter).right, closeTo(kPageStrip + kPaneMin, 1));
    await t.runAsync(() async {
      expect((await SharedPreferences.getInstance()).getDouble('paneRatio'), closeTo(kPaneMin / (1500 - kPageStrip), 0.001));
    });
    // نقرتان: المقاس الأصلي.
    await t.tap(splitter);
    await t.pump(const Duration(milliseconds: 80));
    await t.tap(splitter);
    await settle(t);
    expect(t.getRect(splitter).right, closeTo(start, 2));
    expect(state.paneRatio.value, isNull);

    await t.tap(find.text('إغلاق المعاينة'));
    await settle(t);
    expect(find.byType(FileScreen), findsNothing);
    expect(splitter.hitTestable(), findsNothing);
    expect(t.getSize(find.byType(FilesScreen)).width, closeTo(1500 - kPageStrip, 1));

    // Esc يغلقها أيضاً.
    await t.tap(find.byType(FileTile).first);
    await settle(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    expect(find.byType(FileScreen), findsNothing);
    expect(find.byType(FilesScreen), findsOneWidget);
  });

  testWidgets('clients: preview on the left, no contacts import', (t) async {
    await boot(t, const MainShell());
    await t.tap(find.byKey(const Key('rail-1')));
    await settle(t);
    expect(find.text('من جهات الاتصال'), findsNothing);
    await t.tap(find.text(state.clients.first.name).first);
    await settle(t);
    expect(find.byType(ClientDetailScreen), findsOneWidget);
    await snap(t, '03_clients');
  });

  testWidgets('templates: add button by the title; the blank form previews with one download row that follows the logo choice', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.openIn(4, const RequestTemplatesScreen());
    await settle(t);
    expect(find.byKey(const Key('add-template')), findsOneWidget);
    expect(find.text('إضافة قالب'), findsOneWidget);
    await snap(t, '04_templates_closed');
    await t.tap(find.byType(TemplateTile).first);
    await settle(t);
    expect(find.byType(FormPreviewScreen), findsOneWidget);
    for (final b in ['ملء الطلب', 'تحميل PDF', 'تحميل Word', 'إغلاق المعاينة', 'إضافة قالب']) {
      expect(find.text(b), findsOneWidget, reason: b);
    }
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    // المعاينة تفتح بمقاسها كاملاً.
    expect(t.getRect(find.byKey(const Key('pane-splitter'))).right, closeTo(kPageStrip + (1500 - kPageStrip) * 0.42, 1));
    await snap(t, '05_templates');
  });

  testWidgets('the two download buttons save a PDF and a Word file that follow the logo choice', (t) async {
    final picker = _FakePicker();
    final old = FilePickerPlatform.instance;
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = old);
    await boot(t, const MainShell());
    MainShellState.current!.openIn(4, const RequestTemplatesScreen());
    await settle(t);
    await t.tap(find.byType(TemplateTile).first);
    await settle(t);
    // المعاينة تكمل انزلاقها قبل الضغط.
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    for (final b in ['تحميل PDF', 'تحميل Word']) {
      // رسالة «تم حفظ الملف» أسفل الشاشة تغطي الأزرار لحظات.
      await t.pump(const Duration(seconds: 8));
      await settle(t);
      final before = picker.sizes.length;
      await t.tap(find.text(b));
      for (var i = 0; i < 20 && picker.sizes.length == before; i++) {
        await settle(t);
      }
      expect(picker.sizes.length, before + 1, reason: b);
    }
    await t.pump(const Duration(seconds: 8));
    await settle(t);
    await t.tap(find.text(kNoOfficeLogo));
    await settle(t);
    for (final b in ['تحميل PDF', 'تحميل Word']) {
      // رسالة «تم حفظ الملف» أسفل الشاشة تغطي الأزرار لحظات.
      await t.pump(const Duration(seconds: 8));
      await settle(t);
      final before = picker.sizes.length;
      await t.tap(find.text(b));
      for (var i = 0; i < 20 && picker.sizes.length == before; i++) {
        await settle(t);
      }
      expect(picker.sizes.length, before + 1, reason: b);
    }
    final names = picker.saved.keys.toList();
    expect(picker.sizes.length, 4, reason: '$names');
    expect(picker.saved.length, 4, reason: 'بشعار وبدونه بأسماء مختلفة: $names');
    expect(names.where((n) => n.endsWith('.pdf')), hasLength(2));
    expect(names.where((n) => n.endsWith('.docx')), hasLength(2));
    expect(String.fromCharCodes(picker.saved[names.firstWhere((n) => n.endsWith('.pdf'))]!.take(4)), '%PDF');
  });

  testWidgets('filling a request: the live preview slides in on demand, and no microphone', (t) async {
    await boot(t, RequestFillScreen(templateId: 'eta-1-appeal-petition', fileId: 'f1'));
    expect(find.text('تحميل PDF'), findsNothing);
    await t.tap(find.byTooltip('معاينة'));
    await settle(t);
    expect(find.text('تحميل PDF'), findsOneWidget);
    expect(find.byType(MicDot), findsNothing);
    await snap(t, '06_fill');
    await t.tap(find.text('إغلاق المعاينة'));
    await settle(t);
    expect(find.text('تحميل PDF'), findsNothing);
  });

  testWidgets('options is a full page without scrolling, and permissions pages keep it selected', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.toggleMenu();
    await settle(t);
    expect(t.getRect(find.byType(MoreScreen)).width, closeTo(1500 - kPageStrip, 1));
    expect(find.descendant(of: find.byType(MoreScreen), matching: find.byType(Scrollable)), findsNothing);
    await snap(t, '07_options');
    await t.tap(find.text('التقارير'));
    await settle(t);
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(MainShellState.current!.index, 4);
    expect(t.getSize(find.byType(ReportsScreen)).width, closeTo(1500 - kPageStrip, 1));
    expect(find.text('رجوع'), findsWidgets);
  });

  testWidgets('options fits the smallest window with the largest font', (t) async {
    await boot(t, const MainShell());
    t.view.physicalSize = const Size(1100, 700);
    MainShellState.current!.toggleMenu();
    await settle(t);
    await snap(t, '08_options_small');
  });

  testWidgets('library: the preview side is wider than the list', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.openHere(const LibraryScreen());
    await settle(t);
    expect(t.getSize(find.byType(LibraryScreen)).width, closeTo(1500 - kPageStrip, 2));
    await snap(t, '09_library');
  });

  testWidgets('deadlines tab', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.select(3);
    await settle(t);
    await snap(t, '10_deadlines');
  });

  testWidgets('closing: everything written is on disk before the program ends', (t) async {
    await boot(t, const MainShell());
    await t.runAsync(() async {
      unawaited(state.setPaneRatio(0.5));
      await state.shutdown();
    });
    expect(state.requestFilesPending, isEmpty);
  });

  testWidgets('1.55: the tab is «النماذج», and the drawn title bar follows the theme without taking focus', (t) async {
    customTitleBar.value = true;
    addTearDown(() => customTitleBar.value = windowFullScreen.value = false);
    await boot(t, const SizedBox());
    await t.runAsync(() => state.markWhatsNewSeen());
    await t.pumpWidget(ChangeNotifierProvider.value(value: state, child: const AlsayehApp()));
    t.view.physicalSize = const Size(1100, 660);
    await settle(t);
    final bar = find.byKey(const Key('title-bar'));
    expect(t.getRect(bar), const Rect.fromLTWH(0, 0, 1100, kTitleBarHeight));
    expect(find.descendant(of: bar, matching: find.text(kWindowTitle)), findsOneWidget);
    expect(kWindowTitle, 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية');
    // الأزرار يميناً بترتيب ويندوز، والاسم يساراً.
    final x = [for (final k in ['win-min', 'win-max', 'win-close']) t.getCenter(find.byKey(Key(k))).dx];
    expect(x, [985, 1031, 1077]);
    expect(t.getTopLeft(find.text(kWindowTitle)).dx, lessThan(60));
    expect(find.descendant(of: bar, matching: find.byType(Focus)), findsNothing);
    expect(find.descendant(of: find.byType(SideRail), matching: find.text('النماذج')), findsOneWidget);
    expect(find.text('المواعيد'), findsNothing);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/d_title_home.png'));
    expect(t.widget<Material>(bar).color, state.palette.ch);
    await t.runAsync(() => state.setTheme('navy_night'));
    await settle(t);
    expect(t.widget<Material>(bar).color, state.palette.ch);
    await t.runAsync(() => state.setTheme('blue_day'));
    await t.tap(find.byKey(const Key('rail-3')));
    await settle(t);
    expect(find.textContaining('النماذج والمواعيد'), findsWidgets);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/d_title_forms.png'));
    windowFullScreen.value = true;
    await settle(t);
    expect(bar, findsNothing);
  });

  testWidgets('1.55: mobile keeps its own release notes and no navy theme', (t) async {
    debugDesktop = false;
    expect(kShownReleases.map((r) => r.version).take(3), ['1.62', '1.60', '1.59']);
    expect(kShownReleases.firstWhere((r) => r.version == '1.55').shown, ['تبويب «المواعيد» صار اسمه «النماذج»، والصفحة «النماذج والمواعيد»']);
    debugDesktop = true;
    expect(kShownReleases.length, kReleases.length);
  });

  testWidgets('1.55: Enter logs in from either field, once', (t) async {
    await boot(t, const LoginScreen(), backspace: true);
    await settle(t);
    final fields = find.byType(TextField);
    await t.enterText(fields.first, '01111058099');
    await t.enterText(fields.last, 'غلط');
    await t.tap(fields.first);
    await t.pump();
    await t.testTextInput.receiveAction(TextInputAction.next);
    await settle(t);
    // الخانة الأولى أرسلت الدخول فعلاً: ظهر رد التحقق.
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('غير')), findsWidgets);
  });

  testWidgets('1.55: Enter presses the one main button of a password form and of a confirm, never a delete', (t) async {
    await boot(t, const Scaffold(body: SizedBox()), backspace: true);
    final ctx = appNavigator.currentContext!;

    // فتح مدير الحسابات: كلمة سر ثم Enter.
    appNavigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: VaultUnlockForm())));
    await settle(t);
    final pin = find.byType(TextField);
    await t.enterText(pin, '0000');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(t.widgetList<AppField>(find.byType(AppField)).single.error, isNotNull);
    appNavigator.currentState!.pop();
    await settle(t);

    // تأكيد عادي: Enter يؤكد، وضغطه المستمر لا يكرر.
    var answer = confirm(ctx, 'خروج؟', 'نص', yes: 'خروج');
    await settle(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(await answer, isTrue);

    // التحديد على «إلغاء»: Enter يضغطه هو.
    answer = confirm(ctx, 'خروج؟', 'نص', yes: 'خروج');
    await settle(t);
    Focus.of(t.element(find.text('إلغاء'))).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(await answer, isFalse);

    // الحذف: Enter وحده لا ينفذه.
    var done = false;
    confirm(ctx, 'حذف الملف؟', 'نص', yes: 'متابعة الحذف', danger: true).then((v) => done = true);
    await settle(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(done, isFalse);
    expect(find.text('متابعة الحذف'), findsOneWidget);
    appNavigator.currentState!.pop();
    await settle(t);

    // خانة متعددة السطور: لا يُضغط زر النافذة.
    var saved = 0;
    final note = TextEditingController();
    showAppSheet<void>(ctx, title: 'ملاحظة', children: (c) => [
      AppField(label: 'ملاحظات', controller: note, multiline: true, mic: false),
      AppField(label: 'العنوان', controller: TextEditingController(), mic: false),
      PBtn('تأكيد', onTap: () => saved++),
      PBtn('حذف', onTap: () => saved += 100),
    ]);
    await settle(t);
    await t.tap(find.byType(TextField).first);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(saved, 0);
    await t.showKeyboard(find.byType(TextField).last);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(saved, 1);
  });

  testWidgets('1.55: Tab on the rail opens each section in turn and wraps, Shift+Tab goes back', (t) async {
    await boot(t, const MainShell(), backspace: true);
    await t.runAsync(() => state.markWhatsNewSeen());
    await settle(t);
    int now() => MainShellState.current!.index;
    String? marked() {
      final c = FocusManager.instance.primaryFocus?.context;
      return c?.findAncestorWidgetOfExactType<SideRail>() == null ? null : 'rail';
    }

    Future<void> tab({bool shift = false}) async {
      if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      if (shift) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await settle(t);
    }

    expect(now(), 0);
    for (final want in [1, 2, 3, 5, 4, 0, 1]) {
      await tab();
      expect(now(), want);
      expect(marked(), 'rail');
      // لا إطار على القائمة الجانبية.
      expect(find.byKey(KeyboardNav.markKey), findsNothing);
      expect(FocusManager.instance.primaryFocus!.rect.center.dy, closeTo(t.getCenter(find.byKey(Key('rail-$want'))).dy, 4));
    }
    await tab(shift: true);
    expect(now(), 0);
    await tab(shift: true);
    expect(now(), 4);
    // ضغط سريع متتابع: بلا تراكم في الرجوع.
    for (var i = 0; i < 8; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump(const Duration(milliseconds: 20));
    }
    await settle(t);
    expect(now(), 1);
    expect(MainShellState.current!.back(), isFalse);
  });

  testWidgets('1.55: Tab stays inside every open entry screen and keeps what was typed', (t) async {
    await boot(t, const MainShell(), backspace: true);
    await t.runAsync(() => state.markWhatsNewSeen());
    await settle(t);
    final shell = MainShellState.current!;
    for (final (section, add) in [(1, 'عميل جديد'), (2, 'ملف جديد'), (3, 'تسجيل نموذج أو قرار أو حكم')]) {
      await t.tap(find.byKey(Key('rail-$section')));
      await settle(t);
      await t.tap(find.textContaining(add).last);
      await settle(t);
      // نافذة اختيار أولاً (نوع العميل أو الملف أو النموذج) إن وُجدت، ثم الخانات.
      final fields = find.byType(TextField).hitTestable();
      var typed = false;
      for (var i = 0; i < 30; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await settle(t);
        expect(shell.index, section, reason: '$add: ضغطة $i');
        final c = FocusManager.instance.primaryFocus?.context;
        expect(c?.findAncestorWidgetOfExactType<SideRail>(), isNull, reason: '$add: ضغطة $i');
        final e = c?.findAncestorWidgetOfExactType<EditableText>();
        if (!typed && e != null && !e.readOnly && c!.findAncestorWidgetOfExactType<HeaderSearch>() == null) {
          e.controller.text = 'كلام مكتوب';
          typed = true;
        } else if (typed && i == 29) {
          expect(fields.evaluate().isNotEmpty, isTrue);
        }
      }
      // الخروج بزر رئيسي يرجع Tab للتنقل بين الأقسام.
      while (appNavigator.currentState!.canPop()) {
        appNavigator.currentState!.pop();
        await settle(t);
      }
      await t.tap(find.byKey(const Key('rail-0')));
      await settle(t);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(t);
      expect(shell.index, 1, reason: 'بعد $add');
    }
  });

  testWidgets('1.56: «الطلبات» sits before «الخيارات», opens the templates and stays marked from either entry', (t) async {
    await boot(t, const MainShell(), backspace: true);
    await t.runAsync(() => state.markWhatsNewSeen());
    await settle(t);
    final rail = find.byType(SideRail);
    double y(String label) => t.getCenter(find.descendant(of: rail, matching: find.text(label))).dy;
    expect(y('الطلبات'), greaterThan(y('النماذج')));
    expect(y('الطلبات'), lessThan(y('الخيارات')));
    await t.tap(find.byKey(const Key('rail-5')));
    await settle(t);
    expect(MainShellState.current!.index, 5);
    expect(find.textContaining('القوالب (').hitTestable(), findsOneWidget);
    expect(find.text('رجوع').hitTestable(), findsNothing);
    // من «الخيارات»: تُفتح في القسم نفسه.
    await t.tap(find.byKey(const Key('rail-4')));
    await settle(t);
    await t.tap(find.byKey(const Key('opt-قوالب الطلبات')));
    await settle(t);
    expect(MainShellState.current!.index, 5);
    expect(find.textContaining('القوالب (').hitTestable(), findsOneWidget);
  });

  testWidgets('1.56: the large-centre name is shortened only where the field cannot hold it', (t) async {
    expect(officeForField(kLargeCentre, 32), kLargeCentreShort);
    expect(officeForField('مركز كبار ومتوسطي الممولين وجه', 32), kLargeCentreShort);
    expect(officeForField(kLargeCentre, 48), kLargeCentre);
    expect(officeForField('مأمورية ضرائب العطارين', 32), 'مأمورية ضرائب العطارين');
    debugDesktop = false;
    expect(officeForField(kLargeCentre, 32), kLargeCentre);
  });

  testWidgets('1.56: a new request gets the short centre name in a narrow field', (t) async {
    await boot(t, const MainShell(), backspace: true);
    final file = state.visibleFiles.firstWhere((f) => f.mamuriya == kLargeCentre);
    for (final id in ['dispute-termination', 'eta-1-appeal-petition']) {
      MainShellState.current!.openIn(4, RequestFillScreen(key: ValueKey(id), templateId: id, fileId: file.id));
      await settle(t);
      expect(find.text(kLargeCentreShort, skipOffstage: false), findsWidgets, reason: id);
      MainShellState.current!.back();
      await settle(t);
    }
  });

  testWidgets('1.57: templates page is a list page, keeps tab, search and scroll around the preview', (t) async {
    await boot(t, const MainShell());
    await t.tap(find.byKey(const Key('rail-5')));
    await settle(t);
    final n = state.requestTemplates.length;
    expect(find.text('القوالب ($n)'), findsOneWidget);
    expect(find.text('مكتب السايح'), findsNothing);
    expect(find.byKey(const Key('add-template')).hitTestable(), findsOneWidget);
    expect(find.text('الطلبات المقدمة (${state.visibleRequests.length})'), findsOneWidget);
    // قسم وبحث، ثم معاينة وإغلاقها: يبقيان كما هما.
    final d = state.requestTemplates.firstWhere((x) => x.title == 'طلب تسوية أوجه الخلاف');
    await t.tap(find.text(d.category).first);
    await settle(t);
    await t.enterText(find.byType(TextField).hitTestable().first, 'تسوية');
    await settle(t);
    await t.tap(find.text(d.title));
    await settle(t);
    expect(find.byType(FormPreviewScreen), findsOneWidget);
    // رسم المعاينة يطول على جهاز مشغول: ننتظر اكتماله.
    for (var i = 0; i < 6 && find.byKey(const Key('cats-menu')).evaluate().isEmpty; i++) {
      await settle(t);
    }
    expect(find.byKey(const Key('cats-menu')), findsOneWidget);
    await t.tap(find.text('إغلاق المعاينة'));
    await settle(t);
    expect(find.byType(FormPreviewScreen), findsNothing);
    // الزر المزدوج بالعدد الكلي كالصورة المعتمدة، وعدد كل قسم على القسم.
    expect(find.text('القوالب ($n)'), findsOneWidget);
    expect(find.text('تسوية'), findsOneWidget);
    // تبويب الطلبات المقدمة يفتح القائمة نفسها بمرشح النوع.
    await t.enterText(find.byType(TextField).hitTestable().first, '');
    await settle(t);
    await t.tap(find.text('الطلبات المقدمة (${state.visibleRequests.length})'));
    await settle(t);
    expect(find.text('الطلبات المقدمة (${state.visibleRequests.length})'), findsWidgets);
  });

  testWidgets('1.57: smallest window, narrowest list: nothing overflows, rail stays put, scroll is kept', (t) async {
    customTitleBar.value = true;
    addTearDown(() => customTitleBar.value = false);
    await boot(t, const MainShell(), backspace: true);
    await t.runAsync(() => state.markWhatsNewSeen());
    await settle(t);
    t.view.physicalSize = const Size(1100, 700);
    await t.tap(find.byKey(const Key('rail-5')));
    await settle(t);
    final rail = t.getRect(find.byKey(const Key('rail-4')));
    await t.drag(find.byType(SingleChildScrollView).hitTestable().last, const Offset(0, -500));
    await settle(t);
    ScrollPosition pos() => Scrollable.of(t.element(find.byType(TemplateTile).first)).position;
    final before = pos().pixels;
    expect(before, greaterThan(0));
    final eye = find.byType(TemplateTile).hitTestable().at(1);
    await t.tap(eye);
    await settle(t);
    // المعاينة تكمل انزلاقها على جهاز مشغول.
    for (var i = 0; i < 6 && find.byKey(const Key('pane-splitter')).hitTestable().evaluate().isEmpty; i++) {
      await settle(t);
    }
    await t.drag(find.byKey(const Key('pane-splitter')).hitTestable(), const Offset(600, 0));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(t.getRect(find.byKey(const Key('rail-4'))), rail);
    await snap(t, '20_templates_min');
    await t.tap(find.text('إغلاق المعاينة'));
    await settle(t);
    expect(pos().pixels, greaterThan(0));
    // في صفحات الأقسام يبقى Tab للتنقل بين الأقسام، والأسهم تحرك الإطار داخل الصفحة: مطابق لما عليه التركيز.
    var framed = 0;
    for (var i = 0; i < 16; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(t);
      final mark = find.byKey(KeyboardNav.markKey);
      if (mark.evaluate().isEmpty) continue;
      final f = FocusManager.instance.primaryFocus!;
      final box = f.context!.findRenderObject() as RenderBox;
      final r = box.localToGlobal(Offset.zero) & box.size;
      final m = t.getRect(mark);
      expect((m.center - r.center).distance, lessThan(8), reason: 'stop $i $r $m');
      framed++;
    }
    expect(framed, greaterThan(0));
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

class _FakePicker extends FilePickerPlatform {
  final saved = <String, Uint8List>{};
  final sizes = <int>[];
  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    saved[fileName] = bytes;
    sizes.add(bytes.length);
    return Uri.file('/tmp/$fileName');
  }
}
