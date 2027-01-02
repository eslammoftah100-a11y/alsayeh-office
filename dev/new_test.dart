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
SyncException fail(String e) => SyncException.fromServer(e);

void main() {
  test('n1', () async {
    final n = await Net.open();
    final d = await dev(n, 'up');
    expect(d.me?.id, 'x', reason: 'الدخول يبقى بعد التحديث');
    expect(d.showWhatsNew, isTrue);
    final old = jsonDecode(File('/tmp/up/up.data').readAsStringSync()) as Map, now = await d.repo.loadAll();
    final lost = [for (final e in old.entries) for (final x in e.value as List) if (!(now[e.key] ?? const []).any((y) => jsonEncode(y) == jsonEncode(x))) '${e.key}/${x['id']}'];
    expect(lost, isEmpty);
    await sync(d);
    expect(d.repo.syncAlert, isNull);
    expect(await has(n, 'pending'), isTrue);
    await d.loadDevices();
    expect(d.devicesOf('x')!.length, 2);
    print('الأجهزة: ${d.devicesOf('x')!.map((x) => '${x.name}/${x.type}/${x.me}').toList()}');
    expect(await d.changePassword(pw1, pw2), isNull);
    expect(await d.otherDevices(), 1);
    await keep(d, 'up');
    final o = await dev(n, 'owner');
    expect(o.me?.role, Role.owner);
    await sync(o);
    await o.loadDevices();
    expect(o.devicesOf('x')!.length, 2);
    await keep(o, 'owner');
  });
  test('n2', () async {
    final n = await Net.open();
    final d = await dev(n, 'up');
    await sync(d);
    expect(await d.changePassword(pw2, pw3), isNull);
    expect(await d.otherDevices(), 1);
    expect(await d.signOutOtherDevices(), isTrue);
    expect(d.devicesOf('x')!.single.me, isTrue);
    await keep(d, 'up');
  });
  test('n3', () async {
    final n = await Net.open();
    final d = await dev(n, 'up');
    await add(d, 'last');
    await sync(d);
    expect(d.me?.id, 'x');
    expect(d.repo.syncAlert, isNull);
    expect(d.me!.passwordHash, hashPassword(pw4), reason: 'تغيير من جهاز قديم لا يوقف الجهاز الجديد');
    expect(await has(n, 'last'), isTrue);
    await d.loadDevices();
    expect(d.devicesOf('x')!.length, 2);
  });
}
