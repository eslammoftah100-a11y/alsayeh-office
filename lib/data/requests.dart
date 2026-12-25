/// 1.23: «قوالب الطلبات» — الطلبات المقدمة وإعدادات القوالب (اعتمدها 2026-12-23).
///
/// - رسم القوالب وإخراجها PDF وWord في lib/forms (محرك مستقل عن التطبيق).
/// - هنا ما يخص التطبيق: الطلب المحفوظ في الملف، وحالته وتاريخ تقديمه، وإعدادات القوالب
///   (رقم قانون إنهاء المنازعات وسنته، قائمة «علي النموذج رقم»، والقوالب المضافة).
library;

import '../forms/forms.dart';

/// حالات متابعة الطلب (قراره: تاريخ التقديم والحالة فقط، بلا تنبيه تأخير).
class ReqStatus {
  static const submitted = 'submitted';
  static const reviewing = 'reviewing';
  static const accepted = 'accepted';
  static const rejected = 'rejected';
  static const all = [submitted, reviewing, accepted, rejected];
  static String label(String s) => switch (s) {
    reviewing => 'قيد الدراسة',
    accepted => 'مقبول',
    rejected => 'مرفوض',
    _ => 'مقدَّم',
  };
}

/// طلب أُعدّ من قالب وحُفظ في ملف.
class OfficeRequest {
  OfficeRequest({
    required this.id,
    required this.fileId,
    required this.templateId,
    required this.title,
    Map<String, dynamic>? values,
    this.status = ReqStatus.submitted,
    DateTime? submittedAt,
    this.recordId = '',
    this.pdfId = '',
    this.wordId = '',
    this.notes = '',
    this.createdBy = '',
    DateTime? createdAt,
  }) : values = values ?? {},
       submittedAt = submittedAt ?? DateTime.now(),
       createdAt = createdAt ?? DateTime.now();
  final String id;
  String fileId;
  String templateId;
  String title; // اسم الطلب (اسم ملفي PDF وWord)
  Map<String, dynamic> values; // قيمة كل خانة (نص، أو قائمة للاختيار المتعدد)
  String status;
  DateTime submittedAt; // تاريخ التقديم
  String recordId; // السجل المرتبط (نموذج أو قرار أو حكم) إن وُجد
  String pdfId; // مرفق PDF في الملف
  String wordId; // مرفق Word في الملف
  String notes;
  String createdBy;
  DateTime createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'fileId': fileId,
    'templateId': templateId,
    'title': title,
    'values': values,
    'status': status,
    'submittedAt': submittedAt.toIso8601String(),
    'recordId': recordId,
    'pdfId': pdfId,
    'wordId': wordId,
    'notes': notes,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
  };
  factory OfficeRequest.fromMap(Map<String, dynamic> m) => OfficeRequest(
    id: '${m['id']}',
    fileId: '${m['fileId'] ?? ''}',
    templateId: '${m['templateId'] ?? ''}',
    title: '${m['title'] ?? ''}',
    values: '${m['templateId'] ?? ''}' == kAppealPetitionId ? migrateAppeal(Map<String, dynamic>.from(m['values'] as Map? ?? {})) : Map<String, dynamic>.from(m['values'] as Map? ?? {}),
    status: '${m['status'] ?? ReqStatus.submitted}',
    submittedAt: DateTime.tryParse('${m['submittedAt'] ?? ''}'),
    recordId: '${m['recordId'] ?? ''}',
    pdfId: '${m['pdfId'] ?? ''}',
    wordId: '${m['wordId'] ?? ''}',
    notes: '${m['notes'] ?? ''}',
    createdBy: '${m['createdBy'] ?? ''}',
    createdAt: DateTime.tryParse('${m['createdAt'] ?? ''}'),
  );
}

/// 1.31: صحيفة الطعن صارت كما في الموسوعة: خانة واحدة حرة «أوجه الخلاف / أسباب الطعن» بدل الأقسام الأربعة.
/// الطلب المحفوظ قبلها: نصوص أقسامه تُجمع في الخانة الجديدة بترتيبها وتحت عناوينها كما كانت تُطبع، بلا فقد حرف.
/// ملفا PDF وWord المحفوظان معه يبقيان كما أُخرجا؛ «تعديل الطلب» يعيد إخراجهما بالشكل الجديد.
const kAppealPetitionId = 'eta-1-appeal-petition';
const _appealParts = [
  ('subject', 'الموضوع'),
  ('formal', 'أولاً: الناحية الشكلية'),
  ('grounds', 'ثانياً: الناحية الموضوعية (أوجه الخلاف / أسباب الطعن)'),
  ('requests', 'ثالثاً: الطلبات'),
];

Map<String, dynamic> migrateAppeal(Map<String, dynamic> v) {
  final parts = [
    for (final (k, title) in _appealParts)
      if (v[k] is String && (v[k] as String).trim().isNotEmpty) (k, title, v[k] as String),
  ];
  for (final (k, _) in _appealParts) {
    v.remove(k);
  }
  v.remove('period'); // الفترة القديمة المجمعة؛ السنتان من/إلى محفوظتان في yearFrom وyearTo
  if (parts.isEmpty) return v;
  // أسباب الطعن وحدها تُنقل كما هي: عنوانها مطبوع في القالب
  final text = parts.length == 1 && parts.single.$1 == 'grounds' ? parts.single.$3 : [for (final (_, title, t) in parts) '$title\n$t'].join('\n\n');
  final now = '${v['reasons'] ?? ''}'.trim();
  v['reasons'] = now.isEmpty ? text : '$now\n\n$text';
  return v;
}

/// معرّفات سجلات إعدادات القوالب (ورقة reqTemplates).
class ReqTplIds {
  static const dispute = 'dispute'; // {lawNo, lawYear}
  static const appealTypes = 'appealTypes'; // {list}
  static const customPrefix = 'custom-'; // قالب مضاف
}

/// مقدّم الطلب الافتراضي في كل القوالب (قراره 2026-12-23 14:51).
const kDefaultSignerName = 'إسلام السايح';
const kDefaultSignerRole = 'وكيلاً عن الممول';

/// سطر الإرشاد أعلى «قوالب الطلبات» (قراره 2026-12-23). لا يظهر في المطبوع.
const kTemplatesGuide = 'جميع القوالب تُطبع بنفس شكل النموذج الرسمي المعتمد.';

/// المربع المقابل لنوع ضريبة مسجل في الملف (الأرباح التجارية حسب كيان الملف، وكسب العمل = الأجور والمرتبات).
String? disputeBoxFor(String taxType, {required bool legalEntity}) {
  final t = taxType.trim();
  if (t.contains('أرباح')) return legalEntity ? kDisputeTaxBoxes[0] : kDisputeTaxBoxes[1];
  if (t.contains('كسب') || t.contains('أجور') || t.contains('مرتبات')) return kDisputeTaxBoxes[2];
  if (t.contains('دمغة')) return kDisputeTaxBoxes[3];
  if (t.contains('قيمة مضافة') || t.contains('مبيعات')) return kDisputeTaxBoxes[4];
  if (t.contains('عقار') && !t.contains('تصرفات')) return kDisputeTaxBoxes[5];
  if (t.contains('ملاه') || t.contains('مسارح')) return kDisputeTaxBoxes[6];
  return null;
}

/// نوع الضريبة في صحيفة الطعن حسب نوع الملف.
/// 1.31 (صحيفة الطعن من الموسوعة): اختيار النموذج المطعون عليه يعلّم نوع ضريبته المعروف (19 ض → الدخل…)،
/// ويبقى نوع الضريبة اختياراً قابلاً للتغيير باليد كما في صحيفة السايح السابقة. نموذج لا يُعرف نوعه
/// يزيل ما عُلّم تلقائياً للنموذج السابق وحده، لا ما اختاره المستخدم أو نزل من الملف.
void appealTaxFromForm(Map<String, dynamic> values, String old, String v) {
  if (kAppealTaxOf[v] case final tax?) {
    values['taxType'] = tax;
  } else if (kAppealTaxOf[old] case final auto? when '${values['taxType'] ?? ''}' == auto) {
    values.remove('taxType');
  }
}

String? appealTaxFor(String taxType) {
  final t = taxType.trim();
  if (t.contains('قيمة مضافة') || t.contains('مبيعات')) return kAppealTaxTypes[1];
  if (t.contains('دمغة')) return kAppealTaxTypes[2];
  if (t.contains('تنمية')) return kAppealTaxTypes[3];
  if (t.isEmpty) return null;
  return kAppealTaxTypes[0];
}
