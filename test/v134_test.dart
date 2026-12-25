import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/screens/tax_guide_screen.dart';
import 'package:alsayeh_office/data/permissions.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/tax_links.dart';
import 'package:alsayeh_office/data/vault.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Directory? _dir;
Future<AppState> _state(String user, {bool fresh = true}) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': user,
    'lastBackupAt': DateTime.now().toIso8601String(),
    if (!fresh) 'vaultLocalSecret': 'test-secret',
  });
  if (fresh) {
    FlutterSecureStorage.setMockInitialValues({});
    _dir = Directory.systemTemp.createTempSync('alsayeh_v134');
  }
  AppState.vaultIterations = 1000;
  final s = AppState(repository: LocalRepository(rootOverride: _dir), demoMode: true);
  await s.init();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('1.34: التشفير AES-GCM يرفض المفتاح الخطأ والبيانات المعدّلة', () {
    final salt = base64Encode(VaultCrypto.randomBytes(16));
    final k = VaultCrypto.deriveKey('1234', 'secret', salt, 1000);
    final k2 = VaultCrypto.deriveKey('1235', 'secret', salt, 1000);
    final k3 = VaultCrypto.deriveKey('1234', 'other', salt, 1000);
    final enc = VaultCrypto.encrypt(k, 'كلمة مرور تجريبية P@ss', 'id1');
    expect(VaultCrypto.decrypt(k, enc, 'id1'), 'كلمة مرور تجريبية P@ss');
    expect(() => VaultCrypto.decrypt(k2, enc, 'id1'), throwsA(anything)); // أرقام خطأ
    expect(() => VaultCrypto.decrypt(k3, enc, 'id1'), throwsA(anything)); // بلا سر الخادم
    expect(() => VaultCrypto.decrypt(k, enc, 'id2'), throwsA(anything)); // منقول لسجل آخر
    expect(validVaultPin('1234'), isTrue);
    for (final x in ['123', '12345', 'abcd', '12a4', ' 1234']) {
      expect(validVaultPin(x), isFalse, reason: x);
    }
  });

  test('1.34: المالك يضع كلمة السر، والحساب يُحفظ مشفراً ويُقرأ بعد الفتح فقط', () async {
    final s = await _state('m1');
    expect(s.vaultReady, isFalse);
    expect(await s.setVaultPin('12'), isNotNull);
    expect(await s.setVaultPin('2468'), isNull);
    expect(s.vaultUnlocked, isTrue);
    final f = s.files.firstWhere((x) => x.kind == FileKind.tax);
    final a = VaultItem(id: 'acc-1', kind: VaultKind.acct, fileId: f.id, system: kSysNew);
    await s.saveVaultAccount(a, VaultSecret(username: 'user_test', password: 'Pa55-تجربة', notes: 'ملاحظة وهمية'));
    // المحفوظ على الجهاز (وما يُرفع) لا يحوي كلمة المرور ولا اسم المستخدم
    final raw = jsonEncode((await LocalRepository(rootOverride: _dir).loadAll())[Col.vault]);
    expect(raw.contains('Pa55'), isFalse);
    expect(raw.contains('user_test'), isFalse);
    expect(raw.contains('ملاحظة وهمية'), isFalse);
    expect(s.vaultSecretOf(a)!.password, 'Pa55-تجربة');
    s.lockVault();
    expect(s.vaultSecretOf(a), isNull);
    // نفس الجهاز: يفتح من التخزين الآمن بلا الأرقام
    expect(await s.restoreVaultKey(), isTrue);
    expect(s.vaultSecretOf(a)!.username, 'user_test');
    // تغيير كلمة السر يعيد التعمية والبيانات كما هي
    expect(await s.setVaultPin('1357'), isNull);
    expect(s.vaultSecretOf(s.vaultAccounts.single)!.password, 'Pa55-تجربة');
  });

  test('1.34: جهاز جديد يحتاج الأرقام الأربعة، و5 محاولات خاطئة تقفل 15 دقيقة', () async {
    final s = await _state('m1');
    await s.setVaultPin('2468');
    final f = s.files.firstWhere((x) => x.kind == FileKind.tax);
    final a = VaultItem(id: 'acc-2', kind: VaultKind.acct, fileId: f.id, system: kSysOld);
    await s.saveVaultAccount(a, VaultSecret(password: 'x1'));
    await s.forgetVaultOnDevice(); // كأنه جهاز آخر
    expect(await s.restoreVaultKey(), isFalse);
    expect(await s.unlockVault('2468'), isNull);
    expect(s.vaultSecretOf(a)!.password, 'x1');
    await s.forgetVaultOnDevice();
    for (var i = 0; i < 4; i++) {
      expect(await s.unlockVault('0000'), contains('غير صحيحة'));
    }
    expect(await s.unlockVault('0000'), contains('15 دقيقة'));
    expect(s.vaultLockedUntil, isNotNull);
    expect(await s.unlockVault('2468'), contains('إيقاف')); // حتى الصحيحة أثناء القفل
    expect(s.vaultUnlocked, isFalse);
  });

  test('1.34: الصلاحيات: للمالك والمدير افتراضياً، والعضو بمنحها، والسحب من المدير يثبت', () async {
    final s = await _state('m1');
    final mgr = s.members.firstWhere((m) => m.role == Role.manager);
    final staff = s.members.firstWhere((m) => m.role == Role.staff);
    expect(effectivePerms(mgr).contains('vault.view'), isTrue);
    expect(effectivePerms(staff).contains('vault.view'), isFalse);
    // مدير محفوظة صلاحياته من قبل 1.34 (بلا أي بند للحسابات): تظهر له افتراضياً
    mgr.perms = (effectivePerms(mgr).where((k) => !isVaultPerm(k)).toList());
    expect(effectivePerms(mgr).containsAll(['vault.view', 'vault.add', 'vault.edit', 'vault.delete']), isTrue);
    // المالك يسحبها من المدير: لا ترجع
    await s.setMemberPerms(mgr, effectivePerms(mgr).where((k) => !isVaultPerm(k)).toSet());
    expect(mgr.perms, contains(kVaultOff));
    expect(effectivePerms(mgr).any(isVaultPerm), isFalse);
    // ويمنحها للعضو
    await s.setMemberPerms(staff, {...effectivePerms(staff), 'vault.view'});
    expect(effectivePerms(staff).contains('vault.view'), isTrue);
    expect(effectivePerms(staff).contains('vault.add'), isFalse);
  });

  test('1.34: العضو بلا صلاحية لا يرى الحسابات، والملف السري لمن يراه فقط', () async {
    final o = await _state('m1');
    await o.setVaultPin('2468');
    final tax = o.files.where((x) => x.kind == FileKind.tax).toList();
    final open = tax[0], secret = tax[1];
    secret
      ..confidential = true
      ..viewers = []
      ..viewersSet = true;
    await o.repo.upsert(Col.files, secret.toMap());
    await o.saveVaultAccount(VaultItem(id: 'a-open', kind: VaultKind.acct, fileId: open.id, system: kSysNew), VaultSecret(password: '1'));
    await o.saveVaultAccount(VaultItem(id: 'a-secret', kind: VaultKind.acct, fileId: secret.id, system: kSysNew), VaultSecret(password: '2'));
    final staff = o.members.firstWhere((m) => m.role == Role.staff);
    final st = await _state(staff.id, fresh: false);
    expect(st.vaultAccounts, isEmpty);
    expect(st.taxLinks.length, kDefaultTaxLinks.length); // دليل المصلحة للجميع
    st.me!.perms = {...effectivePerms(st.me!), 'vault.view', 'taxFiles.view'}.toList();
    expect(st.vaultAccounts.map((x) => x.id), ['a-open']);
    // بلا الأرقام الأربعة لا يقرأ شيئاً
    expect(st.vaultSecretOf(st.vaultAccounts.single), isNull);
  });

  test('1.34: دليل مصلحة الضرائب: التعديل والإضافة والحذف للمالك والمدير فقط، والمحذوف الجاهز لا يعود', () async {
    final o = await _state('m1');
    expect(o.taxLinks.first.id, 'link-eta-portal');
    expect(o.taxLinks.first.icon, 'eta');
    expect(o.taxLinks.map((l) => l.group).toSet(), {...kTaxLinkGroups, kTaxContactGroup, kTaxAppsGroup});
    // الكلمة الصغيرة تحت كل رمز ما عدا شعار المصلحة والأيقونات الأصلية للتطبيقات
    for (final l in kDefaultTaxLinks) {
      final real = l.icon == 'eta' || l.icon.startsWith(kTaxAssetPrefix);
      expect(real ? l.caption.isEmpty : l.caption.isNotEmpty, isTrue, reason: l.id);
    }
    // التطبيقات بأيقوناتها الأصلية، والفاتورة الإلكترونية بشعار المصلحة
    final apps = kDefaultTaxLinks.where((l) => l.group == kTaxAppsGroup).toList();
    expect(apps.firstWhere((l) => l.id == 'app-einvoicing').icon, 'eta');
    for (final l in apps.where((l) => l.id != 'app-einvoicing')) {
      expect(l.icon.startsWith(kTaxAssetPrefix), isTrue, reason: l.id);
      expect(File('assets/images/apps/${l.icon.substring(kTaxAssetPrefix.length)}.png').existsSync(), isTrue, reason: l.id);
    }
    expect(kDefaultTaxLinks.firstWhere((l) => l.id == 'link-etax-login').caption, 'الإقرارات');
    final tels = kDefaultTaxLinks.where((l) => l.url.startsWith('tel:')).map((l) => l.url).toSet();
    expect(tels, {'tel:16395', 'tel:16189', 'tel:16528'});
    // روابط رسمية https فقط، ولكل رابط وصف ورمز معروف
    for (final l in kDefaultTaxLinks) {
      final u = Uri.parse(l.url);
      expect(u.isScheme('https') || u.isScheme('tel') || u.isScheme('mailto'), isTrue, reason: l.id);
      expect(l.desc, isNotEmpty, reason: l.id);
      expect(kTaxLinkIcons.containsKey(l.icon) || l.icon.startsWith(kTaxAssetPrefix), isTrue, reason: l.id);
    }
    expect(kDefaultTaxLinks.map((l) => l.id).toSet().length, kDefaultTaxLinks.length);
    // الأساسي ثابت: تعديل الاسم أو الوصف لا يُحفظ، والحذف لا يعمل، والمالك يصحّح الرابط فقط
    final first = o.taxLinks.first.copy()
      ..desc = 'وصف معدّل'
      ..title = 'اسم معدّل';
    await o.saveTaxLink(first);
    expect(o.taxLinks.first.desc, kDefaultTaxLinks.first.desc);
    expect(o.taxLinks.first.title, kDefaultTaxLinks.first.title);
    expect(o.taxLinks.length, kDefaultTaxLinks.length);
    final laws = o.taxLinks.firstWhere((l) => l.id == 'link-mof-laws');
    expect(o.canChangeTaxLink(laws), isFalse);
    expect(o.canFixTaxLinkUrl(laws), isTrue);
    await o.deleteTaxLink(laws);
    expect(o.taxLinks.any((l) => l.id == 'link-mof-laws'), isTrue);
    expect(await o.fixTaxLinkUrl('link-mof-laws', 'https://example.com/laws'), isTrue);
    final fixed = o.taxLinks.firstWhere((l) => l.id == 'link-mof-laws');
    expect(fixed.url, 'https://example.com/laws');
    expect(fixed.title, laws.title);
    expect(o.originalTaxLinkUrl('link-mof-laws'), laws.url);
    // أرقام «الاتصال» الأساسية بنفس الطريقة
    await o.fixTaxLinkUrl('c-hotline', 'tel:16000');
    expect(o.taxLinks.firstWhere((l) => l.id == 'c-hotline').url, 'tel:16000');
    await o.fixTaxLinkUrl('c-hotline', '');
    expect(o.taxLinks.firstWhere((l) => l.id == 'c-hotline').url, 'tel:16395');
    // سجلات قديمة من بيانات التجربة (أساسي محذوف أو معدّل الاسم) ترجع للأصل، ويبقى الرابط المصحّح
    o.taxLinkRecords.add(TaxLink(id: 'app-taxapp', group: kTaxAppsGroup, title: 'معدّل', url: '', hidden: true));
    o.taxLinkRecords.add(TaxLink(id: 'link-coding', group: 'الفاتورة والإيصال', title: 'معدّل', desc: 'x', icon: 'book', url: 'https://example.com/c'));
    final app = o.taxLinks.firstWhere((l) => l.id == 'app-taxapp');
    expect(app.title, 'TaXapp');
    final cod = o.taxLinks.firstWhere((l) => l.id == 'link-coding');
    final cd = kDefaultTaxLinks.firstWhere((l) => l.id == 'link-coding');
    expect((cod.title, cod.desc, cod.icon, cod.url), (cd.title, cd.desc, cd.icon, 'https://example.com/c'));
    // إضافة رابط بصورة ورمز في قسم «المراجع»، ويتعدّل ويتحذف
    await o.saveTaxLink(TaxLink(id: 'my-link', group: 'المراجع', title: 'موقع تجريبي', url: 'https://example.com/', desc: 'وصف', icon: 'book'));
    expect(o.taxLinks.where((l) => l.group == 'المراجع').last.id, 'my-link');
    expect(o.canChangeTaxLink(o.taxLinks.firstWhere((l) => l.id == 'my-link')), isTrue);
    await o.saveTaxLink(o.taxLinks.firstWhere((l) => l.id == 'my-link').copy()..desc = 'وصف جديد');
    expect(o.taxLinks.firstWhere((l) => l.id == 'my-link').desc, 'وصف جديد');
    await o.deleteTaxLink(o.taxLinks.firstWhere((l) => l.id == 'my-link'));
    expect(o.taxLinkRecords.any((r) => r.id == 'my-link'), isFalse);
    // واتساب لأرقام الموبايل فقط
    expect(isMobileNumber('01001234567'), isTrue);
    expect(isMobileNumber('+20 155 123 4567'), isTrue);
    expect(isMobileNumber('16395'), isFalse);
    expect(isMobileNumber('034871234'), isFalse);
    // ملف الخادم يعرف نفس الأساسي
    final gs = File('server/Code.gs').readAsStringSync();
    for (final d in kDefaultTaxLinks) {
      expect(gs.contains("'${d.id}'"), isTrue, reason: d.id);
    }
    // العضو يرى ولا يعدّل
    final staff = o.members.firstWhere((m) => m.role == Role.staff);
    final st = await _state(staff.id, fresh: false);
    expect(st.canEditTaxLinks, isFalse);
    expect(st.canFixTaxLinkUrl(st.taxLinks.first), isFalse);
    expect(st.taxLinks.firstWhere((l) => l.id == 'link-mof-laws').url, 'https://example.com/laws');
    await st.saveTaxLink(TaxLink(id: 'x', title: 'x', url: 'https://x.y/'));
    expect(st.taxLinks.any((l) => l.id == 'x'), isFalse);
  });

  test('1.34: المنظومات من الدليل: الاختيار والربط بالمعرّف، والمضافة تظهر في الدليل، والصلاحية مستقلة', () async {
    final o = await _state('m1');
    await o.setVaultPin('2468');
    // المنظومات الجاهزة روابط في «الدخول»
    expect(o.vaultSystems.map((x) => x.id), containsAll([kSysNew, kSysOld, 'link-einvoice-portal', 'link-ret-tax']));
    expect(o.vaultSystems.every((x) => x.url.startsWith('https://')), isTrue);
    // حساب محفوظ بالمعرّف القديم يُقرأ بالمنظومة الحالية
    final f = o.files.firstWhere((x) => x.kind == FileKind.tax);
    final a = VaultItem(id: 'acc-old', kind: VaultKind.acct, fileId: f.id, system: 'eta-old');
    await o.saveVaultAccount(a, VaultSecret(username: 'u', password: 'p'));
    expect(o.vaultItems.firstWhere((x) => x.id == 'acc-old').system, kSysOld);
    expect(o.vaultSystem('eta-new').id, kSysNew);
    // تعديل رابط المنظومة في الدليل يتبعه الحساب
    final l = o.taxLinks.firstWhere((x) => x.id == kSysOld).copy()..url = 'https://example.com/etax';
    await o.saveTaxLink(l);
    expect(o.vaultSystem(a.system).url, 'https://example.com/etax');
    // منظومة جديدة تظهر في الدليل وفي الاختيار
    await o.saveTaxLink(TaxLink(id: 'sys-x', group: 'الدخول', system: true, title: 'منظومة تجريبية', url: 'https://example.com/x', icon: 'code', caption: 'تجربة'));
    expect(o.taxLinks.any((x) => x.id == 'sys-x'), isTrue);
    expect(o.vaultSystems.any((x) => x.id == 'sys-x'), isTrue);
    // حذف منظومة مستخدمة: الحساب يبقى باسمها بلا رابط
    final b = VaultItem(id: 'acc-x', kind: VaultKind.acct, fileId: f.id, system: 'sys-x');
    await o.saveVaultAccount(b, VaultSecret(username: 'u2'));
    expect(o.vaultAccountsUsing('sys-x'), 1);
    await o.deleteTaxLink(o.taxLinks.firstWhere((x) => x.id == 'sys-x'));
    expect(o.vaultItems.any((x) => x.id == 'acc-x'), isTrue);
    final gone = o.vaultSystem(b.system, fallback: o.vaultItems.firstWhere((x) => x.id == 'acc-x').title);
    expect(gone.name, 'منظومة تجريبية');
    expect(gone.url, isEmpty);
    // الصلاحية: المدير والمالك افتراضياً، والعضو بمنحها يضيف منظومة فقط
    expect(o.canAddVaultSystem, isTrue);
    final staff = o.members.firstWhere((m) => m.role == Role.staff);
    final st = await _state(staff.id, fresh: false);
    expect(st.canAddVaultSystem, isFalse);
    expect(await st.saveTaxLink(TaxLink(id: 'sys-y', group: 'الدخول', system: true, title: 'y', url: 'https://y.z/')), isFalse);
    st.me!.perms = {...effectivePerms(st.me!), 'vault.view', 'vault.add', 'vault.systems'}.toList();
    expect(await st.saveTaxLink(TaxLink(id: 'sys-y', group: 'الدخول', system: true, title: 'y', url: 'https://y.z/')), isTrue);
    expect(await st.saveTaxLink(TaxLink(id: 'lnk-y', group: 'المراجع', title: 'y', url: 'https://y.z/')), isFalse);
    expect(await st.saveTaxLink(st.taxLinks.firstWhere((x) => x.id == kSysNew).copy()..title = 'تغيير'), isFalse);
  });

  test('1.34: تطبيقات دليل المصلحة: رسمية ومساعدة في مكان واحد، والإضافة بالتصنيف للمالك والمدير', () async {
    final o = await _state('m1');
    final apps = o.taxLinks.where((l) => l.group == kTaxAppsGroup).toList();
    expect(apps.map((a) => Uri.parse(a.url).queryParameters['id']), [
      'eg.gov.eta.einvoicing',
      'com.etax.realestatetaxes',
      'com.etax.egyptianrealestatetransactionstax',
      'com.asb.taxapp',
      'com.egypttax.guide',
    ]);
    expect(apps.where((a) => a.appType == kAppOfficial).length, 3);
    expect(apps.where((a) => a.appType == kAppHelper).length, 2);
    expect(apps.every((a) => a.url.startsWith('https://play.google.com/store/apps/details?id=')), isTrue);
    await o.saveTaxLink(TaxLink(id: 'app-x', group: kTaxAppsGroup, appType: kAppHelper, title: 'تطبيق تجريبي', url: 'https://play.google.com/store/apps/details?id=x.y'));
    final x = o.taxLinks.firstWhere((l) => l.id == 'app-x');
    expect(x.appType, kAppHelper);
    expect(TaxLink.fromMap(x.toMap()).appType, kAppHelper);
    expect(TaxLink.fromMap(x.toMap()).group, kTaxAppsGroup);
    final staff = o.members.firstWhere((m) => m.role == Role.staff);
    final st = await _state(staff.id, fresh: false);
    expect(st.taxLinks.where((l) => l.group == kTaxAppsGroup).length, 6);
    expect(await st.saveTaxLink(TaxLink(id: 'app-y', group: kTaxAppsGroup, appType: kAppOfficial, title: 'y', url: 'https://y.z/')), isFalse);
  });
}
