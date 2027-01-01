// 1.58: المزامنة الأسرع وعرض حالتها.
import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/demo_data.dart' show hashPassword;
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/sync_repository.dart';
import 'package:alsayeh_office/data/sync_transport.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'sync_test.dart' show FakeServer, device, settle;

/// الخادم 14: ختم التغيير وping.
class Server158 extends FakeServer {
  final List<String> calls = [];
  SyncException? fail;
  final Set<String> removed = {};
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    calls.add('${body['action']}');
    if (fail != null) throw fail!;
    // مثل الخادم: المحذوف يُعرف بما كان يدخل به.
    if (removed.contains('${body['phone']}|${body['ph']}')) throw SyncException('gone');
    if (body['action'] == 'push') {
      for (final o in body['ops'] as List) {
        final old = rows['members']![o['id']];
        if (o['c'] != 'members' || old == null || !'${o['data']}'.contains('"deleted":true')) continue;
        final m = jsonDecode(old[2]) as Map;
        if ('${m['phone']}'.isNotEmpty) removed.add('${m['phone']}|${m['passwordHash']}');
      }
    }
    if (body['action'] == 'ping') {
      await super.call({...body, 'action': 'pull', 'since': 1 << 50});
      return {'ok': true, 'chg': stamp};
    }
    final prev = stamp;
    if (body['action'] == 'push' && (body['ops'] as List).isEmpty) {
      return {...await super.call({...body, 'action': 'pull', 'since': 1 << 50}), 'denied': [], 'prev': prev, 'chg': prev, 's': prev};
    }
    final r = await super.call(body);
    return body['action'] == 'push' ? {...r, 'prev': prev, 'chg': stamp, 's': stamp} : {...r, 'chg': stamp};
  }
}

SyncRepository repoOf(AppState s) => s.repo as SyncRepository;

Future<(AppState, AppState)> pair(FakeServer s, String tag) async {
  final a = await device(s, 'a158$tag');
  await a.createOwner(name: 'المالك', phone: kOwnerPhone, password: '123456');
  await a.repo.sync();
  final b = await device(s, 'b158$tag');
  expect(await b.loginAsync(kOwnerPhone, '123456'), isNull);
  for (var i = 0; i < 3; i++) {
    await a.repo.sync();
    await b.repo.sync();
    await settle();
  }
  return (a, b);
}

void main() {
  test('1.58: السؤال الخفيف لا يسحب إلا عند وجود جديد', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'ping');
    s.calls.clear();
    await repoOf(b).tick();
    expect(s.calls, ['ping']);
    await a.saveClient(Client(id: 'c1', name: 'عميل من الكمبيوتر'));
    await a.repo.sync();
    s.calls.clear();
    await repoOf(b).tick();
    await settle();
    expect(s.calls, containsAllInOrder(['ping', 'pull']));
    expect(b.clients.any((c) => c.id == 'c1'), isTrue);
    s.calls.clear();
    await repoOf(b).tick();
    expect(s.calls, ['ping']);
  });

  test('1.58: الرفع بلا جديد من غيره لا يتبعه سحب، ومع جديد يُسحب فلا يفوت شيء', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'push');
    s.calls.clear();
    await a.saveClient(Client(id: 'c2', name: 'أ'));
    await a.repo.sync();
    expect(s.calls, isNot(contains('pull')));
    await b.saveClient(Client(id: 'c3', name: 'ب'));
    await b.repo.sync();
    await settle();
    expect(b.clients.any((c) => c.id == 'c2'), isTrue);
    await repoOf(a).tick();
    await settle();
    expect(a.clients.any((c) => c.id == 'c3'), isTrue);
    // سطر سجل النظام يُحفظ بعد الحفظ نفسه وقد يلحق بالطابور متأخراً: يُرفع وحده بلا ضغط.
    for (var i = 0; i < 40 && repoOf(a).pending + repoOf(b).pending > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    expect(repoOf(a).pending, 0);
    expect(repoOf(b).pending, 0);
  });

  test('1.58: مع خادم أقدم بلا ping تبقى المزامنة كل 45 ثانية وتصل البيانات', () async {
    final s = FakeServer();
    final (a, b) = await pair(s, 'old');
    await a.saveClient(Client(id: 'c4', name: 'قديم'));
    await a.repo.sync();
    await repoOf(b).tick();
    await settle();
    expect(b.clients.any((c) => c.id == 'c4'), isTrue);
    expect(repoOf(b).nextTick, SyncRepository.legacyEvery);
  });

  test('1.58: سبب التعذر يظهر، والتباطؤ عند تعثر الخادم لا عند انقطاع الإنترنت', () async {
    final s = Server158();
    final (a, _) = await pair(s, 'err');
    final r = repoOf(a);
    expect(r.nextTick, SyncRepository.pingEvery);
    await a.saveClient(Client(id: 'c5', name: 'ينتظر'));
    s.fail = SyncException('offline', 'timeout');
    await r.sync();
    expect(r.syncSummary, contains('الخادم تأخر في الرد'));
    expect(r.syncSummary, isNot(contains('لا يوجد اتصال')));
    expect(r.syncSummary, contains('في الانتظار'));
    s.fail = SyncException('server', 'HTTP 500');
    await r.sync();
    expect(r.syncSummary, contains('خطأ في الخادم'));
    expect(r.nextTick, greaterThan(SyncRepository.pingEvery));
    s.fail = SyncException('offline', 'SocketException');
    await r.sync();
    expect(r.syncSummary, contains('لا يوجد اتصال بالإنترنت'));
    expect(r.nextTick, SyncRepository.pingEvery);
    s.fail = null;
    await r.tick();
    expect(r.pending, 0);
    expect(r.syncSummary, isNot(contains('·')));
  });

  test('1.58: كلمة مرور مرفوضة لا تتكرر محاولتها بسرعة', () async {
    final s = Server158();
    final (a, _) = await pair(s, 'auth');
    s.fail = SyncException('auth');
    await repoOf(a).sync();
    expect(repoOf(a).nextTick, const Duration(seconds: 60));
  });

  test('1.58: يزامن وحده: حفظ ثم وصول للجهاز الآخر، والخلفية لا تسأل، والرجوع يسأل فوراً', () async {
    final s = Server158();
    s.rows['members']!['m1'] = [1, 0, jsonEncode({'id': 'm1', 'role': 'owner', 'phone': '1', 'passwordHash': 'h'}), 5];
    Future<SyncRepository> mk(String n) async {
      final r = SyncRepository(LocalRepository(rootOverride: Directory.systemTemp.createTempSync('a158$n')), s);
      await r.init();
      r.setCredentials('1', 'h');
      await r.sync();
      return r;
    }

    final a = await mk('x'), b = await mk('y');
    Future<bool> has(String id) async => ((await b.loadAll())[Col.clients] ?? const []).any((x) => x['id'] == id);
    await a.upsert(Col.clients, {'id': 'q1', 'name': 'س'});
    final sw = Stopwatch()..start();
    while (!await has('q1') && sw.elapsed < const Duration(seconds: 12)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(await has('q1'), isTrue);
    expect(sw.elapsed, lessThan(const Duration(seconds: 8)));
    b.setForeground(false);
    await a.upsert(Col.clients, {'id': 'q2', 'name': 'ص'});
    await Future<void>.delayed(const Duration(seconds: 7));
    expect(await has('q2'), isFalse);
    b.setForeground(true);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(await has('q2'), isTrue);
    a.dispose();
    b.dispose();
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('1.58: حذف عضو يصل للجهاز الآخر: يختفي ويبقى اسمه على مهمته، ويخرج من جهازه ولا يدخل بعدها', () async {
    final s = Server158();
    final (a, b) = await pair(s, 'del');
    await a.saveMember(Member(id: 'w1', name: 'عضو للحذف', phone: '01000000077', passwordHash: hashPassword('654321'), role: Role.staff, job: 'محاسب'));
    await settle();
    await a.repo.sync();
    final c = await device(s, 'c158del');
    expect(await c.loginAsync('01000000077', '654321'), isNull);
    await settle();
    await c.repo.sync();
    await settle();
    await a.assignTask(TaskItem(id: 't158', title: 'مهمة للتجربة', assigneeId: 'w1', assignedById: a.me!.id, due: DateTime.now().add(const Duration(days: 3))));
    await settle();
    expect(await a.deleteMember(a.member('w1')!), isTrue);
    await settle();
    await a.repo.sync();
    await b.repo.sync();
    await settle();
    expect(b.member('w1')!.deleted, isTrue);
    expect(b.member('w1')!.name, 'عضو للحذف');
    expect(b.officeMembers.any((m) => m.id == 'w1'), isFalse);
    expect(b.tasks.where((t) => t.assigneeId == 'w1').length, 1);
    await c.repo.sync();
    await settle();
    await settle();
    expect(c.me, isNull);
    expect(c.login('01000000077', '654321'), isNotNull);
    expect(await c.loginAsync('01000000077', '654321'), isNotNull);
    expect(c.me, isNull);
    // نفس الرقم لعضو جديد، ودخول المالك على نفس الجهاز يعمل.
    await a.saveMember(Member(id: 'w2', name: 'جديد', phone: '01000000077', passwordHash: hashPassword('111111'), role: Role.staff, job: 'محاسب'));
    await settle();
    await a.repo.sync();
    expect(await c.loginAsync('01000000077', '111111'), isNull);
    expect(c.me!.id, 'w2');
    expect(c.member('w1')!.deleted, isTrue);
  });

  testWidgets('1.58: بطاقة «الخادم» تتحدث وحدها بعد المزامنة', (t) async {
    t.view.physicalSize = const Size(390 * 2, 2600 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Server158();
    late AppState a;
    await t.runAsync(() async {
      a = (await pair(s, 'ui')).$1;
      await a.saveClient(Client(id: 'u1', name: 'واجهة'));
      await settle(); // سطر سجل النظام يُحفظ بعد العميل بلا انتظار
      await settle();
    });
    await t.pumpWidget(ChangeNotifierProvider.value(
      value: a,
      child: MaterialApp(theme: buildTheme(AppPalette.all.first), home: const Directionality(textDirection: TextDirection.rtl, child: SettingsScreen())),
    ));
    await t.pump();
    final waiting = find.textContaining('في الانتظار');
    await t.scrollUntilVisible(find.text('مزامنة الآن'), 300, scrollable: find.byType(Scrollable).first);
    expect(waiting, findsOneWidget);
    // مزامنة في الخلفية، بلا ضغط ولا فتح الشاشة من جديد.
    await t.runAsync(() => a.repo.sync());
    await t.pump();
    expect(waiting, findsNothing);
    expect(find.textContaining('آخر مزامنة'), findsOneWidget);
    expect(find.text('مزامنة الآن'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });
}
