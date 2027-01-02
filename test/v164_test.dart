// 1.64: تغيير كلمة المرور بلا توقف للمزامنة، والخروج من الأجهزة، و«أجهزتي»، على منطق الخادم الحقيقي (Code.gs داخل node).
import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/demo_data.dart' show hashPassword;
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/permissions.dart';
import 'package:alsayeh_office/data/sync_repository.dart';
import 'package:alsayeh_office/screens/devices_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/more_screen.dart';
import 'package:alsayeh_office/screens/permissions_screen.dart';
import 'package:alsayeh_office/screens/profile_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/widgets/nav.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;
import 'sync_test.dart' show settle;
import 'v159_test.dart' show NodeServer;
import 'v159_ui_test.dart' as ui;

const ownerPw = 'maktab7349', pw1 = 'awwal111x', pw2 = 'thani222x', pw3 = 'thaleth333x', phone = '01000000009';

Directory dirOf(AppState s) => (s.repo as SyncRepository).local.root;

Future<AppState> open(NodeServer srv, String name, {Directory? dir, String type = 'm', Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true, ...prefs});
  final st = AppState(repository: SyncRepository(LocalRepository(rootOverride: dir ?? Directory.systemTemp.createTempSync('v164')), srv, autoSync: false)..device = (name: name, type: type), demoMode: false);
  await st.init();
  return st;
}

Future<void> sync(AppState a) async {
  await a.repo.sync();
  await settle();
  await settle();
}

/// مكتب: المالك على جهازه، وعضو على جهازين.
Future<(NodeServer, AppState, AppState, AppState)> office() async {
  final srv = await NodeServer.start();
  addTearDown(srv.stop);
  final o = await open(srv, 'OWNER-PC', type: 'p');
  await o.createOwner(name: 'إسلام السايح', phone: kOwnerPhone, password: ownerPw);
  await sync(o);
  await o.saveMember(Member(id: 'x', name: 'أحمد محمد علي', phone: phone, passwordHash: hashPassword(pw1), role: Role.staff, job: 'محاسب', perms: ['clients.view', 'clients.add', 'clients.edit']));
  await sync(o);
  final a = await open(srv, 'Samsung Galaxy S24');
  expect(await a.loginAsync(phone, pw1), isNull);
  await sync(a);
  final b = await open(srv, 'OFFICE-PC', type: 'p');
  expect(await b.loginAsync(phone, pw1), isNull);
  await sync(b);
  return (srv, o, a, b);
}

Future<bool> onServer(NodeServer srv, String id) async => (await srv.send({'ctl': 'rows', 'c': 'clients'}) as List).any((r) => r[0] == id);
Future<String> serverHash(NodeServer srv) async => '${(jsonDecode('${(await srv.send({'ctl': 'rows', 'c': 'members'}) as List).lastWhere((r) => r[0] == 'x')[3]}') as Map)['passwordHash']}';
Future<void> add(AppState s, String id) => s.saveClient(Client(id: id, name: 'عميل $id', phone: '01000000000'));

/// ينتظر ما يأتي بعد رد الخادم.
Future<void> until(WidgetTester t, Finder f) async {
  for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
    await ui.wait(t, 1);
  }
  await ui.wait(t, 3);
  if (f.evaluate().isEmpty) debugPrint('نصوص: ${t.widgetList<Text>(find.byType(Text)).map((x) => x.data).take(60).join(' | ')}');
  expect(f, findsOneWidget);
}

void main() {
  AppState.onDone = (_) {};

  test('1.64: «لا»: الجهاز الآخر يكمل بالجديدة بلا توقف ولا ضياع، والقديمة لا تُكتب', () async {
    final (srv, _, a, b) = await office();
    await add(b, 'b1'); // لم يُرفع
    expect(await a.changePassword(pw1, pw2), isNull);
    expect(await a.otherDevices(), 1);
    await sync(b);
    expect(b.me?.id, 'x');
    expect(b.repo.syncAlert, isNull);
    expect(b.me!.passwordHash, hashPassword(pw2));
    expect(await onServer(srv, 'b1'), isTrue);
    await add(b, 'b2');
    await sync(b);
    expect(await onServer(srv, 'b2'), isTrue);
    expect((b.repo as SyncRepository).pending, 0);
    await b.logout();
    await settle();
    expect(await b.loginAsync(phone, pw1), 'كلمة المرور غير صحيحة');
    srv.offline = true;
    expect(await b.loginAsync(phone, pw2), isNull, reason: 'الجديدة محفوظة على الجهاز بلا إنترنت');
    srv.offline = false;
  });

  test('1.64: «نعم»: يخرج عند أول اتصال، وما لم يُرفع يبقى ويُرفع بعد الدخول بالجديدة', () async {
    final (srv, _, a, b) = await office();
    srv.offline = true;
    await add(b, 'b1');
    await sync(b);
    expect(b.me, isNotNull, reason: 'بلا إنترنت يبقى مفتوحاً');
    srv.offline = false;
    await a.changePassword(pw1, pw2);
    expect(await a.otherDevices(), 1);
    expect(await a.signOutOtherDevices(), isTrue);
    expect(a.devicesOf('x')!.single.me, isTrue);
    await sync(a);
    expect(a.me, isNotNull);
    await sync(b);
    expect(b.me, isNull);
    expect(b.takeSignedOutNote(), contains('محفوظ على الجهاز'));
    expect(await onServer(srv, 'b1'), isFalse);
    expect(b.repo.syncAlert, isNull);
    expect(await b.loginAsync(phone, pw1), 'كلمة المرور غير صحيحة');
    srv.offline = true;
    expect(await b.loginAsync(phone, pw1), contains('اتصال'));
    srv.offline = false;
    // إغلاق البرنامج وفتحه: التعديل ما زال محفوظاً.
    final b2 = await open(srv, 'OFFICE-PC', dir: dirOf(b), type: 'p');
    expect(b2.me, isNull);
    expect((b2.repo as SyncRepository).pending, greaterThan(0));
    expect(await b2.loginAsync(phone, pw2), isNull);
    await sync(b2);
    expect(await onServer(srv, 'b1'), isTrue);
    expect(b2.me, isNotNull);
    expect(await serverHash(srv), hashPassword(pw2));
  });

  test('1.64: تغييران متتاليان وجهاز بلا إنترنت، ثم يتصل', () async {
    final (srv, _, a, b) = await office();
    await add(b, 'b1');
    await a.changePassword(pw1, pw2);
    await sync(a);
    await a.changePassword(pw2, pw3);
    await sync(a);
    await b.updateMyProfile(name: 'أحمد محمد علي حسن'); // سجل فيه الكلمة الأولى
    await sync(b);
    await sync(b);
    expect(b.me!.passwordHash, hashPassword(pw3));
    expect(await serverHash(srv), hashPassword(pw3));
    expect(await onServer(srv, 'b1'), isTrue);
    await sync(a);
    expect(a.me!.name, 'أحمد محمد علي حسن');
  });

  test('1.64: تغيير و«نعم» بلا إنترنت: يتمان مع أول اتصال', () async {
    final (srv, _, a, b) = await office();
    srv.offline = true;
    expect(await a.changePassword(pw1, pw2), isNull);
    expect(await a.otherDevices(), isNull);
    expect(await a.signOutOtherDevices(), isFalse);
    await a.logout();
    expect(await a.loginAsync(phone, pw2), isNull, reason: 'الكلمة التي وضعها هنا تفتح قبل رفعها');
    srv.offline = false;
    await a.logout();
    expect(await a.loginAsync(phone, pw2), isNull, reason: 'ومع الإنترنت قبل رفعها');
    await sync(a);
    await sync(a);
    expect(await serverHash(srv), hashPassword(pw2));
    expect(a.repo.signOutPending, isFalse);
    await sync(b);
    expect(b.me, isNull);
  });

  test('1.64: غُيّرت على جهازين: الأحدث تبقى، والجهازان يكملان', () async {
    final (srv, _, a, b) = await office();
    srv.offline = true;
    await a.changePassword(pw1, pw2);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    srv.offline = false;
    await b.changePassword(pw1, pw3);
    await sync(b);
    await sync(a);
    await sync(a);
    await sync(b);
    for (final d in [a, b]) {
      expect(d.repo.syncAlert, isNull);
      expect(d.me!.passwordHash, hashPassword(pw3));
    }
    expect(await serverHash(srv), hashPassword(pw3));
  });

  test('1.64: المالك غيّر كلمة العضو أو أوقفه: أجهزته تخرج، وبعد الدخول يكمل', () async {
    final (srv, o, a, b) = await office();
    final m = o.member('x')!;
    m
      ..passwordHash = hashPassword(pw2)
      ..mustChangePassword = true;
    await o.saveMember(m, passwordChanged: true);
    await sync(o);
    for (final d in [a, b]) {
      await sync(d);
      expect(d.me, isNull);
    }
    expect(await a.loginAsync(phone, pw2), isNull);
    await sync(a);
    expect(a.me!.mustChangePassword, isTrue);
    expect(await a.changePassword(pw2, pw3), isNull);
    expect(await a.otherDevices(), 0, reason: 'لا سؤال بلا أجهزة أخرى');
    o.member('x')!.job = 'محامٍ';
    await o.saveMember(o.member('x')!);
    await sync(o);
    await sync(a);
    expect(a.me, isNotNull, reason: 'تعديل آخر من المالك لا يُخرج أحداً ولا يعيد كلمته');
    expect(await serverHash(srv), hashPassword(pw3));
    o.member('x')!.active = false;
    await o.saveMember(o.member('x')!);
    await sync(o);
    await sync(a);
    expect(a.me, isNull);
    expect(a.takeSignedOutNote(), contains('موقوف'));
    expect(await a.loginAsync(phone, pw3), contains('موقوف'));
    o.member('x')!.active = true;
    await o.saveMember(o.member('x')!);
    await sync(o);
    expect(await a.loginAsync(phone, pw3), isNull);
    await sync(a);
    expect(a.me?.active, isTrue);
  });

  test('1.64: البصمة: تفتح بعد «لا»، وبعد «نعم» تطلب الجديدة مرة ثم تعود', () async {
    final (_, _, a, b) = await office();
    await b.setBiometric(true);
    await b.logout();
    await settle();
    await a.loadDevices();
    expect(a.devicesOf('x'), hasLength(1), reason: 'من خرج بنفسه يختفي');
    await a.changePassword(pw1, pw2);
    await sync(a);
    expect(b.biometricNeedsPassword, isFalse);
    b.loginAs(b.biometricUser!);
    await sync(b);
    expect(b.me!.passwordHash, hashPassword(pw2));
    expect(b.repo.syncAlert, isNull);
    await a.signOutOtherDevices();
    await sync(b);
    expect(b.me, isNull);
    expect(b.biometricUser, isNotNull);
    expect(b.biometricNeedsPassword, isTrue);
    expect(await b.loginAsync(phone, pw2), isNull);
    await sync(b);
    await b.logout();
    await settle();
    expect(b.biometricNeedsPassword, isFalse);
    b.loginAs(b.biometricUser!);
    await sync(b);
    expect(b.me, isNotNull);
  });

  test('1.64: الاستعادة بالكود: باقي الأجهزة تكمل حتى يختار الخروج', () async {
    final (srv, _, a, b) = await office();
    expect(await a.emailStart('x@example.com', current: pw1), isNull);
    expect(await a.emailConfirm(await srv.lastCode('x@example.com')), isNull);
    await srv.send({'ctl': 'cacheClear', 'p': 'cq_'});
    await a.logout();
    await settle();
    expect(await a.recoverStart(phone), isNull);
    final (e, token) = await a.recoverCheck(phone, await srv.lastCode('x@example.com'));
    expect(e, isNull);
    expect(await a.recoverSet(phone, token, pw2), isNull);
    expect(await a.loginAsync(phone, pw2), isNull);
    expect(await a.otherDevices(), 1);
    await sync(b);
    expect(b.me!.passwordHash, hashPassword(pw2));
    await a.signOutOtherDevices();
    await sync(b);
    expect(b.me, isNull);
  });

  test('1.64: «أجهزتي» وصلاحية «أجهزة الأعضاء»', () async {
    final (srv, o, a, b) = await office();
    expect(await a.loadDevices(), isNull);
    expect(a.devices!.keys, ['x']);
    expect(a.devicesOf('x')!.map((d) => '${d.title}|${d.sub}'), ['Samsung Galaxy S24|موبايل · متصل الآن', 'OFFICE-PC|كمبيوتر · آخر اتصال منذ قليل']);
    expect(a.canSeeDevices(a.member('m1')!), isFalse);
    expect(await a.signOutDevices(a.member('m1')!), isNotNull, reason: 'الخادم يرفض ولو طُلب مباشرة');
    expect(await a.signOutDevices(a.me!, d: a.devicesOf('x')!.last), isNull);
    expect(a.devicesOf('x'), hasLength(1));
    await sync(b);
    expect(b.me, isNull);
    await sync(a);
    expect(a.me, isNotNull);
    // مدير بالصلاحية: يرى الكل عدا المالك.
    await o.saveMember(Member(id: 'mg', name: 'مدير', phone: '01000000008', passwordHash: hashPassword(pw1), role: Role.manager, job: 'مدير المكتب'));
    await sync(o);
    final g = await open(srv, 'MANAGER');
    expect(await g.loginAsync('01000000008', pw1), isNull);
    await sync(g);
    await g.loadDevices();
    expect(g.devices!.keys, ['mg']);
    await o.setMemberPerms(o.member('mg')!, {...effectivePerms(o.member('mg')!), kDevicesOut});
    await sync(o);
    await sync(g);
    await g.loadDevices();
    expect(g.devices!.keys.toSet(), {'mg', 'x'});
    expect(g.canSignOutDevices(g.member('m1')!), isFalse);
    expect(await g.signOutDevices(g.member('m1')!), isNotNull);
    expect(await g.signOutDevices(g.member('x')!), isNull);
    await sync(a);
    expect(a.me, isNull);
    await o.loadDevices();
    expect(o.devices!.keys.toSet(), {'m1', 'mg', 'x'});
  });

  test('1.64: جهاز عليه حسابان: خروج أحدهما لا يمس الآخر', () async {
    final (srv, o, a, b) = await office();
    await add(b, 'b1');
    await b.logout();
    expect(await b.loginAsync(kOwnerPhone, ownerPw), isNull);
    await settle();
    await a.signOutDevices(a.me!, d: null);
    await sync(b);
    expect(b.me?.role, Role.owner);
    await o.loadDevices();
    expect(o.devicesOf('m1'), hasLength(2));
    await b.logout();
    expect(await b.loginAsync(phone, pw1), isNull);
    await sync(b);
    expect(await onServer(srv, 'b1'), isTrue);
  });

  test('1.64: الترقية: الدخول وما لم يُرفع (ومنه كلمة غُيّرت بلا إنترنت) يبقيان', () async {
    final (srv, _, a, b) = await office();
    srv.offline = true;
    await add(b, 'b1');
    await b.changePassword(pw1, pw2);
    await settle();
    // ملف المزامنة كما تكتبه 1.63: بلا رقم نسخة ولا علامة الكلمة الجديدة.
    final f = File('${dirOf(b).path}/sync.json');
    final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>..remove('v');
    for (final o in (j['outbox'] as Map).values) {
      (o as Map).remove('pw');
    }
    expect(j['prevPh'], hashPassword(pw1));
    await f.writeAsString(jsonEncode(j));
    final b2 = await open(srv, 'OFFICE-PC', dir: dirOf(b), type: 'p', prefs: {'sessionUserId': 'x', 'lastUserId': 'x'});
    expect(b2.me?.id, 'x');
    srv.offline = false;
    await sync(b2);
    await sync(b2);
    expect(b2.repo.syncAlert, isNull);
    expect(await serverHash(srv), hashPassword(pw2));
    expect(await onServer(srv, 'b1'), isTrue);
    await sync(a);
    expect(a.me!.passwordHash, hashPassword(pw2));
  });

  group('الشاشات', () {
    setUpAll(loadFonts);
    for (final desk in [false, true]) {
      final k = desk ? 'desk' : 'mob';
      Future<(NodeServer, AppState, AppState)> start(WidgetTester t) async {
        await ui.size(t, desk);
        late NodeServer srv;
        late AppState o, a;
        await t.runAsync(() async {
          srv = await NodeServer.start();
          final pc = await open(srv, 'OFFICE-PC', type: 'p');
          await pc.createOwner(name: 'إسلام السايح', phone: kOwnerPhone, password: ownerPw);
          await pc.saveMember(Member(id: 'mg', name: 'سارة عبد الرحمن', phone: '01000000008', passwordHash: hashPassword(pw1), role: Role.manager, job: 'مدير المكتب'));
          await pc.saveMember(Member(id: 'x', name: 'أحمد محمد علي', phone: phone, passwordHash: hashPassword(pw1), role: Role.staff, job: 'محاسب'));
          await pc.repo.sync();
          for (final (n, ty) in [('Samsung Galaxy Tab', 't'), ('LAPTOP-HOME', 'p')]) {
            await (await open(srv, n, type: ty)).loginAsync(kOwnerPhone, ownerPw);
          }
          a = await open(srv, 'Galaxy A15');
          await a.loginAsync(phone, pw1);
          await (await open(srv, 'ACCOUNTS-PC', type: 'p')).loginAsync(phone, pw1);
          o = await open(srv, desk ? 'EL-SAYEH-PC' : 'Samsung Galaxy S24', type: desk ? 'p' : 'm');
          await o.loginAsync(kOwnerPhone, ownerPw);
          await o.markWhatsNewSeen();
          o.emailPrompted = o.emergencyPrompted = true;
          await o.repo.sync();
          await settle();
        });
        u.s = o;
        addTearDown(srv.stop);
        return (srv, o, a);
      }

      testWidgets('1.64 $k: تغيير كلمة المرور ثم السؤال ثم «أجهزتي» ثم الخروج من جهاز', (t) async {
        final (_, o, _) = await start(t);
        await t.pumpWidget(u.host(Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => pushFull(c, const ProfileScreen()), child: const Text('open')))), 1));
        await t.tap(find.text('open'));
        await ui.wait(t);
        final btn = find.byKey(const Key('profile-devices'));
        if (btn.evaluate().isEmpty) await t.scrollUntilVisible(btn, 200, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(btn);
        await ui.wait(t, 1);
        await ui.shot(t, '164_${k}_profile');
        await t.tap(find.byKey(const Key('profile-devices')));
        await ui.wait(t);
        expect(find.text('هذا الجهاز'), findsOneWidget);
        expect(find.text('خروج'), findsNWidgets(3));
        expect(find.textContaining('مالك المكتب يرى'), findsNothing);
        await ui.shot(t, '164_${k}_devices');
        await t.tap(find.descendant(of: find.widgetWithText(AppCard, 'OFFICE-PC'), matching: find.text('خروج')));
        await ui.wait(t);
        expect(find.text('سيتم تسجيل الخروج من OFFICE-PC عند أول اتصال له بالإنترنت، ولن يفتح إلا بكلمة المرور. التعديلات التي لم تُرفع تبقى محفوظة عليه. لا تُحذف أي بيانات من المكتب.'), findsOneWidget);
        await ui.shot(t, '164_${k}_notice');
        await t.tap(find.text('متابعة'));
        await ui.wait(t);
        await t.enterText(ui.field('كلمة المرور'), 'غلط');
        await t.tap(find.widgetWithText(PBtn, 'تأكيد'));
        await ui.wait(t, 2);
        expect(find.text('كلمة المرور غير صحيحة'), findsOneWidget);
        expect(o.devicesOf('m1'), hasLength(4));
        await t.enterText(ui.field('كلمة المرور'), ownerPw);
        await ui.shot(t, '164_${k}_confirm_pw');
        await t.tap(find.widgetWithText(PBtn, 'تأكيد'));
        await ui.wait(t, 8);
        expect(find.widgetWithText(AppCard, 'OFFICE-PC'), findsNothing);
        expect(find.text('خروج'), findsNWidgets(2));
        await t.pump(const Duration(seconds: 6));

        // تغيير كلمة المرور
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => pushFull(c, const ChangePasswordScreen()), child: const Text('open')))), 1)));
        await t.tap(find.text('open'));
        await ui.wait(t);
        Future<void> change(String from, String to) async {
          await t.enterText(ui.field('كلمة المرور الحالية'), from);
          await t.enterText(ui.field('كلمة المرور الجديدة'), to);
          await t.enterText(ui.field('تأكيد كلمة المرور الجديدة'), to);
          await t.tap(find.widgetWithText(PBtn, 'حفظ'));
          await ui.wait(t, 2);
          if (desk) await t.tap(find.text('تأكيد').last);
          await until(t, find.text('تسجيل الخروج من الأجهزة الأخرى؟'));
        }

        await change(ownerPw, 'jadida2580');
        expect(find.text('تسجيل الخروج من الأجهزة الأخرى؟'), findsOneWidget);
        expect(find.textContaining('جهازان آخران مفتوحان'), findsOneWidget);
        await ui.shot(t, '164_${k}_ask');
        await t.tap(find.byKey(const Key('others-list')));
        await ui.wait(t);
        expect(find.text('أجهزتي'), findsOneWidget);
        await t.runAsync(() async {});
        Navigator.of(t.element(find.byType(DevicesScreen))).pop();
        await ui.wait(t);
        await t.tap(find.byKey(const Key('others-keep')));
        await ui.wait(t);
        expect(find.byType(ChangePasswordScreen), findsNothing);
        expect(o.devicesOf('m1'), hasLength(3));
        await t.pump(const Duration(seconds: 6));
        await t.tap(find.text('open'));
        await ui.wait(t);
        await change('jadida2580', 'jadida2581');
        await t.tap(find.byKey(const Key('others-out')));
        for (var i = 0; i < 60 && find.byType(ChangePasswordScreen).evaluate().isNotEmpty; i++) {
          await ui.wait(t, 1);
        }
        await ui.wait(t, 2);
        expect(o.devicesOf('m1')!.single.me, isTrue);
        expect(find.byType(ChangePasswordScreen), findsNothing);
        await t.pump(const Duration(seconds: 6));
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('1.64 $k: أجهزة الأعضاء للمالك، وبند الصلاحيات، وقائمة العضو لنفسه', (t) async {
        final (_, o, a) = await start(t);
        await t.pumpWidget(u.host(const TeamScreen(), 1));
        await ui.wait(t);
        expect(find.descendant(of: find.byKey(const ValueKey('member-devices-m1')), matching: find.text('4 أجهزة')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('member-devices-x')), matching: find.text('جهازان')), findsOneWidget);
        expect(find.byKey(const ValueKey('member-devices-mg')), findsNothing);
        await ui.shot(t, '164_${k}_team');
        await t.tap(find.byKey(const ValueKey('member-devices-x')));
        await ui.wait(t);
        expect(find.text('أجهزة أحمد محمد علي'), findsOneWidget);
        expect(find.text('خروج'), findsNWidgets(2));
        await ui.shot(t, '164_${k}_member_devices');
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const AddMemberScreen(memberId: 'x'), 1)));
        await ui.wait(t);
        await t.ensureVisible(find.byKey(const Key('member-devices')));
        await ui.wait(t, 1);
        await ui.shot(t, '164_${k}_member');
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const MemberPermsScreen(memberId: 'mg'), 1)));
        await ui.wait(t);
        await t.tap(find.text('كل الصلاحيات'));
        await ui.wait(t, 1);
        expect(find.textContaining('لا تغييرات'), findsOneWidget, reason: 'لا تأتي مع «كل الصلاحيات»');
        final box = find.byKey(const ValueKey('perm-devices.out'));
        await t.scrollUntilVisible(box, 300, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(box);
        await ui.wait(t, 1);
        await t.tap(box);
        await ui.wait(t, 1);
        expect(find.textContaining('2 تغييرات'), findsOneWidget, reason: '«خروج من جهاز» تفعّل «عرض»');
        await ui.shot(t, '164_${k}_perms');
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const MemberPermsScreen(memberId: 'x'), 1)));
        await ui.wait(t);
        expect(find.byKey(const ValueKey('perm-row-devices')), findsNothing, reason: 'لمدير المكتب وحده');
        u.s = a;
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const DevicesScreen(memberId: 'x'), 1)));
        await ui.wait(t);
        expect(find.textContaining('مالك المكتب يرى هذه القائمة'), findsOneWidget);
        await ui.shot(t, '164_${k}_staff_devices');
        expect(o.me, isNotNull);
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('1.64 $k: جهاز أُخرج وهو مفتوح: يرجع لشاشة الدخول بالسبب، والرئيسية تسأل بعد الاستعادة', (t) async {
        final (_, o, a) = await start(t);
        u.s = a;
        await t.runAsync(() async {
          await a.markWhatsNewSeen();
          await o.loadDevices();
          await o.signOutDevices(o.member('x')!);
          await a.repo.sync();
          await settle();
          await settle();
        });
        expect(a.me, isNull);
        await t.pumpWidget(u.host(const LoginScreen(), 1));
        await ui.wait(t, 10);
        expect(find.textContaining('تم تسجيل خروج هذا الجهاز من الحساب'), findsOneWidget);
        await ui.shot(t, '164_${k}_signed_out');
        u.s = o..askDevices = true;
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const MainShell(), 1)));
        await until(t, find.text('تسجيل الخروج من الأجهزة الأخرى؟'));
        await ui.shot(t, '164_${k}_home_ask');
        await t.tap(find.byKey(const Key('others-keep')));
        await ui.wait(t);
        await t.pump(const Duration(seconds: 6));
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('1.64 $k: الشاشات بأكبر خط وبلا إنترنت', (t) async {
        final (srv, _, _) = await start(t);
        for (final w in [const DevicesScreen(memberId: 'm1'), const TeamScreen()]) {
          await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(w, 1.5)));
          await ui.wait(t);
          expect(t.takeException(), isNull);
        }
        await ui.shot(t, '164_${k}_team_big');
        u.s.devices = null;
        srv.offline = true;
        await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const DevicesScreen(memberId: 'm1'), 1)));
        await ui.wait(t);
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        await ui.shot(t, '164_${k}_offline');
        await t.pumpWidget(const SizedBox());
      });
    }
  });
}
