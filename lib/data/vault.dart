/// 1.34: مدير الحسابات وكلمات المرور (حسابات منظومات الضرائب).
///
/// - كل البيانات الحساسة للحساب (اسم المستخدم، كلمة المرور، الملاحظات، البريد، هاتف رمز التحقق، الصفة)
///   تُشفَّر على الجهاز قبل الحفظ والرفع بـ AES-256-GCM، فلا تصل للشيت ولا للنسخ الاحتياطي إلا مشفرة.
/// - مفتاح التشفير يُشتق (PBKDF2-SHA256) من كلمة سر الخزنة (4 أرقام يضعها المالك) مع سر محفوظ على
///   الخادم (Script Properties) لا يُرسل إلا لمن له صلاحية العرض، فالأرقام الأربعة وحدها لا تكفي لفك البيانات.
/// - المنظومات المضافة ليست سرية فتُحفظ كما هي (الروابط الهامة في «دليل مصلحة الضرائب»).
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

const kVaultSection = 'vault';

/// علامة على مدير مكتب سُحبت منه صلاحيات الحسابات (لأنها له افتراضياً).
const kVaultOff = 'vault.off';

class VaultKind {
  static const acct = 'acct';
  static const link = 'link';
  static const system = 'system';
  static const meta = 'meta';
}

/// المنظومات الثابتة. الجديدة الافتراضي للملفات المدمجة (مركز كبار ومتوسطي الممولين)، والقديمة لغيرها.
/// منظومة للحسابات: رابط من «دليل مصلحة الضرائب» معلَّم «منظومة» (أو منظومة قديمة مضافة قبل الدليل).
class VaultSystemDef {
  const VaultSystemDef(this.id, this.name, this.url, {this.icon = 'link', this.img = '', this.caption = '', this.builtIn = true});
  final String id;
  final String name;
  final String url;
  final String icon;
  final String img;
  final String caption;
  final bool builtIn;
}

/// المنظومتان الأساسيتان: معرّفا رابطيهما في دليل مصلحة الضرائب.
const kSysNew = 'link-eta-portal';
const kSysOld = 'link-etax-login';

/// معرّفات النسخة الأولى من الكود تُقرأ كالمعرّفين الحاليين.
const kSysAliases = {'eta-new': kSysNew, 'eta-old': kSysOld};

const kVaultRoles = ['صاحب الحساب', 'وكيل', 'محاسب'];

/// سجل في مجموعة «vault»: حساب أو رابط أو منظومة مضافة أو بيانات الخزنة.
class VaultItem {
  VaultItem({
    required this.id,
    required this.kind,
    this.fileId = '',
    this.system = '',
    this.enc = '',
    this.title = '',
    this.url = '',
    this.desc = '',
    this.salt = '',
    this.check = '',
    this.iter = 0,
    this.v = 0,
    this.createdBy = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  final String id;
  final String kind;
  String fileId; // الحساب: ملفه الضريبي
  String system; // الحساب: معرّف المنظومة
  String enc; // الحساب: البيانات المشفرة
  String title; // الرابط والمنظومة: الاسم
  String url;
  String desc; // الرابط: الوصف تحته
  String salt; // بيانات الخزنة
  String check;
  int iter;
  int v; // رقم إصدار كلمة سر الخزنة (يتغير عند تغييرها)
  String createdBy;
  DateTime createdAt;
  DateTime updatedAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kind,
    if (fileId.isNotEmpty) 'fileId': fileId,
    if (system.isNotEmpty) 'system': system,
    if (enc.isNotEmpty) 'enc': enc,
    if (title.isNotEmpty) 'title': title,
    if (url.isNotEmpty) 'url': url,
    if (desc.isNotEmpty) 'desc': desc,
    if (salt.isNotEmpty) 'salt': salt,
    if (check.isNotEmpty) 'check': check,
    if (iter > 0) 'iter': iter,
    if (v > 0) 'v': v,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
  factory VaultItem.fromMap(Map<String, dynamic> m) => VaultItem(
    id: '${m['id']}',
    kind: '${m['kind'] ?? VaultKind.acct}',
    fileId: '${m['fileId'] ?? ''}',
    system: '${m['system'] ?? ''}',
    enc: '${m['enc'] ?? ''}',
    title: '${m['title'] ?? ''}',
    url: '${m['url'] ?? ''}',
    desc: '${m['desc'] ?? ''}',
    salt: '${m['salt'] ?? ''}',
    check: '${m['check'] ?? ''}',
    iter: (m['iter'] as num?)?.toInt() ?? 0,
    v: (m['v'] as num?)?.toInt() ?? 0,
    createdBy: '${m['createdBy'] ?? ''}',
    createdAt: DateTime.tryParse('${m['createdAt'] ?? ''}'),
    updatedAt: DateTime.tryParse('${m['updatedAt'] ?? ''}'),
  );
}

/// بيانات الحساب بعد فك التشفير (لا تُحفظ إلا مشفرة).
class VaultSecret {
  VaultSecret({
    this.username = '',
    this.password = '',
    this.notes = '',
    this.email = '',
    this.otpPhone = '',
    this.role = '',
  });
  String username, password, notes, email, otpPhone, role;
  Map<String, dynamic> toMap() => {
    'u': username,
    'p': password,
    'n': notes,
    'e': email,
    'o': otpPhone,
    'r': role,
  };
  factory VaultSecret.fromMap(Map<String, dynamic> m) => VaultSecret(
    username: '${m['u'] ?? ''}',
    password: '${m['p'] ?? ''}',
    notes: '${m['n'] ?? ''}',
    email: '${m['e'] ?? ''}',
    otpPhone: '${m['o'] ?? ''}',
    role: '${m['r'] ?? ''}',
  );
}

const kVaultMetaId = 'vault-meta';
const kVaultCheckText = 'alsayeh-vault-ok';
const kVaultIterations = 120000;

/// كلمة سر الخزنة: 4 أرقام فقط (قراره 2026-12-25).
bool validVaultPin(String pin) => RegExp(r'^[0-9]{4}$').hasMatch(pin);

class VaultCrypto {
  static final _rnd = Random.secure();

  static Uint8List randomBytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _rnd.nextInt(256)));

  /// المفتاح = PBKDF2-SHA256(كلمة سر الخزنة + سر الخادم، الملح).
  static Uint8List deriveKey(String pin, String serverSecret, String saltB64, int iterations) {
    final d = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(base64Decode(saltB64), iterations, 32));
    return d.process(Uint8List.fromList(utf8.encode('$pin:$serverSecret')));
  }

  /// AES-256-GCM: رقم عشوائي 12 بايت + النص المشفر مع وسم التحقق، مربوطاً بمعرّف السجل.
  static String encrypt(Uint8List key, String plain, String aad) {
    final nonce = randomBytes(12);
    final c = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), 128, nonce, Uint8List.fromList(utf8.encode(aad))));
    final out = c.process(Uint8List.fromList(utf8.encode(plain)));
    return base64Encode(Uint8List.fromList([...nonce, ...out]));
  }

  /// يرمي خطأً لو المفتاح خطأ أو البيانات عُدّلت.
  static String decrypt(Uint8List key, String encB64, String aad) {
    final raw = base64Decode(encB64);
    final c = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), 128, raw.sublist(0, 12), Uint8List.fromList(utf8.encode(aad))));
    return utf8.decode(c.process(raw.sublist(12)));
  }

  static bool checkKey(Uint8List key, VaultItem meta) {
    try {
      return decrypt(key, meta.check, kVaultMetaId) == kVaultCheckText;
    } catch (_) {
      return false;
    }
  }
}
