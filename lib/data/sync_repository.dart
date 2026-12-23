import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'local_repository.dart';
import 'repository.dart';
import 'sync_transport.dart';

/// مزامنة محلية أولاً مع شيت ودرايف المكتب عبر وسيط Apps Script.
/// - كل كتابة تُحفظ على الجهاز فوراً، وتدخل طابور إرسال يُرفع عند توفر الإنترنت.
/// - تعارض تعديلين على السجل نفسه: الأحدث (updated_at) يفوز.
/// - الجلب يتم بحسب synced_at الذي يضعه الخادم، فلا تتأثر الأجهزة بفرق ساعاتها.
class SyncRepository implements OfficeRepository {
  SyncRepository(
    this.local,
    this.transport, {
    this.autoSync = true,
    int Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().millisecondsSinceEpoch);
  final LocalRepository local;
  final SyncTransport transport;
  final bool autoSync;
  final int Function() _now;

  @override
  void Function()? onRemoteChange;
  @override
  void Function(String path, String remoteId)? onUploaded;

  late File _metaFile;
  int _since = 0;

  /// الملفات السرية التي يرسلها الخادم لهذا العضو (1.19). إضافة ملف جديد للقائمة = سحب كامل
  /// ليصل كل ما يتبعه (نماذجه ومرفقاته ومهامه) الذي لم يتغير منذ آخر سحب.
  Set<String> _vis = {};
  bool _needFull = false;
  final Map<String, Map<String, int>> _stamps =
      {}; // مجموعة ← معرّف ← updated_at
  final Map<String, Map<String, dynamic>> _outbox = {}; // 'c|id' ← عملية
  final List<Map<String, dynamic>> _uploads =
      []; // ملفات تنتظر الرفع: path, name, mime
  final Map<String, String> _fileIds = {}; // مسار محلي ← معرّف درايف
  String? _phone;
  String? _ph;

  /// بصمة كلمة المرور التي يعرفها الخادم قبل تغييرها من هذا الجهاز: يُرفع سجل العضو بها مرة،
  /// وإلا رفض الخادم الرفع (لا يعرف الجديدة بعد) فتتوقف المزامنة في صمت.
  String? _prevPh;
  bool _again = false;
  Timer? _timer;
  Timer? _debounce;
  DateTime? lastSyncAt;
  String? lastError;
  Future<void> _metaQueue = Future.value();

  @override
  String get storageLabel => 'حساب المكتب على جوجل (مع نسخة على الجهاز)';
  @override
  bool get isRemote => true;

  int get pending => _outbox.length + _uploads.length;

  @override
  String get syncSummary {
    if (lastError == 'auth')
      return 'تعذّر التحقق من الحساب، سجّل الدخول من جديد';
    if (lastError == 'locked')
      return 'الحساب مقفل مؤقتاً بعد محاولات خاطئة، حاول بعد 15 دقيقة';
    final t = lastSyncAt == null
        ? 'لم تتم مزامنة بعد'
        : 'آخر مزامنة ${_hm(lastSyncAt!)}';
    final off = lastError == 'offline' ? ' · لا يوجد اتصال' : '';
    final pend = pending > 0 ? ' · $pending في الانتظار' : '';
    return '$t$off$pend';
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Future<void> init() async {
    await local.init();
    _metaFile = File(p.join(local.root.path, 'sync.json'));
    if (await _metaFile.exists()) {
      try {
        final m =
            jsonDecode(await _metaFile.readAsString()) as Map<String, dynamic>;
        _since = (m['since'] as num?)?.toInt() ?? 0;
        (m['stamps'] as Map? ?? {}).forEach(
          (c, v) => _stamps[c] = (v as Map).map(
            (k, x) => MapEntry('$k', (x as num).toInt()),
          ),
        );
        (m['outbox'] as Map? ?? {}).forEach(
          (k, v) => _outbox['$k'] = Map<String, dynamic>.from(v as Map),
        );
        for (final u in (m['uploads'] as List? ?? [])) {
          _uploads.add(Map<String, dynamic>.from(u as Map));
        }
        (m['fileIds'] as Map? ?? {}).forEach((k, v) => _fileIds['$k'] = '$v');
        _prevPh = m['prevPh'] as String?;
        _vis = {for (final x in (m['vis'] as List? ?? [])) '$x'};
        _needFull = m['needFull'] == true;
      } catch (_) {}
    }
    if (autoSync)
      _timer = Timer.periodic(const Duration(seconds: 45), (_) => sync());
  }

  Future<void> _saveMeta() {
    final data = jsonEncode({
      'since': _since,
      'stamps': _stamps,
      'outbox': _outbox,
      'uploads': _uploads,
      'fileIds': _fileIds,
      if (_prevPh != null) 'prevPh': _prevPh,
      'vis': _vis.toList(),
      if (_needFull) 'needFull': true,
    });
    final next = _metaQueue.then((_) async {
      final tmp = File('${_metaFile.path}.tmp');
      await tmp.writeAsString(data);
      await tmp.rename(_metaFile.path);
    });
    _metaQueue = next.catchError((_) {});
    return next;
  }

  void _enqueue(String c, String id, Map<String, dynamic>? item, bool deleted) {
    final u = _now();
    (_stamps[c] ??= {})[id] = u;
    _outbox['$c|$id'] = {
      'c': c,
      'id': id,
      'u': u,
      'd': deleted,
      'data': deleted ? '' : jsonEncode(item),
    };
  }

  void _kick() {
    if (!autoSync) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), sync);
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadAll() => local.loadAll();

  @override
  Future<void> upsert(String collection, Map<String, dynamic> item) async {
    await local.upsert(collection, item);
    _enqueue(collection, '${item['id']}', item, false);
    await _saveMeta();
    _kick();
  }

  @override
  Future<void> upsertMany(String collection, List<Map<String, dynamic>> items) async {
    await local.upsertMany(collection, items);
    for (final item in items) {
      _enqueue(collection, '${item['id']}', item, false);
    }
    await _saveMeta();
    _kick();
  }

  @override
  Future<void> remove(String collection, String id) async {
    await local.remove(collection, id);
    _enqueue(collection, id, null, true);
    await _saveMeta();
    _kick();
  }

  @override
  Future<void> replaceAll(Map<String, List<Map<String, dynamic>>> data) async {
    final old = await local.loadAll();
    for (final c in Col.all) {
      final newIds = {
        for (final it in data[c] ?? const <Map<String, dynamic>>[])
          '${it['id']}',
      };
      for (final it in old[c] ?? const <Map<String, dynamic>>[]) {
        if (!newIds.contains('${it['id']}'))
          _enqueue(c, '${it['id']}', null, true);
      }
      for (final it in data[c] ?? const <Map<String, dynamic>>[]) {
        _enqueue(c, '${it['id']}', it, false);
      }
    }
    await local.replaceAll(data);
    await _saveMeta();
    _kick();
  }

  // ---------------- الملفات ----------------
  String _mimeOf(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    return 'image/jpeg';
  }

  @override
  Future<String> storeFile(
    String name,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
    bool wait = true,
  }) async {
    final path = await local.storeFile(
      name,
      bytes,
      onProgress: (v) => onProgress?.call(wait ? v * 0.5 : v),
    );
    _uploads.add({'path': path, 'name': name, 'mime': _mimeOf(name)});
    await _saveMeta();
    if (!wait) {
      // يبدأ بعد أن يسجّل المستدعي المرفق، فيجده [onUploaded] عند اكتمال الرفع.
      Future<void>.delayed(Duration.zero, () => _flushUploads().catchError((_) {}));
      return path;
    }
    await _flushUploads(onProgress: onProgress);
    onProgress?.call(1);
    return path;
  }

  Future<void>? _flushing;
  bool _flushAgain = false;

  /// رفع واحد في كل مرة (1.26): الحفظ في الخلفية والمزامنة الدورية كانا يرفعان نفس الملف معاً.
  Future<void> _flushUploads({void Function(double)? onProgress}) {
    final f = _flushing;
    if (f != null) {
      _flushAgain = true;
      return f;
    }
    return _flushing = () async {
      try {
        do {
          _flushAgain = false;
          await _flushOnce(onProgress: onProgress);
        } while (_flushAgain && lastError != 'offline');
      } finally {
        _flushing = null;
      }
    }();
  }

  Future<void> _flushOnce({void Function(double)? onProgress}) async {
    for (final u in List.of(_uploads)) {
      final f = File('${u['path']}');
      if (!f.existsSync()) {
        _uploads.remove(u);
        continue;
      }
      try {
        onProgress?.call(0.7);
        final r = await transport.call({
          ..._creds(),
          'action': 'upload',
          'name': u['name'],
          'mime': u['mime'],
          'b64': base64Encode(await f.readAsBytes()),
        });
        _fileIds['${u['path']}'] = '${r['id']}';
        _uploads.remove(u);
        await _saveMeta();
        onUploaded?.call('${u['path']}', '${r['id']}');
      } on SyncException catch (e) {
        lastError = e.code;
        return; // نكمل لاحقاً
      }
    }
    await _saveMeta();
  }

  @override
  String? remoteIdOf(String path) => _fileIds[path];

  final Map<String, Future<String?>> _downloads = {};

  /// تنزيل مرفق من جهاز آخر (1.26): يُكتب في ملف مؤقت ثم يُعاد تسميته، فلا يُفتح ملف
  /// نصف منزَّل أبداً؛ وفتحان متزامنان لنفس الملف ينتظران تنزيلاً واحداً.
  @override
  Future<String?> ensureLocal(String path, String remoteId, String name) async {
    if (path.isNotEmpty && File(path).existsSync()) return path;
    if (remoteId.isEmpty) return null;
    final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final target = p.join(local.root.path, 'attachments', '${remoteId}_$safe');
    if (File(target).existsSync()) return target;
    return _downloads[target] ??= () async {
      try {
        final r = await transport.call({
          ..._creds(),
          'action': 'download',
          'id': remoteId,
        });
        final tmp = File('$target.part');
        await tmp.writeAsBytes(base64Decode('${r['b64']}'), flush: true);
        await tmp.rename(target);
        _fileIds[target] = remoteId;
        return target;
      } on SyncException catch (e) {
        lastError = e.code;
        return null;
      } finally {
        _downloads.remove(target);
      }
    }();
  }

  @override
  Future<void> deleteFile(String path, {String? remoteId}) async {
    await local.deleteFile(path);
    _uploads.removeWhere((u) => u['path'] == path);
    final rid = remoteId ?? _fileIds[path];
    _fileIds.remove(path);
    await _saveMeta();
    if (rid != null && rid.isNotEmpty) {
      try {
        await transport.call({..._creds(), 'action': 'deleteFile', 'id': rid});
      } on SyncException catch (_) {}
    }
  }

  @override
  Future<Map<String, dynamic>> serverCall(Map<String, dynamic> body) =>
      transport.call({..._creds(), ...body});

  // ---------------- المزامنة ----------------
  Map<String, dynamic> _creds() => {'phone': _phone ?? '', 'ph': _ph ?? ''};

  @override
  void setCredentials(String? phone, String? passwordHash) {
    // نفس العضو بكلمة مرور جديدة: نحتفظ بالقديمة (أقدم واحدة لم تُرفع بعد) لنرفع بها التغيير.
    if (_ph != null &&
        passwordHash != null &&
        _ph != passwordHash &&
        phone != null &&
        _phone != null &&
        _normPhone(phone) == _normPhone(_phone!)) {
      _prevPh ??= _ph;
      _saveMetaSafe();
    }
    _phone = phone;
    _ph = passwordHash;
  }

  String _normPhone(String p) => p.replaceAll(RegExp(r'[^0-9]'), '');

  void _saveMetaSafe() {
    try {
      _saveMeta().catchError((_) {});
    } catch (_) {}
  }

  /// رسالة توقف المزامنة لتظهر للمستخدم، أو null لو تعمل.
  @override
  String? get syncAlert {
    if (lastError == 'auth')
      return 'المزامنة متوقفة: كلمة المرور على هذا الجهاز لا تطابق حساب المكتب. سجّل الخروج ثم ادخل بكلمة مرورك الحالية، أو كلّم مالك المكتب.';
    if (lastError == 'locked')
      return 'المزامنة متوقفة مؤقتاً بعد محاولات دخول خاطئة، وتعود تلقائياً خلال 15 دقيقة.';
    return null;
  }

  @override
  Future<bool?> probeEmpty() async {
    try {
      final r = await transport.call({'action': 'probe'});
      return r['empty'] == true;
    } on SyncException catch (e) {
      lastError = e.code;
      return null;
    }
  }

  @override
  Future<String?> authenticate(String phone, String passwordHash) async {
    setCredentials(phone, passwordHash);
    try {
      final changed = await _pull(full: true);
      lastError = null;
      lastSyncAt = DateTime.now();
      if (changed || _deniedChanged) onRemoteChange?.call();
      _deniedChanged = false;
      return null;
    } on SyncException catch (e) {
      lastError = e.code;
      return e.code;
    }
  }

  Future<void>? _running;

  /// إن كانت مزامنة جارية يُطلب دورٌ إضافي وتنتظر النداءة نهاية الدورة كلها (ليرى المستدعي أثر تعديلاته).
  @override
  Future<void> sync() {
    final r = _running;
    if (r != null) {
      _again = true;
      return r;
    }
    return _running = _runSync();
  }

  Future<void> _runSync() async {
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
    } finally {
      _running = null;
    }
  }

  Future<void> _syncOnce() async {
    try {
      await _push();
      final changed = await _pull();
      await _flushUploads();
      lastError = null;
      lastSyncAt = DateTime.now();
      if (changed || _deniedChanged) onRemoteChange?.call();
      _deniedChanged = false;
    } on SyncException catch (e) {
      lastError = e.code;
    }
  }

  /// الرفع، وبعد تغيير كلمة المرور من هذا الجهاز يكون أولاً بالقديمة التي يعرفها الخادم.
  Future<void> _push() async {
    final prev = _prevPh;
    if (prev == null) return _pushWith(_ph);
    try {
      await _pushWith(prev);
    } on SyncException catch (e) {
      if (e.code != 'auth') rethrow;
      await _pushWith(_ph); // الخادم يعرف الجديدة بالفعل
    }
    _prevPh = null;
    await _saveMeta();
  }

  Future<void> _pushWith(String? ph) async {
    while (_outbox.isNotEmpty) {
      final batch = _outbox.values
          .take(100)
          .map((o) => Map<String, dynamic>.from(o))
          .toList();
      final r = await transport.call({
        'phone': _phone ?? '',
        'ph': ph ?? '',
        'action': 'push',
        'ops': batch,
      });
      for (final o in batch) {
        final k = '${o['c']}|${o['id']}';
        // لو تغيّر السجل أثناء الإرسال تبقى عمليته الأحدث في الطابور.
        if (_outbox[k]?['u'] == o['u']) _outbox.remove(k);
      }
      await _applyDenied(r['denied']);
      await _saveMeta();
    }
  }

  /// عمليات رفضها الخادم لعدم وجود صلاحية (1.19): الجديد يُحذف من الجهاز، والمعدّل يرجع لنسخة الخادم في السحب الكامل التالي.
  Future<void> _applyDenied(dynamic raw) async {
    final list = raw is List ? raw : const [];
    if (list.isEmpty) return;
    for (final x in list) {
      final m = Map<String, dynamic>.from(x as Map);
      final c = '${m['c']}';
      final id = '${m['id']}';
      _stamps[c]?.remove(id);
      if (m['exists'] == true) {
        _needFull = true;
      } else {
        await local.remove(c, id);
      }
    }
    _deniedChanged = true;
    onDenied?.call(list.length);
  }

  bool _deniedChanged = false;

  /// يُستدعى بعدد العمليات التي رفضها الخادم لعدم وجود صلاحية.
  @override
  void Function(int count)? onDenied;

  /// يمسح من الجهاز فقط (بلا رفع) الملفات السرية التي لم يعد العضو يراها وكل ما يتبعها.
  Future<bool> _purgeHidden(Set<String> hid) async {
    if (hid.isEmpty) return false;
    final all = await local.loadAll();
    var changed = false;
    Future<void> drop(String c, String id) async {
      await local.remove(c, id);
      _stamps[c]?.remove(id);
      changed = true;
    }

    final goneForms = <String>{};
    final goneTasks = <String>{};
    for (final f in all[Col.files] ?? const <Map<String, dynamic>>[]) {
      if (hid.contains('${f['id']}')) await drop(Col.files, '${f['id']}');
    }
    for (final c in [
      Col.forms,
      Col.returns,
      Col.attachments,
      Col.tasks,
      Col.collections,
      Col.requests,
    ]) {
      for (final x in all[c] ?? const <Map<String, dynamic>>[]) {
        if (!hid.contains('${x['fileId']}')) continue;
        if (c == Col.forms) goneForms.add('${x['id']}');
        if (c == Col.tasks) goneTasks.add('${x['id']}');
        await drop(c, '${x['id']}');
      }
    }
    for (final n in all[Col.notices] ?? const <Map<String, dynamic>>[]) {
      final r = '${n['ref'] ?? ''}';
      if ((r.startsWith('form:') && goneForms.contains(r.substring(5))) ||
          (r.startsWith('task:') && goneTasks.contains(r.substring(5))))
        await drop(Col.notices, '${n['id']}');
    }
    for (final t in all[Col.trash] ?? const <Map<String, dynamic>>[]) {
      final d = t['data'];
      if (t['kind'] == 'file' && d is Map && hid.contains('${d['id']}'))
        await drop(Col.trash, '${t['id']}');
    }
    return changed;
  }

  Future<bool> _pull({bool full = false}) async {
    full = full || _needFull;
    final r = await transport.call({
      ..._creds(),
      'action': 'pull',
      'since': full ? 0 : _since,
    });
    var changed = false;
    var maxS = _since;
    for (final raw in (r['recs'] as List? ?? const [])) {
      final rec = Map<String, dynamic>.from(raw as Map);
      final c = '${rec['c']}';
      final id = '${rec['id']}';
      final u = (rec['u'] as num).toInt();
      final s = (rec['s'] as num?)?.toInt() ?? 0;
      if (s > maxS) maxS = s;
      final mine = _stamps[c]?[id] ?? 0;
      final pendingU = (_outbox['$c|$id']?['u'] as num?)?.toInt() ?? 0;
      if (u <= mine || u <= pendingU) continue; // نسختنا أحدث أو مساوية
      if (rec['d'] == true) {
        await local.remove(c, id);
      } else {
        try {
          await local.upsert(
            c,
            Map<String, dynamic>.from(jsonDecode('${rec['data']}') as Map),
          );
        } catch (_) {
          continue;
        }
      }
      (_stamps[c] ??= {})[id] = u;
      changed = true;
    }
    _since = maxS;
    if (full) _needFull = false;
    // 1.19: الخادم يذكر الملفات السرية المخفية عن هذا العضو، فتُمسح من الجهاز إن وُجدت.
    if (await _purgeHidden({
      for (final x in (r['hid'] as List? ?? const [])) '$x',
    }))
      changed = true;
    final vis = r['vis'];
    if (vis is List) {
      final now = {for (final x in vis) '$x'};
      if (!full && now.difference(_vis).isNotEmpty) _needFull = true;
      _vis = now;
    }
    await _saveMeta();
    if (_needFull && !full) return await _pull(full: true) || changed;
    return changed;
  }

  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
  }
}
