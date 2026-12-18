import 'dart:io';

import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:alsayeh_office/screens/docs_screen.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/forms_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/more_screen.dart';
import 'package:alsayeh_office/screens/new_file_screen.dart';
import 'package:alsayeh_office/screens/returns_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
import 'package:alsayeh_office/screens/welcome_screen.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  Future<void> fam(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
    }
    await l.load();
  }

  await fam('IBMPlexSansArabic', ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Medium.ttf', 'IBMPlexSansArabic-SemiBold.ttf', 'IBMPlexSansArabic-Bold.ttf']);
  await fam('ReadexPro', ['ReadexPro-Medium.ttf', 'ReadexPro-SemiBold.ttf', 'ReadexPro-Bold.ttf']);
}

late AppState state;

Widget app(Widget home) => ChangeNotifierProvider.value(
      value: state,
      child: Consumer<AppState>(
        builder: (_, s, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(s.palette),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
      ),
    );

void main() {
  Directory('build/screens').createSync(recursive: true);
  setUpAll(() async {
    await loadFonts();
  });

  Future<void> shot(WidgetTester tester, String name, Widget Function() build, {String theme = 'charcoal_day', String user = 'm1', Future<void> Function(WidgetTester)? act}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true, 'themeId': theme, 'sessionUserId': user, 'lastBackupAt': DateTime.now().toIso8601String()});
      final dir = Directory.systemTemp.createTempSync('alsayeh_test');
      state = AppState(repository: LocalRepository(rootOverride: dir));
      await state.init();
    });
    await tester.pumpWidget(app(build()));
    await tester.runAsync(() async {
      for (final e in tester.allElements.toList()) {
        if (e.widget is Image) {
          final img = e.widget as Image;
          await precacheImage(img.image, e);
        }
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    if (act != null) await act(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/$name.png'));
    expect(tester.takeException(), isNull);
  }

  testWidgets('01 welcome', (t) => shot(t, '01_welcome', () => const WelcomeScreen()));
  testWidgets('02 login', (t) => shot(t, '02_login', () => const LoginScreen()));
  testWidgets('03 home (shell)', (t) => shot(t, '03_home', () => const MainShell()));
  testWidgets('04 clients', (t) => shot(t, '04_clients', () => const ClientsScreen()));
  testWidgets('05 files', (t) => shot(t, '05_files', () => const FilesScreen()));
  testWidgets('06 tax file', (t) => shot(t, '06_taxfile', () => const FileScreen(fileId: 'f1')));
  testWidgets('07 tax tags', (t) => shot(t, '07_taxtags', () => const TaxTagsScreen(fileId: 'f3')));
  testWidgets('08 tax file edit', (t) => shot(t, '08_taxfile_edit', () => const TaxFileEditScreen(fileId: 'f3')));
  testWidgets('09 forms', (t) => shot(t, '09_forms', () => const FormsScreen()));
  testWidgets('10 docs', (t) => shot(t, '10_docs', () => const DocsScreen(fileId: 'f1')));
  testWidgets('11 returns', (t) => shot(t, '11_returns', () => const ReturnsScreen(fileId: 'f1')));
  testWidgets('12 add form type', (t) => shot(t, '12_addformtype', () => const AddFormTypeScreen(fileId: 'f1')));
  testWidgets('13 new file legal', (t) => shot(t, '13_newfile', () => const NewFileScreen(editFileId: 'f8')));
  testWidgets('14 legal file', (t) => shot(t, '14_legalfile', () => const FileScreen(fileId: 'f8')));
  testWidgets('15 more', (t) => shot(t, '15_more', () => const MoreScreen()));
  testWidgets('16 team', (t) => shot(t, '16_team', () => const TeamScreen()));
  testWidgets('17 about office', (t) => shot(t, '17_aboutoffice', () => const AboutOfficeScreen()));
  testWidgets('18 about app', (t) => shot(t, '18_aboutapp', () => const AboutAppScreen()));
  testWidgets('19 obligations', (t) => shot(t, '19_obligations', () => const ObligationsScreen()));
  testWidgets('20 holidays', (t) => shot(t, '20_holidays', () => const HolidaysScreen()));
  testWidgets('21 themes', (t) => shot(t, '21_themes', () => const ThemesScreen()));
  testWidgets('22 assigned tasks', (t) => shot(t, '22_assigned', () => const AssignedTasksScreen()));
  testWidgets('23 my tasks', (t) => shot(t, '23_mytasks', () => const MyTasksScreen(), user: 'm3'));
  testWidgets('24 urge', (t) => shot(t, '24_urge', () => const UrgeTaskScreen(taskId: 't1')));
  testWidgets('25 assign', (t) => shot(t, '25_assign', () => const AssignTaskScreen(fileId: 'f3', taskId: 't1')));
  testWidgets('26 home blue night', (t) => shot(t, '26_home_blue_night', () => const MainShell(), theme: 'blue_night'));
  testWidgets('27 reports', (t) => shot(t, '27_reports', () => const ReportsScreen()));
  testWidgets('28 backup', (t) => shot(t, '28_backup', () => const BackupScreen()));
  testWidgets('29 home green day staff', (t) => shot(t, '29_home_green_staff', () => const MainShell(), theme: 'green_day', user: 'm3'));
}
