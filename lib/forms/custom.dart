/// قالب يضيفه المالك أو مدير المكتب («إضافة نموذج»): عنوان ونص ومسميات خانات.
/// يُرسم بنفس الترويسة والشعار، ومتنه متدفق. لا يعتمد على باقي التطبيق.
library;

import 'form_dsl.dart';

class CustomFormSpec {
  const CustomFormSpec({
    required this.id,
    required this.title,
    this.formNo = '',
    this.addressee = 'السيد الأستاذ / رئيس مأمورية ضرائب',
    this.body = '',
    this.fields = const [],
    this.closing = 'وتفضلوا بقبول فائق الاحترام ،،،',
  });
  final String id;
  final String title; // عنوان الطلب كما يُطبع
  final String formNo; // يُطبع تحت الشعار (اختياري)
  final String addressee;
  final String body; // نص ثابت قبل الخانات
  final List<String> fields; // مسميات الخانات بالترتيب
  final String closing;

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'formNo': formNo,
    'addressee': addressee,
    'body': body,
    'fields': fields,
    'closing': closing,
  };
  factory CustomFormSpec.fromMap(Map<String, dynamic> m) => CustomFormSpec(
    id: '${m['id']}',
    title: '${m['title'] ?? ''}',
    formNo: '${m['formNo'] ?? ''}',
    addressee: '${m['addressee'] ?? 'السيد الأستاذ / رئيس مأمورية ضرائب'}',
    body: '${m['body'] ?? ''}',
    fields: [for (final x in (m['fields'] as List? ?? [])) '$x'],
    closing: '${m['closing'] ?? 'وتفضلوا بقبول فائق الاحترام ،،،'}',
  );
}

/// مفتاح خانة القالب المضاف بترتيبها.
String customFieldKey(int i) => 'f${i + 1}';

FormDef customForm(CustomFormSpec c) => FormDef(
  id: c.id,
  title: c.title,
  formNo: c.formNo,
  category: 'قوالب المكتب',
  crop: const [0, 0, 1485, 2100],
  pages: [
    [
      const FText(1225, 84, 'جمهورية مصر العربية', size: 30, bold: true, align: FAlign.center),
      const FText(1225, 128, 'وزارة المالية', size: 30, bold: true, align: FAlign.center),
      const FText(1225, 167, 'مصلحة الضرائب المصرية', size: 30, bold: true, align: FAlign.center),
      const FEmblem(158, 26, 160),
      if (c.formNo.isNotEmpty) FText(238, 190, c.formNo, size: 26, bold: true, align: FAlign.center),
      FText(742, 300, c.title, size: 40, bold: true, align: FAlign.center, w: 900),
      FLabeled(1382, 470, '${c.addressee}${c.addressee.trim().endsWith(':') ? '' : ' :'}', 'office', 520, size: 34, bold: true, vsize: 32, src: FSrc.office, inputLabel: 'المأمورية', group: 'بيانات الممول'),
      const FText(845, 570, 'تحية طيبة وبعد ،،،', size: 30, bold: true),
      FFlow(
        640,
        x1: 1382,
        x2: 130,
        [
          if (c.body.trim().isNotEmpty) FBlock(text: c.body.trim(), size: 28, justify: true, before: 0),
          for (final (i, f) in c.fields.indexed)
            FBlock(size: 28, before: 14, group: 'بيانات الطلب', pairs: [FPair('$f :', customFieldKey(i), inputLabel: f, big: true)]),
          FBlock(text: c.closing, size: 30, bold: true, align: FAlign.center, before: 40),
          const FBlock(pairs: [FPair('مقدمه لسيادتكم', '', at: 0.67)], size: 27, bold: true, before: 30),
          const FBlock(size: 25, bold: true, before: 6, group: 'مقدّم الطلب', pairs: [FPair('الاســــــم :', 'signerName', src: FSrc.signerName, at: 0.6, inputLabel: 'اسم مقدّم الطلب', big: true)]),
          const FBlock(size: 25, bold: true, before: 2, group: 'مقدّم الطلب', pairs: [FPair('الصفــــة :', 'signerRole', src: FSrc.signerRole, at: 0.6, inputLabel: 'صفة مقدّم الطلب')]),
          const FBlock(size: 25, bold: true, before: 2, group: 'مقدّم الطلب', pairs: [FPair('الرقم القومي :', 'nationalId', at: 0.6, inputLabel: 'الرقم القومي لمقدّم الطلب')]),
          const FBlock(size: 25, bold: true, before: 2, pairs: [FPair('التوقيـــــع :', '', at: 0.6)]),
          const FBlock(size: 25, bold: true, before: 2, group: 'مقدّم الطلب', pairs: [FPair('تحـــريراً في :', 'signDate', kind: FKind.date, at: 0.6, inputLabel: 'تحريراً في')]),
        ],
      ),
    ],
  ],
);
