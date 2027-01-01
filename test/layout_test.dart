// 1.59: كل شاشات التطبيق بأسماء وعناوين طويلة على مقاسات صغيرة وخط مكبر، بلا تجاوز للحدود ولا خطأ رسم.
import 'dart:io';
import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:alsayeh_office/screens/docs_screen.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/forms_screen.dart';
import 'package:alsayeh_office/screens/guide_screens.dart';
import 'package:alsayeh_office/screens/home_screen.dart';
import 'package:alsayeh_office/screens/library_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/mail_screen.dart';
import 'package:alsayeh_office/screens/more_screen.dart';
import 'package:alsayeh_office/screens/new_file_screen.dart';
import 'package:alsayeh_office/screens/permissions_screen.dart';
import 'package:alsayeh_office/screens/profile_screen.dart';
import 'package:alsayeh_office/screens/request_screens.dart';
import 'package:alsayeh_office/screens/returns_screen.dart';
import 'package:alsayeh_office/screens/search_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/setup_screen.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
import 'package:alsayeh_office/screens/tax_guide_screen.dart';
import 'package:alsayeh_office/screens/tax_offices_screen.dart';
import 'package:alsayeh_office/screens/trash_screen.dart';
import 'package:alsayeh_office/screens/v121_screens.dart';
import 'package:alsayeh_office/screens/vault_screens.dart';
import 'package:alsayeh_office/screens/welcome_screen.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show loadFonts;
import 'package:alsayeh_office/screens/recovery_screens.dart';

late AppState s;
final report = <String>[];
String get f => s.files.firstWhere((x) => x.isTax).id;
String get cl => s.clients.first.id;
TaxForm frm(bool Function(TaxForm) t) => s.forms.firstWhere(t, orElse: () => s.forms.first);

Map<String, Widget Function()> get screens => {
  'welcome': () => const WelcomeScreen(), 'login': () => const LoginScreen(), 'forgot': () => const ForgotPasswordScreen(), 'forgotemg': () => const ForgotPasswordScreen(emergency: true), 'email': () => const EmailScreen(), 'emergency': () => const EmergencyCodeScreen(), 'setup': () => const OwnerSetupScreen(),
  'home': () => const HomeScreen(), 'clients': () => const ClientsScreen(), 'client': () => ClientDetailScreen(clientId: cl), 'clientform': () => const ClientFormScreen(),
  'files': () => const FilesScreen(), 'file': () => FileScreen(fileId: f), 'legalfile': () => FileScreen(fileId: s.files.firstWhere((x) => !x.isTax, orElse: () => s.files.first).id), 'newfile': () => const NewFileScreen(), 'fileedit': () => TaxFileEditScreen(fileId: f), 'taxtags': () => TaxTagsScreen(fileId: f),
  'docs': () => DocsScreen(fileId: f), 'forms': () => const FormsScreen(), 'form': () => FormDetailScreen(formId: frm((x) => x.isForm).id), 'exam': () => FormDetailScreen(formId: frm((x) => x.isExam).id), 'decision': () => FormDetailScreen(formId: frm((x) => x.isDecision).id), 'addtype': () => AddFormTypeScreen(fileId: f), 'suit': () => SuitScreen(formId: frm((x) => x.isDecision).id),
  'returns': () => ReturnsScreen(fileId: f), 'obligations': () => const ObligationsScreen(),
  'assign': () => AssignTaskScreen(fileId: f), 'mytasks': () => const MyTasksScreen(), 'assigned': () => const AssignedTasksScreen(), 'urge': () => UrgeTaskScreen(taskId: s.tasks.first.id),
  'more': () => const MoreScreen(), 'team': () => const TeamScreen(), 'member': () => AddMemberScreen(memberId: s.members[2].id), 'addmember': () => const AddMemberScreen(), 'perms': () => MemberPermsScreen(memberId: s.members[2].id), 'permspanel': () => const PermissionsPanelScreen(),
  'aboutoffice': () => const AboutOfficeScreen(), 'aboutapp': () => const AboutAppScreen(), 'releases': () => const ReleasesScreen(), 'guide': () => const GuideScreen(), 'whatsnew': () => WhatsNewScreen(onDone: () {}),
  'library': () => const LibraryScreen(), 'offices': () => const TaxOfficesScreen(), 'taxguide': () => const TaxGuideScreen(), 'mail': () => const TaxMailScreen(), 'maillink': () => const MailLinkScreen(), 'mailguide': () => const ClientMailGuideScreen(),
  'search': () => const SearchScreen(initialQuery: 'شركة'), 'searchnone': () => const SearchScreen(initialQuery: 'زززز'), 'profile': () => const ProfileScreen(), 'themes': () => const ThemesScreen(), 'font': () => const FontSizeScreen(), 'holidays': () => const HolidaysScreen(), 'pw': () => const ChangePasswordScreen(), 'pwforced': () => const ChangePasswordScreen(forced: true),
  'backup': () => const BackupScreen(), 'reports': () => const ReportsScreen(), 'settings': () => const SettingsScreen(), 'syslog': () => const SystemLogScreen(), 'trash': () => const TrashScreen(),
  'vault': () => const VaultScreen(), 'vaultpin': () => const VaultPinScreen(change: false), 'contactlog': () => ContactLogScreen(clientId: cl), 'timeline': () => TimelineScreen(fileId: f), 'debts': () => const DebtsScreen(), 'debtform': () => DebtFormScreen(fileId: f), 'savings': () => const SavingsScreen(), 'weekly': () => const WeeklySummaryScreen(),
  'templates': () => const RequestTemplatesScreen(), 'submitted': () => const SubmittedRequestsScreen(), 'customtpl': () => const CustomTemplateScreen(),
  if (s.debts.isNotEmpty) 'debt': () => DebtDetailScreen(debtId: s.debts.first.id),
  if (s.debts.isNotEmpty) 'installments': () => InstallmentPlanScreen(debtId: s.debts.first.id),
  if (s.requests.isNotEmpty) 'request': () => RequestDetailScreen(requestId: s.requests.first.id),
  for (final d in s.requestTemplates) 'fill_${d.id}': () => RequestFillScreen(templateId: d.id, fileId: f),
};

Future<void> boot(WidgetTester t, String theme, {bool empty = false}) async {
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true, 'themeId': theme, 'sessionUserId': 'm1', 'lastBackupAt': DateTime.now().toIso8601String(), 'lastSeenBuild-m1': 99});
    s = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('rvui')), demoMode: true);
    await s.init();
    const long = 'الشركة المصرية العالمية المتحدة للاستيراد والتصدير والتوكيلات التجارية والمقاولات العامة ش.م.م';
    for (final x in s.files.take(3)) { x.title = long; x.address = '125 شارع الجيش متفرع من طريق الحرية أمام مسجد القائد إبراهيم، محطة الرمل، الإسكندرية'; await s.repo.upsert('files', x.toMap()); }
    for (final x in s.clients.take(2)) { x.name = 'عبد الرحمن محمد عبد المنعم إبراهيم السيد الشرقاوي'; await s.repo.upsert('clients', x.toMap()); }
    for (final x in s.forms.take(3)) { x.impact = '1234567890.55'; x.notes = 'ملاحظة طويلة جداً ' * 12; }
    final tf = s.files.firstWhere((x) => x.isTax);
    s.debts.add(DebtCase.fromMap({...DebtCase(id: 'dd', fileId: tf.id).toMap(), 'amount': '12345678.90', 'taxType': 'قيمة مضافة', 'period': '2020/2023'}));
  });
}

Widget host(Widget home, double scale) => ChangeNotifierProvider.value(value: s, child: Consumer<AppState>(builder: (_, st, _) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(st.palette), locale: const Locale('ar', 'EG'), supportedLocales: const [Locale('ar', 'EG')], localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (c, ch) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: ch!), home: home)));

Future<void> run(WidgetTester t, String tag, Size size, double scale, String theme, {bool desktop = false, bool inShell = false}) async {
  debugDesktop = desktop;
  await boot(t, theme);
  t.view.physicalSize = size; t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final only = Platform.environment['ONLY'];
  final old = FlutterError.onError;
  final all = <String>[];
  for (final e in screens.entries) {
    if (only != null && !only.split(',').contains(e.key)) continue;
    final errs = <String>[];
    FlutterError.onError = (d) { final m = d.exceptionAsString().split('\n').first; final w = RegExp(r'file:///[^\s]+lib/([^\s]+)').firstMatch(d.toString())?.group(1) ?? ''; errs.add('$m @ $w'); };
    try {
      await t.pumpWidget(host(KeyedSubtree(key: UniqueKey(), child: e.value()), scale));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 300)); }
      // مر على الشاشة كلها لآخرها
      final sc = find.byType(Scrollable);
      for (var k = 0; k < 8 && sc.evaluate().isNotEmpty; k++) {
        for (final el in sc.evaluate().take(3)) { final st = (el as StatefulElement).state as ScrollableState; if (st.position.hasContentDimensions && st.position.axis == Axis.vertical && st.position.pixels < st.position.maxScrollExtent) st.position.jumpTo((st.position.pixels + size.height * .7).clamp(0, st.position.maxScrollExtent)); }
        await t.pump(const Duration(milliseconds: 60));
      }
      for (final el in sc.evaluate().take(3)) { final st = (el as StatefulElement).state as ScrollableState; if (st.position.hasContentDimensions && st.position.axis == Axis.vertical) st.position.jumpTo(0); }
      await t.pump(const Duration(milliseconds: 100));
    } catch (x) { errs.add('THROW $x'.split('\n').first); }
    final tk = t.takeException(); if (tk != null) errs.add('TAKE ${'$tk'.split('\n').first}');
    FlutterError.onError = old;
    all.addAll([for (final m in errs.toSet()) '$tag ${e.key}: $m']);
  }
  debugDesktop = null;
  expect(all, isEmpty);
}

void main() {
  setUpAll(loadFonts);
  final cfg = <String, Future<void> Function(WidgetTester)>{
    'm360': (t) => run(t, 'm360', const Size(360, 640), 1, 'charcoal_day'),
    'm360big': (t) => run(t, 'm360big', const Size(360, 720), 1.5, 'charcoal_night'),
    'm360f124': (t) => run(t, 'm360f124', const Size(360, 720), 1.24, 'charcoal_day'),
    'm390': (t) => run(t, 'm390', const Size(393, 851), 1.15, 'blue_night'),
    'd1093': (t) => run(t, 'd1093', const Size(1093, 575), 1, 'charcoal_day', desktop: true),
    'd1366big': (t) => run(t, 'd1366big', const Size(1366, 720), 1.24, 'green_night', desktop: true),
  };
  for (final e in cfg.entries) { testWidgets('cfg_${e.key}', e.value, timeout: const Timeout(Duration(minutes: 12))); }
}
