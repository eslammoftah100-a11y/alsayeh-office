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
import 'package:alsayeh_office/widgets/logo.dart';
import 'package:alsayeh_office/main.dart';
import 'package:alsayeh_office/widgets/ui.dart' show MicDot;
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

  Future<void> boot(WidgetTester tester, Widget home) async {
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
    expect(t.getRect(find.byKey(const Key('rail-0'))).top, greaterThanOrEqualTo(homeHeaderHeight.value));
    expect(find.descendant(of: rail, matching: find.text('الإصدار 1.53')), findsOneWidget);
    expect(t.getRect(find.text('الإصدار 1.53')).top, greaterThan(t.getRect(find.byKey(const Key('rail-4'))).bottom));
    await t.tap(find.byKey(const Key('rail-2')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // صورة الشاشة السابقة تبقى تحت الجديدة أثناء الظهور.
    expect(find.byWidgetPredicate((w) => w is RawImage && w.fit == BoxFit.fill && w.image != null), findsOneWidget);
    await settle(t);
    await snap(t, '02_files');
    // أصغر نافذة: الأيقونات والإصدار بلا تداخل.
    t.view.physicalSize = const Size(1100, 700);
    await settle(t);
    expect(t.getRect(find.text('الإصدار 1.53')).top, greaterThan(t.getRect(find.byKey(const Key('rail-4'))).bottom));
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
    expect(t.getRect(splitter).right, closeTo(kPaneMin, 1));
    await t.runAsync(() async {
      expect((await SharedPreferences.getInstance()).getDouble('paneRatio'), closeTo(kPaneMin / 1500, 0.001));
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
    expect(t.getSize(find.byType(FilesScreen)).width, closeTo(1500, 1));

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
    expect(t.getRect(find.byKey(const Key('pane-splitter'))).right, closeTo(1500 * 0.42, 1));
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
    expect(t.getRect(find.byType(MoreScreen)).width, closeTo(1500, 1));
    expect(find.descendant(of: find.byType(MoreScreen), matching: find.byType(Scrollable)), findsNothing);
    await snap(t, '07_options');
    await t.tap(find.text('التقارير'));
    await settle(t);
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(MainShellState.current!.index, 4);
    expect(t.getSize(find.byType(ReportsScreen)).width, closeTo(1500, 1));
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
    expect(t.getSize(find.byType(LibraryScreen)).width, closeTo(1500, 2));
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
