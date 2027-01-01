import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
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
  @override
  void Function(String collection, String id)? onOversize;
  @override
  void Function(String name)? onUploadFailed;
  @override
  void Function()? onFreshStart;

  /// 1.36: فرق ساعة الهاتف عن الخادم (يُحسب من وقت الخادم في كل رد)، فلا تغلب ساعة متقدمة غيرها.
  int _offset = 0;
  int _clock() => _now() + _offset;

  @override
  int nowMs() => _clock();

  /// 1.36: رقم دورة البيانات من الخادم، ومعرّف هذا التثبيت (لقفل المحاولات الخاطئة لكل جهاز)،
  /// وتوقيع صلاحيات العرض (تغيّره = تحميل كامل يمسح ما لم يعد للعضو).
  String? _epoch;
  String _dev = '';
  String? _pv;

  /// محاولات الرفع الفاشلة لكل ملف (لا يوقف ملف واحد كل ما بعده).
  final Map<String, int> _uploadFails = {};
  final Map<String, DateTime> _uploadAfter = {};

  /// 3 محاولات في كل فتح للتطبيق، بينها مهلة حتى لا تُستهلك كلها في عطل لحظي عند جوجل.
  bool _canUpload(Map<String, dynamic> u) {
    final path = '${u['path']}';
    if ((_uploadFails[path] ?? 0) >= 3) return false;
    final after = _uploadAfter[path];
    return !autoSync || after == null || DateTime.now().isAfter(after);
  }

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

  /// 1.42: رقم صاحب كلمة المرور القديمة؛ لا تُجرَّب مع رقم حساب آخر (كانت تُحسب محاولة خاطئة عليه).
  String? _prevPhone;
  bool _again = false;
  Timer? _timer;
  Timer? _debounce;
  DateTime? lastSyncAt;
  String? lastError;

  /// 1.58: آخر خطأ كان تأخراً في الرد والإنترنت موجود، لا انقطاعاً.
  bool _timedOut = false;

  @override
  void Function()? onSyncStatus;
  void _status() => onSyncStatus?.call();

  @override
  bool get syncing => _running != null;

  /// نسخة التعامل مع الخادم: 158 تفهم رد «gone» (العضو حُذف نهائياً).
  static const kProtocol = 158;

  void _fail(SyncException e, [String? phone]) {
    // رد يخص حساباً خرج بالفعل: لا يخص الحساب الحالي.
    if (e.code == 'gone' && phone != null && phone != _phone) {
      _again = true;
      return;
    }
    if (e.code == 'gone') {
      lastError = null;
      _timedOut = false;
      onGone?.call();
      return;
    }
    lastError = e.code;
    _timedOut = e.code == 'offline' && e.message == 'timeout';
  }

  // ---- 1.58: السؤال الخفيف عن الجديد ----
  /// مع تطبيق مفتوح أمام المستخدم، وبعد 10 دقائق بلا لمس ولا جديد.
  static const pingEvery = Duration(seconds: 5);
  static const pingIdle = Duration(seconds: 15);
  static const idleAfter = Duration(minutes: 10);

  /// خادم أقدم لا يعرف ping: الطريقة السابقة كل 45 ثانية، ويُجرَّب من جديد كل 10 دقائق.
  static const legacyEvery = Duration(seconds: 45);
  static const retryPing = Duration(minutes: 10);

  /// مزامنة كاملة احتياطية ولو لم يتغير الختم.
  static const safetyEvery = Duration(minutes: 5);

  /// ختم آخر تغيير على الخادم وصل أثره لهذا الجهاز (null = غير معروف، فيُسحب).
  int? _chg;
  bool _caughtUp = false; // آخر رفع أثبت أن لا جديد من غير هذا الجهاز
  DateTime? _noPingUntil;
  DateTime _lastFull = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastTouch = DateTime.now();
  DateTime? _lastTick;
  bool _foreground = true;
  bool _ticking = false;
  bool _closed = false;
  int _fails = 0;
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
    final why = switch (lastError) {
      null => '',
      'offline' => _timedOut
          ? ' · الخادم تأخر في الرد وستُعاد المحاولة تلقائياً'
          : ' · لا يوجد اتصال بالإنترنت',
      'busy' => ' · الخادم مشغول وستُعاد المحاولة تلقائياً',
      'device' => ' · تعذّر الحفظ على هذا الجهاز',
      _ => ' · تعذّرت المزامنة لخطأ في الخادم وستُعاد المحاولة تلقائياً',
    };
    final pend = pending > 0 ? ' · $pending في الانتظار' : '';
    final stuck = _uploads
        .where((u) => (_uploadFails['${u['path']}'] ?? 0) >= 3)
        .length;
    final files = stuck > 0
        ? ' · تعذّر رفع ${stuck == 1 ? 'مستند' : '$stuck مستندات'}، ويُعاد عند فتح التطبيق'
        : '';
    return '$t$why$pend$files';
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
        _prevPhone = m['prevPhone'] as String?;
        _vis = {for (final x in (m['vis'] as List? ?? [])) '$x'};
        _needFull = m['needFull'] == true;
        _offset = (m['offset'] as num?)?.toInt() ?? 0;
        _epoch = m['epoch'] as String?;
        _dev = '${m['dev'] ?? ''}';
        _pv = m['pv'] as String?;
      } catch (_) {}
    }
    if (_dev.isEmpty) {
      final r = Random.secure();
      _dev = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
      await _saveMeta();
    }
    _arm();
  }

  /// موعد السؤال التالي. بلا إنترنت يبقى سريعاً (المحاولة تفشل فوراً ولا تصل الخادم) فتعود المزامنة
  /// خلال ثوانٍ من رجوعه؛ وعند تعثر الخادم نفسه يتباطأ حتى دقيقة.
  Duration get nextTick {
    // كلمة مرور مرفوضة أو قفل: لا تتكرر المحاولة بسرعة فتُحسب محاولات خاطئة.
    if (lastError == 'auth' || lastError == 'locked')
      return const Duration(seconds: 60);
    if (_fails > 0 && (lastError != 'offline' || _timedOut))
      return Duration(seconds: min(60, 5 << min(_fails, 4)));
    if (_noPingUntil != null && DateTime.now().isBefore(_noPingUntil!))
      return lastError == 'offline' ? pingEvery : legacyEvery;
    return DateTime.now().difference(_lastTouch) > idleAfter
        ? pingIdle
        : pingEvery;
  }

  void _arm([Duration? after]) {
    _timer?.cancel();
    if (!autoSync || !_foreground || _closed) return;
    _timer = Timer(after ?? nextTick, tick);
  }

  /// دورة واحدة: سؤال خفيف، ولا تُسحب البيانات إلا لو فيه جديد أو ما ينتظر الرفع.
  Future<void> tick() async {
    if (_ticking) return;
    _ticking = true;
    _lastTick = DateTime.now();
    try {
      if ((_phone ?? '').isEmpty || _running != null) return;
      final now = DateTime.now();
      final legacy = _noPingUntil != null && now.isBefore(_noPingUntil!);
      final waiting =
          _outbox.isNotEmpty ||
          _uploads.any(_canUpload);
      if (legacy ||
          waiting ||
          _chg == null ||
          _needFull ||
          now.difference(_lastFull) >= safetyEvery)
        return await sync();
      final phone = _phone;
      try {
        final r = await transport.call({..._creds(), 'action': 'ping'});
        final c = (r['chg'] as num?)?.toInt();
        if (_phone != phone) return;
        if (c == null) {
          _noPingUntil = now.add(retryPing);
          return await sync();
        }
        if (c != _chg) {
          _lastTouch = DateTime.now();
          return await sync();
        }
        _fails = 0;
        lastError = null;
        lastSyncAt = DateTime.now();
        _status();
      } on SyncException catch (e) {
        if (e.message.contains('unknown action')) {
          _noPingUntil = now.add(retryPing);
          return await sync();
        }
        _fails++;
        _fail(e, phone);
        _status();
      }
    } finally {
      _ticking = false;
      _arm();
    }
  }

  @override
  void setForeground(bool on) {
    if (_foreground == on) return;
    _foreground = on;
    if (!on) {
      _timer?.cancel();
      return;
    }
    _lastTouch = DateTime.now();
    _fails = 0;
    _arm(Duration.zero);
  }

  @override
  void noteActivity() {
    final now = DateTime.now();
    final idle = now.difference(_lastTouch) > idleAfter;
    _lastTouch = now;
    if (idle && _foreground && (_lastTick == null || now.difference(_lastTick!) > pingEvery))
      _arm(Duration.zero);
  }

  Future<void> _saveMeta() {
    final data = jsonEncode({
      'since': _since,
      'stamps': _stamps,
      'outbox': _outbox,
      'uploads': _uploads,
      'fileIds': _fileIds,
      if (_prevPh != null) 'prevPh': _prevPh,
      if (_prevPhone != null) 'prevPhone': _prevPhone,
      'vis': _vis.toList(),
      if (_needFull) 'needFull': true,
      if (_offset != 0) 'offset': _offset,
      if (_epoch != null) 'epoch': _epoch,
      'dev': _dev,
      if (_pv != null) 'pv': _pv,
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
    final data = deleted ? '' : jsonEncode(item);
    // 1.36: السجل الأكبر من حد الخادم يبقى على الجهاز ولا يُرسل (كان يوقف رفع كل ما بعده).
    if (data.length > kMaxRecordChars) {
      onOversize?.call(c, id);
      return;
    }
    final u = _clock();
    (_stamps[c] ??= {})[id] = u;
    _outbox['$c|$id'] = {'c': c, 'id': id, 'u': u, 'd': deleted, 'data': data};
    _status();
  }

  /// 1.36: وقت الخادم في الرد يصحح ساعة الهاتف (فرق أكثر من دقيقة).
  void _syncClock(Map<String, dynamic> r) {
    final sn = (r['now'] as num?)?.toInt();
    if (sn == null) return;
    final d = sn - _now();
    _offset = d.abs() > 60000 ? d : 0;
  }

  @override
  Future<void> upsertLocal(String collection, Map<String, dynamic> item) =>
      local.upsert(collection, item);

  @override
  Directory get dataRoot => local.root;

  @override
  Future<void> wipeFreshLocal() async {
    final all = await local.loadAll();
    final gone = <String>{};
    for (final x in all[Col.attachments] ?? const <Map<String, dynamic>>[]) {
      if (!Col.keepOnFresh(Col.attachments, x))
        gone.add('${x['localPath'] ?? ''}');
    }
    await local.wipeFreshLocal();
    _outbox.removeWhere((k, _) => Col.fresh.contains(k.split('|').first));
    for (final c in Col.fresh) {
      _stamps.remove(c);
    }
    _stamps[Col.settings]?.remove('lastFileCode');
    _uploads.removeWhere((u) => gone.contains('${u['path']}'));
    _fileIds.removeWhere((k, _) => gone.contains(k));
    _since = 0;
    _needFull = true;
    await _saveMeta();
  }

  /// 1.36: رقم دورة جديد من الخادم (بداية جديدة للمكتب من أي جهاز): تُمسح بيانات هذا الجهاز ويُحمَّل الجديد.
  Future<bool> _checkEpoch(dynamic raw) async {
    final ep = '${raw ?? ''}';
    if (ep.isEmpty || ep == _epoch) return false;
    final had = _epoch != null || _since > 0;
    _epoch = ep;
    if (had) {
      await wipeFreshLocal();
      onFreshStart?.call();
      return true;
    }
    await _saveMeta();
    return false;
  }

  /// يُضبط بعد «بداية جديدة للمكتب» من هذا الجهاز.
  Future<void> adoptEpoch(String ep) async {
    _epoch = ep;
    await wipeFreshLocal();
  }

  void _kick() {
    if (!autoSync) return;
    _debounce?.cancel();
    // 1.58: كل ما يُحفظ معاً (السجل وسطر سجل النظام) في رفعة واحدة، وبلا انتظار طويل.
    _debounce = Timer(const Duration(milliseconds: 600), sync);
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
  Future<void> upsertMany(
    String collection,
    List<Map<String, dynamic>> items,
  ) async {
    await local.upsertMany(collection, items);
    for (final item in items) {
      _enqueue(collection, '${item['id']}', item, false);
    }
    await _saveMeta();
    _kick();
  }

  @override
  Future<void> removeLocal(String collection, Iterable<String> ids) async {
    final gone = ids.map((e) => '$e').toList();
    if (gone.isEmpty) return;
    await local.removeLocal(collection, gone);
    // ما لم يُرفع منها بعد لا يُرفع: انتهت مدته أو حُذف السجل كله.
    for (final id in gone) {
      _outbox.remove('$collection|$id');
    }
    await _saveMeta();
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
    _status();
    await _saveMeta();
    if (!wait) {
      // يبدأ بعد أن يسجّل المستدعي المرفق، فيجده [onUploaded] عند اكتمال الرفع.
      Future<void>.delayed(
        Duration.zero,
        () => _flushUploads().catchError((_) {}),
      );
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
      final size = f.lengthSync();
      if (size > kMaxAttachmentBytes) {
        _uploads.remove(u);
        await _saveMeta();
        onUploadFailed?.call('${u['name']}');
        continue;
      }
      if (!_canUpload(u)) continue;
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
        _fail(e);
        if (e.code == 'offline') return; // نكمل لاحقاً
        if (e.message.contains('tooLarge')) {
          _uploads.remove(u);
          await _saveMeta();
          onUploadFailed?.call('${u['name']}');
          continue;
        }
        // 1.36: ملف فشل رفعه لا يوقف ما بعده؛ يُعاد مع المزامنة التالية (3 مرات في كل فتح).
        final n = (_uploadFails['${u['path']}'] ?? 0) + 1;
        _uploadFails['${u['path']}'] = n;
        _uploadAfter['${u['path']}'] = DateTime.now().add(legacyEvery * n);
        continue;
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
        _fail(e);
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
  Map<String, dynamic> _creds() => {
    'phone': _phone ?? '',
    'ph': _ph ?? '',
    'dev': _dev,
    'v': kProtocol,
  };

  @override
  void setCredentials(String? phone, String? passwordHash) {
    // نفس العضو بكلمة مرور جديدة: نحتفظ بالقديمة (أقدم واحدة لم تُرفع بعد) لنرفع بها التغيير.
    if (_ph != null &&
        passwordHash != null &&
        _ph != passwordHash &&
        phone != null &&
        _phone != null &&
        _normPhone(phone) == _normPhone(_phone!)) {
      if (_prevPh == null) {
        _prevPh = _ph;
        _prevPhone = _phone;
      }
      _saveMetaSafe();
    }
    if (_normPhone(phone ?? '') != _normPhone(_phone ?? '')) _chg = null;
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
      _fail(e);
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
      _status();
      return null;
    } on SyncException catch (e) {
      _fail(e);
      _status();
      return e.code;
    }
  }

  /// 1.39: يتحقق الخادم من الرقم وكلمة المرور بطلب رفع بلا عمليات، فلا يُنزَّل شيء ولا يُرفع شيء
  /// من الطابور بهذه البيانات. البيانات تتحدث بعدها في الخلفية بمزامنة الجلسة.
  @override
  Future<String?> verify(String phone, String passwordHash) async {
    try {
      final r = await transport.call({
        'phone': phone,
        'ph': passwordHash,
        'dev': _dev,
        'v': kProtocol,
        'action': 'push',
        'epoch': _epoch ?? '',
        'ops': const <Map<String, dynamic>>[],
      });
      _syncClock(r);
      return null;
    } on SyncException catch (e) {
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
    final run = _running = _runSync();
    _status();
    return run;
  }

  Future<void> _runSync() async {
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
    } finally {
      _running = null;
      _status();
      if (!_ticking) _arm();
    }
  }

  Future<void> _syncOnce() async {
    final phone = _phone;
    try {
      _caughtUp = false;
      await _push();
      // 1.58: لو أثبت الرفع أن لا جديد من جهاز آخر فلا سحب: أسرع، والخادم يتفرغ للجهاز المنتظر.
      final changed = _caughtUp && !_needFull ? false : await _pull();
      lastError = null;
      _timedOut = false;
      _fails = 0;
      lastSyncAt = DateTime.now();
      if (changed || _deniedChanged) onRemoteChange?.call();
      _deniedChanged = false;
      await _flushUploads();
      // خطأ ملف واحد لا يعني توقف المزامنة؛ يظهر عدده وحده. أما انقطاع الاتصال فيبقى سببه ظاهراً.
      if (lastError == 'offline')
        _fails++;
      else
        lastError = null;
    } on SyncException catch (e) {
      _fails++;
      _fail(e, phone);
    } on FileSystemException {
      _fails++;
      lastError = 'device';
    }
  }

  /// الرفع، وبعد تغيير كلمة المرور من هذا الجهاز يكون أولاً بالقديمة التي يعرفها الخادم.
  Future<void> _push() async {
    // 1.42: الرقم وكلمة المرور يُثبَّتان معاً لكل الرفع. لو تبدّل الحساب أثناءه (خروج ثم دخول
    // بحساب آخر) يتوقف هنا، وتكمل الدورة التالية ببيانات الحساب الجديد؛ كان يرسل رقم الحساب
    // الجديد مع كلمة مرور السابق فيرفضه الخادم وتظهر «المزامنة متوقفة» لثوانٍ.
    final phone = _phone;
    final ph = _ph;
    // كلمة مرور قديمة محفوظة من نسخة سابقة بلا رقم تُنسب للحساب الحالي كما كان يحدث.
    final prev = _prevPh != null &&
            (_prevPhone == null ||
                _normPhone(_prevPhone!) == _normPhone(phone ?? ''))
        ? _prevPh
        : null;
    if (prev == null) return _pushWith(phone, ph);
    try {
      await _pushWith(phone, prev);
    } on SyncException catch (e) {
      if (e.code != 'auth') rethrow;
      await _pushWith(phone, ph); // الخادم يعرف الجديدة بالفعل
    }
    if (_phone != phone) return; // تبدّل الحساب: تبقى القديمة لحين يرجع صاحبها
    _prevPh = null;
    _prevPhone = null;
    await _saveMeta();
  }

  Future<void> _pushWith(String? phone, String? ph) async {
    var first = true;
    while (_outbox.isNotEmpty) {
      if (_phone != phone) {
        _caughtUp = false;
        _again = true; // الدورة التالية ترفع الباقي بالحساب الحالي
        return;
      }
      final batch = _outbox.values
          .take(100)
          .map((o) => Map<String, dynamic>.from(o))
          .toList();
      final r = await transport.call({
        'phone': phone ?? '',
        'ph': ph ?? '',
        'dev': _dev,
        'v': kProtocol,
        'action': 'push',
        'epoch': _epoch ?? '',
        'ops': batch,
      });
      _syncClock(r);
      for (final o in batch) {
        final k = '${o['c']}|${o['id']}';
        // لو تغيّر السجل أثناء الإرسال تبقى عمليته الأحدث في الطابور.
        if (_outbox[k]?['u'] == o['u']) _outbox.remove(k);
      }
      await _applyDenied(r['denied']);
      // 1.58: الختم قبل الرفع = ما عندنا: كل ما على الخادم وصلنا، عدا ما رفعناه نحن الآن.
      final prev = (r['prev'] as num?)?.toInt();
      final chg = (r['chg'] as num?)?.toInt();
      final s = (r['s'] as num?)?.toInt();
      final same = prev != null && chg != null && s != null && prev == _chg;
      _caughtUp = same && (first || _caughtUp);
      if (_caughtUp) {
        _chg = chg;
        if (chg != prev && s! > _since) _since = s;
      }
      first = false;
      await _saveMeta();
      _status();
    }
  }

  /// عمليات رفضها الخادم لعدم وجود صلاحية (1.19): الجديد يُحذف من الجهاز، والمعدّل يرجع لنسخة الخادم في السحب الكامل التالي.
  Future<void> _applyDenied(dynamic raw) async {
    final list = raw is List ? raw : const [];
    if (list.isEmpty) return;
    var perm = 0;
    for (final x in list) {
      final m = Map<String, dynamic>.from(x as Map);
      final c = '${m['c']}';
      final id = '${m['id']}';
      final reason = '${m['reason'] ?? ''}';
      if (reason == 'tooLarge') {
        onOversize?.call(c, id); // يبقى على الجهاز كما هو
        continue;
      }
      if (reason != 'stale') perm++;
      _stamps[c]?.remove(id);
      if (m['exists'] == true) {
        _needFull = true;
      } else {
        await local.remove(c, id);
      }
    }
    _deniedChanged = true;
    if (perm > 0) onDenied?.call(perm);
  }

  bool _deniedChanged = false;

  /// يُستدعى بعدد العمليات التي رفضها الخادم لعدم وجود صلاحية.
  @override
  void Function(int count)? onDenied;

  /// 1.58: الخادم يقول إن هذا العضو حُذف نهائياً من المكتب.
  @override
  void Function()? onGone;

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
      final fid = d is Map
          ? '${d['file'] is Map ? d['file']['id'] : d['id']}'
          : '';
      if (t['kind'] == 'file' && hid.contains(fid))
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
    _syncClock(r);
    // 1.36: بداية جديدة للمكتب من جهاز آخر: تُمسح بيانات هذا الجهاز ثم يُحمَّل كل شيء من جديد.
    if (await _checkEpoch(r['epoch'])) return await _pull(full: true) || true;
    // 1.36: تغيّر صلاحيات العرض: تحميل كامل يمسح من الجهاز ما لم يعد للعضو.
    final pv = r['pv'];
    if (pv is String) {
      if (_pv != null && pv != _pv && !full) {
        _pv = pv;
        return await _pull(full: true);
      }
      _pv = pv;
    }
    var changed = false;
    final seen = <String, Set<String>>{};
    var maxS = _since;
    for (final raw in (r['recs'] as List? ?? const [])) {
      final rec = Map<String, dynamic>.from(raw as Map);
      final c = '${rec['c']}';
      final id = '${rec['id']}';
      (seen[c] ??= {}).add(id);
      final u = (rec['u'] as num).toInt();
      final s = (rec['s'] as num?)?.toInt() ?? 0;
      if (s > maxS) maxS = s;
      final mine = _stamps[c]?[id] ?? 0;
      final pendingU = (_outbox['$c|$id']?['u'] as num?)?.toInt() ?? 0;
      if (u <= pendingU) continue; // تعديل محلي أحدث ينتظر الرفع
      // نسختنا أحدث أو مساوية. 1.37: إلا سجل العضو الذي وصلت فيه بصمته، فالخادم لا يرسل البصمة
      // إلا لصاحبها، والهاتف كان قد مسحها حين دخل عليه حساب آخر (فكانت كلمة المرور الصحيحة تُرفض).
      if (u <= mine && !_carriesHash(c, rec)) continue;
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
    // 1.36: التحميل الكامل صورة الخادم: ما على الجهاز وليس عند الخادم (ولا ينتظر الرفع) يُمسح
    // من الجهاز فقط (بيانات قديمة، أو قسم لم يعد للعضو، أو بقايا قبل «بداية جديدة للمكتب»).
    if (full && await _reconcile(seen)) changed = true;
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
    _chg = (r['chg'] as num?)?.toInt();
    // خادم أقدم بلا ختم: يبقى السحب كل 45 ثانية.
    _noPingUntil = _chg == null ? DateTime.now().add(retryPing) : null;
    _lastFull = DateTime.now();
    return changed;
  }

  /// سجل عضو فيه بصمة كلمة مرور (لا يرسلها الخادم إلا لصاحبها).
  static bool _carriesHash(String c, Map<String, dynamic> rec) {
    if (c != Col.members || rec['d'] == true) return false;
    try {
      final d = jsonDecode('${rec['data']}') as Map;
      return '${d['passwordHash'] ?? ''}'.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _reconcile(Map<String, Set<String>> seen) async {
    final all = await local.loadAll();
    var changed = false;
    for (final c in Col.all) {
      final ids = seen[c] ?? const <String>{};
      for (final x in all[c] ?? const <Map<String, dynamic>>[]) {
        final id = '${x['id']}';
        if (ids.contains(id) || _outbox.containsKey('$c|$id')) continue;
        await local.remove(c, id);
        _stamps[c]?.remove(id);
        changed = true;
      }
    }
    return changed;
  }

  @override
  Future<void> drain() async {
    _closed = true;
    _timer?.cancel();
    final pending = _debounce?.isActive ?? false;
    _debounce?.cancel();
    await local.drain();
    // تعديل لم تبدأ مزامنته بعد، أو مزامنة جارية: تُستكمل. بلا إنترنت يبقى في صندوق الانتظار المحفوظ.
    if (pending || _running != null) await sync();
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _debounce?.cancel();
  }
}
