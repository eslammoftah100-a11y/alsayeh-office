import 'dart:typed_data';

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
  static const reqTemplates = 'reqTemplates'; // 1.23: إعدادات القوالب والقوالب المضافة
  static const vault = 'vault'; // 1.34: حسابات منظومات الضرائب (مشفرة)
  static const taxLinks = 'taxLinks'; // 1.34: روابط «دليل مصلحة الضرائب» (عامة للجميع)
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
}

/// طبقة البيانات المجردة. الشاشات لا تعرف أين تُحفظ البيانات.
/// التنفيذ الحالي [LocalRepository] على الجهاز ببيانات تجريبية،
/// وعند تجهيز الخادم يُضاف تنفيذ واحد جديد يحقق نفس الواجهة دون مساس بالشاشات.
abstract class OfficeRepository {
  /// وصف مكان الحفظ للعرض في «عن التطبيق».
  String get storageLabel;

  /// هل البيانات مرتبطة بخادم مشترك بين أعضاء المكتب؟
  bool get isRemote;

  Future<void> init();
  Future<Map<String, List<Map<String, dynamic>>>> loadAll();
  Future<void> upsert(String collection, Map<String, dynamic> item);
  /// حفظ دفعة سجلات بكتابة واحدة على الجهاز (1.25: طلبات التجربة).
  Future<void> upsertMany(String collection, List<Map<String, dynamic>> items);
  Future<void> remove(String collection, String id);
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
  void setCredentials(String? phone, String? passwordHash);
  Future<void> sync();

  /// وصف حالة المزامنة للعرض.
  String get syncSummary;

  /// رسالة توقف المزامنة (رفض الدخول أو القفل) لتظهر للمستخدم، أو null.
  String? get syncAlert;

  /// طلب مباشر لوسيط المكتب (مثل قراءة بريد الضرائب). يرمي SyncException عند الفشل أو عدم وجود خادم.
  Future<Map<String, dynamic>> serverCall(Map<String, dynamic> body);
}
