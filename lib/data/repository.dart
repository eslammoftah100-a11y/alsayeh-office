import 'dart:io';
import 'dart:typed_data';

import '../logic/merge.dart';

/// المجموعات المحفوظة. عند ربط الخادم (جيميل/درايف/شيت يملكه المكتب)
/// تصبح كل مجموعة ورقة في الشيت، ويُرفع كل مرفق إلى مجلد على درايف.
class Col {
  static const members = 'members';
  static const clients = 'clients';
  static const files = 'files';
  static const forms = 'forms';
  static const returns = 'returns';
  static const attachments = 'attachments';
  static const tasks = 'tasks';
  static const notices = 'notices';
  static const holidays = 'holidays';
  static const log = 'log';
  static const settings = 'settings';
  static const trash = 'trash';
  static const contacts = 'contacts'; // 1.21: سجل التواصل مع العملاء
  static const collections = 'collections'; // 1.21: الحجز والتحصيل
  static const requests = 'requests'; // 1.23: الطلبات المقدمة من قوالب الطلبات
  static const reqTemplates =
      'reqTemplates'; // 1.23: إعدادات القوالب والقوالب المضافة
  static const vault = 'vault'; // 1.34: حسابات منظومات الضرائب (مشفرة)
  static const taxLinks =
      'taxLinks'; // 1.34: روابط «دليل مصلحة الضرائب» (عامة للجميع)
  static const all = [
    members,
    clients,
    files,
    forms,
    returns,
    attachments,
    tasks,
    notices,
    holidays,
    log,
    settings,
    trash,
    contacts,
    collections,
    requests,
    reqTemplates,
    vault,
    taxLinks,
  ];

  /// 1.36: ما تمسحه «بداية جديدة للمكتب» (نفس FRESH_COLS في server/Code.gs). المكتبة (مرفقات
  /// __library__) وكلمة سر الخزنة والمنظومات (كل ما ليس حساباً acct) تبقى داخل مجموعتيهما.
  static const fresh = [
    clients,
    files,
    forms,
    returns,
    attachments,
    tasks,
    notices,
    log,
    trash,
    contacts,
    collections,
    requests,
    vault,
  ];

  /// هل يبقى السجل بعد «بداية جديدة للمكتب»؟
  static bool keepOnFresh(String c, Map<String, dynamic> x) =>
      (c == attachments && x['fileId'] == '__library__') ||
      (c == vault && x['kind'] != 'acct');
}

/// 1.36: أكبر حجم لسجل واحد يقبله الخادم (MAX_CELL في server/Code.gs) بالحروف.
const kMaxRecordChars = 49000;

/// 1.36: أكبر حجم لمرفق واحد (MAX_UPLOAD_B64 في server/Code.gs بعد base64).
const kMaxAttachmentBytes = 20 * 1024 * 1024;

/// طبقة البيانات المجردة. الشاشات لا تعرف أين تُحفظ البيانات.
/// التنفيذ الحالي [LocalRepository] على الجهاز ببيانات تجريبية،
/// وعند تجهيز الخادم يُضاف تنفيذ واحد جديد يحقق نفس الواجهة دون مساس بالشاشات.
abstract class OfficeRepository {
  /// وصف مكان الحفظ للعرض في «عن التطبيق».
  String get storageLabel;

  /// هل البيانات مرتبطة بخادم مشترك بين أعضاء المكتب؟
  bool get isRemote;

  /// 1.44: الوقت الآن بساعة الخادم (ساعة الهاتف مصححة بفرقها عن الخادم)، بالمللي ثانية.
  /// تُحسب به مهلة تعديل اسم النوع المضاف، فلا يفتحها تغيير ساعة الهاتف.
  int nowMs();

  Future<void> init();
  Future<Map<String, List<Map<String, dynamic>>>> loadAll();
  Future<void> upsert(String collection, Map<String, dynamic> item);

  /// 1.36: حفظ على هذا الجهاز فقط بلا رفع (مثل مسح بصمات كلمات مرور الأعضاء الآخرين من الجهاز).
  Future<void> upsertLocal(String collection, Map<String, dynamic> item);

  /// 1.36: مجلد بيانات التطبيق الدائم (النسخ الاحتياطي فيه، لا في المجلد المؤقت).
  Directory get dataRoot;

  /// 1.36: يمسح من هذا الجهاز بيانات «بداية جديدة للمكتب» (العملاء والملفات وما يتبعها) وملفاتها.
  Future<void> wipeFreshLocal();

  /// 1.36: سجل أكبر من [kMaxRecordChars] لم يُرفع للخادم (يبقى على الجهاز).
  void Function(String collection, String id)? onOversize;

  /// 1.36: مرفق لم يُرفع لأنه أكبر من المسموح (اسمه).
  void Function(String name)? onUploadFailed;

  /// 1.36: بدأ المالك «بداية جديدة للمكتب» من جهاز آخر، فمُسحت بيانات هذا الجهاز.
  void Function()? onFreshStart;

  /// حفظ دفعة سجلات بكتابة واحدة على الجهاز (1.25: طلبات التجربة).
  Future<void> upsertMany(String collection, List<Map<String, dynamic>> items);
  Future<void> remove(String collection, String id);

  /// 1.43: حذف سجلات من هذا الجهاز فقط بلا رفع حذفها للخادم (مثل سجل النظام الأقدم من مدة الاحتفاظ).
  Future<void> removeLocal(String collection, Iterable<String> ids);
  Future<void> replaceAll(Map<String, List<Map<String, dynamic>>> data);

  /// يحفظ ملف مرفق ويعيد مساره. التقدم من 0 إلى 1.
  /// [wait] = false (1.26): يعود بعد الحفظ على الجهاز، والرفع يكمل في الخلفية؛ عند اكتماله
  /// يُستدعى [onUploaded]، ولو أُغلق التطبيق قبله يكمل الرفع مع المزامنة التالية.
  Future<String> storeFile(
    String name,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
    bool wait = true,
  });
  Future<void> deleteFile(String path, {String? remoteId});

  /// يُستدعى عند وصول تغييرات من أعضاء آخرين (الخادم المشترك فقط).
  void Function()? onRemoteChange;

  /// يُستدعى بعدد العمليات التي رفضها الخادم لعدم وجود صلاحية (1.19).
  void Function(int count)? onDenied;

  /// يُستدعى لو حُذف العضو الحالي نهائياً من المكتب (1.58).
  void Function()? onGone;

  // ---- 1.64: الأجهزة ----
  /// أخرج الخادم هذا الجهاز من حساب [phone]: reason = out (يلزمه كلمة المرور) أو stopped (العضو موقوف).
  void Function(String phone, String reason)? onSignedOut;

  /// اسم هذا الجهاز ونوعه (m موبايل، t تابلت، p كمبيوتر) كما يظهران في «أجهزتي».
  ({String name, String type}) device = (name: '', type: '');

  /// خرج العضو بنفسه: ما ينتظر الرفع يكمل، والجهاز يختفي من «أجهزتي».
  void endSession() {}

  /// كلمة مرور غُيّرت على هذا الجهاز ولم تصل الخادم بعد.
  bool passwordPending(String phone) => false;

  /// خروج باقي أجهزة العضو الحالي [id]: الآن، أو مع أول اتصال لهذا الجهاز.
  Future<void> signOutOthers(String id) async {}
  bool get signOutPending => false;

  /// سجل عضو تغيّر بريده أو كلمة مروره بطلب صريح؛ بدونه يُبقي الخادم ما عنده منهما.
  Future<void> upsertMember(Map<String, dynamic> item, {bool mail = false, bool password = false});

  /// يُستدعى بعد اكتمال رفع مرفق كان في الانتظار: (مسار الملف المحلي، معرّفه على درايف).
  void Function(String path, String remoteId)? onUploaded;

  /// معرّف الملف على الخادم بعد رفعه (null إن لم يُرفع أو لا خادم).
  String? remoteIdOf(String path) => null;

  /// يضمن وجود الملف على هذا الجهاز (ينزّله من الخادم إن لزم) ويعيد مساره، أو null.
  Future<String?> ensureLocal(String path, String remoteId, String name);

  // ---- المزامنة (لا تفعل شيئاً في التنفيذ المحلي) ----
  /// هل الخادم بلا أعضاء بعد (أول إعداد)؟ null = تعذّر الاتصال.
  Future<bool?> probeEmpty();

  /// دخول جهاز جديد أو كلمة مرور تغيّرت: يتحقق من الخادم ويجلب كل البيانات. يعيد null عند النجاح أو كود الخطأ.
  Future<String?> authenticate(String phone, String passwordHash);

  /// 1.39: تحقق خفيف من كلمة المرور بالخادم بلا تنزيل البيانات (طلب رفع فارغ). null عند النجاح أو كود الخطأ.
  Future<String?> verify(String phone, String passwordHash);
  void setCredentials(String? phone, String? passwordHash);
  Future<void> sync();

  /// قبل إغلاق البرنامج: إتمام كل ما لم يُكتب أو يُرفع بعد.
  Future<void> drain();

  /// وصف حالة المزامنة للعرض.
  String get syncSummary;

  /// 1.58: مزامنة جارية الآن (زر «جارٍ المزامنة»).
  bool get syncing => false;

  /// 1.59: مزامنة الآن، ويرجع هل اكتملت فعلاً (لا تعتمد على بيانات هذا الجهاز وحدها قبلها).
  Future<bool> refresh();

  /// 1.59: خانات عُدّلت على جهازين في الوقت نفسه وتنتظر اختيار المستخدم.
  List<EditClash> get clashes;

  /// يحسم التعارض: أرقام الخانات التي يُستخدم فيها تعديل هذا الجهاز، والباقي يبقى كما على الخادم.
  Future<void> settleClash(EditClash x, Set<int> useMine);

  /// 1.59: إصدار الخادم كما أعلنه (0 = أقدم من 15 أو لا خادم).
  int get serverVersion;

  /// 1.59: هل للمالك كود طوارئ؟ null = غير معروف أو لغير المالك.
  bool? get hasEmergency;

  /// 1.59: طلب قبل الدخول (استعادة كلمة السر)، بلا بيانات حساب.
  Future<Map<String, dynamic>> publicCall(Map<String, dynamic> body);

  /// 1.58: تغيّرت حالة المزامنة أو عدد ما في الانتظار (لتحديث العرض وحده، بلا إعادة تحميل البيانات).
  void Function()? onSyncStatus;

  /// 1.58: التطبيق ظاهر أمام المستخدم (يسأل الخادم عن الجديد) أو في الخلفية (لا يسأل).
  void setForeground(bool on) {}

  /// 1.58: المستخدم يلمس التطبيق: يبقى السؤال سريعاً.
  void noteActivity() {}

  /// رسالة توقف المزامنة (رفض الدخول أو القفل) لتظهر للمستخدم، أو null.
  String? get syncAlert;

  /// طلب مباشر لوسيط المكتب (مثل قراءة بريد الضرائب). يرمي SyncException عند الفشل أو عدم وجود خادم.
  Future<Map<String, dynamic>> serverCall(Map<String, dynamic> body);
}
