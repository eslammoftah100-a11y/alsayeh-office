// 1.59: إصلاحات المراجعة، واستعادة كلمة المرور على منطق الخادم الحقيقي (Code.gs داخل node).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/edit_watch.dart';
import 'package:alsayeh_office/data/demo_data.dart' show hashPassword;
import 'package:alsayeh_office/data/holidays_expected.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/sync_repository.dart';
import 'package:alsayeh_office/data/sync_transport.dart';
import 'package:alsayeh_office/forms/forms.dart';
import 'package:alsayeh_office/logic/dates.dart';
import 'package:alsayeh_office/logic/password.dart';
import 'package:alsayeh_office/screens/request_screens.dart' show requestPeriod;
import 'package:alsayeh_office/services/export_service.dart';
import 'package:alsayeh_office/services/file_drop.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_test.dart' show device, settle;
import 'v158_test.dart' show Server158, pair;

OfficeFile mk(String id, int code) => OfficeFile(id: id, code: code, kind: FileKind.tax, clientIds: [], title: 'شركة النيل $id', regNo: '123456789', address: '12 ش فؤاد، الإسكندرية', taxTypes: [TaxTypeEntry(name: 'قيمة مضافة', sap: true)]);

Future<void> both(AppState a, AppState b) async {
  for (var i = 0; i < 3; i++) {
    await a.repo.sync();
    await b.repo.sync();
    await settle();
  }
}

/// الخادم الحقيقي: كل طلب سطر إلى node وردّه سطر.
class NodeServer implements SyncTransport {
  NodeServer._(this._p) {
    _p.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((l) {
      if (_wait.isNotEmpty) _wait.removeAt(0).complete(jsonDecode(l));
    });
    _p.stderr.transform(utf8.decoder).listen((e) => err.write(e));
  }
  final Process _p;
  final err = StringBuffer();
  final _wait = <Completer<dynamic>>[];
  bool offline = false;
  static Future<NodeServer> start() async => NodeServer._(await Process.start('node', ['server/test/bridge.js', 'server/Code.gs']));
  Future<dynamic> send(Map<String, dynamic> q) {
    final c = Completer<dynamic>();
    _wait.add(c);
    _p.stdin.writeln(jsonEncode(q));
    return c.future.timeout(const Duration(seconds: 20), onTimeout: () => throw 'node: $err');
  }

  Future<List<Map>> mails() async => [for (final m in await send({'ctl': 'mails'}) as List) m as Map];
  Future<String> lastCode(String to) async => RegExp(r'\b\d{6}\b').firstMatch('${(await mails()).lastWhere((m) => m['to'] == to && RegExp(r'\b\d{6}\b').hasMatch('${m['body']}'))['body']}')!.group(0)!;
  /// بعد الاختبار: مزامنة ما زالت في الخلفية تجد الخادم مغلقاً، لا عملية node منتهية.
  void stop() {
    offline = true;
    for (final c in _wait) {
      c.future.ignore();
      c.completeError(SyncException('offline'));
    }
    _wait.clear();
    _p.stdin.done.ignore();
    _p.kill();
  }

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (offline) throw SyncException('offline');
    final j = Map<String, dynamic>.from(await send(body) as Map);
    if (j['ok'] != true) {
      final e = '${j['error'] ?? ''}';
      if (e == 'busy') throw SyncException('busy');
      if (e.contains('locked')) throw SyncException('locked');
      if (e == 'gone') throw SyncException('gone');
      if (e.contains('auth')) throw SyncException('auth');
      throw SyncException('server', e);
    }
    return j;
  }
}

Future<AppState> real(NodeServer s, String tag) async {
  SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true});
  final st = AppState(repository: SyncRepository(LocalRepository(rootOverride: Directory.systemTemp.createTempSync('v159$tag')), s, autoSync: false), demoMode: false);
  await st.init();
  return st;
}

void main() {
  AppState.onDone = (_) {};

  test('1.59: ملف كبير محذوف يصل للسلة على كل الأجهزة ويُسترجع بنماذجه ومستنداته', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'big');
    final f = mk('fbig', 1);
    await a.saveFile(f);
    for (var i = 0; i < 40; i++) {
      await a.saveForm(TaxForm.fromMap({...TaxForm(id: 'fm$i', fileId: 'fbig', name: 'نموذج 19 ضرائب', days: 30, noticeDate: DateTime(2026, 5, 1)).toMap(), 'notes': 'تم الطعن في الميعاد ' * 20}));
    }
    for (var i = 0; i < 70; i++) {
      await a.addAttachment(f: f, name: 'مستند رقم $i من الملف', bytes: Uint8List(10), mime: 'pdf', quiet: true);
    }
    await settle();
    await both(a, b);
    await a.deleteOfficeFile(f);
    await both(a, b);
    for (final c in s.rows.values) {
      for (final r in c.values) {
        expect('${r[2]}'.length, lessThanOrEqualTo(kMaxRecordChars));
      }
    }
    expect(b.files, isEmpty);
    await a.repo.authenticate(kOwnerPhone, hashPassword('123456'));
    await settle();
    expect(a.trash, hasLength(1), reason: 'بعد تحميل كامل');
    expect(b.trash, hasLength(1));
    expect(await b.restoreTrash(b.trash.single), isTrue);
    await both(a, b);
    for (final d in [a, b]) {
      expect(d.files, hasLength(1));
      expect(d.forms, hasLength(40));
      expect(d.attachments, hasLength(70));
      expect(d.trash, isEmpty);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('1.59: تنبيه المواعيد لا يتكرر على جهازين، ولا يفوت لو لم يُفتح التطبيق في يومه', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'dup');
    for (final left in [0, 1, 2, 4, 6, 9]) {
      await a.saveFile(mk('f$left', left + 1));
      await a.saveForm(TaxForm(id: 'x$left', fileId: 'f$left', name: 'نموذج 19 ضرائب', days: 30, noticeDate: today())..manualDue = addDays(today(), left));
    }
    await both(a, b);
    await a.prefs.clear(); // الذاكرة واحدة للجهازين في الاختبار، والدخول عمل تنبيهات اليوم قبل تسجيل النماذج
    await a.dailyChores();
    await a.prefs.clear();
    await b.dailyChores();
    await both(a, b);
    for (final d in [a, b]) {
      final n = d.myNotices.where((n) => n.ref.startsWith('form:')).toList();
      expect(n.map((x) => x.ref).toSet().length, n.length, reason: 'بلا تكرار');
      expect({for (final x in n) x.ref.split(':')[1]}, {'x0', 'x1', 'x2', 'x4', 'x6'});
    }
  });

  test('1.59: جهاز لم يُفتح شهراً لا يمسح مستندات ملف استُرجع', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'pg');
    final f = mk('f', 1);
    await a.saveFile(f);
    await a.addAttachment(f: f, name: 'عقد', bytes: Uint8List(10), mime: 'pdf', quiet: true);
    await settle();
    await both(a, b);
    await a.deleteOfficeFile(f);
    await a.repo.upsert(Col.trash, {...a.trash.single.toMap(), 'deletedAt': DateTime.now().subtract(const Duration(days: 31)).toIso8601String()});
    await both(a, b);
    await a.restoreTrash(a.trash.single);
    await a.repo.sync();
    await b.purgeExpiredTrash();
    await both(a, b);
    expect(a.attachments, hasLength(1));
    expect(s.files, hasLength(1));
  });

  test('1.59: أول دخول بثلاثة آلاف سجل يتم في ثوانٍ', () async {
    final s = Server158();
    final a = await device(s, 'g');
    await a.createOwner(name: 'المالك', phone: kOwnerPhone, password: '123456');
    await a.repo.sync();
    for (var i = 0; i < 3000; i++) {
      s.rows['forms']!['g$i'] = [1000, 0, jsonEncode(TaxForm(id: 'g$i', fileId: 'f${i ~/ 10}', name: 'نموذج 19 ضرائب', days: 30, noticeDate: DateTime(2026, 5, 1)).toMap()), 5000];
    }
    s.stamp = 6000;
    final b = await device(s, 'h');
    final w = Stopwatch()..start();
    expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
    expect(b.forms, hasLength(3000));
    expect(w.elapsed.inSeconds, lessThan(15));
  }, timeout: const Timeout(Duration(minutes: 3)));

  // على توقيت القاهرة (TZ=Africa/Cairo) تغيّر الساعة 30 أبريل و28 أكتوبر 2027؛ وعلى غيره يبقى الحساب صحيحاً أيضاً.
  test('1.59: المواعيد والأيام المتبقية صحيحة حول تغيير الساعة', () {
    final cal = HolidayCalendar(const []);
    for (var d = DateTime(2027, 9, 20); d.isBefore(DateTime(2027, 11, 5)); d = DateTime(d.year, d.month, d.day + 1)) {
      for (final k in [15, 30, 60]) {
        expect(dayOnly(cal.fromNotice(d, k).original), DateTime(d.year, d.month, d.day + k));
      }
    }
    for (var i = 1; i < 250; i++) {
      expect(daysBetween(DateTime(2027, 4, 1), DateTime(2027, 4, 1 + i)), i);
      expect(addDays(DateTime(2027, 4, 1), i), DateTime(2027, 4, 1 + i));
      expect(addDays(DateTime(2027, 4, 30), i), DateTime(2027, 4, 30 + i));
    }
  });

  test('1.59: العيد المتوقع ينبّه ولا يمد الميعاد حتى يثبّته المكتب', () {
    expect(kExpectedHolidays.where((e) => e.year == 2027).length, 5);
    final due = DateTime(2027, 3, 9); // أول الفطر المتوقع، ثلاثاء
    final before = HolidayCalendar(const [], expected: kExpectedHolidays.expand((e) => e.dates)).adjust(due);
    expect((before.alert, before.expected, before.extended), (true, true, false));
    final after = HolidayCalendar([for (var i = 0; i < 3; i++) DateTime(2027, 3, 9 + i)]).adjust(due);
    expect(after.extended, isTrue);
    expect(after.effective, DateTime(2027, 3, 14)); // بعد الجمعة والسبت
  });

  test('1.59: كلمات المرور الضعيفة مرفوضة', () {
    for (final x in ['12345', '123456', '١٢٣٤٥٦', '111111', '987654', 'password', 'abcdef', '01111058099', '1058099']) {
      expect(weakPassword(x, phone: '01111058099'), isNotNull, reason: x);
    }
    expect(weakPassword('734921'), isNull);
    expect(weakPassword('734921', owner: true), isNotNull);
    expect(weakPassword('maktab7349', owner: true), isNull);
  });

  test('1.59: المأمورية ونوع الطلب أولاً في كل القوالب، وبيانات الممول كلها تلقائية', () async {
    final s = Server158();
    final (a, _) = await pair(s, 'tpl');
    await a.saveClient(Client(id: 'c1', name: 'عميل', phones: ['01000000077', '034800000'], email: 'taxpayer@example.com'));
    final o = a.taxOffices.firstWhere((x) => x.address.isNotEmpty);
    final f = mk('f', 1)
      ..clientIds = ['c1']
      ..activity = 'مقاولات'
      ..commercialRegister = '5566'
      ..fileNo = ['5', '210', '37', '1204', '9']
      ..combined = true
      ..mamuriya = o.name;
    await a.saveFile(f);
    for (final d in builtInForms()) {
      final secs = formInputSections(d);
      final hasOffice = d.inputs.any((i) => i.src == FSrc.office || i.key == 'office_name');
      if (hasOffice) expect(secs.first.$2.any((i) => i.src == FSrc.office || i.key == 'office_name'), isTrue, reason: d.id);
      expect(secs.expand((x) => x.$2).map((i) => i.key).toSet(), {for (final i in d.inputs) if (secs.any((x) => x.$2.contains(i))) i.key}, reason: d.id);
      final v = a.requestAutofill(d, f);
      final want = {FSrc.office: isNotEmpty, FSrc.taxpayer: f.title, FSrc.regNo: '123456789', FSrc.activity: 'مقاولات', FSrc.address: f.address, FSrc.commercialRegister: '5566', FSrc.phone: '01000000077', FSrc.email: 'taxpayer@example.com', FSrc.fileNo: '5 / 210 / 37 / 1204 / 9'};
      for (final i in d.inputs) {
        if (want.containsKey(i.src)) expect(v[i.key], want[i.src], reason: '${d.id} ${i.key}');
        if (i.key == 'office_address') expect(v[i.key], isNotEmpty, reason: d.id);
      }
    }
    expect(a.officeByName(o.name)?.address, o.address);
  });

  test('1.59: تصدير الطلبات المقدمة PDF وExcel بكل أعمدته', () async {
    final s = Server158();
    final (a, _) = await pair(s, 'exp');
    await a.saveFile(mk('f', 1));
    await a.addDemoRequests();
    final list = a.requests.take(5).toList();
    final r = requestsReport(a, list, 'كل الأنواع', type: (x) => a.templateDef(x.templateId)?.title ?? '', period: requestPeriod);
    expect(r.rows, hasLength(5));
    expect(r.headers, hasLength(r.rows.first.length));
    expect(r.rows.first.map((x) => '$x').join(' '), contains('شركة النيل'));
  });

  test('1.59: الملفات المُفلتة: المقبول يُقرأ، وغيره يُرفض بسببه', () async {
    final d = Directory.systemTemp.createTempSync('drop');
    final ok = File('${d.path}/عقد.pdf')..writeAsBytesSync([1, 2, 3]);
    final bad = File('${d.path}/برنامج.exe')..writeAsBytesSync([1]);
    final r = await readDropped([ok.path, bad.path, d.path]);
    expect(r.$1.map((x) => x.name), ['عقد.pdf']);
    expect(r.$2, hasLength(2));
  });

  test('1.59: بنود الكمبيوتر لا تظهر في «ما الجديد» على الموبايل', () {
    final n = kReleases.first;
    expect(n.version, '1.59');
    for (final w in ['السحب والإفلات', 'شريط التنقل', 'أعلى اليسار', 'بالأصفر', 'المزدوج']) {
      expect(n.mobile!.any((x) => x.contains(w)), isFalse, reason: w);
    }
    expect(n.items, containsAll(n.mobile!));
  });

  group('1.59 على منطق الخادم الحقيقي', () {
    late NodeServer s;
    setUp(() async => s = await NodeServer.start());
    tearDown(() => s.stop());
    const mail = 'owner@example.com', staff = '01000000009';

    Future<AppState> office() async {
      final a = await real(s, 'o');
      await a.createOwner(name: 'المالك', phone: kOwnerPhone, password: 'maktab7349');
      await a.repo.sync();
      await settle();
      return a;
    }

    test('البريد: التنبيه حتى التأكيد، ثم استعادة كلمة المرور بالكود، والقديمة لا تدخل', () async {
      final a = await office();
      expect(a.needsEmail, isTrue);
      expect(await a.emailStart(mail, current: 'غلط12345'), 'كلمة السر الحالية غير صحيحة');
      expect(await a.emailStart(mail, current: 'maktab7349'), isNull);
      expect(await a.emailConfirm('000000'), 'الكود غير صحيح');
      expect(await a.emailConfirm(await s.lastCode(mail)), isNull);
      expect((a.needsEmail, a.me!.email), (false, mail));
      await a.saveClient(Client(id: 'c1', name: 'عميل قبل النسيان'));
      await a.repo.sync();

      // جهاز آخر نسي صاحبه الكلمة
      final b = await real(s, 'b');
      final n = (await s.mails()).length;
      expect(await b.recoverStart('01000000000'), isNull, reason: 'رقم غير مسجل: نفس الرد');
      expect((await s.mails()).length, n, reason: 'ولا رسالة');
      expect(await b.recoverStart(kOwnerPhone), isNull);
      final code = await s.lastCode(mail);
      expect((await b.recoverCheck(kOwnerPhone, code == '123456' ? '654321' : '123456')).$1, 'الكود غير صحيح');
      final (e, token) = await b.recoverCheck(kOwnerPhone, code);
      expect((e, token.isNotEmpty), (null, true));
      expect(await b.recoverSet(kOwnerPhone, token, '123456', owner: true), isNotNull, reason: 'ضعيفة');
      expect(await b.recoverSet(kOwnerPhone, token, 'jadida2580', owner: true), isNull);
      expect(await b.recoverSet(kOwnerPhone, token, 'okhra25801', owner: true), isNotNull, reason: 'الإذن مرة واحدة');
      expect(await b.loginAsync(kOwnerPhone, 'maktab7349'), isNotNull);
      expect(await b.loginAsync(kOwnerPhone, 'jadida2580'), isNull);
      expect(b.clients.single.name, 'عميل قبل النسيان');
    });

    test('تغيير البريد: القديم سارٍ حتى تأكيد الجديد', () async {
      final a = await office();
      await a.emailStart(mail, current: 'maktab7349');
      await a.emailConfirm(await s.lastCode(mail));
      await s.send({'ctl': 'cacheClear'});
      expect(await a.emailStart('new@example.com'), isNotNull, reason: 'بلا كلمة المرور');
      expect(await a.emailStart('new@example.com', current: 'maktab7349'), isNull);
      expect(a.me!.email, mail);
      expect(await a.emailConfirm(await s.lastCode('new@example.com')), isNull);
      expect(a.me!.email, 'new@example.com');
    });

    test('كود الطوارئ: للمالك، مرة واحدة، ولا يُحفظ نصه على الخادم', () async {
      final a = await office();
      expect((await a.createEmergency('غلط12345')).$1, isNotNull);
      final (e, code) = await a.createEmergency('maktab7349');
      expect(e, isNull);
      expect(code, matches(RegExp(r'^([A-Z2-9]{4}-){4}[A-Z2-9]{4}$')));
      expect(jsonEncode(await s.send({'ctl': 'rows', 'c': 'members'})), isNot(contains(code)));
      final b = await real(s, 'e');
      expect((await b.emergencyUse(kOwnerPhone, 'AAAA-AAAA-AAAA-AAAA-AAAA')).$1, isNotNull);
      final (e2, token) = await b.emergencyUse(kOwnerPhone, code.toLowerCase().replaceAll('-', ' '));
      expect(e2, isNull);
      expect(await b.recoverSet(kOwnerPhone, token, 'jadida2580', owner: true), isNull);
      expect(await b.loginAsync(kOwnerPhone, 'jadida2580'), isNull);
      expect((await b.emergencyUse(kOwnerPhone, code)).$1, isNotNull, reason: 'استُخدم');
    });

    test('عضو عادي: يستعيد كلمته ببريده، ولا يأخذ كود طوارئ', () async {
      final a = await office();
      await a.saveMember(Member(id: 'm9', name: 'موظف', phone: staff, passwordHash: hashPassword('734921'), role: Role.staff, job: 'موظف', perms: ['clients.view']));
      await a.repo.sync();
      final b = await real(s, 's');
      expect(await b.loginAsync(staff, '734921'), isNull);
      expect(b.needsEmail, isTrue);
      expect((await b.createEmergency('734921')).$1, isNotNull);
      expect(await b.emailStart('staff@example.com', current: '734921'), isNull);
      expect(await b.emailConfirm(await s.lastCode('staff@example.com')), isNull);
      await b.logout();
      expect(await b.recoverStart(staff), isNull);
      final (_, token) = await b.recoverCheck(staff, await s.lastCode('staff@example.com'));
      expect(await b.recoverSet(staff, token, '852741x'), isNull);
      expect(await b.loginAsync(staff, '852741x'), isNull);
    });

    test('1.59: خانتان مختلفتان من جهازين تبقيان، والخانة نفسها تطلب الاختيار', () async {
      final a = await office();
      final b = await real(s, 'cf');
      expect(await b.loginAsync(kOwnerPhone, 'maktab7349'), isNull);
      await a.saveFile(mk('f', 1));
      await both(a, b);
      a.files.single.address = 'عنوان من الموبايل';
      await a.saveFile(a.files.single);
      b.files.single.activity = 'نشاط من الكمبيوتر';
      await b.saveFile(b.files.single);
      await both(a, b);
      for (final d in [a, b]) {
        expect(d.files.single.address, 'عنوان من الموبايل');
        expect(d.files.single.activity, 'نشاط من الكمبيوتر');
        expect(d.clashes, isEmpty);
      }
      a.files.single.address = 'عنوان أ';
      await a.saveFile(a.files.single);
      await settle();
      b.files.single.address = 'عنوان ب';
      await b.saveFile(b.files.single);
      await both(a, b);
      final who = [a, b].firstWhere((d) => d.clashes.isNotEmpty);
      final x = who.clashes.single;
      expect(who.clashTitle(x), contains('شركة النيل'));
      expect(x.fields.single.path, ['address']);
      final shown = who.files.single.address;
      await who.settleClash(x, {0});
      await both(a, b);
      expect(who.clashes, isEmpty);
      expect(a.files.single.address, b.files.single.address);
      expect(a.files.single.address, isNot(shown));
    });

    test('1.59: شغل عضو بلا إنترنت لا يضيع عند دخول عضو آخر على نفس الجهاز', () async {
      final a = await office();
      final b = await real(s, 'sw');
      await a.saveMember(Member(id: 'm9', name: 'موظف', phone: '01000000009', passwordHash: hashPassword('123456'), role: Role.staff, job: 'موظف', perms: ['clients.view']));
      await both(a, b);
      expect(await b.loginAsync('01000000009', '123456'), isNull);
      await b.logout();
      expect(await b.loginAsync(kOwnerPhone, 'maktab7349'), isNull);
      s.offline = true;
      await b.saveClient(Client(id: 'lost', name: 'عميل سجله المالك بلا إنترنت'));
      await b.logout();
      await b.loginAsync('01000000009', '123456');
      s.offline = false;
      await b.repo.sync();
      await settle();
      await b.logout();
      expect(await b.loginAsync(kOwnerPhone, 'maktab7349'), isNull);
      await both(a, b);
      expect('${await s.send({'ctl': 'rows', 'c': 'clients'})}', contains('lost'));
      expect(a.clients.any((c) => c.id == 'lost'), isTrue);
    });

    test('1.59: شاشة تعديل مفتوحة ووصل تعديل من جهاز آخر أثناءها: لا يُمحى عند الحفظ', () async {
      final a = await office();
      final b = await real(s, 'ew');
      expect(await b.loginAsync(kOwnerPhone, 'maktab7349'), isNull);
      await a.saveFile(mk('f', 1));
      await both(a, b);
      // فتح شاشة التعديل: القيم القديمة في خاناتها
      EditWatch.begin();
      final open = OfficeFile.fromMap(jsonDecode(jsonEncode(b.files.single.toMap())));
      a.files.single.address = 'عنوان من الموبايل';
      await a.saveFile(a.files.single);
      await both(a, b);
      expect(b.files.single.address, 'عنوان من الموبايل');
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      open.activity = 'نشاط من الكمبيوتر';
      await b.saveFile(open);
      EditWatch.end();
      await both(a, b);
      for (final d in [a, b]) {
        expect((d.files.single.address, d.files.single.activity), ('عنوان من الموبايل', 'نشاط من الكمبيوتر'));
        expect(d.clashes, isEmpty);
      }
    });
  });
}
