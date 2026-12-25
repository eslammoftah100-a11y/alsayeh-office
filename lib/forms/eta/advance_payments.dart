/// نماذج الدفعات المقدمة السبعة (المواد 61 إلى 65 من قانون الضريبة على الدخل رقم 91 لسنة 2005).
/// الأصل: مسح أرسله أستاذ إسلام 2026-12-24. النص منقول حرفياً كما طُبع، مع تصحيح الأخطاء الإملائية فقط،
/// و«مصلحة الضرائب المصرية» بدل «العامة»، وبادئة السنة «٢٠» بدل «٢٠٠» (قراره 2026-12-24 15:40).
/// يُولَّد من قالب بمقاسات الأصل، والمواضع ببكسل المسح (1271 × 1800، صفحة A4 كاملة).
library;

import '../form_dsl.dart';
import 'notice_kit.dart';

const _cat = 'الدفعات المقدمة';
const _crop = [0.0, 0.0, 1271.0, 1800.0];
const _gReq = 'بيانات الطلب', _gPeriod = 'الفترة الضريبية', _gIn = 'بيانات الوارد', _gSign = 'مقدّم الطلب';

const _fileNo = FInput(key: 'fileNo', label: 'رقم الملف', group: gTaxpayerN, limit: 20, hint: 'الأجزاء بينها /، مثل 5/123/456/78/9');
const _regNo = FInput(key: 'regNo', label: 'رقم التسجيل الضريبي', kind: FKind.regNo, src: FSrc.regNo, group: gTaxpayerN);
const _regions = [('office_region', 'المنطقة الضريبية'), ('office_name', 'المأمورية المختصة'), ('office_address', 'عنوان المأمورية')];


/// كل حرف في خانته؛ والأطول من الخانات يُقسم عليها بالتساوي، فيُقرأ الرقم كاملاً بترتيبه من اليسار.
List<String> _spread(String t, int n) {
  if (t.length <= n) return [...List.filled(n - t.length, ''), ...t.split('')];
  final q = t.length ~/ n, r = t.length % n, out = <String>[];
  for (var i = 0, at = 0; i < n; i++) {
    final k = q + (i < r ? 1 : 0);
    out.add(t.substring(at, at + k));
    at += k;
  }
  return out;
}

List<String> _parts(String v) => v.split(RegExp(r'[/\\\-\s]+')).where((x) => x.isNotEmpty).toList();

/// رقم الملف على خمس خانات، ورقم التسجيل على ثلاث: الجزء الأول في أقصى اليسار كما يُكتب الرقم.
Map<String, String> _cells(FValues v) {
  final f = _parts(fv(v, 'fileNo')), r = fv(v, 'regNo').replaceAll(RegExp(r'\s'), '');
  final fc = f.length == 1
      ? _spread(f.first, 5)
      : (f.length <= 5 ? [...f, ...List.filled(5 - f.length, '')] : [...f.take(4), f.skip(4).join('/')]);
  final rc = r.length == 9 ? [r.substring(0, 3), r.substring(3, 6), r.substring(6)] : _spread(r, 3);
  return {for (var i = 0; i < 5; i++) 'fileNo_$i': fc[i], for (var i = 0; i < 3; i++) 'regNo_$i': rc[i]};
}

/// خانات نموذج 4 المشطية: كل رقم في خانته. رقم الملف من خمسة أجزاء (1، 5، 3، 2، 2 من اليسار).
const _combFile = [1, 5, 3, 2, 2];
Map<String, String> _combCells(FValues v) {
  final f = _parts(fv(v, 'fileNo')), r = fv(v, 'regNo').replaceAll(RegExp(r'\s'), '');
  final fc = f.length == 5 ? [for (final (i, n) in _combFile.indexed) ..._spread(f[i], n)] : _spread(f.join(), 13);
  final rc = _spread(r, 9), x = _spread(fv(v, 'fileNoExt'), 3);
  return {for (final (i, t) in fc.indexed) 'fileNo_$i': t, for (final (i, t) in rc.indexed) 'regNo_$i': t, for (final (i, t) in x.indexed) 'fileNoExt_$i': t};
}

/// رقم مطبوع في خانة حدودها [l] و[r] ومركزها [c].
FField _cell(double l, double r, double c, String key, double size) => FField(key, '', r - 2, nTop(c, size), r - l - 4, size: size, input: false, own: true, centerValue: true);

/// الجانب الأيسر: الشعار ورقم النموذج ثم خانات رقم الملف ورقم التسجيل. [c] مركز سطر رقم النموذج، و[l] و[r] حدود الخانات.
List<FE> _left(double cx, double l, double r, double c, String no, double top, double d) => [
  FEmblem(cx - d / 2, top, d),
  nc(cx, c, 'نموذج ( $no ) دفعات مقدمة', 21.3),
  nc((l + r) / 2, c + 49, 'رقم الملف', 19.4),
  ...nGrid(l, r, c + 82.5, c + 113.5, const [], [for (var i = 1; i < 5; i++) l + (r - l) * i / 5], frame: 2, line: 2),
  for (var i = 0; i < 5; i++) _cell(l + (r - l) * i / 5, l + (r - l) * (i + 1) / 5, c + 98, 'fileNo_$i', 19),
  nc((l + r) / 2, c + 152, 'رقم التسجيل', 19.4),
  ...nGrid(l, r, c + 182.5, c + 213, const [], [for (var i = 1; i < 3; i++) l + (r - l) * i / 3], frame: 2, line: 2),
  for (var i = 0; i < 3; i++) _cell(l + (r - l) * i / 3, l + (r - l) * (i + 1) / 3, c + 197.7, 'regNo_$i', 19),
];

/// جدول «رقم الوارد / تاريخ الوارد» أو الصادر أسفلها. [t] أعلاه.
List<FE> _ref(double l, double r, double t, String no, String date, String noName, String dateName, String group) {
  final x = l + (r - l) * 0.503, a = nt(r - 9, t + 15.5, no, 20.4, b: true), b = nt(r - 9, t + 46, date, 20.4, b: true);
  return [
    ...nGrid(l, r, t, t + 61, [t + 30.5], [x], frame: 2.2, line: 2),
    a,
    b,
    FField('refNo', noName, x - 10, nTop(t + 15.5, 18), x - l - 20, size: 18, group: group, own: true, centerValue: true),
    FDots(x - 12, l + 13, t + 23, step: 4.2, r: 0.78),
    FField('docDate', dateName, x - 10, nTop(t + 46, 18), x - l - 20, size: 18, kind: FKind.date, group: group, own: true, centerValue: true),
    FDots(x - 12, l + 13, t + 53.5, step: 4.2, r: 0.78),
  ];
}

/// التليفون: رقم الموبايل كاملاً (11 رقماً) في مكانه قبل «فاكس».
FLabeled _tel(double x, double c, String label, String key, double xl, String name, String group, {FSrc src = FSrc.none}) =>
    FLabeled(x, nTop(c, 19), label, key, xl, size: 19, vsize: 17, bold: true, inputLabel: name, group: group, src: src);

/// يمين النموذج الذي يقدمه الممول.
List<FE> _payer(double x, double xl, List<double> cs, double xFax, {String tel = 'تليفون:'}) => [
  nl(x, cs[0], 'اسم الممول :', 'taxpayer', xl, 19, b: true, src: FSrc.taxpayer, group: gTaxpayerN),
  nl(x, cs[1], 'النشاط :', 'activity', xl, 19, b: true, src: FSrc.activity, group: gTaxpayerN),
  nl(x, cs[2], 'العنوان :', 'address', xl, 19, b: true, src: FSrc.address, group: gTaxpayerN),
  _tel(x, cs[3], tel, 'phone', xFax + 5, 'التليفون', gTaxpayerN, src: FSrc.phone),
  nl(xFax, cs[3], 'فاكس :', 'fax', xl, 19, b: true, group: gTaxpayerN, name: 'الفاكس'),
  nl(x, cs[4], 'بريد إلكتروني:', 'email', xl, 19, b: true, src: FSrc.email, group: gTaxpayerN, name: 'البريد الإلكتروني'),
];

/// يمين النموذج الذي تصدره المأمورية.
List<FE> _issuer(double x, double xl, List<double> cs, double xFax, {List<String> labels = const ['منطقة ضرائب :', 'مأمورية :', 'العنوان :'], double? faxEnd}) => [
  for (final (i, k) in _regions.indexed) nl(x, cs[i], labels[i], k.$1, xl, 19, b: true, name: k.$2, group: gIssuerN),
  _tel(x, cs[3], 'تليفون:', 'office_phone', xFax + 5, 'تليفون المأمورية', gIssuerN),
  nl(xFax, cs[3], 'فاكس :', 'office_fax', faxEnd ?? xl, 19, b: true, name: 'فاكس المأمورية', group: gIssuerN),
  nl(x, cs[4], 'بريد إلكتروني:', 'office_email', xl, 19, b: true, name: 'بريد المأمورية الإلكتروني', group: gIssuerN),
];

/// «توقيع الممول أو وكيله» وتحته الاسم والتوقيع.
List<FE> _payerSign(double cx, double x, double xl, double c, double c1, double c2) => [
  nc(cx, c, 'توقيع الممول أو وكيله', 23),
  nl(x, c1, 'الاسم :', 'signerName', xl, 23, b: true, src: FSrc.signerName, name: 'اسم الممول أو وكيله', group: _gSign),
  nl(x, c2, 'التوقيع :', 'sign', xl, 23, b: true, input: false),
];

/// «رئيس المأمورية» وتحته سطور نقط للتوقيع.
List<FE> _headSign(double cx, double c, List<double> ys) => [
  nc(cx, c, 'رئيس المأمورية', 22.4),
  for (final y in ys) FDots(cx + 76, cx - 76, y, step: 4.2, r: 0.78),
];

/// سطور مرقمة على نقط.
List<FE> _lines(double xn, double x, double xl, List<double> ys, String key, String label, String Function(String) no, String group) => [
  for (final (i, y) in ys.indexed) ...[
    nt(xn, y - 8, no(nDigits(i + 1)), 22, b: true),
    onDots(x, xl, y, '$key${i + 1}', '$label ${kRowNames[i]}', 22, group: group),
    FDots(x, xl, y, step: 4.2, r: 0.78),
  ],
];

// ---------------- نموذج 1: طلب تطبيق النظام (المادتان 61 و62) ----------------

final formAdvanceRequest = FormDef(
  id: 'eta-advance-1-request',
  title: 'طلب تطبيق نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (1) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-1'],
  crop: _crop,
  extraInputs: const [_regNo, _fileNo],
  pages: [
    [
      nc(951, 93, 'وزارة المالية', 21.6),
      nc(945, 138, 'مصلحة الضرائب المصرية', 21.6),
      ..._payer(1155, 740, [176, 221, 278, 323, 374], 966, tel: 'تليفون'),
      ..._left(274, 101, 447, 124, '١', 17, 88),
      ..._ref(101, 447, 356, 'رقم الوارد :-', 'تاريخ الوارد:-', 'رقم الوارد', 'تاريخ الوارد', _gIn),
      nc(638, 525, 'طلب تطبيق نظام الدفعات المقدمة', 25),
      const FLineE(555, 563, 720, 563, width: 3.4),
      nt(1100, 629, 'السيد / رئيس مأمورية ضرائب', 24, b: true),
      ni(815.7, 629, 526, 'office', 'المأمورية', 24, src: FSrc.office, group: gTaxpayerN, dots: false),
      const FDots(814.7, 526, 636.7, step: 4.2, r: 0.78),
      nt(1007, 686, 'تحية طيبة وبعد ؛؛', 24, b: true),
      nt(1171, 739, '- تطبيقاً لأحكام المادتين (٦١) ، (٦٢) من القانون رقم (٩١) لسنة ٢٠٠٥ ولائحته التنفيذية .', 24.6, b: true),
      nt(1171, 789, '- يرجى التفضل بالموافقة على تطبيق نظام الدفعات المقدمة عن الفترة الضريبية التي تبدأ في', 23.4, b: true),
      nd(334.2, 789, 168, 'periodFrom', 'بداية الفترة الضريبية', 23.4, empty: '    /        /        ٢٠', group: _gPeriod),
      nt(1171, 825, 'وتنتهي في', 23.4, b: true),
      nd(1078.3, 825, 853.3, 'periodTo', 'نهاية الفترة الضريبية', 23.4, empty: '       /             /             ٢٠', group: _gPeriod),
      nt(847, 825, 'مع التزامي بأداء مبلغ يعادل ٦٠% تحت حساب الضريبة المستحقة عن الفترة', 23.4, b: true),
      nt(1171, 859, 'الضريبية المذكورة على ثلاث دفعات متساوية وفقاً لما يلي :-', 24, b: true),
      nt(1076, 906, '( أ )', 24, b: true),
      ...nGrid(181, 1026, 884, 953, const [], const [384], frame: 2.4, line: 2.2),
      nt(1014, 903, 'آخر ضريبة تم الإقرار بها عن الفترة الضريبية السابقة على تقديم', 24, b: true),
      nt(1014, 936, 'الطلب.', 24, b: true),
      nc(283, 903, 'المبلغ', 24),
      FField('taxLast', 'آخر ضريبة تم الإقرار بها (أ)', 376, nTop(935, 22), 187, size: 22, kind: FKind.amount, group: 'الضريبة', own: true, centerValue: true),
      nt(1124, 969, 'أو', 24, b: true),
      nt(1076, 1008, '(ب)', 24, b: true),
      ...nGrid(181, 1026, 988, 1058, const [], const [384], frame: 2.4, line: 2.2),
      nt(1014, 1006, 'الضريبة المقدرة بمعرفة الممول عن الفترة الضريبية المراد تطبيق', 24, b: true),
      nt(1014, 1039, 'نظام الدفعات المقدمة عليها *.', 22.9, b: true),
      nc(283, 1006, 'المبلغ', 24),
      FField('taxEstimated', 'الضريبة المقدرة بمعرفة الممول (ب)', 376, nTop(1039, 22), 187, size: 22, kind: FKind.amount, group: 'الضريبة', own: true, centerValue: true),
      nt(1026, 1076, 'وذلك على النحو التالي :', 24, b: true),
      nt(1136, 1109, '( ١ ) نسبة الـ ٦٠ % وقيمتها مبلغ', 24, b: true),
      ni(839.4, 1109, 690, 'sixty', 'قيمة نسبة الـ 60%', 24, kind: FKind.amount, group: 'الدفعات', limit: 12, dots: false),
      const FDots(838.4, 690, 1116.7, step: 4.2, r: 0.78),
      nt(1136, 1174, '(٢) الدفعة الأولى في موعد لا يتجاوز :', 23.6, b: true),
      ni(806.2, 1174, 607.8, 'pay1Date', 'موعد الدفعة الأولى', 23.6, kind: FKind.date, group: 'الدفعات', empty: '...... / ...... / .....٢٠'),
      nt(601.4, 1174, 'وقيمتها مبلغ', 23.6, b: true),
      ni(475.3, 1174, 352, 'pay1', 'قيمة الدفعة الأولى', 23.6, kind: FKind.amount, group: 'الدفعات', limit: 12, dots: false),
      const FDots(474.3, 352, 1181.6, step: 4.2, r: 0.78),
      nt(1136, 1244, '(٣) الدفعة الثانية في موعد لا يتجاوز :', 23.6, b: true),
      ni(796.8, 1244, 604.2, 'pay2Date', 'موعد الدفعة الثانية', 23.6, kind: FKind.date, group: 'الدفعات', empty: '...... / ...... / .....٢٠'),
      nt(597.8, 1244, 'وقيمتها مبلغ', 23.6, b: true),
      ni(471.8, 1244, 352, 'pay2', 'قيمة الدفعة الثانية', 23.6, kind: FKind.amount, group: 'الدفعات', limit: 12, dots: false),
      const FDots(470.8, 352, 1251.6, step: 4.2, r: 0.78),
      nt(1136, 1311, '(٤) الدفعة الثالثة في موعد لا يتجاوز :', 23.6, b: true),
      ni(799.5, 1311, 605.2, 'pay3Date', 'موعد الدفعة الثالثة', 23.6, kind: FKind.date, group: 'الدفعات', empty: '...... / ...... / .....٢٠'),
      nt(598.8, 1311, 'وقيمتها مبلغ', 23.6, b: true),
      ni(472.8, 1311, 352, 'pay3', 'قيمة الدفعة الثالثة', 23.6, kind: FKind.amount, group: 'الدفعات', limit: 12, dots: false),
      const FDots(471.8, 352, 1318.6, step: 4.2, r: 0.78),
      nc(641, 1372, 'وتفضلوا بقبول فائق الاحترام ؛؛', 27),
      ..._payerSign(339, 552, 128, 1433, 1466, 1501),
      const FLineE(104, 1548, 1177, 1548, width: 3.4),
      nt(1174, 1592, '*', 22, b: true),
      nt(1153, 1590, 'يتـم حسـاب نسـبة الـ ٦٠ % مـن الضـريبة التـي قدرهـا الممول فـي حالة عـدم سبق تقديمـه لإقرار ضـريبي أو تقديمه إقـراره الضريبي', 21.6, b: true),
      nt(1153, 1621, 'السابق بصافي خسارة', 21.6, b: true),
    ],
  ],
);

// ---------------- نموذج 2: إخطار بالموافقة (المادة 63) ----------------

final formAdvanceApproval = FormDef(
  id: 'eta-advance-2-approval',
  title: 'إخطار بالموافقة على تطبيق نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (2) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-2'],
  crop: _crop,
  extraInputs: const [_regNo, _fileNo],
  pages: [
    [
      nc(927, 121, 'وزارة المالية', 21.6),
      nc(926, 166, 'مصلحة الضرائب المصرية', 21.6),
      ..._issuer(1153, 721, [202, 230, 259, 303, 357], 950, labels: const ['منطقة ضرائب:', 'مأمورية:', 'العنوان:'], faxEnd: 750),
      ..._left(256, 84, 428, 113, '٢', 17, 76),
      ..._ref(86, 429, 347, 'رقم الصادر :-', 'تاريخ الصادر:-', 'رقم الصادر', 'تاريخ الصادر', gNoticeN),
      nc(620, 463, '( إخطار )', 25.5),
      nc(621, 500, 'بالموافقة على تطبيق نظام الدفعات المقدمة', 25.5),
      const FLineE(583, 538, 658, 538, width: 4),
      nl(1128, 561, 'السيد /', 'taxpayer', 617, 22, b: true, src: FSrc.taxpayer, group: gTaxpayerN, name: 'السيد (الممول)'),
      nl(609, 561, 'النشاط /', 'activity', 184, 22, b: true, src: FSrc.activity, group: gTaxpayerN),
      nl(1132, 611, 'العنوان /', 'address', 449, 22, b: true, src: FSrc.address, group: gTaxpayerN),
      nt(840, 664, 'تحية طيبة وبعد؛؛', 20.5, b: true),
      nt(1157, 712, '-', 23.4, b: true),
      nt(1125, 712, 'بناءً على الطلب المقدم منكم للمأمورية برقم :', 23.4, b: true),
      ni(697, 712, 524.3, 'requestNo', 'رقم الطلب المقدم', 23.4, group: _gReq, dots: false),
      const FDots(696, 524.3, 719.5, step: 4.2, r: 0.78),
      nt(517.9, 712, 'بتاريخ :', 23.4, b: true),
      ni(445.2, 712, 184, 'requestDate', 'تاريخ الطلب المقدم', 23.4, kind: FKind.date, group: _gReq, empty: '....... / ....... / ..............'),
      nt(1158, 746, 'بشــأن تطبيـق نظــام الدفعـات المقدمــة تطبيقـاً لأحكــام المـادة (٦٣) مــن القانـون رقــم (٩١) لسـنة ٢٠٠٥ ولائحتــه التنفيذيـة.', 23.4, b: true),
      nt(1158, 800, '- نحيطكـم علماً بـأن المأمورية قـد وافقت على الطلب المقدم منكم لتطبيق نظام الدفعات المقدمة عن الفترة الضريبية', 23.4, b: true),
      nt(1142, 834, 'من', 23.4, b: true),
      ni(1106.3, 834, 930.4, 'periodFrom', 'بداية الفترة الضريبية', 23.4, kind: FKind.date, group: _gPeriod, empty: '.... / .... / ........'),
      nt(924.1, 834, 'إلى', 23.4, b: true),
      ni(893.9, 834, 718, 'periodTo', 'نهاية الفترة الضريبية', 23.4, kind: FKind.date, group: _gPeriod, empty: '.... / .... / ........'),
      nc(609, 916, 'وتفضلوا بقبول فائق الاحترام ،،', 25),
      ..._headSign(335, 971, const [1003, 1056]),
      const FRect(245, 1133, 170, 170, width: 3, radius: 85),
      nc(330, 1183, 'ختم', 21.6),
      nc(330, 1211, 'المأمورية', 21.6),
      nt(1128, 1186, 'تحريراً في :', 21.6, b: true),
      ni(1038.2, 1186, 794, 'signDate', 'تاريخ التحرير', 21.6, kind: FKind.date, group: gNoticeN, empty: '....... / ....... / ..............'),
    ],
  ],
);

// ---------------- نموذج 3: إخطار بتعديل النظام (المادة 63) ----------------

const _changes = ['تخفيض قيمة القسط الثالث', 'عدم أداء القسط الثالث', 'تخفيض عدد الدفعات'];

final formAdvanceChange = FormDef(
  id: 'eta-advance-3-change',
  title: 'إخطار بتعديل نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (3) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-3'],
  crop: _crop,
  extraInputs: const [
    _regNo,
    _fileNo,
    FInput(key: 'change', label: 'نوع التعديل المطلوب', kind: FKind.choice, options: _changes, group: 'نوع التعديل'),
  ],
  pages: [
    [
      nc(964, 95, 'وزارة المالية', 21.6),
      nc(961, 141, 'مصلحة الضرائب المصرية', 21.6),
      ..._payer(1174, 764, [180, 225, 280, 324, 377], 966),
      ..._left(273, 99, 444, 117, '٣', 17, 82),
      ..._ref(98, 443, 347, 'رقم الوارد :-', 'تاريخ الوارد:-', 'رقم الوارد', 'تاريخ الوارد', _gIn),
      nc(637, 487, 'إخطـــار', 25.5),
      nc(634, 523, 'بتعديل نظام الدفعات المقدمة', 25),
      const FLineE(586, 566, 686, 566, width: 3.4),
      nt(1010, 602, 'السيد / رئيس مأمورية ضرائب :', 23.6, b: true),
      ni(717.1, 602, 345, 'office', 'المأمورية', 23.6, src: FSrc.office, group: gTaxpayerN, dots: false),
      const FDots(716.1, 345, 609.6, step: 4.2, r: 0.78),
      nt(709, 638, 'تحية طيبة وبعد ،،', 23.6, b: true),
      nt(1142, 677, '-', 23.6, b: true),
      nt(1108, 673, 'تطبيقاً لأحكام المادة (٦٣) من القانون (٩١) لسنة ٢٠٠٥ ولائحته التنفيذية.', 24, b: true),
      nt(1142, 713, '-', 23.6, b: true),
      nt(1108, 709, 'يرجى التفضل بالموافقة على تعديل نظام الدفعات المقدمة للفترة الضريبية', 23, b: true),
      ni(437.6, 709, 298.5, 'taxPeriod', 'الفترة الضريبية', 23, group: _gReq, dots: false),
      const FDots(436.6, 298.5, 716.4, step: 4.2, r: 0.78),
      nt(292.3, 709, 'والسابق الالتزام به بناءً', 23, b: true),
      nt(1108, 744, 'على الطلب المقدم منا برقم :', 23, b: true),
      ni(837.2, 744, 715, 'requestNo', 'رقم الطلب المقدم', 23, group: _gReq, dots: false),
      const FDots(836.2, 715, 751.4, step: 4.2, r: 0.78),
      nt(708.8, 744, 'بتاريخ :', 23, b: true),
      ni(637.3, 744, 386.5, 'requestDate', 'تاريخ الطلب المقدم', 23, kind: FKind.date, group: _gReq, empty: '....... / ....... / ..............'),
      nt(380.3, 744, 'وموافقة المأمورية الصادرة برقم', 23, b: true),
      nt(1108, 781, ':', 23, b: true),
      ni(1094.2, 781, 945.1, 'approvalNo', 'رقم موافقة المأمورية', 23, group: _gReq, dots: false),
      const FDots(1093.2, 945.1, 788.4, step: 4.2, r: 0.78),
      nt(938.9, 781, 'بتاريخ', 23, b: true),
      ni(880.4, 781, 694, 'approvalDate', 'تاريخ موافقة المأمورية', 23, kind: FKind.date, group: _gReq, empty: '.... / .... / ........'),
      nt(1142, 829, '-', 23.6, b: true),
      nt(1104, 826, 'على أن يكون التعديل على النحو التالي :-', 23.6, b: true, u: true),
      for (final (i, (x, l, r, m, t)) in const [(1093.0, 542.0, 1011.0, 677.0, 864.0), (1019.0, 540.0, 916.0, 624.0, 933.0), (945.0, 440.0, 798.0, 539.0, 1000.0)].indexed) ...[
        nt(x, t + 24, '(${nDigits(i + 1)})', 23.6, b: true),
        ...nGrid(l, r, t, t + 37, const [], [m], frame: 2.6, line: 2.2),
        nt(r - 12, t + 18, _changes[i], 23, b: true),
        FMark((l + m) / 2 - 13, t + 5.5, 26, key: 'change', option: _changes[i], square: true, width: 0),
      ],
      nt(1041, 921, 'أو', 23.6, b: true),
      nt(990, 990, 'أو', 23.6, b: true),
      nc(630, 1086, '( ضع علامة صح لتحديد نوع التعديل المطلوب )', 23.9),
      nt(1137, 1149, '-', 23.6, b: true),
      nt(1102, 1145, 'بيان التعديل وأسبابه :-', 23.6, b: true),
      const FLineE(818, 1182, 1138, 1182, width: 4),
      ..._lines(1134, 1098, 89, const [1215, 1265, 1314, 1358, 1403], 'reason', 'السطر', (n) => '$n-', 'أسباب التعديل'),
      nt(1136, 1461, 'تحريراً في :', 23, b: true),
      ni(1040.3, 1461, 799, 'signDate', 'تاريخ التحرير', 23, kind: FKind.date, group: _gSign, empty: '...... / ...... / ............'),
      ..._payerSign(327, 533, 120, 1517, 1554, 1588),
    ],
  ],
);

// ---------------- نموذج 4: طلب العدول (المادة 64) ----------------

/// خانات مشطية: [xs] حدود الخانات من اليسار، و[tall] الحدود الطويلة منها.
List<FE> _comb(List<double> xs, Set<int> tall, double t, double b, String key, int from) => [
  FRect(xs.first, t, xs.last - xs.first, b - t, width: 3.2, comb: [for (var i = 1; i < xs.length - 1; i++) (xs[i] - xs.first, tall.contains(i))]),
  for (var i = 0; i < xs.length - 1; i++) _cell(xs[i], xs[i + 1], (t + b) / 2 - 1, '${key}_${from + i}', 18),
];

final formAdvanceWithdrawal = FormDef(
  id: 'eta-advance-4-withdrawal',
  title: 'طلب العدول عن نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (4) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _combCells,
  sources: ['adv-4'],
  crop: _crop,
  extraInputs: const [
    _regNo,
    _fileNo,
    FInput(key: 'fileNoExt', label: 'رقم الملف: المربع المنفصل (3 خانات)', kind: FKind.number, group: gTaxpayerN, limit: 3),
  ],
  pages: [
    [
      const FOrnament(71, 30, 1136, 1645, lines: [(71, 30, 1207, 30, 1.8), (71, 1674, 1207, 1674, 1.8), (71, 30, 71, 1674, 1.8), (1203, 30, 1203, 1674, 1.8), (1207, 30, 1207, 1674, 1.4)]),
      nc(953, 116, 'وزارة المالية', 21.6),
      nc(953, 160, 'مصلحة الضرائب المصرية', 21.6),
      ..._payer(1167, 760, [198, 243, 298, 341, 392], 962),
      const FEmblem(238, 37, 94),
      nc(285, 150, 'نموذج ( ٤ ) دفعات مقدمة', 21.3),
      nc(342, 197, 'رقم الملف', 19.4),
      ..._comb(const [93, 122, 155, 187], const {}, 230, 267, 'fileNoExt', 0),
      ..._comb(const [206, 243, 268, 297, 326, 357, 393, 412, 437, 468, 493, 524, 552, 580], const {1, 6, 9, 11}, 230, 267, 'fileNo', 0),
      nc(341, 293, 'رقم التسجيل', 19.4),
      ..._comb(const [209, 243, 272, 303, 328, 359, 397, 415, 440, 471], const {3, 6}, 310, 345, 'regNo', 0),
      ..._ref(113, 455, 377, 'رقم الـــوارد:-', 'تاريخ الوارد:-', 'رقم الوارد', 'تاريخ الوارد', _gIn),
      nc(645, 523, 'طلب العدول عن نظام الدفعات المقدمة', 25),
      const FLineE(582, 561, 708, 561, width: 2.6),
      nt(1135, 617, 'السيد الأستاذ / رئيس مأمورية ضرائب:', 23.6, b: true),
      ni(779.6, 617, 340, 'office', 'المأمورية', 23.6, src: FSrc.office, group: gTaxpayerN, dots: false),
      const FDots(778.6, 340, 624.6, step: 4.2, r: 0.78),
      nt(933, 677, 'تحية طيبة وبعد،،', 23.6, b: true),
      nt(1179, 740, '- تطبيقاً لأحكام المادة (٦٤) من القانون رقم (٩١) لسنة ٢٠٠٥ ولائحته التنفيذية.', 24.4, b: true),
      nt(1179, 807, '- نحيـــــط ســــيادتكم علمـــــاً بأننــــي أرغـــــب فــــي العـــــدول عــــن تطبيـــــق نظــــام الدفعـــــات المقدمــــة اعتبـــــاراً مــــن الفتــــرة', 24, b: true),
      nt(1179, 842, 'الضريبية', 24, b: true),
      ni(1092.7, 842, 926.7, 'taxPeriod', 'الفترة الضريبية التي يبدأ منها العدول', 24, group: _gReq, dots: false),
      const FDots(1091.7, 926.7, 849.7, step: 4.2, r: 0.78),
      nt(920.2, 842, 'والسابق الالتزام به بناءً على موافقة المأمورية الصادرة لنا برقم :', 24, b: true),
      ni(328.2, 842, 113, 'approvalNo', 'رقم موافقة المأمورية', 24, group: _gReq, dots: false),
      const FDots(327.2, 113, 849.7, step: 4.2, r: 0.78),
      nt(1179, 877, 'بتاريخ', 24, b: true),
      ni(1117.9, 877, 855, 'approvalDate', 'تاريخ موافقة المأمورية', 24, kind: FKind.date, group: _gReq, empty: '....... / ....... / ..............'),
      nt(1179, 937, 'وذلك بناءً على المرفقات التالية المؤيدة لتوافر الشروط الخاصة بالعدول عن هذا النظام :-', 23.7, b: true, u: true),
      nt(1141, 999, '(١) تم تطبيق النظام خلال الفترة من', 23.4, b: true),
      ni(815.4, 999, 676.3, 'appliedFrom', 'طُبق النظام من', 23.4, kind: FKind.date, group: _gPeriod, dots: false),
      const FDots(814.4, 676.3, 1006.5, step: 4.2, r: 0.78),
      nt(669.9, 999, 'إلى', 23.4, b: true),
      ni(639.8, 999, 486.5, 'appliedTo', 'طُبق النظام إلى', 23.4, kind: FKind.date, group: _gPeriod, dots: false),
      const FDots(638.8, 486.5, 1006.5, step: 4.2, r: 0.78),
      nt(480.1, 999, '( على ألا تقل هذه الفترة عن سنة كاملة )', 23.4, b: true),
      nt(1141, 1031, '(٢) بيان بالدفعات السابقة ومستندات السداد.', 23, b: true),
      const FRect(106, 1106, 1079, 58, width: 1.6, doubled: true),
      const FRect(111, 1111, 1069, 48, width: 1.6, pdfOnly: true),
      nt(1106, 1134, 'مع التزامي بتقديم البطاقة الضريبية لإلغاء الموافقة السابقة على تطبيق النظام في حالة موافقتكم على هذا الطلب.', 21.9, b: true),
      nt(1179, 1214, 'تحريراً في :', 23.4, b: true),
      ni(1081.7, 1214, 810, 'signDate', 'تاريخ التحرير', 23.4, kind: FKind.date, group: _gSign, empty: '....... / ....... / ..............'),
      ..._payerSign(346, 556, 137, 1333, 1366, 1400),
      const FLineE(118, 1530, 1179, 1530, width: 3),
      nt(1171, 1572, '* في حالة عدم رد المأمورية المختصة على طلب العدول يعد ذلك قبولاً للطلب .', 20, b: true),
    ],
  ],
);

// ---------------- نموذج 5: إخطار برفض طلب العدول (المادة 64) ----------------

final formAdvanceRefusal = FormDef(
  id: 'eta-advance-5-refusal',
  title: 'إخطار برفض طلب الممول بالعدول عن نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (5) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-5'],
  crop: _crop,
  extraInputs: const [_regNo, _fileNo],
  pages: [
    [
      nc(937, 124, 'وزارة المالية', 21.6),
      nc(935, 169, 'مصلحة الضرائب المصرية', 21.6),
      ..._issuer(1160, 730, [206, 236, 264, 308, 361], 903),
      ..._left(277, 106, 450, 111, '٥', 17, 74),
      ..._ref(108, 451, 347, 'رقم صادر :-', 'تاريخ الصادر:-', 'رقم الصادر', 'تاريخ الصادر', gNoticeN),
      nc(635, 447, 'إخطار', 25.5),
      nc(636, 486, 'برفض طلب الممول بالعدول عن نظام الدفعات المقدمة', 25),
      const FLineE(579, 523, 693, 523, width: 4),
      nl(1160, 553, 'السيد /', 'taxpayer', 570, 23, b: true, src: FSrc.taxpayer, group: gTaxpayerN, name: 'السيد (الممول)'),
      nl(1160, 600, 'العنوان :', 'address', 145, 23, b: true, src: FSrc.address, group: gTaxpayerN),
      nt(909, 652, 'تحية طيبة وبعد ؛؛', 23.4, b: true),
      nt(1161, 696, '- إشــــارة إلــــى الطلــــب المقـــدم منكــــم بالعـــدول عــــن تطبيـــق نظــــام الدفعـــات المقدمــــة اعتبـــاراً مــــن الفتـــرة الضــــريبية', 23.4, b: true),
      ni(1161, 732, 981.7, 'taxPeriod', 'الفترة الضريبية', 23.4, group: _gReq, dots: false),
      const FDots(1160, 981.7, 739.5, step: 4.2, r: 0.78),
      nt(975.4, 732, 'تحت رقم :', 23.4, b: true),
      ni(870.3, 732, 750.8, 'requestNo', 'رقم الطلب المقدم', 23.4, group: _gReq, dots: false),
      const FDots(869.3, 750.8, 739.5, step: 4.2, r: 0.78),
      nt(744.5, 732, 'بتاريخ', 23.4, b: true),
      ni(685, 732, 451.4, 'requestDate', 'تاريخ الطلب المقدم', 23.4, kind: FKind.date, group: _gReq, empty: '...... / ...... / ............'),
      nt(445, 732, 'تطبيقاً لأحكام المادة (٦٤) من القانون', 23.4, b: true),
      nt(1161, 766, '(٩١) لسنة ٢٠٠٥ ولائحته التنفيذية.', 23.4, b: true),
      nt(1155, 822, 'بدراسة هذا الطلب والمستندات المرفقة به نحيطكم علماً برفض المأمورية لهذا الطلب للأسباب التالية:-', 23.4, b: true),
      ..._lines(1126, 1083, 114, const [907, 964, 1021, 1078], 'reason', 'السبب', (n) => '($n)', 'أسباب الرفض'),
      nc(622, 1147, 'وتفضلوا بقبول فائق الاحترام ؛؛', 25),
      nt(1129, 1215, 'تحريراً في :', 23, b: true),
      ni(1033.3, 1215, 753, 'signDate', 'تاريخ التحرير', 23, kind: FKind.date, group: gNoticeN, empty: '........ / ........ / ................'),
      ..._headSign(331, 1284, const [1323, 1385]),
    ],
  ],
);

// ---------------- نموذج 6: إخطار بالإعفاء (المادة 65) ----------------

/// مربع «موصى عليه مصحوباً بعلم الوصول».
List<FE> _registered(double l, double r, double t, double x) => [
  FRect(l, t, r - l, 57, width: 3),
  nt(x, t + 24.5, 'موصى عليه مصحوباً بعلم الوصول', 21.6, b: true),
];

final formAdvanceExemption = FormDef(
  id: 'eta-advance-6-exemption',
  title: 'إخطار بإعفاء الممول من تطبيق نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (6) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-6'],
  crop: _crop,
  extraInputs: const [
    _regNo,
    _fileNo,
    FInput(key: 'clause', label: 'البند المنطبق (١ خسائر، ٢ تغيير الشكل القانوني)', kind: FKind.choice, options: ['١', '٢'], group: _gReq),
  ],
  pages: [
    [
      nc(933, 136, 'وزارة المالية', 21.6),
      nc(932, 182, 'مصلحة الضرائب المصرية', 21.6),
      ..._issuer(1161, 729, [218, 248, 276, 320, 372], 924),
      ..._left(245, 71, 421, 125, '٦', 17, 88),
      ..._ref(73, 422, 359, 'رقم صادر :-', 'تاريخ صادر:-', 'رقم الصادر', 'تاريخ الصادر', gNoticeN),
      ..._registered(73, 413, 443, 399),
      nc(620, 568, 'إخطار', 25.5),
      nc(620, 606, 'بإعفاء الممول من تطبيق نظام الدفعات المقدمة', 25),
      const FLineE(596, 645, 644, 645, width: 3.6),
      nl(1162, 672, 'السيد /', 'taxpayer', 573, 23, b: true, src: FSrc.taxpayer, group: gTaxpayerN, name: 'السيد (الممول)'),
      nl(565, 672, 'النشاط :', 'activity', 160, 23, b: true, src: FSrc.activity, group: gTaxpayerN),
      nl(1162, 719, 'العنوان:', 'address', 153, 23, b: true, src: FSrc.address, group: gTaxpayerN),
      nt(911, 773, 'تحية طيبة وبعد ؛؛', 23.4, b: true),
      nt(1163, 838, '- تطبيقـــاً لأحكــام المـــادة (٦٥) مــن القانـــون رقــم (٩١) لســـنة ٢٠٠٥ ولائحتــه التنفيذيـــة والتــي تقضـــي بالإعفــاء مـــن تطبيــق', 23.4, b: true),
      nt(1163, 874, 'النظام في أي من الحالتين الآتيتين:-', 23.8, b: true),
      nt(1121, 917, '١- تكبد الممول خسائر لمدة فترتين ضريبيتين متتاليتين.', 23.8, b: true),
      nt(1121, 956, '٢- حالة تغيير الشكل القانوني للمنشأة أو الشركة.', 23.8, b: true),
      nt(1123, 1023, 'نحيطكــــم علمـــاً بإعفائكــــم مـــن تطبيــــق نظـــام الدفعــــات المقدمـــة والســــابق صـــدور موافقــــة المأموريـــة عليــــه تحـــت', 23.4, b: true),
      nt(1164, 1058, 'رقم :', 23, b: true),
      ni(1110.4, 1058, 978.1, 'approvalNo', 'رقم موافقة المأمورية', 23, group: _gReq, dots: false),
      const FDots(1109.4, 978.1, 1065.4, step: 4.2, r: 0.78),
      nt(971.9, 1058, 'بتاريخ :', 23, b: true),
      ni(900.4, 1058, 649.7, 'approvalDate', 'تاريخ موافقة المأمورية', 23, kind: FKind.date, group: _gReq, empty: '....... / ....... / ..............'),
      nt(643.5, 1058, 'والعودة إلى خضوعكم لنظام الخصم تحت حساب الضريبة حيث', 23, b: true),
      nt(1164, 1092, 'ينطبق عليكم ما ورد بالبند رقم (', 23.4, b: true),
      ni(868.4, 1092, 834.4, 'clause', 'رقم البند', 23.4, kind: FKind.choice, input: false, center: true, empty: ''),
      nt(828.1, 1092, ') .', 23.4, b: true),
      nt(1129, 1125, 'مع ضرورة تقديم البطاقة الضريبية للمأمورية خلال مدة أقصاها خمسة عشر يوماً من تاريخ استلامكم هذا الإخطار', 24.1, b: true),
      nt(1164, 1159, 'لإلغاء موافقة المأمورية على تطبيق نظام الدفعات المقدمة.', 23.2, b: true),
      nc(625, 1262, 'وتفضلوا بقبول فائق الاحترام ؛؛', 25),
      nt(1132, 1327, 'تحريراً في :', 23, b: true),
      ni(1036.3, 1327, 792, 'signDate', 'تاريخ التحرير', 23, kind: FKind.date, group: gNoticeN, empty: '....... / ....... / ..............'),
      ..._headSign(343, 1427, const [1466, 1528]),
    ],
  ],
);

// ---------------- نموذج 7: إخطار بالإلغاء (المادة 65) ----------------

final formAdvanceCancel = FormDef(
  id: 'eta-advance-7-cancel',
  title: 'إخطار بإلغاء تطبيق نظام الدفعات المقدمة',
  formNo: 'نموذج رقم (7) دفعات مقدمة',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  derive: _cells,
  sources: ['adv-7'],
  crop: _crop,
  extraInputs: const [_regNo, _fileNo],
  pages: [
    [
      nc(930, 152, 'وزارة المالية', 21.6),
      nc(929, 199, 'مصلحة الضرائب المصرية', 21.6),
      ..._issuer(1159, 725, [235, 265, 293, 337, 389], 908),
      ..._left(239, 66, 415, 142, '٧', 17, 106),
      ..._ref(67, 417, 376, 'رقم صادر :-', 'تاريخ صادر:-', 'رقم الصادر', 'تاريخ الصادر', gNoticeN),
      ..._registered(67, 408, 460, 393),
      nc(616, 585, 'إخطار', 25.5),
      nc(616, 625, 'بإلغاء تطبيق نظام الدفعات المقدمة', 25),
      const FLineE(592, 662, 641, 662, width: 3.6),
      nl(1160, 720, 'السيد /', 'taxpayer', 570, 23, b: true, src: FSrc.taxpayer, group: gTaxpayerN, name: 'السيد (الممول)'),
      nl(1160, 767, 'العنوان:', 'address', 151, 23, b: true, src: FSrc.address, group: gTaxpayerN),
      nt(911, 820, 'تحية طيبة وبعد ؛؛', 23.4, b: true),
      nt(1161, 887, '- تطبيقاً لأحكام المادة (٦٥) من القانون رقم (٩١) لسنة ٢٠٠٥ ولائحته التنفيذية .', 23.8, b: true),
      nt(1162, 954, '- نحيطكم علماً بإلغاء تطبيق نظام الدفعات المقدمة والسابق صدور موافقة المأمورية عليه تحت رقم :', 23.2, b: true),
      ni(241, 954, 118, 'approvalNo', 'رقم موافقة المأمورية', 23.2, group: _gReq, dots: false),
      const FDots(240, 118, 961.4, step: 4.2, r: 0.78),
      nt(1162, 988, 'بتاريخ :', 23.2, b: true),
      ni(1089.8, 988, 824, 'approvalDate', 'تاريخ موافقة المأمورية', 23.2, kind: FKind.date, group: _gReq, empty: '....... / ....... / ..............'),
      nt(817.8, 988, 'وذلك اعتباراً من الفترة الضريبية التي تبدأ في', 23.2, b: true),
      nd(424.8, 988, 231, 'periodFrom', 'بداية الفترة الضريبية التي يسري منها الإلغاء', 23.2, empty: '     /          /          ٢٠', group: _gPeriod),
      nt(1162, 1054, '- وذلــك لوجـود فــروق جوهريــة بيــن الأربــاح الخاضــعة للضــريبة مــن واقــع الإقــرار الضـريبي عــن الفتـرة الضــريبية وبيـن', 23.4, b: true),
      nt(1162, 1088, 'الأرباح المقدرة بمعرفتكم عن الفترة ذاتها والتي تجاوزت نسبتها ٢٠% من الأرباح المقدرة.', 24, b: true),
      nt(1118, 1156, 'مـع ضرورة تقديـم البطاقة الضـريبية للمأمورية خـلال مدة أقصـاها خمسة عشـر يوماً مـن تاريخ اسـتلامكم هذا', 23.4, b: true),
      nt(1163, 1188, 'الإخطار لإلغاء موافقة المأمورية على تطبيق نظام الدفعات المقدمة.', 23.7, b: true),
      nc(622, 1258, 'وتفضلوا بقبول فائق الاحترام ؛؛', 25),
      nt(1130, 1330, 'تحريراً في :', 23, b: true),
      ni(1034.3, 1330, 790, 'signDate', 'تاريخ التحرير', 23, kind: FKind.date, group: gNoticeN, empty: '....... / ....... / ..............'),
      ..._headSign(340, 1429, const [1471]),
    ],
  ],
);

final advancePayments = [formAdvanceRequest, formAdvanceApproval, formAdvanceChange, formAdvanceWithdrawal, formAdvanceRefusal, formAdvanceExemption, formAdvanceCancel];
