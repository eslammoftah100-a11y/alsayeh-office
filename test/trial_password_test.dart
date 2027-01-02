// التجريبية وحدها: كلمة مرور خاصة لكل حسابات التجربة عند أول فتح.
import 'dart:io';
import 'dart:math';

import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/main.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/trial_password_screen.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;
import 'v159_ui_test.dart' show size, wait, shot, field;

const _seed = '123456'; // كلمة بيانات الأمثلة (demo_data.dart)
String _fresh() => 'Kq${Random().nextInt(900000) + 100000}zw';

Future<AppState> _open(Directory d) async {
  final s = AppState(repository: LocalRepository(rootOverride: d), demoMode: true, trialPw: true);
  await s.init();
  return s;
}

/// جهاز من قبل هذا التحديث: بيانات الأمثلة بلا علامة.
Future<Directory> _old({bool login = true, String? ownerPw}) async {
  SharedPreferences.setMockInitialValues({});
  final d = Directory.systemTemp.createTempSync('trialpw');
  final s = AppState(repository: LocalRepository(rootOverride: d), demoMode: true, trialPw: false);
  await s.init();
  await s.markFirstOpenDone();
  await s.loginAsync('01000000001', _seed);
  await s.markWhatsNewSeen();
  await s.setBiometric(true);
  if (ownerPw != null) expect(await s.changePassword(_seed, ownerPw), isNull);
  if (!login) await s.logout();
  await s.repo.drain();
  return d;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('كلمة المالك الحالية شرط، ثم تقف القديمة على كل الحسابات وتبقى البيانات، ولا يعود السؤال', () async {
    final mine = _fresh(), pw = _fresh();
    final d = await _old(ownerPw: mine);
    var s = await _open(d);
    final before = await s.repo.loadAll();
    expect(s.askTrialPw, isTrue);
    expect(await s.setTrialPassword(_seed, pw), contains('الحالية غير صحيحة'));
    expect(await s.setTrialPassword(mine, _seed), isNotNull);
    expect(await s.setTrialPassword(mine, mine), contains('مستخدمة'));
    expect(s.trialPwPending, isTrue);
    expect(await s.setTrialPassword(mine, pw), isNull);
    expect(s.trialPwPending, isFalse);
    final after = await s.repo.loadAll();
    for (final c in Col.all.where((c) => c != Col.log)) {
      Map<String, dynamic> strip(Map<String, dynamic> m) => c == Col.members ? ({...m}..remove('passwordHash')..remove('mustChangePassword')) : m;
      expect(after[c]!.map(strip).toList(), before[c]!.map(strip).toList(), reason: c);
    }
    await s.logout();
    await s.repo.drain();
    s = await _open(d);
    expect(s.askTrialPw, isFalse);
    for (final m in s.members.toList()) {
      expect(s.login(m.phone, _seed), isNotNull, reason: m.name);
      expect(s.login(m.phone, mine), isNotNull, reason: m.name);
      if (m.active) {
        expect(s.login(m.phone, pw), isNull, reason: m.name);
        await s.logout();
      }
    }
    expect(s.biometricUser?.id, 'm1');
    s.loginAs(s.biometricUser!);
    expect(s.me?.id, 'm1');
  });

  test('البصمة تكفي إثباتاً للمالك وحده', () async {
    var s = await _open(await _old());
    expect(s.trialPwByBiometric, isTrue);
    expect(await s.setTrialPassword('', _fresh(), verified: true), isNull);
    s = await _open(await _old());
    s.biometricUserId = s.members.firstWhere((m) => !s.trialOwners.contains(m)).id;
    expect(s.trialPwByBiometric, isFalse);
    expect(await s.setTrialPassword('', _fresh(), verified: true), isNotNull);
  });

  test('نسخة العميل لا تسأل أبداً', () async {
    final d = await _old();
    final s = AppState(repository: LocalRepository(rootOverride: d), demoMode: false, trialPw: false);
    await s.init();
    expect(s.trialPwPending, isFalse);
  });

  Future<void> pump(WidgetTester t, AppState s) async {
    await t.pumpWidget(ChangeNotifierProvider.value(value: s, child: const AlsayehApp()));
    await wait(t);
  }

  testWidgets('الشاشة: لاحقاً لا تقفل التطبيق، والحفظ يخفي حسابات التجربة من شاشة الدخول', (t) async {
    await size(t, false);
    late AppState s;
    late Directory d;
    await t.runAsync(() async => s = await _open(d = await _old()));
    await pump(t, s);
    expect(find.byType(TrialPasswordScreen), findsOneWidget);
    await shot(t, 'trial_pw');
    await t.tap(find.byKey(const Key('trial-later')));
    await wait(t);
    expect(find.byType(TrialPasswordScreen), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() async => s = await _open(d));
    await pump(t, s);
    expect(find.byType(TrialPasswordScreen), findsOneWidget);
    final pw = _fresh();
    await t.enterText(field('كلمة مرور المالك الحالية'), _seed);
    await t.enterText(field('كلمة المرور الجديدة'), pw);
    await t.enterText(field('تأكيد كلمة المرور الجديدة'), pw);
    await wait(t, 2);
    await t.tap(find.byKey(const Key('trial-save')));
    await wait(t);
    expect(s.trialPwPending, isFalse);
    expect(find.byType(TrialPasswordScreen), findsNothing);
    await t.runAsync(s.logout);
    await wait(t, 14);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.textContaining('01000000001'), findsNothing);
    expect(find.textContaining(_seed), findsNothing);
    await shot(t, 'trial_login');
    // شاشة دخول الكمبيوتر تخطيط آخر: لا أرقام ولا كلمة أمثلة بعد وضع الكلمة الخاصة.
    await t.pumpWidget(const SizedBox());
    debugDesktop = true;
    t.view.physicalSize = const Size(1600, 900);
    t.view.devicePixelRatio = 1;
    await pump(t, s);
    await wait(t, 14);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.textContaining('01000000001'), findsNothing);
    expect(find.textContaining(_seed), findsNothing);
    debugDesktop = null;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('بداية فارغة: الكلمة أولاً بلا تأجيل، ثم يدخل بحساب المالك', (t) async {
    await size(t, false);
    late AppState s;
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      s = await _open(Directory.systemTemp.createTempSync('trialnew'));
      await s.markFirstOpenDone();
    });
    await pump(t, s);
    expect(find.byType(TrialPasswordScreen), findsOneWidget);
    expect(find.byKey(const Key('trial-later')), findsNothing);
    expect(field('كلمة مرور المالك الحالية'), findsNothing);
    final pw = _fresh();
    await t.enterText(field('كلمة المرور الجديدة'), pw);
    await t.enterText(field('تأكيد كلمة المرور الجديدة'), pw);
    await wait(t, 2);
    await t.tap(find.byKey(const Key('trial-save')));
    await wait(t);
    expect(s.me?.id, 'm1');
    expect(s.members.any((m) => s.login(m.phone, _seed) == null), isFalse);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
