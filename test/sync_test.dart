import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/demo_data.dart' show hashPassword;
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/sync_repository.dart';
import 'package:alsayeh_office/data/sync_transport.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خادم وهمي بنفس منطق server/Code.gs: التحقق، الإعداد الأول، آخر تعديل يفوز، قفل بعد 10 محاولات.
class FakeServer implements SyncTransport {
  final Map<String, Map<String, List<dynamic>>> rows = {
    for (final c in Col.all) c: {},
  }; // id ← [u, d, data, s]
  final Map<String, Uint8List> files = {};
  final Map<String, int> fails = {};
  int stamp = 1000;
  bool offline = false;
  bool mailEnabled = false; // السكريبت القديم لا يعرف «mail»
  List<Map<String, dynamic>> mailMsgs = [];

  /// 1.19: ملفات سرية مخفية عن العضو (لا تُرسل هي وما يتبعها)، وما يراه منها، وعمليات يرفضها الخادم.
  Set<String> hidden = {};
  List<String> visible = [];
  Set<String> deny = {};

  bool get membersEmpty => rows['members']!.isEmpty;

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (offline) throw SyncException('offline');
    final action = body['action'];
    if (action == 'probe') return {'ok': true, 'empty': membersEmpty};
    _auth(body);
    switch (action) {
      case 'pull':
        final since = body['since'] as int;
        final recs = <Map<String, dynamic>>[];
        rows.forEach(
          (c, m) => m.forEach((id, r) {
            if (hidden.isNotEmpty && r[2] != '') {
              final d = jsonDecode(r[2]) as Map;
              if (hidden.contains(c == 'files' ? id : '${d['fileId']}')) return;
            }
            if ((r[3] as int) > since)
              recs.add({
                'c': c,
                'id': id,
                'u': r[0],
                'd': r[1] == 1,
                'data': r[2],
                's': r[3],
              });
          }),
        );
        return {
          'ok': true,
          'recs': recs,
          'hid': hidden.toList(),
          'vis': visible,
        };
      case 'push':
        stamp++;
        var applied = 0;
        final denied = <Map<String, dynamic>>[];
        for (final o in (body['ops'] as List)) {
          final m = rows[o['c']]!;
          final cur = m[o['id']];
          if (deny.contains(o['id'])) {
            denied.add({'c': o['c'], 'id': o['id'], 'exists': cur != null});
            continue;
          }
          if (cur == null || (cur[0] as int) <= (o['u'] as int)) {
            m[o['id']] = [
              o['u'],
              o['d'] == true ? 1 : 0,
              o['d'] == true ? '' : o['data'],
              stamp,
            ];
            applied++;
          }
        }
        return {'ok': true, 'applied': applied, 'denied': denied};
      case 'upload':
        final id = 'F${files.length + 1}';
        files[id] = base64Decode(body['b64']);
        return {'ok': true, 'id': id};
      case 'download':
        return {'ok': true, 'b64': base64Encode(files[body['id']]!)};
      case 'deleteFile':
        files.remove(body['id']);
        return {'ok': true};
      case 'mail':
        if (!mailEnabled) break;
        return {
          'ok': true,
          'office': 'office@example.com',
          'msgs': body['sender'] == '' ? [] : mailMsgs,
          'codes': [
            {
              'email': 'client@example.com',
              'code': '123456789',
              'at': DateTime.now().toIso8601String(),
            },
          ],
        };
    }
    throw SyncException('server', 'unknown action');
  }

  void _auth(Map<String, dynamic> b) {
    if (membersEmpty) return;
    final phone = b['phone'];
    if ((fails[phone] ?? 0) >= 10) throw SyncException('locked');
    for (final r in rows['members']!.values) {
      if (r[1] == 1) continue;
      final d = jsonDecode(r[2]);
      if (d['active'] == false) continue; // مثل الخادم: الموقوف لا يدخل
      if (d['phone'] == phone &&
          d['passwordHash'] == b['ph'] &&
          b['ph'] != '') {
        fails.remove(phone);
        return;
      }
    }
    fails[phone] = (fails[phone] ?? 0) + 1;
    throw SyncException('auth');
  }
}

/// 1.37: مثل الخادم 12 (stripHash): بصمة كلمة مرور غير صاحبها لا تخرج في pull.
class StripServer extends FakeServer {
  bool strip = true;

  /// نوع كل طلب وصل (1.39: للتأكد أن الدخول تحقق خفيف بلا تنزيل).
  final List<String> calls = [];

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    calls.add('${body['action']}');
    final r = await super.call(body);
    if (!strip || body['action'] != 'pull') return r;
    for (final rec in (r['recs'] as List)) {
      if (rec['c'] != 'members' || rec['data'] == '') continue;
      final d = jsonDecode(rec['data'] as String) as Map;
      if (d['phone'] != body['phone']) {
        d['passwordHash'] = '';
        rec['data'] = jsonEncode(d);
      }
    }
    return r;
  }
}

/// 1.42: يؤخر ردود رقم معيّن (مزامنة حساب سابق ما زالت جارية) ويسجل كل طلب برقمه وكلمة مروره.
class SlowServer extends StripServer {
  String? slowPhone;
  Duration slow = const Duration(milliseconds: 300);
  final List<(String, String, String, String)> seen =
      []; // (action, phone, ph, result)
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (body['phone'] == slowPhone) await Future<void>.delayed(slow);
    final key = ('${body['action']}', '${body['phone']}', '${body['ph']}');
    try {
      final r = await super.call(body);
      seen.add((key.$1, key.$2, key.$3, 'ok'));
      return r;
    } on SyncException catch (e) {
      seen.add((key.$1, key.$2, key.$3, e.code));
      rethrow;
    }
  }
}

Future<AppState> device(
  FakeServer s,
  String name, {
  int Function()? clock,
}) async {
  SharedPreferences.setMockInitialValues({
    'firstOpenDone': true,
    'biometricAsked': true,
  });
  final dir = Directory.systemTemp.createTempSync('alsayeh_sync_$name');
  final st = AppState(
    repository: SyncRepository(
      LocalRepository(rootOverride: dir),
      s,
      autoSync: false,
      clock: clock,
    ),
    demoMode: false,
  );
  await st.init();
  return st;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  test(
    'two devices: first setup, login on a new device, sync both ways, delete',
    () async {
      final server = FakeServer();
      final a = await device(server, 'a');
      expect(a.needsSetup, isTrue);
      expect(
        await a.createOwner(
          name: 'إسلام السايح',
          phone: kOwnerPhone,
          password: '123456',
        ),
        isNull,
      );
      await a.repo.sync();
      expect(server.membersEmpty, isFalse);

      final b = await device(server, 'b');
      expect(
        b.needsSetup,
        isFalse,
      ); // الخادم فيه أعضاء، فلا يُعرض الإعداد الأول
      expect(await b.loginAsync(kOwnerPhone, 'wrong1'), isNotNull);
      expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
      expect(b.me?.role, Role.owner);

      await b.saveClient(Client(id: 'c-b', name: 'عميل من جهاز ب'));
      await b.repo.sync();
      await a.repo.sync();
      await settle();
      expect(a.clients.map((c) => c.id), contains('c-b'));

      // حذف يصل للجهاز الآخر
      await a.repo.remove(Col.clients, 'c-b');
      await a.repo.sync();
      await b.repo.sync();
      await settle();
      expect(b.clients.where((c) => c.id == 'c-b'), isEmpty);
    },
  );

  test('last write wins and offline queue', () async {
    final server = FakeServer();
    var ta = 100, tb = 200;
    final a = await device(server, 'a2', clock: () => ta++);
    await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
    await a.repo.sync();
    final b = await device(server, 'b2', clock: () => tb++);
    await b.loginAsync(kOwnerPhone, '123456');

    // الجهازان بلا اتصال ويعدّلان العميل نفسه؛ الأحدث (ب) يفوز
    server.offline = true;
    await a.saveClient(Client(id: 'x', name: 'نسخة أ'));
    await b.saveClient(Client(id: 'x', name: 'نسخة ب'));
    await a.repo.sync(); // لا اتصال: تبقى في الطابور
    expect((a.repo as SyncRepository).pending, greaterThan(0));
    server.offline = false;
    await a.repo.sync(); // أ تُرسل أولاً بنسخة أقدم
    await b.repo.sync();
    await a.repo.sync();
    await settle();
    expect(a.clients.firstWhere((c) => c.id == 'x').name, 'نسخة ب');
    expect(b.clients.firstWhere((c) => c.id == 'x').name, 'نسخة ب');
    expect((a.repo as SyncRepository).pending, 0);
  });

  test('1.52: closing right after a save pushes it before the program ends', () async {
    final server = FakeServer();
    SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true});
    final dir = Directory.systemTemp.createTempSync('alsayeh_sync_close');
    final a = AppState(repository: SyncRepository(LocalRepository(rootOverride: dir), server), demoMode: false);
    await a.init();
    await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
    await a.repo.sync();
    await a.saveClient(Client(id: 'late', name: 'حفظ قبل الإغلاق'));
    expect(server.rows['clients']!.containsKey('late'), isFalse); // لم تبدأ مزامنته بعد
    await a.shutdown();
    expect(server.rows['clients']!.containsKey('late'), isTrue);
    expect((a.repo as SyncRepository).pending, 0);
    (a.repo as SyncRepository).dispose();
  });

  test('attachment upload and download on another device, lockout', () async {
    final server = FakeServer();
    final a = await device(server, 'a3');
    await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
    final f = OfficeFile(
      id: 'f1',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 'ملف',
    );
    await a.saveFile(f);
    await a.addAttachment(
      f: f,
      name: 'doc.pdf',
      bytes: Uint8List.fromList([1, 2, 3, 4]),
      mime: 'pdf',
    );
    await settle(); // 1.26: الرفع في الخلفية
    final att = a.attachments.single;
    expect(att.uploaded, isTrue);
    expect(att.remoteId, isNotEmpty);
    await a.repo.sync();

    final b = await device(server, 'b3');
    expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
    final got = b.attachments.single;
    final path = await b.ensureAttachment(got);
    expect(path, isNotNull);
    expect(File(path!).readAsBytesSync(), [1, 2, 3, 4]);

    // 10 محاولات خاطئة تقفل الرقم حتى لو الكلمة صحيحة بعدها
    final c = await device(server, 'c3');
    for (var i = 0; i < 10; i++) {
      await c.loginAsync(kOwnerPhone, 'bad$i');
    }
    expect(await c.loginAsync(kOwnerPhone, '123456'), contains('مقفل'));
    expect(hashPassword('123456').isNotEmpty, isTrue);
  });

  test('بريد الضرائب: السكريبت القديم = لم يُفعَّل بعد، والجديد يقرأ الرسائل والأكواد', () async {
    final server = FakeServer();
    final a = await device(server, 'mail');
    expect(
      await a.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: '123456',
      ),
      isNull,
    );
    await a.repo.sync();
    await a.fetchMail();
    expect(a.mailStatus, 'off');
    expect(a.mailMsgs, isEmpty);
    server.mailEnabled = true;
    server.mailMsgs = [
      {
        'id': 'm1',
        'at': DateTime.now().toIso8601String(),
        'from': 'sap@example.com',
        'to': 'client@example.com',
        'subject': 'إخطار',
        'body': 'نص',
      },
    ];
    await a.fetchMail();
    expect(a.mailStatus, 'ok');
    expect(a.officeEmail, 'office@example.com');
    expect(a.mailMsgs, isEmpty, reason: 'بلا عنوان مرسل: أكواد التحويل فقط');
    expect(a.mailCodes.single.code, '123456789');
    await a.setMailSender('sap@example.com');
    expect(a.mailMsgs.single.subject, 'إخطار');
    server.mailMsgs = [
      ...server.mailMsgs,
      {
        'id': 'm2',
        'at': DateTime.now().toIso8601String(),
        'from': 'sap@example.com',
        'to': 'client@example.com',
        'subject': 'إخطار ثان',
        'body': '',
      },
    ];
    await a.fetchMail();
    expect(
      a.notices.where((n) => n.ref == 'mail:m2').length,
      1,
      reason: 'إشعار للرسالة الجديدة فقط',
    );
    expect(a.notices.where((n) => n.ref == 'mail:m1'), isEmpty);
  });
  test('تغيير كلمة المرور من التطبيق لا يوقف المزامنة (المالك، وعضو جديد أول دخول)', () async {
    final server = FakeServer();
    final a = await device(server, 'pw_a');
    expect(
      await a.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: '123456',
      ),
      isNull,
    );
    await a.repo.sync();

    // المالك يغيّر كلمة مروره: الرفع التالي بالقديمة ثم يصبح الخادم يعرف الجديدة.
    expect(await a.changePassword('123456', 'newpass1'), isNull);
    await a.repo.sync();
    expect(a.repo.syncAlert, isNull);
    await a.saveClient(Client(id: 'c-after', name: 'عميل بعد التغيير'));
    await a.repo.sync();
    expect(a.repo.syncAlert, isNull);
    expect(server.rows['clients']!.containsKey('c-after'), isTrue);
    final owner = jsonDecode(server.rows['members']![a.me!.id]![2] as String);
    expect(owner['passwordHash'], hashPassword('newpass1'));

    // عضو جديد يضيفه المالك ويُجبر على تغيير كلمة المرور أول دخول من جهازه.
    await a.saveMember(
      Member(
        id: 'm-new',
        name: 'موظف جديد',
        phone: '01000000009',
        passwordHash: hashPassword('first1'),
        role: Role.staff,
        job: 'محاسب',
        mustChangePassword: true,
      ),
    );
    await a.repo.sync();
    final b = await device(server, 'pw_b');
    expect(await b.loginAsync('01000000009', 'first1'), isNull);
    expect(b.me!.mustChangePassword, isTrue);
    expect(await b.changePassword('first1', 'second2'), isNull);
    await b.saveClient(Client(id: 'c-new-member', name: 'عميل من الموظف'));
    await b.repo.sync();
    expect(b.repo.syncAlert, isNull);
    expect(server.rows['clients']!.containsKey('c-new-member'), isTrue);

    // كلمة المرور تغيّرت على الخادم من جهاز آخر: رسالة واضحة بدل التوقف الصامت.
    final row = server.rows['members']!['m-new']!;
    final d = jsonDecode(row[2] as String)
      ..['passwordHash'] = hashPassword('reset9');
    server.rows['members']!['m-new'] = [row[0], row[1], jsonEncode(d), row[3]];
    await b.saveClient(Client(id: 'c-x', name: 'س'));
    await b.repo.sync();
    expect(b.repo.syncAlert, contains('المزامنة متوقفة'));
  });

  test('1.19: الملف السري يُمسح من جهاز من لا يراه ويرجع كاملاً عند اختياره، والرفض يرجّع التعديل', () async {
    final server = FakeServer();
    final a = await device(server, 'p1');
    await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
    await a.saveMember(
      Member(
        id: 'st',
        name: 'محامٍ',
        phone: '01000000077',
        passwordHash: hashPassword('123456'),
        role: Role.staff,
        job: 'محامٍ',
      ),
    );
    final f = OfficeFile(
      id: 'sf',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 'ملف سري',
    );
    await a.saveFile(f);
    await a.saveForm(
      TaxForm(
        id: 'sx',
        fileId: 'sf',
        name: 'نموذج 19 ضرائب',
        days: 30,
        noticeDate: DateTime.now(),
        createdBy: 'm',
      ),
    );
    await a.repo.sync();

    final b = await device(server, 'p2');
    expect(await b.loginAsync('01000000077', '123456'), isNull);
    expect(b.file('sf'), isNotNull);
    expect(b.forms.where((x) => x.fileId == 'sf'), isNotEmpty);

    // صار سرياً ولم يُختر العضو: الخادم يذكره في hid فيُمسح من جهازه بكل ما يتبعه.
    server.hidden = {'sf'};
    await b.repo.sync();
    await settle();
    expect(b.file('sf'), isNull);
    expect(b.forms.where((x) => x.fileId == 'sf'), isEmpty);
    expect(
      (b.repo as SyncRepository).pending,
      0,
    ); // المسح محلي فقط، لا يُرفع حذف

    // اختاره المالك: يصل في vis فيُسحب كل شيء من جديد.
    server.hidden = {};
    server.visible = ['sf'];
    await b.repo.sync();
    await settle();
    expect(b.file('sf'), isNotNull);
    expect(b.forms.where((x) => x.fileId == 'sf'), isNotEmpty);

    // الخادم يرفض إضافة لا يملكها: تختفي من الجهاز ويظهر تنبيه.
    var deniedCount = 0;
    b.repo.onDenied = (n) => deniedCount = n;
    server.deny = {'cz'};
    await b.saveClient(Client(id: 'cz', name: 'مرفوض'));
    await b.repo.sync();
    await settle();
    expect(deniedCount, 1);
    expect(b.clients.where((c) => c.id == 'cz'), isEmpty);
    expect(server.rows['clients']!.containsKey('cz'), isFalse);
  });

  test('1.26: الحفظ لا ينتظر الرفع، والرفع لا يتكرر، ويُستأنف بعد إعادة فتح التطبيق، والتنزيل لا يُفتح نصفه', () async {
    final server = FakeServer();
    final dir = Directory.systemTemp.createTempSync('alsayeh_sync_bg');
    SharedPreferences.setMockInitialValues({
      'firstOpenDone': true,
      'biometricAsked': true,
    });
    AppState open() => AppState(
      repository: SyncRepository(
        LocalRepository(rootOverride: dir),
        server,
        autoSync: false,
      ),
      demoMode: false,
    );
    final a = open();
    await a.init();
    await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
    final f = OfficeFile(
      id: 'f1',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 'ملف',
    );
    await a.saveFile(f);
    // بلا إنترنت: الحفظ يتم على الجهاز فوراً، والرفع ينتظر
    server.offline = true;
    await a.addAttachment(
      f: f,
      name: 'طلب',
      bytes: Uint8List.fromList([9, 8, 7]),
      mime: 'pdf',
    );
    await settle();
    expect(a.attachments.single.uploaded, isFalse);
    expect(server.files, isEmpty);
    // التطبيق أُغلق وفُتح من جديد: الرفع المعلق محفوظ ويكتمل مع المزامنة
    server.offline = false;
    final b = open();
    await b.init();
    await b.loginAsync(kOwnerPhone, '123456');
    await b.repo.sync();
    await settle();
    expect(server.files.length, 1);
    expect(b.attachments.single.uploaded, isTrue);
    expect(b.attachments.single.remoteId, isNotEmpty);
    // مزامنتان وحفظ في نفس اللحظة: كل ملف يُرفع مرة واحدة
    await Future.wait([
      b.addAttachment(
        f: f,
        name: 'طلب 2',
        bytes: Uint8List.fromList([1]),
        mime: 'pdf',
      ),
      b.repo.sync(),
      b.repo.sync(),
    ]);
    await b.repo.sync();
    await settle();
    expect(server.files.length, 2);
    // فتحان متزامنان لمرفق من جهاز آخر: تنزيل واحد، والملف كامل
    final c = await device(server, 'c26');
    expect(await c.loginAsync(kOwnerPhone, '123456'), isNull);
    final att = c.attachments.firstWhere((x) => x.name == 'طلب');
    final paths = await Future.wait([
      c.ensureAttachment(att),
      c.ensureAttachment(att),
    ]);
    expect(paths[0], paths[1]);
    expect(File(paths[0]!).readAsBytesSync(), [9, 8, 7]);
    expect(File('${paths[0]}.part').existsSync(), isFalse);
  });

  group('1.37: two accounts on one phone (server strips other hashes)', () {
    Future<StripServer> office({bool strip = true}) async {
      final s = StripServer()..strip = strip;
      final a = await device(s, 'shared_a');
      await a.createOwner(name: 'م', phone: kOwnerPhone, password: '123456');
      await a.saveMember(
        Member(
          id: 'm-x',
          name: 'عضو',
          phone: '01000000009',
          passwordHash: hashPassword('first1'),
          role: Role.staff,
          job: 'محاسب',
        ),
      );
      await a.repo.sync();
      return s;
    }

    test('member first, then owner on the same phone', () async {
      final s = await office();
      final b = await device(s, 'shared_b');
      expect(await b.loginAsync('01000000009', 'first1'), isNull);
      await settle();
      await b.logout();
      expect(
        await b.loginAsync(kOwnerPhone, 'wrong1'),
        'كلمة المرور غير صحيحة',
      );
      expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
      expect(b.me!.role, Role.owner);
      // بصمة العضو الآخر لا تبقى على الهاتف بعد دخول المالك.
      await settle();
      expect(b.members.firstWhere((m) => m.id == 'm-x').passwordHash, isEmpty);
    });

    test('owner first, member, then owner again', () async {
      final s = await office();
      final b = await device(s, 'shared_c');
      expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
      await settle();
      await b.logout();
      expect(await b.loginAsync('01000000009', 'first1'), isNull);
      await settle();
      await b.repo.sync();
      await b.logout();
      expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
      expect(b.me!.role, Role.owner);
    });

    test('phone upgraded from 1.35 (all hashes on it), server 12', () async {
      final s = await office(strip: false); // الخادم 11 كان يرسل كل البصمات
      final b = await device(s, 'shared_d');
      expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
      await settle();
      s.strip = true; // نشر الخادم 12
      await b.repo.sync(); // 1.36: المسح على الهاتف عند أول مزامنة
      await settle();
      expect(b.members.firstWhere((m) => m.id == 'm-x').passwordHash, isEmpty);
      await b.logout();
      expect(await b.loginAsync('01000000009', 'first1'), isNull);
      expect(b.me!.id, 'm-x');
    });
  });

  group('1.37: switching accounts on one phone, fingerprint per account', () {
    const ownerPw = '123456', memberPhone = '01000000009', memberPw = 'first1';

    Future<StripServer> office() async {
      final s = StripServer();
      final a = await device(s, 'sw_office');
      await a.createOwner(name: 'م', phone: kOwnerPhone, password: ownerPw);
      await a.saveMember(
        Member(
          id: 'm-x',
          name: 'عضو',
          phone: memberPhone,
          passwordHash: hashPassword(memberPw),
          role: Role.staff,
          job: 'محاسب',
        ),
      );
      await a.repo.sync();
      return s;
    }

    /// هاتف على مجلد بيانات ثابت (إعادة التشغيل = نسخة جديدة على نفس المجلد والإعدادات).
    Future<AppState> phone(FakeServer s, Directory dir) async {
      final st = AppState(
        repository: SyncRepository(
          LocalRepository(rootOverride: dir),
          s,
          autoSync: false,
        ),
        demoMode: false,
      );
      await st.init();
      return st;
    }

    Future<void> prefsOnce() async => SharedPreferences.setMockInitialValues({
      'firstOpenDone': true,
      'biometricAsked': true,
    });

    Future<void> enter(AppState p, String ph, String pw) async {
      expect(await p.loginAsync(ph, pw), isNull, reason: 'login $ph');
      await settle();
      await p.repo.sync();
      await settle();
    }

    void othersBlank(AppState p) {
      for (final m in p.members) {
        if (m.id != p.me!.id) expect(m.passwordHash, isEmpty, reason: m.id);
      }
    }

    test('online: switch back and forth several times', () async {
      final s = await office();
      await prefsOnce();
      final p = await phone(s, Directory.systemTemp.createTempSync('sw_a'));
      for (var i = 0; i < 3; i++) {
        await enter(p, kOwnerPhone, ownerPw);
        expect(p.me!.role, Role.owner);
        othersBlank(p);
        await p.logout();
        await enter(p, memberPhone, memberPw);
        expect(p.me!.id, 'm-x');
        othersBlank(p);
        await p.logout();
      }
      expect(
        await p.loginAsync(memberPhone, 'wrong1'),
        'كلمة المرور غير صحيحة',
      );
    });

    test(
      'offline and after restart: both accounts that used the phone',
      () async {
        final s = await office();
        await prefsOnce();
        final dir = Directory.systemTemp.createTempSync('sw_b');
        var p = await phone(s, dir);
        await enter(p, kOwnerPhone, ownerPw);
        await p.logout();
        await enter(p, memberPhone, memberPw);
        await p.logout();
        s.offline = true;
        for (var i = 0; i < 3; i++) {
          expect(await p.loginAsync(kOwnerPhone, ownerPw), isNull);
          await settle();
          await p.logout();
          expect(await p.loginAsync(memberPhone, memberPw), isNull);
          await settle();
          await p.logout();
        }
        expect(
          await p.loginAsync(kOwnerPhone, 'wrong1'),
          'كلمة المرور غير صحيحة',
        );
        // إعادة تشغيل التطبيق بلا إنترنت
        p = await phone(s, dir);
        expect(await p.loginAsync(memberPhone, memberPw), isNull);
        await settle();
        await p.logout();
        expect(await p.loginAsync(kOwnerPhone, ownerPw), isNull);
        s.offline = false;
        await settle();
        await p.repo.sync();
        expect(p.repo.syncAlert, isNull);
      },
    );

    test('upgrade from 1.36 with blanked hashes', () async {
      final s = await office();
      await prefsOnce();
      final dir = Directory.systemTemp.createTempSync('sw_c');
      var p = await phone(s, dir);
      await enter(p, memberPhone, memberPw);
      await p.logout();
      await enter(p, kOwnerPhone, ownerPw);
      await p.logout();
      // حالة 1.36: لا بصمات محفوظة على الهاتف، وبصمة العضو ممسوحة من سجله.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('deviceHashes');
      p = await phone(s, dir);
      expect(p.members.firstWhere((m) => m.id == 'm-x').passwordHash, isEmpty);
      s.offline = true;
      expect(
        await p.loginAsync(memberPhone, memberPw),
        contains('يحتاج اتصالاً'),
      );
      s.offline = false;
      await enter(p, memberPhone, memberPw);
      await p.logout();
      s.offline = true;
      expect(await p.loginAsync(memberPhone, memberPw), isNull);
    });

    test('password changed on another phone: old one refused online', () async {
      final s = await office();
      await prefsOnce();
      final p = await phone(s, Directory.systemTemp.createTempSync('sw_d'));
      await enter(p, memberPhone, memberPw);
      await p.logout();
      await enter(p, kOwnerPhone, ownerPw);
      await p.logout();
      // العضو يغيّر كلمة مروره من هاتف آخر
      await prefsOnce();
      final other = await phone(
        s,
        Directory.systemTemp.createTempSync('sw_d2'),
      );
      await enter(other, memberPhone, memberPw);
      expect(await other.changePassword(memberPw, 'second2'), isNull);
      await other.repo.sync();
      expect(
        await p.loginAsync(memberPhone, memberPw),
        'كلمة المرور غير صحيحة',
      );
      expect(await p.loginAsync(memberPhone, 'second2'), isNull);
    });

    test('fingerprint opens the last account that enabled it', () async {
      final s = await office();
      await prefsOnce();
      final p = await phone(s, Directory.systemTemp.createTempSync('sw_e'));
      await enter(p, kOwnerPhone, ownerPw);
      await p.setBiometric(true);
      expect(p.biometricEnabled, isTrue);
      await p.logout();
      expect(p.biometricUser?.role, Role.owner);
      // عضو يدخل بكلمة المرور بلا بصمة: البصمة تبقى للمالك
      await enter(p, memberPhone, memberPw);
      expect(p.biometricEnabled, isFalse);
      expect(p.biometricOtherName, 'م');
      await p.logout();
      expect(p.biometricUser?.role, Role.owner);
      // العضو يفعّلها: تنتقل له
      await enter(p, memberPhone, memberPw);
      await p.setBiometric(true);
      await p.logout();
      expect(p.biometricUser?.id, 'm-x');
      await enter(p, kOwnerPhone, ownerPw);
      expect(p.biometricEnabled, isFalse);
      // المالك يوقفها من حسابه: لا تُلغى للعضو
      await p.setBiometric(false);
      await p.logout();
      expect(p.biometricUser?.id, 'm-x');
    });

    test(
      'fingerprint from before 1.37 stays with the account that used it',
      () async {
        final s = await office();
        SharedPreferences.setMockInitialValues({
          'firstOpenDone': true,
          'biometricAsked': true,
          'biometricEnabled': true,
          'lastUserId': 'm1',
        });
        final p = await phone(s, Directory.systemTemp.createTempSync('sw_f'));
        await settle();
        expect(p.biometricUserId, 'm1');
      },
    );
  });

  group('1.39: light login check, background sync, welcome', () {
    const ownerPw = '123456', memberPhone = '01000000009', memberPw = 'first1';

    Future<(StripServer, AppState)> sharedPhone(String name) async {
      final s = StripServer();
      final a = await device(s, '${name}_office');
      await a.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: ownerPw,
      );
      await a.saveMember(
        Member(
          id: 'm-x',
          name: 'أحمد محمد علي',
          phone: memberPhone,
          passwordHash: hashPassword(memberPw),
          role: Role.staff,
          job: 'محاسب',
        ),
      );
      await a.saveFile(
        OfficeFile(
          id: 'f-secret',
          code: 1,
          kind: FileKind.tax,
          clientIds: const [],
          title: 'ملف سري',
          confidential: true,
        ),
      );
      await a.repo.sync();
      final b = await device(s, '${name}_phone');
      expect(await b.loginAsync(kOwnerPhone, ownerPw), isNull);
      await settle();
      await b.repo.sync();
      expect(b.files.map((f) => f.id), contains('f-secret'));
      await b.logout();
      return (s, b);
    }

    test(
      'member already on the phone: login checks the server without a download',
      () async {
        final (s, b) = await sharedPhone('l1');
        final calls = s.calls..clear();
        final r = await b.checkLogin(memberPhone, memberPw);
        expect(r.$1, isNull);
        expect(calls, ['push']); // تحقق فقط، بلا pull
        b.startSessionFor(r.$2!);
        // الملف السري لا يظهر للعضو حتى قبل انتهاء المزامنة في الخلفية.
        expect(b.files.map((f) => f.id), isNot(contains('f-secret')));
        expect(b.takeWelcome(), 'مرحباً أحمد محمد، تم تسجيل الدخول بنجاح');
        expect(b.takeWelcome(), isNull);
        await settle();
        await b.repo.sync();
        expect(calls, contains('pull')); // المزامنة بعد الفتح
        expect(b.files.map((f) => f.id), isNot(contains('f-secret')));
        othersBlankOf(b);
      },
    );

    test(
      'wrong password and deactivated member are refused by the light check',
      () async {
        final (s, b) = await sharedPhone('l2');
        expect(
          await b.loginAsync(memberPhone, 'wrong1'),
          'كلمة المرور غير صحيحة',
        );
        // المالك يوقف العضو من هاتف آخر؛ هذا الهاتف لم يعرف بعد.
        final raw = jsonDecode(s.rows['members']!['m-x']![2] as String) as Map;
        raw['active'] = false;
        s.rows['members']!['m-x']![2] = jsonEncode(raw);
        expect(
          await b.loginAsync(memberPhone, memberPw),
          'كلمة المرور غير صحيحة',
        );
      },
    );

    test('new phone still downloads before opening', () async {
      final (s, _) = await sharedPhone('l3');
      final c = await device(s, 'l3_new');
      expect(await c.loginAsync(memberPhone, memberPw), isNull);
      expect(c.me!.id, 'm-x');
      expect(c.members.length, 2);
    });
  });
  group('1.42: switching accounts while an upload is still running', () {
    const ownerPw = '123456', memberPhone = '01000000009', memberPw = 'first1';
    final owner = hashPassword(ownerPw), member = hashPassword(memberPw);

    Future<SlowServer> office(String name) async {
      final s = SlowServer();
      final a = await device(s, '${name}_office');
      await a.createOwner(
        name: 'إسلام السايح',
        phone: kOwnerPhone,
        password: ownerPw,
      );
      await a.saveMember(
        Member(
          id: 'm-x',
          name: 'أحمد محمد علي',
          phone: memberPhone,
          passwordHash: member,
          role: Role.staff,
          job: 'محاسب',
        ),
      );
      await a.repo.sync();
      return s;
    }

    void noMixedRequests(SlowServer s) {
      for (final (a, phone, ph, res) in s.seen) {
        expect(res, isNot('auth'), reason: '$a $phone');
        if (phone == kOwnerPhone) expect(ph, isNot(member), reason: a);
        if (phone == memberPhone) expect(ph, isNot(owner), reason: a);
      }
    }

    test(
      'new records queued during the upload go with the new account',
      () async {
        final s = await office('w1');
        final dir = Directory.systemTemp.createTempSync('alsayeh_sync_w1_repo');
        final repo = SyncRepository(
          LocalRepository(rootOverride: dir),
          s,
          autoSync: false,
        );
        await repo.init();
        repo.setCredentials(memberPhone, member);
        await repo.sync();
        s.slowPhone = memberPhone;
        s.seen.clear();
        await repo.upsert(Col.log, {
          'id': 'l1',
          'userId': 'm-x',
          'action': 'خروج',
        });
        final run = repo.sync(); // رفع العضو جارٍ
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await repo.upsert(Col.log, {
          'id': 'l2',
          'userId': 'm1',
          'action': 'دخول',
        });
        repo.setCredentials(kOwnerPhone, owner); // المالك دخل
        final errs = <String?>{};
        final t = Timer.periodic(
          const Duration(milliseconds: 20),
          (_) => errs.add(repo.lastError),
        );
        repo.sync();
        await run;
        t.cancel();
        expect(errs, isNot(contains('auth')));
        expect(repo.syncAlert, isNull);
        noMixedRequests(s);
        expect(s.rows['log']!.keys, containsAll(['l1', 'l2'])); // لا شيء ضاع
      },
    );

    test('owner -> member -> owner on one phone: no sync alert, no wrong-password count', () async {
      final s = await office('w2');
      final b = await device(s, 'w2_phone');
      expect(await b.loginAsync(kOwnerPhone, ownerPw), isNull);
      await settle();
      await b.repo.sync();
      await b.logout();
      s.slowPhone = memberPhone;
      s.seen.clear();
      expect(await b.loginAsync(memberPhone, memberPw), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await b.logout();
      expect(await b.loginAsync(kOwnerPhone, ownerPw), isNull);
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(b.repo.syncAlert, isNull);
        await b.repo.sync();
      }
      expect(b.repo.syncAlert, isNull);
      noMixedRequests(s);
    });

    test(
      "a member's old password is never tried with the owner's number",
      () async {
        final s = await office('w3');
        final dir = Directory.systemTemp.createTempSync('alsayeh_sync_w3_repo');
        final repo = SyncRepository(
          LocalRepository(rootOverride: dir),
          s,
          autoSync: false,
        );
        await repo.init();
        repo.setCredentials(memberPhone, member);
        await repo.sync();
        // العضو غيّر كلمة مروره ولم يُرفع التغيير بعد (بلا إنترنت)، ثم دخل المالك.
        s.offline = true;
        final m = jsonDecode(
          s.rows['members']!['m-x']![2] as String,
        ) as Map<String, dynamic>;
        m['passwordHash'] = hashPassword('second2');
        await repo.upsert(Col.members, m);
        repo.setCredentials(memberPhone, hashPassword('second2'));
        await repo.sync();
        repo.setCredentials(kOwnerPhone, owner);
        s.offline = false;
        s.seen.clear();
        await repo.sync();
        expect(repo.syncAlert, isNull);
        noMixedRequests(s);
        // والتغيير وصل الخادم.
        final now = jsonDecode(s.rows['members']!['m-x']![2] as String) as Map;
        expect(now['passwordHash'], hashPassword('second2'));
      },
    );
  });
}

void othersBlankOf(AppState p) {
  for (final m in p.members) {
    if (m.id != p.me!.id) expect(m.passwordHash, isEmpty, reason: m.id);
  }
}
