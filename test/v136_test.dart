// 1.36: مراجعة ما قبل التسليم: البصمات، بداية جديدة للمكتب، التحميل الكامل، الساعة، الأحجام، النسخ الاحتياطي.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/demo_data.dart' show hashPassword;
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/sync_transport.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sync_test.dart' show FakeServer, device, settle;

/// الخادم الوهمي بسلوك 1.36: البصمة لصاحبها، رقم الدورة، وقت الخادم، و«بداية جديدة للمكتب».
class Server136 extends FakeServer {
  String epoch = '';
  int clockAhead = 0; // وقت الخادم أمام ساعة الجهاز
  bool stripHashes = true;
  int epochN = 0;

  String _caller(Map<String, dynamic> b) {
    for (final e in rows['members']!.entries) {
      if (e.value[1] == 1) continue;
      final d = jsonDecode(e.value[2]);
      if (d['phone'] == b['phone']) return e.key;
    }
    return '';
  }

  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    final action = body['action'];
    if (action == 'freshStart') {
      for (final c in Col.fresh) {
        rows[c]!.removeWhere((id, r) {
          if (r[2] == '') return true;
          return !Col.keepOnFresh(c, jsonDecode(r[2]) as Map<String, dynamic>);
        });
      }
      rows['settings']!['lastFileCode'] = [
        DateTime.now().millisecondsSinceEpoch,
        0,
        jsonEncode({'id': 'lastFileCode', 'value': 0}),
        ++stamp,
      ];
      epoch = 'E${++epochN}';
      return {'ok': true, 'epoch': epoch, 'now': DateTime.now().millisecondsSinceEpoch + clockAhead};
    }
    if (action == 'push' && epoch.isNotEmpty && body['epoch'] != epoch) {
      final keep = <dynamic>[];
      final denied = <Map<String, dynamic>>[];
      for (final o in body['ops'] as List) {
        if (Col.fresh.contains(o['c'])) {
          denied.add({'c': o['c'], 'id': o['id'], 'exists': rows[o['c']]![o['id']] != null, 'reason': 'stale'});
        } else {
          keep.add(o);
        }
      }
      final r = await super.call({...body, 'ops': keep});
      return {...r, 'denied': [...(r['denied'] as List), ...denied], 'epoch': epoch};
    }
    final r = await super.call(body);
    if (action == 'pull') {
      final me = _caller(body);
      final recs = [
        for (final x in r['recs'] as List)
          if (stripHashes && x['c'] == 'members' && x['id'] != me && x['data'] != '')
            {...x, 'data': jsonEncode({...jsonDecode(x['data']), 'passwordHash': ''})}
          else
            x,
      ];
      return {...r, 'recs': recs, 'epoch': epoch, 'now': DateTime.now().millisecondsSinceEpoch + clockAhead};
    }
    return {...r, 'now': DateTime.now().millisecondsSinceEpoch + clockAhead};
  }
}

Future<(AppState, AppState)> office(Server136 s, String tag) async {
  final a = await device(s, 'a$tag');
  await a.createOwner(name: 'المالك', phone: kOwnerPhone, password: '123456');
  await a.saveMember(Member(
    id: 'm2',
    name: 'عضو',
    phone: '01000000002',
    passwordHash: hashPassword('222222'),
    role: Role.manager,
    job: 'مدير المكتب',
  ));
  await a.repo.sync();
  final b = await device(s, 'b$tag');
  expect(await b.loginAsync('01000000002', '222222'), isNull);
  return (a, b);
}

void main() {
  test('1.36: بصمة كلمة المرور لا تبقى إلا على هاتف صاحبها، والتعديل بلا بصمة لا يمسحها', () async {
    final s = Server136()..stripHashes = false; // خادم قديم يرسل البصمات: الهاتف نفسه يمسحها
    final (a, b) = await office(s, 'h');
    await settle();
    expect(b.member(a.me!.id)!.passwordHash, isEmpty, reason: 'بصمة المالك لا تبقى على هاتف العضو');
    expect(b.me!.passwordHash, hashPassword('222222'), reason: 'العضو يحتفظ ببصمته');
    final onDisk = await b.repo.loadAll();
    final owner = onDisk[Col.members]!.firstWhere((m) => m['id'] == a.me!.id);
    expect(owner['passwordHash'], '', reason: 'ممسوحة من ملف الهاتف أيضاً');
    await b.repo.sync();
    final srv = jsonDecode(s.rows['members']![a.me!.id]![2]);
    expect(srv['passwordHash'], hashPassword('123456'), reason: 'المسح على الهاتف فقط ولا يُرفع للخادم');
  });

  test('1.36: بداية جديدة للمكتب تمسح العملاء والملفات من الخادم ومن الهاتف الآخر، وتبقي الأعضاء والمكتبة', () async {
    final s = Server136();
    final (a, b) = await office(s, 'f');
    final f = OfficeFile(id: 'f1', code: 7, kind: FileKind.tax, clientIds: const [], title: 'ملف تجربة');
    await a.saveClient(Client(id: 'c1', name: 'عميل تجربة'));
    await a.saveFile(f);
    await a.addLibraryItem(name: 'قانون', category: 'قوانين ولوائح', bytes: Uint8List.fromList([1, 2]), mime: 'pdf');
    await settle();
    await a.repo.sync();
    await b.repo.sync();
    await settle();
    expect(b.clients, isNotEmpty);
    expect(b.canFreshStart, isFalse, reason: 'المدير لا يرى الزر');
    expect(a.canFreshStart, isTrue);
    expect(a.freshStartImpact().map((x) => x.$1), containsAll(['العملاء', 'الملفات']));

    // هاتف ب يعدّل عميلاً قديماً وهو بلا إنترنت قبل المسح
    s.offline = true;
    await b.saveClient(Client(id: 'c1', name: 'تعديل قديم'));
    s.offline = false;

    final toasts = <String>[];
    AppState.onDone = toasts.add;
    expect(await a.freshStart(), isNull);
    expect(a.clients, isEmpty);
    expect(a.files, isEmpty);
    expect(a.attachments.where((x) => x.isLibrary), isNotEmpty, reason: 'المكتبة باقية');
    expect(a.members.length, 2);
    expect(a.nextFileCode, 1, reason: 'رقم الملف يرجع إلى 0001');
    expect((await a.listBackups()), isNotEmpty, reason: 'نسخة احتياطية قبل المسح');
    expect(s.rows['clients'], isEmpty);

    await b.repo.sync();
    await settle();
    expect(b.clients, isEmpty, reason: 'هاتف ب مسح بياناته القديمة');
    expect(b.files, isEmpty);
    expect(b.attachments.where((x) => x.isLibrary), isNotEmpty);
    expect(s.rows['clients'], isEmpty, reason: 'التعديل القديم من هاتف ب لم يرجع للخادم');
    expect(toasts.any((t) => t.contains('بداية جديدة للمكتب')), isTrue);

    // بعدها يعمل الهاتفان عادياً
    await b.saveClient(Client(id: 'c2', name: 'عميل حقيقي'));
    await b.repo.sync();
    await a.repo.sync();
    await settle();
    expect(a.clients.map((c) => c.id), ['c2']);
    AppState.onDone = null;
  });

  test('1.36: التحميل الكامل يمسح من الهاتف ما ليس على الخادم', () async {
    final s = Server136();
    final (a, b) = await office(s, 'r');
    await a.saveClient(Client(id: 'c1', name: 'عميل'));
    await a.repo.sync();
    await b.repo.sync();
    s.rows['clients']!.remove('c1'); // اختفى من الخادم بلا سجل حذف (مثل قسم سُحبت صلاحيته)
    await b.repo.authenticate('01000000002', hashPassword('222222'));
    await b.reload();
    expect(b.clients, isEmpty);
  });

  test('1.36: ساعة الهاتف تُصحَّح بوقت الخادم، والسجل الكبير لا يوقف الرفع', () async {
    final s = Server136()..clockAhead = 2 * 3600 * 1000;
    final (a, _) = await office(s, 'c');
    await a.repo.sync();
    final toasts = <String>[];
    AppState.onDone = toasts.add;
    await a.saveClient(Client(id: 'big', name: 'كبير', notes: 'ن' * (kMaxRecordChars + 10)));
    await a.saveClient(Client(id: 'c1', name: 'عادي'));
    await a.repo.sync();
    expect(s.rows['clients']!.containsKey('big'), isFalse);
    expect(s.rows['clients']!.containsKey('c1'), isTrue, reason: 'الباقي يُرفع');
    expect(toasts.any((t) => t.contains('أكبر من المسموح')), isTrue);
    final u = s.rows['clients']!['c1']![0] as int;
    expect(u, greaterThan(DateTime.now().millisecondsSinceEpoch + 3600 * 1000),
        reason: 'التوقيت بساعة الخادم لا الهاتف');
    AppState.onDone = null;
  });

  test('1.36: مرفق أكبر من 20 ميجا لا يُضاف ويظهر السبب', () async {
    final s = Server136();
    final (a, _) = await office(s, 's');
    final toasts = <String>[];
    AppState.onDone = toasts.add;
    final f = OfficeFile(id: 'f1', code: 1, kind: FileKind.tax, clientIds: const [], title: 'ملف');
    await a.saveFile(f);
    final r = await a.addAttachment(f: f, name: 'كبير.pdf', bytes: Uint8List(kMaxAttachmentBytes + 1), mime: 'pdf');
    expect(r, isNull);
    expect(a.attachments, isEmpty);
    expect(toasts.last, contains('20 ميجا'));
    AppState.onDone = null;
  });

  test('1.36: مرفق فشل رفعه لا يوقف رفع ما بعده', () async {
    final s = _FailFirstUpload();
    final (a, _) = await office(s, 'u');
    final f = OfficeFile(id: 'f1', code: 1, kind: FileKind.tax, clientIds: const [], title: 'ملف');
    await a.saveFile(f);
    await a.addAttachment(f: f, name: 'أول.pdf', bytes: Uint8List.fromList([1]), mime: 'pdf', background: false);
    await a.addAttachment(f: f, name: 'ثاني.pdf', bytes: Uint8List.fromList([2]), mime: 'pdf', background: false);
    await settle();
    expect(s.failed, isTrue, reason: 'رفع الأول فشل مرة');
    expect(s.files.values.any((b) => b.length == 1 && b[0] == 2), isTrue, reason: 'الثاني رُفع');
    await a.repo.sync();
    expect(s.files.values.any((b) => b.length == 1 && b[0] == 1), isTrue, reason: 'الأول يُعاد ويُرفع');
  });

  test('1.36: النسخ الاحتياطي في مجلد التطبيق الدائم، والاسترجاع لا يرجع الأعضاء وينبه بالأثر', () async {
    final s = Server136();
    final (a, _) = await office(s, 'b');
    await a.saveClient(Client(id: 'c1', name: 'قبل النسخة'));
    final bk = await a.backupNow();
    expect(bk.path.startsWith(a.repo.dataRoot.path), isTrue);
    expect(bk.parent.path, '${a.repo.dataRoot.path}${Platform.pathSeparator}backups');
    await a.saveClient(Client(id: 'c2', name: 'بعد النسخة'));
    await a.saveMember(Member(id: 'm3', name: 'جديد', phone: '01000000003', passwordHash: hashPassword('333333'), role: Role.staff, job: 'محاسب'));
    final imp = await a.backupImpact(bk);
    expect(imp!.removed, greaterThanOrEqualTo(1), reason: 'عميل بعد النسخة يُحذف');
    expect(await a.restoreBackup(bk), isNull);
    expect(a.clients.map((c) => c.id), ['c1']);
    expect(a.member('m3'), isNotNull, reason: 'العضو الجديد لا يُحذف بالاسترجاع');
  });

  test('1.36: مهام الملف المحذوف تبقى مربوطة به في السلة، وترجع معه', () async {
    final s = Server136();
    final (a, _) = await office(s, 't');
    final f = OfficeFile(id: 'f1', code: 1, kind: FileKind.tax, clientIds: const [], title: 'ملف', confidential: true);
    await a.saveFile(f);
    a.tasks.add(TaskItem(id: 't1', fileId: 'f1', title: 'مهمة', assigneeId: 'm2', assignedById: a.me!.id, due: DateTime.now()));
    await a.repo.upsert(Col.tasks, a.tasks.last.toMap());
    await a.deleteOfficeFile(f);
    expect(a.tasks.single.fileId, isNull);
    expect(a.tasks.single.trashedFileId, 'f1');
    await a.restoreTrash(a.trash.single);
    expect(a.tasks.single.fileId, 'f1');
    expect(a.tasks.single.trashedFileId, isNull);
  });
}

class _FailFirstUpload extends Server136 {
  bool failed = false;
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (body['action'] == 'upload' && !failed && body['name'].toString().startsWith('أول')) {
      failed = true;
      throw SyncException('server', 'Exception: Drive busy');
    }
    return super.call(body);
  }
}
