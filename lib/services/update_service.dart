import '../core/platform.dart';
import '../core/build_flags.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// زر التحديث مثل التطبيقات السابقة: latest.json في المستودع يحدد آخر نسخة ورابطها.
class UpdateInfo {
  UpdateInfo({
    required this.version,
    required this.build,
    required this.url,
    required this.notes,
  });
  final String version;
  final int build;
  final String url;
  final List<String> notes;

  Map<String, dynamic> toMap() => {
    'version': version,
    'build': build,
    'url': url,
    'notes': notes,
  };
  factory UpdateInfo.fromMap(Map<String, dynamic> m) => UpdateInfo(
    version: '${m['version']}',
    build: (m['build'] as num).toInt(),
    url: '${m['url']}',
    notes: (m['notes'] as List? ?? []).map((e) => '$e').toList(),
  );
}

const kFallbackVersion = '1.55.0';
const kFallbackBuild = 55;

class UpdateService {
  static const _raw = 'https://raw.githubusercontent.com/eslammoftah100-a11y/alsayeh-office/main';

  /// النسخة التجريبية لها قناة منفصلة (فرع trial-updates): لا تقرأ ملفي الأساسية، والأساسية لا تقرأها.
  static const _trialRaw = 'https://raw.githubusercontent.com/eslammoftah100-a11y/alsayeh-office/trial-updates';

  /// الكمبيوتر له ملف نسخة منفصل، فنشر ويندوز لا يغيّر شيئاً على الموبايل.
  static String get latestUrl => kTrialBuild
      ? '$_trialRaw/${isDesktop ? 'latest-trial-windows.json' : 'latest-trial.json'}'
      : '$_raw/${isDesktop ? 'latest-windows.json' : 'latest.json'}';

  /// امتداد ملف التثبيت على الجهاز.
  static String get installerExt => isDesktop ? 'exe' : 'apk';

  static Future<({String version, int build})> current() async {
    try {
      final i = await PackageInfo.fromPlatform();
      return (version: i.version, build: int.tryParse(i.buildNumber) ?? 0);
    } catch (_) {
      return (version: kFallbackVersion, build: kFallbackBuild);
    }
  }

  /// يرجع معلومات النسخة الأحدث لو موجودة، أو null لو التطبيق محدّث. يرمي خطأ لو تعذّر الاتصال.
  static Future<UpdateInfo?> check() async {
    final r = await http
        .get(Uri.parse(latestUrl))
        .timeout(const Duration(seconds: 12));
    // لم تُنشر أي نسخة كمبيوتر بعد.
    if (r.statusCode == 404 && (isDesktop || kTrialBuild)) return null;
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final info = UpdateInfo.fromMap(j);
    final cur = await current();
    return info.build > cur.build ? info : null;
  }

  /// يفتح شاشة تثبيت أندرويد للملف المنزَّل. أندرويد يطلب تأكيد «تثبيت» دائماً، ويطلب أول مرة السماح للتطبيق بالتثبيت.
  static Future<bool> install(File apk) async {
    if (isDesktop) {
      // المثبّت يغلق التطبيق، ويثبّت بصمت لنفس المستخدم، ثم يفتحه من جديد.
      try {
        await Process.start(apk.path, ['/SILENT', '/CLOSEAPPLICATIONS'], mode: ProcessStartMode.detached);
      } catch (_) {
        return false;
      }
      exit(0);
    }
    final r = await OpenFilex.open(
      apk.path,
      type: 'application/vnd.android.package-archive',
    );
    return r.type == ResultType.done;
  }

  /// التحقق التلقائي مرة واحدة عند فتح التطبيق.
  static bool autoChecked = false;
}

enum UpdStage { idle, downloading, ready, failed }

/// حالة التحديث للتطبيق كله (1.14): بعد «تحديث الآن» يستمر التنزيل ولو أُغلقت النافذة أو رجع المستخدم
/// أو خرج من التطبيق، ويُستكمل من حيث توقف لو أُغلق التطبيق نهائياً، ولا يُنزَّل من الأول.
/// الملف يُحفظ في مجلد التطبيق الدائم: alsayeh-<build>.part أثناء التنزيل، ثم alsayeh-<build>.apk.
class UpdateController extends ChangeNotifier with WidgetsBindingObserver {
  UpdateController._();
  static final UpdateController I = UpdateController._();

  UpdateInfo? info;
  UpdStage stage = UpdStage.idle;
  int got = 0, total = 0;
  File? apk;
  String err = '';

  /// اكتمل التنزيل والتطبيق في الخلفية: تظهر رسالة «التحديث جاهز للتثبيت» أول ما يرجع.
  bool promptReady = false;

  /// نافذة التحديث مفتوحة: يظهر مؤشرها وحده، ويختفي الشريط السفلي (1.16).
  bool sheetOpen = false;
  void setSheetOpen(bool v) {
    if (sheetOpen == v) return;
    sheetOpen = v;
    notifyListeners();
  }

  bool _observing = false;

  /// 1.33: «يوجد تحديث جديد» محفوظة على الجهاز للتطبيق كله: يضبطها أي تحقق (عند الفتح، وعند الرجوع
  /// للتطبيق، و«التحقق من التحديث»)، وتبقى ولو أُغلق التطبيق، ولا تُمسح إلا بعد تثبيت نفس النسخة أو أحدث.
  /// فشل التحقق (بلا إنترنت) لا يمسحها.
  static const availKey = 'updAvailable';
  UpdateInfo? available;
  DateTime? lastCheck;

  /// يقرأ الحالة المحفوظة، ويمسحها لو النسخة المثبتة بنفس رقمها أو أحدث.
  Future<void> loadAvailable() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(availKey);
      UpdateInfo? i;
      if (raw != null) {
        i = UpdateInfo.fromMap(jsonDecode(raw) as Map<String, dynamic>);
        if (i.build <= (await UpdateService.current()).build) {
          await prefs.remove(availKey);
          i = null;
        }
      }
      if (available?.build != i?.build) {
        available = i;
        notifyListeners();
      }
    } catch (_) {}
  }

  /// تحقق من latest.json: نسخة أحدث تُحفظ وتظهر في كل مكان. يرمي الخطأ لو تعذّر الاتصال، والحالة كما هي.
  Future<UpdateInfo?> check() async {
    _observe();
    lastCheck = DateTime.now();
    final i = await UpdateService.check();
    if (i != null) {
      available = i;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(availKey, jsonEncode(i.toMap()));
      } catch (_) {}
      notifyListeners();
    } else {
      await loadAvailable();
    }
    return available;
  }

  /// التحقق التلقائي عند الرجوع للتطبيق (كل 30 دقيقة على الأكثر)، بعد أول تحقق عند الفتح.
  void _resumeCheck() {
    if (!UpdateService.autoChecked || downloading) return;
    if (lastCheck != null && DateTime.now().difference(lastCheck!).inMinutes < 30) return;
    unawaited(check().then((_) {}, onError: (_) {}));
  }

  bool get downloading => stage == UpdStage.downloading;
  bool get ready => stage == UpdStage.ready;
  double? get frac => total > 0 ? (got / total).clamp(0.0, 1.0) : null;
  int get percent => ((frac ?? 0) * 100).round();

  /// للاختبارات: تحديث متاح مصطنع بلا شبكة.
  @visibleForTesting
  void debugSetAvailable(UpdateInfo? i) {
    available = i;
    notifyListeners();
  }

  /// للاختبارات: حالة مصطنعة بلا شبكة.
  @visibleForTesting
  void debugSet(UpdStage s, {UpdateInfo? i, int g = 0, int t = 0}) {
    stage = s;
    if (s == UpdStage.idle) sheetOpen = false;
    info = i ?? info;
    got = g;
    total = t;
    notifyListeners();
  }

  Future<Directory> _dir() async {
    final d = Directory(
      '${(await getApplicationSupportDirectory()).path}/updates',
    );
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  void _observe() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (ready && promptReady) notifyListeners();
    _resumeCheck();
  }

  /// عند فتح التطبيق: نسخة منزّلة كاملة = «جاهز للتثبيت»، وتنزيل لم يكتمل يُستكمل تلقائياً
  /// (المستخدم ضغط «تحديث الآن» قبل ذلك). والنسخ القديمة أو المثبّتة تُحذف.
  Future<void> restore() async {
    try {
      _observe();
      await loadAvailable();
      final cur = (await UpdateService.current()).build;
      final dir = await _dir();
      UpdateInfo? meta;
      File? done, part;
      for (final f in dir.listSync().whereType<File>()) {
        final m = RegExp(r'alsayeh-(\d+)\.(apk|exe|part|json)$').firstMatch(f.path);
        final b = int.tryParse(m?.group(1) ?? '') ?? 0;
        if (m == null || b <= cur) {
          try {
            f.deleteSync();
          } catch (_) {}
          continue;
        }
        if (m.group(2) == 'json') {
          final i = UpdateInfo.fromMap(
            jsonDecode(f.readAsStringSync()) as Map<String, dynamic>,
          );
          if (meta == null || i.build > meta.build) meta = i;
        }
      }
      if (meta == null) return;
      done = File('${dir.path}/alsayeh-${meta.build}.${UpdateService.installerExt}');
      part = File('${dir.path}/alsayeh-${meta.build}.part');
      info = meta;
      if (done.existsSync()) {
        apk = done;
        got = total = done.lengthSync();
        stage = UpdStage.ready;
        promptReady = true;
        notifyListeners();
      } else if (part.existsSync()) {
        unawaited(start(meta));
      }
    } catch (_) {}
  }

  /// «تحديث الآن»: يبدأ أو يستكمل التنزيل، ثم يفتح التثبيت لو التطبيق ظاهر،
  /// وإلا تظهر «التحديث جاهز للتثبيت» عند الرجوع إليه.
  Future<void> start(UpdateInfo i) async {
    _observe();
    if (downloading) return;
    if (info?.build != i.build) apk = null;
    info = i;
    if (apk != null && apk!.existsSync()) {
      stage = UpdStage.ready;
      notifyListeners();
      await install();
      return;
    }
    stage = UpdStage.downloading;
    err = '';
    notifyListeners();
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        apk = await _download(i);
        stage = UpdStage.ready;
        final visible =
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
        promptReady = !visible;
        notifyListeners();
        if (visible) await install();
        return;
      } catch (_) {
        if (attempt < 3)
          await Future<void>.delayed(Duration(seconds: 3 * (attempt + 1)));
      }
    }
    stage = UpdStage.failed;
    err =
        'توقّف التنزيل عند $percent%. تأكد من الإنترنت ثم اضغط «استكمال التحديث»، وسيكمل من حيث توقف.';
    notifyListeners();
  }

  /// يتبع التحويلات يدوياً حتى يُرسل طلب الاستكمال (Range) للعنوان النهائي.
  Future<http.StreamedResponse> _get(http.Client c, Uri u, int from) async {
    var url = u;
    for (var hop = 0; hop < 6; hop++) {
      final req = http.Request('GET', url)..followRedirects = false;
      if (from > 0) req.headers['Range'] = 'bytes=$from-';
      final res = await c.send(req).timeout(const Duration(seconds: 30));
      final loc = res.headers['location'];
      if (res.statusCode >= 300 && res.statusCode < 400 && loc != null) {
        await res.stream.drain<void>();
        url = url.resolve(loc);
        continue;
      }
      return res;
    }
    throw Exception('redirects');
  }

  Future<File> _download(UpdateInfo i) async {
    final dir = await _dir();
    File('${dir.path}/alsayeh-${i.build}.json')
        .writeAsStringSync(jsonEncode(i.toMap()));
    final part = File('${dir.path}/alsayeh-${i.build}.part');
    final out = File('${dir.path}/alsayeh-${i.build}.${UpdateService.installerExt}');
    var have = part.existsSync() ? part.lengthSync() : 0;
    final client = http.Client();
    try {
      final res = await _get(client, Uri.parse(i.url), have);
      if (res.statusCode == 416 && have > 0) {
        // الجزء المنزّل كامل بالفعل.
        await res.stream.drain<void>();
      } else {
        if (res.statusCode == 200)
          have = 0; // الخادم لا يدعم الاستكمال: من البداية
        if (res.statusCode != 200 && res.statusCode != 206)
          throw Exception('http ${res.statusCode}');
        total = have + (res.contentLength ?? 0);
        got = have;
        notifyListeners();
        final sink = part.openWrite(
          mode: have > 0 ? FileMode.append : FileMode.write,
        );
        var last = DateTime.now();
        try {
          await for (final chunk in res.stream.timeout(
            const Duration(seconds: 40),
          )) {
            sink.add(chunk);
            got += chunk.length;
            if (DateTime.now().difference(last).inMilliseconds > 250) {
              last = DateTime.now();
              notifyListeners();
            }
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
        if (total > have && got < total) throw Exception('incomplete');
      }
      if (out.existsSync()) out.deleteSync();
      part.renameSync(out.path);
      got = total = out.lengthSync();
      return out;
    } finally {
      client.close();
    }
  }

  Future<bool> install() async {
    if (apk == null || !apk!.existsSync()) {
      stage = UpdStage.idle;
      notifyListeners();
      return false;
    }
    promptReady = false;
    notifyListeners();
    return UpdateService.install(apk!);
  }
}

/// يعرض الإصدار بلا «.0» الأخيرة: 1.8.0 ← 1.8
String shortVersion(String v) =>
    v.endsWith('.0') ? v.substring(0, v.length - 2) : v;
