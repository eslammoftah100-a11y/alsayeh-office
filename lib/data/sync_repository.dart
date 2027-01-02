import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../logic/merge.dart';
import 'edit_watch.dart';
import 'local_repository.dart';
import 'repository.dart';
import 'sync_transport.dart';

/// مزامنة محلية أولاً مع شيت ودرايف المكتب عبر وسيط Apps Script.
/// - كل كتابة تُحفظ على الجهاز فوراً، وتدخل طابور إرسال يُرفع عند توفر الإنترنت.
/// - تعديلان على السجل نفسه من جهازين (1.59): يُدمجان بالخانة، والخانة المعدّلة على الاثنين تُعرض للاختيار.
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

  /// 1.59: الأقسام التي تُدمج تعديلاتها بالخانة (نفس MERGE_COLS في server/Code.gs).
  static const mergeCols = {
    Col.clients,
    Col.files,
    Col.forms,
    Col.returns,
    Col.attachments,
    Col.tasks,
    Col.collections,
    Col.requests,
    Col.contacts,
    Col.taxLinks,
  };

  /// 1.59: سجلات أكبر من حد الخادم: تبقى على هذا الجهاز ولا يمسحها التحميل الكامل.
  final Set<String> _big = {};

  /// 1.59: كلمة مرور صاحب كل تعديل معلّق (رقمه ← بصمتها): يُرفع باسم من عمله ولو دخل بعده عضو آخر.
  final Map<String, String> _owners = {};

  /// تعديلات عضو آخر لا يقبل الخادم بياناته الآن: تنتظر دخوله، ولا تتكرر محاولتها.
  final Set<String> _blocked = {};
  final List<EditClash> _clashes = [];
  int _sv = 0;
  bool? _emg;
  int _okCount = 0;

  @override
  int get serverVersion => _sv;
  @override
  bool? get hasEmergency => _emg;
  set hasEmergencyNow(bool v) => _emg = v;

  @override
  List<EditClash> get clashes => [
    for (final x in _clashes)
      if (x.owner.isEmpty || x.owner == _normPhone(_phone ?? '')) x,
  ];

  @override
  Future<bool> refresh() async {
    final n = _okCount;
    await sync();
    return _okCount > n;
  }

  @override
  Future<Map<String, dynamic>> publicCall(Map<String, dynamic> body) =>
      transport.call({'dev': _dev, 'v': kProtocol, ...body});
  String? _phone;
  String? _ph;

  /// بصمة كلمة المرور التي يعرفها الخادم قبل تغييرها من هذا الجهاز: يُرفع سجل العضو بها مرة،
  /// وإلا رفض الخادم الرفع (لا يعرف الجديدة بعد) فتتوقف المزامنة في صمت.
  String? _prevPh;

  /// 1.42: رقم صاحب كلمة المرور القديمة؛ لا تُجرَّب مع رقم حساب آخر (كانت تُحسب محاولة خاطئة عليه).
  String? _prevPhone;

  /// 1.64: آخر كلمة قبلها الخادم من هذا الجهاز بعد رفع كلمة جديدة بها، لو كانت كلمة أحدث وُضعت من جهاز آخر.
  String? _okPh;

  /// 1.64: خرج العضو من التطبيق وما زال له ما يُرفع: الطلبات لا تعيد الجهاز إلى «أجهزتي».
  bool _bg = false;
  int _session = 0;

  /// حسابات خرجت من هذا الجهاز ولم يعلم الخادم بعد (الرقم ← البصمة).
  final Map<String, String> _byes = {};

  /// «نعم، خروج منها كلها» تنتظر الاتصال: {w: الرقم، id: العضو}.
  Map<String, String>? _outAll;
  @override
  ({String name, String type}) device = (name: '', type: '');
  Map<String, dynamic> get _about => {
    if (device.name.isNotEmpty) 'dn': device.name,
    if (device.type.isNotEmpty) 'dt': device.type,
  };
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

  /// نسخة التعامل مع الخادم: 158 تفهم رد «gone»، و159 تعرف البريد المؤكد ودمج التعديلات،
  /// و164 الأجهزة وتغيير كلمة المرور بلا توقف.
  static const kProtocol = 164;

  /// [session] رقم الجلسة التي أُرسل فيها الطلب.
  void _fail(SyncException e, int session) {
    if (const {'gone', 'out', 'stopped'}.contains(e.code)) {
      // رد يخص حساباً خرج بالفعل، أو جلسة قبل دخوله من جديد: لا يخص الحالية.
      if (session != _session || (_phone ?? '').isEmpty) {
        _again = true;
        return;
      }
      lastError = null;
      _timedOut = false;
      if (e.code == 'gone') {
        onGone?.call();
        return;
      }
      final phone = _phone!;
      // كلمة غيّرها هنا قبل إخراجه ولم تُرفع: لا تُفرض بعد دخوله بالكلمة الحالية.
      for (final o in _outbox.values) {
        if (o['c'] == Col.members && o['w'] == _normPhone(phone)) o.remove('pw');
      }
      _prevPh = _prevPhone = _okPh = null;
      setCredentials(null, null);
      _saveMetaSafe();
      onSignedOut?.call(phone, e.code);
      return;
    }
    lastError = e.code;
    _timedOut = e.code == 'offline' && e.message == 'timeout';
  }

  // ---- 1.58: السؤال الخفيف عن الجديد ----
  /// مع تطبيق مفتوح أمام المستخدم، وبعد 10 دقائق بلا لمس ولا جديد.
  static const pingEvery = Duration(seconds: 5);
  static const pingIdle = Duration(seconds: 30);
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
    final others = _outbox.values.where(_waitsForOwner).length;
    final other = others > 0
        ? ' · منها $others لعضو آخر استخدم هذا الجهاز، وتُرفع عند دخوله'
        : '';
    final stuck = _uploads
        .where((u) => (_uploadFails['${u['path']}'] ?? 0) >= 3)
        .length;
    final files = stuck > 0
        ? ' · تعذّر رفع ${stuck == 1 ? 'مستند' : '$stuck مستندات'}، ويُعاد عند فتح التطبيق'
        : '';
    return '$t$why$pend$other$files';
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
        _big.addAll([for (final x in (m['big'] as List? ?? [])) '$x']);
        (m['owners'] as Map? ?? {}).forEach((k, v) => _owners['$k'] = '$v');
        for (final x in (m['clashes'] as List? ?? [])) {
          _clashes.add(EditClash.fromMap(Map<String, dynamic>.from(x as Map)));
        }
        _sv = (m['sv'] as num?)?.toInt() ?? 0;
        _emg = m['emg'] as bool?;
        _okPh = m['okPh'] as String?;
        (m['byes'] as Map? ?? {}).forEach((k, v) => _byes['$k'] = '$v');
        if (m['kick'] is Map) _outAll = Map<String, String>.from(m['kick'] as Map);
        if (m['v'] == null) _adoptOutbox();
      } catch (_) {}
    }
    if (_dev.isEmpty) {
      final r = Random.secure();
      _dev = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
      await _saveMeta();
    }
    _arm();
  }

  /// 1.64: كلمة مرور غُيّرت قبل التحديث ولم تُرفع: تُعلَّم كتغيير صريح حتى يقبلها الخادم.
  void _adoptOutbox() {
    for (final o in _outbox.values) {
      if (o['c'] != Col.members || o['d'] == true) continue;
      final d = jsonDecode('${o['data']}') as Map;
      if ('${d['passwordHash'] ?? ''}'.isEmpty) continue;
      final own = o['w'] == null || _normPhone('${d['phone']}') == o['w'];
      if (!own || _prevPh != null) o['pw'] = 1;
    }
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
      if ((_phone ?? '').isEmpty && _byes.isNotEmpty) return await _sendByes();
      if ((_phone ?? '').isEmpty || _running != null) return;
      final now = DateTime.now();
      final legacy = _noPingUntil != null && now.isBefore(_noPingUntil!);
      final waiting =
          _outbox.values.any((o) => !_waitsForOwner(o)) ||
          _uploads.any(_canUpload);
      if (legacy ||
          waiting ||
          _chg == null ||
          _needFull ||
          now.difference(_lastFull) >= safetyEvery)
        return await sync();
      final phone = _phone, session = _session;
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
        _fail(e, session);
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
      if (_big.isNotEmpty) 'big': _big.toList(),
      if (_owners.isNotEmpty) 'owners': _owners,
      if (_clashes.isNotEmpty) 'clashes': [for (final x in _clashes) x.toMap()],
      if (_sv > 0) 'sv': _sv,
      if (_emg != null) 'emg': _emg,
      if (_okPh != null) 'okPh': _okPh,
      if (_byes.isNotEmpty) 'byes': _byes,
      if (_outAll != null) 'kick': _outAll,
      'v': kProtocol,
    });
    final next = _metaQueue.then((_) async {
      final tmp = File('${_metaFile.path}.tmp');
      await tmp.writeAsString(data);
      await tmp.rename(_metaFile.path);
    });
    _metaQueue = next.catchError((_) {});
    return next;
  }

  /// نسخة السجل قبل أن يبدّلها السحب (القسم|الرقم ← السجل وختمه ووقت التبديل)، لمن كان يعدّله وقتها.
  final Map<String, (Map<String, dynamic>, int, DateTime)> _replaced = {};
  void _noteReplaced(String c, String id) {
    final old = local.peek(c, id);
    final stamp = _stamps[c]?[id];
    if (!mergeCols.contains(c) || old == null || stamp == null) return;
    _replaced.removeWhere((_, x) => !EditWatch.covers(x.$3));
    _replaced.putIfAbsent('$c|$id', () => (_copy(old), stamp, DateTime.now()));
  }

  /// [prev] السجل كما كان على الجهاز قبل هذا الحفظ: أساس الدمج لو عدّله جهاز آخر (1.59).
  void _enqueue(
    String c,
    String id,
    Map<String, dynamic>? item,
    bool deleted, {
    Map<String, dynamic>? prev,
    bool mail = false,
    bool pw = false,
  }) {
    final key = '$c|$id';
    final data = deleted ? '' : jsonEncode(item);
    // 1.36: السجل الأكبر من حد الخادم يبقى على الجهاز ولا يُرسل (كان يوقف رفع كل ما بعده).
    if (data.length > kMaxRecordChars) {
      _big.add(key);
      onOversize?.call(c, id);
      return;
    }
    _big.remove(key);
    final old = _outbox[key];
    int? b;
    String? base;
    final was = _replaced.remove(key);
    if (!deleted && mergeCols.contains(c)) {
      if (old != null) {
        b = (old['b'] as num?)?.toInt();
        base = old['base'] as String?;
      } else if (was != null && EditWatch.covers(was.$3)) {
        b = was.$2;
        base = jsonEncode(was.$1);
      } else if (prev != null && _stamps[c]?[id] != null) {
        b = _stamps[c]![id];
        base = jsonEncode(prev);
      }
    }
    final u = max(_clock(), max(b ?? 0, (old?['u'] as num?)?.toInt() ?? 0) + 1);
    (_stamps[c] ??= {})[id] = u;
    final who = _normPhone(_phone ?? '');
    if (who.isNotEmpty && _ph != null)
      _owners[who] = _prevPh != null && _normPhone(_prevPhone ?? '') == who ? _prevPh! : _ph!;
    _outbox[key] = {
      'c': c,
      'id': id,
      'u': u,
      'd': deleted,
      'data': data,
      if (b != null && base != null) 'b': b,
      if (b != null && base != null) 'base': base,
      if (who.isNotEmpty) 'w': who,
      if (mail || old?['em'] == 1) 'em': 1,
      if (pw || old?['pw'] == 1) 'pw': 1,
    };
    _status();
  }

  bool _foreign(Map<String, dynamic> o) =>
      o['w'] != null && o['w'] != _normPhone(_phone ?? '');
  bool _waitsForOwner(Map<String, dynamic> o) =>
      _foreign(o) && _blocked.contains(o['w']);

  /// نسخة مستقلة لا تتغير مع تعديل الشاشات للسجل نفسه قبل حفظه.
  Map<String, dynamic> _copy(Map<String, dynamic> x) =>
      jsonDecode(jsonEncode(x)) as Map<String, dynamic>;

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
    await _put(collection, item);
  }

  Future<void> _put(String collection, Map<String, dynamic> item, {bool mail = false, bool pw = false}) async {
    final id = '${item['id']}';
    final prev = local.peek(collection, id);
    final saved = local.upsert(collection, _copy(item));
    _enqueue(collection, id, item, false, prev: prev, mail: mail, pw: pw);
    await saved;
    await _saveMeta();
    _kick();
  }

  /// 1.59: سجل عضو غيّر المالك أو المدير بريده صراحة (غير ذلك يبقى البريد كما على الخادم).
  /// 1.64: ومثله كلمة المرور.
  @override
  Future<void> upsertMember(Map<String, dynamic> item, {bool mail = false, bool password = false}) =>
      _put(Col.members, item, mail: mail, pw: password);

  @override
  Future<void> upsertMany(
    String collection,
    List<Map<String, dynamic>> items,
  ) async {
    final prev = {
      for (final item in items)
        '${item['id']}': local.peek(collection, '${item['id']}'),
    };
    await local.upsertMany(collection, [for (final x in items) _copy(x)]);
    for (final item in items) {
      _enqueue(collection, '${item['id']}', item, false, prev: prev['${item['id']}']);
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
      _big.remove('$collection|$id');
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
      final session = _session;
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
        _fail(e, session);
        if (const {'offline', 'gone', 'out', 'stopped'}.contains(e.code)) return; // نكمل لاحقاً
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
    final session = _session;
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
        _fail(e, session);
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
    if (_bg) 'bg': 1 else ..._about,
  };

  @override
  bool passwordPending(String phone) {
    final who = _normPhone(phone);
    return _outbox.values.any((o) => o['c'] == Col.members && o['pw'] == 1 && o['w'] == who && _normPhone('${(jsonDecode('${o['data']}') as Map)['phone']}') == who);
  }

  @override
  void endSession() {
    if ((_phone ?? '').isEmpty || _bg) return;
    _bg = true;
    _session++;
    if (_sv < 16 || (_ph ?? '').isEmpty) return;
    _byes[_normPhone(_phone!)] = _ph!;
    _saveMetaSafe();
    unawaited(_sendByes());
  }

  /// بعد انتهاء مزامنة بدأت قبل الخروج، حتى لا تعيد الجهاز للقائمة.
  Future<void> _sendByes() async {
    try {
      await _running;
      for (final w in _byes.keys.toList()) {
        final ph = _byes[w];
        if (ph == null) continue;
        try {
          await transport.call({'phone': w, 'ph': ph, 'dev': _dev, 'v': kProtocol, 'bg': 1, 'action': 'deviceBye'});
        } on SyncException catch (e) {
          if (e.code == 'offline' || e.code == 'busy') return; // مع أول اتصال
        }
        if (_byes[w] == ph) _byes.remove(w);
      }
      await _saveMeta();
    } on FileSystemException catch (_) {}
  }

  @override
  Future<void> signOutOthers(String id) async {
    _outAll = {'w': _normPhone(_phone ?? ''), 'id': id};
    await _saveMeta();
    await sync();
  }

  @override
  bool get signOutPending => _outAll != null;

  Future<void> _sendKick() async {
    final k = _outAll;
    if (k == null || k['w'] != _normPhone(_phone ?? '')) return;
    try {
      await transport.call({..._creds(), 'action': 'deviceOut', 'id': k['id'], 'all': 1});
    } on SyncException catch (e) {
      if (e.code != 'server') rethrow;
    }
    if (identical(_outAll, k)) _outAll = null;
    await _saveMeta();
  }

  @override
  void setCredentials(String? phone, String? passwordHash) {
    // نفس العضو بكلمة مرور جديدة: نحتفظ بالقديمة (أقدم واحدة لم تُرفع بعد) لنرفع بها التغيير.
    if (_ph != null &&
        passwordHash != null &&
        _ph != passwordHash &&
        phone != null &&
        _phone != null &&
        _normPhone(phone) == _normPhone(_phone!) &&
        passwordPending(phone)) {
      if (_prevPh == null) {
        _prevPh = _ph;
        _prevPhone = _phone;
      }
      _saveMetaSafe();
    }
    final other = _normPhone(phone ?? '') != _normPhone(_phone ?? '');
    if (other) _chg = null;
    if (other || _bg) _session++;
    if (other || passwordHash != _ph) _okPh = null;
    _bg = false;
    _byes.remove(_normPhone(phone ?? ''));
    _phone = phone;
    _ph = passwordHash;
    _blocked.remove(_normPhone(phone ?? ''));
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
      _fail(e, _session);
      return null;
    }
  }

  @override
  Future<String?> authenticate(String phone, String passwordHash) async {
    final was = (_phone, _ph, _bg);
    setCredentials(phone, passwordHash);
    try {
      final changed = await _pull(full: true, login: true);
      lastError = null;
      lastSyncAt = DateTime.now();
      if (changed || _deniedChanged) onRemoteChange?.call();
      _deniedChanged = false;
      _status();
      return null;
    } on SyncException catch (e) {
      // كلمة لم يقبلها الخادم لا تبقى بيانات مزامنة لهذا الجهاز.
      setCredentials(was.$1, was.$2);
      _bg = was.$3;
      if (e.code != 'out' && e.code != 'stopped') _fail(e, _session);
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
        ..._about,
        'login': 1, // 1.64: كلمة مكتوبة الآن: لا تُقبل إلا الحالية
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
    final session = _session;
    try {
      if (_byes.isNotEmpty && !_bg) unawaited(_sendByes());
      if ((_phone ?? '').isEmpty) return;
      _caughtUp = false;
      await _push();
      // 1.58: لو أثبت الرفع أن لا جديد من جهاز آخر فلا سحب: أسرع، والخادم يتفرغ للجهاز المنتظر.
      final changed = _caughtUp && !_needFull ? false : await _pull();
      lastError = null;
      _timedOut = false;
      _fails = 0;
      _okCount++;
      lastSyncAt = DateTime.now();
      if (changed || _deniedChanged) onRemoteChange?.call();
      _deniedChanged = false;
      if (session == _session) await _sendKick();
      await _flushUploads();
      // خطأ ملف واحد لا يعني توقف المزامنة؛ يظهر عدده وحده. أما انقطاع الاتصال فيبقى سببه ظاهراً.
      if (lastError == 'offline')
        _fails++;
      else
        lastError = null;
    } on SyncException catch (e) {
      _fails++;
      _fail(e, session);
    } on FileSystemException {
      _fails++;
      lastError = 'device';
    }
  }

  /// 1.59: تعديلات عضو سبق على هذا الجهاز ولم تُرفع (كان بلا إنترنت) تُرفع ببياناته هو،
  /// لا بصلاحيات من دخل بعده. لو لم يقبلها الخادم تنتظر دخوله.
  Future<void> _pushOthers() async {
    final who = {for (final o in _outbox.values) if (_foreign(o) && !_waitsForOwner(o)) '${o['w']}'};
    for (final w in who) {
      final keys = <String>{
        if (_prevPh != null && _normPhone(_prevPhone ?? '') == w) _prevPh!,
        ?_owners[w],
      };
      var done = false;
      for (final ph in keys) {
        try {
          await _pushWith(w, ph, owner: w);
          done = true;
          break;
        } on SyncException catch (e) {
          if (e.code == 'gone') {
            _outbox.removeWhere((_, o) => o['w'] == w);
            done = true;
            break;
          }
          if (!const {'auth', 'locked', 'out', 'stopped'}.contains(e.code)) rethrow;
        }
      }
      done ? _owners.remove(w) : _blocked.add(w);
      await _saveMeta();
    }
  }

  /// الرفع، وبعد تغيير كلمة المرور من هذا الجهاز يكون أولاً بالقديمة التي يعرفها الخادم.
  Future<void> _push() async {
    await _pushOthers();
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
    _okPh = prev;
    _prevPh = null;
    _prevPhone = null;
    await _saveMeta();
  }

  /// [owner] رفع تعديلات عضو آخر بعينه؛ بدونه تعديلات الحساب الحالي (وما لا صاحب له من نسخة أقدم).
  Future<void> _pushWith(String? phone, String? ph, {String? owner}) async {
    var first = true;
    var merges = 0;
    final started = _phone;
    while (true) {
      if (_phone != started) {
        _caughtUp = false;
        _again = true; // الدورة التالية ترفع الباقي بالحساب الحالي
        return;
      }
      final batch = _outbox.values
          .where((o) => owner != null ? o['w'] == owner : !_foreign(o))
          .take(100)
          .map((o) => Map<String, dynamic>.from(o))
          .toList();
      if (batch.isEmpty) return;
      final r = await transport.call({
        'phone': phone ?? '',
        'ph': ph ?? '',
        'dev': _dev,
        'v': kProtocol,
        if (owner != null || _bg) 'bg': 1 else ..._about,
        'action': 'push',
        'epoch': _epoch ?? '',
        'ops': [
          for (final o in batch) {for (final k in ['c', 'id', 'u', 'd', 'data', 'b', 'em', 'pw']) if (o.containsKey(k)) k: o[k]},
        ],
      });
      _syncClock(r);
      final clash = <String, Map<String, dynamic>>{
        for (final x in (r['conflicts'] as List? ?? const []))
          '${(x as Map)['c']}|${x['id']}': Map<String, dynamic>.from(x),
      };
      for (final o in batch) {
        final k = '${o['c']}|${o['id']}';
        if (clash.containsKey(k)) continue;
        // لو تغيّر السجل أثناء الإرسال تبقى عمليته الأحدث في الطابور، وأساسها ما رُفع الآن.
        final cur = _outbox[k];
        if (cur?['u'] == o['u']) {
          _outbox.remove(k);
        } else if (cur != null && cur['d'] != true && o['d'] != true && mergeCols.contains(o['c'])) {
          cur['b'] = o['u'];
          cur['base'] = o['data'];
        }
      }
      // حماية من دورة لا تنتهي: بعد 5 جولات دمج يُرفع الباقي في الدورة التالية.
      if (clash.isNotEmpty) {
        _caughtUp = false;
        for (final e in clash.entries) {
          await _mergeClash(e.key, e.value);
        }
      }
      await _applyDenied(r['denied']);
      if (clash.isNotEmpty && ++merges >= 5) {
        await _saveMeta();
        return;
      }
      // 1.58: الختم قبل الرفع = ما عندنا: كل ما على الخادم وصلنا، عدا ما رفعناه نحن الآن.
      final prev = (r['prev'] as num?)?.toInt();
      final chg = (r['chg'] as num?)?.toInt();
      final s = (r['s'] as num?)?.toInt();
      final same = owner == null && clash.isEmpty && prev != null && chg != null && s != null && prev == _chg;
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

  /// 1.59: السجل تغيّر على الخادم بعد النسخة التي عُدّلت هنا: يُدمج التعديلان بالخانة ويُرفع الناتج.
  Future<void> _mergeClash(String key, Map<String, dynamic> x) async {
    final cur = _outbox[key];
    final c = '${x['c']}', id = '${x['id']}';
    if (cur == null) return;
    final su = (x['u'] as num).toInt();
    if (cur['d'] == true || cur['base'] == null) {
      cur.remove('b');
      cur['u'] = max(_clock(), su + 1);
      return;
    }
    final theirs = jsonDecode('${x['data']}') as Map<String, dynamic>;
    final (merged, fields) = merge3(
      jsonDecode('${cur['base']}') as Map<String, dynamic>,
      jsonDecode('${cur['data']}') as Map<String, dynamic>,
      theirs,
    );
    final data = jsonEncode(merged);
    if (sameJson(merged, theirs) || data.length > kMaxRecordChars) {
      _outbox.remove(key);
      (_stamps[c] ??= {})[id] = su;
      await local.upsert(c, theirs);
    } else {
      final u = max(_clock(), su + 1);
      _outbox[key] = {...cur, 'u': u, 'b': su, 'base': '${x['data']}', 'data': data};
      (_stamps[c] ??= {})[id] = u;
      await local.upsert(c, merged);
    }
    if (fields.isNotEmpty) {
      _clashes.removeWhere((e) => e.collection == c && e.id == id);
      _clashes.add(EditClash(collection: c, id: id, fields: fields, owner: '${cur['w'] ?? ''}'));
    }
    _deniedChanged = true;
  }

  @override
  Future<void> settleClash(EditClash x, Set<int> useMine) async {
    _clashes.remove(x);
    _replaced.remove('${x.collection}|${x.id}');
    final rec = local.peek(x.collection, x.id);
    if (useMine.isEmpty || rec == null) return _saveMeta();
    final item = _copy(rec);
    for (final i in useMine) {
      setAtPath(item, x.fields[i].path, x.fields[i].mine);
    }
    await upsert(x.collection, item);
    onRemoteChange?.call();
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
        _big.add('$c|$id');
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

  @override
  void Function(String phone, String reason)? onSignedOut;

  /// يمسح من الجهاز فقط (بلا رفع) الملفات السرية التي لم يعد العضو يراها وكل ما يتبعها.
  Future<bool> _purgeHidden(Set<String> hid) async {
    if (hid.isEmpty) return false;
    final all = await local.loadAll();
    final gone = <String, Set<String>>{};
    Future<void> drop(String c, String id) async {
      (gone[c] ??= {}).add(id);
      _stamps[c]?.remove(id);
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
      if ('${t['kind']}'.startsWith('file') && hid.contains(fid))
        await drop(Col.trash, '${t['id']}');
    }
    if (gone.isEmpty) return false;
    await local.applyBatch(const {}, gone);
    return true;
  }

  Future<bool> _pull({bool full = false, bool login = false}) async {
    full = full || _needFull;
    Future<Map<String, dynamic>> ask([String? ph]) => transport.call({
      ..._creds(),
      'ph': ?ph,
      if (login) 'login': 1,
      'action': 'pull',
      'since': full ? 0 : _since,
    });
    Map<String, dynamic> r;
    try {
      r = await ask();
      _okPh = null;
    } on SyncException catch (e) {
      // 1.64: كلمة غُيّرت هنا سبقتها كلمة أحدث من جهاز آخر: تُجلب الأحدث بما كان يعمل به هذا الجهاز.
      if (e.code != 'auth' || login || _okPh == null || _okPh == _ph) rethrow;
      r = await ask(_okPh);
    }
    _syncClock(r);
    _sv = (r['sv'] as num?)?.toInt() ?? 0;
    _emg = r['emg'] as bool?;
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
    final ups = <String, List<Map<String, dynamic>>>{};
    final rms = <String, Set<String>>{};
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
      // 1.59: تعديل معلّق له أساس: يُدمج مع هذه النسخة عند رفعه، فلا يُمحى هنا.
      if (_sv >= 15 && _outbox['$c|$id']?['b'] != null) continue;
      if (_big.contains('$c|$id') && rec['d'] != true) continue; // أكبر من الحد: يبقى كما كتبه صاحبه
      // نسختنا أحدث أو مساوية. 1.37: إلا سجل العضو الذي وصلت فيه بصمته، فالخادم لا يرسل البصمة
      // إلا لصاحبها، والهاتف كان قد مسحها حين دخل عليه حساب آخر (فكانت كلمة المرور الصحيحة تُرفض).
      if (u <= mine && !_carriesHash(c, rec)) continue;
      if (rec['d'] == true) {
        (rms[c] ??= {}).add(id);
      } else {
        try {
          final item = Map<String, dynamic>.from(jsonDecode('${rec['data']}') as Map);
          if ('${item['id']}' != id) item['id'] = id;
          _noteReplaced(c, id);
          (ups[c] ??= []).add(item);
        } catch (_) {
          continue;
        }
      }
      (_stamps[c] ??= {})[id] = u;
      changed = true;
    }
    if (changed) await local.applyBatch(ups, rms);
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
    final gone = <String, Set<String>>{};
    for (final c in Col.all) {
      final ids = seen[c] ?? const <String>{};
      for (final x in all[c] ?? const <Map<String, dynamic>>[]) {
        final id = '${x['id']}';
        // ما لم يُرفع بعد (ينتظر، أو أكبر من الحد) لا يُمسح: لا نسخة له على الخادم.
        if (ids.contains(id) || _outbox.containsKey('$c|$id') || _big.contains('$c|$id')) continue;
        (gone[c] ??= {}).add(id);
        _stamps[c]?.remove(id);
      }
    }
    if (gone.isEmpty) return false;
    await local.applyBatch(const {}, gone);
    return true;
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
