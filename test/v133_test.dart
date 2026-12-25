import 'dart:io';

import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/screens/search_screen.dart';
import 'package:alsayeh_office/services/update_service.dart';
import 'dart:convert';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state(String user) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': user,
    'lastBackupAt': DateTime.now().toIso8601String(),
  });
  final s = AppState(
    repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('alsayeh_v133')),
    demoMode: true,
  );
  await s.init();
  return s;
}

void _addRequests(AppState s) {
  final open = s.files.firstWhere((f) => !f.confidential);
  final secret = s.files.firstWhere((f) => f.id != open.id);
  secret.confidential = true;
  secret.viewers = [];
  secret.viewersSet = true;
  s.requests.addAll([
    OfficeRequest(
      id: 'v133-open',
      fileId: open.id,
      templateId: kAppealPetitionId,
      title: 'صحيفة طعن تجربة البحث',
      values: {'taxpayer': 'شركة بحث الطلبات', 'regNo': '987654321'},
      status: ReqStatus.reviewing,
    ),
    OfficeRequest(
      id: 'v133-secret',
      fileId: secret.id,
      templateId: kAppealPetitionId,
      title: 'صحيفة طعن تجربة البحث السرية',
      values: {'taxpayer': 'شركة بحث الطلبات', 'regNo': '987654321'},
    ),
  ]);
}

void main() {
  test('1.33: البحث الشامل يجد الطلبات المقدمة بالاسم والممول ورقم التسجيل والحالة', () async {
    final s = await _state('m1');
    _addRequests(s);
    List<String> ids(String q) =>
        runGlobalSearch(s, q).where((h) => h.group == 'الطلبات المقدمة').map((h) => h.title).toList();
    expect(ids('تجربة البحث'), containsAll(['صحيفة طعن تجربة البحث', 'صحيفة طعن تجربة البحث السرية']));
    expect(ids('شركه بحث الطلبات'), hasLength(2)); // تطبيع التاء المربوطة
    expect(ids('987 654'), hasLength(2)); // رقم التسجيل بتجاهل المسافات
    expect(ids('قيد الدراسة'), contains('صحيفة طعن تجربة البحث'));
    expect(ids('صحيفة طعن'), isNotEmpty); // بالنوع
    final h = runGlobalSearch(s, 'تجربة البحث').firstWhere((h) => h.title == 'صحيفة طعن تجربة البحث');
    expect(h.sub, contains('شركة بحث الطلبات'));
    expect(h.sub, contains('قيد الدراسة'));
  });

  test('1.33: طلبات الملف السري لا تظهر لمن لا يراه، ولا طلبات لمن لا يرى قوالب الطلبات', () async {
    final s = await _state('m3');
    _addRequests(s);
    s.me!.perms = {...?s.me!.perms, 'requests.view', 'files.view', 'taxFiles.view', 'legalFiles.view'}.toList();
    final titles = runGlobalSearch(s, 'تجربة البحث').where((h) => h.group == 'الطلبات المقدمة').map((h) => h.title).toList();
    expect(titles, isNot(contains('صحيفة طعن تجربة البحث السرية')));
    expect(s.canSeeFile(s.file(s.request('v133-open')!.fileId)!), isTrue);
    expect(titles, contains('صحيفة طعن تجربة البحث'));
    s.me!.perms = s.me!.perms!.where((p) => p != 'requests.view').toList();
    expect(runGlobalSearch(s, 'تجربة البحث').where((h) => h.group == 'الطلبات المقدمة'), isEmpty);
  });

  group('1.33: «يوجد تحديث جديد» محفوظة حتى التثبيت', () {
    void installed(int build) => PackageInfo.setMockInitialValues(
      appName: 'alsayeh', packageName: 'com.eslammoftah.alsayeh', version: '1.$build.0',
      buildNumber: '$build', buildSignature: '', installerStore: null);
    final info = UpdateInfo(version: '1.34.0', build: 34, url: 'https://example.invalid/a.apk', notes: const []);
    tearDown(() => UpdateController.I.debugSetAvailable(null));

    test('تبقى بعد إعادة فتح التطبيق ما دامت النسخة المثبتة أقدم', () async {
      installed(33);
      SharedPreferences.setMockInitialValues({UpdateController.availKey: jsonEncode(info.toMap())});
      UpdateController.I.debugSetAvailable(null);
      await UpdateController.I.loadAvailable();
      expect(UpdateController.I.available?.build, 34);
      // مرة ثانية (فتح جديد) نفس الحالة
      await UpdateController.I.loadAvailable();
      expect(UpdateController.I.available?.build, 34);
      expect((await SharedPreferences.getInstance()).getString(UpdateController.availKey), isNotNull);
    });

    test('تُمسح بعد تثبيت نفس النسخة', () async {
      installed(34);
      SharedPreferences.setMockInitialValues({UpdateController.availKey: jsonEncode(info.toMap())});
      UpdateController.I.debugSetAvailable(info);
      await UpdateController.I.loadAvailable();
      expect(UpdateController.I.available, isNull);
      expect((await SharedPreferences.getInstance()).getString(UpdateController.availKey), isNull);
    });

    test('تُمسح بعد تثبيت نسخة أحدث', () async {
      installed(35);
      SharedPreferences.setMockInitialValues({UpdateController.availKey: jsonEncode(info.toMap())});
      await UpdateController.I.loadAvailable();
      expect(UpdateController.I.available, isNull);
    });
  });
}
