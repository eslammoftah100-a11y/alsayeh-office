/// طلب إنهاء منازعة ضريبية (قانون 152 لسنة 2026 بتجديد العمل بالقانون 79 لسنة 2016).
/// نموذج رسمي صادر بقرار: نصه وترتيبه وجدوله كما هي حرفياً، والإضافة الوحيدة شعار المصلحة أعلى اليسار.
/// القابل للتعديل فقط رقم القانون وسنته (من إعداد القالب، للمالك ومدير المكتب).
library;

import '../form_dsl.dart';

const kDisputeId = 'dispute-termination';

/// الجهة المنظور أمامها النزاع: واحدة فقط (قراره 2026-12-23).
const kDisputeForums = ['لجنة الطعن', 'محكمة'];

/// مربعات «نوع الضريبة» بترتيب الجدول (يمين ثم يسار في كل صف)، النص حرفياً من الأصل.
const kDisputeTaxBoxes = [
  'الضريبة على ارباح الأشخاص الاعتبارية',
  'الضريبة على أرباح الأشخاص الطبيعيين',
  'الضريبة على الأجور والمرتبات',
  'الدمغة ورسم تنمية الموارد المالية للدولة',
  'الضريبة العامة على المبيعات/القيمة المضافة',
  'الضريبة على العقارات المبنية',
  'الضريبة على مقابل دخول المسارح والملاهي',
];

String _ar(String v) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return v.replaceAllMapped(RegExp(r'[0-9]'), (m) => d[int.parse(m[0]!)]);
}

FormDef disputeForm({String lawNo = '152', String lawYear = '2026'}) {
  const s = 25.0; // خط البيانات
  const bs = 31.5; // العنوان
  final cells = <FE>[];
  // الجدول: أعمدة 95 | 602.5 | 1111 ، صفوف 840 | 896 | 951 | 1007 | 1063
  const rows = [840.0, 896.0, 951.0, 1007.0, 1063.0];
  for (var i = 0; i < kDisputeTaxBoxes.length; i++) {
    final r = i ~/ 2, right = i % 2 == 0;
    final top = rows[r];
    final cellR = right ? 1101.0 : 593.0;
    final boxX = right ? 609.0 : 109.0;
    cells.add(FText(cellR, top + 1, kDisputeTaxBoxes[i], size: 21, bold: true));
    cells.add(
      FMark(
        boxX,
        top + 9,
        92,
        h: 39,
        key: 'taxTypes',
        option: kDisputeTaxBoxes[i],
        square: true,
        rounded: true,
        width: 1.3,
      ),
    );
  }
  return FormDef(
    id: kDisputeId,
    title: 'طلب إنهاء منازعة ضريبية',
    formNo: 'طلب إنهاء منازعة ضريبية طبقاً للقانون رقم $lawNo لسنة $lawYear',
    category: 'إنهاء المنازعات',
    sources: const ['dispute-termination-original.jpg'],
    crop: const [0, 0, 1271, 1800],
    dotScale: 1.75,
    years: const [FYears('periods', 'yearFrom', 'yearTo')],
    extraInputs: const [
      FInput(
        key: 'taxTypes',
        label: 'نوع الضريبة',
        kind: FKind.multi,
        options: kDisputeTaxBoxes,
        group: 'نوع الضريبة',
      ),
      // 1.25: الفترة سنتان فقط «من / إلى»
      FInput(key: 'yearFrom', label: 'الفترة الضريبية من سنة', kind: FKind.year, group: 'النزاع'),
      FInput(key: 'yearTo', label: 'إلى سنة', kind: FKind.year, group: 'النزاع'),
      // 1.25: الجهة المنظور أمامها النزاع إما لجنة الطعن وإما محكمة
      FInput(key: 'forum', label: 'الجهة المنظور أمامها النزاع', kind: FKind.choice, options: kDisputeForums, group: 'الجهة المنظور أمامها النزاع'),
    ],
    pages: [
      [
        const FEmblem(105, 70, 112),
        const FText(610, 247, 'طلب', size: bs, bold: true, align: FAlign.center),
        FText(
          610,
          290,
          'إنهاء منازعة ضريبية طبقاً للقانون رقم ${_ar(lawNo)} لسنة ${_ar(lawYear)}',
          size: bs,
          bold: true,
          align: FAlign.center,
        ),
        const FText(
          610,
          336,
          'بتجديد العمل بالقانون رقم ٧٩ لسنة ٢٠١٦',
          size: bs,
          bold: true,
          align: FAlign.center,
        ),
        const FText(
          610,
          378,
          'في شأن إنهاء المنازعات الضريبية',
          size: bs,
          bold: true,
          align: FAlign.center,
        ),
        const FLabeled(
          1111,
          420,
          'السيد الأستاذ /رئيس مأمورية /مركز',
          'office',
          113,
          size: 36,
          bold: true,
          vsize: 36, // 1.25: بخط العنوان وحجمه وعلى سطره
          gap: 10,
          strip: 'مركز', // «/مركز» في العنوان: لا تتكرر
          src: FSrc.office,
          inputLabel: 'المأمورية / المركز',
          group: 'بيانات الممول',
        ),
        const FText(1046, 471, 'تحية طيبة وبعد،', size: 30, bold: true),
        const FText(
          1104,
          514,
          'برجاء التكرم بإحالة النزاع الموضح بياناته بعد إلى لجنة إنهاء المنازعات الضريبية المختصة.',
          size: s,
          bold: true,
        ),
        const FLabeled(1111, 561, 'اسم الممول/المكلف/', 'taxpayer', 114, size: s, bold: true, gap: 1, src: FSrc.taxpayer, group: 'بيانات الممول'),
        const FLabeled(1115, 605, 'رقم التسجيل الضريبي/', 'regNo', 640, size: s, bold: true, gap: 1, src: FSrc.regNo, kind: FKind.regNo, group: 'بيانات الممول'),
        const FLabeled(635, 605, 'عنوان النشاط/', 'activityAddress', 115, size: s, bold: true, gap: 1, src: FSrc.address, group: 'بيانات الممول'),
        const FLabeled(1111, 650, 'النشاط/', 'activity', 116, size: s, bold: true, gap: 1, src: FSrc.activity, group: 'بيانات الممول'),
        const FLabeled(1110, 695, 'عنوان المراسلة/', 'mailAddress', 125, size: s, bold: true, gap: 1, src: FSrc.address, group: 'بيانات الممول', hint: 'يبدأ بعنوان النشاط، ويمكن تعديله'),
        const FLabeled(1111, 741, 'البريد الإلكتروني/', 'email', 605, size: s, bold: true, gap: 1, src: FSrc.email, group: 'بيانات الممول'),
        const FLabeled(600, 741, 'رقم الهاتف/', 'phone', 115, size: s, bold: true, gap: 1, src: FSrc.phone, group: 'بيانات الممول'),
        const FText(1111, 791, 'نوع الضريبة', size: 27, bold: true, underline: true),
        const FRect(95, 840, 1016, 223, width: 1.4),
        const FLineE(602.5, 840, 602.5, 1063, width: 1.4),
        const FLineE(95, 896, 1111, 896, width: 1.4),
        const FLineE(95, 951, 1111, 951, width: 1.4),
        const FLineE(95, 1007, 1111, 1007, width: 1.4),
        ...cells,
        const FLabeled(1104, 1098, 'الفترة /الفترات الضريبية/', 'periods', 119, size: s, bold: true, gap: 1, group: 'النزاع', input: false),
        const FDots(1112, 122, 1176),
        const FLabeled(1115, 1189, 'قيمة الوعاء المتنازع عليه/', 'base', 616, size: s, bold: true, gap: 1, kind: FKind.amount, words: true, group: 'النزاع'),
        const FLabeled(612, 1189, 'قيمة الضريبة المتنازع عليها', 'tax', 116, size: s, bold: true, gap: 1, kind: FKind.amount, words: true, group: 'النزاع'),
        const FText(1112, 1236, 'الجهة المنظور أمامها النزاع حالياً', size: 31, bold: true, underline: true),
        const FLabeled(1115, 1279, 'لجنة الطعن:', 'committee', 750, size: s, bold: true, gap: 6, group: 'الجهة المنظور أمامها النزاع', inputLabel: 'لجنة الطعن', when: 'forum=لجنة الطعن'),
        const FLabeled(745, 1279, 'رقم الطعن/', 'appealNo', 135, size: s, bold: true, gap: 1, group: 'الجهة المنظور أمامها النزاع', when: 'forum=لجنة الطعن'),
        const FLabeled(1105, 1324, 'محكمة:', 'court', 606, size: s, bold: true, gap: 6, group: 'الجهة المنظور أمامها النزاع', inputLabel: 'المحكمة', when: 'forum=محكمة'),
        const FLabeled(600, 1324, 'رقم الدعوى/', 'caseNo', 150, size: s, bold: true, gap: 1, group: 'الجهة المنظور أمامها النزاع', when: 'forum=محكمة'),
        const FText(506, 1418, 'مقدمه/', size: 29, bold: true),
        const FText(492, 1465, 'الاسم/', size: s, bold: true),
        const FField('signerName', 'اسم مقدّم الطلب', 433, 1465, 330, size: s, src: FSrc.signerName, group: 'مقدّم الطلب'),
        const FText(492, 1506, 'الصفة/', size: s, bold: true),
        const FField('signerRole', 'صفة مقدّم الطلب', 433, 1506, 330, size: s, src: FSrc.signerRole, group: 'مقدّم الطلب'),
        const FText(589, 1553, 'التوكيل/التفويض/', size: s, bold: true),
        const FField('poa', 'التوكيل/التفويض', 420, 1553, 320, size: s, group: 'مقدّم الطلب'),
      ],
    ],
  );
}
