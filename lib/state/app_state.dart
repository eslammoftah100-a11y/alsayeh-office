import '../core/platform.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/palette.dart';
import '../core/build_flags.dart';
import '../data/demo_data.dart';
import '../data/local_repository.dart';
import '../data/models.dart';
import '../data/office_device.dart';
import '../data/permissions.dart';
import '../data/tax_offices.dart';
import '../data/releases.dart';
import '../data/repository.dart';
import '../data/requests.dart';
import '../data/tax_links.dart';
import '../data/vault.dart';
import '../forms/forms.dart';
import '../data/sync_repository.dart';
import '../data/sync_transport.dart';
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../data/holidays_expected.dart';
import '../logic/law6.dart';
import '../logic/merge.dart';
import '../logic/password.dart';
import '../logic/search.dart';
import '../services/window.dart' show appNavigator;

const _uuid = Uuid();
String newId() => _uuid.v4().substring(0, 12);

enum UploadState { up, wait, done }

class UploadJob {
  UploadJob({
    required this.id,
    required this.kind,
    required this.name,
    required this.sub,
  });
  final String id;
  final String kind; // image / doc / brief
  final String name;
  String sub;
  String path = ''; // 1.26: لتحديث السطر عند اكتمال الرفع في الخلفية
  double progress = 0;
  UploadState state = UploadState.up;
}

class BackupInfo {
  BackupInfo(this.file, this.at);
  final File file;
  final DateTime at;
}

/// ملف مختار قبل حفظه كمرفق.
class PickedDoc {
  PickedDoc(this.name, this.bytes, this.mime, {this.fromCamera = false});
  final String name; // اسم الملف الحقيقي كما في الهاتف
  final Uint8List bytes;
  final String mime; // image / pdf / word
  final bool fromCamera; // الصورة الملتقطة بالكاميرا لا اسم حقيقياً لها
  String? customName; // الاسم الذي سيُحفظ (يمتلئ بالاسم الحقيقي ويُعدَّل). فارغ = الاسم التلقائي
  bool get isImage => mime == 'image';
  bool get isWord => mime == 'word';
  String get kindLabel => isImage ? 'صورة' : (isWord ? 'Word' : 'PDF');

  /// امتداد الملف الحقيقي (docx، pdf…).
  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  /// الاسم الحقيقي بدون الامتداد، أو فارغ للصورة الملتقطة بالكاميرا.
  String get realName {
    if (fromCamera) return '';
    final i = name.lastIndexOf('.');
    return (i <= 0 ? name : name.substring(0, i)).trim();
  }
}

/// نوع المرفق من امتداد الملف.
String mimeOfName(String name) {
  final n = name.toLowerCase();
  if (n.endsWith('.pdf')) return 'pdf';
  if (n.endsWith('.doc') || n.endsWith('.docx')) return 'word';
  return 'image';
}

class AppState extends ChangeNotifier {
  AppState({OfficeRepository? repository, this.demoMode = kDemoBuild, this.trialPw = kTrialBuild && kDemoBuild})
    : repo = repository ?? LocalRepository();
  final OfficeRepository repo;

  /// نسخة تجريبية تبدأ بالبيانات التوضيحية؛ النهائية تبدأ فارغة وتطلب إعداد المالك.
  final bool demoMode;

  /// التجريبية وحدها: كلمات مرور حسابات التجربة يضعها صاحبها بنفسه عند أول فتح (trial_password_screen.dart).
  final bool trialPw;

  /// تعرض رسالة «تم ...» بعد كل إجراء (تُضبط في main).
  static void Function(String msg)? onDone;
  void _done(String msg) => onDone?.call(msg);
  late SharedPreferences prefs;
  bool ready = false;

  // البيانات
  List<Member> members = [];
  List<Client> clients = [];
  List<OfficeFile> files = [];
  List<TaxForm> forms = [];
  List<ReturnRecord> returnRecords = [];
  List<Attachment> attachments = [];
  List<TaskItem> tasks = [];
  List<AppNotice> notices = [];
  Set<String> deletedNoticeRefs =
      {}; // إشعارات حذفها المالك أو المدير، فلا تتولّد مرة أخرى
  List<Holiday> holidays = [];
  List<FormKind> kinds = defaultFormKinds();
  List<String> courts = [kCourtAdmin, kCourtSupreme];
  List<TaxOffice> taxOffices = seedTaxOffices();
  List<String> bindingBases = []; // أسس ربط أضافها المكتب
  List<String> clientRoles = []; // مسميات صفة العميل المضافة من المكتب
  String mailSender = ''; // عنوان مرسل منظومة الضرائب (يعدّله المالك أو المدير)

  /// 1.43: مدة الاحتفاظ بسجل النظام بالأيام (10 أو 20 أو 30، الافتراضي 10)، يختارها المالك.
  int logKeepDays = kLogKeepDefault;

  /// 1.43: «سجل الحذف»: آخر حذف يدوي وآخر حذف تلقائي لسجل النظام، يكتبه الخادم وحده.
  LogPurgeInfo logPurge = const LogPurgeInfo();

  /// قوالب الوظائف كما عدّلها المكتب (الوظيفة ← الصلاحيات). الوظيفة غير الموجودة تأخذ القالب الافتراضي.
  Map<String, Set<String>> permTemplates = {};
  Set<String> mailViewers =
      {}; // أعضاء سمح لهم المالك أو المدير برؤية بريد الضرائب
  List<LogEntry> logEntries = [];
  List<ContactLog> contacts = []; // 1.21
  List<DebtCase> debts = []; // 1.21
  List<VaultItem> vaultItems = []; // 1.34: حسابات منظومات الضرائب
  List<TaxLink> taxLinkRecords =
      []; // 1.34: إضافات وتعديلات «دليل مصلحة الضرائب»
  List<OfficeRequest> requests = []; // 1.23: الطلبات المقدمة
  Map<String, Map<String, dynamic>> reqTpl =
      {}; // 1.23: إعدادات القوالب والقوالب المضافة
  List<String> jobs = [];

  /// صندوق الحسابات التجريبية في شاشة الدخول: لنسخة العرض فقط، ولا يُقرأ من الشيت أبداً.
  bool get demo => demoMode;

  // الجلسة والإعدادات
  Member? me;
  /// 1.62: لمن لم يختر مظهراً: الكمبيوتر كحلي · نهاري، والموبايل فحمي · نهاري.
  static String get defaultTheme => isDesktop ? 'navy_day' : 'charcoal_day';
  String themeId = defaultTheme;

  /// 1.62 الكمبيوتر: شاشات ما قبل الدخول (الفتح، الدخول، الاستعادة) فاتح أو كحلي، محفوظ على الجهاز نفسه. 1.63: الفاتح لمن لم يختر.
  bool gateNavy = false;
  static const gateNames = ['فاتح', 'كحلي'];
  Future<void> setGateNavy(bool v) async {
    gateNavy = v;
    await prefs.setBool('gateNavy', v);
    notifyListeners();
  }

  /// درجة تكبير الخط (0 = عادي … 3 = أكبر): تكبير بصري فقط، لا يغيّر ترتيب الأرقام أو الملفات أو البيانات.
  int fontStep = 0;
  static const fontScales = [1.0, 1.08, 1.16, 1.24];
  static const fontNames = ['عادي', 'كبير قليلاً', 'كبير', 'أكبر'];
  double get fontScale => fontScales[fontStep.clamp(0, fontScales.length - 1)];
  /// الكمبيوتر: نسبة عرض لوحة المعاينة من النافذة، ومقاس النافذة المختار.
  static const paneFractions = [0.34, 0.42, 0.52];
  static const paneNames = ['ضيقة', 'متوسطة', 'عريضة'];
  int paneStep = 1;
  /// مقاس المعاينة بعد سحب الفاصل (null = حسب «عرض المعاينة»).
  final paneRatio = ValueNotifier<double?>(null);
  Future<void> setPaneRatio(double? v) async {
    paneRatio.value = v;
    await savePaneRatio();
  }

  Future<void> savePaneRatio() async {
    final prefs = await SharedPreferences.getInstance();
    final v = paneRatio.value;
    v == null ? await prefs.remove('paneRatio') : await prefs.setDouble('paneRatio', v);
  }

  double get paneFraction => paneFractions[paneStep.clamp(0, 2)];
  String windowSize = 'auto';
  Future<void> setPaneStep(int v) async {
    paneStep = v;
    await setPaneRatio(null);
    notifyListeners();
    (await SharedPreferences.getInstance()).setInt('paneStep', v);
  }

  Future<void> setWindowSize(String v) async {
    windowSize = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString('windowSize', v);
  }

  bool firstOpenDone = false;
  /// 1.45: قوالب الطلبات تُطبع وتُخرج بشعار المكتب أو بدونه؛ الهاتف يتذكر آخر اختيار (الافتراضي بالشعار).
  bool officeLogoOnForms = true;
  String? lastUserId;

  /// 1.39: رسالة الترحيب بعد الدخول، تعرضها الرئيسية مرة واحدة عند فتحها.
  String? pendingWelcome;
  String? takeWelcome() {
    final w = pendingWelcome;
    pendingWelcome = null;
    return w;
  }

  /// 1.37: البصمة على الهاتف لحساب واحد: آخر حساب فعّلها عليه.
  String? biometricUserId;

  /// 1.37: بصمات كلمات مرور من دخلوا بأنفسهم على هذا الهاتف (لا تأتي من الخادم ولا تُرفع)،
  /// ليتنقل أصحاب الهاتف بين حساباتهم بلا إنترنت ولا تعارض.
  Map<String, String> _deviceHashes = {};

  /// البصمة مفعّلة للحساب الحالي (أو لأي حساب قبل الدخول).
  bool get biometricEnabled => !isDesktop &&
      (me == null ? biometricUserId != null : biometricUserId == me!.id);

  /// الحساب الذي يفتحه الدخول بالبصمة على هذا الهاتف.
  Member? get biometricUser =>
      members.where((m) => m.id == biometricUserId && m.active).firstOrNull;

  /// اسم حساب آخر مفعّلة له البصمة على هذا الهاتف (لتنبيه من ينقلها لحسابه).
  String? get biometricOtherName =>
      biometricUserId != null && biometricUserId != me?.id
      ? officeMembers.where((m) => m.id == biometricUserId).firstOrNull?.name
      : null;
  final List<UploadJob> uploads = [];

  AppPalette get palette => AppPalette.byId(themeId);

  /// داخل التطبيق فعلاً: بعد التعريف والدخول وكلمة السر المؤقتة.
  bool get inside => firstOpenDone && me != null && !me!.mustChangePassword;

  /// 1.58: يتحرك مع كل تغيّر في حالة المزامنة، فتتحدث بطاقة «الخادم» وحدها بلا إعادة رسم التطبيق.
  final syncTick = ValueNotifier<int>(0);

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    themeId = prefs.getString('themeId') ?? defaultTheme;
    gateNavy = prefs.getBool('gateNavy') ?? false;
    fontStep = (prefs.getInt('fontStep') ?? 0).clamp(0, fontScales.length - 1);
    firstOpenDone = prefs.getBool('firstOpenDone') ?? false;
    paneStep = prefs.getInt('paneStep') ?? 1;
    paneRatio.value = prefs.getDouble('paneRatio');
    windowSize = prefs.getString('windowSize') ?? 'auto';
    officeLogoOnForms = prefs.getBool('officeLogoOnForms') ?? true;
    lastUserId = prefs.getString('lastUserId');
    biometricUserId = prefs.getString('biometricUserId');
    // 1.37: قبلها كانت البصمة مفتاحاً واحداً للهاتف وتفتح آخر من دخل؛ تبقى لصاحبها وقتها.
    if (biometricUserId == null &&
        (prefs.getBool('biometricEnabled') ?? false) &&
        lastUserId != null) {
      biometricUserId = lastUserId;
      await prefs.setString('biometricUserId', lastUserId!);
    }
    _legacyAskedAll = lastUserId == null;
    if ((prefs.getBool('biometricAsked') ?? false) && lastUserId != null) {
      await prefs.setBool('biometricAsked-$lastUserId', true);
    }
    try {
      final raw = prefs.getString('deviceHashes');
      if (raw != null) {
        _deviceHashes = Map<String, String>.from(jsonDecode(raw) as Map);
      }
    } catch (_) {}
    await repo.init();
    repo.onRemoteChange = () => _reloading = _reload();
    repo.onSyncStatus = () => syncTick.value++;
    repo.onGone = _onGone;
    repo.onSignedOut = _onSignedOut;
    _needPassword = (prefs.getStringList('needPassword') ?? const []).toSet();
    repo.onUploaded = _onUploaded;
    repo.onOversize = (c, id) => _done(
      'لم يُرفع سجل لأنه أكبر من المسموح (${kMaxRecordChars ~/ 1000} ألف حرف). قصّر الملاحظات أو النص الطويل فيه ثم احفظه من جديد',
    );
    repo.onUploadFailed = (name) => _done(
      'لم يُرفع «$name» لأنه أكبر من ${kMaxAttachmentBytes ~/ 1048576} ميجا. صغّره أو قسّمه ثم أضفه من جديد',
    );
    repo.onFreshStart = () => _done(
      'بدأ مالك المكتب «بداية جديدة للمكتب»، فمُسحت بيانات العملاء والملفات القديمة من هذا الهاتف',
    );
    repo.onDenied = (n) => _done(
      n == 1
          ? 'رفض الخادم إجراءً لأنه خارج صلاحياتك، ورجع كما كان'
          : 'رفض الخادم $n إجراءات لأنها خارج صلاحياتك، ورجعت كما كانت',
    );
    var data = await repo.loadAll();
    if ((data[Col.members] ?? []).isEmpty) {
      if (repo.isRemote) {
        serverEmpty =
            await repo.probeEmpty() ==
            true; // null = لا اتصال: لا نعرض الإعداد الأول
      } else if (demoMode) {
        await repo.replaceAll(buildDemoData());
        if (trialPw) await prefs.setBool('trialPwFresh', true);
        data = await repo.loadAll();
      }
    }
    _apply(data);
    await _pruneLogLocal();
    _hydratePhotos();
    final sid = prefs.getString('sessionUserId');
    if (sid != null)
      me = members.where((m) => m.id == sid && m.active).firstOrNull;
    if (me != null) {
      _restrict();
      _stampKindTimes();
      repo.setCredentials(me!.phone, me!.passwordHash);
      repo.sync();
    }
    ready = true;
    notifyListeners();
    await autoBackupIfDue();
    if (repo.isRemote) {
      unawaited(dailyChores()); // تنتظر أول مزامنة، فلا تؤخر الفتح
    } else {
      await dailyChores();
    }
    _startTimers();
  }

  Future<void>? _reloading;
  String _choreDay = '';

  /// 1.59: أعمال كل يوم (تنبيهات المواعيد والملخص وتنظيف السلة والإشعارات) بعد وصول بيانات باقي الأجهزة،
  /// فلا يتكرر تنبيه صدر من جهاز آخر ولا تُمسح مستندات ملف استُرجع. بلا إنترنت تصدر التنبيهات وحدها.
  Future<void> dailyChores() async {
    if (me == null) {
      if (!repo.isRemote) await purgeExpiredTrash();
      return;
    }
    _choreDay = dmy(today());
    final fresh = await repo.refresh();
    await _reloading;
    if (me == null) return;
    await generateDailyAlerts();
    await weeklySummaryIfDue();
    final old = notices.where((n) => noticeExpired(n, DateTime.now())).map((n) => n.id).toList();
    if (old.isNotEmpty) {
      notices.removeWhere((n) => old.contains(n.id));
      await repo.removeLocal(Col.notices, old);
    }
    if (fresh) await purgeExpiredTrash();
  }

  /// مؤقتات أثناء فتح التطبيق: النسخة الاحتياطية اليومية 11 مساءً، وقراءة بريد الضرائب كل 10 دقائق.
  Timer? _ticker;
  String? _shownAlert;
  int _ticks = 0;
  void _startTimers() {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) async {
      _ticks++;
      await autoBackupIfDue();
      await weeklySummaryIfDue();
      // 1.59: برنامج مفتوح طول الليل: تنبيهات اليوم الجديد تصدر بلا إغلاق وفتح.
      if (me != null && _choreDay != dmy(today())) await dailyChores();
      if (_ticks % 10 == 0 && canSeeMail && repo.isRemote)
        await fetchMail(quiet: true);
      if (repo.syncAlert != _shownAlert) {
        _shownAlert = repo.syncAlert;
        notifyListeners();
      }
    });
  }

  void _apply(Map<String, List<Map<String, dynamic>>> d) {
    members = (d[Col.members] ?? []).map(Member.fromMap).toList();
    clients = (d[Col.clients] ?? []).map(Client.fromMap).toList();
    files = (d[Col.files] ?? []).map(OfficeFile.fromMap).toList();
    forms = (d[Col.forms] ?? []).map(TaxForm.fromMap).toList();
    returnRecords = (d[Col.returns] ?? []).map(ReturnRecord.fromMap).toList();
    attachments = (d[Col.attachments] ?? []).map(Attachment.fromMap).toList();
    tasks = (d[Col.tasks] ?? []).map(TaskItem.fromMap).toList();
    notices = (d[Col.notices] ?? []).map(AppNotice.fromMap).toList();
    holidays = (d[Col.holidays] ?? []).map(Holiday.fromMap).toList();
    logEntries = (d[Col.log] ?? []).map(LogEntry.fromMap).toList();
    contacts = (d[Col.contacts] ?? []).map(ContactLog.fromMap).toList();
    debts = (d[Col.collections] ?? []).map(DebtCase.fromMap).toList();
    requests = (d[Col.requests] ?? []).map(OfficeRequest.fromMap).toList();
    vaultItems = (d[Col.vault] ?? []).map(VaultItem.fromMap).toList();
    taxLinkRecords = (d[Col.taxLinks] ?? []).map(TaxLink.fromMap).toList();
    reqTpl = {
      for (final x in d[Col.reqTemplates] ?? <Map<String, dynamic>>[])
        '${x['id']}': Map<String, dynamic>.from(x),
    };
    trash = TrashItem.fromRecords(d[Col.trash] ?? [])
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    final settings = {
      for (final s in d[Col.settings] ?? <Map<String, dynamic>>[])
        s['id']: s['value'],
    };
    jobs =
        (settings['jobs'] as List? ??
                ['مدير المكتب', 'محامٍ', 'محاسب', 'موظف إداري', 'موظف'])
            .map((e) => '$e')
            .toList();
    lastFileCode = (settings['lastFileCode'] as num?)?.toInt() ?? 0;
    final savedKinds = settings['formKinds'] as List?;
    kinds = savedKinds == null
        ? defaultFormKinds()
        : savedKinds
              .map((e) => FormKind.fromMap(Map<String, dynamic>.from(e)))
              .toList();
    // تصحيح: نموذج 8 عقاري على ضريبة التصرفات العقارية
    for (final k in kinds) {
      if (!k.custom &&
          k.name == 'نموذج 8 عقاري' &&
          k.taxType == 'الضريبة العقارية')
        k.taxType = 'تصرفات عقارية';
    }
    // 1.15: نموذج 1/8 أُزيل من القائمة (يُسجَّل «قرار لجنة طعن» بدلاً منه). المسجَّل منه سابقاً يبقى كما هو.
    kinds.removeWhere((k) => !k.custom && k.name == kRemovedForm18);
    if (savedKinds != null) {
      // أنواع جديدة أُضيفت في تحديث لاحق ولم تكن محفوظة.
      for (final k in defaultFormKinds()) {
        if (!kinds.any((x) => x.name == k.name && x.category == k.category))
          kinds.add(k);
      }
    }
    // 1.44: أوقات إضافة الأنواع وأرقام صحيفة الطعن (سجل لا تلمسه النسخ الأقدم، فلا يضيع لو كتبت formKinds بدونها).
    kindMeta = {
      for (final e in (settings['formKindsMeta'] as Map? ?? {}).entries)
        '${e.key}': (e.value as num?)?.toInt() ?? 0,
    };
    for (final k in kinds) {
      if (k.custom && k.createdAt <= 0) k.createdAt = kindMeta[k.metaKey] ?? 0;
    }
    deletedNoticeRefs = (settings['deletedNotices'] as List? ?? [])
        .map((e) => '$e')
        .toSet();
    courts = (settings['courts'] as List? ?? [kCourtAdmin, kCourtSupreme])
        .map((e) => '$e')
        .toList();
    bindingBases = (settings['bindingBases'] as List? ?? [])
        .map((e) => '$e')
        .toList();
    clientRoles = (settings['clientRoles'] as List? ?? [])
        .map((e) => '$e')
        .toList();
    mailSender = '${settings['mailSender'] ?? ''}';
    final keep = int.tryParse('${settings['logKeep'] ?? ''}');
    logKeepDays = kLogKeepOptions.contains(keep) ? keep! : kLogKeepDefault;
    logPurge = LogPurgeInfo.fromMap(settings['logPurge']);
    _dropOldLog = logEntries.where(_logExpired).map((e) => e.id).toList();
    logEntries.removeWhere(_logExpired);
    permTemplates = {
      for (final e in (settings['permTemplates'] as Map? ?? {}).entries)
        '${e.key}': normalizePerms((e.value as List? ?? []).map((x) => '$x')),
    };
    mailViewers = (settings['mailViewers'] as List? ?? [])
        .map((e) => '$e')
        .toSet();
    final savedOffices = settings['taxOffices'] as List?;
    taxOffices = savedOffices == null
        ? seedTaxOffices()
        : savedOffices
              .map((e) => TaxOffice.fromMap(Map<String, dynamic>.from(e)))
              .toList();
    // النشاط والعنوان انتقلا من العميل إلى الملف: ننقلهما للملفات القديمة مرة واحدة.
    for (final f in files) {
      final c = f.clientIds.isEmpty
          ? null
          : clients.where((x) => x.id == f.clientIds.first).firstOrNull;
      if (c == null) continue;
      if (f.activity.isEmpty && c.activity.isNotEmpty) f.activity = c.activity;
      if (f.address.isEmpty && c.address.isNotEmpty) f.address = c.address;
    }
  }

  /// 1.44: «الفئة|الاسم» ← وقت الإضافة بساعة الخادم، للأنواع المضافة وأرقام صحيفة الطعن المضافة.
  Map<String, int> kindMeta = {};
  static const kAppealMetaCat = 'appeal';

  int get nowMs => repo.nowMs();

  /// ما بقي من مهلة تعديل اسم النوع أو حذفه (null = الاسم نهائي).
  Duration? kindEditLeftOf(FormKind k) =>
      k.custom ? kindEditLeft(k.createdAt, nowMs) : null;

  /// تعديل اسم النوع المضاف أو حذفه: للمالك ومدير المكتب خلال 24 ساعة من إضافته.
  bool canEditKindName(FormKind k) => canManage && kindEditLeftOf(k) != null;

  /// 1.44: يختم وقت الإضافة للأنواع المضافة قبل هذا التحديث (مهلتها 24 ساعة من الآن)،
  /// ويحفظ الوقت في السجلين. يكتبه المالك أو مدير المكتب فقط (لهما حفظ formKindsMeta).
  Future<void> _stampKindTimes() async {
    if (!canManage) return;
    final now = nowMs;
    var kindsChanged = false, metaChanged = false;
    for (final k in kinds) {
      if (!k.custom) continue;
      if (k.createdAt <= 0) {
        k.createdAt = kindMeta[k.metaKey] ?? now;
        kindsChanged = true;
      }
      if (kindMeta[k.metaKey] != k.createdAt) {
        kindMeta[k.metaKey] = k.createdAt;
        metaChanged = true;
      }
    }
    for (final t in customAppealFormTypes) {
      final key = kindMetaKey(kAppealMetaCat, t);
      final at = _appealTimes[t] ?? kindMeta[key] ?? now;
      if (kindMeta[key] != at) {
        kindMeta[key] = at;
        metaChanged = true;
      }
    }
    if (metaChanged) await _saveKindMeta();
    if (kindsChanged) await saveKinds();
  }

  Future<void> _saveKindMeta() =>
      repo.upsert(Col.settings, {'id': 'formKindsMeta', 'value': kindMeta});

  /// 1.44: تعديل اسم نوع مضاف خلال مهلته. يسري على كل ما سُجّل به (نماذج وقرارات وأحكام)
  /// وعلى أسماء مرفقاتها التي تبدأ بالاسم القديم. يرجع null عند النجاح أو سبب الرفض.
  Future<String?> renameKind(FormKind k, String newName) async {
    var n = newName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty) return 'اكتب الاسم';
    if (k.decision && !n.startsWith('قرار')) n = 'قرار $n';
    if (!canEditKindName(k)) return 'انتهت مهلة تعديل الاسم، فأصبح نهائياً';
    final old = k.name;
    if (n == old) return null;
    if (kinds.any((x) => x != k && x.category == k.category && x.name == n))
      return 'يوجد نوع بنفس الاسم';
    final at = k.createdAt;
    kindMeta.remove(k.metaKey);
    k.name = n;
    String? oldCourt;
    if (k.ruling && k.court.isNotEmpty) {
      oldCourt = k.court;
      k.court = n;
    }
    kindMeta[k.metaKey] = at;
    var recs = 0;
    for (final f in forms) {
      if (f.category != k.category || f.name != old) continue;
      f.name = n;
      if (oldCourt != null && f.court == oldCourt) f.court = n;
      await repo.upsert(Col.forms, f.toMap());
      recs++;
      for (final a in attachments.where((a) => a.formId == f.id)) {
        if (!a.name.startsWith(old)) continue;
        a.name = n + a.name.substring(old.length);
        await repo.upsert(Col.attachments, a.toMap());
      }
    }
    if (oldCourt != null && courts.contains(oldCourt) && !courts.contains(n)) {
      courts[courts.indexOf(oldCourt)] = n;
      await repo.upsert(Col.settings, {'id': 'courts', 'value': courts});
    }
    await _saveKindMeta();
    log('تعديل اسم «$old» إلى «$n»${recs > 0 ? ' في $recs من السجلات' : ''}');
    await saveKinds();
    _done('تم تعديل الاسم');
    return null;
  }

  /// 1.44: حذف نوع مضاف خلال مهلته: يختفي من القائمة، وما سُجّل به يبقى باسمه كما هو.
  Future<String?> deleteKind(FormKind k) async {
    if (!canEditKindName(k)) return 'انتهت مهلة الحذف، فأصبح النوع نهائياً';
    kinds.remove(k);
    kindMeta.remove(k.metaKey);
    await _saveKindMeta();
    log('حذف نوع «${k.name}» من القائمة');
    await saveKinds();
    _done('تم حذف «${k.name}» من القائمة');
    return null;
  }

  /// عدد ما سُجّل بنوع معين (للتنبيه قبل التعديل أو الحذف).
  int recordsOfKind(FormKind k) =>
      forms.where((f) => f.category == k.category && f.name == k.name).length;

  List<FormKind> kindsOf(String category) =>
      kinds.where((k) => k.category == category).toList();

  Future<void> saveKinds() async {
    await repo.upsert(Col.settings, {
      'id': 'formKinds',
      'value': kinds.map((k) => k.toMap()).toList(),
    });
    notifyListeners();
  }

  Future<void> addKind(FormKind k) async {
    if (kinds.any((x) => x.name == k.name && x.category == k.category)) return;
    k.custom = true;
    k.createdAt = nowMs;
    kinds.add(k);
    if (canManage) {
      kindMeta[k.metaKey] = k.createdAt;
      await _saveKindMeta();
    }
    log('إضافة نوع «${k.name}» · مدة الطعن ${daysText(k.days)}');
    await saveKinds();
    _done('تمت إضافة «${k.name}» · تعديل اسمه متاح 24 ساعة');
  }

  Future<void> setKindDays(FormKind k, int days) async {
    k.days = days;
    log('تعديل مدة الطعن لـ«${k.name}» إلى ${daysText(days)}');
    await saveKinds();
    _done('تم حفظ التعديل');
  }

  /// أساس ربط جديد («إضافة جديد»): يُحفظ مشتركاً لكل أنواع الضريبة.
  Future<void> addBindingBasis(String name) async {
    final r = name.trim();
    if (r.isEmpty || kBindingBases.contains(r) || bindingBases.contains(r))
      return;
    bindingBases.add(r);
    await repo.upsert(Col.settings, {
      'id': 'bindingBases',
      'value': bindingBases,
    });
    log('إضافة أساس ربط: $r');
    notifyListeners();
  }

  /// مسمى جديد لصفة العميل («آخر»): يُحفظ ليظهر في القائمة بعد ذلك.
  Future<void> addClientRole(String role) async {
    final r = role.trim();
    if (r.isEmpty || kClientRoles.contains(r) || clientRoles.contains(r))
      return;
    clientRoles.add(r);
    await repo.upsert(Col.settings, {
      'id': 'clientRoles',
      'value': clientRoles,
    });
    log('إضافة صفة عميل: $r');
    notifyListeners();
  }

  // ---------------- دليل المأموريات ----------------
  List<TaxOffice> officesOf(TaxOfficeKind k) =>
      taxOffices.where((o) => o.kind == k).toList()
        ..sort((a, b) => a.sortKey.compareTo(b.sortKey));

  Future<void> _saveOffices() async {
    await repo.upsert(Col.settings, {
      'id': 'taxOffices',
      'value': taxOffices.map((o) => o.toMap()).toList(),
    });
    notifyListeners();
  }

  Future<void> saveTaxOffice(TaxOffice o) async {
    final isNew = !taxOffices.any((x) => x.id == o.id);
    if (isNew) taxOffices.add(o);
    log(
      '${isNew ? 'إضافة' : 'تعديل'} مأمورية: ${o.name} (${taxOfficeKindLabel[o.kind]})',
    );
    await _saveOffices();
    _done(isNew ? 'تم الحفظ' : 'تم حفظ التعديل');
  }

  /// مأمورية باسم جديد من قائمة الملف: تُضاف للدليل لتظهر في المرات التالية.
  Future<void> addOfficeName(String name, TaxOfficeKind k) async {
    final n = name.trim();
    if (n.isEmpty || taxOffices.any((o) => o.kind == k && o.name == n)) return;
    await saveTaxOffice(TaxOffice(id: newId(), name: n, kind: k, custom: true));
  }

  Future<void> deleteTaxOffice(TaxOffice o) async {
    taxOffices.removeWhere((x) => x.id == o.id);
    log('حذف مأمورية من الدليل: ${o.name}');
    await _saveOffices();
    _done('تم حذف المأمورية');
  }

  Future<void> addCourt(String name) async {
    final n = name.trim();
    if (n.isEmpty || courts.contains(n)) return;
    courts.add(n);
    await repo.upsert(Col.settings, {'id': 'courts', 'value': courts});
    notifyListeners();
    _done('تمت إضافة المحكمة');
  }

  Future<void> reload() async {
    _apply(await repo.loadAll());
    if (me != null) {
      me = members.where((m) => m.id == me!.id && m.active).firstOrNull;
      if (me != null) _restrict();
      _stampKindTimes();
    }
    notifyListeners();
  }

  // ---------------- المظهر والإعدادات المحلية ----------------
  Future<void> setFontStep(int step) async {
    fontStep = step.clamp(0, fontScales.length - 1);
    await prefs.setInt('fontStep', fontStep);
    notifyListeners();
  }

  Future<void> setOfficeLogoOnForms(bool on) async {
    officeLogoOnForms = on;
    await prefs.setBool('officeLogoOnForms', on);
    notifyListeners();
  }

  // 1.60 «آخر ما بحثت عنه»: لكل عضو ولكل قسم، على هذا الجهاز وحده بلا مزامنة.
  static const kSearchesKept = 10;
  String _searchKey(String section) => 'searches-${me?.id ?? ''}-$section';

  List<String> searchesOf(String section) => prefs.getStringList(_searchKey(section)) ?? const [];

  Future<void> addSearch(String section, String text) async {
    final q = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (q.isEmpty || me == null) return;
    await prefs.setStringList(_searchKey(section), [q, ...searchesOf(section).where((x) => normSearch(x) != normSearch(q))].take(kSearchesKept).toList());
  }

  Future<void> removeSearch(String section, String text) =>
      prefs.setStringList(_searchKey(section), [for (final x in searchesOf(section)) if (x != text) x]);

  Future<void> clearSearches(String section) => prefs.remove(_searchKey(section));

  Future<void> setTheme(String id) async {
    themeId = id;
    await prefs.setString('themeId', id);
    notifyListeners();
  }

  Future<void> markFirstOpenDone() async {
    firstOpenDone = true;
    await prefs.setBool('firstOpenDone', true);
    await prefs.setInt(
      'onboardedBuild',
      kCurrentRelease.build,
    ); // من رأى الترحيب في هذا الإصدار لا يرى «ما الجديد» له
    notifyListeners();
  }

  /// «ما الجديد»: تظهر لكل عضو مرة واحدة عند أول فتح بعد التحديث.
  int get lastSeenBuild => me == null
      ? kCurrentRelease.build
      : (prefs.getInt('lastSeenBuild-${me!.id}') ??
            prefs.getInt('onboardedBuild') ??
            0);
  bool get showWhatsNew => me != null && lastSeenBuild < kCurrentRelease.build;
  Future<void> markWhatsNewSeen() async {
    if (me == null) return;
    await prefs.setInt('lastSeenBuild-${me!.id}', kCurrentRelease.build);
    notifyListeners();
  }

  Future<void> setBiometric(bool on) async {
    final id = me?.id;
    final was = on ? biometricOtherName : null;
    if (on && id != null) {
      biometricUserId = id;
      await prefs.setString('biometricUserId', id);
    } else if (!on && (id == null || biometricUserId == id)) {
      biometricUserId = null;
      await prefs.remove('biometricUserId');
    }
    await prefs.setBool('biometricEnabled', biometricUserId != null);
    await setBiometricAsked();
    notifyListeners();
    _done(
      !on
          ? 'تم إيقاف الدخول بالبصمة'
          : was != null
          ? 'تم تفعيل الدخول بالبصمة لحسابك، ولم تعد البصمة تفتح حساب «$was» على هذا الهاتف'
          : 'تم تفعيل الدخول بالبصمة',
    );
  }

  /// سؤال «تفعيل البصمة؟» مرة لكل حساب على الهاتف (1.37).
  bool get biometricAsked =>
      me == null ||
      (prefs.getBool('biometricAsked-${me!.id}') ??
          (_legacyAskedAll && (prefs.getBool('biometricAsked') ?? false)));

  /// علامة السؤال القديمة للهاتف كله بلا حساب معروف (بيانات قديمة): تبقى للجميع.
  bool _legacyAskedAll = false;
  Future<void> setBiometricAsked() async {
    if (me != null) await prefs.setBool('biometricAsked-${me!.id}', true);
  }

  // ---------------- الدخول ----------------
  String normalizePhone(String s) {
    var d = s.replaceAll(RegExp(r'[^0-9٠-٩]'), '');
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      d = d.replaceAll(ar[i], '$i');
    }
    if (d.startsWith('20') && d.length == 12) d = '0${d.substring(2)}';
    return d;
  }

  /// النسخة النهائية عند أول تشغيل: لا يوجد أي عضو بعد، فيُنشأ حساب المالك.
  bool get needsSetup => ready && members.isEmpty && serverEmpty;

  /// الخادم بلا أعضاء (أول إعداد). يبقى true دائماً في النسخة المحلية.
  bool serverEmpty = true;

  /// وصول تغييرات من أعضاء آخرين: نعيد بناء الحالة من البيانات المحلية المحدّثة.
  Future<void> _reload() async {
    final data = await repo.loadAll();
    _apply(data);
    await _pruneLogLocal();
    _hydratePhotos();
    await _scrubOtherHashes();
    if (me != null) {
      final id = me!.id;
      me = members.where((m) => m.id == id && m.active).firstOrNull;
      if (me == null) {
        await prefs.remove('sessionUserId');
      } else {
        _restrict();
        _stampKindTimes();
        repo.setCredentials(me!.phone, me!.passwordHash);
        await _rememberDeviceHash(me!); // 1.64: كلمة وصلت من جهاز آخر
      }
    }
    notifyListeners();
  }

  /// اكتمل رفع مرفق كان ينتظر: نسجّل معرّفه على الخادم في سجل المرفق.
  Future<void> _onUploaded(String path, String remoteId) async {
    final mem = members
        .where((x) => x.photoPath == path && x.photoRemoteId.isEmpty)
        .firstOrNull;
    if (mem != null) {
      mem.photoRemoteId = remoteId;
      await repo.upsert(Col.members, mem.toMap());
      notifyListeners();
    }
    for (final j in uploads.where((j) => j.path == path)) {
      j.sub = 'تم الرفع ${relative(DateTime.now())}';
    }
    final a = attachments.where((x) => x.localPath == path).firstOrNull;
    if (a == null) {
      notifyListeners();
      return;
    }
    a.remoteId = remoteId;
    a.uploaded = true;
    await repo.upsert(Col.attachments, a.toMap());
    notifyListeners();
  }

  /// رفع في الخلفية اكتمل قبل تسجيل المرفق: يُلحق معرّفه هنا (1.26).
  Future<void> _catchUpUpload(Attachment a) async {
    if (a.remoteId.isNotEmpty) return;
    final rid = repo.remoteIdOf(a.localPath);
    if (rid == null || rid.isEmpty) return;
    a.remoteId = rid;
    a.uploaded = true;
    await repo.upsert(Col.attachments, a.toMap());
  }

  /// رسم قالب احتاج إعادة لأن رسمة سابقة خرجت مختلفة (حروف ناقصة غالباً)، وتم تداركه (1.26).
  void noteRenderRepaired(String name) =>
      log('تدارك رسم ناقص للطلب «$name» قبل العرض أو الحفظ');

  /// يفتح الملف محلياً، وينزّله من الخادم إن كان مرفوعاً من جهاز آخر.
  Future<String?> ensureAttachment(Attachment a) async {
    final path = await repo.ensureLocal(a.localPath, a.remoteId, a.name);
    if (path != null && path != a.localPath) a.localPath = path;
    return path;
  }

  /// ينشئ حساب المالك الأول ويدخل به. كلمة المرور تُحفظ مجزّأة على الجهاز فقط.
  Future<String?> createOwner({
    required String name,
    required String phone,
    required String password,
  }) async {
    if (members.isNotEmpty) return 'تم إعداد المالك من قبل';
    final n = name.trim();
    final ph = normalizePhone(phone);
    if (n.isEmpty) return 'اكتب اسم المالك';
    if (ph.length != 11) return 'رقم التليفون 11 رقماً بالضبط';
    if (password.length < 6) return 'كلمة المرور 6 خانات على الأقل';
    final m = Member(
      id: 'm1',
      name: n,
      phone: ph,
      passwordHash: hashPassword(password),
      role: Role.owner,
      job: 'المالك',
    );
    members.add(m);
    await repo.upsert(Col.members, m.toMap());
    log('إعداد حساب المالك');
    _startSession(m);
    return null;
  }

  /// الدخول: محلياً أولاً، ثم من الخادم لو الجهاز جديد أو تغيّرت كلمة المرور على جهاز آخر.
  Future<String?> loginAsync(String phone, String password) async {
    final r = await checkLogin(phone, password);
    if (r.$1 != null) return r.$1;
    _startSession(r.$2!);
    return null;
  }

  /// يتحقق من بيانات الدخول دون بدء الجلسة (حتى تظهر علامة النجاح على الزر قبل الانتقال). يرجع (خطأ، العضو).
  Future<(String?, Member?)> checkLogin(String phone, String password) async {
    var r = _findLogin(phone, password);
    if (!repo.isRemote) return r;
    final ph = normalizePhone(phone);
    final h = hashPassword(password);
    // 1.64: كل كلمة مكتوبة يُسأل عنها الخادم إن أمكن، حتى لا تفتح كلمة قديمة غيّرها صاحبها من جهاز آخر.
    // بلا إنترنت تكفي المحفوظة على الجهاز، وكلمة غُيّرت هنا ولم تُرفع لا يعرفها الخادم بعد.
    final viaDevice = r.$1 == null;
    if (viaDevice && repo.passwordPending(ph)) return r;
    final known = members
        .where((x) => normalizePhone(x.phone) == ph && x.active)
        .firstOrNull;
    // 1.39: العضو موجود على الهاتف: تحقق خفيف من الخادم بلا تنزيل، والبيانات تتحدث بعد الفتح
    // في الخلفية. الهاتف الجديد (العضو غير موجود عليه) يحتاج التنزيل الكامل أولاً.
    final a = known != null
        ? await repo.verify(ph, h)
        : await repo.authenticate(ph, h);
    if (a == 'offline') {
      if (viaDevice) return r;
      // صاحب بصمة محفوظة هنا أخطأ في كلمة المرور: لا داعي لطلب الإنترنت.
      if (r.$2 == null && known != null && _deviceHashes.containsKey(known.id))
        return r;
      return (
        'لا يوجد اتصال بالإنترنت. أول دخول لهذا الحساب على هذا الهاتف يحتاج اتصالاً مرة واحدة',
        null,
      );
    }
    if (a == 'locked')
      return ('الحساب مقفل مؤقتاً بعد محاولات خاطئة، حاول بعد 15 دقيقة', null);
    // المحفوظة لا تُمسح: البصمة تفتح بها، ويصل الجهاز بعدها بالجديدة.
    if (a == 'auth') return ('كلمة المرور غير صحيحة', null);
    if (a == 'out') {
      if (known != null) await _lockOut(known);
      return ('كلمة المرور غير صحيحة', null);
    }
    if (a == 'stopped') {
      if (known != null) await _lockOut(known..active = false);
      return ('هذا الحساب موقوف، تواصل مع مالك المكتب', null);
    }
    if (a != null) return viaDevice ? r : _findLogin(phone, password);
    if (known == null) {
      await _reload();
      final n = _findLogin(phone, password);
      if (n.$2 != null) await _passwordGiven(n.$2!.id);
      return n;
    }
    // الخادم قبل كلمة المرور: تصير بصمة هذا الحساب على هاتفه (حتى لو غيّرها من هاتف آخر).
    known.passwordHash = h;
    await repo.upsertLocal(Col.members, known.toMap());
    await _rememberDeviceHash(known);
    await _passwordGiven(known.id);
    return (null, known);
  }

  // ---------------- 1.64: الأجهزة ----------------
  /// حسابات أُخرج منها هذا الجهاز: تلزمها كلمة المرور مرة واحدة، ثم تعود البصمة.
  Set<String> _needPassword = {};
  bool get biometricNeedsPassword {
    final m = biometricUser;
    return m != null && (_needPassword.contains(m.id) || (m.passwordHash.isEmpty && (_deviceHashes[m.id] ?? '').isEmpty));
  }

  Future<void> _passwordGiven(String id) async {
    if (_needPassword.remove(id)) await prefs.setStringList('needPassword', _needPassword.toList());
  }

  /// لا يفتح هذا الجهاز حساب [m] بعدها إلا بكلمة مرور يقبلها الخادم.
  Future<void> _lockOut(Member m) async {
    m.passwordHash = '';
    await repo.upsertLocal(Col.members, m.toMap());
    await _forgetDeviceHash(m.id);
    _needPassword.add(m.id);
    await prefs.setStringList('needPassword', _needPassword.toList());
  }

  /// سبب الخروج يظهر على شاشة الدخول مرة واحدة.
  String? signedOutNote;
  String? takeSignedOutNote() {
    final n = signedOutNote;
    signedOutNote = null;
    return n;
  }

  /// أخرج الخادم هذا الجهاز. ما لم يُرفع يبقى عليه ويُرفع بعد الدخول.
  Future<void> _onSignedOut(String phone, String reason) async {
    final ph = normalizePhone(phone);
    final m = members.where((x) => !x.deleted && normalizePhone(x.phone) == ph).firstOrNull;
    if (m == null) return;
    final open = me?.id == m.id;
    if (open) {
      me = null;
      devices = null;
      signedOutNote = reason == 'stopped'
          ? 'هذا الحساب موقوف، فتم الخروج منه. تواصل مع مالك المكتب'
          : 'تم تسجيل خروج هذا الجهاز من الحساب. ادخل بكلمة المرور الحالية، وما لم يُرفع محفوظ على الجهاز ويُرفع بعد الدخول';
    }
    if (reason == 'stopped') m.active = false;
    await _lockOut(m);
    if (!open) return;
    await prefs.remove('sessionUserId');
    await forgetVaultOnDevice();
    _apply(await repo.loadAll());
    notifyListeners();
    appNavigator.currentState?.popUntil((r) => r.isFirst);
  }

  /// الأجهزة المفتوحة لكل عضو يحق للعضو الحالي رؤية أجهزته (null = لم تُحمَّل).
  Map<String, List<OfficeDevice>>? devices;
  List<OfficeDevice>? devicesOf(String id) => devices?[id];

  /// بعد الاستعادة أو أول تغيير لكلمة مؤقتة: تسأل الرئيسية عن الأجهزة الأخرى بعد فتحها.
  bool askDevices = false;

  bool get devicesReady => !repo.isRemote || repo.serverVersion >= 16;
  bool canSeeDevices(Member m) =>
      me != null && !m.deleted && (m.id == me!.id || isOwner || (can(kDevicesView) && m.role != Role.owner));
  bool canSignOutDevices(Member m) =>
      me != null && !m.deleted && (m.id == me!.id || isOwner || (can(kDevicesOut) && m.role != Role.owner));

  void _setDevices(Map<String, dynamic> r) {
    final shift = DateTime.now().millisecondsSinceEpoch - ((r['now'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch);
    devices = {
      for (final e in (r['devices'] as Map? ?? const {}).entries)
        '${e.key}': [for (final d in e.value as List) OfficeDevice.fromMap(Map<String, dynamic>.from(d as Map), shift)],
    };
    notifyListeners();
  }

  /// يرجع رسالة الخطأ، أو null عند النجاح.
  Future<String?> loadDevices() async {
    final id = me?.id;
    if (id == null) return null;
    if (!repo.isRemote) {
      devices = {id: [OfficeDevice(key: 'me', name: repo.device.name.isEmpty ? 'هذا الجهاز' : repo.device.name, type: repo.device.type, at: DateTime.now(), me: true)]};
      notifyListeners();
      return null;
    }
    final r = await _ask(() => repo.serverCall({'action': 'devices'}));
    if (r.$1 == null && me?.id == id) _setDevices(r.$2);
    return r.$1;
  }

  /// خروج من جهاز [d]، أو من كل أجهزة العضو (ولصاحب الحساب: كلها عدا هذا الجهاز).
  Future<String?> signOutDevices(Member m, {OfficeDevice? d}) async {
    final r = await _ask(() => repo.serverCall({'action': 'deviceOut', 'id': m.id, if (d != null) 'k': d.key else 'all': 1}));
    if (r.$1 == null) _setDevices(r.$2);
    return r.$1;
  }

  /// عدد أجهزة العضو الأخرى المفتوحة بعد رفع كلمة مروره الجديدة؛ null بلا إنترنت.
  Future<int?> otherDevices() async {
    if (!repo.isRemote || !devicesReady) return 0;
    devices = null;
    if (!await repo.refresh()) return null;
    return await loadDevices() == null ? devicesOf(me?.id ?? '')?.where((d) => !d.me).length : null;
  }

  /// يرجع true لو تم الآن، وfalse لو ينتظر اتصال هذا الجهاز.
  Future<bool> signOutOtherDevices() async {
    final id = me?.id;
    if (id == null) return false;
    await repo.signOutOthers(id);
    if (repo.signOutPending) return false;
    await loadDevices();
    return true;
  }

  Future<void> _rememberDeviceHash(Member m) async {
    if (m.passwordHash.isEmpty || _deviceHashes[m.id] == m.passwordHash) return;
    _deviceHashes[m.id] = m.passwordHash;
    await prefs.setString('deviceHashes', jsonEncode(_deviceHashes));
  }

  Future<void> _forgetDeviceHash(String id) async {
    if (_deviceHashes.remove(id) == null) return;
    await prefs.setString('deviceHashes', jsonEncode(_deviceHashes));
  }

  /// بدء الجلسة لعضو تحقق منه checkLogin.
  void startSessionFor(Member m) => _startSession(m);

  (String?, Member?) _findLogin(String phone, String password) {
    final ph = normalizePhone(phone);
    final m = members
        .where((x) => !x.deleted && normalizePhone(x.phone) == ph)
        .firstOrNull;
    if (m == null) return ('رقم التليفون غير مسجل في المكتب', null);
    if (!m.active) return ('هذا الحساب موقوف، تواصل مع مالك المكتب', null);
    final h = hashPassword(password);
    // البصمة في سجل العضو إن وُجدت (الأحدث من الخادم)، وإلا المحفوظة على الهاتف لمن دخل عليه بنفسه.
    final known = m.passwordHash.isNotEmpty
        ? m.passwordHash
        : (_deviceHashes[m.id] ?? '');
    if (known.isEmpty || known != h) return ('كلمة المرور غير صحيحة', null);
    return (null, m);
  }

  String? login(String phone, String password) {
    final r = _findLogin(phone, password);
    if (r.$1 != null) return r.$1;
    _startSession(r.$2!);
    return null;
  }

  Member? get lastUser =>
      members.where((m) => m.id == lastUserId && m.active).firstOrNull;

  void loginAs(Member m) => _startSession(m);

  /// 1.36: بصمة كلمة مرور كل عضو تبقى على هاتفه هو فقط. ما وصل من نسخ قديمة يُمسح من هذا الجهاز
  /// (بلا رفع)، فالدخول بحساب آخر على نفس الهاتف يحتاج اتصالاً بالإنترنت.
  Future<void> _scrubOtherHashes() async {
    final mine = me?.id;
    if (mine == null || !repo.isRemote) return;
    for (final m in members) {
      if (m.id == mine || m.passwordHash.isEmpty) continue;
      m.passwordHash = '';
      await repo.upsertLocal(Col.members, m.toMap());
    }
  }

  void _startSession(Member m) {
    // 1.37: من دخل بالبصمة المحفوظة على الهاتف تعود بصمته لسجله هنا (ولا تُرفع).
    if (m.passwordHash.isEmpty && (_deviceHashes[m.id] ?? '').isNotEmpty) {
      m.passwordHash = _deviceHashes[m.id]!;
      repo.upsertLocal(Col.members, m.toMap());
    }
    _rememberDeviceHash(m);
    emailPrompted = emergencyPrompted = false;
    emergencyPw = null;
    me = m;
    // 1.39: الترحيب يظهر داخل التطبيق بعد فتح الرئيسية، لا على شاشة الدخول.
    final nm = m.name.trim().split(RegExp(r'\s+')).take(2).join(' ');
    pendingWelcome = nm.isEmpty
        ? 'تم تسجيل الدخول بنجاح'
        : 'مرحباً $nm، تم تسجيل الدخول بنجاح';
    _scrubOtherHashes();
    _restrict();
    _stampKindTimes();
    repo.setCredentials(m.phone, m.passwordHash);
    repo.sync();
    _hydratePhotos();
    lastUserId = m.id;
    prefs.setString('lastUserId', m.id);
    prefs.setString('sessionUserId', m.id);
    log('تسجيل دخول');
    notifyListeners();
    unawaited(dailyChores());
    if (canSeeMail && repo.isRemote) fetchMail(quiet: true);
  }

  Future<void> logout() async {
    log('تسجيل خروج');
    repo.endSession();
    await forgetVaultOnDevice();
    me = null;
    devices = null;
    await prefs.remove('sessionUserId');
    // البيانات المخفية عن العضو الخارج ترجع في الذاكرة لمن يدخل بعده (حسب صلاحياته هو).
    _apply(await repo.loadAll());
    notifyListeners();
    _done('تم تسجيل الخروج');
  }

  Future<String?> changePassword(String oldPw, String newPw) async {
    final m = me!;
    if (m.passwordHash != hashPassword(oldPw))
      return 'كلمة المرور الحالية غير صحيحة';
    final weak = weakPassword(newPw, phone: m.phone, owner: m.role == Role.owner);
    if (weak != null) return weak;
    m.passwordHash = hashPassword(newPw);
    m.mustChangePassword = false;
    await repo.upsertMember(m.toMap(), password: true);
    await _rememberDeviceHash(m);
    repo.setCredentials(m.phone, m.passwordHash);
    repo.sync();
    log('تغيير كلمة المرور');
    notifyListeners();
    return null;
  }

  // ---------------- كلمات مرور التجريبية ----------------
  bool _trialPwLater = false;

  /// لم تُوضع كلمة المرور الخاصة بعد: تُطلب عند كل فتح حتى تُوضع، ثم لا تعود.
  bool get trialPwPending => trialPw && ready && members.isNotEmpty && !(prefs.getBool('trialPwDone') ?? false);

  /// بدأت ببيانات الأمثلة الآن: لا كلمة سابقة لأحد، فلا إثبات هوية ولا تأجيل.
  bool get trialPwFresh => trialPwPending && (prefs.getBool('trialPwFresh') ?? false);
  bool get askTrialPw => trialPwFresh || (trialPwPending && me != null && !_trialPwLater);
  void trialPwLater() {
    _trialPwLater = true;
    notifyListeners();
  }

  Iterable<Member> get trialOwners => members.where((m) => m.role == Role.owner && m.active);

  /// هل تكفي البصمة إثباتاً؟ نعم لو فعّلها المالك على هذا الهاتف.
  bool get trialPwByBiometric => !isDesktop && trialOwners.any((m) => m.id == biometricUserId);

  /// يضع كلمة واحدة على كل الحسابات فتقف كل الكلمات السابقة. [current] كلمة المالك الحالية، أو [verified] بعد بصمته.
  Future<String?> setTrialPassword(String current, String pw, {bool verified = false}) async {
    if (!trialPwPending) return 'تم وضع كلمة المرور من قبل';
    final owner = trialOwners.firstOrNull;
    if (owner == null) return 'لا يوجد حساب مالك';
    if (!trialPwFresh && !(verified && trialPwByBiometric)) {
      final h = hashPassword(current);
      if (!trialOwners.any((m) => (m.passwordHash.isNotEmpty ? m.passwordHash : _deviceHashes[m.id]) == h)) return 'كلمة مرور المالك الحالية غير صحيحة';
    }
    final h = hashPassword(pw);
    for (final m in members) {
      final weak = weakPassword(pw, phone: m.phone, owner: true);
      if (weak != null) return weak;
      if (m.passwordHash == h) return 'هذه كلمة مستخدمة الآن، اختر كلمة جديدة';
    }
    final all = (await repo.loadAll())[Col.members] ?? [];
    await repo.upsertMany(Col.members, [
      for (final m in all)
        if (m['deleted'] != true) {...m, 'passwordHash': h, 'mustChangePassword': false},
    ]);
    for (final m in members.where((m) => !m.deleted)) {
      m.passwordHash = h;
      m.mustChangePassword = false;
    }
    _deviceHashes = {if (me != null) me!.id: h};
    await prefs.setString('deviceHashes', jsonEncode(_deviceHashes));
    await prefs.setBool('trialPwDone', true);
    await prefs.remove('trialPwFresh');
    log('وضع كلمة مرور خاصة لحسابات التجريبية');
    me == null ? _startSession(owner) : notifyListeners();
    return null;
  }

  bool get canManage => me?.canManage ?? false;
  bool get isOwner => me?.role == Role.owner;

  // ---------------- السجل ----------------
  /// 1.43: سجل انتهت مدته (أقدم من مدة الاحتفاظ) أو سبق آخر حذف يدوي للسجل كله.
  bool _logExpired(LogEntry e) {
    final cut = DateTime.now().subtract(Duration(days: logKeepDays));
    if (e.at.isBefore(cut)) return true;
    // هامش دقيقتين لفرق ساعة الهاتف عن ساعة الخادم، حتى لا يختفي ما سُجّل بعد الحذف مباشرة.
    final m = logPurge.manualAt;
    return m != null && e.at.isBefore(m.subtract(const Duration(minutes: 2)));
  }

  List<String> _dropOldLog = const [];

  /// 1.43: يحذف من هذا الهاتف ما انتهت مدته من سجل النظام (الخادم يحذفه من عنده أيضاً).
  Future<void> _pruneLogLocal() async {
    final more = logEntries.where(_logExpired).map((e) => e.id).toList();
    if (more.isNotEmpty) logEntries.removeWhere(_logExpired);
    final ids = {..._dropOldLog, ...more};
    _dropOldLog = const [];
    if (ids.isNotEmpty) await repo.removeLocal(Col.log, ids);
  }

  /// 1.43: المالك يختار مدة الاحتفاظ بسجل النظام.
  Future<void> setLogKeepDays(int days) async {
    if (!isOwner || !kLogKeepOptions.contains(days) || days == logKeepDays)
      return;
    logKeepDays = days;
    await repo.upsert(Col.settings, {'id': 'logKeep', 'value': days});
    log('تعديل مدة الاحتفاظ بسجل النظام إلى ${daysText(days)}');
    await _pruneLogLocal();
    notifyListeners();
    _done('سجل النظام يحتفظ بآخر ${daysText(days)}');
  }

  /// 1.43: حذف سجل النظام كله من الخادم ومن هذا الهاتف (المالك وحده). يرجع null عند النجاح أو رسالة.
  Future<String?> clearSystemLog() async {
    if (!isOwner) return 'حذف سجل النظام للمالك فقط';
    final n = logEntries.length;
    if (repo.isRemote) {
      try {
        final r = await repo.serverCall({'action': 'clearLog', 'n': n});
        logPurge = LogPurgeInfo.fromMap(r['logPurge']);
      } on SyncException catch (e) {
        if (e.code == 'offline')
          return 'لا يوجد اتصال بالإنترنت، فلم يُحذف شيء. حاول وأنت متصل';
        return 'رفض الخادم الحذف، فلم يُحذف شيء';
      }
    } else {
      logPurge = LogPurgeInfo(
        manualAt: DateTime.now(),
        manualBy: me!.id,
        manualCount: n,
        autoAt: logPurge.autoAt,
        autoCount: logPurge.autoCount,
      );
      await repo.upsert(Col.settings, {
        'id': 'logPurge',
        'value': logPurge.toMap(),
      });
    }
    final ids = logEntries.map((e) => e.id).toList();
    logEntries.clear();
    await repo.removeLocal(Col.log, ids);
    notifyListeners();
    return null;
  }

  void log(String action) {
    if (me == null) return;
    final e = LogEntry(id: newId(), userId: me!.id, action: action);
    logEntries.insert(0, e);
    if (logEntries.length > 1500)
      logEntries.removeRange(1500, logEntries.length);
    repo.upsert(Col.log, e.toMap());
  }

  // ---------------- استعلامات ----------------
  Member? member(String? id) => members.where((m) => m.id == id).firstOrNull;
  Client? client(String? id) => clients.where((c) => c.id == id).firstOrNull;
  OfficeFile? file(String? id) => files.where((f) => f.id == id).firstOrNull;
  /// 1.58: أعضاء المكتب الحاليون (المفعّل والموقوف)، بلا المحذوف نهائياً.
  List<Member> get officeMembers => members.where((m) => !m.deleted).toList();
  List<Member> get activeMembers => members.where((m) => m.active).toList();
  List<Member> get managers =>
      members.where((m) => m.active && m.canManage).toList();

  // ---------------- الصلاحيات (1.19) ----------------
  /// صلاحيات العضو الحالي الفعلية.
  Set<String> get myPerms => me == null ? <String>{} : effectivePerms(me!);
  bool can(String key) => me != null && (isOwner || myPerms.contains(key));
  bool canAny(Iterable<String> keys) => keys.any(can);

  /// المالك يعدّل صلاحيات الجميع عدا نفسه، ومدير المكتب يعدّل صلاحيات الأعضاء (لا المالك ولا مدير آخر
  /// ولا نفسه) إذا كان له «إدارة الصلاحيات» (1.43).
  bool canEditPermsOf(Member m) {
    if (me == null || m.deleted || m.role == Role.owner) return false;
    if (isOwner) return true;
    return canManage && can(kTeamPerms) && m.role == Role.staff;
  }

  /// 1.43: إدارة صلاحيات الأعضاء وقوالب الوظائف (المالك، أو المدير بـ«إدارة الصلاحيات»).
  bool get canManagePerms => isOwner || (canManage && can(kTeamPerms));

  /// 1.43: إضافة عضو (المالك، أو المدير بـ«إضافة عضو وتعديل بياناته»).
  bool get canAddMembers => isOwner || (canManage && can(kTeamAdd));

  /// 1.43: تعديل بيانات العضو [m] (الاسم والرقم وكلمة المرور والوظيفة): المالك، والعضو لبياناته هو،
  /// والمدير لعضو (لا مالك ولا مدير) إذا كان له «إضافة عضو وتعديل بياناته».
  bool canEditMemberData(Member m) {
    if (me == null || m.deleted) return false;
    if (isOwner) return true;
    if (m.id == me!.id) return true;
    return canManage && can(kTeamAdd) && m.role == Role.staff;
  }

  /// 1.43: إيقاف العضو [m] أو تفعيله: المالك، والمدير لعضو إذا كان له «إيقاف عضو وتفعيله».
  bool canStopMember(Member m) {
    if (me == null || m.deleted || m.role == Role.owner || m.id == me!.id)
      return false;
    if (isOwner) return true;
    return canManage && can(kTeamStop) && m.role == Role.staff;
  }

  /// 1.58: حذف العضو [m] نهائياً: المالك، والمدير لعضو (لا مالك ولا مدير) إذا منحه المالك «حذف عضو نهائياً».
  bool canDeleteMember(Member m) {
    if (me == null || m.deleted || m.role == Role.owner || m.id == me!.id)
      return false;
    if (isOwner) return true;
    return canManage && can(kTeamDelete) && m.role == Role.staff;
  }

  /// 1.58: حُذف العضو الحالي نهائياً من جهاز آخر: يخرج من التطبيق، ولا يدخل به من هذا الجهاز بعدها.
  Future<void> _onGone() async {
    final m = me;
    if (m == null) return;
    me = null;
    repo.setCredentials(null, null);
    final gone = m.asDeleted();
    await repo.upsertLocal(Col.members, gone.toMap());
    await prefs.remove('sessionUserId');
    await _forgetDeviceHash(m.id);
    if (biometricUserId == m.id) {
      biometricUserId = null;
      await prefs.remove('biometricUserId');
      await prefs.setBool('biometricEnabled', false);
    }
    await forgetVaultOnDevice();
    _apply(await repo.loadAll());
    notifyListeners();
    appNavigator.currentState?.popUntil((r) => r.isFirst);
    _done('حُذف هذا الحساب من المكتب، فتم الخروج منه');
  }

  /// مهام العضو التي لم تُنجز بعد (لتنبيه الحذف).
  int openTasksOfMember(String id) => tasks
      .where((t) => t.assigneeId == id && t.status != TaskStatus.done)
      .length;

  /// 1.58: يحذف العضو نهائياً ويبقى اسمه فقط بجانب أعماله. السجل لا يُمحى لأن الأعمال تقرأ الاسم منه.
  Future<bool> deleteMember(Member m) async {
    if (!canDeleteMember(m)) return false;
    final photo = m.photoPath ?? '';
    final photoRid = m.photoRemoteId;
    final gone = m.asDeleted();
    final i = members.indexWhere((x) => x.id == m.id);
    if (i < 0) return false;
    members[i] = gone;
    await repo.upsert(Col.members, gone.toMap());
    log('حذف عضو نهائياً: ${gone.name}');
    await _forgetDeviceHash(gone.id);
    notifyListeners();
    _done('تم حذف ${gone.name}، وأعماله باقية باسمه');
    if (photo.isNotEmpty || photoRid.isNotEmpty) {
      repo
          .deleteFile(photo, remoteId: photoRid.isEmpty ? null : photoRid)
          .catchError((_) {});
    }
    return true;
  }

  /// 1.43: هل يفتح [m] من «أعضاء المكتب» للتعديل؟
  bool canOpenMember(Member m) =>
      canEditMemberData(m) || canStopMember(m) || canDeleteMember(m);

  /// 1.43: مدير المكتب لا يمنح صلاحية لا يملكها ولا يسحب ما لا يملكه: تبقى هذه كما كانت للعضو.
  Set<String> fitPerms(Set<String> wanted, Set<String> before) {
    if (isOwner) return normalizePerms(wanted);
    // المدير لا يمنح «إدارة الأعضاء» أصلاً، ومنها الحذف النهائي.
    final mine = myPerms;
    return normalizePerms({
      ...wanted.where(mine.contains),
      ...before.where((k) => !mine.contains(k)),
    })..removeWhere(isManagerPerm);
  }

  /// جعل الملف سرياً واختيار من يراه: المالك ومدير المكتب.
  bool get canSetConfidential => canManage;

  /// الملف السري: المالك ومدير المكتب دائماً، ومن اختاره المالك أو المدير.
  /// ملف سري من قبل 1.19 بلا قائمة: يراه أيضاً من عنده مهمة عليه، كما كان.
  bool canSeeFile(OfficeFile f) {
    if (me == null) return false;
    if (!can('${fileSection(f.kind)}.view')) return false;
    if (!f.confidential || canManage) return true;
    if (f.viewersSet) return f.viewers.contains(me!.id);
    return tasks.any((t) => t.fileId == f.id && t.assigneeId == me!.id);
  }

  /// هل يرى العضو [m] الملف؟ (لاختيار من تُسند إليه مهمة على ملف سري).
  bool memberSeesFile(Member m, OfficeFile f) {
    if (!effectivePerms(m).contains('${fileSection(f.kind)}.view'))
      return false;
    if (!f.confidential || m.canManage) return true;
    if (f.viewersSet) return f.viewers.contains(m.id);
    return tasks.any((t) => t.fileId == f.id && t.assigneeId == m.id);
  }

  bool _canSeeAttachment(Attachment a, Set<String> taskIds) {
    if (a.fileId == kLibraryId) return can('library.view');
    if (a.fileId == kNoFileId)
      return a.taskId.isEmpty || taskIds.contains(a.taskId);
    return can(a.isPoa ? 'poa.view' : 'docs.view');
  }

  /// يُخفي من الذاكرة كل ما لا يحق للعضو الحالي رؤيته، فلا يظهر في أي قائمة أو بحث أو مواعيد
  /// أو إشعارات أو تصدير. الخادم نفسه لا يرسل الملفات السرية لغير المسموح لهم.
  void _restrict() {
    if (me == null || isOwner) return;
    final hidden = files.where((f) => !canSeeFile(f)).map((f) => f.id).toSet();
    files.removeWhere((f) => hidden.contains(f.id));
    final goneForms = forms
        .where(
          (x) =>
              hidden.contains(x.fileId) ||
              !can('${formSection(x.category)}.view'),
        )
        .map((x) => x.id)
        .toSet();
    forms.removeWhere((x) => goneForms.contains(x.id));
    returnRecords.removeWhere((x) => hidden.contains(x.fileId));
    final goneDebts = debts
        .where((x) => hidden.contains(x.fileId) || !can('collection.view'))
        .map((x) => x.id)
        .toSet();
    debts.removeWhere((x) => goneDebts.contains(x.id));
    requests.removeWhere(
      (x) => hidden.contains(x.fileId) || !can('requests.view'),
    );
    final goneTasks = tasks
        .where((t) => t.fileId != null && hidden.contains(t.fileId))
        .map((t) => t.id)
        .toSet();
    tasks.removeWhere((t) => goneTasks.contains(t.id));
    final taskIds = tasks.map((t) => t.id).toSet();
    attachments.removeWhere(
      (a) => hidden.contains(a.fileId) || !_canSeeAttachment(a, taskIds),
    );
    notices.removeWhere((n) {
      final r = n.ref;
      if (r.startsWith('form:')) return goneForms.contains(r.substring(5));
      if (r.startsWith('task:')) return goneTasks.contains(r.substring(5));
      if (r.startsWith('file:')) return hidden.contains(r.substring(5));
      if (r.startsWith('inst:')) return goneDebts.contains(r.split(':')[1]);
      return false;
    });
    trash.removeWhere((x) {
      if (x.kind != 'file') return false;
      try {
        return !canSeeFile(OfficeFile.fromMap(x.data));
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> setMemberPerms(Member m, Set<String> perms) async {
    if (!canEditPermsOf(m)) return;
    m.perms = storedPerms(m, fitPerms(perms, effectivePerms(m)));
    await repo.upsert(Col.members, m.toMap());
    log('تعديل صلاحيات ${m.name}');
    // 1.43 (قراره): الإشعار يقول إن الصلاحيات عُدّلت فقط، بلا بيان لما تغيّر.
    await _notify(
      m.id,
      'doc',
      'تم تعديل صلاحياتك',
      'عدّل ${me?.name ?? ''} صلاحياتك في التطبيق.',
      'perms:${m.id}',
    );
    notifyListeners();
    _done('تم حفظ صلاحيات ${m.name}');
  }

  /// قالب الوظيفة كما هو الآن (المعدّل أو الافتراضي).
  /// 1.58: «حذف عضو نهائياً» لا تأتي من قالب: المالك يمنحها لمدير باسمه.
  Set<String> templateOf(String job) =>
      templateFor(job, permTemplates)..removeWhere(isOwnerGrant);

  Future<void> setPermTemplate(String job, Set<String> perms) async {
    if (!canManagePerms) return;
    // قالب «مدير المكتب» للمالك وحده، لأن المالك وحده يضيف المديرين.
    if (!isOwner && job.trim() == 'مدير المكتب') return;
    permTemplates[job] = fitPerms(perms, templateOf(job));
    await repo.upsert(Col.settings, {
      'id': 'permTemplates',
      'value': {
        for (final e in permTemplates.entries)
          e.key: (e.value.toList()..sort()),
      },
    });
    log('تعديل قالب صلاحيات وظيفة: $job');
    notifyListeners();
    _done('تم حفظ قالب $job');
  }

  /// تطبيق قالب الوظيفة على كل أعضائها الذين يحق للعضو الحالي تعديل صلاحياتهم.
  Future<int> applyTemplateToJob(String job) async {
    var n = 0;
    for (final m in activeMembers.where(
      (m) => m.job.trim() == job.trim() && canEditPermsOf(m),
    )) {
      final cur = effectivePerms(m);
      m.perms = storedPerms(
        m,
        fitPerms({
          ...templateOf(job),
          ...cur.where(isOwnerGrant),
        }, cur),
      );
      await repo.upsert(Col.members, m.toMap());
      n++;
    }
    log('تطبيق قالب $job على $n');
    notifyListeners();
    _done('تم تطبيق القالب على $n');
    return n;
  }

  /// جعل الملف سرياً (أو إلغاؤه) واختيار من يراه.
  Future<void> setFileConfidential(
    OfficeFile f,
    bool on,
    Set<String> viewers,
  ) async {
    if (!canSetConfidential) return;
    f.confidential = on;
    f.viewers = on ? (viewers.toList()..sort()) : [];
    f.viewersSet = true;
    await repo.upsert(Col.files, f.toMap());
    log(
      on ? 'جعل الملف ${f.codeLabel} سرياً' : 'إلغاء سرية الملف ${f.codeLabel}',
    );
    notifyListeners();
    _done(on ? 'تم حفظ سرية الملف' : 'الملف لم يعد سرياً');
  }

  List<OfficeFile> get visibleFiles =>
      files.where(canSeeFile).toList()
        ..sort((a, b) => b.code.compareTo(a.code));

  /// الممولون المسجلون المطابقون لما يُكتب (1.26): رقم التسجيل من رقمين فأكثر (يبدأ به أولاً
  /// ثم يحويه)، أو أي جزء من الاسم بنفس تطبيع البحث (الهمزات والتاء المربوطة والياء).
  /// الملفات السرية لا تظهر لمن لا يراها.
  List<OfficeFile> taxpayerMatches(
    String text, {
    bool byReg = false,
    String? excludeId,
    int limit = 4,
  }) {
    final pool = visibleFiles.where((f) => f.isTax && f.id != excludeId);
    if (byReg) {
      final dg = normSearch(text).replaceAll(RegExp(r'[^0-9]'), '');
      if (dg.length < 2) return [];
      final starts = pool.where((f) => f.regNo.startsWith(dg));
      final inside = pool.where(
        (f) => !f.regNo.startsWith(dg) && f.regNo.contains(dg),
      );
      return [...starts, ...inside].take(limit).toList();
    }
    final q = normSearch(text);
    if (q.length < 2) return [];
    final parts = q.split(' ').where((x) => x.isNotEmpty).toList();
    return pool
        .where((f) {
          final t = normSearch(f.title);
          return parts.every(t.contains);
        })
        .take(limit)
        .toList();
  }

  List<OfficeFile> filesOfClient(String clientId) =>
      visibleFiles.where((f) => f.clientIds.contains(clientId)).toList();
  String clientNames(OfficeFile f) =>
      f.clientIds.map((id) => client(id)?.name).whereType<String>().join('، ');

  /// أكبر رقم ملف استُخدم في المكتب، حتى لو حُذف ملفه، فلا يتكرر رقم ولا يدخل ملف مكان آخر.
  int lastFileCode = 0;
  int get nextFileCode =>
      [
        lastFileCode,
        ...files.map((f) => f.code),
      ].reduce((a, b) => a > b ? a : b) +
      1;

  Future<void> _bumpFileCode(int code) async {
    if (code <= lastFileCode) return;
    lastFileCode = code;
    await repo.upsert(Col.settings, {'id': 'lastFileCode', 'value': code});
  }

  /// الإجراءات غير المنتهية التي تمنع نقل الملف إلى الأرشيف.
  List<ArchiveBlocker> archiveBlockers(OfficeFile f) {
    final t = today();
    final out = <ArchiveBlocker>[];
    for (final x in tasks.where(
      (x) => x.fileId == f.id && x.status != TaskStatus.done,
    )) {
      out.add(
        ArchiveBlocker(
          ArchiveBlockKind.task,
          'مهمة مفتوحة: ${x.title}',
          '${member(x.assigneeId)?.name ?? ''} · ${x.status == TaskStatus.doing ? 'جاري التنفيذ' : 'جديدة'}',
          x.id,
        ),
      );
    }
    for (final x in forms.where(
      (x) => x.fileId == f.id && !x.done && x.appealable,
    )) {
      final d = formDue(x).effective;
      if (d.isBefore(t)) continue;
      out.add(
        ArchiveBlocker(
          ArchiveBlockKind.form,
          '${x.name}${x.taxType.isNotEmpty ? ' · ${x.taxType}' : ''}',
          '${x.isExam ? 'المهلة جارية' : 'ميعاد الطعن جارٍ'} حتى ${d.day}/${d.month}/${d.year}',
          x.id,
        ),
      );
    }
    for (final x in upcomingExams.where((x) => x.fileId == f.id)) {
      final d = x.examDate!;
      out.add(
        ArchiveBlocker(
          ArchiveBlockKind.form,
          '${x.name}${x.taxType.isNotEmpty ? ' · ${x.taxType}' : ''}',
          'موعد الفحص ${d.day}/${d.month}/${d.year}',
          x.id,
        ),
      );
    }
    for (final x in upcomingHearings.where((x) => x.fileId == f.id)) {
      final d = x.suitHearing!;
      out.add(
        ArchiveBlocker(
          ArchiveBlockKind.form,
          hearingTitle(x),
          'الجلسة ${d.day}/${d.month}/${d.year}',
          x.id,
        ),
      );
    }
    if (f.isTax) {
      for (final r in returnsOf(
        f,
        addDays(t, -(lateWindowDays + 5)),
        addDays(t, -1),
      ).where(isLateReturn)) {
        out.add(
          ArchiveBlocker(
            ArchiveBlockKind.ret,
            'إقرار لم يُقدَّم: ${r.title}',
            'كان آخر ميعاده ${r.effectiveDue.day}/${r.effectiveDue.month}/${r.effectiveDue.year}',
            r.key,
          ),
        );
      }
    }
    return out;
  }

  Future<void> archiveFile(OfficeFile f, bool on) async {
    f.closed = on;
    f.archivedAt = on ? DateTime.now() : null;
    f.archivedBy = on ? (me?.id ?? '') : '';
    log(
      '${on ? 'نقل إلى الأرشيف' : 'إرجاع من الأرشيف'}: ملف ${f.codeLabel} ${f.title}',
    );
    notifyListeners();
    await repo.upsert(Col.files, f.toMap());
  }

  /// يُحسب مرة، ويُعاد حسابه لو تغيّرت الإجازات المسجلة أو السنة.
  HolidayCalendar get calendar {
    final key = Object.hash(today().year, Object.hashAll([for (final h in holidays) Object.hash(h.date, h.name)]));
    if (_calendar case final c? when key == _calendarKey) return c;
    _calendarKey = key;
    return _calendar = HolidayCalendar(holidays.map((h) => h.date), expected: pendingExpected(holidays).expand((e) => e.dates));
  }

  HolidayCalendar? _calendar;
  int? _calendarKey;

  Due formDue(TaxForm f) {
    final base = calendar.fromNotice(f.noticeDate, f.days);
    if (f.manualDue != null)
      return Due(
        original: base.original,
        effective: dayOnly(f.manualDue!),
        alert: base.alert,
        expected: base.expected,
      );
    return base;
  }

  List<TaxForm> get openForms {
    final ids = visibleFiles.where((f) => !f.archived).map((f) => f.id).toSet();
    return forms
        .where((f) => !f.done && f.appealable && ids.contains(f.fileId))
        .toList()
      ..sort((a, b) => formDue(a).effective.compareTo(formDue(b).effective));
  }

  /// نماذج 4 فحص التي لم يمر موعد فحصها ولم يُسجَّل أنه تم.
  List<TaxForm> get upcomingExams {
    final ids = visibleFiles.where((f) => !f.archived).map((f) => f.id).toSet();
    return forms
        .where(
          (f) =>
              f.isExam &&
              f.examNotice &&
              !f.done &&
              f.examDate != null &&
              !dayOnly(f.examDate!).isBefore(today()) &&
              ids.contains(f.fileId),
        )
        .toList()
      ..sort((a, b) => a.examDate!.compareTo(b.examDate!));
  }

  /// جلسات الدعاوى المقامة طعناً على قرارات لجان الطعن، التي لم يمر موعدها.
  List<TaxForm> get upcomingHearings {
    final ids = visibleFiles.where((f) => !f.archived).map((f) => f.id).toSet();
    return forms
        .where(
          (f) =>
              f.suitOnAppeal &&
              f.done &&
              f.suitHearing != null &&
              !dayOnly(f.suitHearing!).isBefore(today()) &&
              ids.contains(f.fileId),
        )
        .toList()
      ..sort((a, b) => a.suitHearing!.compareTo(b.suitHearing!));
  }

  /// عنوان جلسة الدعوى: رقمها وسنتها والمحكمة والدائرة إن وُجدت.
  String hearingTitle(TaxForm f) => [
    'جلسة الدعوى${f.suitNo.isNotEmpty ? ' ${f.suitNo}' : ''}${f.suitYear.isNotEmpty ? ' لسنة ${f.suitYear} ق' : ''}',
    if (f.suitCourt.isNotEmpty) f.suitCourt,
    if (f.suitCircuit.isNotEmpty) 'الدائرة ${f.suitCircuit}',
  ].join(' · ');

  List<ReturnDue> returnsOf(OfficeFile f, DateTime from, DateTime to) {
    if (!can('returns.view')) return [];
    final list = generateReturns(f, calendar, from, to, law6Applied: f.law6 ? law6AppliedOn(f, requests) : null, law6Accepted: f.law6 && law6StatusOf(f, requests) == ReqStatus.accepted);
    for (final r in list) {
      r.record = returnRecords
          .where((x) => x.fileId == f.id && x.key == r.key)
          .firstOrNull;
    }
    return list;
  }

  List<ReturnDue> allReturns(DateTime from, DateTime to) {
    if (!can('returns.view')) return [];
    final out = <ReturnDue>[];
    for (final f in visibleFiles) {
      out.addAll(returnsOf(f, from, to));
    }
    out.sort((a, b) => a.effectiveDue.compareTo(b.effectiveDue));
    return out;
  }

  /// إقرارات آخر ميعادها في الشهر الحالي.
  List<ReturnDue> get returnsThisMonth {
    final t = today();
    return allReturns(
      DateTime(t.year, t.month, 1),
      lastDayOfMonth(t.year, t.month),
    );
  }

  /// نافذة المتأخرات: إقرارات فات ميعادها خلال آخر 75 يوماً ولم تُقدَّم، وبعد فتح الملف.
  static const lateWindowDays = 75;
  bool isLateReturn(ReturnDue r) {
    final t = today();
    return !r.submitted &&
        r.effectiveDue.isBefore(t) &&
        !r.effectiveDue.isBefore(
          addDays(t, -lateWindowDays),
        ) &&
        !r.effectiveDue.isBefore(
          addDays(dayOnly(r.file.createdAt), -lateWindowDays),
        );
  }

  List<ReturnDue> get lateReturns {
    final t = today();
    return allReturns(
      addDays(t, -(lateWindowDays + 5)),
      addDays(t, -1),
    ).where(isLateReturn).toList();
  }

  List<TaskItem> get myTasks =>
      tasks.where((t) => t.assigneeId == me?.id).toList()
        ..sort((a, b) => a.due.compareTo(b.due));
  List<TaskItem> get assignedTasks =>
      tasks.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  List<AppNotice> get myNotices =>
      notices.where((n) => n.userId == me?.id).toList()
        ..sort((a, b) => b.at.compareTo(a.at));
  int get unreadCount => myNotices.where((n) => !n.read).length;

  /// المواعيد القريبة للرئيسية: النماذج والقرارات والجلسات القانونية.
  List<
    ({
      String title,
      String sub,
      DateTime due,
      int total,
      String fileId,
      String? formId,
      bool alert,
      DateTime original,
    })
  >
  upcoming() {
    final out =
        <
          ({
            String title,
            String sub,
            DateTime due,
            int total,
            String fileId,
            String? formId,
            bool alert,
            DateTime original,
          })
        >[];
    for (final f in openForms) {
      final d = formDue(f);
      final file = this.file(f.fileId);
      out.add((
        title: f.isExam
            ? 'آخر يوم في مهلة ${f.name}${f.examNotice ? ' (طلب موعد آخر)' : ' (تجهيز المستندات)'}'
            : f.isRuling
            ? 'آخر ميعاد للطعن على ${f.name}${f.court.isNotEmpty ? ' · ${f.court}' : ''}'
            : f.isDecision
            ? '${f.name} · ${f.taxType}'
            : 'آخر ميعاد للطعن على ${f.name}',
        sub: 'ملف ${file?.codeLabel} · ${file?.title}',
        due: d.effective,
        total: f.days,
        fileId: f.fileId,
        formId: f.id,
        alert: d.alert,
        original: d.original,
      ));
    }
    // موعد الفحص نفسه (نموذج 4) يظهر في المواعيد إلى أن يمر أو يُسجَّل «تم الفحص».
    for (final f in upcomingExams) {
      final file = this.file(f.fileId);
      out.add((
        title:
            'موعد الفحص ${f.examMode} · ${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
        sub: 'ملف ${file?.codeLabel} · ${file?.title}',
        due: dayOnly(f.examDate!),
        total: 30,
        fileId: f.fileId,
        formId: f.id,
        alert: false,
        original: dayOnly(f.examDate!),
      ));
    }
    for (final f in upcomingHearings) {
      final file = this.file(f.fileId);
      final h = dayOnly(f.suitHearing!);
      out.add((
        title: '${hearingTitle(f)} (طعن على ${f.name})',
        sub: 'ملف ${file?.codeLabel} · ${file?.title}',
        due: h,
        total: 30,
        fileId: f.fileId,
        formId: f.id,
        alert: false,
        original: h,
      ));
    }
    for (final f in visibleFiles.where((f) => !f.isTax && !f.closed)) {
      final s = f.legalFields.entries
          .where((e) => e.key == 'الجلسة القادمة' || e.key == 'الميعاد القادم')
          .map((e) => DateTime.tryParse(e.value))
          .whereType<DateTime>()
          .firstOrNull;
      if (s != null && !s.isBefore(today()))
        out.add((
          title:
              '${f.legalFields.containsKey('الجلسة القادمة') ? 'جلسة' : 'ميعاد'} ${f.legalType}',
          sub: 'ملف ${f.codeLabel} · ${f.title}',
          due: s,
          total: 30,
          fileId: f.id,
          formId: null,
          alert: false,
          original: s,
        ));
    }
    out.sort((a, b) => a.due.compareTo(b.due));
    return out;
  }

  // ---------------- الحفظ ----------------
  Future<void> saveClient(Client c) async {
    final isNew = !clients.any((x) => x.id == c.id);
    if (isNew) clients.add(c);
    await repo.upsert(Col.clients, c.toMap());
    log('${isNew ? 'إضافة' : 'تعديل'} عميل: ${c.name}');
    notifyListeners();
    _done(isNew ? 'تم الحفظ' : 'تم حفظ التعديل');
  }

  // ---------------- الحذف وسلة المهملات ----------------
  List<TrashItem> trash = [];

  /// حذف عميل إلى سلة المهملات: يُفك ربطه بملفاته (لا تُحذف الملفات) وبمن أحالهم، ويُسترجع بروابطه خلال 30 يوماً.
  Future<void> deleteClient(Client c) async {
    final fl = files.where((f) => f.clientIds.contains(c.id)).toList();
    final refs = clients.where((o) => o.referrerId == c.id).toList();
    final item = TrashItem(
      id: newId(),
      kind: 'client',
      title: c.name,
      deletedAt: DateTime.now(),
      deletedBy: me?.id ?? '',
      data: {
        'client': c.toMap(),
        'fileIds': fl.map((f) => f.id).toList(),
        'referredIds': refs.map((o) => o.id).toList(),
      },
    );
    clients.removeWhere((x) => x.id == c.id);
    for (final f in fl) {
      f.clientIds.remove(c.id);
    }
    for (final o in refs) {
      o.referrerId = null;
    }
    trash.insert(0, item);
    log('حذف عميل إلى سلة المهملات: ${c.name}');
    notifyListeners();
    await repo.upsert(Col.trash, item.toMap());
    for (final f in fl) {
      await repo.upsert(Col.files, f.toMap());
    }
    for (final o in refs) {
      await repo.upsert(Col.clients, o.toMap());
    }
    await repo.remove(Col.clients, c.id);
  }

  /// حذف ملف إلى سلة المهملات بكل نماذجه وقراراته وأحكامه ومرفقاته وسجل إقراراته. المهام المرتبطة تبقى بلا ملف حتى الاسترجاع.
  Future<void> deleteOfficeFile(OfficeFile f) async {
    if (f.code > lastFileCode) lastFileCode = f.code;
    final fm = forms.where((x) => x.fileId == f.id).toList();
    final at = attachments.where((a) => a.fileId == f.id).toList();
    final rr = returnRecords.where((r) => r.fileId == f.id).toList();
    final tk = tasks.where((t) => t.fileId == f.id).toList();
    final db = debts.where((x) => x.fileId == f.id).toList();
    final rq = requests.where((x) => x.fileId == f.id).toList();
    final item = TrashItem(
      id: newId(),
      kind: 'file',
      title: f.title,
      code: f.code,
      deletedAt: DateTime.now(),
      deletedBy: me?.id ?? '',
      data: {
        'file': f.toMap(),
        'forms': fm.map((x) => x.toMap()).toList(),
        'attachments': at.map((x) => x.toMap()).toList(),
        'returns': rr.map((x) => x.toMap()).toList(),
        'taskIds': tk.map((x) => x.id).toList(),
        'debts': db.map((x) => x.toMap()).toList(),
        'requests': rq.map((x) => x.toMap()).toList(),
      },
    );
    final recs = item.toRecords();
    // لا يُحذف شيء قبل التأكد أن نسخته في السلة تُحفظ على الخادم.
    if (recs.any((r) => jsonEncode(r).length > kMaxRecordChars)) {
      _done('تعذّر تجهيز نسخة الملف لسلة المهملات، فلم يُحذف شيء');
      return;
    }
    files.removeWhere((x) => x.id == f.id);
    forms.removeWhere(fm.contains);
    attachments.removeWhere(at.contains);
    returnRecords.removeWhere(rr.contains);
    debts.removeWhere(db.contains);
    requests.removeWhere(rq.contains);
    for (final t in tk) {
      t.trashedFileId = f.id;
      t.fileId = null;
    }
    trash.insert(0, item);
    log('حذف ملف ${f.codeLabel} إلى سلة المهملات: ${f.title}');
    notifyListeners();
    await repo.upsertMany(Col.trash, recs);
    await repo.upsert(Col.settings, {
      'id': 'lastFileCode',
      'value': lastFileCode,
    });
    for (final x in fm) {
      await repo.remove(Col.forms, x.id);
    }
    for (final a in at) {
      await repo.remove(
        Col.attachments,
        a.id,
      ); // الصور والمستندات نفسها تبقى على الجهاز حتى الحذف النهائي
    }
    for (final r in rr) {
      await repo.remove(Col.returns, r.id);
    }
    for (final x in db) {
      await repo.remove(Col.collections, x.id);
    }
    for (final x in rq) {
      await repo.remove(Col.requests, x.id);
    }
    for (final t in tk) {
      await repo.upsert(Col.tasks, t.toMap());
    }
    await repo.remove(Col.files, f.id);
  }

  /// استرجاع بند من السلة بروابطه ورقمه.
  /// false = لم تصل كل بياناته لهذا الجهاز بعد.
  Future<bool> restoreTrash(TrashItem item) async {
    if (!item.complete) {
      _done('بيانات هذا الملف لم تكتمل على هذا الجهاز بعد. اضغط «مزامنة الآن» ثم أعد المحاولة');
      return false;
    }
    trash.removeWhere((x) => x.id == item.id);
    final d = item.data;
    final ups = <(String, Map<String, dynamic>)>[];
    if (item.isFile) {
      final f = OfficeFile.fromMap(Map<String, dynamic>.from(d['file']));
      f.clientIds.removeWhere((id) => client(id) == null);
      files.add(f);
      ups.add((Col.files, f.toMap()));
      for (final m in (d['forms'] as List? ?? [])) {
        final x = TaxForm.fromMap(Map<String, dynamic>.from(m));
        forms.add(x);
        ups.add((Col.forms, x.toMap()));
      }
      for (final m in (d['attachments'] as List? ?? [])) {
        final x = Attachment.fromMap(Map<String, dynamic>.from(m));
        attachments.add(x);
        ups.add((Col.attachments, x.toMap()));
      }
      for (final m in (d['returns'] as List? ?? [])) {
        final x = ReturnRecord.fromMap(Map<String, dynamic>.from(m));
        returnRecords.add(x);
        ups.add((Col.returns, x.toMap()));
      }
      for (final m in (d['debts'] as List? ?? [])) {
        final x = DebtCase.fromMap(Map<String, dynamic>.from(m));
        debts.add(x);
        ups.add((Col.collections, x.toMap()));
      }
      for (final m in (d['requests'] as List? ?? [])) {
        final x = OfficeRequest.fromMap(Map<String, dynamic>.from(m));
        requests.add(x);
        ups.add((Col.requests, x.toMap()));
      }
      for (final id in (d['taskIds'] as List? ?? [])) {
        final t = tasks
            .where((t) => t.id == id && t.fileId == null)
            .firstOrNull;
        if (t == null) continue;
        t.fileId = f.id;
        t.trashedFileId = null;
        ups.add((Col.tasks, t.toMap()));
      }
      log('استرجاع ملف ${f.codeLabel} من سلة المهملات: ${f.title}');
    } else {
      final c = Client.fromMap(Map<String, dynamic>.from(d['client']));
      if (c.referrerId != null && client(c.referrerId) == null)
        c.referrerId = null;
      clients.add(c);
      ups.add((Col.clients, c.toMap()));
      for (final id in (d['fileIds'] as List? ?? [])) {
        final f = file(id);
        if (f == null || f.clientIds.contains(c.id)) continue;
        f.clientIds.add(c.id);
        ups.add((Col.files, f.toMap()));
      }
      for (final id in (d['referredIds'] as List? ?? [])) {
        final o = client(id);
        if (o == null || o.referrerId != null) continue;
        o.referrerId = c.id;
        ups.add((Col.clients, o.toMap()));
      }
      log('استرجاع عميل من سلة المهملات: ${c.name}');
    }
    notifyListeners();
    for (final (col, m) in ups) {
      await repo.upsert(col, m);
    }
    await _removeTrashRecords(item);
    return true;
  }

  Future<void> _removeTrashRecords(TrashItem item) async {
    await repo.remove(Col.trash, item.id);
    for (final id in item.partIds) {
      await repo.remove(Col.trash, id);
    }
  }

  /// حذف نهائي لبند من السلة (مع صور ومستندات الملف على الجهاز).
  Future<void> purgeTrash(TrashItem item, {bool auto = false}) async {
    trash.removeWhere((x) => x.id == item.id);
    if (!auto)
      log(
        'حذف نهائي من سلة المهملات: ${item.isFile ? 'ملف ${codeStr(item.code)} ' : 'عميل '}${item.title}',
      );
    notifyListeners();
    if (item.isFile) {
      // مستند رجع مع ملف استُرجع (أو مستخدم في سجل قائم) لا يُمس.
      final inUse = {for (final a in attachments) ...[a.id, if (a.remoteId.isNotEmpty) a.remoteId]};
      for (final m in (item.data['attachments'] as List? ?? [])) {
        final p = (m as Map)['localPath'];
        final rid = m['remoteId'];
        if (inUse.contains(m['id']) || inUse.contains(rid)) continue;
        if (p is String && p.isNotEmpty)
          await repo.deleteFile(p, remoteId: rid is String ? rid : null);
      }
    }
    await _removeTrashRecords(item);
  }

  // ================= 1.36: بداية جديدة للمكتب =================

  /// متاحة للمالك وحده حتى [kFreshStartUntil].
  bool get canFreshStart =>
      isOwner && DateTime.now().toUtc().isBefore(kFreshStartUntil);

  /// ما سيُمسح، للتنبيه قبل التنفيذ: (الاسم، العدد) لكل نوع بيانات له سجلات.
  List<(String, int)> freshStartImpact() {
    final lib = attachments.where((a) => a.isLibrary).length;
    return [
      ('العملاء', clients.length),
      ('الملفات', files.length),
      ('النماذج وقرارات اللجان وأحكام المحاكم ونماذج الفحص', forms.length),
      ('المستندات والتوكيلات ومرفقات المهام', attachments.length - lib),
      ('الطلبات المقدمة', requests.length),
      ('المهام', tasks.length),
      ('سجلات الإقرارات', returnRecords.length),
      ('الحجز والتحصيل', debts.length),
      (
        'حسابات منظومات الممولين وكلمات مرورها',
        vaultItems.where((v) => v.kind == VaultKind.acct).length,
      ),
      ('سجل التواصل', contacts.length),
      ('الإشعارات', notices.length),
      ('سجل النظام', logEntries.length),
      ('سلة المهملات', trash.length),
    ].where((x) => x.$2 > 0).toList();
  }

  /// يمسح بيانات العملاء والملفات وكل ما يتبعها من الخادم ومن كل الهواتف، ويُبقي الأعضاء والمكتبة
  /// والأدلة وقوالب الطلبات والعطلات والإعدادات، ورقم الملف يرجع إلى 0001. تُعمل نسخة احتياطية قبلها.
  /// يرجع null عند النجاح أو رسالة الخطأ.
  Future<String?> freshStart() async {
    if (!isOwner) return 'بداية جديدة للمكتب للمالك فقط';
    if (!canFreshStart)
      return 'انتهت مدة «بداية جديدة للمكتب» (حتى 26 مارس 2027)';
    try {
      await backupNow();
    } catch (_) {
      return 'تعذّر عمل نسخة احتياطية قبل المسح، فلم يُمسح شيء';
    }
    if (repo.isRemote) {
      try {
        await repo.sync(); // ما ينتظر الرفع يُرفع أولاً، فلا يضيع شيء من الأعضاء والإعدادات
        final r = await repo.serverCall({'action': 'freshStart'});
        final ep = '${r['epoch'] ?? ''}';
        if (repo is SyncRepository && ep.isNotEmpty) {
          await (repo as SyncRepository).adoptEpoch(ep);
        } else {
          await repo.wipeFreshLocal();
        }
      } on SyncException catch (e) {
        if (e.message.contains('freshExpired'))
          return 'انتهت مدة «بداية جديدة للمكتب»، فلم يُمسح شيء';
        if (e.code == 'offline')
          return 'لا يوجد اتصال بالإنترنت، فلم يُمسح شيء. حاول وأنت متصل';
        return 'رفض الخادم المسح، فلم يُمسح شيء';
      }
    } else {
      await repo.wipeFreshLocal();
    }
    lastFileCode = 0;
    await _reload();
    log('بداية جديدة للمكتب');
    if (repo.isRemote) repo.sync();
    notifyListeners();
    return null;
  }

  Future<void> emptyTrash() async {
    final all = List.of(trash);
    log('تفريغ سلة المهملات (${all.length})');
    for (final x in all) {
      await purgeTrash(x, auto: true);
    }
  }

  /// يُحذف نهائياً ما مضى عليه 30 يوماً في السلة.
  Future<void> purgeExpiredTrash() async {
    if (!can('trash.empty')) return;
    final now = DateTime.now();
    bool due(TrashItem x) => x.complete && !now.isBefore(x.purgeAt);
    if (!trash.any(due)) return;
    // 1.59: جهاز أُغلق مدة طويلة: تصله أولاً تعديلات الباقين، فقد يكون الملف استُرجع في حينه.
    if (repo.isRemote && !await repo.refresh()) return;
    await _reloading;
    for (final x in trash.where(due).toList()) {
      await purgeTrash(x, auto: true);
    }
  }

  Future<void> saveFile(OfficeFile f) async {
    final isNew = !files.any((x) => x.id == f.id);
    if (isNew) files.add(f);
    if (isNew) await _bumpFileCode(f.code);
    await repo.upsert(Col.files, f.toMap());
    log('${isNew ? 'فتح' : 'تعديل'} ملف ${f.codeLabel}: ${f.title}');
    notifyListeners();
    _done(isNew ? 'تم الحفظ وفتح الملف ${f.codeLabel}' : 'تم حفظ التعديل');
  }

  Future<void> saveForm(TaxForm f) async {
    final isNew = !forms.any((x) => x.id == f.id);
    if (isNew) forms.add(f);
    await repo.upsert(Col.forms, f.toMap());
    log(
      '${isNew ? 'تسجيل' : 'تعديل'} ${f.name} · ملف ${file(f.fileId)?.codeLabel}',
    );
    final added = await _addMissingTaxTypes(f);
    notifyListeners();
    final msg = isNew ? 'تم الحفظ' : 'تم حفظ التعديل';
    _done(added.isEmpty ? msg : '$msg، وأُضيف للملف: ${added.join('، ')}');
  }

  /// نوع ضريبة في نموذج أو قرار أو حكم غير مسجل على الملف يُضاف للملف تلقائياً (قراره 2026-12-21).
  Future<List<String>> _addMissingTaxTypes(TaxForm form) async {
    final f = file(form.fileId);
    if (f == null || !f.isTax) return const [];
    final missing = form.taxList
        .where((t) => !f.typeNames.contains(t))
        .toList();
    if (missing.isEmpty) return const [];
    for (final t in missing) {
      f.taxTypes.add(TaxTypeEntry(name: t, sap: f.combined));
    }
    await repo.upsert(Col.files, f.toMap());
    log(
      'إضافة نوع ضريبة للملف ${f.codeLabel} من ${form.name}: ${missing.join('، ')}',
    );
    return missing;
  }

  Future<void> deleteForm(TaxForm f) async {
    forms.removeWhere((x) => x.id == f.id);
    await repo.remove(Col.forms, f.id);
    // المستندات المرتبطة تبقى في ملف العميل (لا حذف لمستندات)، وتنفصل عن السجل المحذوف.
    for (final a in attachments.where((x) => x.formId == f.id)) {
      a.formId = '';
      await repo.upsert(Col.attachments, a.toMap());
    }
    log('حذف ${f.name} · ملف ${file(f.fileId)?.codeLabel}');
    notifyListeners();
    _done(
      'تم حذف ${f.isRuling ? 'الحكم' : (f.isDecision ? 'القرار' : 'النموذج')}',
    );
  }

  Future<void> setReturnSubmitted(ReturnDue r, bool submitted) async {
    final rec =
        r.record ?? ReturnRecord(id: newId(), fileId: r.file.id, key: r.key);
    rec.submittedAt = submitted ? DateTime.now() : null;
    rec.submittedBy = submitted ? me?.id : null;
    if (!returnRecords.contains(rec)) returnRecords.add(rec);
    r.record = rec;
    await repo.upsert(Col.returns, rec.toMap());
    log(
      '${submitted ? 'تقديم' : 'إلغاء تقديم'} ${r.title} · ملف ${r.file.codeLabel}',
    );
    notifyListeners();
    _done(submitted ? 'تم تسجيل تقديم الإقرار' : 'تم إلغاء تقديم الإقرار');
  }

  Future<void> extendReturn(ReturnDue r, DateTime to) async {
    final rec =
        r.record ?? ReturnRecord(id: newId(), fileId: r.file.id, key: r.key);
    rec.extendedTo = dayOnly(to);
    rec.extendedBy = me?.id;
    if (!returnRecords.contains(rec)) returnRecords.add(rec);
    r.record = rec;
    await repo.upsert(Col.returns, rec.toMap());
    log('مد ميعاد ${r.title} إلى ${dmy(to)}');
    notifyListeners();
    _done('تم مد الميعاد إلى ${dmy(to)}');
  }

  // ---------------- المرفقات والرفع في الخلفية ----------------
  bool get uploading => uploads.any((u) => u.state != UploadState.done);

  /// ملف مختار من الكاميرا أو المعرض أو الـPDF، قبل حفظه كمرفق.
  /// يعيد المرفق الذي أُنشئ (1.29)، أو null إن تعذّر الحفظ.
  /// 1.36: حد حجم المرفق ([kMaxAttachmentBytes])؛ الأكبر لا يُضاف، ويظهر السبب.
  bool sizeOk(String name, int bytes) {
    if (bytes <= kMaxAttachmentBytes) return true;
    _done(
      '«$name» حجمه ${(bytes / 1048576).toStringAsFixed(1)} ميجا، والحد ${kMaxAttachmentBytes ~/ 1048576} ميجا. صغّره أو قسّمه ثم أضفه',
    );
    return false;
  }

  Future<Attachment?> addAttachment({
    OfficeFile? f,
    String? fileIdOverride,
    required String name,
    required Uint8List bytes,
    required String mime,
    bool isPoa = false,
    String poaNo = '',
    String notary = '',
    String formId = '',
    String taskId = '',
    String ext = '',
    bool quiet = false,
    bool background = true,
  }) async {
    if (!sizeOk(name, bytes.length)) return null;
    final fid = f?.id ?? fileIdOverride ?? kNoFileId;
    final job = UploadJob(
      id: newId(),
      kind: mime == 'image' ? 'image' : 'doc',
      name: name,
      sub:
          '${f != null ? 'ملف ${f.codeLabel}' : 'مرفق مهمة'} · ${(bytes.length / 1048576).toStringAsFixed(1)} ميجا',
    );
    Attachment? created;
    uploads.insert(0, job);
    notifyListeners();
    try {
      final path = await repo.storeFile(
        storageName(name, mime, ext),
        bytes,
        wait: !background,
        onProgress: (v) {
          job.progress = v;
          notifyListeners();
        },
      );
      job.path = path;
      final a = Attachment(
        id: newId(),
        fileId: fid,
        name: name,
        mime: mime,
        localPath: path,
        size: bytes.length,
        addedBy: me?.id ?? '',
        isPoa: isPoa,
        poaNo: poaNo,
        notary: notary,
        formId: formId,
        taskId: taskId,
        ext: mime == 'word' ? ext : '',
      );
      a.remoteId = repo.remoteIdOf(path) ?? '';
      a.uploaded = a.remoteId.isNotEmpty;
      if (isPoa) {
        for (final o in attachments.where((x) => x.fileId == fid && x.isPoa)) {
          o.isPoa = false;
          await repo.upsert(Col.attachments, o.toMap());
        }
      }
      attachments.add(a);
      await repo.upsert(Col.attachments, a.toMap());
      await _catchUpUpload(a);
      job.state = UploadState.done;
      job.progress = 1;
      job.sub = !repo.isRemote
          ? 'حُفظ على الجهاز فقط'
          : (a.uploaded
                ? 'تم الرفع ${relative(DateTime.now())}'
                : (background
                      ? 'حُفظ على الجهاز · جارٍ الرفع في الخلفية'
                      : 'حُفظ على الجهاز · يُرفع عند عودة الإنترنت'));
      log('إضافة مرفق «$name»${f != null ? ' · ملف ${f.codeLabel}' : ''}');
      if (!quiet) _done(isPoa ? 'تم حفظ التوكيل' : 'تم حفظ المرفق');
      created = a;
    } catch (e) {
      job.state = UploadState.wait;
      job.sub = 'في الانتظار · تعذّر الحفظ';
    }
    notifyListeners();
    Future<void>.delayed(const Duration(seconds: 45), () {
      uploads.removeWhere((u) => u.id == job.id && u.state == UploadState.done);
      notifyListeners();
    });
    return created;
  }

  Future<void> deleteAttachment(Attachment a) async {
    attachments.removeWhere((x) => x.id == a.id);
    await repo.remove(Col.attachments, a.id);
    await repo.deleteFile(a.localPath, remoteId: a.remoteId);
    log(
      a.isLibrary
          ? 'حذف من المكتبة «${a.name}»'
          : 'حذف مرفق «${a.name}»${file(a.fileId) != null ? ' · ملف ${file(a.fileId)!.codeLabel}' : ''}',
    );
    notifyListeners();
    _done(a.isLibrary ? 'تم الحذف من المكتبة' : 'تم حذف المرفق');
  }

  // ---------------- المكتبة الضريبية والقانونية ----------------
  List<Attachment> get libraryItems =>
      attachments.where((a) => a.isLibrary).toList()
        ..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  /// يحفظ مادة في المكتبة باسمها (المعدّل، أو الحقيقي لو لم يُعدَّل، أو التلقائي لصورة الكاميرا).
  Future<void> addLibraryItem({
    required String name,
    required String category,
    required Uint8List bytes,
    required String mime,
    String ext = '',
  }) async {
    if (!sizeOk(name, bytes.length)) return;
    final path = await repo.storeFile(
      storageName(name, mime, ext),
      bytes,
      wait: false,
    );
    final a = Attachment(
      id: newId(),
      fileId: kLibraryId,
      name: name,
      mime: mime,
      localPath: path,
      size: bytes.length,
      addedBy: me?.id ?? '',
      category: category,
      ext: mime == 'word' ? ext : '',
    );
    a.remoteId = repo.remoteIdOf(path) ?? '';
    a.uploaded = a.remoteId.isNotEmpty;
    attachments.add(a);
    await repo.upsert(Col.attachments, a.toMap());
    await _catchUpUpload(a);
    log('إضافة إلى المكتبة «$name»');
    notifyListeners();
  }

  Future<void> renameLibraryItem(
    Attachment a,
    String name,
    String category,
  ) async {
    a.name = name;
    a.category = category;
    await repo.upsert(Col.attachments, a.toMap());
    log('تعديل مادة في المكتبة «$name»');
    notifyListeners();
    _done('تم حفظ التعديل');
  }

  List<Attachment> attachmentsOfForm(String formId) =>
      attachments.where((a) => a.formId == formId).toList()
        ..sort((a, b) => a.addedAt.compareTo(b.addedAt));

  /// يحفظ مرفقات نموذج أو قرار أو حكم: الاسم تلقائي (اسم السجل + السنوات، وبرقم تسلسلي لو أكثر من مرفق)،
  /// والمرفق مرتبط بالسجل ويظهر أيضاً في مستندات الملف.
  Future<void> addFormAttachments(TaxForm f, List<PickedDoc> docs) async {
    final file = this.file(f.fileId);
    if (file == null || docs.isEmpty) return;
    final existing = attachmentsOfForm(f.id).length;
    final total = existing + docs.length;
    final base = f.docBaseName;
    for (var i = 0; i < docs.length; i++) {
      final c = docs[i].customName?.trim() ?? '';
      final name = c.isNotEmpty
          ? c
          : (total == 1 ? base : '$base (${existing + i + 1})');
      await addAttachment(
        f: file,
        name: name,
        bytes: docs[i].bytes,
        mime: docs[i].mime,
        ext: docs[i].ext,
        formId: f.id,
        quiet: true,
      );
    }
    _done(docs.length == 1 ? 'تم حفظ المرفق' : 'تم حفظ ${docs.length} مرفقات');
  }

  List<Attachment> attachmentsOf(String fileId) =>
      attachments.where((a) => a.fileId == fileId).toList()
        ..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  /// اسم التخزين على الجهاز وعلى درايف: ملفات Word تحتفظ بامتدادها لتُفتح بتطبيق مناسب.
  static String storageName(String name, String mime, String ext) {
    if (mime == 'pdf')
      return name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf';
    if (mime == 'word') {
      final e = ext.isEmpty ? 'docx' : ext;
      return name.toLowerCase().endsWith('.$e') ? name : '$name.$e';
    }
    return name;
  }

  List<Attachment> attachmentsOfTask(String taskId) =>
      attachments.where((a) => a.taskId == taskId).toList()
        ..sort((a, b) => a.addedAt.compareTo(b.addedAt));

  /// مرفقات المهمة المسندة (تُرفق من شاشة الإسناد). مرفق مهمة على ملف يظهر أيضاً في مستندات الملف.
  Future<void> addTaskAttachments(TaskItem t, List<PickedDoc> docs) async {
    final f = file(t.fileId);
    final existing = attachmentsOfTask(t.id).length;
    for (var i = 0; i < docs.length; i++) {
      final c = docs[i].customName?.trim() ?? '';
      final name = c.isNotEmpty ? c : 'مرفق المهمة ${existing + i + 1}';
      await addAttachment(
        f: f,
        fileIdOverride: f == null ? kNoFileId : null,
        name: name,
        bytes: docs[i].bytes,
        mime: docs[i].mime,
        ext: docs[i].ext,
        taskId: t.id,
        quiet: true,
      );
    }
  }

  /// المهام المسندة المفتوحة على ملف (أو على نموذج/قرار/حكم بعينه).
  List<TaskItem> openTasksOf({String? fileId, String? formId}) =>
      tasks
          .where(
            (t) =>
                t.status != TaskStatus.done &&
                (formId != null ? t.formId == formId : t.fileId == fileId),
          )
          .toList()
        ..sort((a, b) => a.due.compareTo(b.due));

  /// تعديل المهلة أو زيادتها (للمالك ومدير المكتب)، ويصل العضو إشعار.
  Future<void> setTaskDue(
    TaskItem t,
    DateTime due, {
    required bool extend,
  }) async {
    t.due = due;
    t.updatedAt = DateTime.now();
    t.lastUpdate = extend ? 'زيدت المهلة' : 'عُدّلت المهلة';
    await repo.upsert(Col.tasks, t.toMap());
    await _notify(
      t.assigneeId,
      'cal',
      extend ? 'تم زيادة المهلة' : 'تم تعديل المهلة',
      '${t.title} · المهلة حتى ${wdm(due)}',
      'task:${t.id}',
    );
    log('${t.lastUpdate} «${t.title}» حتى ${dmy(due)}');
    notifyListeners();
    _done(
      extend
          ? 'تم زيادة المهلة حتى ${dmy(due)}'
          : 'تم تعديل المهلة إلى ${dmy(due)}',
    );
  }

  // ---------------- المهام ----------------
  Future<void> _notify(
    String userId,
    String kind,
    String title,
    String body,
    String ref, {
    String? id,
  }) async {
    final n = AppNotice(
      id: id ?? newId(),
      userId: userId,
      kind: kind,
      title: title,
      body: body,
      ref: ref,
    );
    notices.add(n);
    await repo.upsert(Col.notices, n.toMap());
  }

  Future<void> assignTask(TaskItem t, {bool reassign = false}) async {
    final isNew = !tasks.any((x) => x.id == t.id);
    t.updatedAt = DateTime.now();
    t.lastUpdate = reassign ? 'أُعيد إسنادها' : 'أُسندت';
    if (isNew) tasks.add(t);
    if (reassign) t.status = TaskStatus.newTask;
    await repo.upsert(Col.tasks, t.toMap());
    final f = file(t.fileId);
    await _notify(
      t.assigneeId,
      'assign',
      'تم إسناد مهمة إليك',
      '${t.title}${f != null ? ' · ملف ${f.codeLabel}' : ''}',
      'task:${t.id}',
    );
    log(
      '${reassign ? 'إعادة إسناد' : 'إسناد'} مهمة «${t.title}» إلى ${member(t.assigneeId)?.name}',
    );
    notifyListeners();
    _done('تم إسناد المهمة إلى ${member(t.assigneeId)?.name ?? ''}');
  }

  Future<void> setTaskStatus(
    TaskItem t,
    TaskStatus s, {
    String note = '',
  }) async {
    t.status = s;
    t.updatedAt = DateTime.now();
    t.lastUpdate = s == TaskStatus.doing
        ? 'بدأ التنفيذ'
        : (s == TaskStatus.done ? 'تم التنفيذ' : 'جديدة');
    if (note.isNotEmpty) t.doneNote = note;
    await repo.upsert(Col.tasks, t.toMap());
    if (s == TaskStatus.done) {
      for (final m in managers.where((m) => m.id != me?.id)) {
        await _notify(
          m.id,
          'done',
          'تم تنفيذ مهمة',
          '${t.title} · ${me?.name}${note.isNotEmpty ? ' · $note' : ''}',
          'task:${t.id}',
        );
      }
    }
    log('${t.lastUpdate}: «${t.title}»');
    notifyListeners();
    _done(
      s == TaskStatus.done
          ? 'تم تنفيذ المهمة'
          : (s == TaskStatus.doing
                ? 'تم بدء التنفيذ'
                : 'تم إرجاع المهمة إلى جديدة'),
    );
  }

  /// «تنفيذ بنفسه»: المالك أو مدير المكتب يأخذ المهمة وينهيها.
  Future<void> doMyself(TaskItem t) async {
    t.assigneeId = me!.id;
    await setTaskStatus(t, TaskStatus.done, note: 'نفّذها ${me!.name} بنفسه');
  }

  Future<void> urgeByNotice(TaskItem t) async {
    t.urgedAt = DateTime.now();
    await repo.upsert(Col.tasks, t.toMap());
    await _notify(
      t.assigneeId,
      'urgent',
      'استعجال من ${me?.name}',
      '${t.title} · الميعاد ${wdm(t.due)}',
      'task:${t.id}',
    );
    log('استعجال مهمة «${t.title}»');
    notifyListeners();
    _done('تم إرسال الاستعجال');
  }

  Future<void> markUrged(TaskItem t) async {
    t.urgedAt = DateTime.now();
    await repo.upsert(Col.tasks, t.toMap());
    log('استعجال بالواتساب: «${t.title}»');
    notifyListeners();
  }

  Future<void> deleteTask(TaskItem t) async {
    tasks.removeWhere((x) => x.id == t.id);
    await repo.remove(Col.tasks, t.id);
    log('حذف مهمة «${t.title}»');
    notifyListeners();
    _done('تم حذف المهمة');
  }

  Future<void> markAllRead() async {
    for (final n in myNotices.where((n) => !n.read)) {
      n.read = true;
      await repo.upsert(Col.notices, n.toMap());
    }
    notifyListeners();
    _done('تم تعليم الكل كمقروء');
  }

  /// حذف إشعار عند كل الأعضاء (للمالك ومدير المكتب فقط): يُحذف كل إشعار لنفس الحدث.
  Future<void> deleteNoticeForAll(AppNotice n) => _deleteNotices([n]);

  /// حذف كل الإشعارات الظاهرة عندي، وما يماثلها عند كل الأعضاء.
  Future<void> deleteAllNoticesForAll() => _deleteNotices(myNotices);

  Future<void> _deleteNotices(List<AppNotice> list) async {
    if (!canManage || list.isEmpty) return;
    final keys = list.map((n) => '${n.ref}|${n.title}|${n.body}').toSet();
    final gone = notices
        .where((n) => keys.contains('${n.ref}|${n.title}|${n.body}'))
        .toList();
    notices.removeWhere(gone.contains);
    notifyListeners();
    for (final n in gone) {
      await repo.remove(Col.notices, n.id);
    }
    deletedNoticeRefs.addAll(
      list
          .where((n) => n.ref.isNotEmpty && !n.ref.startsWith('task:'))
          .map((n) => n.ref),
    );
    // القائمة لها حد: يبقى آخر 600 (الأقدم مضى ميعاده).
    if (deletedNoticeRefs.length > 600)
      deletedNoticeRefs = deletedNoticeRefs.skip(deletedNoticeRefs.length - 600).toSet();
    await repo.upsert(Col.settings, {
      'id': 'deletedNotices',
      'value': deletedNoticeRefs.toList(),
    });
    log(
      'حذف ${gone.length == 1 ? 'إشعار' : '${gone.length} إشعارات'} عند كل الأعضاء',
    );
    notifyListeners();
    _done(gone.length == 1 ? 'تم حذف الإشعار' : 'تم حذف الإشعارات');
  }

  /// النهاري والليلي من أعلى الرئيسية، مع بقاء لون الثيم كما هو.
  bool get isNight => themeId.endsWith('_night');
  Future<void> toggleDayNight() => setTheme(
    isNight
        ? themeId.replaceFirst('_night', '_day')
        : themeId.replaceFirst('_day', '_night'),
  );

  Future<void> markRead(AppNotice n) async {
    n.read = true;
    await repo.upsert(Col.notices, n.toMap());
    notifyListeners();
  }

  /// معرّف التنبيه التلقائي: واحد لنفس العضو ونفس الحدث على كل أجهزته.
  static String alertId(String userId, String ref) =>
      'al-${hashPassword('$userId|$ref').substring(0, 20)}';

  /// تنبيهات المواعيد والإقرارات (مرة يومياً لكل مستخدم على هذا الجهاز).
  Future<void> generateDailyAlerts() async {
    final m = me;
    if (m == null) return;
    final key = 'alerts-${m.id}';
    final stamp = dmy(today());
    if (prefs.getString(key) == stamp) return;
    await prefs.setString(key, stamp);
    final t = today();
    Future<void> once(
      String ref,
      String kind,
      String title,
      String body,
    ) async {
      if (deletedNoticeRefs.contains(ref) ||
          notices.any((n) => n.userId == m.id && n.ref == ref))
        return;
      // 1.59: معرّف ثابت للتنبيه نفسه، فلا يتكرر لمن يستخدم الموبايل والكمبيوتر معاً.
      await _notify(m.id, kind, title, body, ref, id: alertId(m.id, ref));
    }

    // 1.59: من لم يفتح التطبيق يوم 7 أو 3 بالضبط يصله التنبيه عند أول فتح بعده.
    int? step(int left, List<int> at) =>
        left < 0 ? null : (at.where((k) => left <= k).toList()..sort()).firstOrNull;
    String until(int left) => left == 1 ? 'غداً' : 'باقٍ ${daysWord(left)}';

    for (final f in openForms) {
      final d = formDue(f);
      final left = daysLeft(d.effective);
      final fl = file(f.fileId);
      if (d.alert && left <= 10)
        await once(
          'holiday:${f.id}',
          'cal',
          d.expected ? 'آخر يوم قد يوافق عطلة متوقعة' : 'آخر يوم يوافق عطلة',
          '${f.name} · ملف ${fl?.codeLabel}: ${wdm(d.original)}${d.extended ? '، والميعاد اتمد لـ${wdm(d.effective)}' : ''}',
        );
      if (step(left, const [7, 3, 0]) case final k?)
        await once(
          'form:${f.id}:$k${f.manualDue != null ? ':${dmy(d.effective)}' : ''}',
          'cal',
          left == 0 ? 'اليوم آخر ميعاد' : (left == 1 ? 'غداً آخر ميعاد' : '${until(left)} على الميعاد'),
          '${f.name} · ملف ${fl?.codeLabel} · ${fl?.title}',
        );
    }
    // 1.60: تذكير من يسجل الإجازات بتثبيت تاريخها قبلها بأسبوع، ثم قبلها بيومين لو لم تُثبَّت.
    if (can('holidays.add')) {
      for (final e in pendingExpected(holidays, years: 2)) {
        final left = daysLeft(e.first);
        if (step(left, const [7, 2]) case final k?)
          await once(
            'hday:${e.id}:$k',
            'cal',
            'إجازة تحتاج تثبيت تاريخها',
            '${e.name} · ${e.fixed ? '' : 'متوقع '}${wdm(e.first)} · لا يُمد بها أي ميعاد قبل تثبيت التاريخ المعلن',
          );
      }
    }
    for (final f in upcomingExams) {
      final left = daysLeft(f.examDate!);
      final fl = file(f.fileId);
      if (left == 1 || left == 0)
        await once(
          'exam:${f.id}:$left',
          'cal',
          left == 0 ? 'اليوم موعد الفحص' : 'غداً موعد الفحص',
          '${f.examMode} · ${f.name} · ملف ${fl?.codeLabel} · ${fl?.title}',
        );
    }
    for (final f in upcomingHearings) {
      final left = daysLeft(f.suitHearing!);
      final fl = file(f.fileId);
      if (step(left, const [7, 1, 0]) case final k?)
        await once(
          'hearing:${f.id}:${dmy(f.suitHearing!)}:$k',
          'cal',
          left == 0
              ? 'اليوم جلسة الدعوى'
              : (left == 1
                    ? 'غداً جلسة الدعوى'
                    : (left == 7 ? 'بعد أسبوع جلسة الدعوى' : '${until(left)} على جلسة الدعوى')),
          '${hearingTitle(f)} · ملف ${fl?.codeLabel} · ${fl?.title}',
        );
    }
    if (t.day == 1 || returnsThisMonth.isNotEmpty) {
      final open = returnsThisMonth.where((r) => !r.submitted).toList();
      if (open.isNotEmpty)
        await once(
          'returns:${t.year}-${t.month}',
          'doc',
          'إقرارات هذا الشهر',
          'متبقي ${returnsCount(open.length)} · أقربها ${open.first.file.title}',
        );
      for (final r in open) {
        final left = daysLeft(r.effectiveDue);
        if (step(left, const [7, 3]) case final k?)
          await once(
            'ret:${r.file.id}:${r.key}:$k',
            'doc',
            'تذكير بإقرار',
            '${r.title} · ${r.file.title} · آخر ميعاد ${dm(r.effectiveDue)}',
          );
      }
    }
    // 1.21: أقساط التقسيط: قبل الميعاد بأسبوع و3 أيام ويومه، وتنبيه واحد لو تأخر.
    if (can('collection.view')) {
      for (final d in openDebts) {
        final fl = file(d.fileId);
        for (final i in d.unpaid) {
          final left = daysLeft(i.due);
          final k = step(left, const [7, 3, 0]);
          if (left < 0 || k != null)
            await once(
              'inst:${d.id}:${i.id}:${left < 0 ? 'late' : k}',
              'cal',
              left < 0
                  ? 'قسط متأخر'
                  : (left == 0
                        ? 'اليوم ميعاد قسط'
                        : (left == 1 ? 'غداً ميعاد قسط' : '${until(left)} على قسط')),
              '${i.amount.isEmpty ? 'قسط' : egp(money(i.amount) ?? 0)} · ${dm(i.due)} · ملف ${fl?.codeLabel} · ${fl?.title}',
            );
        }
      }
    }
    for (final task in myTasks.where((x) => x.status != TaskStatus.done)) {
      final left = daysLeft(task.due);
      final total = daysBetween(task.createdAt, task.due);
      if (left == 1 && task.reminders.contains('قبل الميعاد بيوم'))
        await once(
          'task:${task.id}:1',
          'assign',
          'تذكير بمهمة',
          '${task.title} · الميعاد غداً',
        );
      if (left == 0 && task.reminders.contains('يوم الميعاد'))
        await once(
          'task:${task.id}:0',
          'assign',
          'اليوم ميعاد مهمة',
          task.title,
        );
      if (total > 2 &&
          left <= total ~/ 2 &&
          left > 1 &&
          task.reminders.contains('منتصف المدة'))
        await once(
          'task:${task.id}:mid',
          'assign',
          'منتصف مدة مهمة',
          '${task.title} · الميعاد ${wdm(task.due)}',
        );
    }
    notifyListeners();
  }

  // ---------------- الأعضاء والإعدادات ----------------
  /// [emailChanged] المالك أو المدير غيّر بريد العضو: يُسجَّل غير مؤكد حتى يؤكده العضو بكود (1.59).
  /// [passwordChanged] كلمة مرور جديدة للعضو (1.64): أجهزته تطلبها، وأجهزة صاحب الحساب نفسه تكمل.
  Future<void> saveMember(Member m, {bool emailChanged = false, bool passwordChanged = false}) async {
    final isNew = !members.any((x) => x.id == m.id);
    if (emailChanged) m.emailOk = false;
    // عضو جديد يأخذ قالب وظيفته، والمالك أو المدير يعدّله بعد ذلك.
    if (isNew && m.role == Role.staff && m.perms == null)
      m.perms = storedPerms(m, fitPerms(templateOf(m.job), const {}));
    if (isNew) members.add(m);
    await repo.upsertMember(m.toMap(), mail: emailChanged, password: passwordChanged);
    // المالك أو المدير غيّر كلمة مروره هو من شاشة الأعضاء: تُستخدم الجديدة، والقديمة لرفع التغيير مرة.
    if (m.id == me?.id) repo.setCredentials(m.phone, m.passwordHash);
    log('${isNew ? 'إضافة' : 'تعديل'} عضو: ${m.name}');
    notifyListeners();
    _done(isNew ? 'تم الحفظ' : 'تم حفظ التعديل');
  }

  /// صور الأعضاء المرفوعة من جهاز آخر: تُنزَّل للجهاز ويُحدَّث مسارها محلياً فقط.
  void _hydratePhotos() {
    for (final m in members) {
      if (m.photoRemoteId.isEmpty) continue;
      final p = m.photoPath;
      if (p != null && p.isNotEmpty && File(p).existsSync()) continue;
      repo
          .ensureLocal(p ?? '', m.photoRemoteId, 'photo_${m.id}.jpg')
          .then((path) {
            if (path != null && File(path).existsSync()) {
              m.photoPath = path;
              notifyListeners();
            }
          })
          .catchError((_) {});
    }
  }

  /// صفحتي الشخصية: الاسم والبريد والصورة (الهاتف لا يتغير من هنا).
  Future<String?> updateMyProfile({
    required String name,
    String? email,
    Uint8List? photoBytes,
  }) async {
    final m = me;
    if (m == null) return 'لا يوجد حساب مفتوح';
    final n = name.trim();
    if (n.isEmpty) return 'الاسم إلزامي';
    final e = (email ?? m.email).trim();
    if (e.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e))
      return 'البريد الإلكتروني غير صحيح، مثل name@example.com';
    m.name = n;
    m.email = e;
    if (photoBytes != null) {
      final path = await repo.storeFile(
        'photo_${m.id}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        photoBytes,
      );
      m.photoPath = path;
      m.photoRemoteId = repo.remoteIdOf(path) ?? '';
    }
    await repo.upsert(Col.members, m.toMap());
    log('تعديل البيانات الشخصية');
    notifyListeners();
    _done('تم حفظ التعديل');
    return null;
  }

  // ================= 1.59: البريد واستعادة كلمة السر =================
  /// الخادم يعرف أكواد البريد (الإصدار 15 فأحدث).
  bool get mailCodesReady => repo.isRemote && repo.serverVersion >= 15;

  /// العضو الحالي بلا بريد مؤكد: يظهر له تنبيه التسجيل أو التأكيد.
  bool get needsEmail => me != null && mailCodesReady && !me!.emailOk;

  /// ظهر التذكير في هذه الجلسة، فلا يتكرر حتى الفتح التالي.
  bool emailPrompted = false, emergencyPrompted = false;

  /// دخل المالك للتو بكود الطوارئ: يُسجَّل بريده من جديد ويصدر له كود بديل (في الذاكرة فقط).
  String? emergencyPw;

  /// المالك بلا كود طوارئ.
  bool get needsEmergency => isOwner && mailCodesReady && repo.hasEmergency == false;

  static String recoverError(SyncException e) {
    final m = e.message;
    if (e.code == 'offline') return 'لا يوجد اتصال بالإنترنت، حاول وأنت متصل';
    if (e.code == 'busy') return 'الخادم مشغول، أعد المحاولة بعد لحظات';
    for (final (k, t) in const [
      ('codeWrong', 'الكود غير صحيح'),
      ('codeExpired', 'انتهت صلاحية الكود أو استُخدم من قبل. اطلب كوداً جديداً'),
      ('codeLocked', 'محاولات كثيرة خاطئة فأُلغي الكود. اطلب كوداً جديداً بعد قليل'),
      ('wrongCurrent', 'كلمة السر الحالية غير صحيحة'),
      ('tooMany', 'محاولات كثيرة خاطئة، حاول بعد 15 دقيقة'),
      ('tooSoon', 'أُرسل كود منذ قليل. انتظر دقيقة، وبحد أقصى 5 أكواد كل 6 ساعات'),
      ('mailCap', 'وصل بريد المكتب لحد الرسائل اليومي، حاول غداً'),
      ('mailFailed', 'تعذّر إرسال الرسالة من بريد المكتب. تأكد من كتابة البريد ثم أعد المحاولة'),
      ('badEmail', 'البريد الإلكتروني غير صحيح، مثل name@example.com'),
    ]) {
      if (m.contains(k)) return t;
    }
    if (e.code == 'locked') return 'الحساب مقفل مؤقتاً بعد محاولات خاطئة، حاول بعد 15 دقيقة';
    return 'تعذّر تنفيذ الطلب على الخادم، أعد المحاولة';
  }

  Future<(String?, Map<String, dynamic>)> _ask(Future<Map<String, dynamic>> Function() f) async {
    try {
      return (null, await f());
    } on SyncException catch (e) {
      return (recoverError(e), const <String, dynamic>{});
    }
  }

  /// «نسيت كلمة السر؟»: يطلب كوداً. الرد واحد سواء كان الرقم مسجلاً أم لا.
  Future<String?> recoverStart(String phone) async =>
      (await _ask(() => repo.publicCall({'action': 'recoverStart', 'phone': normalizePhone(phone)}))).$1;

  /// يرجع (خطأ، إذن وضع كلمة السر).
  Future<(String?, String)> recoverCheck(String phone, String code) async {
    final r = await _ask(() => repo.publicCall({'action': 'recoverCheck', 'phone': normalizePhone(phone), 'code': _digits(code)}));
    return (r.$1, '${r.$2['token'] ?? ''}');
  }

  Future<(String?, String)> emergencyUse(String phone, String code) async {
    final r = await _ask(() => repo.publicCall({'action': 'emergencyUse', 'phone': normalizePhone(phone), 'h': emergencyHash(code)}));
    return (r.$1, '${r.$2['token'] ?? ''}');
  }

  Future<String?> recoverSet(String phone, String token, String password, {bool owner = false}) async {
    final ph = normalizePhone(phone);
    final weak = weakPassword(password, phone: ph, owner: owner || members.any((m) => m.role == Role.owner && normalizePhone(m.phone) == ph));
    if (weak != null) return weak;
    return (await _ask(() => repo.publicCall({'action': 'recoverSet', 'phone': ph, 'token': token, 'nph': hashPassword(password)}))).$1;
  }

  String _digits(String t) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) t = t.replaceAll(ar[i], '$i');
    return t.replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// يرسل كوداً إلى [email]. [current] كلمة السر الحالية (تلزم لأي بريد غير المسجل نفسه).
  Future<String?> emailStart(String email, {String current = ''}) async => (await _ask(
    () => repo.serverCall({'action': 'emailStart', 'email': email.trim(), if (current.isNotEmpty) 'cur': hashPassword(current)}),
  )).$1;

  Future<String?> emailConfirm(String code) async {
    final r = await _ask(() => repo.serverCall({'action': 'emailConfirm', 'code': _digits(code)}));
    if (r.$1 != null) return r.$1;
    final m = me;
    if (m != null) {
      m.email = '${r.$2['email'] ?? m.email}';
      m.emailOk = true;
      await repo.upsertLocal(Col.members, m.toMap());
    }
    notifyListeners();
    repo.sync();
    return null;
  }

  /// كود الطوارئ: 20 خانة عشوائية (100 بت) بلا حروف تلتبس، في 5 مجموعات.
  static String newEmergencyCode() {
    const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random.secure();
    return List.generate(5, (_) => List.generate(4, (_) => abc[r.nextInt(abc.length)]).join()).join('-');
  }

  static String emergencyHash(String code) =>
      hashPassword('emg|${code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '')}');

  /// ينشئ كود طوارئ جديداً (ويلغي القديم). يرجع (خطأ، الكود) ويُعرض مرة واحدة ولا يُحفظ على الجهاز.
  Future<(String?, String)> createEmergency(String current) async {
    if (!isOwner) return ('كود الطوارئ للمالك فقط', '');
    final code = newEmergencyCode();
    final r = await _ask(() => repo.serverCall({'action': 'emergencySet', 'cur': hashPassword(current), 'h': emergencyHash(code)}));
    if (r.$1 != null) return (r.$1, '');
    if (repo is SyncRepository) (repo as SyncRepository).hasEmergencyNow = true;
    notifyListeners();
    return (null, code);
  }

  // ---------- 1.59: خانة عُدّلت على جهازين ----------
  List<EditClash> get clashes => [
    for (final x in repo.clashes)
      if (clashTitle(x) != null) x,
  ];

  /// اسم السجل المتعارض، أو null إن لم يعد موجوداً.
  String? clashTitle(EditClash x) => switch (x.collection) {
    Col.files => file(x.id) == null ? null : 'ملف ${file(x.id)!.codeLabel} · ${file(x.id)!.title}',
    Col.clients => client(x.id) == null ? null : 'العميل ${client(x.id)!.name}',
    Col.forms => forms.where((f) => f.id == x.id).map((f) => '${f.name} · ملف ${file(f.fileId)?.codeLabel ?? ''}').firstOrNull,
    Col.requests => request(x.id) == null ? null : 'طلب ${request(x.id)!.title}',
    Col.tasks => tasks.where((t) => t.id == x.id).map((t) => 'مهمة ${t.title}').firstOrNull,
    Col.collections => debt(x.id) == null ? null : 'مديونية ملف ${file(debt(x.id)!.fileId)?.codeLabel ?? ''}',
    Col.attachments => attachments.where((a) => a.id == x.id).map((a) => 'مستند ${a.name}').firstOrNull,
    Col.returns => returnRecords.any((r) => r.id == x.id) ? returnKeyLabel(returnRecords.firstWhere((r) => r.id == x.id).key) : null,
    _ => 'سجل',
  };

  Future<void> settleClash(EditClash x, Set<int> useMine) async {
    await repo.settleClash(x, useMine);
    await _reloading;
    log('حسم تعديل من جهازين: ${clashTitle(x) ?? ''}');
    notifyListeners();
    _done(useMine.isEmpty ? 'تم الإبقاء على الموجود' : 'تم حفظ اختيارك');
  }

  Future<void> addJob(String job) async {
    if (job.trim().isEmpty || jobs.contains(job.trim())) return;
    jobs.add(job.trim());
    await repo.upsert(Col.settings, {'id': 'jobs', 'value': jobs});
    notifyListeners();
    _done('تمت إضافة الوظيفة');
  }

  Future<void> saveHoliday(Holiday h) async {
    final isNewH = !holidays.any((x) => x.id == h.id);
    if (isNewH) holidays.add(h);
    await repo.upsert(Col.holidays, h.toMap());
    log('حفظ إجازة: ${h.name} ${dmy(h.date)}');
    notifyListeners();
    _done(isNewH ? 'تم الحفظ' : 'تم حفظ التعديل');
  }

  /// يثبّت عيداً متوقعاً بتاريخه المعلن: يُحفظ كل يوم منه إجازة رسمية.
  Future<void> confirmExpected(ExpectedHoliday e, DateTime first, int days) async {
    final list = [
      for (var i = 0; i < days; i++)
        Holiday(
          id: '${e.id}-$i',
          date: addDays(first, i),
          name: e.keys.contains('الأضحى') ? (i == 0 ? 'وقفة عرفات (عيد الأضحى)' : 'عيد الأضحى') : e.name,
        ),
    ];
    holidays.addAll(list);
    await repo.upsertMany(Col.holidays, [for (final h in list) h.toMap()]);
    log('تأكيد إجازة: ${e.name} ${dmy(first)} (${daysCount(days)})');
    notifyListeners();
    _done('تم حفظ الإجازة بتاريخها');
  }

  Future<void> deleteHoliday(Holiday h) async {
    holidays.removeWhere((x) => x.id == h.id);
    await repo.remove(Col.holidays, h.id);
    log('حذف إجازة: ${h.name}');
    notifyListeners();
    _done('تم حذف الإجازة');
  }

  // ---------------- بريد الضرائب ----------------
  /// المالك ومدير المكتب ومن يحددانه.
  /// بريد الضرائب (1.19): بند «بريد الضرائب: عرض» في الصلاحيات، مفعّل للجميع افتراضياً.
  bool get canSeeMail => can('mail.view');

  /// حالة قراءة البريد: unknown (لم يُقرأ بعد)، off (السكريبت القديم: لم يُفعَّل بعد)، local (نسخة بلا خادم)، offline، ok.
  String mailStatus = 'unknown';
  bool mailBusy = false;
  String officeEmail = '';
  DateTime? mailCheckedAt;
  List<MailMsg> mailMsgs = [];
  List<MailFwdCode> mailCodes = [];
  String? _mailFetchedSender;

  void _loadMailCache() {
    try {
      final raw = prefs.getString('mailCache');
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      mailMsgs = (j['msgs'] as List? ?? [])
          .map((e) => MailMsg.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      mailCodes = (j['codes'] as List? ?? [])
          .map((e) => MailFwdCode.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      officeEmail = '${j['office'] ?? ''}';
      mailCheckedAt = DateTime.tryParse('${j['at'] ?? ''}');
      _mailFetchedSender = j['sender'] as String?;
      if (mailCheckedAt != null) mailStatus = 'ok';
    } catch (_) {}
  }

  Future<void> _saveMailCache() => prefs.setString(
    'mailCache',
    jsonEncode({
      'msgs': mailMsgs.map((m) => m.toMap()).toList(),
      'codes': mailCodes.map((c) => c.toMap()).toList(),
      'office': officeEmail,
      'at': mailCheckedAt?.toIso8601String(),
      'sender': _mailFetchedSender,
    }),
  );

  /// يقرأ رسائل المنظومة وأكواد التحويل من بريد المكتب عبر السكريبت. السكريبت القديم يرد «unknown action» = لم يُفعَّل بعد.
  Future<void> fetchMail({bool quiet = false}) async {
    if (mailBusy || !canSeeMail) return;
    if (!repo.isRemote) {
      mailStatus = 'local';
      notifyListeners();
      return;
    }
    if (mailMsgs.isEmpty && mailCheckedAt == null) _loadMailCache();
    mailBusy = true;
    notifyListeners();
    try {
      final r = await repo.serverCall({
        'action': 'mail',
        'sender': mailSender,
        'days': 120,
      });
      final known = mailMsgs.map((m) => m.id).toSet();
      // أول قراءة أو تغيّر عنوان المرسل: الرسائل القديمة لا تُعتبر جديدة ولا يصل عنها إشعار.
      final firstLoad =
          mailCheckedAt == null || _mailFetchedSender != mailSender;
      _mailFetchedSender = mailSender;
      mailMsgs =
          (r['msgs'] as List? ?? [])
              .map((e) => MailMsg.fromMap(Map<String, dynamic>.from(e)))
              .toList()
            ..sort((a, b) => b.at.compareTo(a.at));
      mailCodes =
          (r['codes'] as List? ?? [])
              .map((e) => MailFwdCode.fromMap(Map<String, dynamic>.from(e)))
              .toList()
            ..sort((a, b) => b.at.compareTo(a.at));
      officeEmail = '${r['office'] ?? ''}';
      mailCheckedAt = DateTime.now();
      mailStatus = 'ok';
      await _saveMailCache();
      if (!firstLoad && me != null) {
        for (final m in mailMsgs.where((m) => !known.contains(m.id))) {
          if (notices.any((n) => n.ref == 'mail:${m.id}' && n.userId == me!.id))
            continue;
          final c = mailClientOf(m);
          await _notify(
            me!.id,
            'doc',
            'رسالة جديدة من منظومة الضرائب',
            '${c?.name ?? m.to}${m.subject.isNotEmpty ? ' · ${m.subject}' : ''}',
            'mail:${m.id}',
          );
        }
      }
    } on SyncException catch (e) {
      mailStatus = e.message.contains('unknown action')
          ? 'off'
          : (e.code == 'offline' ? 'offline' : 'error');
      if (mailMsgs.isEmpty) _loadMailCache();
      if (e.message.contains('unknown action')) mailStatus = 'off';
    } catch (_) {
      mailStatus = 'error';
    }
    mailBusy = false;
    notifyListeners();
  }

  /// العميل صاحب الرسالة: من بريده (المرسل إليه الأصلي)، أو من رقم التسجيل الضريبي المكتوب في الرسالة.
  Client? mailClientOf(MailMsg m) {
    final to = m.to.toLowerCase();
    for (final c in clients) {
      final e = c.email.trim().toLowerCase();
      if (e.isNotEmpty && to.contains(e)) return c;
    }
    final f = mailFileOf(m);
    if (f != null && f.clientIds.isNotEmpty) return client(f.clientIds.first);
    return null;
  }

  /// الملف المرتبط بالرسالة: رقم التسجيل الضريبي (9 أرقام) في العنوان أو النص، وإلا أول ملف ضريبي للعميل.
  OfficeFile? mailFileOf(MailMsg m) {
    final text = normSearch('${m.subject} ${m.body}');
    final regs = RegExp(
      r'(?<![0-9])([0-9]{3})[- ]?([0-9]{3})[- ]?([0-9]{3})(?![0-9])',
    ).allMatches(text).map((x) => '${x[1]}${x[2]}${x[3]}').toSet();
    for (final f in files) {
      final r = f.regNo.replaceAll(RegExp(r'[^0-9]'), '');
      if (r.length == 9 && regs.contains(r)) return f;
    }
    final to = m.to.toLowerCase();
    for (final c in clients) {
      final e = c.email.trim().toLowerCase();
      if (e.isNotEmpty && to.contains(e))
        return files
            .where((f) => f.clientIds.contains(c.id) && f.isTax)
            .firstOrNull;
    }
    return null;
  }

  /// كود تأكيد التحويل الخاص ببريد عميل (أحدثه).
  MailFwdCode? fwdCodeOf(String email) {
    final e = email.trim().toLowerCase();
    if (e.isEmpty) return null;
    return mailCodes.where((c) => c.email.toLowerCase() == e).firstOrNull;
  }

  /// آخر رسالة وصلت من بريد العميل.
  MailMsg? lastMailOf(Client c) {
    final e = c.email.trim().toLowerCase();
    if (e.isEmpty) return null;
    return mailMsgs.where((m) => m.to.toLowerCase().contains(e)).firstOrNull;
  }

  /// مربوط = وصل كود تحويل من بريده أو وصلت منه رسالة.
  bool isMailLinked(Client c) =>
      fwdCodeOf(c.email) != null || lastMailOf(c) != null;

  Future<void> setMailSender(String v) async {
    mailSender = v.trim();
    await repo.upsert(Col.settings, {'id': 'mailSender', 'value': mailSender});
    log('تعديل عنوان مرسل المنظومة');
    notifyListeners();
    _done('تم حفظ عنوان مرسل المنظومة');
    await fetchMail(quiet: true);
  }

  Future<void> setMailViewer(String memberId, bool on) async {
    on ? mailViewers.add(memberId) : mailViewers.remove(memberId);
    await repo.upsert(Col.settings, {
      'id': 'mailViewers',
      'value': mailViewers.toList(),
    });
    notifyListeners();
    _done(on ? 'تم السماح برؤية بريد الضرائب' : 'تم إلغاء رؤية بريد الضرائب');
  }

  // ---------------- النسخ الاحتياطي ----------------
  /// 1.36: النسخ في مجلد التطبيق الدائم (كانت في المجلد المؤقت الذي يمسحه أندرويد عند امتلاء الذاكرة).
  /// النسخ القديمة تُنقل إليه مرة واحدة.
  Future<Directory> _backupDir() async {
    final d = Directory(p.join(repo.dataRoot.path, 'backups'));
    await d.create(recursive: true);
    final old = Directory(p.join(Directory.systemTemp.path, 'backups'));
    if (old.path != d.path && await old.exists()) {
      try {
        await for (final e in old.list()) {
          if (e is File && e.path.endsWith('.json')) {
            final to = File(p.join(d.path, p.basename(e.path)));
            if (!await to.exists()) await e.copy(to.path);
            await e.delete();
          }
        }
      } catch (_) {}
    }
    return d;
  }

  Future<List<BackupInfo>> listBackups() async {
    final d = await _backupDir();
    final out = <BackupInfo>[];
    await for (final e in d.list()) {
      if (e is File && e.path.endsWith('.json'))
        out.add(BackupInfo(e, (await e.stat()).modified));
    }
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  static const backupKeep = 15;
  static const backupHour = 23; // 11 مساءً بتوقيت الهاتف (القاهرة)

  /// يحتفظ بآخر 15 نسخة فقط.
  Future<File> backupNow({bool auto = false}) async {
    final d = await _backupDir();
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final f = File(
      p.join(
        d.path,
        'alsayeh_backup_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}${two(n.second)}${auto ? '_auto' : ''}.json',
      ),
    );
    await f.writeAsString(
      jsonEncode({
        'app': 'alsayeh-office',
        'at': n.toIso8601String(),
        'data': await repo.loadAll(),
      }),
    );
    final all = await listBackups();
    for (final old in all.skip(backupKeep)) {
      await old.file.delete();
    }
    await prefs.setString('lastBackupAt', n.toIso8601String());
    if (!auto) log('نسخ احتياطي يدوي');
    notifyListeners();
    return f;
  }

  DateTime? get lastBackupAt =>
      DateTime.tryParse(prefs.getString('lastBackupAt') ?? '');

  /// آخر موعد مجدول للنسخة التلقائية (11 مساءً اليوم إن حلّ، وإلا 11 مساءً أمس).
  static DateTime lastBackupSlot(DateTime now) {
    final todaySlot = DateTime(now.year, now.month, now.day, backupHour);
    return now.isBefore(todaySlot)
        ? addDays(todaySlot, -1)
        : todaySlot;
  }

  /// موعد النسخة التلقائية القادمة.
  static DateTime nextBackupSlot(DateTime now) =>
      addDays(lastBackupSlot(now), 1);

  /// نسخة تلقائية كل يوم 11 مساءً؛ لو التطبيق كان مقفولاً وقتها تُعمل عند أول فتح بعده.
  static bool backupDue(DateTime? last, DateTime now) =>
      last == null || last.isBefore(lastBackupSlot(now));

  bool _backingUp = false;
  Future<void> autoBackupIfDue() async {
    // النسخ الاحتياطي للمالك ومدير المكتب فقط (قراره 6): فيه كل بيانات المكتب.
    if (!canManage) return;
    if (_backingUp || !backupDue(lastBackupAt, DateTime.now())) return;
    _backingUp = true;
    try {
      await backupNow(auto: true);
    } catch (_) {
    } finally {
      _backingUp = false;
    }
  }

  /// 1.36: ما سيتغير لو استُرجعت النسخة، لرسالة التنبيه: (سجلات تُحذف، سجلات تُستبدل، تاريخ النسخة).
  Future<({int removed, int replaced, DateTime? at})?> backupImpact(
    File f,
  ) async {
    try {
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (raw['app'] != 'alsayeh-office') return null;
      final data = raw['data'] as Map<String, dynamic>;
      final now = await repo.loadAll();
      var removed = 0, replaced = 0;
      for (final c in Col.all) {
        if (c == Col.members) continue;
        final ids = {
          for (final x in (data[c] as List? ?? const [])) '${(x as Map)['id']}',
        };
        for (final x in now[c] ?? const <Map<String, dynamic>>[]) {
          ids.contains('${x['id']}') ? replaced++ : removed++;
        }
      }
      return (
        removed: removed,
        replaced: replaced,
        at: DateTime.tryParse('${raw['at'] ?? ''}'),
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> restoreBackup(File f) async {
    try {
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (raw['app'] != 'alsayeh-office')
        return 'الملف ليس نسخة احتياطية لتطبيق السايح';
      final data = (raw['data'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(
          k,
          (v as List).map((e) => Map<String, dynamic>.from(e)).toList(),
        ),
      );
      // 1.36: الأعضاء وكلمات مرورهم لا ترجع مع النسخة (حتى لا يرجع عضو محذوف أو كلمة مرور قديمة).
      data[Col.members] = members.map((m) => m.toMap()).toList();
      await backupNow(auto: true);
      await repo.replaceAll(data);
      await reload();
      log('استرجاع نسخة احتياطية');
      return null;
    } catch (e) {
      return 'تعذّر قراءة النسخة الاحتياطية';
    }
  }

  // ================= 1.21 =================

  // ---------- سجل التواصل ----------
  List<ContactLog> contactsOf(String clientId) =>
      contacts.where((x) => x.clientId == clientId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  /// 1.22: الضغط على اتصال/واتساب لا يسجّل شيئاً؛ يُحفظ «تواصل معلّق»، وعند الرجوع
  /// للتطبيق يُسأل العضو «هل تم التواصل؟»، فيُسجَّل عند «تم» فقط (أندرويد لا يخبر
  /// التطبيق هل أُرسلت الرسالة أو تمت المكالمة).
  PendingContact? pendingContact;

  void startContact(String clientId, String kind, String phone) {
    if (me == null || client(clientId) == null) return;
    pendingContact = PendingContact(clientId, kind, phone, appClock());
  }

  /// التواصل المعلّق إن كان حديثاً (أقل من 6 ساعات)؛ الأقدم يُهمل بلا سؤال.
  PendingContact? takePendingContact() {
    final x = pendingContact;
    pendingContact = null;
    if (x == null || appClock().difference(x.at).inHours >= 6) return null;
    return x;
  }

  Future<ContactLog?> confirmContact(
    PendingContact x, {
    String note = '',
  }) async {
    final r = await logContact(
      x.clientId,
      x.kind,
      x.phone,
      at: x.at,
      note: note,
    );
    if (r != null) _done('تم تسجيل ${r.kindLabel} في سجل التواصل');
    return r;
  }

  /// اتصال أو واتساب أكّد العضو حدوثه: يُسجَّل بتاريخه وفاعله.
  Future<ContactLog?> logContact(
    String clientId,
    String kind,
    String phone, {
    DateTime? at,
    String note = '',
  }) async {
    final m = me;
    if (m == null || client(clientId) == null) return null;
    final x = ContactLog(
      id: newId(),
      clientId: clientId,
      memberId: m.id,
      kind: kind,
      phone: phone,
      note: note.trim(),
      at: at ?? appClock(),
    );
    contacts.add(x);
    notifyListeners();
    await repo.upsert(Col.contacts, x.toMap());
    return x;
  }

  bool canEditContact(ContactLog x) => canManage || x.memberId == me?.id;

  Future<void> setContactNote(ContactLog x, String note) async {
    if (!canEditContact(x)) return;
    x.note = note.trim();
    notifyListeners();
    await repo.upsert(Col.contacts, x.toMap());
    _done('تم حفظ الملاحظة');
  }

  Future<void> deleteContact(ContactLog x) async {
    if (!canEditContact(x)) return;
    contacts.removeWhere((c) => c.id == x.id);
    notifyListeners();
    await repo.remove(Col.contacts, x.id);
    _done('تم حذف السجل');
  }

  // ---------- قوالب الطلبات (1.23) ----------
  String get disputeLawNo => '${reqTpl[ReqTplIds.dispute]?['lawNo'] ?? '152'}';
  String get disputeLawYear =>
      '${reqTpl[ReqTplIds.dispute]?['lawYear'] ?? '2026'}';

  /// قائمة «علي النموذج رقم» في صحيفة الطعن: الافتراضية وما أُضيف من «إضافة جديد».
  List<String> get appealFormTypes => [
    ...kAppealFormTypes,
    for (final x in (reqTpl[ReqTplIds.appealTypes]?['list'] as List? ?? []))
      if (!kAppealFormTypes.contains('$x')) '$x',
  ];

  /// 1.44: أرقام النماذج المضافة لقائمة صحيفة الطعن (غير الأساسية).
  List<String> get customAppealFormTypes => [
    for (final x in (reqTpl[ReqTplIds.appealTypes]?['list'] as List? ?? []))
      if (!kAppealFormTypes.contains('$x')) '$x',
  ];

  /// أوقات الإضافة المحفوظة مع القائمة نفسها (1.44).
  Map<String, int> get _appealTimes => {
    for (final e
        in (reqTpl[ReqTplIds.appealTypes]?['meta'] as Map? ?? {}).entries)
      '${e.key}': (e.value as num?)?.toInt() ?? 0,
  };

  int appealTypeCreatedAt(String t) =>
      _appealTimes[t] ?? kindMeta[kindMetaKey(kAppealMetaCat, t)] ?? 0;

  Duration? appealTypeEditLeft(String t) => customAppealFormTypes.contains(t)
      ? kindEditLeft(appealTypeCreatedAt(t), nowMs)
      : null;

  bool canEditAppealType(String t) =>
      canManage && appealTypeEditLeft(t) != null;

  Future<void> _saveAppealTypes(List<String> list, Map<String, int> meta) =>
      _saveTpl({'id': ReqTplIds.appealTypes, 'list': list, 'meta': meta});

  /// 1.44: تعديل رقم نموذج مضاف في قائمة صحيفة الطعن خلال مهلته، ويسري على الطلبات المحفوظة به
  /// (الخانة، واسم الطلب إن كان الاسم التلقائي). ملفات PDF وWord المخرجة سابقاً تبقى كما هي.
  Future<String?> renameAppealFormType(String old, String newName) async {
    final n = newName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty) return 'اكتب رقم النموذج واسمه';
    if (!canEditAppealType(old)) return 'انتهت مهلة تعديل الاسم، فأصبح نهائياً';
    if (n == old) return null;
    if (appealFormTypes.contains(n)) return 'يوجد نموذج بنفس الاسم';
    final at = appealTypeCreatedAt(old);
    final list = [for (final x in customAppealFormTypes) x == old ? n : x];
    final meta = _appealTimes..remove(old);
    meta[n] = at;
    await _saveAppealTypes(list, meta);
    kindMeta.remove(kindMetaKey(kAppealMetaCat, old));
    kindMeta[kindMetaKey(kAppealMetaCat, n)] = at;
    await _saveKindMeta();
    var recs = 0;
    for (final r in requests) {
      if ('${r.values['formType'] ?? ''}' != old) continue;
      r.values['formType'] = n;
      if (r.title == 'صحيفة طعن على نموذج $old')
        r.title = 'صحيفة طعن على نموذج $n';
      await repo.upsert(Col.requests, r.toMap());
      recs++;
    }
    log(
      'تعديل «$old» إلى «$n» في نماذج صحيفة الطعن${recs > 0 ? ' و$recs من الطلبات' : ''}',
    );
    notifyListeners();
    _done('تم تعديل الاسم');
    return null;
  }

  Future<String?> deleteAppealFormType(String t) async {
    if (!canEditAppealType(t)) return 'انتهت مهلة الحذف، فأصبح الاسم نهائياً';
    final list = [
      for (final x in customAppealFormTypes)
        if (x != t) x,
    ];
    await _saveAppealTypes(list, _appealTimes..remove(t));
    kindMeta.remove(kindMetaKey(kAppealMetaCat, t));
    await _saveKindMeta();
    log('حذف «$t» من نماذج صحيفة الطعن');
    notifyListeners();
    _done('تم الحذف من القائمة');
    return null;
  }

  int requestsOfAppealType(String t) =>
      requests.where((r) => '${r.values['formType'] ?? ''}' == t).length;

  List<CustomFormSpec> get customTemplates =>
      reqTpl.entries
          .where((e) => e.key.startsWith(ReqTplIds.customPrefix))
          .map((e) => CustomFormSpec.fromMap(e.value))
          .toList()
        ..sort((a, b) => a.title.compareTo(b.title));

  /// كل القوالب: المدمجة بترتيبها ثم المضافة.
  List<FormDef> get requestTemplates => [
    ...builtInForms(lawNo: disputeLawNo, lawYear: disputeLawYear),
    ...customTemplates.map(customForm),
  ];

  FormDef? templateDef(String id) =>
      requestTemplates.where((d) => d.id == id).firstOrNull;

  List<OfficeRequest> get visibleRequests {
    if (!can('requests.view')) return [];
    final ids = visibleFiles.map((f) => f.id).toSet();
    return requests.where((r) => ids.contains(r.fileId)).toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
  }

  List<OfficeRequest> requestsOf(String fileId) =>
      visibleRequests.where((r) => r.fileId == fileId).toList();

  List<OfficeRequest> requestsOfRecord(String recordId) => recordId.isEmpty
      ? const []
      : visibleRequests.where((r) => r.recordId == recordId).toList();

  OfficeRequest? request(String? id) =>
      requests.where((r) => r.id == id).firstOrNull;

  /// المأموريات المسجلة في الملف (للاختيار لو اثنتان).
  List<String> fileOffices(OfficeFile? f) {
    if (f == null) return const [];
    bool ok(String x) => x.trim().isNotEmpty && x.trim() != 'لا يوجد';
    if (f.combined) return [if (ok(f.mamuriya)) f.mamuriya.trim()];
    return [
      if (ok(f.mamuriyaIncome)) f.mamuriyaIncome.trim(),
      if (ok(f.mamuriyaVat)) f.mamuriyaVat.trim(),
    ];
  }

  /// 1.59: دليل المأموريات بالاسم كما يُكتب في الطلب.
  TaxOffice? officeByName(String name) {
    final n = normSearch(name);
    return n.isEmpty ? null : taxOffices.where((o) => normSearch(o.name) == n).firstOrNull;
  }

  /// منطقة المأمورية وعنوانها من الدليل لخانات الطلب التي تطلبهما.
  Map<String, String> officeDetails(FormDef def, String name) {
    final o = officeByName(name);
    final keys = {for (final i in def.inputs) i.key};
    return {
      if (o != null && keys.contains('office_region')) 'office_region': o.region,
      if (o != null && keys.contains('office_address')) 'office_address': o.address,
    };
  }

  /// 1.59: بيانات الممول التي لا مكان لها في الملف ولا العميل: تُؤخذ من آخر طلب محفوظ للملف نفسه.
  static const _remembered = {
    'phone', 'email', 'fax', 'landline', 'nationalId', 'taxpayerNid', 'taxpayerNidDate', 'nationality', 'building', 'street', 'district', 'markaz', 'governorate',
    'postalCode', 'website', 'tradeName', 'commercialRegister', 'crIssuer', 'crDate', 'activity', 'subActivity', 'activityStart', 'address', 'activityAddress', 'mailAddress',
    'manager', 'managerId', 'managerNationality', 'legalRep', 'capital', 'capitalInvested', 'capitalIssued', 'capitalPaid', 'foundDate', 'contractIssuer', 'notarizationNo',
    'ministerialDecree', 'decreeDate', 'licenseNo', 'licenseDate', 'licenseIssuer', 'importCard', 'fileNoExt', 'branches',
  };
  static final _addrKey = RegExp(r'^(actAddr|mailAddr|resAddr|homeAddr|address)\d*_');

  Map<String, dynamic> _fromLastRequests(FormDef def, OfficeFile f) {
    final wanted = {
      for (final i in def.inputs)
        if (!kSignerGroups.contains(i.group) && (_remembered.contains(i.key) || _addrKey.hasMatch(i.key))) i.key,
    };
    final out = <String, dynamic>{};
    final list = requests.where((r) => r.fileId == f.id && !r.id.startsWith(demoPrefix)).toList()..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    for (final r in list) {
      final d = templateDef(r.templateId);
      if (d == null) continue;
      for (final i in d.inputs) {
        // الرقم القومي في أغلب القوالب لمقدّم الطلب لا للممول.
        if (kSignerGroups.contains(i.group)) continue;
        final v = r.values[i.key];
        if (v == null || v is List || '$v'.trim().isEmpty || isPlaceholderValue('$v'.trim())) continue;
        if (wanted.contains(i.key)) out.putIfAbsent(i.key, () => v);
        if (i.key == 'nationalId' && wanted.contains('taxpayerNid')) out.putIfAbsent('taxpayerNid', () => v);
        if (i.key == 'taxpayerNid' && wanted.contains('nationalId')) out.putIfAbsent('nationalId', () => v);
      }
    }
    return out;
  }

  /// قيم أولية لطلب جديد من بيانات الملف وعميله، وكلها قابلة للتعديل قبل الحفظ.
  Map<String, dynamic> requestAutofill(
    FormDef def,
    OfficeFile? f, {
    String office = '',
  }) {
    final cs = [for (final id in f?.clientIds ?? const <String>[]) ?client(id)];
    final phones = cs.expand((c) => c.phones).map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    final mobile = phones.where((x) => normalizePhone(x).startsWith('01')).firstOrNull;
    final landline = phones.where((x) => !normalizePhone(x).startsWith('01')).firstOrNull;
    final mail = cs.map((c) => c.email.trim()).where((x) => x.isNotEmpty).firstOrNull;
    final officeName = office.isNotEmpty ? office : (fileOffices(f).firstOrNull ?? '');
    final out = <String, dynamic>{};
    String fileNo(OfficeFile f) =>
        f.fileNo.where((x) => x.trim().isNotEmpty).join(' / ');
    for (final i in def.inputs) {
      final v = switch (i.src) {
        FSrc.office => officeName,
        FSrc.taxpayer => f?.title ?? '',
        FSrc.regNo => f?.regNo ?? '',
        FSrc.fileNo => f == null ? '' : fileNo(f),
        FSrc.activity => f?.activity ?? '',
        FSrc.entity =>
          f == null ? '' : (f.isLegalEntity ? 'شخص اعتباري' : 'فردي'),
        FSrc.address => f?.address ?? '',
        FSrc.phone => mobile ?? landline ?? '',
        FSrc.email => mail ?? '',
        FSrc.commercialRegister => f?.commercialRegister ?? '',
        FSrc.signerName => kDefaultSignerName,
        FSrc.signerRole => kDefaultSignerRole,
        FSrc.today => dmy(DateTime.now()),
        FSrc.fyStart => f == null ? '' : '${f.fyStartDay}/${f.fyStartMonth}',
        FSrc.fyEnd => f == null ? '' : fyEndOf(f.fyStartDay, f.fyStartMonth),
        // خانات للممول أو المأمورية بلا مصدر محدد في القالب.
        FSrc.none when !kSignerGroups.contains(i.group) => switch (i.key) {
          'office_name' => officeName,
          'fileNo' => f == null ? '' : fileNo(f),
          'commercialRegister' => f?.commercialRegister ?? '',
          'landline' => landline ?? '',
          _ => '',
        },
        FSrc.none => '',
      };
      // النص التوضيحي بين قوسين مربعين (مثل «[العنوان]») ليس بياناً: تبقى الخانة فارغة بالنقط
      final t = '$v'.trim();
      if (t.isNotEmpty && !isPlaceholderValue(t)) out[i.key] = v;
    }
    officeDetails(def, officeName).forEach((k, v) {
      if (v.isNotEmpty) out.putIfAbsent(k, () => v);
    });
    if (f != null) _fromLastRequests(def, f).forEach((k, v) => out.putIfAbsent(k, () => v));
    // طلب إنهاء المنازعة: نوع الضريبة يختاره العضو بنفسه، بلا تعليم تلقائي (قراره 2026-12-23، 1.25).
    if (def.id == 'eta-1-appeal-petition' && f != null) {
      final t = f.typeNames.map(appealTaxFor).whereType<String>().firstOrNull;
      if (t != null) out['taxType'] = t;
    }
    return out;
  }

  /// 1.25 (قراره 2026-12-23 21:19): طلبات تجربة لمراجعة الشكل؛ لكل ملف ضريبي مسجل طلب واحد من كل قالب،
  /// كل الخانات مملوءة بالحد الأقصى للحروف. بيانات الملف تبقى كما هي والناقص وهمي داخل الطلب فقط.
  /// للمالك فقط. لا تُرفع ملفات PDF أو Word (تُخرج عند الفتح من البيانات)، فلا تثقل المزامنة.
  /// المعرّف ثابت لكل ملف وقالب، فالضغط مرة ثانية لا يكرر شيئاً.
  static const demoPrefix = 'demo-';
  List<OfficeFile> get demoTargetFiles =>
      visibleFiles.where((f) => f.isTax).toList();
  int get demoMissing {
    final ids = {for (final r in requests) r.id};
    var n = 0;
    for (final f in demoTargetFiles) {
      for (final d in requestTemplates) {
        if (!ids.contains('$demoPrefix${f.id}-${d.id}')) n++;
      }
    }
    return n;
  }

  Future<int> addDemoRequests() async {
    if (!isOwner) return 0;
    final ts = requestTemplates;
    final lims = {for (final d in ts) d.id: formInputLimits(d)};
    final ids = {for (final r in requests) r.id};
    final out = <Map<String, dynamic>>[];
    var vi = 0;
    for (final f in demoTargetFiles) {
      for (final d in ts) {
        final id = '$demoPrefix${f.id}-${d.id}';
        if (ids.contains(id)) continue;
        final v = demoValues(d, lims[d.id]!, requestAutofill(d, f), vi);
        final r = OfficeRequest(
          id: id,
          fileId: f.id,
          templateId: d.id,
          title: '${d.title} - تجربة',
          values: v,
          status: ReqStatus.all[vi % ReqStatus.all.length],
          notes:
              'طلب تجربة لمراجعة الشكل: كل الخانات مملوءة بالحد الأقصى للحروف',
          createdBy: me?.id ?? '',
        );
        vi++;
        requests.add(r);
        out.add(r.toMap());
      }
    }
    if (out.isEmpty) return 0;
    notifyListeners();
    await repo.upsertMany(Col.requests, out);
    log('إضافة ${out.length} طلب تجربة لـ${demoTargetFiles.length} ملف');
    return out.length;
  }

  /// يحفظ الطلب: يولّد PDF وWord باسم الطلب ويضيفهما لمستندات الملف، ثم يسجل الطلب في «الطلبات المقدمة».
  /// [f] = null يعني أن رقم التسجيل غير موجود في الملفات: يُفتح ملف ضريبي جديد (بلا عميل) من بيانات الطلب.
  Future<OfficeRequest?> saveRequest({
    required FormDef def,
    required Map<String, dynamic> values,
    required String title,
    OfficeFile? f,
    OfficeRequest? editing,
    String recordId = '',
    DateTime? submittedAt,
    String status = ReqStatus.submitted,
    String notes = '',
  }) async {
    if (!can(editing == null ? 'requests.add' : 'requests.edit')) return null;
    var file = f;
    if (file == null) {
      final t = '${values['taxpayer'] ?? ''}'.trim();
      file = OfficeFile(
        id: newId(),
        code: nextFileCode,
        kind: FileKind.tax,
        clientIds: [],
        title: t.isEmpty ? title : t,
        regNo: '${values['regNo'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), ''),
        activity: '${values['activity'] ?? ''}'.trim(),
        address: '${values['address'] ?? values['activityAddress'] ?? ''}'
            .trim(),
        commercialRegister: '${values['commercialRegister'] ?? ''}'.trim(),
        mamuriya: '${values['office'] ?? ''}'.trim(),
        notes: 'فُتح تلقائياً من طلب «$title»',
      );
      files.add(file);
      await _bumpFileCode(file.code);
      await repo.upsert(Col.files, file.toMap());
      log('فتح ملف ${file.codeLabel} تلقائياً من طلب: ${file.title}');
    }
    final r =
        editing ??
        OfficeRequest(
          id: newId(),
          fileId: file.id,
          templateId: def.id,
          title: title,
          createdBy: me?.id ?? '',
        );
    final decided = editing == null ? status == ReqStatus.accepted : editing.status != status;
    r
      ..fileId = file.id
      ..title = title
      ..values = Map<String, dynamic>.from(values)
      ..recordId = recordId
      ..status = status
      ..notes = notes
      // 1.26: الطلب يُسجَّل أولاً بلا ملفات، ثم يُلحق PDF وWord في الخلفية ([attachRequestFiles]).
      // في التعديل تُفصل الملفات القديمة حتى لا يظهر محتوى قديم؛ لو أُغلق التطبيق قبل
      // الإلحاق يُخرج الطلب من بياناته عند فتحه.
      ..pdfId = ''
      ..wordId = '';
    if (submittedAt != null) r.submittedAt = submittedAt;
    if (editing == null) requests.add(r);
    notifyListeners();
    await repo.upsert(Col.requests, r.toMap());
    if (decided) await _applyLaw6Decision(r);
    log(
      '${editing == null ? 'إعداد' : 'تعديل'} طلب «$title» · ملف ${file.codeLabel}',
    );
    _done(
      f == null
          ? 'تم حفظ الطلب وفتح الملف ${file.codeLabel}'
          : (editing == null ? 'تم حفظ الطلب في الملف' : 'تم حفظ التعديل'),
    );
    return r;
  }

  /// الطلبات التي تُجهَّز ملفاتها الآن (1.26).
  final Set<String> requestFilesPending = {};

  /// آخر تجهيز مطلوب لطلب ملفاته قيد التجهيز (1.29): يُنفَّذ بعد الجاري بدل أن يُهمل.
  final Map<String, Future<(Uint8List, Uint8List)> Function()>
  _requestFilesNext = {};

  /// قبل إغلاق البرنامج: ملفات الطلبات قيد التجهيز، ثم الكتابة على القرص والمزامنة.
  Future<void> shutdown() async {
    for (var i = 0; i < 200 && requestFilesPending.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await repo.drain();
  }

  /// يُخرج PDF وWord للطلب ويلحقهما به بعد تسجيله (1.26)، والرفع للخادم في الخلفية.
  /// [build] يعيد (PDF، Word)، وقد يرمي إن تعذّر رسم ثابت للصفحات.
  /// 1.29: لو عُدّل الطلب والتجهيز السابق لم ينتهِ، يُلحق ملفا آخر تعديل فقط،
  /// ويُربط الطلب بالمرفقين اللذين أُنشئا له (لا بآخر مرفق في القائمة).
  Future<void> attachRequestFiles(
    OfficeRequest r,
    Future<(Uint8List, Uint8List)> Function() build,
  ) async {
    if (!requestFilesPending.add(r.id)) {
      _requestFilesNext[r.id] = build;
      return;
    }
    notifyListeners();
    var next = build;
    try {
      while (true) {
        final (pdf, docx) = await next();
        final newer = _requestFilesNext.remove(r.id);
        if (newer != null) {
          next = newer; // بيانات أحدث: تُهمل هذه الملفات
          continue;
        }
        final f = file(r.fileId);
        final pdfA = await addAttachment(
          f: f,
          fileIdOverride: r.fileId,
          name: r.title,
          bytes: pdf,
          mime: 'pdf',
          formId: r.recordId,
          quiet: true,
        );
        final wordA = await addAttachment(
          f: f,
          fileIdOverride: r.fileId,
          name: r.title,
          bytes: docx,
          mime: 'word',
          ext: 'docx',
          formId: r.recordId,
          quiet: true,
        );
        r
          ..pdfId = pdfA?.id ?? r.pdfId
          ..wordId = wordA?.id ?? r.wordId;
        await repo.upsert(Col.requests, r.toMap());
        final later = _requestFilesNext.remove(r.id);
        if (later == null) break;
        next = later; // عُدّل أثناء الإلحاق: تُجهَّز ملفات آخر تعديل
      }
    } catch (e) {
      _requestFilesNext.remove(r.id);
      log('تعذّر تجهيز ملفات الطلب «${r.title}»: $e');
      _done('تعذّر تجهيز ملف الطلب الآن، ويُخرج من بياناته عند فتحه');
    } finally {
      requestFilesPending.remove(r.id);
      notifyListeners();
    }
  }

  /// قبول 10/1 ينقل الملف للقانون 6، وقبول 11/1 يعيده للقانون 91 من أول السنة التالية؛
  /// والرجوع عن القبول يلغي الأثر. يعيد تنبيه العدول المبكر إن وُجد.
  Future<String?> _applyLaw6Decision(OfficeRequest r) async {
    final f = file(r.fileId);
    if (f == null || !f.isTax) return null;
    final ok = r.status == ReqStatus.accepted;
    // الخادم لا يقبل تعديل الملف إلا ممن يملك صلاحيته.
    if ((r.templateId == kLaw6RequestId || r.templateId == kLaw6WithdrawalId) && !can('taxFiles.edit')) {
      return ok ? 'لم يتغير قانون الملف: يلزم أن يختار «مقبول» من يملك صلاحية تعديل الملفات الضريبية.' : null;
    }
    final before = jsonEncode(f.toMap());
    String? warn;
    if (r.templateId == kLaw6RequestId) {
      if (ok) {
        f
          ..law6 = true
          ..law6Status = ReqStatus.accepted
          ..law6End = null;
      } else if (f.law6 && f.law6Status == ReqStatus.accepted && !requests.any((x) => x.id != r.id && x.fileId == f.id && x.templateId == kLaw6RequestId && x.status == ReqStatus.accepted)) {
        f.law6Status = r.status == ReqStatus.rejected ? ReqStatus.rejected : ReqStatus.submitted;
      }
    } else if (r.templateId == kLaw6WithdrawalId && f.law6) {
      if (ok) {
        f.law6End ??= law6DefaultEnd(today());
        warn = law6EarlyWithdrawalNote(f, requests, r.submittedAt);
      } else if (!requests.any((x) => x.id != r.id && x.fileId == f.id && x.templateId == kLaw6WithdrawalId && x.status == ReqStatus.accepted)) {
        f.law6End = null;
      }
    }
    if (jsonEncode(f.toMap()) == before) return warn;
    notifyListeners();
    await repo.upsert(Col.files, f.toMap());
    log('${f.law6End != null ? 'عودة للقانون 91' : 'تحديث خضوع قانون 6'} · ملف ${f.codeLabel}: ${f.title}');
    return warn;
  }

  Future<String?> setRequestStatus(
    OfficeRequest r, {
    String? status,
    DateTime? submittedAt,
  }) async {
    if (!can('requests.edit')) return null;
    if (status != null) r.status = status;
    if (submittedAt != null) r.submittedAt = submittedAt;
    notifyListeners();
    await repo.upsert(Col.requests, r.toMap());
    log('متابعة طلب «${r.title}»: ${ReqStatus.label(r.status)}');
    final warn = status == null ? null : await _applyLaw6Decision(r);
    _done('تم حفظ الحالة');
    return warn;
  }

  /// حذف الطلب من «الطلبات المقدمة». ملفا PDF وWord يبقيان في مستندات الملف.
  Future<void> deleteRequest(OfficeRequest r) async {
    if (!can('requests.delete')) return;
    requests.removeWhere((x) => x.id == r.id);
    notifyListeners();
    await repo.remove(Col.requests, r.id);
    log('حذف طلب «${r.title}»');
    _done('تم حذف الطلب');
  }

  Future<void> _saveTpl(Map<String, dynamic> m) async {
    reqTpl['${m['id']}'] = m;
    notifyListeners();
    await repo.upsert(Col.reqTemplates, m);
  }

  /// رقم قانون إنهاء المنازعات وسنته (للمالك والمدير؛ الباقي من الطلب ثابت).
  Future<void> setDisputeLaw(String no, String year) async {
    if (!can('requests.templates')) return;
    await _saveTpl({
      'id': ReqTplIds.dispute,
      'lawNo': no.trim(),
      'lawYear': year.trim(),
    });
    log('تعديل قانون طلب إنهاء المنازعة: رقم $no لسنة $year');
    _done('تم حفظ رقم القانون');
  }

  /// «إضافة جديد» في قائمة «علي النموذج رقم»: يُحفظ في القائمة للجميع.
  Future<void> addAppealFormType(String t) async {
    final v = t.trim();
    if (v.isEmpty || appealFormTypes.contains(v)) return;
    if (!can('requests.add') && !can('requests.templates')) return;
    final list = [
      for (final x in (reqTpl[ReqTplIds.appealTypes]?['list'] as List? ?? []))
        '$x',
      v,
    ];
    final at = nowMs;
    await _saveAppealTypes(list, _appealTimes..[v] = at);
    if (canManage) {
      kindMeta[kindMetaKey(kAppealMetaCat, v)] = at;
      await _saveKindMeta();
    }
    log('إضافة «$v» لقائمة نماذج صحيفة الطعن');
  }

  Future<void> saveCustomTemplate(CustomFormSpec c) async {
    if (!can('requests.templates')) return;
    final isNew = !reqTpl.containsKey(c.id);
    await _saveTpl(c.toMap());
    log('${isNew ? 'إضافة' : 'تعديل'} قالب طلب: ${c.title}');
    _done(isNew ? 'تم حفظ القالب' : 'تم حفظ التعديل');
  }

  Future<void> deleteCustomTemplate(String id) async {
    if (!can('requests.templates')) return;
    final t = reqTpl.remove(id);
    notifyListeners();
    await repo.remove(Col.reqTemplates, id);
    log('حذف قالب طلب: ${t?['title'] ?? ''}');
    _done('تم حذف القالب');
  }

  // ---------- الحجز والتحصيل ----------
  List<DebtCase> get visibleDebts {
    if (!can('collection.view')) return [];
    final ids = visibleFiles.map((f) => f.id).toSet();
    return debts.where((d) => ids.contains(d.fileId)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<DebtCase> get openDebts {
    final ids = visibleFiles.where((f) => !f.archived).map((f) => f.id).toSet();
    return visibleDebts
        .where((d) => !d.closed && ids.contains(d.fileId))
        .toList();
  }

  List<DebtCase> debtsOf(String fileId) =>
      visibleDebts.where((d) => d.fileId == fileId).toList();

  DebtCase? debt(String? id) => debts.where((d) => d.id == id).firstOrNull;

  Future<void> saveDebt(DebtCase d) async {
    final isNew = !debts.any((x) => x.id == d.id);
    if (!can(isNew ? 'collection.add' : 'collection.edit')) return;
    if (isNew) {
      d.createdBy = me?.id ?? '';
      debts.add(d);
    }
    notifyListeners();
    await repo.upsert(Col.collections, d.toMap());
    final f = file(d.fileId);
    log(
      '${isNew ? 'إضافة' : 'تعديل'} مديونية: ملف ${f?.codeLabel} ${f?.title}',
    );
    _done(isNew ? 'تم حفظ المديونية' : 'تم حفظ التعديل');
  }

  Future<void> deleteDebt(DebtCase d) async {
    if (!can('collection.delete')) return;
    debts.removeWhere((x) => x.id == d.id);
    notifyListeners();
    await repo.remove(Col.collections, d.id);
    final f = file(d.fileId);
    log('حذف مديونية: ملف ${f?.codeLabel} ${f?.title}');
    _done('تم حذف المديونية');
  }

  Future<void> setInstallmentPaid(DebtCase d, Installment i, bool paid) async {
    if (!can('collection.edit')) return;
    i.paidAt = paid ? DateTime.now() : null;
    i.paidBy = paid ? (me?.id ?? '') : '';
    notifyListeners();
    await repo.upsert(Col.collections, d.toMap());
    _done(paid ? 'تم تسجيل سداد القسط' : 'تم إلغاء سداد القسط');
  }

  /// يقسم مبلغاً على عدد أقساط شهرية تبدأ من تاريخ.
  static List<Installment> splitInstallments(
    double total,
    int count,
    DateTime first,
  ) {
    if (count <= 0) return [];
    final each = (total / count * 100).floor() / 100;
    final out = <Installment>[];
    for (var k = 0; k < count; k++) {
      final last = k == count - 1;
      final amt = last ? total - each * (count - 1) : each;
      final due = DateTime(first.year, first.month + k, 1);
      final day = math.min(first.day, DateTime(due.year, due.month + 1, 0).day);
      out.add(
        Installment(
          id: newId(),
          due: DateTime(due.year, due.month, day),
          amount: amt == amt.roundToDouble()
              ? '${amt.round()}'
              : amt.toStringAsFixed(2),
        ),
      );
    }
    return out;
  }

  // ---------- ما وفّره المكتب ----------
  /// الربط الأصلي = أثر نموذج الربط، والنهائي = أثر آخر قرار أو حكم لنفس الملف والفترة ونوع الضريبة (قراره).
  List<SavingRow> savingsOfFiles(Iterable<OfficeFile> fl) {
    final out = <SavingRow>[];
    final ids = fl.map((f) => f.id).toSet();
    DateTime when(TaxForm x) => x.issueDate ?? x.outgoingDate ?? x.createdAt;
    bool sameTypes(TaxForm a, TaxForm b) {
      final ta = a.taxList.toSet(), tb = b.taxList.toSet();
      if (ta.isEmpty || tb.isEmpty) return ta.isEmpty && tb.isEmpty;
      return ta.intersection(tb).isNotEmpty;
    }

    for (final b in forms) {
      if (!ids.contains(b.fileId) || !b.isForm || b.name.contains('سداد'))
        continue;
      final orig = money(b.impact);
      if (orig == null || orig <= 0) continue;
      final finals =
          forms
              .where(
                (x) =>
                    x.fileId == b.fileId &&
                    (x.isDecision || x.isRuling) &&
                    x.periodFrom.trim() == b.periodFrom.trim() &&
                    x.periodTo.trim() == b.periodTo.trim() &&
                    sameTypes(b, x) &&
                    money(x.impact) != null,
              )
              .toList()
            ..sort((a, c) => when(c).compareTo(when(a)));
      if (finals.isEmpty) continue;
      final fin = money(finals.first.impact)!;
      out.add(
        SavingRow(
          file: file(b.fileId)!,
          binding: b,
          last: finals.first,
          original: orig,
          finalAmount: fin,
        ),
      );
    }
    return out;
  }

  double savingsTotal(List<SavingRow> rows) =>
      rows.fold(0.0, (a, r) => a + math.max(0, r.saved));

  List<SavingRow> savingsOfClient(String clientId) =>
      savingsOfFiles(filesOfClient(clientId));

  // ---------- الخط الزمني للملف ----------
  List<TimelineEvent> timelineOf(OfficeFile f) {
    final out = <TimelineEvent>[];
    final names = {for (final m in members) m.id: m.name};
    for (final x in forms.where((x) => x.fileId == f.id)) {
      final kind = x.isExam
          ? 'نموذج فحص'
          : x.isDecision
          ? 'قرار'
          : x.isRuling
          ? 'حكم'
          : 'نموذج';
      out.add(
        TimelineEvent(
          at: x.issueDate ?? x.outgoingDate ?? x.noticeDate,
          icon: x.isRuling || x.isDecision ? 'law' : 'cal',
          title: x.name,
          sub: [
            kind,
            if (x.taxType.isNotEmpty) x.taxType,
            if (x.impact.isNotEmpty) 'الأثر ${x.impact}',
          ].join(' · '),
          ref: 'form:${x.id}',
        ),
      );
      if (x.isExam && x.examDate != null)
        out.add(
          TimelineEvent(
            at: x.examDate!,
            icon: 'cal',
            title: 'موعد الفحص ${x.examMode}',
            sub: x.name,
            ref: 'form:${x.id}',
          ),
        );
      if (x.suitFiled != null)
        out.add(
          TimelineEvent(
            at: x.suitFiled!,
            icon: 'law',
            title: 'إيداع عريضة الطعن',
            sub: 'على ${x.name}',
            ref: 'form:${x.id}',
          ),
        );
      if (x.suitHearing != null)
        out.add(
          TimelineEvent(
            at: x.suitHearing!,
            icon: 'law',
            title: hearingTitle(x),
            sub: 'طعن على ${x.name}',
            ref: 'form:${x.id}',
          ),
        );
    }
    for (final t in tasks.where((t) => t.fileId == f.id)) {
      out.add(
        TimelineEvent(
          at: t.createdAt,
          icon: 'assign',
          title: 'مهمة: ${t.title}',
          sub: 'أُسندت إلى ${names[t.assigneeId] ?? ''}',
          ref: 'task:${t.id}',
        ),
      );
      if (t.status == TaskStatus.done)
        out.add(
          TimelineEvent(
            at: t.updatedAt,
            icon: 'check',
            title: 'تم تنفيذ مهمة: ${t.title}',
            sub: names[t.assigneeId] ?? '',
            ref: 'task:${t.id}',
          ),
        );
    }
    for (final a in attachments.where(
      (a) => a.fileId == f.id && a.formId.isEmpty && a.taskId.isEmpty,
    ))
      out.add(
        TimelineEvent(
          at: a.addedAt,
          icon: 'doc',
          title: a.isPoa ? 'توكيل: ${a.name}' : 'مستند: ${a.name}',
          sub: 'أضافه ${names[a.addedBy] ?? ''}',
          ref: 'doc:${a.id}',
        ),
      );
    for (final r in returnRecords.where(
      (r) => r.fileId == f.id && r.submittedAt != null,
    ))
      out.add(
        TimelineEvent(
          at: r.submittedAt!,
          icon: 'list',
          title: 'تقديم ${returnKeyLabel(r.key)}',
          sub: r.submittedBy == null
              ? ''
              : 'سجّله ${names[r.submittedBy] ?? ''}',
          ref: 'returns:${f.id}',
        ),
      );
    for (final d in debtsOf(f.id)) {
      out.add(
        TimelineEvent(
          at: d.createdAt,
          icon: 'money',
          title:
              'مديونية${d.amount.isEmpty ? '' : ' ${egp(money(d.amount) ?? 0)}'}',
          sub: [d.taxType, d.period].where((e) => e.isNotEmpty).join(' · '),
          ref: 'debt:${d.id}',
        ),
      );
      for (final z in d.seizures) {
        out.add(
          TimelineEvent(
            at: z.date,
            icon: 'lock',
            title: 'محضر حجز${z.no.isEmpty ? '' : ' ${z.no}'}',
            sub: z.kind,
            ref: 'debt:${d.id}',
          ),
        );
        if (z.liftedAt != null)
          out.add(
            TimelineEvent(
              at: z.liftedAt!,
              icon: 'check',
              title: 'رفع الحجز${z.no.isEmpty ? '' : ' ${z.no}'}',
              sub: z.liftNotes,
              ref: 'debt:${d.id}',
            ),
          );
      }
      for (final i in d.installments.where((i) => i.paid))
        out.add(
          TimelineEvent(
            at: i.paidAt!,
            icon: 'check',
            title: 'سداد قسط ${egp(money(i.amount) ?? 0)}',
            sub: 'قسط ${dm(i.due)}',
            ref: 'debt:${d.id}',
          ),
        );
    }
    out.add(
      TimelineEvent(
        at: f.createdAt,
        icon: 'folder',
        title: 'فتح الملف ${f.codeLabel}',
        sub: f.title,
        ref: '',
      ),
    );
    out.sort((a, b) => b.at.compareTo(a.at));
    return out;
  }

  // ---------- الملخص الأسبوعي ----------
  /// موعد الملخص: كل خميس 10 مساءً (قراره). آخر موعد مضى بالنسبة لـ[now].
  static DateTime lastWeeklySlot(DateTime now) {
    var d = DateTime(now.year, now.month, now.day, 22);
    while (d.weekday != DateTime.thursday || d.isAfter(now)) {
      d = DateTime(d.year, d.month, d.day - 1, 22);
    }
    return d;
  }

  WeeklySummary weeklySummary(DateTime slot) {
    // الإنجاز عن الأيام السبعة المنتهية في [slot]، والمتأخر والقادم كما هما الآن.
    final to = slot;
    final from = addDays(to, -7);
    final t = today();
    final next = addDays(t, 7);
    final overdue = <(String, String, DateTime)>[];
    for (final f in openForms) {
      final d = formDue(f).effective;
      final fl = file(f.fileId);
      if (d.isBefore(t))
        overdue.add((f.name, 'ملف ${fl?.codeLabel} · ${fl?.title}', d));
    }
    for (final r in lateReturns)
      overdue.add((r.title, r.file.title, r.effectiveDue));
    for (final x in tasks.where(
      (x) => x.status != TaskStatus.done && dayOnly(x.due).isBefore(t),
    ))
      overdue.add((
        'مهمة: ${x.title}',
        member(x.assigneeId)?.name ?? '',
        dayOnly(x.due),
      ));
    for (final d in openDebts) {
      final fl = file(d.fileId);
      for (final i in d.unpaid.where((i) => dayOnly(i.due).isBefore(t)))
        overdue.add((
          'قسط ${egp(money(i.amount) ?? 0)}',
          'ملف ${fl?.codeLabel} · ${fl?.title}',
          dayOnly(i.due),
        ));
    }
    overdue.sort((a, b) => a.$3.compareTo(b.$3));
    final coming = upcoming()
        .where((u) => !u.due.isBefore(t) && u.due.isBefore(next))
        .map((u) => (u.title, u.sub, u.due))
        .toList();
    for (final d in openDebts) {
      final fl = file(d.fileId);
      for (final i in d.unpaid.where(
        (i) => !dayOnly(i.due).isBefore(t) && dayOnly(i.due).isBefore(next),
      ))
        coming.add((
          'قسط ${egp(money(i.amount) ?? 0)}',
          'ملف ${fl?.codeLabel} · ${fl?.title}',
          dayOnly(i.due),
        ));
    }
    coming.sort((a, b) => a.$3.compareTo(b.$3));
    bool inWeek(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
    final perMember = <(Member, int, int)>[];
    for (final m in members.where((m) => m.active)) {
      final done = tasks
          .where(
            (x) =>
                x.assigneeId == m.id &&
                x.status == TaskStatus.done &&
                inWeek(x.updatedAt),
          )
          .length;
      final actions = logEntries
          .where((l) => l.userId == m.id && inWeek(l.at))
          .length;
      if (done > 0 || actions > 0) perMember.add((m, done, actions));
    }
    perMember.sort(
      (a, b) => (b.$2 * 1000 + b.$3).compareTo(a.$2 * 1000 + a.$3),
    );
    return WeeklySummary(
      from: from,
      to: to,
      overdue: overdue,
      coming: coming,
      perMember: perMember,
    );
  }

  /// الخميس 10 مساءً: إشعار بالملخص للمالك ومدير المكتب (مرة لكل أسبوع؛ لو التطبيق مقفول يصل عند أول فتح).
  Future<void> weeklySummaryIfDue() async {
    final m = me;
    if (m == null || !canManage) return;
    final slot = lastWeeklySlot(DateTime.now());
    final ref = 'weekly:${slot.year}-${slot.month}-${slot.day}';
    if (deletedNoticeRefs.contains(ref) ||
        notices.any((n) => n.userId == m.id && n.ref == ref))
      return;
    // لا يُرسل ملخص عن أسبوع قبل تفعيل الميزة على هذا الجهاز.
    final key = 'weeklyFrom-${m.id}';
    final since = prefs.getString(key);
    if (since == null) {
      await prefs.setString(key, slot.toIso8601String());
      return;
    }
    if (!slot.isAfter(DateTime.parse(since))) return;
    final w = weeklySummary(slot);
    await _notify(
      m.id,
      'doc',
      'الملخص الأسبوعي',
      'متأخر ${w.overdue.length} · مواعيد الأسبوع القادم ${w.coming.length}',
      ref,
    );
    notifyListeners();
  }

  // ---------------- 1.34: حسابات منظومات الضرائب (مدير الحسابات وكلمات المرور) ----------------
  /// المفتاح بعد فتح الخزنة على هذا الجهاز (في الذاكرة فقط؛ ونسخة في التخزين الآمن للجهاز).
  Uint8List? _vaultKey;
  String? _vaultSecretCache;
  static const _vaultStore = FlutterSecureStorage();

  /// للاختبارات: عدد دورات اشتقاق المفتاح (أقل من الحقيقي لسرعة الاختبار).
  @visibleForTesting
  static int vaultIterations = kVaultIterations;

  VaultItem? get vaultMeta =>
      vaultItems.where((x) => x.kind == VaultKind.meta).firstOrNull;
  bool get vaultReady => vaultMeta != null;
  bool get vaultUnlocked =>
      _vaultKey != null &&
      vaultMeta != null &&
      VaultCrypto.checkKey(_vaultKey!, vaultMeta!);

  /// الحسابات التي يراها العضو: بصلاحية الاطلاع، وملفات سرية لمن يراها فقط.
  List<VaultItem> get vaultAccounts {
    if (!can('vault.view')) return const [];
    final ids = {for (final f in visibleFiles) f.id};
    return vaultItems
        .where((x) => x.kind == VaultKind.acct && ids.contains(x.fileId))
        .toList();
  }

  List<VaultItem> vaultAccountsOf(String fileId) =>
      vaultAccounts.where((x) => x.fileId == fileId).toList();

  /// المنظومات المسجلة: روابط الدليل المعلَّمة «منظومة»، ثم المضافة قبل الدليل.
  List<VaultSystemDef> get vaultSystems => [
    for (final l in taxLinks.where((l) => l.system))
      VaultSystemDef(
        l.id,
        l.title,
        l.url,
        icon: l.icon,
        img: l.img,
        caption: l.caption,
        builtIn: l.builtIn,
      ),
    for (final x in vaultItems.where((x) => x.kind == VaultKind.system))
      VaultSystemDef(x.id, x.title, x.url, builtIn: false),
  ];

  /// منظومة الحساب بمعرّفها، فاسمها ورابطها يتبعان أي تعديل في الدليل.
  /// المنظومة المحذوفة من الدليل تبقى باسمها بلا رابط، ولا يضيع الحساب.
  VaultSystemDef vaultSystem(String id, {String fallback = ''}) {
    final k = kSysAliases[id] ?? id;
    final live = vaultSystems.where((x) => x.id == k).firstOrNull;
    if (live != null) return live;
    final def = kDefaultTaxLinks.where((l) => l.id == k).firstOrNull;
    final rec = taxLinkRecords.where((l) => l.id == k).firstOrNull;
    final name =
        rec?.title ??
        def?.title ??
        (fallback.isEmpty ? 'منظومة أخرى' : fallback);
    return VaultSystemDef(
      k,
      name,
      '',
      icon: rec?.icon ?? def?.icon ?? 'link',
      caption: rec?.caption ?? def?.caption ?? '',
      builtIn: false,
    );
  }

  /// عدد الحسابات المربوطة بمنظومة (قبل حذفها من الدليل).
  int vaultAccountsUsing(String systemId) => vaultItems
      .where(
        (x) =>
            x.kind == VaultKind.acct &&
            (kSysAliases[x.system] ?? x.system) == systemId,
      )
      .length;

  /// إضافة المنظومات صلاحية مستقلة، للمالك ومدير المكتب افتراضياً.
  bool get canAddVaultSystem => can('vault.systems');

  String defaultVaultSystem(OfficeFile f) => f.combined ? kSysNew : kSysOld;

  Future<String> _vaultServerSecret() async {
    if (_vaultSecretCache != null) return _vaultSecretCache!;
    if (repo.isRemote) {
      final r = await repo.serverCall({'action': 'vaultKey'});
      _vaultSecretCache = '${r['secret'] ?? ''}';
      if (_vaultSecretCache!.isEmpty) throw Exception('no secret');
    } else {
      // بلا خادم (التجربة على الجهاز): سر محلي.
      var x = prefs.getString('vaultLocalSecret');
      if (x == null) {
        x = base64Encode(VaultCrypto.randomBytes(24));
        await prefs.setString('vaultLocalSecret', x);
      }
      _vaultSecretCache = x;
    }
    return _vaultSecretCache!;
  }

  String get _vaultStoreKey =>
      'vaultKey:${me?.id}:${vaultMeta?.v}:${vaultMeta?.salt}';

  /// فتح الخزنة على جهاز سبق إدخال كلمة سرها عليه. false = يلزم إدخال الأرقام الأربعة.
  Future<bool> restoreVaultKey() async {
    if (!can('vault.view') || vaultMeta == null) return false;
    if (vaultUnlocked) return true;
    try {
      final raw = await _vaultStore.read(key: _vaultStoreKey);
      if (raw == null) return false;
      final k = base64Decode(raw);
      if (!VaultCrypto.checkKey(k, vaultMeta!)) return false;
      _vaultKey = k;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// يُلغي حفظ المفتاح على الجهاز (عند تسجيل الخروج).
  Future<void> forgetVaultOnDevice() async {
    _vaultKey = null;
    _vaultSecretCache = null;
    try {
      final all = await _vaultStore.readAll();
      for (final k in all.keys.where((k) => k.startsWith('vaultKey:'))) {
        await _vaultStore.delete(key: k);
      }
    } catch (_) {}
  }

  void lockVault({bool notify = false}) {
    final was = _vaultKey != null;
    _vaultKey = null;
    if (notify && was) notifyListeners();
  }

  Future<Uint8List> _derive(String pin, String salt, int iter) async {
    final secret = await _vaultServerSecret();
    return Isolate.run(() => VaultCrypto.deriveKey(pin, secret, salt, iter));
  }

  /// محاولات خاطئة: بعد 5 يُقفل الإدخال على هذا الجهاز 15 دقيقة.
  DateTime? get vaultLockedUntil {
    final t = DateTime.tryParse(prefs.getString('vaultLockUntil') ?? '');
    return t != null && t.isAfter(DateTime.now()) ? t : null;
  }

  /// إدخال الأرقام الأربعة على هذا الجهاز. يعيد null عند النجاح أو رسالة الخطأ.
  Future<String?> unlockVault(String pin) async {
    if (!can('vault.view')) return 'ليس لك صلاحية الاطلاع على الحسابات';
    final m = vaultMeta;
    if (m == null) return 'لم يضع المالك كلمة سر الخزنة بعد';
    final until = vaultLockedUntil;
    if (until != null)
      return 'تم إيقاف المحاولة حتى ${hm(until)} بعد 5 محاولات خاطئة';
    if (!validVaultPin(pin)) return 'كلمة سر الخزنة 4 أرقام';
    final Uint8List k;
    try {
      k = await _derive(pin, m.salt, m.iter);
    } catch (_) {
      return 'تعذّر الاتصال بالخادم. تأكد من الإنترنت ثم أعد المحاولة';
    }
    if (!VaultCrypto.checkKey(k, m)) {
      final fails = (prefs.getInt('vaultFails') ?? 0) + 1;
      log('محاولة خاطئة لفتح حسابات المنظومات');
      if (fails >= 5) {
        await prefs.setInt('vaultFails', 0);
        await prefs.setString(
          'vaultLockUntil',
          DateTime.now().add(const Duration(minutes: 15)).toIso8601String(),
        );
        return 'كلمة السر غير صحيحة. تم إيقاف المحاولة 15 دقيقة';
      }
      await prefs.setInt('vaultFails', fails);
      return 'كلمة السر غير صحيحة، باقي ${5 - fails} محاولات';
    }
    await prefs.setInt('vaultFails', 0);
    _vaultKey = k;
    try {
      await _vaultStore.write(key: _vaultStoreKey, value: base64Encode(k));
    } catch (_) {}
    log('فتح حسابات المنظومات على جهاز جديد');
    notifyListeners();
    return null;
  }

  /// المالك يضع كلمة سر الخزنة أول مرة، أو يغيّرها (تُعاد تعمية كل الحسابات بالمفتاح الجديد).
  Future<String?> setVaultPin(String pin) async {
    if (!isOwner) return 'كلمة سر الخزنة يضعها المالك';
    if (!validVaultPin(pin)) return 'كلمة سر الخزنة 4 أرقام فقط';
    final old = vaultMeta;
    if (old != null && !vaultUnlocked) return 'افتح الخزنة أولاً';
    final salt = base64Encode(VaultCrypto.randomBytes(16));
    final iter = vaultIterations;
    final Uint8List k;
    try {
      k = await _derive(pin, salt, iter);
    } catch (_) {
      return 'تعذّر الاتصال بالخادم. تأكد من الإنترنت ثم أعد المحاولة';
    }
    // فك الحسابات بالمفتاح القديم قبل التبديل.
    final plain = <VaultItem, String>{};
    if (old != null) {
      for (final a in vaultItems.where((x) => x.kind == VaultKind.acct)) {
        try {
          plain[a] = VaultCrypto.decrypt(_vaultKey!, a.enc, a.id);
        } catch (_) {}
      }
    }
    final meta =
        old ??
        VaultItem(id: kVaultMetaId, kind: VaultKind.meta, createdBy: me!.id);
    meta
      ..salt = salt
      ..iter = iter
      ..v = (old?.v ?? 0) + 1
      ..check = VaultCrypto.encrypt(k, kVaultCheckText, kVaultMetaId)
      ..updatedAt = DateTime.now();
    if (old == null) vaultItems.add(meta);
    final ups = <Map<String, dynamic>>[meta.toMap()];
    for (final e in plain.entries) {
      e.key
        ..enc = VaultCrypto.encrypt(k, e.value, e.key.id)
        ..updatedAt = DateTime.now();
      ups.add(e.key.toMap());
    }
    _vaultKey = k;
    await repo.upsertMany(Col.vault, ups);
    try {
      await _vaultStore.write(key: _vaultStoreKey, value: base64Encode(k));
    } catch (_) {}
    log(
      old == null
          ? 'وضع كلمة سر حسابات المنظومات'
          : 'تغيير كلمة سر حسابات المنظومات',
    );
    notifyListeners();
    _done(old == null ? 'تم حفظ كلمة سر الخزنة' : 'تم تغيير كلمة سر الخزنة');
    return null;
  }

  VaultSecret? vaultSecretOf(VaultItem a) {
    if (!vaultUnlocked || a.enc.isEmpty) return null;
    try {
      return VaultSecret.fromMap(
        jsonDecode(VaultCrypto.decrypt(_vaultKey!, a.enc, a.id))
            as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  String vaultLabel(VaultItem a) {
    final f = file(a.fileId);
    return '${f?.title ?? ''} · ${vaultSystem(a.system, fallback: a.title).name}';
  }

  Future<bool> saveVaultAccount(VaultItem a, VaultSecret sec) async {
    final isNew = !vaultItems.any((x) => x.id == a.id);
    if (!can(isNew ? 'vault.add' : 'vault.edit') || !vaultUnlocked)
      return false;
    a
      ..system = kSysAliases[a.system] ?? a.system
      // اسم المنظومة احتياطاً لو حُذفت من الدليل لاحقاً (ليس سرياً).
      ..title = vaultSystem(a.system).name
      ..enc = VaultCrypto.encrypt(_vaultKey!, jsonEncode(sec.toMap()), a.id)
      ..updatedAt = DateTime.now();
    if (isNew) {
      a.createdBy = me?.id ?? '';
      vaultItems.add(a);
    }
    notifyListeners();
    await repo.upsert(Col.vault, a.toMap());
    log('${isNew ? 'إضافة' : 'تعديل'} حساب منظومة: ${vaultLabel(a)}');
    _done(isNew ? 'تم حفظ الحساب' : 'تم حفظ التعديل');
    return true;
  }

  // ---------- 1.34: دليل مصلحة الضرائب ----------

  /// الروابط كما تُعرض: الجاهزة بتعديلاتها (والمحذوف منها مخفي)، ثم المضافة، بترتيب الأقسام.
  List<TaxLink> get taxLinks {
    final rec = {for (final r in taxLinkRecords) r.id: r};
    final out = <TaxLink>[];
    for (final d in kDefaultTaxLinks) {
      // الأساسي ثابت: يظهر دائماً بأصله، ولا يُؤخذ من سجله إلا الرابط الذي صحّحه المالك.
      // فأي حذف أو تعديل قديم (من بيانات التجربة) يرجع للأصل.
      final r = rec.remove(d.id);
      final fixed = r?.url.trim() ?? '';
      out.add(fixed.isEmpty || fixed == d.url ? d : (d.copy()..url = fixed));
    }
    final added = rec.values.where((r) => !r.hidden).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    out.addAll(added);
    final order = {
      for (var i = 0; i < kTaxLinkGroups.length; i++) kTaxLinkGroups[i]: i,
      kTaxContactGroup: 90,
      kTaxAppsGroup: 95,
    };
    // ترتيب مستقر: القسم أولاً، ثم ترتيب الإدخال داخله.
    final idx = {for (var i = 0; i < out.length; i++) out[i].id: i};
    out.sort((a, b) {
      final g = (order[a.group] ?? 99).compareTo(order[b.group] ?? 99);
      return g != 0 ? g : idx[a.id]!.compareTo(idx[b.id]!);
    });
    return out;
  }

  /// إضافة الروابط وتعديلها وحذفها للمالك ومدير المكتب.
  bool get canEditTaxLinks => canManage;

  /// الروابط والتطبيقات ووسائل الاتصال الأساسية جزء من التطبيق: لا تُحذف ولا يُعدَّل اسمها ولا وصفها ولا أيقونتها.
  bool isBuiltInTaxLink(String id) => kDefaultTaxLinks.any((d) => d.id == id);

  /// تعديل وحذف ما أضافه المكتب فقط.
  bool canChangeTaxLink(TaxLink l) =>
      canEditTaxLinks && !isBuiltInTaxLink(l.id);

  /// تصحيح رابط الأساسي (أو رقمه) للمالك وحده، لو تغيّر عند المصلحة.
  bool canFixTaxLinkUrl(TaxLink l) => isOwner && isBuiltInTaxLink(l.id);

  /// الرابط الأصلي للأساسي، لزر «استعادة الأصلي».
  String originalTaxLinkUrl(String id) =>
      kDefaultTaxLinks.where((d) => d.id == id).firstOrNull?.url ?? '';

  /// المالك يصحّح رابط الأساسي؛ والرابط الفارغ أو الأصلي يعيده لأصله. لا يُحفظ غير الرابط.
  Future<bool> fixTaxLinkUrl(String id, String url) async {
    final d = kDefaultTaxLinks.where((x) => x.id == id).firstOrNull;
    if (d == null || !isOwner) return false;
    final u = url.trim() == d.url ? '' : url.trim();
    final rec = TaxLink(
      id: d.id,
      group: d.group,
      title: d.title,
      url: u,
      updatedAt: DateTime.now(),
    );
    final i = taxLinkRecords.indexWhere((x) => x.id == id);
    if (i >= 0) {
      taxLinkRecords[i] = rec;
    } else {
      taxLinkRecords.add(rec);
    }
    notifyListeners();
    await repo.upsert(Col.taxLinks, rec.toMap());
    log(
      '${u.isEmpty ? 'استعادة الرابط الأصلي' : 'تصحيح رابط'} في دليل مصلحة الضرائب: ${d.title}',
    );
    _done(u.isEmpty ? 'تمت استعادة الرابط الأصلي' : 'تم تصحيح الرابط');
    return true;
  }

  Future<bool> saveTaxLink(TaxLink l) async {
    if (isBuiltInTaxLink(l.id)) return fixTaxLinkUrl(l.id, l.url);
    final i = taxLinkRecords.indexWhere((x) => x.id == l.id);
    final isNew = i < 0;
    // من مُنح «إضافة المنظومات» يضيف منظومة جديدة في «الدخول» فقط، ولا يعدّل غيرها.
    final asSystem =
        isNew &&
        l.system &&
        l.group == kTaxLinkGroups.first &&
        canAddVaultSystem;
    if (!canEditTaxLinks && !asSystem) return false;
    final rec = l.copy()
      ..builtIn = false
      ..hidden = false
      ..updatedAt = DateTime.now();
    if (isNew) rec.createdBy = me?.id ?? '';
    if (i >= 0) {
      taxLinkRecords[i] = rec;
    } else {
      taxLinkRecords.add(rec);
    }
    notifyListeners();
    await repo.upsert(Col.taxLinks, rec.toMap());
    log(
      '${isNew ? 'إضافة' : 'تعديل'} ${rec.system ? 'منظومة' : 'رابط'} في دليل مصلحة الضرائب: ${rec.title}',
    );
    _done(
      isNew
          ? (rec.system ? 'تمت إضافة المنظومة' : 'تمت إضافة الرابط')
          : 'تم حفظ التعديل',
    );
    return true;
  }

  /// حذف ما أضافه المكتب نهائياً.
  Future<void> deleteTaxLink(TaxLink l) async {
    // الأساسي لا يُحذف من أي جهاز.
    if (!canChangeTaxLink(l)) return;
    taxLinkRecords.removeWhere((x) => x.id == l.id);
    notifyListeners();
    await repo.remove(Col.taxLinks, l.id);
    log('حذف رابط من دليل مصلحة الضرائب: ${l.title}');
    _done('تم حذف الرابط');
  }

  /// حذف حساب أو رابط نهائياً (لا يدخل سلة المهملات حتى لا تبقى بياناته معروضة فيها).
  Future<void> deleteVaultItem(VaultItem x) async {
    if (!can('vault.delete')) return;
    vaultItems.removeWhere((y) => y.id == x.id);
    notifyListeners();
    await repo.remove(Col.vault, x.id);
    log('حذف حساب منظومة: ${vaultLabel(x)}');
    _done('تم حذف الحساب');
  }

  /// سجل لكل إظهار أو نسخ لكلمة مرور أو بيانات حساب.
  void logVaultUse(VaultItem a, String what) => log('$what: ${vaultLabel(a)}');

  @visibleForTesting
  void debugUnlockVault(Uint8List k) {
    _vaultKey = k;
    notifyListeners();
  }
}

enum ArchiveBlockKind { task, form, ret }

class ArchiveBlocker {
  ArchiveBlocker(this.kind, this.title, this.sub, this.ref);
  final ArchiveBlockKind kind;
  final String title;
  final String sub;
  final String ref;
}

/// صف في «ما وفّره المكتب».
class SavingRow {
  SavingRow({
    required this.file,
    required this.binding,
    required this.last,
    required this.original,
    required this.finalAmount,
  });
  final OfficeFile file;
  final TaxForm binding; // نموذج الربط
  final TaxForm last; // آخر قرار أو حكم
  final double original;
  final double finalAmount;
  double get saved => original - finalAmount;
}

/// حدث في الخط الزمني للملف. ref يحدد مصدره: form:ID، task:ID، doc:ID، debt:ID، returns:FILE.
class TimelineEvent {
  TimelineEvent({
    required this.at,
    required this.icon,
    required this.title,
    required this.sub,
    required this.ref,
  });
  final DateTime at;
  final String icon;
  final String title;
  final String sub;
  final String ref;
}

class WeeklySummary {
  WeeklySummary({
    required this.from,
    required this.to,
    required this.overdue,
    required this.coming,
    required this.perMember,
  });
  final DateTime from;
  final DateTime to;
  final List<(String, String, DateTime)> overdue;
  final List<(String, String, DateTime)> coming;
  final List<(Member, int, int)> perMember; // العضو، مهام منجزة، إجراءات مسجلة
}

/// اسم إقرار من مفتاحه المحفوظ (vat-2026-10، pay-2026-q1، pay-2026-annual، cit-2026).
String returnKeyLabel(String key) {
  final p = key.split('-');
  if (p.length >= 3 && p[0] == 'vat') {
    final m = int.tryParse(p[2]) ?? 1;
    return 'إقرار قيمة مضافة ${kMonths[(m - 1).clamp(0, 11)]} ${p[1]}';
  }
  if (p.length >= 3 && p[0] == 'pay')
    return p[2] == 'annual'
        ? 'تسوية كسب العمل السنوية ${p[1]}'
        : 'إقرار كسب العمل الربع ${p[2].replaceAll('q', '')} ${p[1]}';
  if (p.length >= 2 && p[0] == 'cit') return 'إقرار أرباح تجارية ${p[1]}';
  return 'إقرار';
}

/// 1.22: تواصل بدأ ولم يُؤكَّد بعد.
class PendingContact {
  const PendingContact(this.clientId, this.kind, this.phone, this.at);
  final String clientId;
  final String kind;
  final String phone;
  final DateTime at;
  bool get isCall => kind == 'call';
}
