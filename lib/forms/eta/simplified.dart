/// نموذجا القانون 6 لسنة 2025 (قرار وزير المالية 420 لسنة 2025):
/// 10/1 طلبات (المحاسبة بالنظام المبسط) و11/1 طلبات (العودة للنظام الأصلي).
/// المواضع بإحداثيات صورة الأصل مكبَّرة 3 مرات.
library;

import '../form_dsl.dart';
import 'common.dart';

const kLaw6RequestId = 'eta-10-1-simplified-request';
const kLaw6WithdrawalId = 'eta-11-1-simplified-withdrawal';
const kLaw6NoInvoiceId = 'law6-no-invoice-declaration';
const _cat = 'القانون 6 لسنة 2025';
const _g = 'بيانات الممول';
const _r = 'الطلب';
const _s = 'الإقرار';

/// معيار تحديد حجم الأعمال (المادة 2)، بترتيب النموذج.
const kLaw6Basis = ['آخر ربط ضريبي نهائي', 'آخر إقرار ولم يحاسب', 'إقرار المسجل بعد العمل بالقانون', 'منظومة الفاتورة أو الإيصال'];

const _withdrawReasons = ['تجاوز حجم الأعمال', 'رغبة الممول'];

List<String> _spread(String v, int n) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v;
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  t = t.replaceAll(RegExp(r'[^0-9]'), '');
  return [for (var i = 0; i < n; i++) i < t.length ? t[i] : ''];
}

/// خانات الأرقام: كل رقم في مربعه، وأول رقم في أقصى اليسار. التاريخ من اليسار: سنة ثم شهر ثم يوم،
/// فيقرأ من اليمين «يوم / شهر / سنة» كعناوين الأصل.
Map<String, String> _cells(FValues v) {
  final n = _spread(fv(v, 'nationalId'), 14), r = _spread(fv(v, 'regNo'), 9);
  final d = fv(v, 'signDate').split('/');
  final date = d.length == 3 ? '${d[2].trim().padLeft(4, '0')}${d[1].trim().padLeft(2, '0')}${d[0].trim().padLeft(2, '0')}' : '';
  final x = _spread(date, 8);
  return {
    for (final (i, t) in n.indexed) 'nid_$i': t,
    for (final (i, t) in r.indexed) 'reg_$i': t,
    for (final (i, t) in x.indexed) 'day_$i': t,
  };
}

/// صف مربعات متساوية من [l] إلى [r]، لكل مربع رقم.
List<FE> _comb(double l, double r, double t, double b, int n, String key) {
  final w = (r - l) / n;
  return [
    FRect(l, t, r - l, b - t, width: 1.6),
    for (var i = 1; i < n; i++) FLineE(l + w * i, t, l + w * i, b, width: 1.2, cell: true),
    for (var i = 0; i < n; i++)
      FField('${key}_$i', '', l + w * (i + 1) - 1, (t + b) / 2 - 0.78 * 22, w - 2, size: 22, input: false, own: true, centerValue: true),
  ];
}

List<FE> _box(double l, double r, double t, double b, String key, String label, {FKind kind = FKind.text, FSrc src = FSrc.none, String group = _g, double size = 22, bool center = false}) => [
  FRect(l, t, r - l, b - t, width: 1.6),
  if (key.isNotEmpty)
    FField(key, label, r - 10, (t + b) / 2 - 0.78 * size, r - l - 20, size: size, kind: kind, src: src, group: group, align: center ? FAlign.center : FAlign.right),
];

FText _t(double x, double c, String text, {double size = 23, bool bold = true, FAlign align = FAlign.right, bool underline = false}) =>
    tc(x, c, text, size: size, bold: bold, align: align, underline: underline);

List<FE> _head(String no) => [
  _t(1215, 130, 'وزارة المالية', size: 24, align: FAlign.center),
  _t(1215, 174, 'مصلحة الضرائب المصرية', size: 24, align: FAlign.center, underline: true),
  const FEmblem(230, 100, 80),
  _t(270, 196, 'نموذج رقم ($no) طلبات', size: 21, align: FAlign.center),
];

List<FE> _footer(double c) => [
  _t(1365, c, 'الموقع الالكتروني للمصلحة : www.eta.gov.eg', size: 22),
  _t(560, c, 'البريد الإلكتروني : info@eta.gov.eg', size: 22),
];

const _declaration1 = 'أقر أنا الموقع أدناه بأن البيانات الواردة بالطلب صادقة وأمينة طبقاً لحجم الأعمال خلال العام كما أقر بعلمي التام بالجزاءات';
const _declaration2 = 'والعقوبات الواردة بالقانون في حالة مخالفة بيانات الطلب المقدم للحقيقة.';

List<FE> _dateRow(double right, double l, double r, double c) => [
  _t(right, c, 'تحريراً في'),
  ..._comb(l, r, c - 19, c + 19, 8, 'day'),
  _t(r - 48, c - 34, 'يوم', size: 19, align: FAlign.center),
  _t(r - (r - l) * 3 / 8, c - 34, 'شهر', size: 19, align: FAlign.center),
  _t(l + (r - l) / 4, c - 34, 'سنة', size: 19, align: FAlign.center),
];

const _inputsCommon = [
  FInput(key: 'nationalId', label: 'الرقم القومي', kind: FKind.number, group: _g, limit: 14),
];

final formSimplifiedRequest = FormDef(
  id: kLaw6RequestId,
  title: 'طلب المحاسبة بالنظام المبسط (قانون 6 لسنة 2025)',
  formNo: 'نموذج رقم (10/1) طلبات',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['form10-1'],
  crop: [40, 60, 1556, 2070],
  extraInputs: const [
    ..._inputsCommon,
    FInput(key: 'basis', label: 'معيار تحديد حجم الأعمال', kind: FKind.choice, options: kLaw6Basis, group: _r),
    FInput(key: 'agree', label: 'الموافقة على شروط النظام', kind: FKind.choice, options: ['أوافق'], group: _r),
  ],
  amountWords: const [FWordsOf('turnoverWords', 'turnover', bare: true)],
  pages: [
    [
      const FRect(64, 80, 1442, 1975, width: 1.6),
      ..._head('10/1'),
      const FRect(150, 222, 1282, 155, width: 2.4, radius: 30),
      _t(791, 262, 'طلب المحاسبة الضريبية وفقاً لنظام المحاسبة المبسط', size: 32, align: FAlign.center),
      _t(791, 312, 'طبقاً للمادة رقم ( 1 ) من القانون رقم ( 6 ) لسنة 2025', size: 32, align: FAlign.center),
      // بيانات الممول
      const FRect(142, 385, 1300, 455, width: 2.4, radius: 60),
      _t(1368, 423, 'إسم الممول :'),
      ..._box(183, 1147, 403, 445, 'taxpayer', 'اسم الممول', src: FSrc.taxpayer),
      _t(1368, 484, 'الرقم القومي :'),
      ..._comb(483, 1147, 466, 502, 14, 'nid'),
      _t(1368, 539, 'نشاط الممول :'),
      ..._box(183, 1147, 520, 558, 'activity', 'نشاط الممول', src: FSrc.activity),
      _t(1368, 593, 'رقم التسجيل الضريبي:'),
      const FAsk(FInput(key: 'regNo', label: 'رقم التسجيل الضريبي', kind: FKind.regNo, src: FSrc.regNo, group: _g)),
      ..._comb(720, 1147, 575, 611, 9, 'reg'),
      _t(1368, 646, 'عنوان النشاط الرئيسي:'),
      _t(1076, 646, 'رقم المبنى', size: 21, align: FAlign.center),
      _t(840, 646, 'اسم الشارع / القريه', size: 21, align: FAlign.center),
      _t(604, 646, 'الحي', size: 21, align: FAlign.center),
      _t(437, 646, 'القسم / المركز', size: 21, align: FAlign.center),
      _t(262, 646, 'المحافظه', size: 21, align: FAlign.center),
      ..._box(1005, 1147, 664, 697, 'building', 'رقم المبنى', size: 19, center: true),
      ..._box(675, 1005, 664, 697, 'street', 'اسم الشارع / القرية', src: FSrc.address, size: 19),
      ..._box(533, 675, 664, 697, 'district', 'الحي', size: 19, center: true),
      ..._box(342, 533, 664, 697, 'markaz', 'القسم / المركز', size: 19, center: true),
      ..._box(183, 342, 664, 697, 'governorate', 'المحافظة', size: 19, center: true),
      _t(1368, 733, 'رقم التليفون (الأرضي):'),
      ..._box(767, 1147, 715, 752, 'landline', 'رقم التليفون (الأرضي)'),
      _t(735, 733, 'رقم الهاتف المحمول :'),
      ..._box(183, 515, 715, 752, 'phone', 'رقم الهاتف المحمول', src: FSrc.phone),
      _t(1325, 776, 'إسم المأمورية', align: FAlign.right),
      _t(1340, 808, 'التابع لها الممول:'),
      ..._box(183, 1147, 771, 809, 'office', 'المأمورية', src: FSrc.office),
      // حجم الأعمال
      const FRect(125, 850, 1333, 718, width: 2.4, radius: 60),
      _t(1328, 878, 'السيد الأستاذ / رئيس مأمورية ضرائب :'),
      const FRect(222, 860, 703, 37, width: 1.6),
      FField('office', 'المأمورية', 915, 878 - 0.78 * 22, 683, size: 22, src: FSrc.office, group: _g, input: false),
      _t(1368, 946, 'برجاء العلم بأن حجم الأعمال يبلغ'),
      ..._box(383, 818, 926, 967, 'turnover', 'حجم الأعمال (بالجنيه)', kind: FKind.amount, group: _r, center: true),
      _t(370, 946, 'جنيهاً مصرياً'),
      _t(1330, 1022, 'فقط و قدره مبلغ'),
      const FRect(383, 1000, 784, 46, width: 1.6),
      const FField('turnoverWords', 'المبلغ بالحروف', 1157, 1005, 764, size: 21, input: false),
      _t(370, 1022, 'جنيهاً مصرياً'),
      _t(1368, 1070, 'و ذلك وفقاً لأي من المعايير الآتية :-'),
      _t(590, 1070, 'برجاء وضع علامه (✓) أمام الاختيار', size: 21),
      _t(1345, 1108, '1- بيانات آخر ربط ضريبي نهائي للمشروع المسجل لدى المصلحة في تاريخ العمل بهذا القانون .', size: 22),
      _t(1345, 1146, '2- بيانات آخر إقرار ضريبي يقدمه المشروع المسجل لدى المصلحة ولم يحاسب ضريبياً حتى تاريخ', size: 22),
      _t(1315, 1176, 'العمل بهذا القانون.', size: 22),
      _t(1345, 1208, '3- بيانات الإقرار الذي يقدمه المشروع الذي يسجل ضريبياً بعد تاريخ العمل بهذا القانون .', size: 22),
      _t(1345, 1244, '4- البيانات المتاحة من خلال منظومة الفاتورة الإلكترونية أو الإيصال الإلكتروني', size: 22),
      for (final (i, c) in const [1108.0, 1150.0, 1208.0, 1244.0].indexed)
        FMark(264, c - 14, 34, h: 28, key: 'basis', option: kLaw6Basis[i], square: true, width: 1.6),
      _t(1368, 1280, 'عند الاستفادة من هذا النظام سيتم :-', size: 22),
      _t(1270, 1310, '-   تقديم إقرار سنوي مبسط لضريبة الدخل', size: 21),
      _t(1270, 1337, '-   تقديم إقرار قيمة مضافة كل ثلاثة أشهر في حالة الخضوع لضريبة القيمة المضافة اعتباراً من الفترة', size: 21),
      _t(1235, 1364, 'التالية للانضمام', size: 21),
      _t(1270, 1391, '-   عدم الخضوع لنظام الخصم والدفعات المقدمة تحت حساب الضريبة', size: 21),
      _t(1270, 1418, '-   تقديم إقرار التسوية الضريبية السنوية لضريبة المرتبات اذا كان مطالب بضريبة المرتبات', size: 21),
      _t(1368, 1445, 'يشترط للاستفادة من الحوافز والتيسيرات الضريبية المنصوص عليها في هذا القانون ما يأتي:', size: 21),
      _t(1340, 1472, '-   الالتزام بتقديم الإقرارات الضريبية المنصوص عليها بالمادة (12) من هذا القانون في المواعيد القانونية', size: 21),
      _t(1340, 1499, '-   الانضمام إلى المنظومات الإلكترونية للمصلحة بما في ذلك الفاتورة الإلكترونية أو الإيصال الإلكتروني', size: 21),
      _t(1305, 1526, 'طبقاً لمراحل الإلزام التي يصدر بها قرار من رئيس المصلحة ، وإصدار الفواتير أو الإيصالات المقررة', size: 21),
      const FMark(214, 1530, 34, h: 28, key: 'agree', option: 'أوافق', square: true, width: 1.6),
      _t(325, 1544, 'أوافق'),
      // الإقرار
      const FRect(117, 1578, 1343, 377, width: 2.4, radius: 60),
      _t(1370, 1606, 'إقرار', size: 30, underline: true),
      const FRect(183, 1590, 1060, 80, width: 1.6),
      _t(1230, 1610, _declaration1, size: 21),
      _t(1230, 1646, _declaration2, size: 21),
      _t(1245, 1727, 'إسم الممول / الوكيل'),
      ..._box(720, 1053, 1708, 1747, 'signerName', 'اسم الممول / الوكيل', src: FSrc.signerName, group: _s),
      _t(662, 1727, 'إسم الممثل القانوني'),
      ..._box(183, 462, 1708, 1747, 'legalRep', 'اسم الممثل القانوني', group: _s),
      _t(1262, 1800, 'توقيع الممول / الوكيل'),
      ..._box(720, 1053, 1782, 1821, '', ''),
      _t(677, 1800, 'توقيع الممثل القانوني'),
      ..._box(183, 462, 1782, 1821, '', ''),
      const FAsk(FInput(key: 'signDate', label: 'تاريخ التحرير', kind: FKind.date, group: _s)),
      ..._dateRow(1155, 673, 1053, 1882),
      ..._footer(2012),
    ],
  ],
);

final formSimplifiedWithdrawal = FormDef(
  id: kLaw6WithdrawalId,
  title: 'طلب العودة للنظام الأصلي بدلاً من قانون 6 لسنة 2025',
  formNo: 'نموذج رقم (11/1) طلبات',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['form11-1'],
  crop: [40, 60, 1540, 1895],
  extraInputs: const [
    ..._inputsCommon,
    FInput(key: 'reason', label: 'سبب العودة للنظام الأصلي', kind: FKind.choice, options: _withdrawReasons, group: _r),
    FInput(key: 'agree', label: 'الموافقة', kind: FKind.choice, options: ['أوافق'], group: _r),
  ],
  pages: [
    [
      const FRect(78, 80, 1406, 1800, width: 1.6),
      ..._head('11/1'),
      const FRect(162, 210, 1254, 168, width: 2.4, radius: 30),
      _t(790, 246, 'طلب المحاسبة الضريبية', size: 28, align: FAlign.center),
      _t(790, 295, 'وفقاً للنظام الأصلي طبقاً لأحكام مواد قانون الضريبة على الدخل رقم 91 لسنة 2005', size: 28, align: FAlign.center),
      _t(790, 345, 'و تعديلاته بدلاً من المحاسبة وفقاً للقانون رقم (6) لسنة 2025', size: 28, align: FAlign.center),
      const FRect(130, 388, 1308, 478, width: 2.4, radius: 60),
      _t(1400, 412, 'إسم الممول :'),
      ..._box(175, 1110, 393, 432, 'taxpayer', 'اسم الممول', src: FSrc.taxpayer),
      _t(1400, 478, 'الرقم القومي :'),
      ..._comb(453, 1098, 460, 496, 14, 'nid'),
      _t(1400, 540, 'نشاط الممول :'),
      ..._box(175, 1110, 521, 558, 'activity', 'نشاط الممول', src: FSrc.activity),
      _t(1400, 603, 'رقم التسجيل الضريبي:'),
      const FAsk(FInput(key: 'regNo', label: 'رقم التسجيل الضريبي', kind: FKind.regNo, src: FSrc.regNo, group: _g)),
      ..._comb(681, 1098, 585, 621, 9, 'reg'),
      _t(1400, 663, 'عنوان النشاط الرئيسي:'),
      _t(1028, 663, 'رقم المبنى', size: 21, align: FAlign.center),
      _t(783, 663, 'اسم الشارع / القريه', size: 21, align: FAlign.center),
      _t(553, 663, 'الحي', size: 21, align: FAlign.center),
      _t(393, 663, 'القسم / المركز', size: 21, align: FAlign.center),
      _t(237, 663, 'المحافظه', size: 21, align: FAlign.center),
      ..._box(945, 1110, 681, 713, 'building', 'رقم المبنى', size: 19, center: true),
      ..._box(622, 945, 681, 713, 'street', 'اسم الشارع / القرية', src: FSrc.address, size: 19),
      ..._box(485, 622, 681, 713, 'district', 'الحي', size: 19, center: true),
      ..._box(300, 485, 681, 713, 'markaz', 'القسم / المركز', size: 19, center: true),
      ..._box(175, 300, 681, 713, 'governorate', 'المحافظة', size: 19, center: true),
      _t(1400, 758, 'رقم التليفون (الأرضي):'),
      ..._box(713, 1110, 740, 776, 'landline', 'رقم التليفون (الأرضي)'),
      _t(682, 758, 'رقم الهاتف المحمول :'),
      ..._box(175, 462, 740, 776, 'phone', 'رقم الهاتف المحمول', src: FSrc.phone),
      _t(1400, 822, 'إسم المأموريه التابع لها الممول:'),
      ..._box(175, 1045, 803, 841, 'office', 'المأمورية', src: FSrc.office),
      // الطلب
      const FRect(130, 878, 1308, 562, width: 2.4, radius: 60),
      _t(1290, 913, 'السيد الأستاذ / رئيس مأمورية ضرائب :'),
      const FRect(176, 894, 690, 38, width: 1.6),
      const FField('office', 'المأمورية', 856, 913 - 0.78 * 22, 670, size: 22, src: FSrc.office, group: _g, input: false),
      _t(1405, 948, 'يرجى التكرم بالموافقة على محاسبتي ضريبياً وفقاً للنظام الأصلي طبقاً لأحكام مواد قانون الضريبة على الدخل رقم 91 لسنة 2005 والقوانين الضريبية الأخرى', size: 19),
      _t(1405, 983, 'بدلاً من المحاسبة وفقاً للقانون رقم ( 6 ) لسنة 2025 حيث أن:-', size: 21),
      const FMark(1242, 1022, 34, h: 28, key: 'reason', option: 'تجاوز حجم الأعمال', square: true, width: 1.6),
      _t(1208, 1037, 'تجاوز حجم الأعمال السنوي للمشروع 20 مليون جنيه بنسبة أكبر من 20% أو تكرار تحققها خلال خمس سنوات', size: 21),
      const FMark(1242, 1104, 34, h: 28, key: 'reason', option: 'رغبة الممول', square: true, width: 1.6),
      _t(1208, 1119, 'بناءً على رغبة الممول للمحاسبة وفقاً للنظام الأصلي .', size: 21),
      _t(1405, 1173, 'لا يجوز العودة الى النظام الأصلي بناءً على رغبة الممول قبل مضي خمس سنوات تبدأ من اليوم التالي لتقديم طلب الاستفادة.', size: 21),
      _t(1405, 1208, 'وفي حالة فقد حق الاستفادة من الحوافز والتيسيرات الضريبية المنصوص عليها في هذا القانون يتم التحول للنظام الأصلي جبراً في الأحوال', size: 21),
      _t(1405, 1235, 'الآتية:-', size: 21),
      _t(1360, 1265, '-   تجاوز حجم الأعمال 20% من 20 مليون جنية.', size: 20),
      _t(1360, 1290, '-   تجاوز حجم الأعمال 20 مليون جنيه للمرتين خلال خمس سنوات.', size: 20),
      _t(1360, 1315, '-   عدم الالتزام بتقديم الإقرارات الضريبية المنصوص عليها بالمادة (12) من هذا القانون في المواعيد القانونية.', size: 20),
      _t(1360, 1340, '-   عدم الالتزام بالانضمام للمنظومات الإلكترونية للمصلحة بما في ذلك الفاتورة الإلكترونية أو الإيصال الإلكتروني طبقاً لمراحل الإلزام التي يصدر بها', size: 20),
      _t(1325, 1365, 'قرار من رئيس المصلحة ، وإصدار الفواتير أو الإيصالات المقررة .', size: 20),
      _t(1360, 1391, '-   أنشطة الاستشارات المهنية التي يتحقق (90%) على الأقل من حجم أعمالها السنوي من تقديم استشارات مهنية لشخص أو شخصين.', size: 20),
      const FMark(253, 1404, 34, h: 26, key: 'agree', option: 'أوافق', square: true, width: 1.6),
      _t(375, 1418, 'أوافق'),
      // الإقرار
      const FRect(137, 1453, 1302, 335, width: 2.4, radius: 60),
      _t(1400, 1500, 'إقرار', size: 30, underline: true),
      const FRect(178, 1478, 1044, 84, width: 1.6),
      _t(1210, 1502, _declaration1, size: 21),
      _t(1210, 1538, _declaration2, size: 21),
      _t(1195, 1578, 'إسم الممول / الوكيل'),
      _t(1192, 1611, 'إسم الممثل القانوني :'),
      ..._box(453, 975, 1593, 1630, 'signerName', 'اسم الممول / الوكيل أو الممثل القانوني', src: FSrc.signerName, group: _s),
      _t(1137, 1675, 'التوقـــــــيع :'),
      ..._box(453, 975, 1657, 1694, '', ''),
      const FAsk(FInput(key: 'signDate', label: 'تاريخ التحرير', kind: FKind.date, group: _s)),
      ..._dateRow(1105, 637, 1007, 1742),
      ..._footer(1835),
    ],
  ],
);

List<FE> _line(double y, String label, String key, {FKind kind = FKind.text, FSrc src = FSrc.none, String input = '', bool ask = true}) => [
  FLabeled(640, y, label, key, 120, size: 23, bold: true, kind: kind, src: src, inputLabel: input.isEmpty ? null : input, group: _g, input: ask),
];

/// إقرار بعدم وجود تعاملات تستوجب فاتورة إلكترونية (يُرفع على سيرفر 117 قبل شهادة الخضوع). بلا ترويسة كأصله.
final formNoInvoice = FormDef(
  id: kLaw6NoInvoiceId,
  title: 'إقرار بعدم وجود تعاملات تستوجب فاتورة إلكترونية',
  formNo: 'إقرار',
  category: _cat,
  crop: [0, 0, 1000, 1414],
  pages: [
    [
      _t(500, 140, 'إقــــــــرار', size: 46, align: FAlign.center, underline: true),
      const FLabeled(900, 262, 'اقر أنا /', 'taxpayer', 250, size: 25, bold: true, src: FSrc.taxpayer, inputLabel: 'اسم الممول', group: _g),
      const FLabeled(900, 322, 'رقم التسجيل /', 'regNo', 450, size: 25, bold: true, kind: FKind.regNo, src: FSrc.regNo, inputLabel: 'رقم التسجيل الضريبي', group: _g),
      _t(900, 400, 'بأنه لا توجد أي تعاملات لي يترتب عليها إصدار فاتورة إلكترونية منذ', size: 25),
      _t(900, 456, 'تسجيلي علي المنظومة وذلك اعتباراً من', size: 25),
      const FField('fromDate', 'اعتباراً من تاريخ', 462, 456 - 0.78 * 25, 190, size: 25, kind: FKind.date, group: _r, empty: '....../....../.......', align: FAlign.center),
      _t(262, 456, 'حتي تاريخه', size: 25),
      _t(900, 512, 'وفي حاله ثبت للمصلحة ما يخالف ذلك يكون لها الحق في اتخاذ اللازم ضدي', size: 25),
      _t(900, 568, 'قانونياً .', size: 25),
      _t(500, 660, 'وهذا إقرار مني بذلك ....', size: 25, align: FAlign.center),
      _t(360, 740, 'المقر بما فيه', size: 25, underline: true),
      ..._line(800, 'الاسم /', 'taxpayer', src: FSrc.taxpayer, ask: false),
      ..._line(860, 'رقم التسجيل /', 'regNo', kind: FKind.regNo, src: FSrc.regNo, ask: false),
      ..._line(920, 'طبيعة النشاط /', 'activity', src: FSrc.activity, input: 'طبيعة النشاط'),
      ..._line(980, 'عنوان النشاط /', 'address', src: FSrc.address, input: 'عنوان النشاط'),
      ..._line(1040, 'رقم الموبايل /', 'phone', src: FSrc.phone, input: 'رقم الموبايل'),
      ..._line(1100, 'البريد الالكتروني /', 'email', src: FSrc.email, input: 'البريد الإلكتروني'),
    ],
  ],
);
