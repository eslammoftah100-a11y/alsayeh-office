import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:alsayeh_office/screens/mail_screen.dart';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/screens/setup_screen.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/logic/returns.dart';
import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:alsayeh_office/screens/trash_screen.dart';
import 'package:alsayeh_office/services/update_service.dart';
import 'package:alsayeh_office/widgets/update_sheet.dart';
import 'package:alsayeh_office/screens/docs_screen.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/forms_screen.dart';
import 'package:alsayeh_office/screens/guide_screens.dart';
import 'package:alsayeh_office/widgets/ui.dart'
    show doneToast, MicDot, PBtn, FilterChips, OptionsBtn, AppField, HBtn, CardOptionsBtn, ActionPill, pickFromList;
import 'package:alsayeh_office/core/icons.dart';
import 'package:alsayeh_office/screens/library_screen.dart';
import 'package:alsayeh_office/screens/viewer_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/more_screen.dart';
import 'package:alsayeh_office/screens/request_screens.dart';
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/forms.dart' show kDisputeId, kRefundPurchasesId, formInputSections, formPrepared, FText, fshow;
import 'package:alsayeh_office/screens/new_file_screen.dart';
import 'package:alsayeh_office/screens/returns_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/main.dart' show SplashScreen;
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/screens/home_screen.dart';
import 'package:alsayeh_office/screens/v121_screens.dart';
import 'package:alsayeh_office/screens/tax_offices_screen.dart';
import 'package:alsayeh_office/data/tax_offices.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
import 'package:alsayeh_office/screens/permissions_screen.dart';
import 'package:alsayeh_office/data/permissions.dart';
import 'package:alsayeh_office/data/repository.dart' show Col;
import 'package:alsayeh_office/screens/welcome_screen.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/screens/vault_screens.dart';
import 'package:alsayeh_office/screens/tax_guide_screen.dart';
import 'package:alsayeh_office/data/tax_links.dart';
import 'package:alsayeh_office/data/vault.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:alsayeh_office/logic/dates.dart' show today, appClock;
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  Future<void> fam(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()),
        ),
      );
    }
    await l.load();
  }

  await fam('IBMPlexSansArabic', [
    'IBMPlexSansArabic-Regular.ttf',
    'IBMPlexSansArabic-Medium.ttf',
    'IBMPlexSansArabic-SemiBold.ttf',
    'IBMPlexSansArabic-Bold.ttf',
  ]);
  await fam('ReadexPro', [
    'ReadexPro-Medium.ttf',
    'ReadexPro-SemiBold.ttf',
    'ReadexPro-Bold.ttf',
  ]);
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
    // 1.36: ساعة سجل التواصل ثابتة (منتصف اليوم) فلا تختلف الصور بساعة التشغيل.
    appClock = () => today().add(const Duration(hours: 13));
    await loadFonts();
  });

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget Function() build, {
    String theme = 'charcoal_day',
    String user = 'm1',
    Future<void> Function(WidgetTester)? act,
  }) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        'firstOpenDone': true,
        'biometricAsked': true,
        'themeId': theme,
        'sessionUserId': user,
        'lastBackupAt': DateTime.now().toIso8601String(),
      });
      final dir = Directory.systemTemp.createTempSync('alsayeh_test');
      state = AppState(
        repository: LocalRepository(rootOverride: dir),
        demoMode: true,
      );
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
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../build/screens/$name.png'),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets(
    '01 welcome',
    (t) => shot(t, '01_welcome', () => const WelcomeScreen()),
  );
  testWidgets(
    '02 login',
    (t) => shot(
      t,
      '02_login',
      () => const LoginScreen(),
      act: (t) => t.pump(const Duration(milliseconds: 1500)),
    ),
  );
  testWidgets(
    '03 home (shell)',
    (t) => shot(t, '03_home', () => const MainShell()),
  );
  testWidgets(
    '04 clients',
    (t) => shot(t, '04_clients', () => const ClientsScreen()),
  );
  testWidgets(
    '05 files',
    (t) => shot(t, '05_files', () => const FilesScreen()),
  );
  testWidgets(
    '06 tax file',
    (t) => shot(t, '06_taxfile', () => const FileScreen(fileId: 'f1')),
  );
  testWidgets(
    '07 tax tags',
    (t) => shot(t, '07_taxtags', () => const TaxTagsScreen(fileId: 'f3')),
  );
  testWidgets(
    '08 tax file edit',
    (t) =>
        shot(t, '08_taxfile_edit', () => const TaxFileEditScreen(fileId: 'f3')),
  );
  testWidgets(
    '09 forms',
    (t) => shot(t, '09_forms', () => const FormsScreen()),
  );
  testWidgets(
    '10 docs',
    (t) => shot(t, '10_docs', () => const DocsScreen(fileId: 'f1')),
  );
  testWidgets(
    '11 returns',
    (t) => shot(t, '11_returns', () => const ReturnsScreen(fileId: 'f1')),
  );
  testWidgets(
    '12 add form type',
    (t) =>
        shot(t, '12_addformtype', () => const AddFormTypeScreen(fileId: 'f1')),
  );
  testWidgets(
    '13 new file legal',
    (t) => shot(t, '13_newfile', () => const NewFileScreen(editFileId: 'f8')),
  );
  testWidgets(
    '14 legal file',
    (t) => shot(t, '14_legalfile', () => const FileScreen(fileId: 'f8')),
  );
  testWidgets('15 more', (t) => shot(t, '15_more', () => const MoreScreen()));
  testWidgets('16 team', (t) => shot(t, '16_team', () => const TeamScreen()));
  testWidgets(
    '17 about office',
    (t) => shot(t, '17_aboutoffice', () => const AboutOfficeScreen()),
  );
  testWidgets(
    '18 about app',
    (t) => shot(t, '18_aboutapp', () => const AboutAppScreen()),
  );
  testWidgets(
    '19 obligations',
    (t) => shot(t, '19_obligations', () => const ObligationsScreen()),
  );
  testWidgets(
    '20 holidays',
    (t) => shot(t, '20_holidays', () => const HolidaysScreen()),
  );
  testWidgets(
    '21 themes',
    (t) => shot(t, '21_themes', () => const ThemesScreen()),
  );
  testWidgets(
    '22 assigned tasks',
    (t) => shot(t, '22_assigned', () => const AssignedTasksScreen()),
  );
  testWidgets(
    '23 my tasks',
    (t) => shot(t, '23_mytasks', () => const MyTasksScreen(), user: 'm3'),
  );
  testWidgets(
    '24 urge',
    (t) => shot(t, '24_urge', () => const UrgeTaskScreen(taskId: 't1')),
  );
  testWidgets(
    '25 assign',
    (t) => shot(
      t,
      '25_assign',
      () => const AssignTaskScreen(fileId: 'f3', taskId: 't1'),
    ),
  );
  testWidgets(
    '26 home blue night',
    (t) => shot(
      t,
      '26_home_blue_night',
      () => const MainShell(),
      theme: 'blue_night',
    ),
  );
  // 1.34: «أزرق وأخضر» نهاري وليلي، وشاشة المظاهر أزواجاً.
  testWidgets(
    '26b home eta day',
    (t) => shot(t, '26b_home_eta_day', () => const MainShell(), theme: 'eta_day'),
  );
  testWidgets(
    '26c home eta night',
    (t) => shot(t, '26c_home_eta_night', () => const MainShell(), theme: 'eta_night'),
  );
  testWidgets('26d themes in day/night pairs, eta theme included', (t) async {
    await shot(t, '26d_themes_pairs', () => const ThemesScreen(), theme: 'eta_day', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      final ids = AppPalette.all.map((p) => p.id).toList();
      expect(ids, ['charcoal_day', 'charcoal_night', 'blue_day', 'blue_night', 'green_day', 'green_night', 'eta_day', 'eta_night', 'navy_day', 'navy_night']);
      expect(find.text('أزرق وأخضر · نهاري'), findsWidgets); // في الرأس وفي القائمة
      // النهاري يميناً وجنبه الليلي في نفس السطر
      final d = t.getCenter(find.text('فحمي · نهاري'));
      final n = t.getCenter(find.text('فحمي · ليلي'));
      expect(d.dy, n.dy);
      expect(d.dx > n.dx, isTrue);
      await t.scrollUntilVisible(find.text('أزرق وأخضر · ليلي'), 200, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets(
    '27 reports',
    (t) => shot(t, '27_reports', () => const ReportsScreen()),
  );
  testWidgets(
    '28 backup',
    (t) => shot(t, '28_backup', () => const BackupScreen()),
  );
  testWidgets(
    '30 client detail',
    (t) => shot(
      t,
      '30_client_detail',
      () => const ClientDetailScreen(clientId: 'c1'),
    ),
  );
  testWidgets(
    '31 new tax file',
    (t) => shot(t, '31_new_taxfile', () => const NewFileScreen(clientId: 'c2')),
  );
  testWidgets(
    '32 new tax file types',
    (t) => shot(
      t,
      '32_new_taxfile_types',
      () => const NewFileScreen(clientId: 'c2'),
      act: (t) async {
        await t.tap(find.text('قيمة مضافة'));
        await t.pump();
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    '33 file forms sections',
    (t) => shot(
      t,
      '33_file_forms',
      () => const FormsScreen(fileId: 'f1', standalone: true),
    ),
  );
  testWidgets(
    '34 add ruling',
    (t) => shot(
      t,
      '34_add_ruling',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind(
          'حكم أول درجة',
          60,
          category: kCatRuling,
          court: kCourtAdmin,
        ),
      ),
    ),
  );
  testWidgets(
    '35 add form types rulings',
    (t) => shot(
      t,
      '35_addformtype_rulings',
      () => const AddFormTypeScreen(fileId: 'f1', focus: kCatRuling),
    ),
  );
  testWidgets(
    '36 home scrolled',
    (t) => shot(
      t,
      '36_home_scrolled',
      () => const MainShell(),
      act: (t) async {
        await t.drag(find.byType(ListView).first, const Offset(0, -400));
        await t.pump(const Duration(milliseconds: 400));
      },
    ),
  );
  testWidgets(
    '38 home scrolling halfway',
    (t) => shot(
      t,
      '38_home_halfway',
      () => const MainShell(),
      act: (t) async {
        await t.drag(find.byType(ListView).first, const Offset(0, -38));
        await t.pump(const Duration(milliseconds: 400));
      },
    ),
  );
  testWidgets(
    '39 notifications owner',
    (t) => shot(
      t,
      '39_notifications',
      () => const MainShell(),
      act: (t) async {
        await t.tap(
          find
              .byWidgetPredicate(
                (w) =>
                    w is Tooltip && (w.message ?? '').startsWith('الإشعارات'),
              )
              .first,
        ); // العدد يتغير مع التاريخ
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    '40 home night toggle',
    (t) => shot(
      t,
      '40_home_night',
      () => const MainShell(),
      act: (t) async {
        await t.tap(find.byTooltip('الوضع الليلي').first);
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    '41 onboarding 1',
    (t) => shot(t, '41_onboarding1', () => const WelcomeScreen()),
  );
  testWidgets(
    '42 onboarding 3',
    (t) => shot(
      t,
      '42_onboarding3',
      () => const WelcomeScreen(),
      act: (t) async {
        await t.tap(find.text('التالي'));
        await t.pumpAndSettle();
        await t.tap(find.text('التالي'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '43 whats new',
    (t) => shot(t, '43_whatsnew', () => WhatsNewScreen(onDone: () {})),
  );
  testWidgets(
    '44 releases',
    (t) => shot(t, '44_releases', () => const ReleasesScreen()),
  );
  testWidgets(
    '45 guide owner',
    (t) => shot(t, '45_guide_owner', () => const GuideScreen()),
  );
  testWidgets(
    '46 guide staff',
    (t) => shot(
      t,
      '46_guide_staff',
      () => const GuideScreen(),
      user: 'm3',
      act: (t) async {
        await t.tap(find.text('الملفات'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '47 client form errors',
    (t) => shot(
      t,
      '47_client_errors',
      () => const ClientFormScreen(),
      act: (t) async {
        await t.tap(find.text('حفظ العميل'));
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    '48 new file errors',
    (t) => shot(
      t,
      '48_newfile_errors',
      () => const NewFileScreen(),
      act: (t) async {
        await t.tap(find.text('حفظ الملف'));
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    '49 form 19 locked',
    (t) => shot(
      t,
      '49_form19_locked',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind('نموذج 19 ضرائب', 30, taxType: 'أرباح تجارية'),
      ),
    ),
  );
  testWidgets(
    '50 form 8 locked on file without it',
    (t) => shot(
      t,
      '50_form8_locked',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind('نموذج 8 عقاري', 30, taxType: 'تصرفات عقارية'),
      ),
    ),
  );
  testWidgets(
    '51 payment form free tax',
    (t) => shot(
      t,
      '51_form3_free',
      () => AddFormScreen(fileId: 'f1', kind: FormKind('نموذج 3 سداد', 30)),
    ),
  );
  testWidgets(
    '52 payment form multi tax',
    (t) => shot(
      t,
      '52_form3_multi',
      () => AddFormScreen(fileId: 'f1', kind: FormKind('نموذج 3 سداد', 30)),
      act: (t) async {
        await t.longPress(find.text('قيمة مضافة'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('دمغة'));
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    '53 new free form kind fixed',
    (t) => shot(
      t,
      '53_newkind_fixed',
      () => Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => askNewKind(c, category: kCatForm),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      act: (t) async {
        await t.tap(find.text('open'));
        await t.pump(const Duration(milliseconds: 500));
        await t.ensureVisible(find.text('ثابت'));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('ثابت'));
        await t.pump(const Duration(milliseconds: 500));
        final k = find.text('كسب عمل', skipOffstage: false);
        if (k.evaluate().isNotEmpty) {
          await t.ensureVisible(k.last);
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(k.last);
        }
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    '54 delete file warning',
    (t) => shot(
      t,
      '54_delete_file_warn',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('حذف الملف').last);
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
      },
    ),
  );
  testWidgets(
    '55 delete client password',
    (t) => shot(
      t,
      '55_delete_client_pw',
      () => const ClientDetailScreen(clientId: 'c1'),
      act: (t) async {
        await t.tap(find.byTooltip('حذف العميل'));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('متابعة الحذف'));
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
        await t.enterText(find.byType(TextField).last, '000000');
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.text('تأكيد الحذف'));
        await t.pump(const Duration(milliseconds: 300));
        expect(
          find.text('كلمة المرور غير صحيحة، ولم يُحذف شيء'),
          findsOneWidget,
        );
      },
    ),
  );
  testWidgets(
    '57 delete file with password',
    (t) => shot(
      t,
      '57_file_deleted',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('حذف الملف').last);
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('متابعة الحذف'));
        await t.pump(const Duration(milliseconds: 1200));
        await t.enterText(find.byType(TextField).last, '123456');
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.text('تأكيد الحذف'));
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 500)),
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(find.text('الملف غير موجود'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '56 staff sees no delete',
    (t) => shot(
      t,
      '56_staff_file',
      () => const FileScreen(fileId: 'f1'),
      user: 'm3',
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('حذف الملف'), findsNothing);
        expect(find.byTooltip('تصدير الملف'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '58 archive blocked',
    (t) => shot(
      t,
      '58_archive_blocked',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('نقل إلى الأرشيف').last);
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('يوجد إجراءات غير منتهية'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '59 archive allowed',
    (t) => shot(
      t,
      '59_archive_ok',
      () => const FileScreen(fileId: 'f4'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('نقل إلى الأرشيف').last);
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('نقل الملف إلى الأرشيف؟'), findsOneWidget);
        await t.tap(find.text('نقل إلى الأرشيف').last);
        await t.pump(const Duration(milliseconds: 600));
        expect(find.text('مؤرشف · للعرض فقط'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '60 trash and restore',
    (t) => shot(
      t,
      '60_trash',
      () => const TrashScreen(),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(TrashScreen)),
          listen: false,
        );
        final f = s.file('f1')!;
        final forms = s.forms.where((x) => x.fileId == 'f1').length;
        unawaited(s.deleteOfficeFile(f));
        unawaited(s.deleteClient(s.client('c3')!));
        await t.pump(const Duration(milliseconds: 300));
        expect(s.file('f1'), isNull);
        expect(s.nextFileCode, greaterThan(f.code));
        expect(find.textContaining('ملف 0001'), findsOneWidget);
        await t.tap(find.text('استرجاع').last);
        await t.pump(const Duration(milliseconds: 300));
        expect(s.file('f1'), isNotNull);
        expect(s.forms.where((x) => x.fileId == 'f1').length, forms);
      },
    ),
  );
  testWidgets(
    't charcoal_day aboutoffice',
    (t) => shot(
      t,
      't_charcoal_day_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day aboutapp',
    (t) => shot(
      t,
      't_charcoal_day_aboutapp',
      () => const AboutAppScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day holidays',
    (t) => shot(
      t,
      't_charcoal_day_holidays',
      () => const HolidaysScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day login',
    (t) => shot(
      t,
      't_charcoal_day_login',
      () => const LoginScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day welcome',
    (t) => shot(
      t,
      't_charcoal_day_welcome',
      () => const WelcomeScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day more',
    (t) => shot(
      t,
      't_charcoal_day_more',
      () => const MoreScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_day trash',
    (t) => shot(
      t,
      't_charcoal_day_trash',
      () => const TrashScreen(),
      theme: 'charcoal_day',
    ),
  );
  testWidgets(
    't charcoal_night aboutoffice',
    (t) => shot(
      t,
      't_charcoal_night_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night aboutapp',
    (t) => shot(
      t,
      't_charcoal_night_aboutapp',
      () => const AboutAppScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night holidays',
    (t) => shot(
      t,
      't_charcoal_night_holidays',
      () => const HolidaysScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night login',
    (t) => shot(
      t,
      't_charcoal_night_login',
      () => const LoginScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night welcome',
    (t) => shot(
      t,
      't_charcoal_night_welcome',
      () => const WelcomeScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night more',
    (t) => shot(
      t,
      't_charcoal_night_more',
      () => const MoreScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't charcoal_night trash',
    (t) => shot(
      t,
      't_charcoal_night_trash',
      () => const TrashScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    't blue_day aboutoffice',
    (t) => shot(
      t,
      't_blue_day_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_day aboutapp',
    (t) => shot(
      t,
      't_blue_day_aboutapp',
      () => const AboutAppScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_day holidays',
    (t) => shot(
      t,
      't_blue_day_holidays',
      () => const HolidaysScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_day login',
    (t) => shot(
      t,
      't_blue_day_login',
      () => const LoginScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_day welcome',
    (t) => shot(
      t,
      't_blue_day_welcome',
      () => const WelcomeScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_day more',
    (t) =>
        shot(t, 't_blue_day_more', () => const MoreScreen(), theme: 'blue_day'),
  );
  testWidgets(
    't blue_day trash',
    (t) => shot(
      t,
      't_blue_day_trash',
      () => const TrashScreen(),
      theme: 'blue_day',
    ),
  );
  testWidgets(
    't blue_night aboutoffice',
    (t) => shot(
      t,
      't_blue_night_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night aboutapp',
    (t) => shot(
      t,
      't_blue_night_aboutapp',
      () => const AboutAppScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night holidays',
    (t) => shot(
      t,
      't_blue_night_holidays',
      () => const HolidaysScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night login',
    (t) => shot(
      t,
      't_blue_night_login',
      () => const LoginScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night welcome',
    (t) => shot(
      t,
      't_blue_night_welcome',
      () => const WelcomeScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night more',
    (t) => shot(
      t,
      't_blue_night_more',
      () => const MoreScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't blue_night trash',
    (t) => shot(
      t,
      't_blue_night_trash',
      () => const TrashScreen(),
      theme: 'blue_night',
    ),
  );
  testWidgets(
    't green_day aboutoffice',
    (t) => shot(
      t,
      't_green_day_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day aboutapp',
    (t) => shot(
      t,
      't_green_day_aboutapp',
      () => const AboutAppScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day holidays',
    (t) => shot(
      t,
      't_green_day_holidays',
      () => const HolidaysScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day login',
    (t) => shot(
      t,
      't_green_day_login',
      () => const LoginScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day welcome',
    (t) => shot(
      t,
      't_green_day_welcome',
      () => const WelcomeScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day more',
    (t) => shot(
      t,
      't_green_day_more',
      () => const MoreScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_day trash',
    (t) => shot(
      t,
      't_green_day_trash',
      () => const TrashScreen(),
      theme: 'green_day',
    ),
  );
  testWidgets(
    't green_night aboutoffice',
    (t) => shot(
      t,
      't_green_night_aboutoffice',
      () => const AboutOfficeScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night aboutapp',
    (t) => shot(
      t,
      't_green_night_aboutapp',
      () => const AboutAppScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night holidays',
    (t) => shot(
      t,
      't_green_night_holidays',
      () => const HolidaysScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night login',
    (t) => shot(
      t,
      't_green_night_login',
      () => const LoginScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night welcome',
    (t) => shot(
      t,
      't_green_night_welcome',
      () => const WelcomeScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night more',
    (t) => shot(
      t,
      't_green_night_more',
      () => const MoreScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    't green_night trash',
    (t) => shot(
      t,
      't_green_night_trash',
      () => const TrashScreen(),
      theme: 'green_night',
    ),
  );
  testWidgets(
    '61 payment form stamp always',
    (t) => shot(
      t,
      '61_form3_stamp',
      () => AddFormScreen(fileId: 'f5', kind: FormKind('نموذج 3 سداد', 30)),
      act: (t) async {
        expect(find.text('دمغة'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '62 update sheet',
    (t) => shot(
      t,
      '62_update_sheet',
      () => Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showUpdateSheet(
                c,
                UpdateInfo(
                  version: '0.1.4',
                  build: 5,
                  url: 'https://example.invalid/a.apk',
                  notes: [
                    'تحديث من داخل التطبيق',
                    'ضريبة الدمغة في نماذج السداد',
                  ],
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      act: (t) async {
        await t.tap(find.text('open'));
        await t.pump(const Duration(milliseconds: 600));
        expect(find.text('تحديث الآن'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '37 ruling detail final',
    (t) => shot(
      t,
      '37_supreme_ruling',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind(
          'حكم ثاني درجة',
          0,
          category: kCatRuling,
          court: kCourtSupreme,
        ),
      ),
    ),
  );
  testWidgets(
    '64 done toast',
    (t) => shot(
      t,
      '64_done_toast',
      () => Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => doneToast('تم حفظ النموذج', context: c),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      act: (t) async {
        await t.tap(find.text('open'));
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text('تم حفظ النموذج'), findsOneWidget);
      },
    ),
  );
  test('65 every action reports done', () async {
    final got = <String>[];
    SharedPreferences.setMockInitialValues({
      'firstOpenDone': true,
      'sessionUserId': 'm1',
    });
    final st = AppState(
      repository: LocalRepository(
        rootOverride: Directory.systemTemp.createTempSync('alsayeh_done'),
      ),
      demoMode: true,
    );
    await st.init();
    AppState.onDone = got.add;
    await st.saveClient(Client(id: 'ztest', name: 'عميل تجربة'));
    await st.saveHoliday(
      Holiday(id: 'hz', name: 'تجربة', date: DateTime(2030, 1, 1)),
    );
    await st.deleteHoliday(st.holidays.firstWhere((h) => h.id == 'hz'));
    AppState.onDone = null;
    expect(got, ['تم الحفظ', 'تم الحفظ', 'تم حذف الإجازة']);
  });
  testWidgets(
    '66 client form multi phones',
    (t) => shot(
      t,
      '66_client_form_full',
      () => const ClientFormScreen(clientId: 'c1'),
      act: (t) async {
        await t.tap(find.text('إضافة رقم آخر'));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('تليفون 3'), findsOneWidget);
        expect(find.text('رئيس مجلس إدارة'), findsOneWidget);
      },
    ),
  );
  test('67 client phones migrate', () {
    final old = Client.fromMap({'id': 'x', 'name': 'ع', 'phone': '0100'});
    expect(old.phones, ['0100']);
    final n = Client.fromMap(
      Client(
        id: 'y',
        name: 'ع',
        phones: ['1', '2'],
        email: 'a@b.co',
        role: 'وريث',
      ).toMap(),
    );
    expect(
      [n.phone, n.phones.length, n.email, n.role],
      ['1', 2, 'a@b.co', 'وريث'],
    );
  });
  testWidgets(
    '68 mic listening pulse',
    (t) => shot(
      t,
      '68_mic_live',
      () => Scaffold(
        body: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(scale: 3, child: const MicDot(live: false)),
              const SizedBox(width: 120),
              Transform.scale(scale: 3, child: const MicDot(live: true)),
            ],
          ),
        ),
      ),
      act: (t) async {
        await t.pump(const Duration(milliseconds: 500));
      },
    ),
  );
  testWidgets(
    '69 back goes one step: tabs and pages',
    (t) => shot(
      t,
      '69_back_one_step',
      () => const MainShell(),
      act: (t) async {
        await t.tap(find.text('العملاء').last);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('الملفات').last);
        await t.pump(const Duration(milliseconds: 400));
        expect(MainShellState.current!.index, 2);
        await t.binding.handlePopRoute();
        await t.pump(const Duration(milliseconds: 400));
        expect(
          MainShellState.current!.index,
          1,
          reason: 'back returns to the previous tab, not home',
        );
        await t.tap(
          find
              .descendant(
                of: find.byType(ClientsScreen),
                matching: find.text('شركة النور للتجارة'),
              )
              .first,
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(find.byType(ClientDetailScreen), findsOneWidget);
        await t.tap(
          find
              .descendant(
                of: find.byType(ClientDetailScreen),
                matching: find.text('0001'),
              )
              .first,
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(find.byType(FileScreen), findsOneWidget);
        final back = find
            .descendant(
              of: find.byType(FileScreen),
              matching: find.byTooltip('رجوع'),
            )
            .first;
        await t.tap(back);
        await t.pump(const Duration(milliseconds: 40));
        await t.tap(back, warnIfMissed: false);
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }
        expect(MainShellState.current!.index, 1);
        expect(find.byType(FileScreen), findsNothing);
        expect(
          find.byType(ClientDetailScreen),
          findsOneWidget,
          reason: 'double tap on back goes back one page only',
        );
      },
    ),
  );
  testWidgets('70 save button runs once on double tap', (t) async {
    var n = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(AppPalette.all.first),
        home: Scaffold(
          body: Center(
            child: PBtn(
              'حفظ',
              onTap: () async {
                n++;
                await Future<void>.delayed(const Duration(milliseconds: 300));
              },
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('حفظ'));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('حفظ'));
    await t.pump(const Duration(milliseconds: 400));
    expect(n, 1);
    await t.tap(find.text('حفظ'));
    await t.pump(const Duration(milliseconds: 400));
    expect(n, 2);
  });
  testWidgets(
    '71 splash new logo',
    (t) => shot(t, '71_splash', () => const SplashScreen()),
  );
  testWidgets(
    '72 login night new logo',
    (t) => shot(
      t,
      '72_login_night',
      () => const LoginScreen(),
      theme: 'charcoal_night',
    ),
  );
  testWidgets(
    '73 tax offices guide',
    (t) => shot(t, '73_tax_offices', () => const TaxOfficesScreen()),
  );
  testWidgets(
    '74 tax offices vat filter',
    (t) => shot(
      t,
      '74_tax_offices_vat',
      () => const TaxOfficesScreen(),
      act: (t) async {
        await t.tap(find.text('قيمة مضافة').first);
        await t.pump(const Duration(milliseconds: 300));
        expect(
          find.byType(OfficeCard),
          findsNWidgets(find.byType(OfficeCard).evaluate().length),
        );
      },
    ),
  );
  testWidgets(
    '75 file mamuriya pickers',
    (t) => shot(
      t,
      '75_file_mamuriya',
      () => const TaxFileEditScreen(fileId: 'f3'),
      act: (t) async {
        await t.scrollUntilVisible(
          find.text('مأمورية ضرائب القيمة المضافة'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('مأمورية ضرائب الدخل'), findsOneWidget);
        await t.tap(find.text('محرم بك ثان'));
        await t.pump(const Duration(milliseconds: 600));
        expect(find.text('لا يوجد'), findsOneWidget);
      },
    ),
  );
  test('76 offices seed counts', () {
    final l = seedTaxOffices();
    expect(
      [
        l.length,
        l.where((o) => o.kind == TaxOfficeKind.income).length,
        l.where((o) => o.kind == TaxOfficeKind.vat).length,
        l.where((o) => o.kind == TaxOfficeKind.combined).length,
      ],
      [35, 23, 11, 1],
    );
  });
  testWidgets(
    '77 exam 4 sap',
    (t) => shot(
      t,
      '77_exam4_sap',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind('نموذج 4 فحص', -1, category: kCatExam, examNotice: true),
      ),
      act: (t) async {
        expect(
          find.textContaining('موعد الفحص', findRichText: true),
          findsWidgets,
        );
        expect(
          find.text('تاريخ الصادر'),
          findsNothing,
          reason: 'sap: no separate receipt field',
        );
      },
    ),
  );
  testWidgets(
    '78 exam 4/3 paper',
    (t) => shot(
      t,
      '78_exam43_paper',
      () => AddFormScreen(
        fileId: 'f3',
        kind: FormKind('نموذج 4/3 فحص', -1, category: kCatExam),
      ),
      act: (t) async {
        await t.scrollUntilVisible(
          find.textContaining('تاريخ استلام الخطاب', findRichText: true).first,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await t.pump(const Duration(milliseconds: 300));
        expect(
          find.textContaining('مهلة توفير البيانات', findRichText: true),
          findsWidgets,
        );
      },
    ),
  );
  testWidgets(
    '79 file forms with exams',
    (t) => shot(t, '79_forms_exams', () => const FormsScreen(fileId: 'f1')),
  );
  testWidgets(
    '80 type picker exams',
    (t) => shot(
      t,
      '80_types_exam',
      () => const AddFormTypeScreen(fileId: 'f1', focus: kCatExam),
    ),
  );
  test('81 exam base date: sap from outgoing, paper from receipt', () {
    final a = TaxForm(
      id: 'a',
      fileId: 'f',
      category: kCatExam,
      name: 'x',
      days: 10,
      sap: true,
      noticeDate: DateTime(2026, 1, 1),
    );
    final b = TaxForm(
      id: 'b',
      fileId: 'f',
      category: kCatExam,
      name: 'x',
      days: 10,
      sap: false,
      noticeDate: DateTime(2026, 1, 1),
    );
    expect(
      [
        a.baseDateLabel,
        b.baseDateLabel,
        a.dueWord,
        TaxForm.fromMap((a..examNotice = true).toMap()).doneLabel,
      ],
      ['تاريخ الصادر', 'تاريخ استلام الخطاب', 'المهلة', 'تم الفحص'],
    );
  });
  testWidgets(
    '82 client roles: owner only for individual',
    (t) => shot(
      t,
      '82_client_roles',
      () => const ClientFormScreen(clientId: 'c1'),
      act: (t) async {
        await t.scrollUntilVisible(
          find.text('رئيس مجلس إدارة'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(find.text('رئيس مجلس إدارة'));
        await t.pump(const Duration(milliseconds: 600));
        expect(find.text('عضو منتدب'), findsOneWidget);
        expect(
          find.text('مالك'),
          findsNothing,
          reason: 'company client: no owner role',
        );
        expect(find.textContaining('إضافة مسمى جديد'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '63 decision has period',
    (t) => shot(
      t,
      '63_decision_period',
      () => AddFormScreen(
        fileId: 'f1',
        kind: FormKind('قرار لجنة الطعن', 30, category: kCatDecision),
      ),
      act: (t) async {
        await t.scrollUntilVisible(
          find.textContaining('الفترة'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(find.textContaining('الفترة'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '85 library empty',
    (t) => shot(t, '85_library', () => const LibraryScreen()),
  );
  testWidgets(
    '29 home green day staff',
    (t) => shot(
      t,
      '29_home_green_staff',
      () => const MainShell(),
      theme: 'green_day',
      user: 'm3',
    ),
  );
  test('83 final build: starts empty, then owner setup', () async {
    SharedPreferences.setMockInitialValues({'firstOpenDone': true});
    final dir = Directory.systemTemp.createTempSync('alsayeh_final');
    final st = AppState(
      repository: LocalRepository(rootOverride: dir),
      demoMode: false,
    );
    await st.init();
    expect(st.members, isEmpty);
    expect(st.clients, isEmpty);
    expect(st.needsSetup, isTrue);
    expect(
      await st.createOwner(
        name: 'إسلام السايح',
        phone: '0111105809',
        password: '123456',
      ),
      isNotNull,
    );
    expect(
      await st.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: '123',
      ),
      isNotNull,
    );
    expect(
      await st.createOwner(name: '', phone: kOwnerPhone, password: '123456'),
      isNotNull,
    );
    expect(
      await st.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: '123456',
      ),
      isNull,
    );
    expect(st.me?.role, Role.owner);
    expect(st.me?.phone, kOwnerPhone);
    expect(st.needsSetup, isFalse);
    expect(
      await st.createOwner(name: 'آخر', phone: kOwnerPhone, password: '654321'),
      isNotNull,
    );
    expect(st.login(kOwnerPhone, 'wrong1'), isNotNull);
    expect(st.login(kOwnerPhone, '123456'), isNull);
    // الحفظ دائم: جلسة جديدة على نفس المجلد تجد المالك ولا تُنشئ بيانات توضيحية.
    final again = AppState(
      repository: LocalRepository(rootOverride: dir),
      demoMode: false,
    );
    await again.init();
    expect(again.members.length, 1);
    expect(again.needsSetup, isFalse);
  });
  testWidgets(
    '84 owner setup screen',
    (t) => shot(t, '84_owner_setup', () => const OwnerSetupScreen(), user: ''),
  );

  // ---------------- 1.11 ----------------
  testWidgets(
    '86 file options menu',
    (t) => shot(
      t,
      '86_file_options',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('إسناد'), findsOneWidget);
        expect(find.byTooltip('تصدير الملف'), findsOneWidget);
        expect(find.text('حذف الملف'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '87 long name fully shown',
    (t) => shot(
      t,
      '87_file_long_name',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(FileScreen)),
          listen: false,
        );
        final f = s.file('f1')!
          ..title =
              'شركة الفجر للتجارة والتوزيع والاستيراد والتصدير ذات المسؤولية المحدودة';
        await t.runAsync(() => s.saveFile(f));
        await t.pump(const Duration(milliseconds: 300));
        final txtW = t.widget<Text>(find.text(f.title).first);
        expect(txtW.maxLines, 3);
      },
    ),
  );
  testWidgets(
    '88 form detail screen',
    (t) =>
        shot(t, '88_form_detail', () => const FormDetailScreen(formId: 'fm2')),
  );
  testWidgets(
    '89 form options',
    (t) => shot(
      t,
      '89_form_options',
      () => const FormDetailScreen(formId: 'fm1'),
      act: (t) async {
        await t.tap(find.byTooltip('خيارات'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('إسناد'), findsOneWidget);
        expect(find.text('حذف'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '90 assign from form',
    (t) => shot(
      t,
      '90_assign_from_form',
      () => const AssignTaskScreen(formId: 'fm1'),
      act: (t) async {
        expect(find.text('اتخاذ اللازم نحو الطعن'), findsWidgets);
        expect(find.text('بيانات نموذج 19 ضرائب'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '91 assign from exam form',
    (t) => shot(
      t,
      '91_assign_from_exam',
      () => const AssignTaskScreen(formId: 'fm6'),
      act: (t) async {
        final ctl = t
            .widgetList<TextField>(find.byType(TextField))
            .map((x) => x.controller?.text)
            .toList();
        expect(ctl, contains('تقديم المستندات'));
      },
    ),
  );
  testWidgets(
    '92 read-only form for staff',
    (t) => shot(
      t,
      '92_form_readonly',
      () => const FormDetailScreen(formId: 'fm1', readOnly: true),
      user: 'm3',
      act: (t) async {
        expect(find.byTooltip('خيارات'), findsNothing);
        expect(find.text('تعديل'), findsNothing);
        expect(find.textContaining('للاطلاع فقط'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '93 tax mail',
    (t) => shot(
      t,
      '93_tax_mail',
      () => const TaxMailScreen(),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(TaxMailScreen)),
          listen: false,
        );
        s.mailStatus = 'ok';
        final base = today().add(const Duration(hours: 13)); // ثابت طوال اليوم
        s.mailCheckedAt = base;
        s.officeEmail = 'office@example.com';
        s.mailSender = 'sender@example.com';
        s.mailMsgs = [
          MailMsg(
            id: '1',
            at: base.subtract(const Duration(hours: 3)),
            from: 'sender@example.com',
            to: 'info@example.com',
            subject: 'إخطار بنموذج',
            body: 'نص توضيحي لرسالة من المنظومة',
          ),
          MailMsg(
            id: '2',
            at: base.subtract(const Duration(days: 2)),
            from: 'sender@example.com',
            to: 'x@example.com',
            subject: 'رسالة لرقم تسجيل 345-678-912',
            body: 'نص توضيحي',
          ),
        ];
        s.notifyListeners();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('شركة النور للتجارة'), findsOneWidget);
        expect(find.text('مصنع الأمل للبلاستيك'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '94 mail not activated',
    (t) => shot(
      t,
      '94_mail_off',
      () => const TaxMailScreen(),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(TaxMailScreen)),
          listen: false,
        );
        s.mailStatus = 'off';
        s.notifyListeners();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('لم يُفعَّل بعد'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '95 client mail guide',
    (t) => shot(
      t,
      '95_client_mail_guide',
      () => const ClientMailGuideScreen(clientId: 'c1'),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(ClientMailGuideScreen)),
          listen: false,
        );
        s.officeEmail = 'office@example.com';
        s.mailCodes = [
          MailFwdCode(
            email: 'info@example.com',
            code: '123456789',
            at: DateTime.now(),
          ),
        ];
        s.notifyListeners();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('123456789'), findsOneWidget);
        expect(find.text('مربوط'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '96 mail link list',
    (t) => shot(t, '96_mail_link', () => const MailLinkScreen()),
  );
  testWidgets(
    '97 script guide',
    (t) => shot(t, '97_mail_script_guide', () => const MailScriptGuideScreen()),
  );
  testWidgets(
    '98 more grouped staff',
    (t) => shot(
      t,
      '98_more_staff',
      () => const MoreScreen(),
      user: 'm3',
      act: (t) async {
        // 1.19: بريد الضرائب يظهر للجميع افتراضياً (قراره 7)، و«الصلاحيات ولوحة التحكم» للمالك والمدير فقط.
        expect(find.text('بريد الضرائب'), findsOneWidget);
        expect(find.text('إدارة المكتب'), findsOneWidget);
        expect(
          find.text('الصلاحيات ولوحة التحكم', skipOffstage: false),
          findsNothing,
        );
        // 1.20: «صلاحياتي» لا تظهر لغير المالك ومدير المكتب.
        for (var i = 0; i < 12; i++) {
          if (find.text('تغيير كلمة المرور').evaluate().isNotEmpty) break;
          await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        expect(find.text('تغيير كلمة المرور'), findsOneWidget);
        expect(find.text('صلاحياتي', skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '99 more groups owner',
    (t) => shot(
      t,
      '99_more_owner',
      () => const MoreScreen(),
      act: (t) async {
        for (final g in [
          'العمل اليومي',
          'إدارة المكتب',
          'الحساب والمظهر',
          'المساعدة والتعريف',
          'بريد الضرائب',
          'الدخول بالبصمة',
          'الصلاحيات ولوحة التحكم',
        ]) {
          expect(find.textContaining('الوجه'), findsNothing);
          for (var i = 0; i < 12; i++) {
            if (find.text(g, skipOffstage: false).evaluate().isNotEmpty) break;
            await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
            await t.pumpAndSettle();
          }
          expect(find.text(g, skipOffstage: false), findsOneWidget);
        }
      },
    ),
  );
  testWidgets(
    '100 attachment delete warning',
    (t) => shot(
      t,
      '100_att_delete_warn',
      () => const FormDetailScreen(formId: 'fm1'),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(FormDetailScreen)),
          listen: false,
        );
        final f = s.forms.firstWhere((x) => x.id == 'fm1');
        await t.runAsync(
          () => s.addFormAttachments(f, [
            PickedDoc('عقد.pdf', Uint8List.fromList([1, 2, 3]), 'pdf')
              ..customName = 'عقد التوريد',
          ]),
        );
        await t.pump(const Duration(milliseconds: 300));
        await t.scrollUntilVisible(
          find.byTooltip('حذف عقد التوريد'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(find.byTooltip('حذف عقد التوريد'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('حذف المرفق؟'), findsOneWidget);
        expect(find.textContaining('البصمة، أو كلمة المرور'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '101 task with form data and mehla',
    (t) => shot(
      t,
      '101_assigned_mehla',
      () => const AssignedTasksScreen(),
      act: (t) async {
        final s = Provider.of<AppState>(
          t.element(find.byType(AssignedTasksScreen)),
          listen: false,
        );
        await t.runAsync(
          () => s.assignTask(
            TaskItem(
              id: 'tx',
              fileId: 'f1',
              formId: 'fm1',
              title: 'اتخاذ اللازم نحو الطعن',
              assigneeId: 'm3',
              assignedById: 'm1',
              due: DateTime.now().add(const Duration(days: 5)),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('بيانات نموذج 19 ضرائب'), findsWidgets);
        expect(
          find.text('زيادة المهلة'),
          findsNothing,
          reason: '1.12: الخيارات في زر واحد',
        );
        await t.tap(find.byTooltip('خيارات').first);
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        for (final x in [
          'زيادة المهلة',
          'تعديل المهلة',
          'استعجال',
          'إعادة الإسناد',
          'تنفيذ بنفسه',
        ]) {
          expect(find.text(x), findsWidgets);
        }
      },
    ),
  );
  testWidgets(
    '103 all tax types in form 3 even if file has one type',
    (t) => shot(
      t,
      '103_all_tax_types',
      () => AddFormScreen(
        fileId: 'f7',
        kind: FormKind('نموذج 3 سداد', 30, category: kCatForm),
      ),
      act: (t) async {
        // ملف 0007 مسجل فيه قيمة مضافة فقط، ومع ذلك تظهر كل الأنواع.
        for (final x in [
          'أرباح تجارية',
          'كسب عمل',
          'دمغة',
          'قيمة مضافة',
          'تصرفات عقارية',
          'نوع آخر',
        ]) {
          expect(find.text(x), findsWidgets, reason: x);
        }
      },
    ),
  );
  testWidgets(
    '104 all tax types in committee decision',
    (t) => shot(
      t,
      '104_decision_tax_types',
      () => AddFormScreen(
        fileId: 'f7',
        kind: FormKind('قرار لجنة طعن', 60, category: kCatDecision),
      ),
      act: (t) async {
        await t.scrollUntilVisible(
          find.text('نوع آخر'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('أرباح تجارية'), findsWidgets);
        expect(find.text('كسب عمل'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '105 forms: all forms by default, swipe right to next section',
    (t) => shot(
      t,
      '105_forms_swipe',
      () => const FormsScreen(),
      act: (t) async {
        expect(find.text('كل النماذج'), findsWidgets);
        expect(find.byType(FormCard), findsWidgets);
        expect(find.byType(PageView), findsOneWidget);
        await t.fling(find.byType(PageView), const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        await t.fling(find.byType(PageView), const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        final st = t.state(find.byType(FormsScreen)) as dynamic;
        expect(st.filter, 'أحكام المحاكم');
        // والعكس: السحب للجهة الأخرى يرجع صفحة.
        await t.fling(find.byType(PageView), const Offset(-300, 0), 1200);
        await t.pumpAndSettle();
        expect(st.filter, 'مواعيد تقترب');
        // الضغط على شريحة ينقل الصفحة نفسها.
        await t.tap(find.text('قرارات اللجان'));
        await t.pumpAndSettle();
        expect(st.filter, 'قرارات اللجان');
      },
    ),
  );
  testWidgets(
    '106 appeal on committee decision opens lawsuit screen',
    (t) => shot(
      t,
      '106_suit_screen',
      () => const FormDetailScreen(formId: 'fm2'),
      act: (t) async {
        await t.scrollUntilVisible(
          find.text('تم الطعن'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(find.text('تم الطعن'));
        await t.pumpAndSettle();
        expect(find.text('بيانات الدعوى'), findsWidgets);
        for (final x in [
          'رقم الدعوى',
          'السنة القضائية',
          'تاريخ إيداع عريضة الدعوى',
          'المحكمة المختصة',
          'رقم الدائرة',
          'تاريخ الجلسة',
          'ملاحظات',
        ]) {
          expect(find.text(x), findsWidgets, reason: x);
        }
      },
    ),
  );
  testWidgets(
    '107 lawsuit card on decision after appeal',
    (t) => shot(
      t,
      '107_suit_card',
      () => const FormDetailScreen(formId: 'fm2'),
      act: (t) async {
        final f = state.forms.firstWhere((x) => x.id == 'fm2')
          ..done = true
          ..suitNo = '1234'
          ..suitYear = '79'
          ..suitCourt = 'محكمة القضاء الإداري'
          ..suitCircuit = 'السابعة'
          ..suitHearing = DateTime.now().add(const Duration(days: 12));
        await t.runAsync(() => state.saveForm(f));
        await t.pump(const Duration(milliseconds: 300));
        await t.scrollUntilVisible(
          find.text('تعديل بيانات الدعوى'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('1234'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '108 visible export beside options on a form',
    (t) => shot(
      t,
      '108_form_export_btn',
      () => const FormDetailScreen(formId: 'fm2'),
      act: (t) async {
        expect(find.byTooltip('تصدير'), findsOneWidget);
        expect(find.byTooltip('خيارات'), findsOneWidget);
        await t.tap(find.byTooltip('تصدير'));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('PDF'), findsWidgets);
      },
    ),
  );
  final upd = UpdateInfo(
    version: '1.15',
    build: 15,
    url: 'https://example.invalid/a.apk',
    notes: ['ملاحظة'],
  );
  testWidgets(
    '109 update check screen: ready to install after download',
    (t) => shot(
      t,
      '109_update_ready',
      () {
        UpdateController.I.debugSet(UpdStage.ready, i: upd, g: 100, t: 100);
        addTearDown(() => UpdateController.I.debugSet(UpdStage.idle));
        return const AboutAppScreen();
      },
      act: (t) async {
        expect(find.byKey(const Key('update-ready')), findsOneWidget);
        expect(find.text('التحديث 1.15 جاهز للتثبيت'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '110 green strip while downloading in background',
    (t) => shot(
      t,
      '110_update_strip',
      () {
        UpdateController.I.debugSet(
          UpdStage.downloading,
          i: upd,
          g: 45,
          t: 100,
        );
        addTearDown(() => UpdateController.I.debugSet(UpdStage.idle));
        return const MainShell();
      },
      act: (t) async {
        expect(find.text('45%'), findsOneWidget);
        expect(find.textContaining('جاري تنزيل التحديث'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '111 update sheet is not closed by tapping outside',
    (t) => shot(
      t,
      '111_update_sheet_modal',
      () => const AboutAppScreen(),
      act: (t) async {
        UpdateController.I.debugSet(
          UpdStage.downloading,
          i: upd,
          g: 30,
          t: 100,
        );
        final ctx = t.element(find.byType(AboutAppScreen));
        unawaited(showUpdateSheet(ctx, upd));
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text('متابعة التحديث في الخلفية'), findsOneWidget);
        await t.tapAt(const Offset(200, 40));
        await t.pump(const Duration(milliseconds: 500));
        expect(find.text('متابعة التحديث في الخلفية'), findsOneWidget);
        UpdateController.I.debugSet(UpdStage.idle);
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    '112 one update indicator: sheet or bottom strip, never both',
    (t) => shot(
      t,
      '112_update_one_indicator',
      () {
        UpdateController.I.debugSet(
          UpdStage.downloading,
          i: upd,
          g: 40,
          t: 100,
        );
        addTearDown(() => UpdateController.I.debugSet(UpdStage.idle));
        return const MainShell();
      },
      act: (t) async {
        final strip = find.textContaining('في الخلفية', skipOffstage: false);
        expect(find.text('40%'), findsOneWidget);
        unawaited(showUpdateSheet(t.element(find.byType(MainShell)), upd));
        await t.pumpAndSettle();
        // النافذة مفتوحة: مؤشرها فقط، والشريط السفلي مختفٍ.
        expect(find.text('40%'), findsNothing);
        expect(find.text('متابعة التحديث في الخلفية'), findsOneWidget);
        await t.tap(find.text('متابعة التحديث في الخلفية'));
        await t.pumpAndSettle();
        expect(find.text('متابعة التحديث في الخلفية'), findsNothing);
        expect(find.text('40%'), findsOneWidget);
        // الضغط على الشريط يرجع النافذة ويخفيه.
        await t.tap(find.text('40%'));
        await t.pumpAndSettle();
        expect(find.text('متابعة التحديث في الخلفية'), findsOneWidget);
        expect(find.text('40%'), findsNothing);
        expect(strip, findsWidgets);
      },
    ),
  );
  testWidgets(
    '113 bottom tabs do not swipe; forms sections do',
    (t) => shot(
      t,
      '113_tabs_no_swipe',
      () => const MainShell(),
      act: (t) async {
        final sh = MainShellState.current!;
        expect(sh.index, 0);
        await t.fling(find.byType(HomeScreen), const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        expect(
          sh.index,
          0,
          reason: 'السحب لا ينقل بين تبويبات الشريط السفلي (1.18)',
        );
        sh.select(3);
        await t.pumpAndSettle();
        final forms = find.descendant(
          of: find.byType(FormsScreen),
          matching: find.byType(PageView),
        );
        await t.fling(forms, const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        expect(sh.index, 3);
        expect(
          t
              .widget<FilterChips>(
                find.descendant(
                  of: find.byType(FormsScreen),
                  matching: find.byType(FilterChips),
                ),
              )
              .selected,
          'مواعيد تقترب',
        );
        await t.fling(forms, const Offset(-300, 0), 1200);
        await t.pumpAndSettle();
        await t.drag(forms, const Offset(-320, 0));
        await t.pumpAndSettle();
        expect(sh.index, 3, reason: 'عند أول قسم لا ينتقل لتبويب آخر');
        await t.tap(find.text('الملفات').last);
        await t.pump(const Duration(milliseconds: 300));
        expect(sh.index, 2);
      },
    ),
  );
  testWidgets(
    '114 library: colored Word/PDF icons and page flip between sections',
    (t) => shot(
      t,
      '114_library_pages',
      () {
        state.attachments.addAll([
          Attachment(
            id: 'lw',
            fileId: kLibraryId,
            name: 'مذكرة Word',
            mime: 'word',
            localPath: '/x/a.docx',
            category: 'كتب دورية',
          ),
          Attachment(
            id: 'lp',
            fileId: kLibraryId,
            name: 'تعليمات PDF',
            mime: 'pdf',
            localPath: '/x/b.pdf',
            category: 'تعليمات تنفيذية',
          ),
        ]);
        return const LibraryScreen();
      },
      act: (t) async {
        expect(find.byType(PageView), findsOneWidget);
        final icons = t
            .widgetList<AppIcon>(
              find.byWidgetPredicate((w) => w is AppIcon && w.name == 'doc'),
            )
            .toList();
        expect(
          icons.any((w) => w.color == kWordBlue),
          isTrue,
          reason: 'Word أزرق',
        );
        expect(
          icons.any((w) => w.color != kWordBlue),
          isTrue,
          reason: 'PDF أحمر',
        );
        await t.fling(find.byType(PageView), const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        expect(
          t.widget<FilterChips>(find.byType(FilterChips)).selected,
          'كتب دورية',
        );
      },
    ),
  );
  testWidgets(
    '115 tax offices and clients flip sections by swipe',
    (t) => shot(
      t,
      '115_offices_swipe',
      () => const TaxOfficesScreen(),
      act: (t) async {
        await t.fling(find.byType(PageView), const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        expect(t.widget<FilterChips>(find.byType(FilterChips)).selected, 'دخل');
        await t.tap(find.text('مدمجة'));
        await t.pumpAndSettle();
        expect(
          t.widget<FilterChips>(find.byType(FilterChips)).selected,
          'مدمجة',
        );
      },
    ),
  );
  testWidgets(
    '116 inside a tab, its sections flip before moving to the next tab',
    (t) => shot(
      t,
      '116_clients_sections',
      () => const MainShell(),
      act: (t) async {
        final sh = MainShellState.current!;
        sh.select(1);
        await t.pumpAndSettle();
        final inner = find.descendant(
          of: find.byType(ClientsScreen),
          matching: find.byType(PageView),
        );
        await t.fling(inner, const Offset(300, 0), 1200);
        await t.pumpAndSettle();
        expect(sh.index, 1);
        expect(
          t
              .widget<FilterChips>(
                find.descendant(
                  of: find.byType(ClientsScreen),
                  matching: find.byType(FilterChips),
                ),
              )
              .selected,
          'شركات',
        );
      },
    ),
  );
  testWidgets(
    '117 swiping on any of the five bottom tabs never changes the tab',
    (t) => shot(
      t,
      '117_no_tab_swipe_all',
      () => const MainShell(),
      act: (t) async {
        final sh = MainShellState.current!;
        final screens = [
          HomeScreen,
          ClientsScreen,
          FilesScreen,
          FormsScreen,
          MoreScreen,
        ];
        for (var i = 0; i < 5; i++) {
          sh.select(i);
          await t.pumpAndSettle();
          // سحب قوي في الاتجاهين، مرات متتالية، لتجاوز أطراف أي أقسام داخلية.
          for (final dx in [
            300.0,
            300.0,
            300.0,
            300.0,
            300.0,
            300.0,
            -300.0,
            -300.0,
            -300.0,
            -300.0,
            -300.0,
            -300.0,
            -300.0,
          ]) {
            await t.fling(
              find.byType(screens[i]),
              Offset(dx, 0),
              1500,
              warnIfMissed: false,
            );
            await t.pumpAndSettle();
            expect(
              sh.index,
              i,
              reason: 'السحب على التبويب $i لا ينقل لتبويب آخر',
            );
          }
        }
      },
    ),
  );
  testWidgets(
    '102 assigned cards with options button',
    (t) => shot(
      t,
      '102_assigned_options_btn',
      () => const AssignedTasksScreen(),
      act: (t) async {
        // 1.36: زر الخيارات ثلاث نقاط فقط، بلا كلمة «خيارات».
        expect(find.byTooltip('خيارات'), findsWidgets);
        expect(find.text('خيارات'), findsNothing);
      },
    ),
  );

  testWidgets(
    '118 permissions panel: members with progress',
    (t) => shot(
      t,
      '118_perms_panel',
      () => const PermissionsPanelScreen(),
      act: (t) async {
        expect(find.text('الصلاحيات ولوحة التحكم'), findsOneWidget);
        expect(find.text('المالك · كل الصلاحيات دائماً'), findsOneWidget);
        expect(
          find.textContaining('من ${kAllPerms.length} صلاحية'),
          findsWidgets,
        );
      },
    ),
  );
  testWidgets(
    '119 member perms grid: tapping delete turns view on, save count',
    (t) => shot(
      t,
      '119_member_perms',
      () => const MemberPermsScreen(memberId: 'm4'),
      act: (t) async {
        expect(find.text('صلاحيات محمود حسن'), findsOneWidget);
        expect(find.text('لا تغييرات'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('perm-clients.delete')));
        await t.pumpAndSettle();
        expect(find.textContaining('حفظ · تغيير واحد'), findsOneWidget);
        await t.tap(find.textContaining('حفظ · تغيير واحد'));
        await t.pumpAndSettle();
        // 1.36: تنبيه بالآثار قبل الحفظ (ما يُضاف ومن يتأثر وهل يمكن التراجع).
        expect(find.text('حفظ الصلاحيات؟'), findsOneWidget);
        expect(find.textContaining('تُضاف'), findsOneWidget);
        expect(find.textContaining('من يتأثر'), findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/119b_perms_save_impact.png'),
        );
        await t.tap(find.text('حفظ').last);
        await t.pumpAndSettle();
        expect(
          effectivePerms(state.member('m4')!).contains('clients.delete'),
          isTrue,
        );
      },
    ),
  );
  testWidgets(
    '120 confidential sheet with viewers',
    (t) => shot(
      t,
      '120_confidential',
      () => const FileScreen(fileId: 'f1'),
      act: (t) async {
        unawaited(
          showConfidentialSheet(
            t.element(find.byType(FileScreen)),
            state.file('f1')!,
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('confidential-switch')));
        await t.pumpAndSettle();
        expect(find.text('من يرى هذا الملف'), findsOneWidget);
        // من عنده مهمة مفتوحة على الملف مختار مسبقاً حتى لا تختفي مهمته.
        expect(find.byKey(const ValueKey('viewer-m4')), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '121 staff without delete: no delete or archive in file options, no confidential',
    (t) => shot(
      t,
      '121_staff_file_options',
      () => const FileScreen(fileId: 'f2'),
      user: 'm3',
      act: (t) async {
        await t.tap(find.byType(OptionsBtn).first);
        await t.pumpAndSettle();
        expect(find.text('حذف الملف'), findsNothing);
        expect(find.text('نقل إلى الأرشيف'), findsNothing);
        expect(find.text('جعل الملف سرياً'), findsNothing);
      },
    ),
  );
  Future<void> rebuildWithPerms(WidgetTester t, List<String> perms) async {
    state.me!.perms = perms;
    await t.pumpWidget(
      app(KeyedSubtree(key: UniqueKey(), child: const MainShell())),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    '123 home without quick actions has no empty gap',
    (t) => shot(
      t,
      '123_home_staff_no_actions',
      () => const MainShell(),
      user: 'm3',
      act: (t) async {
        await rebuildWithPerms(t, [
          'clients.view',
          'taxFiles.view',
          'forms.view',
        ]);
        for (final l in [
          'عميل جديد',
          'ملف جديد',
          'إضافة مستند',
          'تسجيل نموذج',
        ]) {
          expect(find.text(l), findsNothing);
        }
        // أول عنوان تحت بطاقات الأرقام مباشرة، بلا مكان محجوز للأزرار.
        final stats = t.getRect(find.text('ملف نشط'));
        final title = t.getRect(find.text('مواعيد تقترب'));
        expect(title.top - stats.bottom, lessThan(70));
      },
    ),
  );
  testWidgets(
    '124 home with one quick action keeps tile size and centers it',
    (t) => shot(
      t,
      '124_home_staff_one_action',
      () => const MainShell(),
      user: 'm3',
      act: (t) async {
        await rebuildWithPerms(t, ['clients.view', 'clients.add']);
        expect(find.text('عميل جديد'), findsOneWidget);
        expect(find.text('ملف جديد'), findsNothing);
        final tile = t.getRect(
          find
              .ancestor(
                of: find.text('عميل جديد'),
                matching: find.byType(Tooltip),
              )
              .first,
        );
        // نفس عرض الزر مع الأربعة أزرار (ربع العرض تقريباً)، وفي المنتصف.
        expect(tile.width, lessThan(100));
        expect((tile.center.dx - 195).abs(), lessThan(3));
        final title = t.getRect(find.text('مواعيد تقترب'));
        expect(title.top, greaterThan(tile.bottom));
      },
    ),
  );

  // ---------------- 1.21 ----------------
  Future<void> seed121(WidgetTester t) async {
    await t.runAsync(() async {
      final b = state.forms.firstWhere((x) => x.id == 'fm1');
      b.impact = '500,000';
      await state.saveForm(b);
      await state.saveForm(
        TaxForm(
          id: 'dx1',
          fileId: 'f1',
          category: kCatDecision,
          name: 'قرار لجنة داخلية',
          days: 0,
          taxType: 'أرباح تجارية',
          noticeDate: today().subtract(const Duration(days: 5)),
          issueDate: today().subtract(const Duration(days: 6)),
          periodFrom: b.periodFrom,
          periodTo: b.periodTo,
          impact: '320000',
        ),
      );
      final d = DebtCase(
        id: 'd1',
        fileId: 'f1',
        amount: '120000',
        taxType: 'قيمة مضافة',
        period: '2022',
      );
      d.seizures.add(
        Seizure(
          id: 'z1',
          no: '415',
          kind: 'تحت يد الغير (البنك)',
          date: today().subtract(const Duration(days: 40)),
        ),
      );
      d.installments = AppState.splitInstallments(
        120000,
        6,
        today().subtract(const Duration(days: 20)),
      );
      d.installments.first.paidAt = today().subtract(const Duration(days: 19));
      d.installments.first.paidBy = 'm1';
      await state.saveDebt(d);
      final x = await state.logContact('c1', 'call', '01000001001');
      await state.setContactNote(x!, 'اتفقنا على تسليم المستندات الأحد');
      await state.logContact('c1', 'whatsapp', '01000001011');
    });
    await t.pumpAndSettle();
  }

  testWidgets(
    '125 client: position report button, savings and contact log',
    (t) => shot(
      t,
      '125_client_contacts',
      () => const ClientDetailScreen(clientId: 'c1'),
      act: (t) async {
        await seed121(t);
        expect(find.byTooltip('تقرير الموقف الضريبي'), findsOneWidget);
        for (var i = 0; i < 8; i++) {
          if (find.text('سجل التواصل').evaluate().isNotEmpty) break;
          await t.drag(find.byType(Scrollable).first, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        expect(find.text('سجل التواصل'), findsOneWidget);
        expect(find.text('اتفقنا على تسليم المستندات الأحد'), findsOneWidget);
        expect(find.textContaining('180,000 جنيه'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '126 file timeline',
    (t) => shot(
      t,
      '126_timeline',
      () => const TimelineScreen(fileId: 'f1'),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(
            KeyedSubtree(
              key: UniqueKey(),
              child: const TimelineScreen(fileId: 'f1'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('الخط الزمني'), findsOneWidget);
        expect(find.text('نموذج 19 ضرائب'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '127 debt detail: seizures and installments',
    (t) => shot(
      t,
      '127_debt_detail',
      () => const DebtDetailScreen(debtId: 'd1'),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(
            KeyedSubtree(
              key: UniqueKey(),
              child: const DebtDetailScreen(debtId: 'd1'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('محضر حجز رقم 415'), findsOneWidget);
        expect(find.text('رفع الحجز'), findsOneWidget);
        expect(find.text('تم السداد'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '128 collection list',
    (t) => shot(
      t,
      '128_debts',
      () => const DebtsScreen(),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(KeyedSubtree(key: UniqueKey(), child: const DebtsScreen())),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('120,000 جنيه'), findsWidgets);
        expect(find.textContaining('القسط القادم'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '129 savings screen',
    (t) => shot(
      t,
      '129_savings',
      () => const SavingsScreen(),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(KeyedSubtree(key: UniqueKey(), child: const SavingsScreen())),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('180,000 جنيه'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '130 weekly summary',
    (t) => shot(
      t,
      '130_weekly',
      () => const WeeklySummaryScreen(),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(
            KeyedSubtree(key: UniqueKey(), child: const WeeklySummaryScreen()),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('المتأخر'), findsOneWidget);
        expect(find.text('إنجاز كل عضو'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '131 home owner: savings card and add-to-calendar on appointments',
    (t) => shot(
      t,
      '131_home_owner_121',
      () => const MainShell(),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(KeyedSubtree(key: UniqueKey(), child: const MainShell())),
        );
        await t.pumpAndSettle();
        expect(find.text('ما وفّره المكتب للعملاء'), findsOneWidget);
        expect(find.byTooltip('أضف لتقويمي'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '132 form detail has add-to-calendar',
    (t) => shot(
      t,
      '132_form_calendar',
      () => const FormDetailScreen(formId: 'fm1'),
      act: (t) async {
        expect(find.text('أضف لتقويمي'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '133 installment plan preview',
    (t) => shot(
      t,
      '133_installments',
      () => const InstallmentPlanScreen(debtId: 'd1'),
      act: (t) async {
        await seed121(t);
        await t.pumpWidget(
          app(
            KeyedSubtree(
              key: UniqueKey(),
              child: const InstallmentPlanScreen(debtId: 'd1'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('جدول التقسيط'), findsOneWidget);
        expect(find.textContaining('الأقساط المسددة (1)'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '134 staff: no collection, no client report, contact log still shown',
    (t) => shot(
      t,
      '134_staff_client',
      () => const ClientDetailScreen(clientId: 'c1'),
      user: 'm3',
      act: (t) async {
        expect(find.byTooltip('تقرير الموقف الضريبي'), findsNothing);
        await t.pumpWidget(
          app(KeyedSubtree(key: UniqueKey(), child: const MoreScreen())),
        );
        await t.pumpAndSettle();
        expect(find.text('الحجز والتحصيل', skipOffstage: false), findsNothing);
        expect(find.text('الملخص الأسبوعي', skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '135 options: row titles never wrap (largest font), no explanation lines',
    (t) => shot(
      t,
      '135_more_titles',
      () => const MoreScreen(),
      act: (t) async {
        await t.pumpWidget(
          app(
            Builder(
              builder: (c) => MediaQuery(
                data: MediaQuery.of(c).copyWith(
                  textScaler: TextScaler.linear(AppState.fontScales.last),
                ),
                child: KeyedSubtree(
                  key: UniqueKey(),
                  child: const MoreScreen(),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.text('صلاحيات كل عضو والملفات السرية', skipOffstage: false),
          findsNothing,
        );
        expect(
          find.textContaining('كل خميس 10 مساءً', skipOffstage: false),
          findsNothing,
        );
        final one = t
            .getSize(find.text('التقارير', skipOffstage: false))
            .height;
        for (final title in [
          'الملخص الأسبوعي',
          'الصلاحيات ولوحة التحكم',
          'المكتبة الضريبية والقانونية',
          'التزامات الإقرارات',
          'الحجز والتحصيل',
          'سلة المهملات',
          'الإجازات الرسمية',
        ]) {
          final h = t.getSize(find.text(title, skipOffstage: false)).height;
          expect(h, lessThan(one * 1.5), reason: title);
        }
        await t.ensureVisible(find.text('الملخص الأسبوعي'));
        await t.pumpAndSettle();
      },
    ),
  );
  Future<void> leaveAndReturn(WidgetTester t) async {
    for (final st in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    await t.pumpAndSettle();
  }

  testWidgets(
    '136 contact: nothing logged on tap; asked on return; logged on «تم» with note',
    (t) => shot(
      t,
      '136_contact_ask',
      () => const ContactAskHost(child: ClientDetailScreen(clientId: 'c1')),
      act: (t) async {
        final before = state.contactsOf('c1').length;
        state.startContact('c1', 'whatsapp', state.client('c1')!.phone);
        expect(state.contactsOf('c1').length, before);
        await leaveAndReturn(t);
        expect(find.text('هل تم التواصل؟'), findsOneWidget);
        await t.enterText(find.byType(TextField).last, 'اتفقنا على موعد');
        await t.pump();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/136a_contact_ask_sheet.png'),
        );
        await t.tap(find.text('تم'));
        await t.pumpAndSettle();
        final list = state.contactsOf('c1');
        expect(list.length, before + 1);
        expect(list.first.note, 'اتفقنا على موعد');
        expect(list.first.kind, 'whatsapp');
        expect(state.pendingContact, isNull);
      },
    ),
  );
  testWidgets(
    '137 contact: «لم يتم» logs nothing; delete asks then removes',
    (t) => shot(
      t,
      '137_contact_delete',
      () => const ContactAskHost(child: ClientDetailScreen(clientId: 'c1')),
      act: (t) async {
        final before = state.contactsOf('c1').length;
        state.startContact('c1', 'call', state.client('c1')!.phone);
        await leaveAndReturn(t);
        await t.tap(find.text('لم يتم'));
        await t.pumpAndSettle();
        expect(state.contactsOf('c1').length, before);
        // بلا خروج من التطبيق لا يظهر السؤال (فتح الاتصال فشل مثلاً).
        state.startContact('c1', 'call', '0100');
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(find.text('هل تم التواصل؟'), findsNothing);
        state.pendingContact = null;
        await t.runAsync(
          () => state.logContact('c1', 'call', '0100', note: 'لم يرد'),
        );
        await t.pumpAndSettle();
        final n = state.contactsOf('c1').length;
        final del = find.byTooltip('حذف التواصل', skipOffstage: false).first;
        await t.ensureVisible(del);
        await t.pumpAndSettle();
        await t.tap(del);
        await t.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/137a_contact_delete_confirm.png'),
        );
        expect(find.text('حذف هذا التواصل؟'), findsOneWidget);
        await t.tap(find.text('حذف').last);
        await t.pumpAndSettle();
        expect(state.contactsOf('c1').length, n - 1);
      },
    ),
  );

  // ---------- 1.23: قوالب الطلبات ----------
  testWidgets(
    '138 request templates: side menu item, guide line, all templates',
    (t) => shot(
      t,
      '138_request_templates',
      () => const RequestTemplatesScreen(),
      act: (t) async {
        expect(find.text(kTemplatesGuide), findsOneWidget);
        expect(find.byTooltip('إضافة نموذج'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/138a_templates_list.png'));
        expect(state.requestTemplates.length, 23);
        expect(find.textContaining('القانون رقم 152 لسنة 2026'), findsOneWidget);
        await t.scrollUntilVisible(find.text('صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد'), 300);
        expect(find.text('صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد'), findsOneWidget);
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: const MoreScreen())));
        await t.pumpAndSettle();
        expect(find.text('قوالب الطلبات', skipOffstage: false), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '139 dispute request: autofill from the file, editable, saved with PDF and Word',
    (t) => shot(
      t,
      '139_request_fill_dispute',
      () => const RequestFillScreen(templateId: kDisputeId, fileId: 'f1'),
      act: (t) async {
        // من الملف: الاسم ورقم التسجيل والنشاط، ومربعات نوع الضريبة حسب الكيان، والمراسلة = عنوان النشاط.
        expect(find.text('شركة النور للتجارة'), findsWidgets);
        expect(find.text('123456789'), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/139c_fill_top.png'));
        final v = state.requestAutofill(state.templateDef(kDisputeId)!, state.file('f1'));
        expect(v['signerName'], kDefaultSignerName);
        expect(v['signerRole'], kDefaultSignerRole);
        // 1.25: نوع الضريبة لا يُعلَّم تلقائياً؛ يختاره العضو نوعاً أو أكثر
        expect(v['taxTypes'], isNull);
        expect(v['mailAddress'], 'الإسكندرية');
        // الحفظ: طلب في «الطلبات المقدمة» وملفا PDF وWord باسم الطلب في مستندات الملف.
        final before = state.attachments.length;
        final r = await t.runAsync(() => state.saveRequest(
              def: state.templateDef(kDisputeId)!,
              values: {...v, 'tax': '125000'},
              title: 'طلب إنهاء منازعة 2020',
              f: state.file('f1'),
            ));
        expect(r, isNotNull);
        // 1.26: الطلب يُسجَّل أولاً بلا ملفات، ثم يُلحق PDF وWord
        expect(state.attachments.length, before);
        expect(r!.pdfId, isEmpty);
        await t.runAsync(() => state.attachRequestFiles(
              r,
              () async => (Uint8List.fromList([37, 80, 68, 70]), Uint8List.fromList([80, 75, 3, 4])),
            ));
        expect(r.pdfId, isNotEmpty);
        expect(r.wordId, isNotEmpty);
        expect(state.requestFilesPending, isEmpty);
        expect(state.attachments.length, before + 2);
        expect(state.attachments.where((a) => a.name == 'طلب إنهاء منازعة 2020').map((a) => a.mime).toSet(), {'pdf', 'word'});
        expect(state.requestsOf('f1').single.status, ReqStatus.submitted);
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: const FileScreen(fileId: 'f1'))));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.text('طلب إنهاء منازعة 2020'), 300);
        expect(find.text('الطلبات المقدمة'), findsOneWidget);
        expect(find.text('مقدَّم'), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/139a_file_requests.png'));
        await t.tap(find.text('طلب إنهاء منازعة 2020'));
        await t.pumpAndSettle();
        await t.tap(find.text('قيد الدراسة'));
        await t.pumpAndSettle();
        expect(state.requestsOf('f1').single.status, ReqStatus.reviewing);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/139b_request_detail.png'));
      },
    ),
  );
  testWidgets(
    '140 registration number not found: a new file without a client opens from the request',
    (t) => shot(
      t,
      '140_request_new_file',
      () => const RequestFillScreen(templateId: 'eta-1-accounts'),
      act: (t) async {
        expect(find.textContaining('يُفتح ملف ضريبي جديد'), findsOneWidget);
        final n = state.files.length;
        final r = await t.runAsync(() => state.saveRequest(
              def: state.templateDef('eta-1-accounts')!,
              values: {'taxpayer': 'شركة تجريبية جديدة', 'regNo': '999888777', 'office': 'المنشية'},
              title: 'طلب شهادة الموقف الضريبي',
            ));
        expect(state.files.length, n + 1);
        final f = state.file(r!.fileId)!;
        expect(f.title, 'شركة تجريبية جديدة');
        expect(f.regNo, '999888777');
        expect(f.clientIds, isEmpty);
        expect(state.requestsOf(f.id).length, 1);
      },
    ),
  );
  testWidgets(
    '141 appeal petition: form type list with «إضافة جديد», title follows the type',
    (t) => shot(
      t,
      '141_request_fill_appeal',
      () => const RequestFillScreen(templateId: 'eta-1-appeal-petition', fileId: 'f2'),
      act: (t) async {
        // اختيار رقم النموذج يغيّر اسم الطلب (1.25: بعد بيانات الممول في الترتيب الموحد).
        await t.scrollUntilVisible(find.text('على النموذج رقم'), 300, scrollable: find.byType(Scrollable).first);
        await t.tap(find.text('اختر').first);
        await t.pumpAndSettle();
        await t.tap(find.text('19 ض').last);
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.text('اسم الطلب'), -300, scrollable: find.byType(Scrollable).first);
        expect(find.text('صحيفة طعن على نموذج 19 ض'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/141a_appeal_type_chosen.png'));
        // 1.31: صحيفة الطعن كما في الموسوعة: خانة حرة واحدة لأسباب الطعن، و«توكيل رقم» في كتلة التوقيع
        await t.scrollUntilVisible(find.text('أوجه الخلاف / أسباب الطعن'), 400, scrollable: find.byType(Scrollable).first);
        expect(find.text('أوجه الخلاف / أسباب الطعن'), findsOneWidget);
        expect(find.text('ثالثاً: الطلبات'), findsNothing);
        await t.scrollUntilVisible(find.text('توكيل رقم'), 300, scrollable: find.byType(Scrollable).first);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/141b_appeal_sections.png'));
        expect(state.appealFormTypes, ['19 ض', '38 مرتبات', '19 دمغة', '15 قيمة مضافة', '8 عقاري', '5 تحصيل جبري']);
        await t.runAsync(() => state.addAppealFormType('7 جديد'));
        expect(state.appealFormTypes.last, '7 جديد');
        final v = state.requestAutofill(state.templateDef('eta-1-appeal-petition')!, state.file('f2'));
        expect(v['taxType'], 'ضريبة الدخل');
        expect(v['entity'], 'فردي');
        expect(v['office'], 'المنتزه أول');
      },
    ),
  );
  testWidgets(
    '142 staff without the permission: no templates item, no requests section',
    (t) => shot(
      t,
      '142_staff_no_requests',
      () => const MoreScreen(),
      user: 'm3',
      act: (t) async {
        expect(find.text('قوالب الطلبات', skipOffstage: false), findsNothing);
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: const FileScreen(fileId: 'f1'))));
        await t.pumpAndSettle();
        expect(find.text('الطلبات المقدمة', skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '143 dispute law number is editable; the rest stays fixed',
    (t) => shot(
      t,
      '143_dispute_law',
      () => const RequestTemplatesScreen(),
      act: (t) async {
        await t.runAsync(() => state.setDisputeLaw('200', '2030'));
        await t.pumpAndSettle();
        expect(find.textContaining('القانون رقم 200 لسنة 2030'), findsOneWidget);
        expect(state.templateDef(kDisputeId)!.formNo, contains('200 لسنة 2030'));
      },
    ),
  );

  // ---------- 1.24 ----------
  testWidgets(
    '144 back from a template returns to the templates list, one step',
    (t) => shot(
      t,
      '144_back_to_templates',
      () => const MainShell(),
      act: (t) async {
        await t.tap(find.text('الخيارات').last);
        await t.pumpAndSettle();
        final item = find.text('قوالب الطلبات', skipOffstage: false);
        await t.ensureVisible(item.first);
        await t.pumpAndSettle();
        await t.tap(item.first);
        await t.pumpAndSettle();
        expect(find.text(kTemplatesGuide), findsOneWidget);
        // فتح ملء طلب من القائمة ثم الرجوع بزر الهيدر
        await t.tap(find.byTooltip('ملء الطلب').first);
        await t.pumpAndSettle();
        await t.tap(find.text('رقم التسجيل غير موجود في الملفات'));
        await t.pumpAndSettle();
        expect(find.text('حفظ في الملف'), findsOneWidget);
        await t.tap(find.byTooltip('رجوع').first);
        await t.pumpAndSettle();
        expect(find.text(kTemplatesGuide), findsOneWidget);
        // والرجوع بزر الموبايل
        await t.tap(find.byTooltip('ملء الطلب').first);
        await t.pumpAndSettle();
        await t.tap(find.text('رقم التسجيل غير موجود في الملفات'));
        await t.pumpAndSettle();
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text(kTemplatesGuide), findsOneWidget);
        // رجوع واحد آخر إلى الخيارات
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.text(kTemplatesGuide), findsNothing);
      },
    ),
  );

  testWidgets(
    '145 request without a file: choosing the taxpayer fills the reg no and data; digits only with a counter',
    (t) => shot(
      t,
      '145_request_taxpayer_autofill',
      () => const RequestFillScreen(templateId: 'eta-1-accounts'),
      act: (t) async {
        Finder fieldOf(String label) => find.descendant(
              of: find.ancestor(of: find.text(label), matching: find.byType(AppField)).first,
              matching: find.byType(EditableText),
            );
        // كتابة جزء من اسم ممول مسجل تُظهر اقتراحه؛ اختياره ينزل رقم التسجيل وبياناته
        await t.enterText(fieldOf('اسم الممول'), 'النور');
        await t.pumpAndSettle();
        expect(find.text('ممول مسجل؟ اختره لتنزل بياناته كلها'), findsOneWidget);
        expect(find.textContaining('· حد مساحتها في النموذج'), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/145a_taxpayer_suggestion.png'));
        await t.ensureVisible(find.textContaining('شركة النور للتجارة ·'));
        await t.pumpAndSettle();
        await t.tap(find.textContaining('شركة النور للتجارة ·'));
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).first, const Offset(0, 700));
        await t.pumpAndSettle();
        expect(find.text('123456789'), findsWidgets);
        expect(find.text('شركة النور للتجارة'), findsWidgets);
        expect(find.text('ممول مسجل؟ اختره لتنزل بياناته كلها'), findsNothing);
        // القومي: أرقام فقط بحد 14
        await t.scrollUntilVisible(find.text('رقم التوكيل'), 300, scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
        await t.enterText(fieldOf('الرقم القومي لمقدّم الطلب'), '2901abc23456789012345');
        await t.pumpAndSettle();
        final nid = t.widget<EditableText>(fieldOf('الرقم القومي لمقدّم الطلب')).controller.text;
        expect(nid, '29012345678901');
        // رقم التوكيل يقبل أرقاماً ونصاً
        await t.enterText(fieldOf('رقم التوكيل'), '1234 أ لسنة 2024');
        await t.pumpAndSettle();
        expect(t.widget<EditableText>(fieldOf('رقم التوكيل')).controller.text, '1234 أ لسنة 2024');
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/145b_taxpayer_filled.png'));
      },
    ),
  );
  testWidgets(
    '146 typing a registered 9-digit reg no links the file and fills its data',
    (t) => shot(
      t,
      '146_request_regno_autofill',
      () => const RequestFillScreen(templateId: 'eta-1-accounts'),
      act: (t) async {
        Finder fieldOf(String label) => find.descendant(
              of: find.ancestor(of: find.text(label), matching: find.byType(AppField)).first,
              matching: find.byType(EditableText),
            );
        await t.enterText(fieldOf('رقم التسجيل الضريبي'), '1234567890');
        await t.pumpAndSettle();
        // الحد 9 أرقام، ثم تنزل بيانات الملف المسجل
        expect(t.widget<EditableText>(fieldOf('رقم التسجيل الضريبي')).controller.text, '123456789');
        expect(find.text('شركة النور للتجارة'), findsWidgets);
      },
    ),
  );
  testWidgets(
    '147 submitted requests: one screen for all files, tabs by type, a summary line under each',
    (t) => shot(
      t,
      '147_submitted_requests',
      () => const RequestTemplatesScreen(),
      act: (t) async {
        final d1 = state.templateDef(kDisputeId)!;
        final d2 = state.templateDef('eta-1-accounts')!;
        await t.runAsync(() async {
          await state.saveRequest(
            def: d1,
            values: {...state.requestAutofill(d1, state.file('f1')), 'periods': '2018 - 2020'},
            title: 'طلب إنهاء منازعة 2018',
            f: state.file('f1'),
          );
          await state.saveRequest(
            def: d2,
            values: state.requestAutofill(d2, state.file('f2')),
            title: 'طلب شهادة الموقف الضريبي',
            f: state.file('f2'),
          );
        });
        await t.pumpAndSettle();
        await t.tap(find.text('الطلبات المقدمة'));
        await t.pumpAndSettle();
        expect(find.text('الكل'), findsOneWidget);
        expect(find.text('إنهاء منازعة'), findsOneWidget);
        expect(find.text('الموقف الضريبي'), findsOneWidget);
        expect(find.textContaining('شركة النور للتجارة · 2018 - 2020 · قُدِّم'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/147a_submitted_all.png'));
        // السحب لليمين ينقل للتبويب التالي (نوع واحد)
        final next = find.byType(FilterChips);
        expect(next, findsOneWidget);
        await t.fling(find.byType(ListView).first, const Offset(400, 0), 1500);
        await t.pumpAndSettle();
        final shown = [
          find.text('طلب إنهاء منازعة 2018').evaluate().length,
          find.text('طلب شهادة الموقف الضريبي').evaluate().length,
        ];
        expect(shown..sort(), [0, 1]);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/147b_submitted_type.png'));
      },
    ),
  );
  testWidgets(
    '148 dispute 1.25: one forum, years from/to, unified input order',
    (t) => shot(
      t,
      '148_dispute_v125',
      () => const RequestFillScreen(templateId: kDisputeId, fileId: 'f1'),
      act: (t) async {
        final d = state.templateDef(kDisputeId)!;
        // الترتيب الموحد (1.59): المأمورية أولاً، ثم الممول ورقم التسجيل قبل الاسم، ثم النزاع، ثم الجهة، ثم مقدّم الطلب
        final secs = formInputSections(d);
        expect(secs.first.$1, 'المأمورية');
        expect(secs.first.$2.map((i) => i.key), ['office']);
        expect(secs[1].$1, 'بيانات الممول');
        expect(secs[1].$2.take(2).map((i) => i.key), ['regNo', 'taxpayer']);
        expect(secs[2].$2.map((i) => i.key), ['taxTypes', 'yearFrom', 'yearTo', 'base', 'tax']);
        expect(secs.last.$1, 'مقدّم الطلب');
        // قبل اختيار الجهة لا تظهر خانات اللجنة ولا المحكمة
        await t.scrollUntilVisible(find.text('مقدّم الطلب'), 200, scrollable: find.byType(Scrollable).first);
        await t.drag(find.byType(Scrollable).first, const Offset(0, 250));
        await t.pumpAndSettle();
        expect(find.text('رقم الطعن'), findsNothing);
        expect(find.text('رقم الدعوى'), findsNothing);
        await t.tap(find.text('اختر').last);
        await t.pumpAndSettle();
        await t.tap(find.text('محكمة').last);
        await t.pumpAndSettle();
        expect(find.text('رقم الدعوى'), findsOneWidget);
        expect(find.text('رقم الطعن'), findsNothing);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/148a_dispute_forum_court.png'));
        // المطبوع: السنتان بفاصل «/»، والجهة غير المختارة لا تُطبع، و«مركز» لا تتكرر بعد «/مركز»
        final v = formPrepared(d, {
          'forum': 'محكمة',
          'court': 'القضاء الإداري',
          'committee': 'لجنة قديمة',
          'yearFrom': '2020',
          'yearTo': '2023',
          'office': 'مركز كبار ومتوسطي الممولين وجه بحري',
        });
        expect(v['periods'], '2020 / 2023');
        expect(v.containsKey('committee'), isFalse);
        expect(v['court'], 'القضاء الإداري');
        expect(v['office'], 'كبار ومتوسطي الممولين وجه بحري');
        expect(formPrepared(d, {'yearFrom': '2020'})['periods'], '2020');
        // طلب قديم بلا اختيار الجهة يُطبع كما حُفظ
        expect(formPrepared(d, {'committee': 'لجنة', 'court': 'محكمة'}).keys, containsAll(['committee', 'court']));
        final a = state.templateDef('eta-1-appeal-petition')!;
        // 1.31: صحيفة الطعن من الموسوعة تطبع السنتين في خانتيهما «من … إلى …» كالأصل
        expect(formPrepared(a, {'yearFrom': '2020', 'yearTo': '2023'})['yearFrom'], '2020');
        expect(formPrepared(a, {'yearFrom': '2020', 'yearTo': '2023'})['yearTo'], '2023');
        expect(formInputSections(a).map((x) => x.$2.first.key).take(2), ['office', 'regNo']);
      },
    ),
  );
  testWidgets(
    '149 test requests: owner adds one request of every template to every tax file, once',
    (t) => shot(
      t,
      '149_demo_requests',
      () => const RequestTemplatesScreen(),
      act: (t) async {
        final files = state.demoTargetFiles.length;
        final tpls = state.requestTemplates.length;
        // 1.59: الزر أُزيل من نسخة العميل، والدالة تبقى للاختبار
        expect(find.textContaining('تجربة'), findsNothing);
        final before = state.requests.length;
        final fileBefore = state.file('f1')!.toMap().toString();
        final n = await t.runAsync(() => state.addDemoRequests());
        expect(n, files * tpls);
        expect(state.requests.length, before + files * tpls);
        // الملف لم يتغير، ولا مرفقات مرفوعة
        expect(state.file('f1')!.toMap().toString(), fileBefore);
        final r = state.requests.firstWhere((x) => x.id == 'demo-f1-$kDisputeId');
        expect(r.pdfId, isEmpty);
        expect(r.values['taxpayer'], state.file('f1')!.title);
        expect(r.values['periods'], isNull);
        expect(r.values['yearFrom'], '2020');
        // مرة ثانية لا تكرر شيئاً
        expect(await t.runAsync(() => state.addDemoRequests()), 0);
        await t.pumpAndSettle();
        // الطلب يُفتح PDF وWord من بياناته
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: RequestDetailScreen(requestId: r.id))));
        await t.pumpAndSettle();
        expect(find.text('PDF للطباعة'), findsOneWidget);
        expect(find.text('Word للتعديل'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/149b_demo_detail.png'));
      },
    ),
  );

  testWidgets(
    '150 taxpayer search: registration number from two digits, any part of the name, and the new-file screen shows an existing file',
    (t) => shot(
      t,
      '150_taxpayer_search',
      () => const NewFileScreen(),
      act: (t) async {
        // الرقم: يبدأ به أولاً ثم يحويه، والاسم بأي جزء وبتطبيع الهمزات والتاء المربوطة
        expect(state.taxpayerMatches('12', byReg: true).first.regNo, '123456789');
        expect(state.taxpayerMatches('٤٥٦', byReg: true).map((f) => f.regNo), contains('123456789'));
        expect(state.taxpayerMatches('1', byReg: true), isEmpty);
        expect(state.taxpayerMatches('النور').map((f) => f.title), contains('شركة النور للتجارة'));
        expect(state.taxpayerMatches('نور تجاره').map((f) => f.title), contains('شركة النور للتجارة'));
        expect(state.taxpayerMatches('ن'), isEmpty);
        // ملف جديد: كتابة رقم مسجل تظهر الملف الموجود بدل فتح ملف مكرر
        await t.enterText(find.descendant(of: find.byWidgetPredicate((w) => w is AppField && w.label == 'اسم الممول'), matching: find.byType(EditableText)).first, 'شركة النور');
        await t.pumpAndSettle();
        expect(find.textContaining('ممول مسجل باسم مشابه'), findsOneWidget);
        expect(find.textContaining('شركة النور للتجارة ·'), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/150_new_file_existing.png'));
      },
    ),
  );
  testWidgets(
    '151 form 25 cessation: whole or partial, the partial lines appear only for partial',
    (t) => shot(
      t,
      '151_cessation',
      () => const RequestFillScreen(templateId: 'eta-25-cessation', fileId: 'f1'),
      act: (t) async {
        final d = state.templateDef('eta-25-cessation')!;
        expect(d.formNo, contains('٢٥'));
        // 1.27: الكتابة مسموحة في الحالتين، والعنوان المطبوع يتبع الاختيار
        expect(formPrepared(d, {'stopType': 'كلياً', 'partial': 'نشاط فرعي'})['partial'], 'نشاط فرعي');
        expect(formPrepared(d, {'stopType': 'جزئياً', 'partial': 'نشاط فرعي'})['partial'], 'نشاط فرعي');
        final heads = d.pages.first.whereType<FText>().where((e) => e.text.startsWith('وأن التوقف'));
        expect(heads.where((e) => fshow(e.showIf, const {}, (v, k) => '${v[k] ?? ''}')).single.text, contains('الجزئى'));
        expect(heads.where((e) => fshow(e.showIf, const {'stopType': 'كلياً'}, (v, k) => '${v[k] ?? ''}')).single.text, contains('الكلى'));
        expect(heads.where((e) => fshow(e.showIf, const {'stopType': 'جزئياً'}, (v, k) => '${v[k] ?? ''}')).single.text, contains('الجزئى'));
        expect(formInputSections(d).expand((g) => g.$2).map((i) => i.key), containsAll(['regNo', 'taxpayer', 'stopType', 'stopDate', 'partial', 'reason']));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/151_cessation_fill.png'));
      },
    ),
  );
  // ---------- 1.31: نماذج الموسوعة في قوالب الطلبات ----------
  testWidgets(
    '152 refund purchases: rows one by one, add and delete a row, live total, Excel action',
    (t) => shot(
      t,
      '152_refund_purchases',
      () => const RequestFillScreen(templateId: kRefundPurchasesId, fileId: 'f1'),
      act: (t) async {
        final sc = find.byType(Scrollable).first;
        await t.scrollUntilVisible(find.text('السطر 1'), 400, scrollable: sc);
        expect(find.text('السطر 2'), findsNothing);
        Finder f(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is AppField && w.label == label), matching: find.byType(EditableText));
        await t.enterText(f('قيمة الفاتورة').first, '1000');
        await t.enterText(f('اسم المورد').first, 'مورد أول');
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.text('إضافة سطر'), 400, scrollable: sc);
        await t.drag(sc, const Offset(0, -260)); // فوق شريط الحفظ السفلي
        await t.pumpAndSettle();
        await t.tap(find.text('إضافة سطر'));
        await t.pumpAndSettle();
        expect(find.text('السطر 2', skipOffstage: false), findsOneWidget);
        await t.scrollUntilVisible(find.text('السطر 2'), 300, scrollable: sc);
        await t.enterText(f('قيمة الفاتورة').last, '250.5');
        await t.enterText(f('اسم المورد').last, 'مورد ثان');
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.textContaining('الإجمالي ·'), 300, scrollable: sc);
        expect(find.textContaining('1250.50'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/152a_refund_rows.png'));
        // حذف السطر الأول: الثاني يصعد مكانه
        await t.scrollUntilVisible(find.text('السطر 1'), -300, scrollable: sc);
        await t.drag(sc, const Offset(0, 200)); // تحت رأس الشاشة
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('حذف السطر').first);
        await t.pumpAndSettle();
        expect(find.text('السطر 2', skipOffstage: false), findsNothing);
        expect(find.text('مورد ثان', skipOffstage: false), findsOneWidget);
        expect(find.text('مورد أول', skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '153 request templates: the new encyclopedia categories, and the Excel action on a refund statement',
    (t) => shot(
      t,
      '153_templates_new',
      () => const RequestTemplatesScreen(),
      act: (t) async {
        for (final c in ['رد الضريبة', 'الدفعات المقدمة', 'الإيصال الإلكتروني']) {
          await t.scrollUntilVisible(find.text(c), 400, scrollable: find.byType(Scrollable).first);
          expect(find.text(c), findsOneWidget);
        }
        await t.scrollUntilVisible(find.text('بيان بفواتير الشراء المحلية'), -300, scrollable: find.byType(Scrollable).first);
        await t.drag(find.byType(Scrollable).first, const Offset(0, 250));
        await t.pumpAndSettle();
        await t.tap(find.text('بيان بفواتير الشراء المحلية'));
        await t.pumpAndSettle();
        expect(find.text('Excel فارغ'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/153a_refund_actions.png'));
      },
    ),
  );
  // ---------- 1.32: دليل المستخدم بآخر الإضافات، كل قسم لمن له صلاحيته ----------
  testWidgets(
    '154 guide 1.32: the new sections for the owner, each opened, and none of them for staff without the permission',
    (t) => shot(
      t,
      '154_guide_owner',
      () => const GuideScreen(),
      act: (t) async {
        final titles = guideFor(state).map((e) => e.$1.title).toList();
        expect(titles, containsAll(['قوالب الطلبات', 'رد الضريبة وصحيفة الطعن', 'الصلاحيات والملف السري', 'الحجز والتحصيل', 'متابعة العميل', 'البحث الشامل وتحديث التطبيق', 'صفحتي الشخصية']));
        // صور الدليل: كل قسم مفتوحاً، صورة لكل قسم
        final sc = find.byType(Scrollable).first;
        Future<void> top(String title) async {
          Scrollable.ensureVisible(t.element(find.text(title)), alignment: 0.12);
          await t.pumpAndSettle();
        }
        for (final (n, title) in titles.indexed) {
          await t.scrollUntilVisible(find.text(title), 200, scrollable: sc);
          await top(title);
          await t.tap(find.text(title));
          await t.pumpAndSettle();
          await top(title);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/guide/${(n + 1).toString().padLeft(2, '0')}.png'));
          await t.tap(find.text(title));
          await t.pumpAndSettle();
        }
      },
    ),
  );
  testWidgets(
    '155 guide 1.32: staff see only what they can do',
    (t) => shot(
      t,
      '155_guide_staff',
      () => const GuideScreen(),
      user: 'm3',
      act: (t) async {
        final secs = guideFor(state);
        final titles = secs.map((e) => e.$1.title).toList();
        expect(titles, isNot(contains('الصلاحيات والملف السري')));
        expect(titles.contains('قوالب الطلبات'), state.can('requests.view'));
        expect(titles.contains('الحجز والتحصيل'), state.can('collection.view'));
        // خطوة الملخص الأسبوعي للمالك والمدير فقط
        final follow = secs.firstWhere((e) => e.$1.title == 'متابعة العميل').$2;
        expect(follow.any((x) => x.contains('الملخص الأسبوعي')), isFalse);
        expect(follow.any((x) => x.contains('الخط الزمني')), isTrue);
      },
    ),
  );
  testWidgets('154c guide 1.34: vault and tax guide sections opened', (t) => shot(
    t,
    '154c_guide_134',
    () => const GuideScreen(),
    act: (t) async {
      final sc = find.byType(Scrollable).first;
      for (final (n, title) in ['مدير الحسابات وكلمات المرور', 'دليل مصلحة الضرائب'].indexed) {
        await t.scrollUntilVisible(find.text(title), 200, scrollable: sc);
        Scrollable.ensureVisible(t.element(find.text(title)), alignment: 0.05);
        await t.pumpAndSettle();
        await t.tap(find.text(title));
        await t.pumpAndSettle();
        Scrollable.ensureVisible(t.element(find.text(title)), alignment: 0.05);
        await t.pumpAndSettle();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/guide134/${n + 1}.png'));
        await t.drag(sc, const Offset(0, -700));
        await t.pumpAndSettle();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/guide134/${n + 1}b.png'));
        Scrollable.ensureVisible(t.element(find.text(title)), alignment: 0.05);
        await t.pumpAndSettle();
        await t.tap(find.text(title));
        await t.pumpAndSettle();
      }
    },
  ));
  testWidgets('154d guide 1.34: staff see the tax guide without edit steps, and no vault', (t) => shot(
    t,
    '154d_guide_134_staff',
    () => const GuideScreen(),
    user: 'm3',
    act: (t) async {
      final secs = guideFor(state);
      expect(secs.map((e) => e.$1.title), isNot(contains('مدير الحسابات وكلمات المرور')));
      final g = secs.firstWhere((e) => e.$1.title == 'دليل مصلحة الضرائب').$2;
      expect(g.any((x) => x.contains('16189')), isTrue);
      expect(g.any((x) => x.contains('يضيف رابطاً')), isFalse);
    },
  ));
  // ---------- 1.33: «يوجد تحديث جديد» تبقى حتى التثبيت ----------
  final upd133 = UpdateInfo(version: '1.34.0', build: 34, url: 'https://example.invalid/a.apk', notes: ['تجربة']);
  testWidgets('156 more: update card at the top while an update is available', (t) async {
    addTearDown(() => UpdateController.I.debugSetAvailable(null));
    await shot(t, '156_more_update', () => const MoreScreen(), act: (t) async {
      UpdateController.I.debugSetAvailable(upd133);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('update-available-card')), findsOneWidget);
      expect(find.text('يوجد تحديث جديد'), findsOneWidget);
      expect(find.textContaining('الإصدار 1.34'), findsWidgets);
    });
  });
  testWidgets('157 about app: «يوجد تحديث جديد» shown on opening while an update is available', (t) async {
    addTearDown(() => UpdateController.I.debugSetAvailable(null));
    await shot(t, '157_aboutapp_update', () => const AboutAppScreen(), act: (t) async {
      UpdateController.I.debugSetAvailable(upd133);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('يوجد تحديث جديد 1.34'), findsOneWidget);
      expect(find.text('تحديث الآن'), findsOneWidget);
    });
  });
  testWidgets('158 more: no update card when none is available', (t) async {
    await shot(t, '158_more_noupdate', () => const MoreScreen(), act: (t) async {
      expect(find.byKey(const Key('update-available-card')), findsNothing);
    });
  });
  // ---------- 1.34: مدير الحسابات وكلمات المرور (بيانات وهمية فقط) ----------
  Future<void> vaultSeed(WidgetTester t, {bool accounts = true}) async {
    await t.runAsync(() async {
      await state.setVaultPin('2468');
      if (!accounts) return;
      final tax = state.files.where((f) => f.isTax).toList();
      final rows = [
        ('vacc-1', tax[0], kSysNew, VaultSecret(username: '123456789', password: 'Demo#2026', email: 'demo1@example.com', otpPhone: '01000000000', role: 'وكيل', notes: 'حساب تجريبي وهمي')),
        ('vacc-2', tax[0], kSysOld, VaultSecret(username: 'demo_user_old', password: 'Old@1234', role: 'صاحب الحساب')),
        ('vacc-3', tax[1], kSysNew, VaultSecret(username: '987654321', password: 'Test-55', role: 'محاسب')),
      ];
      for (final r in rows) {
        await state.saveVaultAccount(VaultItem(id: r.$1, kind: VaultKind.acct, fileId: r.$2.id, system: r.$3), r.$4);
      }
    });
    await t.pump(const Duration(milliseconds: 300));
    // صورة شعار المصلحة تُفك في الخلفية قبل اللقطة
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  void vaultPrep() {
    vaultSkipDeviceAuth = true;
    AppState.vaultIterations = 1000;
    FlutterSecureStorage.setMockInitialValues({});
  }

  testWidgets('159 vault: owner sets the 4-digit vault password first', (t) async {
    vaultPrep();
    await shot(t, '159_vault_setup', () => const VaultScreen(), act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('ضع كلمة سر الخزنة'), findsOneWidget);
    });
  });
  testWidgets('160 vault: accounts list like Google Password Manager', (t) async {
    vaultPrep();
    await shot(t, '160_vault_accounts', () => const VaultScreen(), act: (t) async {
      await vaultSeed(t);
      expect(find.byType(VaultAccountTile), findsNWidgets(3));
      expect(find.text('Demo#2026'), findsNothing); // كلمة المرور لا تظهر في القائمة
      // النسخ مباشرة من القائمة، ويُسجَّل
      expect(find.text('نسخ المستخدم'), findsNWidgets(3));
      expect(find.text('نسخ كلمة المرور'), findsNWidgets(3));
      await t.tap(find.text('نسخ كلمة المرور').first);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 300));
      expect(state.logEntries.first.action, contains('نسخ كلمة المرور'));
      await t.pump(const Duration(seconds: 46)); // مسح الحافظة بعد 45 ثانية
    });
  });
  testWidgets('161 vault: account details with the password hidden', (t) async {
    vaultPrep();
    await shot(t, '161_vault_account', () => const VaultAccountScreen(itemId: 'vacc-1'), act: (t) async {
      await vaultSeed(t);
      expect(find.text('123456789'), findsOneWidget);
      expect(find.text('Demo#2026'), findsNothing);
      expect(find.text('••••••••'), findsOneWidget);
      expect(find.text('نسخ'), findsNWidgets(4)); // المستخدم وكلمة المرور والبريد والهاتف
      expect(find.text('إظهار'), findsOneWidget);
    });
  });
  testWidgets('162 vault: password shown after the device check', (t) async {
    vaultPrep();
    await shot(t, '162_vault_shown', () => const VaultAccountScreen(itemId: 'vacc-1'), act: (t) async {
      await vaultSeed(t);
      await t.tap(find.text('إظهار'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Demo#2026'), findsOneWidget);
      expect(state.logEntries.first.action, contains('إظهار كلمة المرور'));
    });
  });
  testWidgets('163 tax guide: links grouped with logo, name and description', (t) async {
    await shot(t, '163_tax_guide_links', () => const TaxGuideScreen(), act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(TaxLinkTile), findsWidgets);
      expect(find.text('بوابة الممول (المنظومة الجديدة)'), findsOneWidget);
      expect(find.textContaining('https://'), findsNothing); // الرابط في الخلفية فقط
      expect(find.text('الإقرارات'), findsOneWidget); // الكلمة تحت رمز المنظومة القديمة
    });
  });
  testWidgets('163b tax guide: invoices section after scrolling', (t) async {
    await shot(t, '163b_tax_guide_invoice', () => const TaxGuideScreen(), act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      await t.drag(find.byType(ListView).first, const Offset(0, -1250));
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('163c tax guide: search by name, never by address', (t) async {
    await shot(t, '163c_tax_guide_search', () => const TaxGuideScreen(), act: (t) async {
      await t.enterText(find.byType(TextField).first, 'الإيصال');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('الإيصال'), findsWidgets);
      await t.enterText(find.byType(TextField).first, 'workspace');
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(TaxLinkTile), findsNothing);
      await t.enterText(find.byType(TextField).first, 'الإيصال');
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('163d tax guide: contact tab', (t) async {
    await shot(t, '163d_tax_guide_contact', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.text('الاتصال').first);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('tax-c-hotline')), findsOneWidget);
      expect(find.textContaining('16189'), findsOneWidget);
      expect(find.textContaining('16528'), findsOneWidget);
      expect(find.textContaining('einvoice_support@efinance.com.eg'), findsOneWidget);
      // زر «اتصال» بالسماعة مكان الرمز في كل رقم، بلا زر سفلي، والبطاقة نفسها لا تفتح شيئاً
      for (final id in ['c-hotline', 'c-evasion', 'c-gov-complaints']) {
        expect(find.byKey(Key('call-$id')), findsOneWidget);
      }
      expect(find.text('اتصال'), findsNWidgets(3));
      expect(find.byType(ActionPill), findsNothing);
      // «اتصال» و«خيارات» بنفس الارتفاع والمكان
      final call = t.getRect(find.byKey(const Key('call-c-hotline')));
      final opts = t.getRect(find.descendant(of: find.byKey(const Key('tax-c-hotline')), matching: find.byType(CardOptionsBtn)));
      expect(call.height, opts.height);
      expect(call.top, opts.top);
      await t.tap(find.textContaining('مركز الاتصالات المتكامل'));
      await t.pumpAndSettle();
      expect(find.text('سيتم الاتصال'), findsNothing);
    });
  });
  testWidgets('163k tax guide: call choices for a short number', (t) async {
    await shot(t, '163k_tax_guide_call', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.text('الاتصال').first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('call-c-hotline')));
      await t.pumpAndSettle();
      expect(find.text('سيتم الاتصال'), findsOneWidget);
      expect(find.text('16395'), findsOneWidget);
      expect(find.text('مكالمة من الهاتف'), findsOneWidget);
      expect(find.text('نسخ الرقم'), findsOneWidget);
      expect(find.text('واتساب'), findsNothing); // لا واتساب للأرقام المختصرة
    });
  });
  testWidgets('163l tax guide: built-in item, owner can only fix its address', (t) async {
    await shot(t, '163l_tax_guide_fix_url', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.byType(CardOptionsBtn).first);
      await t.pumpAndSettle();
      expect(find.text('تصحيح الرابط'), findsOneWidget);
      expect(find.text('حذف الرابط'), findsNothing);
      expect(find.text('تعديل الرابط'), findsNothing);
      await t.tap(find.text('تصحيح الرابط'));
      await t.pumpAndSettle();
      expect(find.textContaining('من أساسيات التطبيق'), findsOneWidget);
      expect(find.textContaining('الأصلي:'), findsOneWidget);
    });
  });
  testWidgets('163m tax guide: office manager sees built-in items without options', (t) async {
    await shot(t, '163m_tax_guide_manager', () => const TaxGuideScreen(), user: 'm2', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(TaxLinkTile), findsWidgets);
      expect(find.byType(CardOptionsBtn), findsNothing);
      expect(find.byWidgetPredicate((w) => w is HBtn && w.icon == 'plus'), findsOneWidget);
    });
  });
  testWidgets('163e tax guide: new link with description, section and logo', (t) async {
    await shot(t, '163e_tax_guide_new', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.byWidgetPredicate((w) => w is HBtn && w.icon == 'plus'));
      await t.pumpAndSettle();
      expect(find.text('الوصف'), findsWidgets);
      expect(find.byKey(const Key('taxicon-invoice')), findsOneWidget);
      await t.tap(find.byKey(const Key('taxicon-invoice')));
      await t.pump(const Duration(milliseconds: 300));
    });
  });
  testWidgets('163g tax guide: sample icons with a small word', (t) async {
    TaxLink l(String id) => kDefaultTaxLinks.firstWhere((x) => x.id == id);
    await shot(t, '163g_tax_icon_sample', () => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 40),
          TaxLinkTile(link: l('link-einvoice-portal'), badgeSize: 56),
          const SizedBox(height: 8),
          TaxLinkTile(link: l('link-ereceipt-guide'), badgeSize: 56),
          const SizedBox(height: 8),
          TaxLinkTile(link: l('link-etax-login'), badgeSize: 56),
        ],
      ),
    ), user: 'm3', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('فاتورة'), findsOneWidget);
      expect(find.text('الإقرارات'), findsOneWidget);
    });
  });
  testWidgets('163h tax guide: new contact number', (t) async {
    await shot(t, '163h_tax_guide_new_contact', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.text('الاتصال').first);
      await t.pumpAndSettle();
      await t.tap(find.byWidgetPredicate((w) => w is HBtn && w.icon == 'plus'));
      await t.pumpAndSettle();
      expect(find.textContaining('الرقم أو البريد أو الرابط'), findsWidgets);
    });
  });
  testWidgets('163i tax guide: apps tab, official and helper in one place', (t) async {
    await shot(t, '163i_tax_guide_apps', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.text('التطبيقات').first);
      await t.pumpAndSettle();
      await t.runAsync(() async {
        for (final e in t.allElements.toList()) {
          if (e.widget is Image) await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('حاسبة'), findsNothing);
      expect(find.text('منصة التصرفات العقارية'), findsOneWidget);
      expect(find.text('(تطبيق رسمي)'), findsNWidgets(3));
      expect(find.text('(تطبيق مساعد)'), findsNWidgets(2));
      expect(find.text('اضغط لتحميل التطبيق'), findsNWidgets(5));
      expect(find.textContaining('play.google.com'), findsNothing);
    });
  });
  testWidgets('163j tax guide: new app with its classification', (t) async {
    await shot(t, '163j_tax_guide_new_app', () => const TaxGuideScreen(), act: (t) async {
      await t.tap(find.text('التطبيقات').first);
      await t.pumpAndSettle();
      await t.tap(find.byWidgetPredicate((w) => w is HBtn && w.icon == 'plus'));
      await t.pumpAndSettle();
      expect(find.text('تطبيق رسمي'), findsOneWidget);
      expect(find.text('تطبيق مساعد'), findsOneWidget);
      expect(find.textContaining('Google Play'), findsWidgets);
    });
  });
  testWidgets('163f tax guide: staff see links without edit buttons', (t) async {
    await shot(t, '163f_tax_guide_staff', () => const TaxGuideScreen(), user: 'm3', act: (t) async {
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byType(TaxLinkTile), findsWidgets);
      expect(find.byWidgetPredicate((w) => w is HBtn && w.icon == 'plus'), findsNothing);
      expect(find.text('خيارات'), findsNothing);
    });
  });
  testWidgets('164 vault: new account form', (t) async {
    vaultPrep();
    await shot(t, '164_vault_form', () => VaultAccountForm(fileId: state.files.firstWhere((f) => f.isTax).id), act: (t) async {
      await vaultSeed(t, accounts: false);
      expect(find.textContaining('اسم المستخدم'), findsWidgets);
    });
  });
  testWidgets('165 vault: another device asks for the 4 digits once', (t) async {
    vaultPrep();
    await shot(t, '165_vault_unlock', () => const VaultScreen(), act: (t) async {
      await vaultSeed(t, accounts: false);
      await t.runAsync(() => state.forgetVaultOnDevice());
      state.lockVault();
      state.notifyListeners();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('كلمة سر الخزنة (4 أرقام)'), findsOneWidget);
    });
  });
  testWidgets('167 vault: show needs no new device check after opening', (t) async {
    vaultPrep();
    await shot(t, '167_vault_shown_once', () => const VaultAccountScreen(itemId: 'vacc-1'), act: (t) async {
      await vaultSeed(t);
      vaultAuthCount = 0;
      await t.tap(find.text('إظهار'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Demo#2026'), findsOneWidget);
      expect(vaultAuthCount, 0);
      expect(state.logEntries.first.action, contains('إظهار كلمة المرور'));
      expect(find.textContaining('مرة عند فتح الخزنة'), findsOneWidget);
    });
  });
  testWidgets('168 vault: leaving the app locks it, coming back asks again', (t) async {
    vaultPrep();
    await shot(t, '168_vault_relock', () => const VaultScreen(), act: (t) async {
      await vaultSeed(t);
      expect(find.byType(VaultAccountTile), findsNWidgets(3));
      await t.pump(const Duration(seconds: 1)); // تنتهي مهلة نافذة التحقق الأولى
      vaultAuthCount = 0;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(milliseconds: 100));
      expect(state.vaultUnlocked, isFalse);
      expect(find.byType(VaultAccountTile), findsNothing);
      await t.runAsync(() async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await t.pump(const Duration(milliseconds: 300));
      expect(vaultAuthCount, 1);
      expect(state.vaultUnlocked, isTrue);
      expect(find.byType(VaultAccountTile), findsNWidgets(3));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    });
  });
  testWidgets('169 vault: choose the system from the tax guide', (t) async {
    vaultPrep();
    await shot(t, '169_vault_pick_system', () => VaultAccountForm(fileId: state.files.firstWhere((f) => f.isTax).id), act: (t) async {
      await vaultSeed(t, accounts: false);
      await t.tap(find.text(state.vaultSystem(state.defaultVaultSystem(state.files.firstWhere((f) => f.isTax))).name).first);
      await t.pumpAndSettle();
      expect(find.text('بوابة الفاتورة الإلكترونية'), findsWidgets);
      expect(find.text('منظومة جديدة…'), findsOneWidget);
    });
  });
  testWidgets('170 vault: new system sheet adds to the tax guide', (t) async {
    vaultPrep();
    await shot(t, '170_vault_new_system', () => VaultAccountForm(fileId: state.files.firstWhere((f) => f.isTax).id), act: (t) async {
      await vaultSeed(t, accounts: false);
      await t.tap(find.text(state.vaultSystem(state.defaultVaultSystem(state.files.firstWhere((f) => f.isTax))).name).first);
      await t.pumpAndSettle();
      await t.tap(find.text('منظومة جديدة…'));
      await t.pumpAndSettle();
      expect(find.textContaining('اسم المنظومة'), findsWidgets);
    });
  });
  testWidgets('171 vault: account opens its system from the tax guide link', (t) async {
    vaultPrep();
    await shot(t, '171_vault_account_system', () => const VaultAccountScreen(itemId: 'vacc-2'), act: (t) async {
      await vaultSeed(t);
      expect(find.text('اضغط هنا للوصول للمنظومة'), findsOneWidget);
      expect(find.textContaining('https://'), findsNothing);
    });
  });
  testWidgets('166 vault: staff without the permission see nothing', (t) async {
    vaultPrep();
    await shot(t, '166_vault_noaccess', () => const VaultScreen(), user: 'm3', act: (t) async {
      expect(find.text('ليس لديك صلاحية'), findsNothing); expect(find.byType(VaultAccountTile), findsNothing); expect(find.byType(VaultUnlockForm), findsNothing);
    });
  });
  // صفحة PDF شفافة الخلفية (كما يخرجها التحويل في ملفات كثيرة) بنص أسود: لازم تظهر على ورقة بيضاء لا على خلفية العارض السوداء.
  Future<Uint8List> transparentPage() async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const w = 600.0, h = 848.0;
    void line(String t, double y, double size, {FontWeight weight = FontWeight.w400}) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: size, fontWeight: weight, color: const Color(0xFF000000))),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
      )..layout(maxWidth: w - 80);
      tp.paint(c, Offset(w - 40 - tp.width, y));
    }
    line('قانون الحجز الإداري', 60, 30, weight: FontWeight.w700);
    line('القانون رقم 308 لسنة 1955', 110, 20);
    for (var i = 0; i < 14; i++) {
      line('نص تجريبي أسود بلا خلفية لمراجعة ظهور الكلام في عارض الملفات، سطر ${i + 1}.', 170 + i * 40.0, 15);
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  testWidgets('172 viewer: PDF page sits on white paper, not on the black background', (t) async {
    late Uint8List png;
    await t.runAsync(() async => png = await transparentPage());
    await shot(t, '172_pdf_viewer_paper', () => AttachmentViewer(path: '/x.pdf', name: 'قانون الحجز الإداري', isImage: false, onShare: () {}, onPrint: () {}, testPages: [png, png]), act: (t) async {
      await t.runAsync(() async {
        for (final e in t.allElements.toList()) {
          if (e.widget is Image) await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(milliseconds: 100));
      final paper = find.byKey(const Key('pdf-paper-0'));
      expect(paper, findsOneWidget);
      expect((t.widget(paper) as ColoredBox).color, Colors.white);
      // الورقة بحجم الصفحة نفسها (بنسبتها)، لا الشاشة كلها.
      final sz = t.getSize(paper);
      expect(sz.width / sz.height, closeTo(600 / 848, 0.01));
      // الصفحات من أعلى لأسفل، لا يميناً ويساراً.
      expect(find.byType(PageView), findsNothing);
      expect(t.widget<ListView>(find.byKey(const Key('pdf-pages'))).scrollDirection, Axis.vertical);
      expect(find.text('اسحب لأعلى وأسفل للتنقل بين الصفحات، وبإصبعين للتكبير'), findsOneWidget);
      expect(find.text('صفحة 1 من 2'), findsOneWidget);
      expect(find.byKey(const Key('pdf-open-outside')), findsOneWidget);
      expect(find.text('فتح خارج التطبيق'), findsOneWidget);
      // رقم الصفحة يتبع التمرير.
      await t.drag(find.byKey(const Key('pdf-pages')), const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('صفحة 2 من 2'), findsOneWidget);
      await t.drag(find.byKey(const Key('pdf-pages')), const Offset(0, 800));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('صفحة 1 من 2'), findsOneWidget);
    });
  });
  testWidgets('173 library: one ⋮ per item with download, edit, delete, and the full name', (t) async {
    const long = 'قانون التأمينات الاجتماعية والمعاشات الصادر برقم 148 لسنة 2019 ولائحته التنفيذية وتعديلاتها';
    await shot(t, '173_library_menu', () {
      state.attachments.addAll([
        for (final (i, id, name) in [(1, 'l1', 'قانون الإجراءات الضريبية'), (2, 'l2', long), (3, 'l3', 'قانون الحجز الإداري')])
          // 1.36: تاريخ إضافة ثابت ومختلف لكل مادة فلا يتبدل الترتيب بين التشغيلات.
          Attachment(id: id, fileId: kLibraryId, name: name, mime: 'pdf', localPath: '/x/$id.pdf', category: 'قوانين ولوائح', addedAt: today().subtract(Duration(minutes: i))),
      ]);
      return const LibraryScreen();
    }, act: (t) async {
      expect(find.byType(LibraryItemMenu), findsNWidgets(3));
      expect(find.byWidgetPredicate((w) => w is AppIcon && (w.name == 'download' || w.name == 'edit' || w.name == 'trash')), findsNothing);
      // الاسم الطويل كاملاً بلا «…».
      final para = t.renderObject<RenderParagraph>(find.text(long));
      expect(para.didExceedMaxLines, isFalse);
      await t.tap(find.byKey(const Key('lib-menu-$long')));
      await t.pumpAndSettle();
      expect(find.text('تحميل'), findsOneWidget);
      expect(find.text('تعديل'), findsOneWidget);
      expect(find.text('حذف'), findsOneWidget);
    });
  });

  // ---------- 1.36: بداية جديدة للمكتب، إرشادات المالك، تنبيه الآثار ----------
  Future<void> scrollTo(WidgetTester t, Finder f) async {
    for (var i = 0; i < 20; i++) {
      if (f.evaluate().isNotEmpty) break;
      await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
  }

  testWidgets(
    '291 settings: owner hints and the fresh start card',
    (t) => shot(
      t,
      '291_fresh_start_card',
      () => const SettingsScreen(),
      act: (t) async {
        expect(find.byKey(const Key('owner-hint')), findsWidgets);
        await scrollTo(t, find.byKey(const Key('fresh-start-btn')));
        expect(find.byKey(const Key('fresh-start')), findsOneWidget);
        expect(find.textContaining('ورقم الملف يرجع إلى 0001'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '292 fresh start: impact, final confirm, cancel wipes nothing',
    (t) => shot(
      t,
      '292_fresh_start_confirm',
      () => const SettingsScreen(),
      act: (t) async {
        final clients = state.clients.length;
        final files = state.files.length;
        await scrollTo(t, find.byKey(const Key('fresh-start-btn')));
        await t.tap(find.byKey(const Key('fresh-start-btn')));
        await t.pumpAndSettle();
        expect(find.text('بداية جديدة للمكتب؟'), findsOneWidget);
        expect(find.byKey(const Key('impact')), findsOneWidget);
        expect(find.textContaining('من يتأثر'), findsWidgets);
        expect(find.textContaining('هل يمكن التراجع'), findsWidgets);
        expect(find.textContaining('العملاء: $clients'), findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/292a_fresh_start_impact.png'),
        );
        await t.tap(find.text('متابعة'));
        await t.pumpAndSettle();
        expect(find.text('تأكيد أخير'), findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/292b_fresh_start_final.png'),
        );
        await t.tap(find.text('إلغاء'));
        await t.pumpAndSettle();
        expect(state.clients.length, clients);
        expect(state.files.length, files);
      },
    ),
  );
  testWidgets(
    '293 fresh start card: hidden from the office manager',
    (t) => shot(
      t,
      '293_settings_manager',
      () => const SettingsScreen(),
      user: 'm2',
      act: (t) async {
        expect(find.byKey(const Key('fresh-start')), findsNothing);
        expect(state.canFreshStart, isFalse);
      },
    ),
  );
  testWidgets(
    '294 more screen: no hint under office management (1.41, his order)',
    (t) => shot(
      t,
      '294_more_owner_hint',
      () => const MoreScreen(),
      act: (t) async {
        expect(
          find.byKey(const Key('owner-hint'), skipOffstage: false),
          findsNothing,
        );
        expect(
          find.textContaining('تؤثر على كل المكتب', skipOffstage: false),
          findsNothing,
        );
      },
    ),
  );
  testWidgets(
    '295 more screen: staff sees no owner hint',
    (t) => shot(
      t,
      '295_more_staff',
      () => const MoreScreen(),
      user: 'm4',
      act: (t) async {
        expect(find.byKey(const Key('owner-hint'), skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '296 backup screen: managers hint about where backups live',
    (t) => shot(
      t,
      '296_backup_hint',
      () => const BackupScreen(),
      act: (t) async {
        expect(find.byKey(const Key('owner-hint')), findsWidgets);
      },
    ),
  );
  testWidgets(
    '297 team screen: owner hint',
    (t) => shot(
      t,
      '297_team_hint',
      () => const TeamScreen(),
      act: (t) async {
        expect(find.byKey(const Key('owner-hint')), findsWidgets);
      },
    ),
  );
  testWidgets(
    '298 trash: hint, and emptying states who is affected and that it is final',
    (t) => shot(
      t,
      '298_trash_hint',
      () => const TrashScreen(),
      act: (t) async {
        unawaited(state.deleteClient(state.client('c3')!));
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('owner-hint')), findsWidgets);
        await t.tap(find.byTooltip('تفريغ السلة'));
        await t.pumpAndSettle();
        expect(find.textContaining('من يتأثر'), findsWidgets);
        expect(find.textContaining('لا، الحذف نهائي'), findsWidgets);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/298a_trash_empty_impact.png'),
        );
        await t.tap(find.text('إلغاء'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '299 permissions panel: owner hint on the members tab',
    (t) => shot(
      t,
      '299_perms_hint',
      () => const PermissionsPanelScreen(),
      act: (t) async {
        expect(find.byKey(const Key('owner-hint')), findsWidgets);
      },
    ),
  );
  // 1.41: رسالة تفعيل البصمة (مع تنبيه حساب آخر) لا يُقص فيها زر «لاحقاً»
  // على أي مقاس شاشة ولا مع أكبر خط.
  for (final (name, size, scale) in [
    ('300_finger_sheet', const Size(390, 844), 1.0),
    ('300a_finger_sheet_small_bigfont', const Size(360, 640), 0.0),
  ]) {
    testWidgets(
      '$name: «لاحقاً» fully visible',
      (t) => shot(
        t,
        name,
        () => const SizedBox(),
        act: (t) async {
          t.view.physicalSize = size * 2;
          state.biometricUserId = state.members
              .firstWhere((m) => m.id != state.me?.id && m.active)
              .id;
          final fs = scale == 0.0 ? AppState.fontScales.last : scale;
          late BuildContext ctx;
          await t.pumpWidget(
            app(
              Builder(
                builder: (c) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(fs)),
                  child: Scaffold(
                    body: Builder(
                      builder: (c2) {
                        ctx = c2;
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
          showFingerprintSheet(ctx);
          await t.pumpAndSettle();
          expect(find.textContaining('مفعّلة الآن لحساب'), findsOneWidget);
          final later = find.text('لاحقاً');
          await t.ensureVisible(later);
          await t.pumpAndSettle();
          final r = t.getRect(
            find.ancestor(of: later, matching: find.byType(OutlinedButton)),
          );
          expect(
            r.top >= 0 && r.bottom <= size.height,
            isTrue,
            reason: 'الزر داخل الشاشة: $r',
          );
          expect(t.takeException(), isNull);
        },
      ),
    );
  }

  // ================= 1.43 =================
  testWidgets(
    '301 more screen: «صلاحياتي» removed for owner and manager',
    (t) => shot(
      t,
      '301_more_no_my_perms',
      () => const MoreScreen(),
      user: 'm2',
      act: (t) async {
        expect(find.text('صلاحياتي', skipOffstage: false), findsNothing);
        state.me = state.member('m1');
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: const MoreScreen())));
        await t.pumpAndSettle();
        expect(find.text('صلاحياتي', skipOffstage: false), findsNothing);
      },
    ),
  );
  testWidgets(
    '302 system log: keep period 10/20/30 and old entries dropped',
    (t) => shot(
      t,
      '302_log_keep',
      () => const SystemLogScreen(),
      act: (t) async {
        expect(state.logKeepDays, 10);
        expect(find.byKey(const Key('log-purge')), findsOneWidget);
        expect(find.byKey(const Key('log-keep')), findsOneWidget);
        expect(find.text('30 يوماً'), findsOneWidget);
        await t.runAsync(() => state.setLogKeepDays(30));
        await t.pumpAndSettle();
        expect(state.logKeepDays, 30);
        final old = LogEntry(
          id: 'old15',
          userId: 'm3',
          action: 'عملية قديمة',
          at: DateTime.now().subtract(const Duration(days: 15)),
        );
        await t.runAsync(() async {
          await state.repo.upsert(Col.log, old.toMap());
        });
        state.logEntries.insert(0, old);
        await t.runAsync(() => state.setLogKeepDays(10));
        await t.pumpAndSettle();
        expect(state.logKeepDays, 10);
        expect(state.logEntries.any((e) => e.id == 'old15'), isFalse);
        final saved = await t.runAsync(() => state.repo.loadAll());
        expect(saved![Col.log]!.any((e) => e['id'] == 'old15'), isFalse);
        expect(
          saved[Col.settings]!.firstWhere((e) => e['id'] == 'logKeep')['value'],
          10,
        );
      },
    ),
  );
  testWidgets(
    '303 system log: manual delete (owner) and the deletion record',
    (t) => shot(
      t,
      '303_log_cleared',
      () => const SystemLogScreen(),
      act: (t) async {
        await t.runAsync(() async {
          state.log('عملية للتجربة');
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        state.notifyListeners();
        await t.pumpAndSettle();
        final n = state.logEntries.length;
        expect(n, greaterThan(0));
        expect(find.textContaining('لم يُحذف السجل يدوياً'), findsOneWidget);
        await t.tap(find.byKey(const Key('log-clear')));
        await t.pumpAndSettle();
        expect(find.textContaining('لا يمكن التراجع'), findsWidgets);
        await t.tap(find.text('إلغاء'));
        await t.pumpAndSettle();
        expect(state.logEntries.length, n);
        final err = await t.runAsync(() => state.clearSystemLog());
        await t.pumpAndSettle();
        expect(err, isNull);
        expect(state.logEntries, isEmpty);
        expect(state.logPurge.manualBy, 'm1');
        expect(state.logPurge.manualCount, n);
        expect(
          find.textContaining(state.member('m1')!.name),
          findsWidgets,
        );
        expect(find.byKey(const Key('log-clear')), findsNothing);
      },
    ),
  );
  testWidgets(
    '304 manager edits a member within his own permissions only',
    (t) => shot(
      t,
      '304_mgr_perms_locked',
      () => const SizedBox(),
      user: 'm2',
      act: (t) async {
        final mgr = state.member('m2')!;
        mgr.perms = [
          ...kAllPerms.where((k) => k != 'clients.delete' && !isManagerPerm(k)),
          kTeamPerms,
        ];
        expect(state.canEditPermsOf(state.member('m3')!), isTrue);
        expect(state.canEditPermsOf(mgr), isFalse);
        await t.pumpWidget(app(const MemberPermsScreen(memberId: 'm3')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('perm-row-team')), findsNothing);
        final before = effectivePerms(state.member('m3')!);
        await t.tap(find.byKey(const ValueKey('perm-clients.delete')));
        await t.pumpAndSettle();
        expect(find.textContaining('حفظ ·'), findsNothing);
        final fitted = state.fitPerms({...before, 'clients.delete'}, before);
        expect(fitted.contains('clients.delete'), isFalse);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/304_mgr_perms_locked.png'),
        );
      },
    ),
  );
  testWidgets(
    '305 owner sees «إدارة الأعضاء» for the manager and can take it away',
    (t) => shot(
      t,
      '305_owner_team_perms',
      () => const MemberPermsScreen(memberId: 'm2'),
      act: (t) async {
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('perm-row-team')),
          300,
        );
        expect(find.byKey(const ValueKey('perm-team.add')), findsOneWidget);
        final m2 = state.member('m2')!;
        expect(effectivePerms(m2).where(isTeamPerm).length, 3);
        await t.runAsync(
          () => state.setMemberPerms(
            m2,
            effectivePerms(m2)..removeWhere(isTeamPerm),
          ),
        );
        expect(m2.perms!.contains(kTeamOff), isTrue);
        expect(effectivePerms(m2).any(isTeamPerm), isFalse);
        state.me = m2;
        expect(state.canAddMembers, isFalse);
        expect(state.canEditPermsOf(state.member('m3')!), isFalse);
        expect(state.canStopMember(state.member('m3')!), isFalse);
        expect(state.canOpenMember(state.member('m3')!), isFalse);
        await t.pumpWidget(app(const TeamScreen()));
        await t.pumpAndSettle();
        expect(find.text('إضافة عضو'), findsNothing);
      },
    ),
  );
  testWidgets(
    '306 manager with only «stop» can deactivate but not edit data',
    (t) => shot(
      t,
      '306_mgr_stop_only',
      () => const SizedBox(),
      user: 'm2',
      act: (t) async {
        state.member('m2')!.perms = [
          ...kAllPerms.where((k) => !isManagerPerm(k)),
          kTeamStop,
        ];
        await t.pumpWidget(app(const AddMemberScreen(memberId: 'm3')));
        await t.pumpAndSettle();
        expect(find.textContaining('تقدر توقف حساب'), findsOneWidget);
        expect(find.text('الحساب مفعّل'), findsOneWidget);
        await t.tap(find.byType(Switch));
        await t.pumpAndSettle();
        await t.tap(find.text('حفظ العضو'));
        await t.pumpAndSettle();
        await t.tap(find.text('إيقاف'));
        await t.pump();
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump(const Duration(milliseconds: 300));
        expect(state.member('m3')!.active, isFalse);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../build/screens/306_mgr_stop_only.png'),
        );
      },
    ),
  );
  testWidgets(
    '307 permission-change notice says nothing about what changed',
    (t) => shot(
      t,
      '307_perm_notice',
      () => const SizedBox(),
      act: (t) async {
        final m3 = state.member('m3')!;
        await t.runAsync(
          () => state.setMemberPerms(m3, effectivePerms(m3)..add('clients.delete')),
        );
        final n = state.notices.lastWhere((x) => x.ref == 'perms:m3');
        expect(n.title, 'تم تعديل صلاحياتك');
        expect(n.body.contains('صلاحياتي'), isFalse);
        expect(n.body.contains('حذف'), isFalse);
      },
    ),
  );
  test('308 «إدارة الأعضاء» defaults: manager on, team.off off, staff never', () {
    final mgrOld = Member(id: 'x', name: 'م', phone: '0', passwordHash: '', role: Role.manager, job: 'مدير المكتب', perms: ['clients.view']);
    expect(effectivePerms(mgrOld).where(isTeamPerm).length, 3);
    final mgrOff = Member(id: 'y', name: 'م', phone: '0', passwordHash: '', role: Role.manager, job: 'مدير المكتب', perms: ['clients.view', kTeamOff]);
    expect(effectivePerms(mgrOff).any(isTeamPerm), isFalse);
    final staff = Member(id: 'z', name: 'ع', phone: '0', passwordHash: '', role: Role.staff, job: 'موظف', perms: ['clients.view', kTeamPerms]);
    expect(effectivePerms(staff).any(isTeamPerm), isFalse);
    expect(storedPerms(staff, {'clients.view', kTeamAdd}).any(isTeamPerm), isFalse);
    expect(permsTotalFor(manager: true) - permsTotalFor(manager: false), 6);
  });


  // ================= 1.44 =================
  testWidgets(
    '310 added kind: time left and options to rename within 24 hours',
    (t) => shot(
      t,
      '310_kind_rename_window',
      () => const AddFormTypeScreen(fileId: 'f1'),
      act: (t) async {
        await t.runAsync(() => state.addKind(FormKind('نموذج 7 تجريبي', 30, custom: true)));
        await t.runAsync(() => state.saveForm(TaxForm(id: 'k1', fileId: 'f1', name: 'نموذج 7 تجريبي', days: 30, noticeDate: DateTime.now(), createdBy: 'm1')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('kind-left-نموذج 7 تجريبي')), findsOneWidget);
        expect(find.text('يمكن تعديل الاسم أو حذفه خلال 24 ساعة'), findsOneWidget);
        expect(find.byKey(const Key('kind-opts-نموذج 19 ضرائب')), findsNothing);
        await t.ensureVisible(find.byKey(const Key('kind-opts-نموذج 7 تجريبي')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('kind-opts-نموذج 7 تجريبي')));
        await t.pump(const Duration(milliseconds: 500)); // الصف له ضغطتان، فتُحسم الضغطة بعد مهلتها
        await t.pumpAndSettle();
        expect(find.text('تعديل الاسم'), findsOneWidget);
        expect(find.text('حذف من القائمة'), findsOneWidget);
        await t.tap(find.text('تعديل الاسم'));
        await t.pumpAndSettle();
        expect(find.textContaining('سجل واحد سبق تسجيله'), findsOneWidget);
        // الحفظ من الشاشة يكتب على الجهاز (لا يكتمل في وقت الاختبار الوهمي)، فيُغلق النموذج ويُعدَّل من الحالة.
        await t.tap(find.text('إلغاء').last);
        await t.pumpAndSettle();
        final k = state.kinds.firstWhere((k) => k.name == 'نموذج 7 تجريبي');
        expect(await t.runAsync(() => state.renameKind(k, 'نموذج 7 مصحح')), isNull);
        await t.pumpAndSettle();
        expect(state.forms.firstWhere((f) => f.id == 'k1').name, 'نموذج 7 مصحح');
        expect(find.text('نموذج 7 مصحح', skipOffstage: false), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '311 adding a kind shows the 24-hour note',
    (t) => shot(
      t,
      '311_kind_add_note',
      () => const AddFormTypeScreen(fileId: 'f1'),
      act: (t) async {
        await t.tap(find.text('نموذج آخر باسم حر'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('kind-edit-window-note')), findsOneWidget);
        expect(find.textContaining('متاح لمدة 24 ساعة فقط'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '312 staff: no rename options, and none after 24 hours',
    (t) => shot(
      t,
      '312_kind_locked',
      () => const AddFormTypeScreen(fileId: 'f1'),
      user: 'm3',
      act: (t) async {
        await t.runAsync(() => state.addKind(FormKind('نموذج من عضو', 30, custom: true)));
        await t.pumpAndSettle();
        expect(find.text('نموذج من عضو'), findsOneWidget);
        expect(find.byKey(const Key('kind-opts-نموذج من عضو')), findsNothing);
        state.me = state.member('m1');
        state.kinds.firstWhere((k) => k.name == 'نموذج من عضو').createdAt =
            DateTime.now().millisecondsSinceEpoch - const Duration(hours: 25).inMilliseconds;
        state.notifyListeners();
        await t.pumpAndSettle();
        expect(find.byKey(const Key('kind-opts-نموذج من عضو')), findsNothing);
        expect(find.byKey(const Key('kind-left-نموذج من عضو')), findsNothing);
      },
    ),
  );

  testWidgets(
    '313 appeal form numbers: options beside an added number only',
    (t) => shot(
      t,
      '313_appeal_type_opts',
      () => Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => pickFromList(
                c,
                title: 'على النموذج رقم',
                options: state.appealFormTypes,
                addLabel: 'إضافة جديد',
                trailing: (sc, o) => state.canEditAppealType(o)
                    ? CardOptionsBtn(key: Key('appeal-opts-$o'), title: o, actions: () => const [])
                    : null,
              ),
              child: const Text('فتح القائمة'),
            ),
          ),
        ),
      ),
      act: (t) async {
        await t.runAsync(() => state.addAppealFormType('نموذج 9 تجريبي'));
        await t.tap(find.text('فتح القائمة'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('appeal-opts-نموذج 9 تجريبي')), findsOneWidget);
        expect(find.byType(CardOptionsBtn), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '314 office logo: with or without, chosen on the request and remembered',
    (t) => shot(
      t,
      '314_office_logo_choice',
      () => const SizedBox(),
      act: (t) async {
        await t.runAsync(() => state.addDemoRequests());
        final r = state.requests.firstWhere((x) => x.id == 'demo-f1-$kDisputeId');
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: RequestDetailScreen(requestId: r.id))));
        await t.pumpAndSettle();
        expect(state.officeLogoOnForms, isTrue);
        final seg = find.byKey(const Key('office-logo-seg'));
        await t.ensureVisible(seg);
        await t.pumpAndSettle();
        expect(find.descendant(of: seg, matching: find.text('بشعار المكتب')), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/314a_detail_logo.png'));
        await t.tap(find.text('بدون شعار المكتب'));
        await t.pumpAndSettle();
        expect(state.officeLogoOnForms, isFalse);
        expect(state.prefs.getBool('officeLogoOnForms'), isFalse);
        // الطلب الجديد يأخذ آخر اختيار
        await t.pumpWidget(app(KeyedSubtree(key: UniqueKey(), child: RequestFillScreen(templateId: kDisputeId, fileId: 'f1'))));
        await t.pumpAndSettle();
        final seg2 = find.byKey(const Key('office-logo-seg'));
        await t.scrollUntilVisible(seg2, 300, scrollable: find.byType(Scrollable).first);
        await t.pumpAndSettle();
        expect(find.text('ملفا PDF وWord'), findsOneWidget);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/314b_fill_logo.png'));
        await t.tap(find.text('بشعار المكتب'));
        await t.pumpAndSettle();
        expect(state.officeLogoOnForms, isTrue);
      },
    ),
  );

  // ================= 1.58: حذف عضو نهائياً =================
  testWidgets(
    '320 delete member: button at the end of his page',
    (t) => shot(
      t,
      '158_member_page',
      () => const AddMemberScreen(memberId: 'm3'),
      act: (t) async {
        await t.scrollUntilVisible(find.byKey(const Key('member-delete')), 300, scrollable: find.byType(Scrollable).first);
        expect(find.text('الحساب مفعّل'), findsOneWidget);
      },
    ),
  );
  testWidgets(
    '321 delete member: warning says what stays, wrong password deletes nothing',
    (t) => shot(
      t,
      '158_member_warning',
      () => const TeamScreen(),
      act: (t) async {
        final name = state.member('m3')!.name;
        final open = state.openTasksOfMember('m3');
        expect(open, greaterThan(0));
        final tasksBefore = state.tasks.where((x) => x.assigneeId == 'm3').length;
        await t.tap(find.text(name));
        await t.pumpAndSettle();
        expect(find.byType(AddMemberScreen), findsOneWidget);
        await t.scrollUntilVisible(find.byKey(const Key('member-delete')), 300, scrollable: find.byType(Scrollable).first);
        await t.tap(find.byKey(const Key('member-delete')));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('حذف $name نهائياً؟'), findsOneWidget);
        expect(find.textContaining('أعماله لا تُحذف'), findsOneWidget);
        expect(find.textContaining('لم يُنجز بعد'), findsOneWidget);
        expect(find.textContaining('الحذف نهائي'), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/158_member_warning_dialog.png'));
        await t.tap(find.text('متابعة الحذف'));
        await t.pump(const Duration(milliseconds: 1200));
        await t.enterText(find.byType(TextField).last, '000000');
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.text('تأكيد الحذف'));
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('كلمة المرور غير صحيحة، ولم يُحذف شيء'), findsOneWidget);
        expect(state.member('m3')!.deleted, isFalse);
        await t.enterText(find.byType(TextField).last, '123456');
        await t.pump(const Duration(milliseconds: 600));
        await t.tap(find.text('تأكيد الحذف'));
        // الحفظ كتابة حقيقية على القرص: نتبادل بين انتظارها ورسم الشاشة.
        for (var i = 0; i < 12; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await t.pump(const Duration(milliseconds: 150));
        }
        final gone = state.member('m3')!;
        expect(gone.deleted, isTrue);
        expect(gone.name, name);
        expect([gone.phone, gone.passwordHash, gone.email, gone.photoRemoteId, gone.job], everyElement(isEmpty));
        expect(state.tasks.where((x) => x.assigneeId == 'm3').length, tasksBefore);
        expect(state.activeMembers.any((m) => m.id == 'm3'), isFalse);
        expect(state.officeMembers.any((m) => m.id == 'm3'), isFalse);
        expect(state.canOpenMember(gone), isFalse);
        expect(state.canStopMember(gone), isFalse);
        expect(state.canEditPermsOf(gone), isFalse);
        expect(state.logEntries.first.action, contains('حذف عضو نهائياً'));
        await t.runAsync(() => state.reload());
        expect(state.member('m3')!.deleted, isTrue);
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        expect(find.byType(AddMemberScreen), findsNothing);
        expect(find.byType(TeamScreen), findsOneWidget);
        expect(find.text(name), findsNothing);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/158_team_after.png'));
        await t.pumpWidget(app(const AssignedTasksScreen()));
        await t.pumpAndSettle();
        expect(find.textContaining(name), findsWidgets);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/158_task_after.png'));
      },
    ),
  );
  testWidgets(
    '322 delete member: a manager needs the owner to switch it on, and never deletes a manager',
    (t) => shot(
      t,
      '158_mgr_none',
      () => const SizedBox(),
      user: 'm2',
      act: (t) async {
        final mgr = state.member('m2')!;
        final staff = state.member('m3')!;
        expect(state.canDeleteMember(staff), isFalse);
        expect(await t.runAsync(() => state.deleteMember(staff)), isFalse);
        await t.pumpWidget(app(const AddMemberScreen(memberId: 'm3')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('member-delete')), findsNothing);
        mgr.perms = [...kManagerPerms, kTeamDelete];
        expect(state.canDeleteMember(staff), isTrue);
        expect(state.canDeleteMember(mgr), isFalse);
        expect(state.canDeleteMember(state.member('m1')!), isFalse);
        final other = Member(id: 'mX', name: 'م', phone: '0', passwordHash: '', role: Role.manager, job: 'مدير المكتب');
        expect(state.canDeleteMember(other), isFalse);
        state.me = state.member('m1');
        expect(state.canDeleteMember(other), isTrue);
        expect(state.canDeleteMember(state.me!), isFalse);
        state.me = mgr;
      },
    ),
  );
  testWidgets(
    '323 owner switches «حذف عضو نهائياً» on for the manager, never with «كل الصلاحيات»',
    (t) => shot(
      t,
      '158_mgr_perms',
      () => const MemberPermsScreen(memberId: 'm2'),
      act: (t) async {
        final box = find.byKey(const ValueKey('perm-team.delete'));
        await t.tap(find.text('كل الصلاحيات'));
        await t.pumpAndSettle();
        expect(find.textContaining('لا تغييرات'), findsOneWidget);
        await t.scrollUntilVisible(box, 300, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(box);
        await t.pumpAndSettle();
        await t.tap(box);
        await t.pumpAndSettle();
        expect(find.textContaining('تغيير واحد'), findsOneWidget);
      },
    ),
  );
  test('324 «حذف عضو نهائياً» defaults: off for every manager, old or new, and from templates', () {
    Member mgr(List<String>? perms) => Member(id: 'x', name: 'م', phone: '0', passwordHash: '', role: Role.manager, job: 'مدير المكتب', perms: perms);
    expect(effectivePerms(mgr(null)).contains(kTeamDelete), isFalse);
    expect(effectivePerms(mgr(['clients.view'])).contains(kTeamDelete), isFalse);
    expect(effectivePerms(mgr([kTeamDelete, kTeamOff, kVaultOff])), {kTeamDelete});
    expect(storedPerms(mgr(null), {kTeamDelete}), containsAll([kTeamDelete, kTeamOff]));
    final staff = Member(id: 'z', name: 'ع', phone: '0', passwordHash: '', role: Role.staff, job: 'موظف', perms: [kTeamDelete]);
    expect(effectivePerms(staff), isEmpty);
    expect(storedPerms(staff, {kTeamDelete}), isEmpty);
    for (final t in kDefaultJobTemplates.values) {
      expect(t.contains(kTeamDelete), isFalse);
    }
    expect(Member.fromMap(staff.asDeleted().toMap()).deleted, isTrue);
  });
}
