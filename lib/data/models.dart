// نماذج البيانات. كل نموذج يتحول إلى Map بسيط حتى يسهل حفظه محلياً الآن
// أو في شيت جوجل لاحقاً (كل مجموعة = ورقة، وكل مفتاح = عمود).

import 'dart:convert';
import 'dart:io' show gzip;

DateTime? _d(dynamic v) =>
    v == null || v == '' ? null : DateTime.tryParse(v.toString());
String? _s(DateTime? d) => d?.toIso8601String();

/// رقم الملف يُعرض 4 خانات بأصفار بادئة (0001)، ويزيد خانة بعد 9999.
String codeStr(int? c) => c == null ? '' : c.toString().padLeft(4, '0');

List<String> _ls(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

enum Role { owner, manager, staff }

Role roleFrom(String? s) =>
    Role.values.firstWhere((r) => r.name == s, orElse: () => Role.staff);

class Member {
  Member({
    required this.id,
    required this.name,
    required this.phone,
    required this.passwordHash,
    required this.role,
    required this.job,
    this.photoPath,
    this.photoRemoteId = '',
    this.email = '',
    this.emailOk = false,
    this.active = true,
    this.mustChangePassword = false,
    this.perms,
    this.deleted = false,
  });
  final String id;
  String name;
  String phone;
  String passwordHash;
  Role role;
  String job;
  String? photoPath;
  String photoRemoteId; // الصورة على درايف المكتب لتظهر على باقي الأجهزة
  String email; // اختياري

  /// 1.59: البريد تأكد بكود وصل إليه، فيُستخدم لاستعادة كلمة السر. يكتبه الخادم وحده.
  bool emailOk;
  bool active;
  bool mustChangePassword;

  /// صلاحياته (1.19). null = عضو من قبل 1.19 يأخذ ما كان يقدر عليه (انظر permissions.dart).
  List<String>? perms;

  /// 1.58: محذوف نهائياً: لا يدخل ولا يظهر في الأعضاء ولا القوائم، ويبقى اسمه بجانب أعماله.
  final bool deleted;

  /// ما يبقى من العضو بعد حذفه: اسمه فقط (نفس deletedMember في server/Code.gs).
  Member asDeleted() => Member(
    id: id,
    name: name,
    phone: '',
    passwordHash: '',
    role: Role.staff,
    job: '',
    active: false,
    perms: [],
    deleted: true,
  );

  bool get canManage => role == Role.owner || role == Role.manager;
  String get initial => name.trim().isEmpty
      ? '؟'
      : (name.trim().startsWith('أ. ')
            ? name.trim().substring(3, 4)
            : name.trim().substring(0, 1));

  /// «الأستاذ + الاسم الأول والثاني فقط» (قرار 20:11)
  String get firstTwo {
    final parts = name
        .replaceAll('أ. ', '')
        .replaceAll('أ/ ', '')
        .trim()
        .split(RegExp(r'\s+'));
    return parts.take(2).join(' ');
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'phone': phone,
    'passwordHash': passwordHash,
    'role': role.name,
    'job': job,
    'photoPath': photoPath,
    'photoRemoteId': photoRemoteId,
    'email': email,
    'active': active,
    'mustChangePassword': mustChangePassword,
    if (emailOk) 'emailOk': true,
    if (perms != null) 'perms': perms,
    if (deleted) 'deleted': true,
  };
  factory Member.fromMap(Map<String, dynamic> m) => Member(
    id: m['id'],
    name: m['name'] ?? '',
    phone: m['phone'] ?? '',
    passwordHash: m['passwordHash'] ?? '',
    role: roleFrom(m['role']),
    job: m['job'] ?? '',
    photoPath: m['photoPath'],
    photoRemoteId: m['photoRemoteId'] ?? '',
    email: m['email'] ?? '',
    emailOk: m['emailOk'] == true,
    active: m['deleted'] != true && (m['active'] ?? true),
    mustChangePassword: m['mustChangePassword'] ?? false,
    deleted: m['deleted'] == true,
    perms: m['perms'] is List ? _ls(m['perms']) : null,
  );
}

enum ClientType { company, accountingOffice, individual }

/// ترتيب العرض (قراره): شركات، ثم أفراد، ثم مكاتب المحاسبة في الآخر. لا يغيّر ما هو محفوظ.
const List<ClientType> kClientTypeOrder = [
  ClientType.company,
  ClientType.individual,
  ClientType.accountingOffice,
];

const Map<ClientType, String> clientTypeLabel = {
  ClientType.company: 'شركة',
  ClientType.accountingOffice: 'مكتب محاسبة',
  ClientType.individual: 'فرد',
};

/// صفة العميل (قراره 2026-12-19 07:26): رئيس مجلس إدارة، عضو منتدب، شريك، مالك (للفردي فقط)، وريث،
/// و«آخر» لإضافة مسمى جديد يُحفظ للاستخدام بعد ذلك.
const String kRoleOwner = 'مالك';

/// أسس الربط المعتمدة لنوع الضريبة (مع «إضافة جديد» تُحفظ في الإعدادات).
const List<String> kBindingBases = [
  'ربط عدم طعن',
  'ربط لجنة داخلية',
  'ربط قرار لجنة طعن',
  'ربط حكم محكمة',
  'ربط لجنة إنهاء منازعات',
];
const List<String> kClientRoles = [
  'رئيس مجلس إدارة',
  'عضو منتدب',
  'شريك',
  kRoleOwner,
  'وريث',
];

class Client {
  Client({
    required this.id,
    required this.name,
    String phone = '',
    List<String>? phones,
    this.email = '',
    this.profession = '',
    this.role = '',
    this.type = ClientType.company,
    this.activity = '',
    this.address = '',
    this.notes = '',
    this.referrerId,
  }) : phones = [
         ...?phones?.where((x) => x.trim().isNotEmpty),
         if ((phones == null || phones.isEmpty) && phone.trim().isNotEmpty)
           phone.trim(),
       ];
  final String id;
  String name;

  /// أرقام التليفون بالترتيب؛ الأول هو الأساسي للاتصال والواتساب.
  List<String> phones;
  String email;
  String profession;
  String role; // صفة العميل
  ClientType type;
  String activity;
  String address;
  String notes;
  String? referrerId; // مكتب المحاسبة المحيل

  String get phone => phones.isEmpty ? '' : phones.first;
  set phone(String v) {
    final t = v.trim();
    if (t.isEmpty) {
      if (phones.isNotEmpty) phones.removeAt(0);
    } else if (phones.isEmpty) {
      phones.add(t);
    } else {
      phones[0] = t;
    }
  }

  String get initial => name.trim().isEmpty ? '؟' : name.trim().substring(0, 1);

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'phone': phone,
    'phones': phones,
    'email': email,
    'profession': profession,
    'role': role,
    'type': type.name,
    'activity': activity,
    'address': address,
    'notes': notes,
    'referrerId': referrerId,
  };
  factory Client.fromMap(Map<String, dynamic> m) => Client(
    id: m['id'],
    name: m['name'] ?? '',
    phone: m['phone'] ?? '',
    phones: (m['phones'] as List?)?.map((e) => '$e').toList(),
    email: m['email'] ?? '',
    profession: m['profession'] ?? '',
    role: m['role'] ?? '',
    type: ClientType.values.firstWhere(
      (t) => t.name == m['type'],
      orElse: () => ClientType.company,
    ),
    activity: m['activity'] ?? '',
    address: m['address'] ?? '',
    notes: m['notes'] ?? '',
    referrerId: m['referrerId'],
  );
}

/// المأمورية الضريبية (دليل المأموريات بالإسكندرية، قرار 2026-12-19).
enum TaxOfficeKind { income, vat, combined }

const Map<TaxOfficeKind, String> taxOfficeKindLabel = {
  TaxOfficeKind.income: 'دخل',
  TaxOfficeKind.vat: 'قيمة مضافة',
  TaxOfficeKind.combined: 'مدمجة',
};

/// اختيار «لا يوجد» في خانة مأمورية الدخل أو القيمة المضافة (ملف بلا هذا النوع).
const String kNoOffice = 'لا يوجد';

class TaxOffice {
  TaxOffice({
    required this.id,
    required this.name,
    required this.kind,
    this.region = '',
    this.address = '',
    this.custom = false,
  });
  final String id;
  String name;
  TaxOfficeKind kind;
  String region;
  String address;
  bool custom; // أُضيفت من المكتب، ليست من دليل المصلحة

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'region': region,
    'address': address,
    'custom': custom,
  };

  /// مفتاح الترتيب: أبجدياً، و«أول» ثم «ثان» ثم «ثالث».
  String get sortKey => name
      .replaceAll(RegExp(r' أول$'), ' 1')
      .replaceAll(RegExp(r' ثان$'), ' 2')
      .replaceAll(RegExp(r' ثالث$'), ' 3');

  factory TaxOffice.fromMap(Map<String, dynamic> m) => TaxOffice(
    id: m['id'],
    name: m['name'] ?? '',
    kind: TaxOfficeKind.values.firstWhere(
      (k) => k.name == m['kind'],
      orElse: () => TaxOfficeKind.income,
    ),
    region: m['region'] ?? '',
    address: m['address'] ?? '',
    custom: m['custom'] == true,
  );
}

/// أنواع الضريبة في صفحة الملف (قرار 18:57).
const String kTaxJoin = ' + ';
const String kStampTax = 'دمغة';
const List<String> kTaxTypes = [
  'أرباح تجارية',
  'كسب عمل',
  'دمغة',
  'قيمة مضافة',
  'تصرفات عقارية',
  // 1.17: «الضريبة العقارية» لم تعد نوعاً ثابتاً؛ تُضاف يدوياً من «نوع آخر»، والمسجَّل منها سابقاً يبقى كنوع حر.
];
const List<String> kWorkAreas = [
  'المنازعات والطعون',
  'التحصيل والحجز',
  'الاستشارات والعقود',
];

class TaxTypeEntry {
  TaxTypeEntry({
    required this.name,
    this.lastExamYear = '',
    this.lastAccountingYear = '',
    this.sap = true,
    this.base = '',
    this.turnover = '',
    this.tax = '',
    this.notes = '',
    this.bindingBasis = '',
  });
  String name;
  String lastExamYear;
  String lastAccountingYear;
  bool sap; // ساب أو ورقي
  String base; // الوعاء
  String turnover; // رقم الأعمال (اختياري للأرباح التجارية)
  String tax; // الضريبة (مبلغ بالجنيه)
  String notes;
  String bindingBasis; // أساس الربط (اختياري)

  Map<String, dynamic> toMap() => {
    'name': name,
    'lastExamYear': lastExamYear,
    'lastAccountingYear': lastAccountingYear,
    'sap': sap,
    'base': base,
    'turnover': turnover,
    'tax': tax,
    'notes': notes,
    'bindingBasis': bindingBasis,
  };
  factory TaxTypeEntry.fromMap(Map<String, dynamic> m) => TaxTypeEntry(
    name: m['name'] ?? '',
    lastExamYear: '${m['lastExamYear'] ?? ''}',
    lastAccountingYear: '${m['lastAccountingYear'] ?? ''}',
    sap: m['sap'] ?? true,
    base: m['base'] ?? '',
    turnover: m['turnover'] ?? '',
    tax: m['tax'] ?? '',
    notes: m['notes'] ?? '',
    bindingBasis: m['bindingBasis'] ?? '',
  );
}

enum FileKind { tax, legal }

class OfficeFile {
  OfficeFile({
    required this.id,
    required this.code,
    required this.kind,
    required this.clientIds,
    required this.title,
    this.workArea = 'المنازعات والطعون',
    this.activity = '',
    this.address = '',
    this.isLegalEntity = true,
    this.commercialRegister = '',
    this.regNo = '',
    List<String>? fileNo,
    this.fyStartDay = 1,
    this.fyStartMonth = 1,
    this.combined = true,
    this.mamuriya = '',
    this.mamuriyaIncome = '',
    this.mamuriyaVat = '',
    List<TaxTypeEntry>? taxTypes,
    this.summary = '',
    this.confidential = false,
    List<String>? viewers,
    this.viewersSet = false,
    this.legalType = '',
    Map<String, String>? legalFields,
    this.notes = '',
    this.law6 = false,
    this.law6Date,
    this.law6Status = '',
    this.law6Turnover = '',
    this.law6Basis = '',
    this.law6Start,
    this.law6End,
    List<String>? law6Checks,
    this.closed = false,
    this.archivedAt,
    this.archivedBy = '',
    DateTime? createdAt,
  }) : fileNo = fileNo ?? ['', '', '', '', ''],
       taxTypes = taxTypes ?? [],
       viewers = viewers ?? [],
       law6Checks = law6Checks ?? [],
       legalFields = legalFields ?? {},
       createdAt = createdAt ?? DateTime.now();

  final String id;
  final int code; // عد مستمر واحد لكل الملفات
  FileKind kind;
  List<String> clientIds;
  String title; // اسم الممول أو عنوان الملف
  String workArea;
  String activity; // النشاط (في الملف لا العميل)
  String address; // العنوان (في الملف لا العميل)
  bool isLegalEntity; // اعتباري / فردي
  String commercialRegister;
  String regNo; // 9 أرقام
  List<String> fileNo; // 5 مربعات
  int fyStartDay;
  int fyStartMonth;
  bool combined; // مأمورية مدمجة
  String mamuriya;
  String mamuriyaIncome;
  String mamuriyaVat;

  /// المأمورية كما تُعرض: المدمجة باسمها، وغير المدمجة «دخل: ... · قيمة مضافة: ...».
  String get mamuriyaText {
    if (combined) return mamuriya.trim();
    final parts = [
      if (mamuriyaIncome.trim().isNotEmpty) 'دخل: ${mamuriyaIncome.trim()}',
      if (mamuriyaVat.trim().isNotEmpty) 'قيمة مضافة: ${mamuriyaVat.trim()}',
    ];
    return parts.join(' · ');
  }

  List<TaxTypeEntry> taxTypes;
  String summary; // نبذة
  bool confidential;

  /// من يرى الملف السري من الأعضاء (المالك ومدير المكتب يرونه دائماً).
  List<String> viewers;

  /// قائمة من يرى الملف حُددت في 1.19 فما بعد (ملف سري أقدم بلا قائمة: يراه من عنده مهمة عليه).
  bool viewersSet;
  String legalType;
  Map<String, String> legalFields;
  String notes;

  /// 1.47: خاضع لقانون 6 لسنة 2025 (وإلا قانون 91 لسنة 2005)، وتاريخ طلب الاستفادة (اختياري).
  bool law6;
  DateTime? law6Date;

  /// حالة طلب الاستفادة (submitted/accepted/rejected)، وفارغة = من نموذج 10/1 المحفوظ وإلا «مقدَّم».
  String law6Status;
  String law6Turnover; // حجم الأعمال (م2)
  String law6Basis; // مصدره (أحد معايير م2)
  DateTime? law6Start; // أول ربع ق6 لو حدده المستخدم

  /// بعد قبول طلب العدول: أول يوم يعود فيه الملف للقانون 91 (ما قبله يبقى على قانون 6). null = لا عدول.
  DateTime? law6End;
  List<String> law6Checks; // بنود قائمة التحقق المستوفاة
  bool closed; // مؤرشف: انتهت كل إجراءاته، للعرض فقط وبلا مواعيد أو تنبيهات
  DateTime? archivedAt;
  String archivedBy;
  bool get archived => closed;
  DateTime createdAt;

  String get codeLabel => codeStr(code);
  bool get isTax => kind == FileKind.tax;
  List<String> get typeNames => taxTypes.map((t) => t.name).toList();
  List<String> get regParts => regNo.length == 9
      ? [regNo.substring(0, 3), regNo.substring(3, 6), regNo.substring(6)]
      : ['', '', ''];
  String get fileNoJoined => fileNo.where((p) => p.isNotEmpty).join('/');

  Map<String, dynamic> toMap() => {
    'id': id,
    'code': code,
    'kind': kind.name,
    'clientIds': clientIds,
    'title': title,
    'workArea': workArea,
    'activity': activity,
    'address': address,
    'isLegalEntity': isLegalEntity,
    'commercialRegister': commercialRegister,
    'regNo': regNo,
    'fileNo': fileNo,
    'fyStartDay': fyStartDay,
    'fyStartMonth': fyStartMonth,
    'combined': combined,
    'mamuriya': mamuriya,
    'mamuriyaIncome': mamuriyaIncome,
    'mamuriyaVat': mamuriyaVat,
    'taxTypes': taxTypes.map((t) => t.toMap()).toList(),
    'summary': summary,
    'confidential': confidential,
    if (viewersSet) 'viewers': viewers,
    'legalType': legalType,
    'legalFields': legalFields,
    'notes': notes,
    if (law6) 'law6': true,
    if (law6 && law6Date != null) 'law6Date': _s(law6Date),
    if (law6 && law6Status.isNotEmpty) 'law6Status': law6Status,
    if (law6 && law6Turnover.isNotEmpty) 'law6Turnover': law6Turnover,
    if (law6 && law6Basis.isNotEmpty) 'law6Basis': law6Basis,
    if (law6 && law6Start != null) 'law6Start': _s(law6Start),
    if (law6 && law6End != null) 'law6End': _s(law6End),
    if (law6 && law6Checks.isNotEmpty) 'law6Checks': law6Checks,
    'closed': closed,
    'archivedAt': _s(archivedAt),
    'archivedBy': archivedBy,
    'createdAt': _s(createdAt),
  };
  factory OfficeFile.fromMap(Map<String, dynamic> m) => OfficeFile(
    id: m['id'],
    code: (m['code'] as num).toInt(),
    kind: m['kind'] == 'legal' ? FileKind.legal : FileKind.tax,
    clientIds: _ls(m['clientIds']),
    title: m['title'] ?? '',
    workArea: m['workArea'] ?? 'المنازعات والطعون',
    activity: m['activity'] ?? '',
    address: m['address'] ?? '',
    isLegalEntity: m['isLegalEntity'] ?? true,
    commercialRegister: m['commercialRegister'] ?? '',
    regNo: m['regNo'] ?? '',
    fileNo: _ls(m['fileNo']).length == 5 ? _ls(m['fileNo']) : null,
    fyStartDay: (m['fyStartDay'] as num?)?.toInt() ?? 1,
    fyStartMonth: (m['fyStartMonth'] as num?)?.toInt() ?? 1,
    combined: m['combined'] ?? true,
    mamuriya: m['mamuriya'] ?? '',
    mamuriyaIncome: m['mamuriyaIncome'] ?? '',
    mamuriyaVat: m['mamuriyaVat'] ?? '',
    taxTypes: (m['taxTypes'] as List? ?? [])
        .map((e) => TaxTypeEntry.fromMap(Map<String, dynamic>.from(e)))
        .toList(),
    summary: m['summary'] ?? '',
    confidential: m['confidential'] ?? false,
    viewers: _ls(m['viewers']),
    viewersSet: m.containsKey('viewers'),
    legalType: m['legalType'] ?? '',
    legalFields: Map<String, String>.from(
      (m['legalFields'] as Map? ?? {}).map((k, v) => MapEntry('$k', '$v')),
    ),
    notes: m['notes'] ?? '',
    law6: m['law6'] == true,
    law6Date: _d(m['law6Date']),
    law6Status: m['law6Status'] ?? '',
    law6Turnover: m['law6Turnover'] ?? '',
    law6Basis: m['law6Basis'] ?? '',
    law6Start: _d(m['law6Start']),
    law6End: _d(m['law6End']),
    law6Checks: _ls(m['law6Checks']),
    closed: m['closed'] ?? false,
    archivedAt: _d(m['archivedAt']),
    archivedBy: m['archivedBy'] ?? '',
    createdAt: _d(m['createdAt']),
  );
}

/// ما يُسجَّل في الملف: نموذج، أو قرار لجنة، أو حكم محكمة.
const String kCatForm = 'form';
const String kCatDecision = 'decision';
const String kCatRuling = 'ruling';

/// نماذج الفحص (قرار 2026-12-19 07:11): 4 فحص (إخطار بموعد الفحص) و4/3 فحص (إخطار بتجهيز المستندات).
const String kCatExam = 'exam';

/// اسم القسم بالعربي كما في التطبيق (1.30: البحث الشامل كان يعرض القيمة الداخلية form/decision/ruling/exam).
String categoryLabel(String cat) => switch (cat) {
  kCatForm => 'النماذج',
  kCatExam => 'نماذج الفحص',
  kCatDecision => 'قرارات اللجان',
  kCatRuling => 'أحكام المحاكم',
  _ => cat,
};

/// نص مدة الطعن: صفر = غير قابل للطعن، وفارغ (-1) = بلا ميعاد طعن.
String daysText(int days) => days > 0
    ? (days == 1
          ? 'يوم واحد'
          : days == 2
          ? 'يومان'
          : (days % 100 >= 3 && days % 100 <= 10)
          ? '$days أيام'
          : '$days يوماً')
    : (days == 0 ? 'غير قابل للطعن' : 'بلا ميعاد طعن');

/// نموذج ضريبي أو قرار لجنة أو حكم محكمة، وله ميعاد طعن يُحسب من تاريخ العلم أو الإعلان أو جلسة الحكم.
class TaxForm {
  TaxForm({
    required this.id,
    required this.fileId,
    bool isDecision = false,
    String? category,
    required this.name,
    required this.days,
    this.taxType = '',
    this.sap = true,
    this.periodFrom = '',
    this.periodTo = '',
    this.outgoingNo = '',
    this.outgoingDate,
    required this.noticeDate,
    this.impact = '',
    this.tax = '',
    this.notes = '',
    this.decisionNo = '',
    this.issueDate,
    this.court = '',
    this.circuit = '',
    this.caseNo = '',
    this.judicialYear = '',
    this.verdict = '',
    this.manualDue,
    this.extendedBy,
    this.done = false,
    this.doneNote = '',
    this.createdBy = '',
    this.examNotice = false,
    this.examDate,
    this.examMode = 'مكتبي',
    this.examiner = '',
    this.suitNo = '',
    this.suitYear = '',
    this.suitFiled,
    this.suitCourt = '',
    this.suitCircuit = '',
    this.suitHearing,
    this.suitNotes = '',
    DateTime? createdAt,
  }) : category = category ?? (isDecision ? kCatDecision : kCatForm),
       createdAt = createdAt ?? DateTime.now();
  final String id;
  String fileId;
  String category;
  String name;
  int days; // مدة الطعن بالأيام: 0 = غير قابل للطعن، -1 = بلا ميعاد
  String taxType;
  bool sap;
  String periodFrom; // يوم/شهر/سنة
  String periodTo;
  String outgoingNo;
  DateTime? outgoingDate;
  DateTime
  noticeDate; // تاريخ العلم أو الإعلان أو جلسة الحكم = بداية احتساب ميعاد الطعن
  String impact; // الأثر بالجنيه
  String tax; // الضريبة المستحقة من واقع النموذج أو القرار أو الحكم (بالجنيه)
  String notes; // ملاحظات (اختياري)
  String decisionNo;
  DateTime? issueDate;
  String court; // المحكمة
  String circuit; // رقم الدائرة
  String caseNo; // رقم الدعوى
  String judicialYear; // السنة القضائية
  String verdict; // منطوق الحكم
  DateTime? manualDue; // «مد الميعاد» اليدوي
  String? extendedBy;
  bool done;
  String doneNote;
  String createdBy;
  // نماذج الفحص
  bool examNotice; // نموذج 4: إخطار بموعد الفحص (له تاريخ فحص)
  DateTime? examDate; // يوم الفحص
  String examMode; // مكتبي / ميداني
  String examiner; // المأمور المختص بالفحص (اختياري)
  // بيانات الدعوى بعد «تم الطعن» على قرار لجنة الطعن (كلها اختيارية)
  String suitNo; // رقم الدعوى
  String suitYear; // السنة القضائية
  DateTime? suitFiled; // تاريخ إيداع عريضة الدعوى
  String suitCourt; // المحكمة المختصة
  String suitCircuit; // الدائرة
  DateTime? suitHearing; // تاريخ الجلسة
  String suitNotes; // ملاحظات حرة
  DateTime createdAt;

  bool get isExam => category == kCatExam;
  bool get isDecision => category == kCatDecision;
  bool get isRuling => category == kCatRuling;
  bool get isForm => category == kCatForm;

  /// الطعن عليه يكون بدعوى أمام المحكمة: قرار لجنة الطعن ونموذج 1/8 (الإعلان بقرارها).
  bool get suitOnAppeal =>
      !isExam &&
      !isRuling &&
      (name.contains('لجنة طعن') ||
          name.contains('لجنة الطعن') ||
          name.contains('1/8'));
  bool get hasSuit =>
      suitNo.isNotEmpty ||
      suitYear.isNotEmpty ||
      suitFiled != null ||
      suitCourt.isNotEmpty ||
      suitCircuit.isNotEmpty ||
      suitHearing != null ||
      suitNotes.isNotEmpty;

  /// الفترة (السنوات من / إلى) في كل النماذج وقرارات اللجان وأحكام المحاكم.
  /// اسم مرفقات السجل: اسم النموذج ثم السنوات في آخره، بالسنة فقط (مثل «نموذج 19 ضرائب 2022-2023»).
  String get docBaseName {
    String yr(String d) {
      final x = d.split('/');
      return x.length == 3 ? x[2].trim() : '';
    }

    final a = yr(periodFrom), b = yr(periodTo);
    if (a.isEmpty && b.isEmpty) return name;
    if (b.isEmpty || a == b) return '$name $a';
    if (a.isEmpty) return '$name $b';
    return '$name $a-$b';
  }

  bool get hasPeriod => true;

  /// أنواع الضريبة على النموذج (نماذج السداد قد تصدر عن أكثر من نوع، وتُحفظ مفصولة بـ « + »).
  List<String> get taxList => taxType
      .split(kTaxJoin)
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  bool get appealable => days > 0;

  /// بداية الاحتساب: الحكم من جلسته، والقرار من إعلانه، والنموذج من العلم.
  /// نماذج الفحص (قراره 07:14): الساب من تاريخ الصادر لأنه يظهر على حساب الممول في نفس اليوم،
  /// والورقي من تاريخ استلام الخطاب لأنه يصل بالبريد.
  String get baseDateLabel => isExam
      ? (sap ? 'تاريخ الصادر' : 'تاريخ استلام الخطاب')
      : (isRuling
            ? 'تاريخ جلسة الحكم'
            : (isDecision ? 'تاريخ الإعلان' : 'تاريخ العلم'));

  /// «ميعاد الطعن» في النماذج والقرارات والأحكام، و«المهلة» في نماذج الفحص.
  String get dueWord => isExam ? 'المهلة' : 'ميعاد الطعن';

  /// ما يُسجَّل عند الانتهاء.
  String get doneLabel =>
      isExam ? (examNotice ? 'تم الفحص' : 'تم تقديم المستندات') : 'تم الطعن';

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'category': category,
    'isDecision': isDecision,
    'name': name,
    'days': days,
    'taxType': taxType,
    'sap': sap,
    'periodFrom': periodFrom,
    'periodTo': periodTo,
    'outgoingNo': outgoingNo,
    'outgoingDate': _s(outgoingDate),
    'noticeDate': _s(noticeDate),
    'impact': impact,
    'tax': tax,
    'notes': notes,
    'decisionNo': decisionNo,
    'issueDate': _s(issueDate),
    'court': court,
    'circuit': circuit,
    'caseNo': caseNo,
    'judicialYear': judicialYear,
    'verdict': verdict,
    'manualDue': _s(manualDue),
    'extendedBy': extendedBy,
    'done': done,
    'doneNote': doneNote,
    'createdBy': createdBy,
    'examNotice': examNotice,
    'examDate': _s(examDate),
    'examMode': examMode,
    'examiner': examiner,
    'suitNo': suitNo,
    'suitYear': suitYear,
    'suitFiled': _s(suitFiled),
    'suitCourt': suitCourt,
    'suitCircuit': suitCircuit,
    'suitHearing': _s(suitHearing),
    'suitNotes': suitNotes,
    'createdAt': _s(createdAt),
  };
  factory TaxForm.fromMap(Map<String, dynamic> m) => TaxForm(
    id: m['id'],
    fileId: m['fileId'],
    isDecision: m['isDecision'] ?? false,
    category: m['category'],
    name: m['name'] ?? '',
    days: (m['days'] as num?)?.toInt() ?? 30,
    taxType: m['taxType'] ?? '',
    sap: m['sap'] ?? true,
    periodFrom: m['periodFrom'] ?? '',
    periodTo: m['periodTo'] ?? '',
    outgoingNo: m['outgoingNo'] ?? '',
    outgoingDate: _d(m['outgoingDate']),
    noticeDate: _d(m['noticeDate']) ?? DateTime.now(),
    impact: m['impact'] ?? '',
    tax: m['tax'] ?? '',
    notes: m['notes'] ?? '',
    decisionNo: m['decisionNo'] ?? '',
    issueDate: _d(m['issueDate']),
    court: m['court'] ?? '',
    circuit: m['circuit'] ?? '',
    caseNo: m['caseNo'] ?? '',
    judicialYear: m['judicialYear'] ?? '',
    verdict: m['verdict'] ?? '',
    manualDue: _d(m['manualDue']),
    extendedBy: m['extendedBy'],
    done: m['done'] ?? false,
    doneNote: m['doneNote'] ?? '',
    createdBy: m['createdBy'] ?? '',
    examNotice: m['examNotice'] ?? false,
    examDate: _d(m['examDate']),
    examMode: m['examMode'] ?? 'مكتبي',
    examiner: m['examiner'] ?? '',
    suitNo: m['suitNo'] ?? '',
    suitYear: m['suitYear'] ?? '',
    suitFiled: _d(m['suitFiled']),
    suitCourt: m['suitCourt'] ?? '',
    suitCircuit: m['suitCircuit'] ?? '',
    suitHearing: _d(m['suitHearing']),
    suitNotes: m['suitNotes'] ?? '',
    createdAt: _d(m['createdAt']),
  );
}

/// سجل إقرار مقدَّم أو ممدود لفترة معينة.
class ReturnRecord {
  ReturnRecord({
    required this.id,
    required this.fileId,
    required this.key,
    this.submittedAt,
    this.submittedBy,
    this.extendedTo,
    this.extendedBy,
  });
  final String id;
  final String fileId;
  final String key; // نوع + فترة
  DateTime? submittedAt;
  String? submittedBy;
  DateTime? extendedTo;
  String? extendedBy;

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'key': key,
    'submittedAt': _s(submittedAt),
    'submittedBy': submittedBy,
    'extendedTo': _s(extendedTo),
    'extendedBy': extendedBy,
  };
  factory ReturnRecord.fromMap(Map<String, dynamic> m) => ReturnRecord(
    id: m['id'],
    fileId: m['fileId'],
    key: m['key'],
    submittedAt: _d(m['submittedAt']),
    submittedBy: m['submittedBy'],
    extendedTo: _d(m['extendedTo']),
    extendedBy: m['extendedBy'],
  );
}

/// معرّف «ملف» وهمي لمواد المكتبة الضريبية والقانونية (تُخزَّن كمرفقات بلا ملف عميل).
const String kLibraryId = '__library__';

/// مرفق مهمة عامة بلا ملف.
const String kNoFileId = '__task__';
const List<String> kLibraryCategories = [
  'كتب دورية',
  'تعليمات تنفيذية',
  'قوانين ولوائح',
  'أخرى',
];

class Attachment {
  Attachment({
    required this.id,
    required this.fileId,
    required this.name,
    required this.mime,
    required this.localPath,
    this.size = 0,
    this.addedBy = '',
    DateTime? addedAt,
    this.isPoa = false,
    this.poaNo = '',
    this.notary = '',
    this.uploaded = false,
    this.remoteId = '',
    this.formId = '',
    this.category = '',
    this.taskId = '',
    this.ext = '',
  }) : addedAt = addedAt ?? DateTime.now();
  final String id;
  final String fileId;
  String name;
  String mime; // image / pdf
  String localPath;
  int size;
  String addedBy;
  DateTime addedAt;
  bool isPoa;
  String poaNo;
  String notary;
  bool uploaded;
  String remoteId; // معرّف الملف على درايف المكتب
  String category; // تصنيف مادة المكتبة (فارغ لمرفقات الملفات)
  String formId; // لو المرفق خاص بنموذج أو قرار أو حكم (ربط كامل مع السجل)
  String taskId; // لو المرفق خاص بمهمة مسندة
  String ext; // امتداد الملف الأصلي (docx، doc…) لملفات Word

  bool get isImage => mime == 'image';
  bool get isWord => mime == 'word';
  String get kindLabel => isImage ? 'صورة' : (isWord ? 'Word' : 'PDF');

  /// اسم الملف عند المشاركة أو الفتح بتطبيق آخر، بامتداده الصحيح.
  String get shareName {
    final e = isImage ? 'jpg' : (isWord ? (ext.isEmpty ? 'docx' : ext) : 'pdf');
    return name.toLowerCase().endsWith('.$e') ? name : '$name.$e';
  }

  bool get isLibrary => fileId == kLibraryId;

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'name': name,
    'mime': mime,
    'localPath': localPath,
    'size': size,
    'addedBy': addedBy,
    'addedAt': _s(addedAt),
    'isPoa': isPoa,
    'poaNo': poaNo,
    'notary': notary,
    'uploaded': uploaded,
    'remoteId': remoteId,
    'formId': formId,
    'category': category,
    'taskId': taskId,
    'ext': ext,
  };
  factory Attachment.fromMap(Map<String, dynamic> m) => Attachment(
    id: m['id'],
    fileId: m['fileId'],
    name: m['name'] ?? '',
    mime: m['mime'] ?? 'image',
    localPath: m['localPath'] ?? '',
    size: (m['size'] as num?)?.toInt() ?? 0,
    addedBy: m['addedBy'] ?? '',
    addedAt: _d(m['addedAt']),
    isPoa: m['isPoa'] ?? false,
    poaNo: m['poaNo'] ?? '',
    notary: m['notary'] ?? '',
    uploaded: m['uploaded'] ?? false,
    remoteId: m['remoteId'] ?? '',
    formId: m['formId'] ?? '',
    category: m['category'] ?? '',
    taskId: m['taskId'] ?? '',
    ext: m['ext'] ?? '',
  );
}

enum TaskStatus { newTask, doing, done }

class TaskItem {
  TaskItem({
    required this.id,
    this.fileId,
    this.trashedFileId,
    required this.title,
    this.details = '',
    required this.assigneeId,
    required this.assignedById,
    required this.due,
    List<String>? reminders,
    this.status = TaskStatus.newTask,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.doneNote = '',
    this.urgedAt,
    this.lastUpdate = '',
    this.formId = '',
  }) : reminders =
           reminders ?? ['يوم الإسناد', 'منتصف المدة', 'قبل الميعاد بيوم'],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
  final String id;
  String? fileId;

  /// 1.36: ملف المهمة وهو في سلة المهملات؛ يبقيها مخفية عمّن لا يرى الملف إن كان سرياً، ويرجع عند الاسترجاع.
  String? trashedFileId;
  String title;
  String details;
  String assigneeId;
  String assignedById;
  DateTime due;
  List<String> reminders;
  TaskStatus status;
  DateTime createdAt;
  DateTime updatedAt;
  String doneNote;
  DateTime? urgedAt;
  String lastUpdate;
  String formId; // مهمة مسندة من نموذج أو قرار أو حكم: تحمل بياناته للعرض فقط

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    if (trashedFileId != null) 'trashedFileId': trashedFileId,
    'formId': formId,
    'title': title,
    'details': details,
    'assigneeId': assigneeId,
    'assignedById': assignedById,
    'due': _s(due),
    'reminders': reminders,
    'status': status.name,
    'createdAt': _s(createdAt),
    'updatedAt': _s(updatedAt),
    'doneNote': doneNote,
    'urgedAt': _s(urgedAt),
    'lastUpdate': lastUpdate,
  };
  factory TaskItem.fromMap(Map<String, dynamic> m) => TaskItem(
    id: m['id'],
    fileId: m['fileId'],
    trashedFileId: m['trashedFileId'],
    title: m['title'] ?? '',
    details: m['details'] ?? '',
    assigneeId: m['assigneeId'] ?? '',
    assignedById: m['assignedById'] ?? '',
    due: _d(m['due']) ?? DateTime.now(),
    reminders: _ls(m['reminders']),
    status: TaskStatus.values.firstWhere(
      (s) => s.name == m['status'],
      orElse: () => TaskStatus.newTask,
    ),
    createdAt: _d(m['createdAt']),
    updatedAt: _d(m['updatedAt']),
    doneNote: m['doneNote'] ?? '',
    urgedAt: _d(m['urgedAt']),
    lastUpdate: m['lastUpdate'] ?? '',
    formId: m['formId'] ?? '',
  );
}

class AppNotice {
  AppNotice({
    required this.id,
    required this.userId,
    required this.kind,
    required this.title,
    required this.body,
    DateTime? at,
    this.read = false,
    this.ref = '',
  }) : at = at ?? DateTime.now();
  final String id;
  final String userId;
  final String kind; // assign, urgent, cal, doc, done
  final String title;
  final String body;
  final DateTime at;
  bool read;
  final String ref; // مثل task:ID أو form:ID

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'kind': kind,
    'title': title,
    'body': body,
    'at': _s(at),
    'read': read,
    'ref': ref,
  };
  factory AppNotice.fromMap(Map<String, dynamic> m) => AppNotice(
    id: m['id'],
    userId: m['userId'],
    kind: m['kind'] ?? 'doc',
    title: m['title'] ?? '',
    body: m['body'] ?? '',
    at: _d(m['at']),
    read: m['read'] ?? false,
    ref: m['ref'] ?? '',
  );
}

/// 1.59: إشعار قديم يُنظَّف: المقروء بعد 60 يوماً، وغيره بعد 120 (نفس pruneNotices في server/Code.gs).
bool noticeExpired(AppNotice n, DateTime now) =>
    now.difference(n.at).inHours >= (n.read ? 60 : 120) * 24;

class Holiday {
  Holiday({required this.id, required this.date, required this.name});
  final String id;
  DateTime date;
  String name;
  Map<String, dynamic> toMap() => {'id': id, 'date': _s(date), 'name': name};
  factory Holiday.fromMap(Map<String, dynamic> m) => Holiday(
    id: m['id'],
    date: _d(m['date']) ?? DateTime.now(),
    name: m['name'] ?? '',
  );
}

class LogEntry {
  LogEntry({
    required this.id,
    required this.userId,
    required this.action,
    DateTime? at,
  }) : at = at ?? DateTime.now();
  final String id;
  final String userId;
  final String action;
  final DateTime at;
  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'action': action,
    'at': _s(at),
  };
  factory LogEntry.fromMap(Map<String, dynamic> m) => LogEntry(
    id: m['id'],
    userId: m['userId'] ?? '',
    action: m['action'] ?? '',
    at: _d(m['at']),
  );
}

/// 1.43: مدد الاحتفاظ بسجل النظام التي يختار منها المالك (بالأيام)، والافتراضي 10 (قراره 2026-12-26).
const List<int> kLogKeepOptions = [10, 20, 30];
const int kLogKeepDefault = 10;

/// 1.43: «سجل الحذف» أعلى سجل النظام: آخر حذف يدوي (من ومتى وكم) وآخر حذف تلقائي (متى وكم).
/// يكتبه الخادم وحده في الإعدادات باسم logPurge، ولا يُحذف.
class LogPurgeInfo {
  const LogPurgeInfo({
    this.manualAt,
    this.manualBy = '',
    this.manualCount = 0,
    this.autoAt,
    this.autoCount = 0,
  });
  final DateTime? manualAt;
  final String manualBy;
  final int manualCount;
  final DateTime? autoAt;
  final int autoCount;

  static DateTime? _ms(dynamic v) {
    final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
    if (n == null || n <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(n);
  }

  static int _n(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  factory LogPurgeInfo.fromMap(dynamic raw) {
    if (raw is! Map) return const LogPurgeInfo();
    return LogPurgeInfo(
      manualAt: _ms(raw['manualAt']),
      manualBy: '${raw['manualBy'] ?? ''}',
      manualCount: _n(raw['manualCount']),
      autoAt: _ms(raw['autoAt']),
      autoCount: _n(raw['autoCount']),
    );
  }

  Map<String, dynamic> toMap() => {
    if (manualAt != null) 'manualAt': manualAt!.millisecondsSinceEpoch,
    'manualBy': manualBy,
    'manualCount': manualCount,
    if (autoAt != null) 'autoAt': autoAt!.millisecondsSinceEpoch,
    'autoCount': autoCount,
  };
}

/// بند في سلة المهملات: عميل أو ملف محذوف بكل ما يلزم لاسترجاعه. يُحذف نهائياً بعد [kTrashDays] يوماً.
const int kTrashDays = 30;

/// 1.59: ملف كبير (نماذجه ومستنداته كثيرة) لا يسعه سجل واحد: يُحفظ مضغوطاً (filez) ومعه أجزاء (filez-part).
const String kTrashBig = 'filez';
const String kTrashPart = 'filez-part';
const int kTrashInline = 40000;

class TrashItem {
  TrashItem({
    required this.id,
    required this.kind,
    required this.title,
    this.code = 0,
    required this.deletedAt,
    this.deletedBy = '',
    required Map<String, dynamic> data,
    this.partIds = const [],
    this.complete = true,
  }) : _data = data,
       _chunks = null,
       _slim = null;

  TrashItem._big(Map<String, dynamic> m, List<String> chunks, this.partIds, this.complete)
    : id = m['id'],
      kind = 'file',
      title = m['title'] ?? '',
      code = (m['code'] as num?)?.toInt() ?? 0,
      deletedAt = _d(m['deletedAt']) ?? DateTime.now(),
      deletedBy = m['deletedBy'] ?? '',
      _chunks = chunks,
      _slim = Map<String, dynamic>.from((m['data'] as Map?)?['file'] as Map? ?? {});
  final String id;
  final String kind; // client | file
  final String title;
  final int code;
  final DateTime deletedAt;
  final String deletedBy;
  Map<String, dynamic>? _data;
  final List<String>? _chunks;
  final Map<String, dynamic>? _slim;

  /// سجلات الأجزاء التابعة، تُحذف معه.
  final List<String> partIds;

  /// وصلت كل الأجزاء. غير ذلك لا يُسترجع ولا يُحذف نهائياً حتى تكتمل المزامنة.
  final bool complete;

  Map<String, dynamic> get data => _data ??= () {
    try {
      return Map<String, dynamic>.from(
        jsonDecode(utf8.decode(gzip.decode(base64Decode(_chunks!.join())))) as Map,
      );
    } catch (_) {
      return <String, dynamic>{'file': _slim ?? {}};
    }
  }();

  bool get isFile => kind == 'file';
  DateTime get purgeAt => deletedAt.add(const Duration(days: kTrashDays));
  int daysLeft(DateTime now) {
    final d = purgeAt.difference(now).inHours;
    return d <= 0 ? 0 : (d / 24).ceil();
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'kind': kind,
    'title': title,
    'code': code,
    'deletedAt': _s(deletedAt),
    'deletedBy': deletedBy,
    'data': data,
  };

  /// السجلات كما تُحفظ: واحد عادي، أو سجل مضغوط وأجزاؤه إن كان الملف كبيراً.
  List<Map<String, dynamic>> toRecords() {
    final one = toMap();
    if (!isFile || jsonEncode(one).length <= kTrashInline) return [one];
    final z = base64Encode(gzip.encode(utf8.encode(jsonEncode(data))));
    final chunks = [for (var i = 0; i < z.length; i += kTrashInline) z.substring(i, i + kTrashInline > z.length ? z.length : i + kTrashInline)];
    final f = Map<String, dynamic>.from(data['file'] as Map);
    return [
      // الأجزاء أولاً، فلا يصل السجل الرئيسي قبلها.
      for (var i = 1; i < chunks.length; i++)
        {'id': '$id~$i', 'kind': kTrashPart, 'title': title, 'code': code, 'deletedAt': _s(deletedAt), 'deletedBy': deletedBy, 'data': {'id': f['id'], 'of': id, 'i': i, 'z': chunks[i]}},
      {
        ...one,
        'kind': kTrashBig,
        'data': {
          'file': {for (final k in const ['id', 'code', 'kind', 'title', 'clientIds', 'confidential', 'viewers']) if (f.containsKey(k)) k: f[k]},
          'n': chunks.length,
          'z': chunks.first,
        },
      },
    ];
  }

  /// يجمع سجلات السلة: الكبير مع أجزائه في بند واحد.
  static List<TrashItem> fromRecords(List<Map<String, dynamic>> all) {
    final parts = <String, Map<int, Map<String, dynamic>>>{};
    for (final m in all.where((m) => m['kind'] == kTrashPart)) {
      final d = m['data'] as Map;
      (parts['${d['of']}'] ??= {})[(d['i'] as num).toInt()] = m;
    }
    return [
      for (final m in all)
        if (m['kind'] == kTrashBig)
          () {
            final d = m['data'] as Map;
            final n = (d['n'] as num?)?.toInt() ?? 1;
            final mine = parts[m['id']] ?? const {};
            final full = [for (var i = 1; i < n; i++) i].every(mine.containsKey);
            return TrashItem._big(
              m,
              ['${d['z']}', for (var i = 1; i < n && full; i++) '${(mine[i]!['data'] as Map)['z']}'],
              [for (final x in mine.values) '${x['id']}'],
              full,
            );
          }()
        else if (m['kind'] != kTrashPart)
          TrashItem.fromMap(m),
    ];
  }

  factory TrashItem.fromMap(Map<String, dynamic> m) => TrashItem(
    id: m['id'],
    kind: m['kind'] ?? 'file',
    title: m['title'] ?? '',
    code: (m['code'] as num?)?.toInt() ?? 0,
    deletedAt: _d(m['deletedAt']) ?? DateTime.now(),
    deletedBy: m['deletedBy'] ?? '',
    data: Map<String, dynamic>.from(m['data'] ?? {}),
  );
}

/// رسالة من منظومة الضرائب وصلت لبريد المكتب بتحويل تلقائي من بريد العميل (لا تُحفظ في الشيت، تُقرأ من بريد المكتب).
class MailMsg {
  MailMsg({
    required this.id,
    required this.at,
    required this.from,
    required this.to,
    required this.subject,
    required this.body,
  });
  final String id;
  final DateTime at;
  final String from;
  final String to; // عنوان العميل الأصلي (يبقى في الرسالة المحوّلة)
  final String subject;
  final String body; // نص مختصر من الرسالة

  Map<String, dynamic> toMap() => {
    'id': id,
    'at': _s(at),
    'from': from,
    'to': to,
    'subject': subject,
    'body': body,
  };
  factory MailMsg.fromMap(Map<String, dynamic> m) => MailMsg(
    id: '${m['id']}',
    at: _d(m['at']) ?? DateTime.now(),
    from: m['from'] ?? '',
    to: m['to'] ?? '',
    subject: m['subject'] ?? '',
    body: m['body'] ?? '',
  );
}

/// كود تأكيد تحويل البريد الذي يرسله جيميل لبريد المكتب عند إضافته للتحويل في بريد العميل.
class MailFwdCode {
  MailFwdCode({required this.email, required this.code, required this.at});
  final String email; // بريد العميل الذي طلب التحويل
  final String code;
  final DateTime at;

  Map<String, dynamic> toMap() => {'email': email, 'code': code, 'at': _s(at)};
  factory MailFwdCode.fromMap(Map<String, dynamic> m) => MailFwdCode(
    email: m['email'] ?? '',
    code: '${m['code'] ?? ''}',
    at: _d(m['at']) ?? DateTime.now(),
  );
}

// ---------------- 1.21 ----------------

/// اتصال أو رسالة واتساب بدأت من داخل التطبيق مع عميل. التطبيق لا يعرف هل ردّ العميل ولا مدة المكالمة،
/// فالنتيجة تُكتب في الملاحظة.
class ContactLog {
  ContactLog({
    required this.id,
    required this.clientId,
    required this.memberId,
    required this.kind,
    required this.phone,
    this.note = '',
    DateTime? at,
  }) : at = at ?? DateTime.now();
  final String id;
  final String clientId;
  final String memberId;
  final String kind; // call | whatsapp
  final String phone;
  String note;
  final DateTime at;
  bool get isCall => kind == 'call';
  String get kindLabel => isCall ? 'اتصال' : 'واتساب';
  Map<String, dynamic> toMap() => {
    'id': id,
    'clientId': clientId,
    'memberId': memberId,
    'kind': kind,
    'phone': phone,
    'note': note,
    'at': _s(at),
  };
  factory ContactLog.fromMap(Map<String, dynamic> m) => ContactLog(
    id: m['id'],
    clientId: m['clientId'] ?? '',
    memberId: m['memberId'] ?? '',
    kind: m['kind'] ?? 'call',
    phone: m['phone'] ?? '',
    note: m['note'] ?? '',
    at: _d(m['at']),
  );
}

/// محضر حجز على مديونية.
class Seizure {
  Seizure({
    required this.id,
    this.no = '',
    this.kind = '',
    DateTime? date,
    this.notes = '',
    this.liftedAt,
    this.liftNotes = '',
  }) : date = date ?? DateTime.now();
  final String id;
  String no; // رقم المحضر
  String kind; // نوع الحجز (تحت يد الغير، على المنقولات، على العقار، ...)
  DateTime date;
  String notes;
  DateTime? liftedAt; // رفع الحجز
  String liftNotes;
  bool get lifted => liftedAt != null;
  Map<String, dynamic> toMap() => {
    'id': id,
    'no': no,
    'kind': kind,
    'date': _s(date),
    'notes': notes,
    'liftedAt': _s(liftedAt),
    'liftNotes': liftNotes,
  };
  factory Seizure.fromMap(Map<String, dynamic> m) => Seizure(
    id: m['id'] ?? '',
    no: m['no'] ?? '',
    kind: m['kind'] ?? '',
    date: _d(m['date']),
    notes: m['notes'] ?? '',
    liftedAt: _d(m['liftedAt']),
    liftNotes: m['liftNotes'] ?? '',
  );
}

/// قسط في جدول التقسيط.
class Installment {
  Installment({
    required this.id,
    required this.due,
    required this.amount,
    this.paidAt,
    this.paidBy = '',
  });
  final String id;
  DateTime due;
  String amount; // بالجنيه
  DateTime? paidAt;
  String paidBy;
  bool get paid => paidAt != null;
  Map<String, dynamic> toMap() => {
    'id': id,
    'due': _s(due),
    'amount': amount,
    'paidAt': _s(paidAt),
    'paidBy': paidBy,
  };
  factory Installment.fromMap(Map<String, dynamic> m) => Installment(
    id: m['id'] ?? '',
    due: _d(m['due']) ?? DateTime.now(),
    amount: '${m['amount'] ?? ''}',
    paidAt: _d(m['paidAt']),
    paidBy: m['paidBy'] ?? '',
  );
}

/// مديونية ضريبية على ملف: المبلغ ومحاضر الحجز والتقسيط.
class DebtCase {
  DebtCase({
    required this.id,
    required this.fileId,
    this.taxType = '',
    this.period = '',
    this.amount = '',
    this.notes = '',
    List<Seizure>? seizures,
    List<Installment>? installments,
    this.closed = false,
    this.createdBy = '',
    DateTime? createdAt,
  }) : seizures = seizures ?? [],
       installments = installments ?? [],
       createdAt = createdAt ?? DateTime.now();
  final String id;
  String fileId;
  String taxType;
  String period; // الفترة (سنوات)
  String amount; // المديونية بالجنيه
  String notes;
  List<Seizure> seizures;
  List<Installment> installments;
  bool closed; // سُددت أو انتهت
  String createdBy;
  DateTime createdAt;

  List<Seizure> get activeSeizures => seizures.where((x) => !x.lifted).toList();
  List<Installment> get unpaid =>
      installments.where((x) => !x.paid).toList()
        ..sort((a, b) => a.due.compareTo(b.due));

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'taxType': taxType,
    'period': period,
    'amount': amount,
    'notes': notes,
    'seizures': seizures.map((x) => x.toMap()).toList(),
    'installments': installments.map((x) => x.toMap()).toList(),
    'closed': closed,
    'createdBy': createdBy,
    'createdAt': _s(createdAt),
  };
  factory DebtCase.fromMap(Map<String, dynamic> m) => DebtCase(
    id: m['id'],
    fileId: m['fileId'] ?? '',
    taxType: m['taxType'] ?? '',
    period: m['period'] ?? '',
    amount: '${m['amount'] ?? ''}',
    notes: m['notes'] ?? '',
    seizures: (m['seizures'] as List? ?? [])
        .map((e) => Seizure.fromMap(Map<String, dynamic>.from(e)))
        .toList(),
    installments: (m['installments'] as List? ?? [])
        .map((e) => Installment.fromMap(Map<String, dynamic>.from(e)))
        .toList(),
    closed: m['closed'] == true,
    createdBy: m['createdBy'] ?? '',
    createdAt: _d(m['createdAt']),
  );
}

/// مبلغ مكتوب بالجنيه (قد يحوي فواصل أو أرقاماً عربية) إلى رقم.
double? money(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v.trim();
  for (var i = 0; i < 10; i++) t = t.replaceAll(ar[i], '$i');
  t = t.replaceAll('٫', '.').replaceAll(RegExp(r'[^0-9.\-]'), '');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

/// مبلغ للعرض: 12,500 جنيه (بلا كسور إلا إن وُجدت).
String egp(double v) {
  final neg = v < 0;
  final a = v.abs();
  final whole = a.truncate();
  final frac = ((a - whole) * 100).round();
  final digits = '$whole';
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  final f = frac == 0 ? '' : '.${'$frac'.padLeft(2, '0')}';
  return '${neg ? '-' : ''}$b$f جنيه';
}
