/// نموذج رقم (1) طعن: صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد.
/// قالب 1.7 (قراره 2026-12-24 18:31): الأصل الذي أرسله، وأسباب الطعن خانة واحدة حرة بدل الأقسام الأربعة، وما طال يتابع في صفحة تالية.
/// زيادات متفق عليها على الأصل: رقم الملف الضريبي، وتاريخ استلام النموذج (يُطبع حين يُكتب)، و«تحريراً في».
/// قالب واحد لكل النماذج المطعون عليها؛ يتغير «على النموذج رقم ( … )» فقط.
/// النصوص المحفوظة بالأقسام القديمة ينقلها `migrateAppeal` في data/models.dart.
library;

import '../form_dsl.dart';
import 'audit_kit.dart' show kAuditCrop;
import 'notice_kit.dart';

/// النماذج المطعون عليها (قائمة افتراضية؛ «إضافة جديد» يضيف لها من التطبيق).
const kAppealFormTypes = ['19 ض', '38 مرتبات', '19 دمغة', '15 قيمة مضافة', '8 عقاري', '5 تحصيل جبري'];
const kAppealTaxTypes = ['ضريبة الدخل', 'ضريبة القيمة المضافة', 'ضريبة الدمغة', 'رسم التنمية'];

/// نوع الضريبة المعروف من النموذج المطعون عليه، يُعلَّم في المربع الأيسر عند اختياره (قراره 2026-12-24 22:54).
/// ما ليس هنا (8 عقاري، 5 تحصيل جبري، وما يضيفه المستخدم) لا مربع له في الأصل، فلا يُعلَّم له شيء.
const kAppealTaxOf = {'19 ض': 'ضريبة الدخل', '38 مرتبات': 'ضريبة الدخل', '19 دمغة': 'ضريبة الدمغة', '15 قيمة مضافة': 'ضريبة القيمة المضافة'};

/// مكان الاسم بين القوسين 88 كالأصل. الاسم الأطول («15 قيمة مضافة»، أو ما يضيفه المستخدم) يبعد له القوس الأيسر
/// فيُطبع بحجم «19 ض» نفسه بدل أن يصغر أو يخرج من القوس. الفارغ والقصير كالأصل تماماً.
Map<String, String> _derive(FValues v) {
  final t = fv(v, 'formType').trim();
  if (t.length < 10) return const {};
  return {'formTypeW': '1', t.length < 16 ? 'formTypeM' : 'formTypeL': t};
}

const _g = 'بيانات الممول';
const _f = 'النموذج المطعون عليه';
const _sg = 'مقدّم الطلب';

/// سطر في كتلة التوقيع أسفل اليسار، ونقطه بعد عنوانه وهو فارغ.
FBlock _sign(String label, String key, {String? name, FKind kind = FKind.text, FSrc src = FSrc.none, double before = 9}) =>
    FBlock(size: 20, before: before, group: _sg, pairs: [FPair(label, key, kind: kind, src: src, at: 0.675, inputLabel: name, big: true, dots: true)]);

/// حاشية أسفل الصحيفة.
FBlock _note(String t, {double before = 2}) => FBlock(text: t, size: 21.6, bullet: true, justify: true, before: before);

final formAppeal = FormDef(
  id: 'eta-1-appeal-petition',
  title: 'صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد',
  formNo: 'نموذج رقم (1) طعن',
  category: 'الطعون',
  dense: true,
  dotScale: 1.6,
  derive: _derive,
  sources: const ['1-طعن'],
  crop: kAuditCrop,
  extraInputs: const [
    FInput(key: 'formType', label: 'على النموذج رقم', kind: FKind.choice, options: kAppealFormTypes, group: _f),
    FInput(key: 'taxType', label: 'نوع الضريبة', kind: FKind.choice, options: kAppealTaxTypes, group: _f),
    FInput(key: 'noticeDate', label: 'تاريخ الإخطار بنموذج ربط الضريبة', kind: FKind.date, group: _f),
    FInput(key: 'receiptDate', label: 'تاريخ استلام النموذج', kind: FKind.date, group: _f),
    FInput(key: 'diff', label: 'الفروق الضريبية', kind: FKind.amount, group: _f),
    // 1.25: الفترة سنتان فقط «من / إلى»
    FInput(key: 'yearFrom', label: 'عن الفترة من سنة', kind: FKind.year, group: _f),
    FInput(key: 'yearTo', label: 'إلى سنة', kind: FKind.year, group: _f),
  ],
  pages: [
    [
      const FEmblem(139, 14, 145),
      nc(1079, 65.9, 'جمهورية مصر العربية', 21),
      nc(1079, 119.9, 'وزارة المالية', 21),
      nc(1079.5, 174.1, 'مصلحة الضرائب المصرية', 20.4, u: true),
      nt(307, 173.2, 'نموذج رقم ( ١ ) طعن', 23.6),
      const FRect(93, 208, 249, 134, width: 2),
      nt(326, 229.6, 'رقم مرجعي :', 22),
      const FDots(208, 106, 240, step: 6, r: 0.78),
      nt(325, 269.9, 'صحيفة طعن رقم :', 21.2),
      const FDots(166, 112, 284, step: 6, r: 0.78),
      nt(326, 316.6, 'تاريخ الإيداع :    /    /   ٢٠م', 22),
      const FRect(92, 350, 249, 162, width: 2),
      nt(301, 369.1, 'ضريبة الدخل', 16.7, b: true),
      nt(301, 410, 'ضريبة القيمة المضافة', 17.2, b: true),
      nt(301, 453, 'ضريبة الدمغة', 17.2, b: true),
      nt(301, 495.1, 'رسم التنمية', 16.8, b: true),
      for (final (y, t) in const [(370.0, 'ضريبة الدخل'), (411.0, 'ضريبة القيمة المضافة'), (451.0, 'ضريبة الدمغة'), (490.0, 'رسم التنمية')]) FMark(310, y - 10, 20, key: 'taxType', option: t, width: 1.5),
      nc(677, 240, 'صحيفـة طعن', 44),
      nc(677, 295.5, 'وفقاً لأحكام قانون الإجراءات الضريبية الموحد', 25.9),
      nt(817, 342, 'على النموذج رقم (', 24.3, b: true),
      FText(541, nTop(342, 24.3), ')', size: 24.3, bold: true, showIf: '!formTypeW'),
      FText(480, nTop(342, 24.3), ')', size: 24.3, bold: true, showIf: 'formTypeM'),
      FText(380, nTop(342, 24.3), ')', size: 24.3, bold: true, showIf: 'formTypeL'),
      FField('formTypeM', '', 634, nTop(342.4, 23), 150, size: 23, own: true, centerValue: true, input: false, showIf: 'formTypeM'),
      FField('formTypeL', '', 634, nTop(342.4, 23), 249, size: 23, own: true, centerValue: true, input: false, showIf: 'formTypeL'),
      FField('formType', 'على النموذج رقم', 634, nTop(342.4, 23), 88, size: 23, own: true, centerValue: true, showIf: '!formTypeW', kind: FKind.choice, options: kAppealFormTypes, group: _f, empty: ' ..........'),
      FLabeled(1160, nTop(405, 30), 'السيد الأستاذ / رئيس مأمورية ضرائب :', 'office', 384, size: 30, bold: true, gap: 10, strip: 'ضرائب', src: FSrc.office, inputLabel: 'المأمورية المختصة', group: _g),
      nc(631.5, 464.9, 'تحية طيبة وبعد ،،،', 28.1),
      nt(1160, 530.9, 'أتقدم بطعني هذا برجاء إحالته إلى اللجنة الداخلية المختصة.', 24.3, b: true),
      nt(1159, 582.2, 'اسم الممول / المكلف:', 23.5),
      ni(952, 582.9, 560, 'taxpayer', 'اسم الممول / المكلف', 21, dots: false, src: FSrc.taxpayer, row: 46, group: _g),
      const FDots(950, 561, 592, step: 4.2, r: 0.78),
      nt(553, 581.8, 'رقم التسجيل الضريبي:', 25),
      const FSlots(98, 562, 233, 48, key: 'regNo', src: FSrc.regNo, sep: '/', placeholder: '........ / ........ / ........', size: 21, sepSize: 17, group: _g),
      nt(1159, 632.1, 'النشـــاط :', 23.8),
      ni(1065, 632.9, 627, 'activity', 'النشاط', 21, dots: false, src: FSrc.activity, row: 46, group: _g),
      const FDots(1063, 629, 643, step: 4.2, r: 0.78),
      nt(619, 631.8, 'الكيان القانوني :', 25),
      ni(463, 632.9, 105, 'entity', 'الكيان القانوني', 21, dots: false, src: FSrc.entity, row: 46, group: _g),
      const FDots(461, 107, 643, step: 4.2, r: 0.78),
      nt(1159, 683.8, 'العنوان :', 24.8),
      ni(1074, 684.9, 627, 'address', 'العنوان', 21, dots: false, src: FSrc.address, row: 46, group: _g),
      const FDots(1069, 629, 695, step: 4.2, r: 0.78),
      nt(619, 683.8, 'رقم الملف الضريبي :', 25),
      ni(405, 683.8, 105, 'fileNo', 'رقم الملف الضريبي', 21, dots: false, group: _g, src: FSrc.fileNo),
      const FDots(403, 107, 695, step: 4.2, r: 0.78),
      nt(1161, 735, 'رقم التليفون :', 24.1),
      ni(1027, 735.9, 627, 'phone', 'رقم التليفون', 21, dots: false, src: FSrc.phone, group: _g),
      const FDots(1025, 629, 746, step: 4.2, r: 0.78),
      nt(618, 734.8, 'البريد الإلكتروني :', 25),
      ni(437, 735.9, 106, 'email', 'البريد الإلكتروني', 21, dots: false, src: FSrc.email, group: _g),
      const FDots(435, 108, 746, step: 4.2, r: 0.78),
      nt(1161, 785.8, 'تاريخ الإخطار بنموذج ربط الضريبة :', 25),
      nd(841.4, 786.9, 654, 'noticeDate', 'تاريخ الإخطار بنموذج ربط الضريبة', 21, empty: '      /           /           ٢٠م', input: false, group: _f),
      nt(647, 785.8, 'بفروق ضريبية قدرها :', 25),
      ni(423, 786.9, 107, 'diff', 'الفروق الضريبية', 21, dots: false, kind: FKind.amount, input: false, limit: 14, group: _f),
      const FDots(421, 109, 798, step: 4.2, r: 0.78),
      nt(1159, 836.8, 'عن الفترة : من', 25),
      ni(1018.3, 837.9, 868, 'yearFrom', 'عن الفترة من سنة', 21, dots: false, kind: FKind.year, center: true, input: false, empty: '      /      /     ٢٠م', limit: 4, group: _f),
      nt(861, 836.8, 'إلى', 25),
      ni(830.2, 837.9, 688, 'yearTo', 'إلى سنة', 21, dots: false, kind: FKind.year, center: true, input: false, empty: '     /      /    ٢٠م.', limit: 4, group: _f),
      FText(662, 820.5, 'وتم استلام النموذج بتاريخ :', size: 25, showIf: 'receiptDate'),
      ni(385, 836.8, 215, 'receiptDate', 'تاريخ استلام النموذج', 21, kind: FKind.date, group: _f, dots: false, input: false),
      nt(1160, 890, 'أوجه الخلاف / أسباب الطعن:', 24.1, b: true),
      FFlow(
        908,
        x1: 1160,
        x2: 105,
        [
          const FBlock(key: 'reasons', label: 'أوجه الخلاف / أسباب الطعن', size: 23, justify: true, before: 0, group: 'متن الطعن', rows: 8, rowGap: 41.5, limit: 20000),
          const FBlock(text: 'وتفضلوا بقبول فائق الاحترام ،،،', size: 28, bold: true, align: FAlign.center, before: 8),
          const FBlock(pairs: [FPair('مقدمـــه :', '', at: 0.755)], size: 23, bold: true, before: 0),
          _sign('الاســــــــــم  :', 'signerName', name: 'اسم مقدّم الطلب', src: FSrc.signerName, before: 0),
          _sign('الصفــــــــة  :', 'signerRole', name: 'صفة مقدّم الطلب', src: FSrc.signerRole),
          _sign('الرقم القومي  :', 'nationalId', name: 'الرقم القومي لمقدّم الطلب'),
          _sign('توكيـــل رقم  :', 'poaNo', name: 'توكيل رقم'),
          _sign('التوقيـــــــع  :', ''),
          _sign('تحــــريراً في  :', 'signDate', name: 'تحريراً في', kind: FKind.date),
          const FBlock(rule: true, dash: 0.83, size: 20, before: 14),
          _note('يقدم الطعن من أصل وثلاث صور يودعها الممول / المكلف المأمورية المختصة ، وتسلم إحداها للممول / المكلف.', before: 4),
          _note('حال عدم كفاية المساحة المخصصة بالصحيفة لإثبات أوجه الخلاف / أسباب الطعن يسمح للطاعن بتقديم مذكرة بأسباب الطعن.'),
          _note('لا يعتد بالطعن الذي لا يتضمن أوجه الخلاف على وجه الدقة عند نظر الطعن أمام اللجنة الداخلية.'),
          _note('على المأمورية المختصة موافاة اللجنة الداخلية خلال ١٥ يوماً على الأكثر من تاريخ إيداع صحيفة الطعن بملف الممول / المكلف والأوراق والمستندات مشفوعة بمذكرة الرد على أسباب الطعن.'),
        ],
      ),
    ],
  ],
);
