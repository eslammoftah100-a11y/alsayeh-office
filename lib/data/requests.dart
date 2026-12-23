/// 1.23: الطلبات بقوالب (طلب إنهاء المنازعة أولاً، وقوالب يضيفها المالك ومدير المكتب).
///
/// - طلب إنهاء المنازعة نموذج رسمي صادر بقرار: شكله ونصه ثابتان حرفياً كما في الأصل، والإضافة
///   الوحيدة لوجو المكتب أعلى اليسار. القابل للتعديل فيه رقم القانون وسنته فقط (قراره 2026-12-23).
/// - القوالب الأخرى عامة: عنوان وسطور ترويسة ونص وخانات بأنواعها ومقدّم الطلب.
library;

import 'dart:math' as math;

/// نوع خانة في قالب.
class ReqFieldType {
  static const text = 'text'; // سطر
  static const long = 'long'; // سطران أو أكثر
  static const number = 'number';
  static const date = 'date';
  static const checks = 'checks'; // مربعات اختيار (أكثر من اختيار)
  static const all = [text, long, number, date, checks];
  static String label(String t) => switch (t) {
    long => 'نص طويل',
    number => 'رقم',
    date => 'تاريخ',
    checks => 'مربعات اختيار',
    _ => 'نص قصير',
  };
}

/// مصدر الملء التلقائي لخانة من بيانات الملف والعميل.
class ReqSource {
  static const none = '';
  static const taxpayer = 'taxpayer';
  static const regNo = 'regNo';
  static const activity = 'activity';
  static const address = 'address';
  static const office = 'office';
  static const phone = 'phone';
  static const email = 'email';
  static const fileCode = 'fileCode';
  static const commercialRegister = 'commercialRegister';
  static const today = 'today';
  static const all = [
    none,
    taxpayer,
    regNo,
    activity,
    address,
    office,
    phone,
    email,
    commercialRegister,
    fileCode,
    today,
  ];
  static String label(String s) => switch (s) {
    taxpayer => 'اسم الممول',
    regNo => 'رقم التسجيل الضريبي',
    activity => 'النشاط',
    address => 'عنوان النشاط',
    office => 'المأمورية',
    phone => 'تليفون العميل',
    email => 'بريد العميل',
    commercialRegister => 'السجل التجاري',
    fileCode => 'كود الملف',
    today => 'تاريخ اليوم',
    _ => 'يكتبها العضو',
  };
}

class ReqField {
  ReqField({
    required this.key,
    required this.label,
    this.type = ReqFieldType.text,
    this.source = ReqSource.none,
    List<String>? options,
  }) : options = options ?? [];
  final String key;
  String label;
  String type;
  String source;
  List<String> options; // لمربعات الاختيار

  Map<String, dynamic> toMap() => {
    'key': key,
    'label': label,
    'type': type,
    'source': source,
    if (options.isNotEmpty) 'options': options,
  };
  factory ReqField.fromMap(Map<String, dynamic> m) => ReqField(
    key: '${m['key'] ?? ''}',
    label: '${m['label'] ?? ''}',
    type: '${m['type'] ?? ReqFieldType.text}',
    source: '${m['source'] ?? ''}',
    options: (m['options'] as List? ?? []).map((e) => '$e').toList(),
  );
}

/// معرّف القالب الرسمي الثابت، ومعرّف سجل إعداده (رقم القانون وسنته) في ورقة القوالب.
const kDisputeTemplateId = 'dispute';

/// قالب طلب. [builtIn] للقالب الرسمي (إنهاء المنازعة)، ولا يُحذف ولا يتغير شكله.
class ReqTemplate {
  ReqTemplate({
    required this.id,
    required this.title,
    List<String>? headings,
    this.addressee = '',
    this.addresseeOffice = false,
    this.greeting = '',
    this.body = '',
    List<ReqField>? fields,
    this.signer = true,
    this.builtIn = false,
    this.lawNo = '',
    this.lawYear = '',
    this.createdBy = '',
    DateTime? createdAt,
  }) : headings = headings ?? [],
       fields = fields ?? [],
       createdAt = createdAt ?? DateTime.now();
  final String id;
  String title; // اسم القالب في القوائم
  List<String> headings; // سطور العنوان في أعلى الطلب (بالوسط وبخط عريض)
  String addressee; // سطر المخاطَب، مثل «السيد الأستاذ/ رئيس مأمورية»
  bool addresseeOffice; // يُكمل سطر المخاطَب باسم المأمورية من الملف
  String greeting; // مثل «تحية طيبة وبعد،»
  String body; // نص الطلب
  List<ReqField> fields;
  bool signer; // كتلة «مقدمه» (الاسم والصفة والتوكيل)
  bool builtIn;
  String lawNo; // للقالب الرسمي فقط: رقم قانون تجديد العمل (152)
  String lawYear; // وسنته (2026)
  String createdBy;
  DateTime createdAt;

  bool get isDispute => id == kDisputeTemplateId;

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'headings': headings,
    'addressee': addressee,
    'addresseeOffice': addresseeOffice,
    'greeting': greeting,
    'body': body,
    'fields': fields.map((f) => f.toMap()).toList(),
    'signer': signer,
    'builtIn': builtIn,
    if (lawNo.isNotEmpty) 'lawNo': lawNo,
    if (lawYear.isNotEmpty) 'lawYear': lawYear,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
  };
  factory ReqTemplate.fromMap(Map<String, dynamic> m) => ReqTemplate(
    id: '${m['id']}',
    title: '${m['title'] ?? ''}',
    headings: (m['headings'] as List? ?? []).map((e) => '$e').toList(),
    addressee: '${m['addressee'] ?? ''}',
    addresseeOffice: m['addresseeOffice'] == true,
    greeting: '${m['greeting'] ?? ''}',
    body: '${m['body'] ?? ''}',
    fields: (m['fields'] as List? ?? [])
        .map((e) => ReqField.fromMap(Map<String, dynamic>.from(e)))
        .toList(),
    signer: m['signer'] != false,
    builtIn: m['builtIn'] == true,
    lawNo: '${m['lawNo'] ?? ''}',
    lawYear: '${m['lawYear'] ?? ''}',
    createdBy: '${m['createdBy'] ?? ''}',
    createdAt: DateTime.tryParse('${m['createdAt'] ?? ''}'),
  );

  static String newFieldKey() =>
      'f${DateTime.now().microsecondsSinceEpoch}${math.Random().nextInt(999)}';
}

/// القالب الرسمي لطلب إنهاء المنازعة. نصه ثابت في lib/services/request_doc.dart حرفياً؛
/// هنا رقم القانون وسنته فقط (القيمة المحفوظة على الخادم تغلب هذه الافتراضية).
ReqTemplate disputeTemplate({String lawNo = '152', String lawYear = '2026'}) =>
    ReqTemplate(
      id: kDisputeTemplateId,
      title: 'طلب إنهاء منازعة ضريبية',
      builtIn: true,
      lawNo: lawNo,
      lawYear: lawYear,
    );

/// خانات طلب إنهاء المنازعة (مفاتيح القيم المحفوظة في الطلب).
class DisputeKeys {
  static const office = 'office';
  static const taxpayer = 'taxpayer';
  static const regNo = 'regNo';
  static const activityAddress = 'activityAddress';
  static const activity = 'activity';
  static const mailAddress = 'mailAddress';
  static const email = 'email';
  static const phone = 'phone';
  static const taxTypes = 'taxTypes'; // قائمة من kDisputeTaxBoxes
  static const periods = 'periods';
  static const base = 'base';
  static const tax = 'tax';
  static const committee = 'committee';
  static const appealNo = 'appealNo';
  static const court = 'court';
  static const caseNo = 'caseNo';
}

/// مقدّم الطلب (مشترك بين كل القوالب).
class SignerKeys {
  static const name = 'signerName';
  static const role = 'signerRole';
  static const poa = 'signerPoa';
  static const defaultName = 'إسلام السايح';
  static const defaultRole = 'وكيلاً عن الممول';
}

/// مربعات «نوع الضريبة» في الطلب الرسمي، بترتيب الجدول: كل صف (يمين، يسار). النص حرفياً من الأصل.
const kDisputeTaxBoxes = [
  'الضريبة على ارباح الأشخاص الاعتبارية',
  'الضريبة على أرباح الأشخاص الطبيعيين',
  'الضريبة على الأجور والمرتبات',
  'الدمغة ورسم تنمية الموارد المالية للدولة',
  'الضريبة العامة على المبيعات/القيمة المضافة',
  'الضريبة على العقارات المبنية',
  'الضريبة على مقابل دخول المسارح والملاهى',
];

/// المربع المقابل لنوع ضريبة مسجل في الملف (الأرباح التجارية حسب كيان الملف).
String? disputeBoxFor(String taxType, {required bool legalEntity}) {
  final t = taxType.trim();
  if (t == 'أرباح تجارية' || t.contains('أرباح'))
    return legalEntity ? kDisputeTaxBoxes[0] : kDisputeTaxBoxes[1];
  if (t.contains('كسب') || t.contains('أجور') || t.contains('مرتبات'))
    return kDisputeTaxBoxes[2];
  if (t.contains('دمغة')) return kDisputeTaxBoxes[3];
  if (t.contains('قيمة مضافة') || t.contains('مبيعات'))
    return kDisputeTaxBoxes[4];
  if (t.contains('عقار') && !t.contains('تصرفات')) return kDisputeTaxBoxes[5];
  if (t.contains('ملاهي') || t.contains('ملاهى') || t.contains('مسارح'))
    return kDisputeTaxBoxes[6];
  return null;
}

/// حالات متابعة الطلب.
class ReqStatus {
  static const notSubmitted = '';
  static const submitted = 'submitted';
  static const reviewing = 'reviewing';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const all = [submitted, reviewing, accepted, rejected];
  static String label(String s) => switch (s) {
    submitted => 'مقدَّم',
    reviewing => 'قيد الدراسة',
    accepted => 'مقبول',
    rejected => 'مرفوض',
    _ => 'لم يُقدَّم بعد',
  };
}

/// طلب مُعَدّ لملف.
class OfficeRequest {
  OfficeRequest({
    required this.id,
    required this.fileId,
    required this.templateId,
    required this.title,
    Map<String, dynamic>? values,
    this.status = ReqStatus.notSubmitted,
    this.submittedAt,
    this.wordId = '',
    this.pdfId = '',
    this.notes = '',
    this.createdBy = '',
    DateTime? createdAt,
  }) : values = values ?? {},
       createdAt = createdAt ?? DateTime.now();
  final String id;
  String fileId;
  String templateId;
  String title;
  Map<String, dynamic> values; // نص لكل خانة، وقائمة لمربعات الاختيار
  String status;
  DateTime? submittedAt; // تاريخ التقديم
  String wordId; // مرفق Word في الملف
  String pdfId; // مرفق PDF في الملف
  String notes;
  String createdBy;
  DateTime createdAt;

  String text(String k) => '${values[k] ?? ''}'.trim();
  List<String> list(String k) =>
      (values[k] as List? ?? []).map((e) => '$e').toList();

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'templateId': templateId,
    'title': title,
    'values': values,
    'status': status,
    'submittedAt': submittedAt?.toIso8601String(),
    'wordId': wordId,
    'pdfId': pdfId,
    'notes': notes,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
  };
  factory OfficeRequest.fromMap(Map<String, dynamic> m) => OfficeRequest(
    id: '${m['id']}',
    fileId: '${m['fileId'] ?? ''}',
    templateId: '${m['templateId'] ?? ''}',
    title: '${m['title'] ?? ''}',
    values: Map<String, dynamic>.from(m['values'] as Map? ?? {}),
    status: '${m['status'] ?? ''}',
    submittedAt: DateTime.tryParse('${m['submittedAt'] ?? ''}'),
    wordId: '${m['wordId'] ?? ''}',
    pdfId: '${m['pdfId'] ?? ''}',
    notes: '${m['notes'] ?? ''}',
    createdBy: '${m['createdBy'] ?? ''}',
    createdAt: DateTime.tryParse('${m['createdAt'] ?? ''}'),
  );
}

/// أرقام عربية مشرقية (للعنوان الرسمي: ١٥٢ لسنة ٢٠٢٦).
String arDigits(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  return v.replaceAllMapped(RegExp(r'[0-9]'), (m) => ar[int.parse(m[0]!)]);
}
