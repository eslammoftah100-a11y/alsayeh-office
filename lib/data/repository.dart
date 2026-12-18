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
  static const all = [members, clients, files, forms, returns, attachments, tasks, notices, holidays, log, settings, trash];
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
  Future<void> remove(String collection, String id);
  Future<void> replaceAll(Map<String, List<Map<String, dynamic>>> data);

  /// يحفظ ملف مرفق ويعيد مساره. التقدم من 0 إلى 1.
  Future<String> storeFile(String name, Uint8List bytes, {void Function(double progress)? onProgress});
  Future<void> deleteFile(String path);
}
