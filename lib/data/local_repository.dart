import '../core/platform.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../logic/merge.dart';
import 'repository.dart';
import 'sync_transport.dart';

/// تنفيذ محلي: ملف JSON واحد في مجلد التطبيق، والمرفقات في مجلد attachments.
class LocalRepository implements OfficeRepository {
  @override
  int nowMs() => DateTime.now().millisecondsSinceEpoch;

  LocalRepository({this.rootOverride});
  final Directory? rootOverride;
  late Directory root;
  late File _db;
  Map<String, List<Map<String, dynamic>>> _data = {};

  @override
  String get storageLabel => 'على هذا الجهاز';

  @override
  bool get isRemote => false;

  @override
  Future<void> init() async {
    root =
        rootOverride ??
        Directory(
          // الكمبيوتر: داخل AppData لا «المستندات»، حتى لا تنسخها خدمات المزامنة السحابية.
          p.join((isDesktop ? await getApplicationSupportDirectory() : await getApplicationDocumentsDirectory()).path, 'alsayeh'),
        );
    await root.create(recursive: true);
    await Directory(p.join(root.path, 'attachments')).create(recursive: true);
    _db = File(p.join(root.path, 'data.json'));
    if (await _db.exists()) {
      try {
        final raw =
            jsonDecode(await _db.readAsString()) as Map<String, dynamic>;
        _data = raw.map(
          (k, v) => MapEntry(
            k,
            (v as List).map((e) => Map<String, dynamic>.from(e)).toList(),
          ),
        );
      } catch (_) {
        _data = {};
      }
    }
  }

  /// الكتابة على القرص بالتتابع: لو جاء حفظان معاً لا يتصادمان على الملف المؤقت
  /// (كان الحفظ المتزامن يفشل أحياناً بخطأ «الملف غير موجود»).
  Future<void> _queue = Future.value();

  /// 1.59: كتابة واحدة تكفي لكل ما عُدّل قبل أن تبدأ، فلا يُكتب الملف كله مرة لكل سجل.
  Future<void>? _waiting;
  Future<void> _flush() {
    final w = _waiting;
    if (w != null) return w;
    final next = _waiting = _queue.then((_) async {
      _waiting = null;
      final tmp = File('${_db.path}.tmp');
      await tmp.writeAsString(jsonEncode(_data));
      await tmp.rename(_db.path);
    });
    _queue = next.catchError((_) {});
    return next;
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadAll() async => {
    for (final c in Col.all) c: List.of(_data[c] ?? []),
  };

  @override
  Future<void> upsert(String collection, Map<String, dynamic> item) async {
    final list = _data.putIfAbsent(collection, () => []);
    final i = list.indexWhere((e) => e['id'] == item['id']);
    if (i >= 0) {
      list[i] = item;
    } else {
      list.add(item);
    }
    await _flush();
  }

  @override
  Future<void> upsertMany(
    String collection,
    List<Map<String, dynamic>> items,
  ) async {
    final list = _data.putIfAbsent(collection, () => []);
    final ix = {for (final (i, e) in list.indexed) '${e['id']}': i};
    for (final item in items) {
      final i = ix['${item['id']}'];
      if (i != null) {
        list[i] = item;
      } else {
        ix['${item['id']}'] = list.length;
        list.add(item);
      }
    }
    await _flush();
  }

  Map<String, dynamic>? peek(String collection, String id) =>
      _data[collection]?.where((e) => '${e['id']}' == id).firstOrNull;

  /// 1.59: كل ما وصل من الخادم بكتابة واحدة على الجهاز (أول دخول على جهاز جديد كان يكتب الملف كله مع كل سجل).
  Future<void> applyBatch(
    Map<String, List<Map<String, dynamic>>> ups,
    Map<String, Set<String>> removes,
  ) async {
    removes.forEach((c, ids) {
      if (ids.isNotEmpty) _data[c]?.removeWhere((e) => ids.contains('${e['id']}'));
    });
    ups.forEach((c, items) {
      final list = _data.putIfAbsent(c, () => []);
      final ix = {for (final (i, e) in list.indexed) '${e['id']}': i};
      for (final item in items) {
        final i = ix['${item['id']}'];
        if (i != null) {
          list[i] = item;
        } else {
          ix['${item['id']}'] = list.length;
          list.add(item);
        }
      }
    });
    await _flush();
  }

  @override
  Future<void> upsertLocal(String collection, Map<String, dynamic> item) =>
      upsert(collection, item);

  @override
  Directory get dataRoot => root;

  @override
  Future<void> wipeFreshLocal() async {
    for (final c in Col.fresh) {
      final list = _data[c] ?? const <Map<String, dynamic>>[];
      final keep = <Map<String, dynamic>>[];
      for (final x in list) {
        if (Col.keepOnFresh(c, x)) {
          keep.add(x);
        } else if (c == Col.attachments) {
          final path = '${x['localPath'] ?? ''}';
          if (path.isNotEmpty && p.isWithin(root.path, path)) {
            try {
              final f = File(path);
              if (f.existsSync()) f.deleteSync();
            } catch (_) {}
          }
        }
      }
      _data[c] = keep;
    }
    _data[Col.settings]?.removeWhere((x) => x['id'] == 'lastFileCode');
    await _flush();
  }

  @override
  void Function(String collection, String id)? onOversize;
  @override
  void Function(String name)? onUploadFailed;
  @override
  void Function()? onFreshStart;

  @override
  Future<void> removeLocal(String collection, Iterable<String> ids) async {
    final gone = ids.map((e) => '$e').toSet();
    if (gone.isEmpty) return;
    _data[collection]?.removeWhere((e) => gone.contains('${e['id']}'));
    await _flush();
  }

  @override
  Future<void> remove(String collection, String id) async {
    _data[collection]?.removeWhere((e) => e['id'] == id);
    await _flush();
  }

  @override
  Future<void> replaceAll(Map<String, List<Map<String, dynamic>>> data) async {
    _data = data.map((k, v) => MapEntry(k, List.of(v)));
    await _flush();
  }

  @override
  Future<String> storeFile(
    String name,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
    bool wait = true,
  }) async {
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final path = p.join(
      root.path,
      'attachments',
      '${DateTime.now().millisecondsSinceEpoch}_$safe',
    );
    final f = File(path).openWrite();
    const chunk = 256 * 1024;
    for (var i = 0; i < bytes.length; i += chunk) {
      f.add(bytes.sublist(i, (i + chunk).clamp(0, bytes.length)));
      onProgress?.call(((i + chunk) / bytes.length).clamp(0, 1).toDouble());
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    await f.close();
    onProgress?.call(1);
    return path;
  }

  @override
  void Function()? onRemoteChange;
  @override
  void Function(String path, String remoteId)? onUploaded;
  @override
  void Function(int count)? onDenied;
  @override
  void Function()? onGone;
  @override
  void Function(String phone, String reason)? onSignedOut;
  @override
  ({String name, String type}) device = (name: '', type: '');
  @override
  void endSession() {}
  @override
  bool passwordPending(String phone) => false;
  @override
  Future<void> signOutOthers(String id) async {}
  @override
  bool get signOutPending => false;
  @override
  Future<void> upsertMember(Map<String, dynamic> item, {bool mail = false, bool password = false}) => upsert(Col.members, item);
  @override
  String? remoteIdOf(String path) => null;
  @override
  Future<String?> ensureLocal(
    String path,
    String remoteId,
    String name,
  ) async => File(path).existsSync() ? path : null;
  @override
  Future<bool?> probeEmpty() async => true;
  @override
  Future<String?> authenticate(String phone, String passwordHash) async =>
      'offline';
  @override
  Future<String?> verify(String phone, String passwordHash) async => 'offline';
  @override
  void setCredentials(String? phone, String? passwordHash) {}
  @override
  Future<void> sync() async {}

  @override
  Future<void> drain() => _queue;
  @override
  String get syncSummary => 'البيانات على هذا الجهاز فقط';

  @override
  bool get syncing => false;
  @override
  void Function()? onSyncStatus;
  @override
  Future<bool> refresh() async => true;
  @override
  List<EditClash> get clashes => const [];
  @override
  Future<void> settleClash(EditClash x, Set<int> useMine) async {}
  @override
  int get serverVersion => 0;
  @override
  bool? get hasEmergency => null;
  @override
  Future<Map<String, dynamic>> publicCall(Map<String, dynamic> body) async =>
      throw SyncException('offline', 'no server');
  @override
  void setForeground(bool on) {}
  @override
  void noteActivity() {}

  @override
  String? get syncAlert => null;

  @override
  Future<void> deleteFile(String path, {String? remoteId}) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<Map<String, dynamic>> serverCall(Map<String, dynamic> body) async =>
      throw SyncException('offline', 'no server');
}
