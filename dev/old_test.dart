import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/data/repository.dart';
import 'package:alsayeh_office/data/sync_repository.dart';
import 'package:alsayeh_office/data/sync_transport.dart';
import 'package:alsayeh_office/data/demo_data.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Net implements SyncTransport {
  Net(this.s) {
    s.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter()).listen((l) => _w.removeAt(0).complete(jsonDecode(l)));
  }
  final Socket s;
  final _w = <Completer<dynamic>>[];
  bool offline = false;
  static Future<Net> open() async => Net(await Socket.connect('127.0.0.1', 7164));
  Future<dynamic> send(Map<String, dynamic> q) {
    final c = Completer<dynamic>();
    _w.add(c);
    s.write('${jsonEncode(q)}\n');
    return c.future;
  }
  @override
  Future<Map<String, dynamic>> call(Map<String, dynamic> body, {bool login = false}) async {
    if (offline) throw SyncException('offline');
    final j = Map<String, dynamic>.from(await send(body) as Map);
    if (j['ok'] != true) throw fail('${j['error'] ?? ''}');
    return j;
  }
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 250));
Future<void> sync(AppState a) async { await a.repo.sync(); await settle(); await a.repo.sync(); await settle(); }
const pw1 = 'awwal111x', pw2 = 'thani222x', pw3 = 'thaleth333x', pw4 = 'rabie444x', phone = '01000000009', ownerPw = 'maktab7349';

Future<AppState> dev(Net n, String tag) async {
  final pf = File('/tmp/up/$tag.json');
  final raw = pf.existsSync() ? jsonDecode(pf.readAsStringSync()) as Map : {'firstOpenDone': true, 'biometricAsked': true};
  SharedPreferences.setMockInitialValues({for (final e in raw.entries) '${e.key}': e.value is List ? List<String>.from(e.value as List) : e.value as Object});
  final st = AppState(repository: SyncRepository(LocalRepository(rootOverride: Directory('/tmp/up/$tag')..createSync(recursive: true)), n, autoSync: false), demoMode: false);
  await st.init();
  return st;
}
Future<void> keep(AppState s, String tag) async {
  await settle();
  await s.repo.drain();
  final p = await SharedPreferences.getInstance();
  File('/tmp/up/$tag.json').writeAsStringSync(jsonEncode({for (final k in p.getKeys()) k: p.get(k)}));
}
Future<bool> has(Net n, String id) async => (await n.send({'ctl': 'rows', 'c': 'clients'}) as List).any((r) => r[0] == id);
Future<void> add(AppState s, String id) => s.saveClient(Client(id: id, name: 'عميل $id', phone: '01000000000'));
SyncException fail(String e) => SyncException(e == 'busy' ? 'busy' : e.contains('locked') ? 'locked' : e == 'gone' ? 'gone' : e.contains('auth') ? 'auth' : 'server', e);

void main() {
  test('o1', () async {
    final n = await Net.open();
    final o = await dev(n, 'owner');
    await o.createOwner(name: 'إسلام', phone: kOwnerPhone, password: ownerPw);
    await sync(o);
    await o.saveMember(Member(id: 'x', name: 'أحمد', phone: phone, passwordHash: hashPassword(pw1), role: Role.staff, job: 'محاسب', perms: ['clients.view', 'clients.add', 'clients.edit']));
    for (var i = 0; i < 30; i++) { await add(o, 'c$i'); }
    await sync(o);
    await keep(o, 'owner');
    for (final t in ['up', 'stay']) {
      final d = await dev(n, t);
      expect(await d.loginAsync(phone, pw1), isNull);
      await d.setBiometric(true);
      await sync(d);
      if (t == 'up') {
        n.offline = true;
        await add(d, 'pending');
        await sync(d);
        n.offline = false;
      }
      await keep(d, t);
      File('/tmp/up/$t.data').writeAsStringSync(jsonEncode(await d.repo.loadAll()));
    }
  });
  test('o2', () async {
    final n = await Net.open();
    final d = await dev(n, 'stay');
    expect(d.me?.id, 'x');
    await add(d, 's1');
    await sync(d);
    expect(d.repo.syncAlert, isNull, reason: 'لا: جهاز لم يُحدَّث يكمل');
    expect(await has(n, 's1'), isTrue);
    expect(d.me!.passwordHash, hashPassword(pw2));
    await d.logout();
    expect(await d.loginAsync(phone, pw2), isNull);
    await sync(d);
    await keep(d, 'stay');
  });
  test('o3', () async {
    final n = await Net.open();
    final d = await dev(n, 'stay');
    await add(d, 's2');
    await sync(d);
    print('نعم على جهاز لم يُحدَّث: me=${d.me?.id} alert=${d.repo.syncAlert}');
    expect(d.repo.syncAlert, isNotNull);
    expect(await has(n, 's2'), isFalse);
    await d.logout();
    expect(await d.loginAsync(phone, pw3), isNull);
    await sync(d);
    expect(d.repo.syncAlert, isNull);
    expect(await has(n, 's2'), isTrue, reason: 'ما لم يُرفع يُرفع بعد الدخول بالجديدة');
    // وجهاز قديم يغيّر كلمته بنفسه.
    expect(await d.changePassword(pw3, pw4), isNull);
    await sync(d);
    expect(d.repo.syncAlert, isNull);
    await keep(d, 'stay');
  });
}
