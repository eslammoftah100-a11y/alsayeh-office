/// نموذج (25) توقف: إخطار بالتوقف عن النشاط (1.26).
/// الأصل: request-templates/form25-cessation.jpg. الترويسة «مصلحة الضرائب المصرية»، خلفية بيضاء،
/// والشعار الجديد أعلى اليسار ورقم النموذج تحته.
library;

import '../form_dsl.dart';

const _g = 'بيانات الممول';
const _s = 'بيانات التوقف';
const kStopTypes = ['كلياً', 'جزئياً'];

/// خانة بإطار مفتوح من أعلى (كما في الأصل): حدان جانبيان وخط سفلي.
/// في Word يبقى الخط السفلي فقط تحت الكلام ([bottomInWord])، والجوانب في PDF وحده.
List<FE> _bracket(double l, double r, double t, double b, {List<double> cuts = const [], double width = 1.6, bool bottomInWord = true}) => [
  FLineE(l, t, l, b, width: width, pdfOnly: true),
  FLineE(r, t, r, b, width: width, pdfOnly: true),
  FLineE(l, b, r, b, width: width, pdfOnly: !bottomInWord),
  for (final x in cuts) FLineE(x, t + (b - t) * 0.35, x, b, width: width, pdfOnly: true),
];

final formCessation = FormDef(
  id: 'eta-25-cessation',
  title: 'إخطار بالتوقف عن النشاط',
  formNo: 'نموذج ( ٢٥ ) توقف',
  category: 'التسجيل',
  sources: ['form25-cessation.jpg'],
  crop: [-18, 0, 1099, 1580],
  pages: [
    [
      // الترويسة والشعار
      const FText(984, 42, 'وزارة المالية', size: 24.7, bold: true),
      const FLineE(903, 75, 957, 75, width: 1.3),
      const FText(1035, 83, 'مصلحة الضرائب المصرية', size: 24.7, bold: true),
      const FEmblem(84, 18, 80),
      const FText(124, 104, 'نموذج ( ٢٥ ) توقف', size: 22.1, bold: true, align: FAlign.center),
      const FText(541, 97, 'إخطــــار', size: 30, bold: true, align: FAlign.center),
      const FText(541, 138, 'بالتوقف عن النشاط', size: 31, bold: true, align: FAlign.center),
      const FLineE(-18, 190, 1099, 190, width: 2.2),
      const FText(1032, 220, 'يمكنكم الإخطار بالتوقف عن طريق الاتصال الإلكترونى بالمـأمورية المختصة .', size: 25.5, bold: true),
      // بيانات الممول
      const FRect(47, 269, 987, 150, width: 1.6),
      const FText(1012, 293, 'اسم الممول :', size: 22.1),
      ..._bracket(543, 901, 286, 318),
      // 1.27: قيم الإطار والمأمورية مرفوعة عن خطوطها وعلى سطر عناوينها
      const FField('taxpayer', 'اسم الممول', 893, 289, 342, size: 22.1, src: FSrc.taxpayer, group: _g),
      const FText(537, 293, 'رقم الملف الضريبى', size: 22.1),
      ..._bracket(64, 374, 285, 318, cuts: [115, 179, 248, 311], bottomInWord: false),
      const FSlots(64, 285, 310, 33, key: 'fileNo', label: 'رقم الملف الضريبي', kind: FKind.text, src: FSrc.fileNo, box: false, sep: '', sepAt: [0.203, 0.406, 0.629, 0.835], parts: 5, size: 20.8, group: _g),
      const FText(1012, 337, 'العـــــنوان :', size: 22.1),
      ..._bracket(65, 901, 329, 361),
      const FField('address', 'العنوان', 893, 333, 820, size: 22.1, src: FSrc.address, group: _g),
      const FText(1012, 381, 'النشـــــاط :', size: 22.1),
      ..._bracket(492, 901, 377, 411),
      const FField('activity', 'النشاط', 893, 378, 393, size: 22.1, src: FSrc.activity, group: _g),
      const FText(478, 381, 'رقم التسجيل الضريبى', size: 22.1),
      // رقم التسجيل 9 أرقام في 3 خانات (الأصل القديم 4 خانات لا تقسم 9 أرقام)
      ..._bracket(64, 296, 378, 411, cuts: [141, 219], bottomInWord: false),
      const FSlots(64, 378, 232, 33, key: 'regNo', label: 'رقم التسجيل الضريبي', src: FSrc.regNo, box: false, sep: '', size: 20.8, group: _g),
      // المأمورية
      const FText(1032, 466, 'السيد الأستاذ / رئيس مأمورية ضرائب', size: 24.2, bold: true),
      ..._bracket(46, 680, 460, 491),
      const FField('office', 'المأمورية', 670, 462, 616, size: 24.7, src: FSrc.office, group: _g),
      // نص الإخطار
      const FText(1032, 515, 'تطبيقاً لأحكـــــام المــــــادة ( ٧٩ ) من القانون رقم ٩١ لسنة ٢٠٠٥ ولائحــــته التـــــنفيذية نحيط ســـيادتكم علماً بأننا توقفنا عــــــن', size: 21.4),
      const FText(1032, 561, 'النشاط', size: 21.4),
      // 1.27: الاختيار في منتصف المسافة بين «النشاط» و«اعتباراً من»
      const FField('stopType', 'نوع التوقف', 972, 561, 120, size: 21.4, kind: FKind.choice, options: kStopTypes, group: _s, empty: '{ كلياً / جزئياً }', centerValue: true),
      const FText(848, 561, 'اعتباراً من', size: 21.4),
      const FText(717, 542, 'يوم', size: 16.9, align: FAlign.center),
      const FText(647, 542, 'شهر', size: 16.9, align: FAlign.center),
      const FText(558, 542, 'سنة', size: 16.9, align: FAlign.center),
      ..._bracket(513, 751, 565, 593, cuts: [613, 684], bottomInWord: false),
      const FSlots(513, 565, 238, 28, key: 'stopDate', label: 'تاريخ التوقف', kind: FKind.date, box: false, sep: '', sepAt: [0.2815, 0.5798], size: 20.8, group: _s),
      // 1.27: العنوان يتبع الاختيار؛ الفارغ و«جزئياً» بنص الأصل، و«كلياً» = «الكلى»
      const FText(495, 561, 'وأن التوقف الجزئى عن :', size: 21.4, showIf: '!stopType=كلياً'),
      const FText(495, 561, 'وأن التوقف الكلى عن :', size: 21.4, showIf: 'stopType=كلياً'),
      for (final y in [643.0, 688.0, 732.0, 777.0, 822.0, 866.0, 909.0]) FDots(1032, 48, y, step: 4.6, r: 0.9),
      const FField('partial', 'التوقف عن (الجزئي أو الكلي)', 1032, 624, 984, size: 22.1, kind: FKind.long, lines: 7, lineGap: 44.4, group: _s),
      const FText(1032, 946, 'وأن سبب التوقف هو :', size: 21.4),
      for (final y in [1002.0, 1046.0, 1091.0, 1135.0, 1180.0]) FDots(1032, 48, y, step: 4.6, r: 0.9),
      const FField('reason', 'سبب التوقف', 1032, 983, 984, size: 22.1, kind: FKind.long, lines: 5, lineGap: 44.4, group: _s),
      const FText(563, 1218, 'وتفضلوا بقبول فائق الاحترام ،،،', size: 23.4, align: FAlign.center),
      const FText(214, 1346, 'توقيع الممول', size: 22.1, align: FAlign.center),
      const FDots(313, 116, 1387, step: 4.2, r: 0.8),
      // التذييل
      const FText(1035, 1496, 'موقع المصلحة: www.incometax.gov.eg', size: 20.8),
      const FText(432, 1496, 'البريد الإليكترونى: tpservice@incometax.gov.eg', size: 20.8),
    ],
  ],
);
