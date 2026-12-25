/// أدوات مشتركة لإخطارات ومحاضر المأمورية (الموسوعة): الترويسة وبيانات الجهة ومربع الرقم المرجعي والتوقيعات والجداول.
/// المواضع ببكسل صورة الأصل؛ [c] مركز السطر، و[x] الحافة اليمنى، و[xl] اليسرى.
library;

import '../form_dsl.dart';

const gTaxpayerN = 'بيانات الممول';
const gNoticeN = 'بيانات الإخطار';
const gIssuerN = 'بيانات الجهة';

/// أعلى النص حين يكون مركز حروفه [c] (مقيس على صور الأصل).
double nTop(double c, double size) => c - 0.65 * size;

/// نص يبدأ من [x] على سطر مركزه [c].
FText nt(double x, double c, String t, double size, {bool b = false, bool u = false}) => FText(x, nTop(c, size), t, size: size, bold: b, underline: u);

/// نص يتوسط [cx].
FText nc(double cx, double c, String t, double size, {bool b = true, bool u = false}) => FText(cx, nTop(c, size), t, size: size, bold: b, underline: u, align: FAlign.center);

/// نص حافته اليسرى [x].
FText nr(double x, double c, String t, double size, {bool b = false, bool u = false}) => FText(x, nTop(c, size), t, size: size, bold: b, underline: u, align: FAlign.left);

/// «عنوان: ......» حتى [xl].
FLabeled nl(double x, double c, String label, String key, double xl, double size, {bool b = false, FKind kind = FKind.text, FSrc src = FSrc.none, String? name, String group = '', bool input = true, String hint = '', bool dots = true}) =>
    FLabeled(x, nTop(c, size), label, key, xl, dots: dots, size: size, bold: b, kind: kind, src: src, inputLabel: name, group: group, input: input, hint: hint);

const kDot = 0.272; // عرض النقطة نسبة من حجم الخط

/// خانة داخل جملة: نقط بعرضها حتى تُملأ. [dots] false: فراغ بلا نقط كما في الأصل.
FField ni(double x, double c, double xl, String key, String label, double size, {FKind kind = FKind.text, String group = '', FSrc src = FSrc.none, bool dots = true, bool input = true, bool center = false, String hint = '', bool own = false, String? empty, double? row, int? limit}) =>
    FField(key, label, x, nTop(c, size), x - xl, size: size, fit: row != null, lineGap: row ?? 0, kind: kind, group: group, src: src, input: input, centerValue: center, hint: hint, own: own, limit: limit, empty: empty ?? (dots ? '.' * ((x - xl) / (size * kDot)).floor() : ''));

/// تاريخ داخل جملة.
FField nd(double x, double c, double xl, String key, String label, double size, {String empty = '/      /    ٢٠م.', String group = '', bool input = true}) =>
    FField(key, label, x, nTop(c, size), x - xl, size: size, kind: FKind.date, group: group, empty: empty, input: input);

/// خانة على خط نقط موضعه [y]: الكلام يستقر على موضع النقط.
FField onDots(double x, double xl, double y, String key, String label, double size, {FKind kind = FKind.text, String group = '', FSrc src = FSrc.none, bool center = false, bool input = true, bool own = false}) =>
    FField(key, label, x, y - 1.5 - 0.976 * size, x - xl, size: size, kind: kind, group: group, src: src, centerValue: center, input: input, own: own);

/// خانة نص طويل على سطور نقط، أولها عند [y0] وبينها [gap].
List<FE> dotLines(double x, double xl, double y0, double gap, int n, String key, String label, double size, {String group = '', bool own = false}) => [
  FField(key, label, x, y0 - 1.5 - 0.7233 * gap, x - xl, size: size, kind: n > 1 ? FKind.long : FKind.text, lines: n, lineGap: gap, group: group, own: own),
  for (var i = 0; i < n; i++) FDots(x, xl, y0 + gap * i, step: 4, r: 0.75),
];

/// سطور الجهة تحت الترويسة: منطقة ومأمورية وعنوانها وتليفونها.
List<FE> nIssuer(double x, double xEnd, List<double> ys, {double size = 11.2, List<String> labels = kIssuerLong, bool bold = true}) => [
  for (final (i, k) in const [('office_region', 'المنطقة الضريبية'), ('office_name', 'المأمورية المختصة'), ('office_address', 'عنوان المأمورية'), ('office_phone', 'تليفون المأمورية')].indexed)
    nl(x, ys[i], labels[i], k.$1, xEnd, size, b: bold, name: k.$2, group: gIssuerN),
];
const kIssuerLong = ['منطقــــــــــة :', 'مأموريـــــــة :', 'عنوان المأمورية :', 'تليفون المأمورية :'];
const kIssuerShort = ['منطقـــة :', 'مأمورية :', 'عنوان المأمورية :', 'رقم التليفــون :'];

/// مربع «رقم مرجعي / التاريخ».
List<FE> nRefBox(double l, double r, double t, double b, {double size = 13, String dateLabel = 'التاريخ :', String refLabel = 'رقم مرجعي :', double? c1, double? c2, double pad = 9, double dateAt = 46, String empty = '/     /    ٢٠م.', String dateName = 'تاريخ الإخطار', bool bold = false}) => [
  FRect(l, t, r - l, b - t, width: 1.3),
  nl(r - pad, c1 ?? t + (b - t) * 0.27, refLabel, 'refNo', l + 12, size, b: bold, group: gNoticeN, name: 'الرقم المرجعي'),
  nt(r - pad, c2 ?? t + (b - t) * 0.73, dateLabel, size, b: bold),
  nd(r - pad - dateAt, c2 ?? t + (b - t) * 0.73, l + 4, 'docDate', dateName, size, empty: empty, group: gNoticeN),
];

/// اختيار بدائرة أو مربع مركزه [cx] وعنوانه يساره.
List<FE> nOpt(double cx, double c, String label, String key, {String? option, double d = 12, double size = 11.6, bool b = false, double gap = 9, bool square = false}) => [
  FMark(cx - d / 2, c - d / 2, d, key: key, option: option ?? label, width: 1, square: square),
  if (label.isNotEmpty) nt(cx - d / 2 - gap, c, label, size, b: b),
];

/// مربع أنواع الضريبة بدوائر.
List<FE> nTaxBox(double l, double r, double t, double b, List<String> opts, {double size = 11.6, double d = 12, double pad = 16.5, double gap = 9, List<double>? ys, bool bold = false}) => [
  FRect(l, t, r - l, b - t, width: 1.3),
  for (final (i, o) in opts.indexed) ...nOpt(r - pad, ys?[i] ?? t + (b - t) * (i + 0.65) / (opts.length + 0.3), o, 'taxKind', d: d, size: size, gap: gap, b: bold),
];

/// توقيع: الصفة ثم سطر نقط يوقَّع عليه.
List<FE> nSign(double cx, double c, String t, double yDots, {double w = 113, double size = 14.4, bool b = true}) => [
  nc(cx, c, t, size, b: b),
  FDots(cx + w / 2, cx - w / 2, yDots, step: 3, r: 0.6),
];

/// دائرة «خاتم شعار الجمهورية».
List<FE> nSeal(double cx, double cy, double d, {double size = 13, String l1 = 'خاتم شعار', String l2 = 'الجمهورية'}) => [
  FRect(cx - d / 2, cy - d / 2, d, d, width: 1.1, radius: d / 2),
  nc(cx, cy - size * 0.72, l1, size, b: false),
  nc(cx, cy + size * 0.72, l2, size, b: false),
];

/// خانات رقم التسجيل في مربع بفاصل «-» أو «/».
FSlots nReg(double l, double r, double t, double b, {String sep = '—', String placeholder = '', double size = 15, bool box = true}) =>
    FSlots(l, t, r - l, b - t, key: 'regNo', box: box, src: FSrc.regNo, sep: sep, placeholder: placeholder, size: size, sepSize: placeholder.isEmpty ? 11 : 13.4, group: gTaxpayerN);

const kPeriodNames = ['الفترة الأولى', 'الفترة الثانية', 'الفترة الثالثة', 'الفترة الرابعة'];

/// «المبلغ بالحروف» على نقط السطر، يُحسب من خانة الرقم: سطر واحد دائماً، ويصغر خطه وحده حتى يسع مكانه.
List<FE> nWords(double x, double xl, double c, String key, double size, {bool dots = true}) => [
  FField(key, 'المبلغ بالحروف', x, nTop(c, size), x - xl, size: size, input: false),
  if (dots) FDots(x, xl, c + 0.32 * size, step: 3.6, r: 0.7),
];

/// خانة ضيقة لكلام طويل على نقط السطر: يصغر الكلام حتى سطرين داخل ارتفاع الصف [row].
List<FE> nFit(double x, double xl, double c, String key, String label, double size, {double row = 26, String group = '', FSrc src = FSrc.none, bool dots = true, bool center = false, bool own = false, bool input = true, String hint = ''}) => [
  FField(key, label, x, nTop(c, size), x - xl, size: size, lineGap: row, fit: true, group: group, src: src, centerValue: center, own: own, input: input, hint: hint),
  if (dots) FDots(x, xl, c + 0.32 * size, step: 3.6, r: 0.7),
];

/// جدول بإطار وخطوط: [ys] الخطوط الأفقية الداخلية، و[xs] الأعمدة الداخلية (كاملة الارتفاع).
List<FE> nGrid(double l, double r, double t, double b, List<double> ys, List<double> xs, {double frame = 1.1, double line = 1}) => [
  FRect(l, t, r - l, b - t, width: frame),
  for (final y in ys) FLineE(l, y, r, y, width: line),
  for (final x in xs) FLineE(x, t, x, b, width: line),
];

const kRowNames = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر', 'الرابع عشر', 'الخامس عشر'];

/// عنوان عمود من سطر أو أكثر يتوسط [cx] و[c].
List<FE> nHead(double cx, double c, List<String> t, double size, {double gap = 14}) => [
  for (final (i, x) in t.indexed) nc(cx, c + (i - (t.length - 1) / 2) * gap, x, size),
];

/// جدول المديونية (نوع الضريبة، الفترة، قيمة الضريبة ... المبلغ) المشترك بين المطالبة ونماذج التحصيل الجبري.
/// [xs] خطوط الأعمدة من اليمين: بعد نوع الضريبة، بين من وإلى، وهكذا حتى المبلغ. [corner] الخلية الصغيرة أول سطر الإجمالي.
List<FE> nDebt(double l, double r, double t, double h1, double hb, double b, double bt, List<double> xs, {double? corner, int rows = 8, String totalKey = 'total', String sReason = '***', String sDelay = '**', String sAdd = '**', bool addInline = false, double size = 12.2}) {
  final c = (t + hb) / 2, h = (b - hb) / rows;
  final e = [r, ...xs, l]; // حواف الأعمدة
  double mid(int i) => (e[i] + e[i + 1]) / 2;
  return [
    FRect(l, t, r - l, bt - t, width: 1.1),
    FLineE(l, hb, r, hb, width: 1),
    FLineE(l, b, r, b, width: 1),
    FLineE(xs[0], h1, xs[2], h1, width: 1),
    for (final (i, x) in xs.indexed) FLineE(x, i == 1 ? h1 : t, x, i == xs.length - 1 ? bt : b, width: 1),
    if (corner != null) FLineE(corner, b, corner, bt, width: 1),
    nc(mid(0), c, 'نــوع الضريبـــة', size + 0.6),
    nc(xs[1], (t + h1) / 2, 'الفترة', size),
    nc(mid(1), (h1 + hb) / 2, 'من', size),
    nc(mid(2), (h1 + hb) / 2, 'إلى', size),
    ...nHead(mid(3), c, ['قيمة', 'الضريبة'], size),
    ...nHead(mid(4), c, ['سبب', 'الاستحقاق$sReason'], size - (sReason.length > 2 ? 1.6 : 0.6)),
    ...nHead(mid(5), c, ['مقابل', 'تأخير$sDelay'], size - 0.4),
    ...nHead(mid(6), c, addInline ? ['ضريبة', 'إضافية$sAdd'] : ['ضريبة', 'إضافية', sAdd], size - 1, gap: addInline ? 14 : 13),
    ...nHead(mid(7), c, ['الجزاءات', 'المالية'], size - 0.6),
    nc(mid(8), c, 'المبلغ', size + 0.4),
    for (var i = 0; i < rows; i++)
      for (final (k, (key, label)) in const [('type', 'نوع الضريبة'), ('from', 'الفترة من'), ('to', 'الفترة إلى'), ('value', 'قيمة الضريبة'), ('reason', 'سبب الاستحقاق'), ('delay', 'مقابل التأخير'), ('add', 'الضريبة الإضافية'), ('fines', 'الجزاءات المالية'), ('sum', 'المبلغ')].indexed)
        FField(
          'd${i + 1}_$key',
          label,
          e[k] - (k == 0 ? 5 : 1.5),
          nTop(hb + h * (i + 0.5), k == 0 ? 12.6 : (k == 1 || k == 2 ? 8.4 : (k == 4 ? 10.4 : 9.6))),
          e[k] - e[k + 1] - (k == 0 ? 10 : 3),
          size: k == 0 ? 12.6 : (k == 1 || k == 2 ? 8.4 : (k == 4 ? 10.4 : 9.6)),
          kind: const [0, 1, 2, 4].contains(k) ? FKind.text : FKind.amount,
          limit: const [0, 1, 2, 4].contains(k) ? null : 10,
          group: 'بيان الضريبة ${kRowNames[i]}',
          own: true,
          fit: k == 0 || k == 4,
          lineGap: h,
          centerValue: k != 0,
          hint: k == 4 ? 'إقرار، قرار لجنة طعن، اتفاق لجنة داخلية، حكم محكمة، عدم طعن' : (k == 1 || k == 2 ? 'سنة أو شهر/سنة' : ''),
        ),
    nc((xs[7] + (corner ?? r)) / 2, (b + bt) / 2, 'الإجمـــــــالي', size + 0.6),
    FField(totalKey, 'الإجمالي', xs[7] - 1.5, nTop((b + bt) / 2, 10.4), xs[7] - l - 3, size: 10.4, kind: FKind.amount, group: 'الإجمالي', own: true, centerValue: true, limit: 12),
  ];
}

/// مبلغ مطبوع مقسوماً: القروش يميناً تحت «قرش» والجنيهات تحت «جنيه». الخانة نفسها [nMoneyInput] رقم واحد.
List<FE> nMoney(String key, double c, double cLab, double ptR, double ptL, double leR, double leL, double size) => [
  nc((ptR + ptL) / 2, cLab, 'قرش', 9.6, b: false),
  nc((leR + leL) / 2, cLab, 'جنيه', 9.6, b: false),
  ni(ptR, c, ptL, '${key}Pt', 'قرش', size, input: false, center: true),
  ni(leR, c, leL, '${key}Le', 'جنيه', size, input: false, center: true),
];
FInput nMoneyInput(String key, String label, String group) => FInput(key: key, label: label, kind: FKind.amount, group: group, limit: 10);

/// قيم مطبوعة محسوبة: [money] مبالغ تُقسم جنيهات وقروشاً، و[rows] جداول يُكتب مسلسل صفوفها المملوءة (بادئة المفتاح، عدد الصفوف).
Map<String, String> nDerived(FValues v, {List<String> money = const [], List<(String, int)> rows = const []}) {
  final out = <String, String>{};
  for (final k in money) {
    final m = RegExp(r'^(\d*)(?:\.(\d*))?$').firstMatch(fv(v, k).replaceAll(',', ''));
    final has = m != null && fv(v, k).isNotEmpty;
    out['${k}Le'] = has ? (m[1]!.isEmpty ? '0' : m[1]!) : '';
    out['${k}Pt'] = has ? '${m[2] ?? ''}00'.substring(0, 2) : '';
  }
  final date = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(fv(v, 'docDate'));
  if (date != null && fv(v, 'reportDay').isEmpty) out['reportDay'] = kWeekdays[DateTime(int.parse(date[3]!), int.parse(date[2]!), int.parse(date[1]!)).weekday - 1];
  for (final (p, n) in rows) {
    for (var i = 1; i <= n; i++) {
      out['$p${i}No'] = v.entries.any((e) => e.key.startsWith('$p${i}_') && '${e.value ?? ''}'.trim().isNotEmpty) ? nDigits(i) : '';
    }
  }
  return out;
}

const kWeekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// رقم مطبوع بالأرقام العربية.
String nDigits(int n) => '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();

/// الرقم القومي على نقط قصيرة: 14 رقماً كاملة بخط يسعها.
FField nNid(double x, double c, double xl, String key, double size, {String label = 'الرقم القومي', String group = ''}) =>
    FField(key, label, x, nTop(c, size), x - xl, size: size, group: group, empty: '.' * ((x - xl) / (size * kDot)).floor());

/// ترويسة المصلحة: يمين كل سطر ومركزه.
List<FE> nLetter(List<double> xs, List<double> cs, {double size = 13}) => [
  for (final (i, t) in const ['جمهورية مصر العربية', 'وزارة المالية', 'مصلحة الضرائب المصرية'].indexed) nt(xs[i], cs[i], t, size, b: true, u: i == 2),
];

/// سطور مرقمة على نقط: الرقم عند [xn] والكلام من [x] إلى [xl].
List<FE> nNumbered(double xn, double x, double xl, List<double> ys, String key, String label, double size, {String group = ''}) => [
  for (final (i, y) in ys.indexed) ...[
    nt(xn, y - 5, '${nDigits(i + 1)}.', size),
    onDots(x, xl, y, '$key${i + 1}', '$label ${kRowNames[i]}', size, group: group),
    FDots(x, xl, y, step: 4, r: 0.75),
  ],
];

/// صف في جدول الشركاء المحجوز عليهم: [e] حواف الأعمدة من اليمين، و[ks] مفاتيح الأعمدة بعد المسلسل.
List<FE> nPartner(int i, double c, double h, List<double> e, List<String> ks) {
  final p = 'p${i + 1}', g = 'الشريك ${kRowNames[i]}';
  const names = {'name': 'اسم الشريك', 'nid': 'الرقم القومي', 'address': 'العنوان', 'role': 'الصفة', 'amount': 'المبلغ المحجوز به'};
  return [
    FField('${p}No', 'م', e[0] - 2, nTop(c, 11.4), e[0] - e[1] - 4, size: 11.4, input: false, own: true, centerValue: true),
    for (final (j, k) in ks.indexed)
      FField(
        '${p}_$k',
        names[k]!,
        e[j + 1] - 4,
        nTop(c, 11.4),
        e[j + 1] - e[j + 2] - 8,
        size: 11.4,
        group: g,
        own: true,
        fit: k != 'nid' && k != 'amount',
        lineGap: h,
        kind: k == 'amount' ? FKind.amount : FKind.text,
        centerValue: k == 'nid' || k == 'amount',
      ),
  ];
}
