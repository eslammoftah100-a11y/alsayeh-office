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
import 'package:alsayeh_office/widgets/ui.dart' show MicDot;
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

  testWidgets('home: dock in the middle, no preview until something opens', (t) async {
    await boot(t, const MainShell());
    expect(find.byType(PreviewPlaceholder), findsOneWidget);
    expect(t.getSize(find.byType(PreviewPlaceholder, skipOffstage: false).first).width, 0);
    await snap(t, '01_home');
  });

  testWidgets('files: the file opens in the left pane and the list stays', (t) async {
    await boot(t, const MainShell());
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.digit3);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t);
    await t.tap(find.byType(FileTile).first);
    await settle(t);
    expect(find.byType(FileScreen), findsOneWidget);
    expect(find.byType(FilesScreen), findsOneWidget);
    expect(t.getCenter(find.byType(FileScreen)).dx, lessThan(t.getCenter(find.byType(FilesScreen)).dx));
    await snap(t, '02_files');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    expect(find.byType(FileScreen), findsNothing);
  });

  testWidgets('clients: preview on the left, no contacts import', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.select(1);
    await settle(t);
    expect(find.text('من جهات الاتصال'), findsNothing);
    await t.tap(find.text(state.clients.first.name).first);
    await settle(t);
    expect(find.byType(ClientDetailScreen), findsOneWidget);
    await snap(t, '03_clients');
  });

  testWidgets('templates: blank form previews on the left with PDF and Word, with and without the logo', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.openIn(4, const RequestTemplatesScreen());
    await settle(t);
    await t.tap(find.byType(TemplateTile).first);
    await settle(t);
    expect(find.byType(FormPreviewScreen), findsOneWidget);
    for (final b in ['PDF بشعار المكتب', 'PDF بدون شعار', 'Word بشعار المكتب', 'Word بدون شعار', 'ملء الطلب']) {
      expect(find.text(b), findsOneWidget, reason: b);
    }
    await snap(t, '04_templates');
  });

  testWidgets('filling a request: live preview beside the fields, and no microphone', (t) async {
    await boot(t, RequestFillScreen(templateId: 'eta-1-appeal-petition', fileId: 'f1'));
    await settle(t);
    expect(find.text('PDF بشعار المكتب'), findsOneWidget);
    expect(find.byType(MicDot), findsNothing);
    await snap(t, '05_fill');
  });

  testWidgets('side menu slides from the left; admin screens get no preview and a back button', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.toggleMenu();
    await settle(t);
    final menu = t.getRect(find.byType(MoreScreen));
    expect(menu.left, closeTo(0, 1));
    expect(menu.width, lessThanOrEqualTo(420));
    await snap(t, '06_menu');
    await t.tap(find.text('التقارير'));
    await settle(t);
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(t.getSize(find.byType(ReportsScreen)).width, closeTo(1600, 1));
    expect(find.text('رجوع'), findsWidgets);
  });

  testWidgets('library: the preview side is wider than the list', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.openHere(const LibraryScreen());
    await settle(t);
    expect(t.getSize(find.byType(LibraryScreen)).width, closeTo(640, 2));
    await snap(t, '07_library');
  });

  testWidgets('deadlines tab', (t) async {
    await boot(t, const MainShell());
    MainShellState.current!.select(3);
    await settle(t);
    await snap(t, '08_deadlines');
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}
