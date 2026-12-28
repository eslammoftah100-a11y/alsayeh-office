// 1.44: تعديل اسم النوع المضاف أو حذفه خلال 24 ساعة من إضافته، ثم يصير نهائياً.
import 'dart:io';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/eta/appeal.dart' show kAppealFormTypes;
import 'package:alsayeh_office/logic/returns.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_test.dart' show device;
import 'v136_test.dart' show Server136;

Directory _dir() => Directory.systemTemp.createTempSync('alsayeh_v144');

Future<AppState> _state({String user = 'm1', Directory? dir}) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'sessionUserId': user,
    'lastBackupAt': DateTime.now().toIso8601String(),
  });
  final s = AppState(
    repository: LocalRepository(rootOverride: dir ?? _dir()),
    demoMode: true,
  );
  await s.init();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  return s;
}

FormKind _kind(AppState s, String cat, String name) =>
    s.kinds.firstWhere((k) => k.category == cat && k.name == name);

TaxForm _f(AppState s, String id) => s.forms.firstWhere((x) => x.id == id);

TaxForm _form(String id, String name, {String cat = kCatForm}) => TaxForm(
  id: id,
  fileId: 'f1',
  category: cat,
  name: name,
  days: 30,
  noticeDate: DateTime.now(),
  createdBy: 'm1',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const day = 24 * 60 * 60 * 1000;

  test('time left text', () {
    expect(kindEditLeftText(const Duration(hours: 24)), 'خلال 24 ساعة');
    expect(kindEditLeftText(const Duration(hours: 23, minutes: 50)), 'خلال 24 ساعة');
    expect(kindEditLeftText(const Duration(hours: 23, minutes: 10)), 'خلال 23 ساعة');
    expect(kindEditLeftText(const Duration(hours: 5, minutes: 10)), 'خلال 5 ساعات');
    expect(kindEditLeftText(const Duration(hours: 1, minutes: 40)), 'خلال ساعتين');
    expect(kindEditLeftText(const Duration(minutes: 45)), 'خلال 45 دقيقة');
    expect(kindEditLeftText(const Duration(seconds: 20)), 'خلال دقيقة');
    expect(kindEditLeft(0, 1000), isNull);
    expect(kindEditLeft(1000, 1000 + day + 1), isNull);
    expect(kindEditLeft(1000, 1000 + day - 60000), const Duration(minutes: 1));
  });

  test('a new kind gets its time, and the owner can rename it with its records and attachments', () async {
    final s = await _state();
    await s.addKind(FormKind('نموذج 7 تجريبي', 30, custom: true));
    final k = _kind(s, kCatForm, 'نموذج 7 تجريبي');
    expect((k.createdAt - DateTime.now().millisecondsSinceEpoch).abs() < 5000, isTrue);
    expect(s.kindMeta[k.metaKey], k.createdAt);
    expect(s.canEditKindName(k), isTrue);
    expect(s.kindEditLeftOf(k)!.inHours, 23);

    await s.saveForm(_form('x1', 'نموذج 7 تجريبي'));
    await s.saveForm(_form('x2', 'نموذج 7 تجريبي'));
    await s.saveForm(_form('x3', 'نموذج 7 تجريبي', cat: kCatExam)); // فئة أخرى بنفس الاسم لا تتأثر
    final a = Attachment(id: 'a1', fileId: 'f1', name: 'نموذج 7 تجريبي 2022-2023', mime: 'pdf', localPath: '', formId: 'x1');
    final b = Attachment(id: 'a2', fileId: 'f1', name: 'إيصال مختلف', mime: 'pdf', localPath: '', formId: 'x1');
    s.attachments.addAll([a, b]);
    await s.repo.upsert(Col.attachments, a.toMap());
    await s.repo.upsert(Col.attachments, b.toMap());
    expect(s.recordsOfKind(k), 2);

    expect(await s.renameKind(k, '  نموذج 7  تصحيح '), isNull);
    expect(k.name, 'نموذج 7 تصحيح');
    expect(_f(s, 'x1').name, 'نموذج 7 تصحيح');
    expect(_f(s, 'x2').name, 'نموذج 7 تصحيح');
    expect(_f(s, 'x3').name, 'نموذج 7 تجريبي');
    expect(a.name, 'نموذج 7 تصحيح 2022-2023');
    expect(b.name, 'إيصال مختلف');
    expect(s.kindMeta.containsKey(kindMetaKey(kCatForm, 'نموذج 7 تجريبي')), isFalse);
    expect(s.kindMeta[k.metaKey], k.createdAt);

    // محفوظ على الجهاز: النوع والسجلات والمرفق.
    final d = await s.repo.loadAll();
    final kinds = d[Col.settings]!.firstWhere((x) => x['id'] == 'formKinds')['value'] as List;
    expect(kinds.any((x) => x['name'] == 'نموذج 7 تصحيح' && x['createdAt'] == k.createdAt), isTrue);
    expect(d[Col.forms]!.firstWhere((x) => x['id'] == 'x2')['name'], 'نموذج 7 تصحيح');
    expect(d[Col.attachments]!.firstWhere((x) => x['id'] == 'a1')['name'], 'نموذج 7 تصحيح 2022-2023');

    // اسم مكرر في نفس الفئة مرفوض.
    expect(await s.renameKind(k, 'نموذج 19 ضرائب'), 'يوجد نوع بنفس الاسم');
  });

  test('after 24 hours the name is final: no rename, no delete', () async {
    final s = await _state();
    await s.addKind(FormKind('نموذج قديم', 30, custom: true));
    final k = _kind(s, kCatForm, 'نموذج قديم');
    k.createdAt = DateTime.now().millisecondsSinceEpoch - day - 1000;
    expect(s.canEditKindName(k), isFalse);
    expect(await s.renameKind(k, 'جديد'), contains('انتهت'));
    expect(await s.deleteKind(k), contains('انتهت'));
    expect(k.name, 'نموذج قديم');
    expect(s.kinds.contains(k), isTrue);
  });

  test('built-in kinds stay locked, and staff cannot rename', () async {
    final s = await _state();
    expect(s.canEditKindName(_kind(s, kCatForm, 'نموذج 19 ضرائب')), isFalse);
    expect(s.canEditKindName(_kind(s, kCatDecision, 'قرار لجنة طعن')), isFalse);
    await s.addKind(FormKind('نموذج إداري', 30, custom: true));
    final k = _kind(s, kCatForm, 'نموذج إداري');
    s.me = s.member('m2'); // مدير المكتب
    expect(s.canEditKindName(k), isTrue);
    s.me = s.member('m3'); // عضو
    expect(s.canEditKindName(k), isFalse);
    expect(await s.renameKind(k, 'نموذج آخر'), isNotNull);
    expect(k.name, 'نموذج إداري');
  });

  test('delete within the window hides the kind and keeps its records', () async {
    final s = await _state();
    await s.addKind(FormKind('نموذج للحذف', 30, custom: true));
    final k = _kind(s, kCatForm, 'نموذج للحذف');
    await s.saveForm(_form('d1', 'نموذج للحذف'));
    expect(await s.deleteKind(k), isNull);
    expect(s.kinds.any((x) => x.name == 'نموذج للحذف'), isFalse);
    expect(_f(s, 'd1').name, 'نموذج للحذف');
    expect(s.kindMeta.containsKey(k.metaKey), isFalse);
    final d = await s.repo.loadAll();
    final kinds = d[Col.settings]!.firstWhere((x) => x['id'] == 'formKinds')['value'] as List;
    expect(kinds.any((x) => x['name'] == 'نموذج للحذف'), isFalse);
  });

  test('a decision keeps «قرار», and a court rename follows the records and the courts list', () async {
    final s = await _state();
    await s.addKind(FormKind('قرار لجنة خاصة', 30, category: kCatDecision, custom: true));
    final dk = _kind(s, kCatDecision, 'قرار لجنة خاصة');
    expect(await s.renameKind(dk, 'لجنة خاصة مصححة'), isNull);
    expect(dk.name, 'قرار لجنة خاصة مصححة');

    await s.addKind(FormKind('المحكمة الابتدائية', 60, category: kCatRuling, court: 'المحكمة الابتدائية', custom: true));
    await s.addCourt('المحكمة الابتدائية');
    final rk = _kind(s, kCatRuling, 'المحكمة الابتدائية');
    final f = _form('r1', 'المحكمة الابتدائية', cat: kCatRuling)..court = 'المحكمة الابتدائية';
    await s.saveForm(f);
    expect(await s.renameKind(rk, 'المحكمة الاقتصادية'), isNull);
    expect(rk.court, 'المحكمة الاقتصادية');
    expect(_f(s, 'r1').name, 'المحكمة الاقتصادية');
    expect(_f(s, 'r1').court, 'المحكمة الاقتصادية');
    expect(s.courts.contains('المحكمة الاقتصادية'), isTrue);
    expect(s.courts.contains('المحكمة الابتدائية'), isFalse);
  });

  test('kinds added before 1.44 get 24 hours from the update, kept if an older phone rewrites the list', () async {
    final dir = _dir();
    final s0 = await _state(dir: dir);
    // نوع مضاف قبل 1.44: بلا وقت إضافة، ولا سجل formKindsMeta.
    s0.kinds.add(FormKind('نموذج قديم قبل التحديث', 30, custom: true));
    await s0.repo.upsert(Col.settings, {'id': 'formKinds', 'value': s0.kinds.map((k) => k.toMap()..remove('createdAt')).toList()});
    await s0.repo.upsert(Col.settings, {'id': 'formKindsMeta', 'value': <String, int>{}});
    final before = DateTime.now().millisecondsSinceEpoch;

    final s = await _state(dir: dir);
    final k = _kind(s, kCatForm, 'نموذج قديم قبل التحديث');
    expect(k.createdAt >= before, isTrue);
    expect(s.canEditKindName(k), isTrue);
    expect(s.kindMeta[k.metaKey], k.createdAt);
    final at = k.createdAt;

    // هاتف على 1.43 يكتب القائمة بلا createdAt (لا يعرفه): الوقت يبقى من formKindsMeta.
    final old = s.kinds.map((x) => x.toMap()..remove('createdAt')).toList();
    await s.repo.upsert(Col.settings, {'id': 'formKinds', 'value': old});
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final s2 = await _state(dir: dir);
    expect(_kind(s2, kCatForm, 'نموذج قديم قبل التحديث').createdAt, at);
  });

  test('appeal form numbers: 24 hours to rename or delete, rename follows saved requests', () async {
    final s = await _state();
    expect(s.canEditAppealType(kAppealFormTypes.first), isFalse);
    await s.addAppealFormType('نموذج 9 تجريبي');
    expect(s.customAppealFormTypes, contains('نموذج 9 تجريبي'));
    expect(s.canEditAppealType('نموذج 9 تجريبي'), isTrue);
    expect(s.appealTypeEditLeft('نموذج 9 تجريبي')!.inHours, 23);

    final r1 = OfficeRequest(id: 'q1', fileId: 'f1', templateId: 'eta-1-appeal-petition', title: 'صحيفة طعن على نموذج نموذج 9 تجريبي', values: {'formType': 'نموذج 9 تجريبي'});
    final r2 = OfficeRequest(id: 'q2', fileId: 'f1', templateId: 'eta-1-appeal-petition', title: 'اسم كتبه المستخدم', values: {'formType': 'نموذج 9 تجريبي'});
    s.requests.addAll([r1, r2]);
    await s.repo.upsert(Col.requests, r1.toMap());
    await s.repo.upsert(Col.requests, r2.toMap());
    expect(s.requestsOfAppealType('نموذج 9 تجريبي'), 2);

    expect(await s.renameAppealFormType('نموذج 9 تجريبي', 'نموذج 9 مصحح'), isNull);
    expect(s.appealFormTypes, contains('نموذج 9 مصحح'));
    expect(s.appealFormTypes, isNot(contains('نموذج 9 تجريبي')));
    expect(r1.values['formType'], 'نموذج 9 مصحح');
    expect(r1.title, 'صحيفة طعن على نموذج نموذج 9 مصحح');
    expect(r2.title, 'اسم كتبه المستخدم');
    expect(s.canEditAppealType('نموذج 9 مصحح'), isTrue);

    // بعد المهلة: لا تعديل ولا حذف.
    final key = kindMetaKey(AppState.kAppealMetaCat, 'نموذج 9 مصحح');
    final tpl = s.reqTpl[ReqTplIds.appealTypes]!;
    (tpl['meta'] as Map)['نموذج 9 مصحح'] = DateTime.now().millisecondsSinceEpoch - day - 1;
    s.kindMeta[key] = DateTime.now().millisecondsSinceEpoch - day - 1;
    expect(s.canEditAppealType('نموذج 9 مصحح'), isFalse);
    expect(await s.deleteAppealFormType('نموذج 9 مصحح'), contains('انتهت'));

    await s.addAppealFormType('نموذج للحذف');
    expect(await s.deleteAppealFormType('نموذج للحذف'), isNull);
    expect(s.appealFormTypes, isNot(contains('نموذج للحذف')));
  });

  test('the window counts on the server clock, not the phone clock', () async {
    final server = Server136();
    // ساعة الهاتف متأخرة 3 أيام: بعد أول رد من الخادم يُحسب الوقت بساعة الخادم.
    final a = await device(server, 'v144clock', clock: () => DateTime.now().millisecondsSinceEpoch - 3 * day);
    expect(await a.createOwner(name: 'إسلام السايح', phone: kOwnerPhone, password: '123456'), isNull);
    await a.repo.sync();
    expect((a.nowMs - DateTime.now().millisecondsSinceEpoch).abs() < 5000, isTrue);
    await a.addKind(FormKind('نموذج بساعة الخادم', 30, custom: true));
    final k = _kind(a, kCatForm, 'نموذج بساعة الخادم');
    expect((k.createdAt - DateTime.now().millisecondsSinceEpoch).abs() < 5000, isTrue);
    expect(a.canEditKindName(k), isTrue);
  });
}
