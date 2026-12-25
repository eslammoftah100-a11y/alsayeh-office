/// نماذج رد الضريبة الخمسة (أصولها أرسلها أستاذ إسلام 2026-12-25): إقرار المسئولية القانونية، وشهادة المحاسب القانوني،
/// وبيان فواتير الشراء المحلية، وبيان أذون الإفراج الجمركي، وحافظة شهادات ضريبة الدخل.
/// النص كالأصل مع تصحيح الأخطاء الإملائية والمادية. جداول البيانات تزيد صفحاتها بعدد السطور المكتوبة.
library;

import 'dart:math' as math;

import '../form_dsl.dart';
import 'notice_kit.dart';

const kRefundDeclarationId = 'eta-refund-1-declaration';
const kRefundCertificateId = 'eta-refund-2-accountant';
const kRefundPurchasesId = 'eta-refund-3-purchases';
const kRefundCustomsId = 'eta-refund-4-customs';
const kRefundIncomeId = 'eta-refund-5-income';

const _cat = 'رد الضريبة';
const _gCo = 'بيانات الشركة', _gReq = 'بيانات الرد', _gAcc = 'المحاسب القانوني', _gSign = 'مقدّم الإقرار';

FField _v(double x, double xl, double c, String key, String label, double size, {String group = '', FSrc src = FSrc.none, FKind kind = FKind.text, bool input = true, String empty = '', int? limit}) =>
    FField(key, label, x, nTop(c, size), x - xl, size: size, group: group, src: src, kind: kind, input: input, centerValue: true, empty: empty, limit: limit, own: true);

/// فراغ بخط متقطع أو متصل كالأصل، وفوقه القيمة.
List<FE> _gap(double x, double xl, double c, String key, String label, double size, {String group = '', FSrc src = FSrc.none, FKind kind = FKind.text, bool input = true, bool solid = false, int? limit}) => [
  FLineE(xl, c + 0.52 * size, x, c + 0.52 * size, width: solid ? 1.6 : 1.1, style: solid ? FLine.solid : FLine.dashed),
  _v(x, xl, c - 0.12 * size, key, label, size, group: group, src: src, kind: kind, input: input, limit: limit),
];

// ---------------- إقرار المسئولية القانونية (1256 × 1758) ----------------

const _s = 27.5;

final formRefundDeclaration = FormDef(
  id: kRefundDeclarationId,
  title: 'إقرار بالمسئولية القانونية (رد ضريبة القيمة المضافة)',
  formNo: 'إقرار المسئولية',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  crop: const [0, 0, 1256, 1758],
  amountWords: const [FWordsOf('amountText', 'amount')],
  pages: [
    [
      const FRect(51, 26, 1155, 1675, width: 2),
      nc(665, 170, 'إقرار بالمسئولية القانونية', 38, u: true),
      nt(1187, 305, 'نقر نحن شركة /', _s),
      _v(992, 562, 305, 'taxpayer', 'اسم الشركة', _s, group: _gCo, src: FSrc.taxpayer),
      nt(550, 305, 'المسجلة تحت رقم', _s),
      _v(335, 80, 305, 'regNo', 'رقم التسجيل الضريبي', _s, group: _gCo, src: FSrc.regNo, kind: FKind.regNo, empty: '/              /'),
      nt(1197, 367, 'بأن جميع المستندات المقدمة منا لرد ضريبة القيمة المضافة قدرها', _s),
      _v(470, 230, 367, 'amount', 'مبلغ الضريبة المطلوب ردها', _s, group: _gReq, kind: FKind.amount),
      nt(215, 367, 'جنيهاً .', _s),
      nt(1197, 427, '(فقط وقدره', _s),
      const FLineE(262, 442, 1055, 442, width: 1.1, style: FLine.dashed),
      _v(1050, 268, 427, 'amountText', 'المبلغ بالحروف', _s, input: false),
      nt(252, 427, 'لا غير ) .', _s),
      nt(1197, 489, 'خلال الفترة من', _s),
      ..._gap(1010, 860, 489, 'periodFrom', 'الفترة من', 25, group: _gReq, kind: FKind.date),
      nt(850, 489, 'إلى', _s),
      ..._gap(805, 510, 489, 'periodTo', 'الفترة إلى', 25, group: _gReq, kind: FKind.date),
      nt(495, 489, 'سليمة ولم يسبق لنا الرد عنها من', _s),
      nt(1197, 545, 'قبل من أي جهة أخرى ولم تستفيد الشركة بالضريبة محل طلب الرد سواء بالخصم بالإقرارات', _s),
      nt(1197, 602, 'الشهرية أو بأي وسيلة أخرى ولم تُدرج الضريبة محل طلب الرد ضمن عناصر التكلفة .', _s),
      nt(1197, 663, 'وتتعهد الشركة برد أي مبالغ تُصرف لها بالزيادة أو عن طريق الخطأ وتتحمل الشركة المسئولية', _s),
      nt(1197, 700, 'القانونية كاملة في حالة ظهور ما يخالف ذلك .', _s),
      nc(386, 888, 'وهذا إقرار منا بذلك', 33, b: false, u: true),
      nt(551, 956, 'الاسم :', 32),
      _v(440, 90, 956, 'signerName', 'اسم مقدم الإقرار', _s, group: _gSign),
      nt(562, 1022, 'التوقيع :', 32),
      nt(668, 1095, 'الصفة القانونية :', 32),
      _v(440, 90, 1095, 'signerRole', 'الصفة القانونية', _s, group: _gSign),
    ],
  ],
);

// ---------------- شهادة المحاسب القانوني (1255 × 1762) ----------------

final formRefundCertificate = FormDef(
  id: kRefundCertificateId,
  title: 'شهادة المحاسب القانوني (رد ضريبة القيمة المضافة)',
  formNo: 'شهادة المحاسب القانوني',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  crop: const [0, 0, 1255, 1762],
  pages: [
    [
      const FRect(50, 53, 1155, 1675, width: 2),
      nc(670, 198, 'شهادة المحاسب القانوني', 34, u: true),
      nt(1197, 340, 'نشهد نحن المحاسب القانوني', _s),
      ..._gap(820, 640, 340, 'accountant', 'اسم المحاسب القانوني', 25, group: _gAcc, solid: true),
      nt(632, 340, 'والمقيد بسجل المحاسبين تحت رقم', _s),
      ..._gap(215, 90, 340, 'accountantNo', 'رقم القيد بسجل المحاسبين', 24, group: _gAcc, solid: true),
      nt(1197, 410, 'والمسجل بضريبة القيمة المضافة تحت رقم', _s),
      ..._gap(635, 215, 410, 'accountantRegNo', 'رقم تسجيل المحاسب', 25, group: _gAcc, kind: FKind.regNo, solid: true),
      nt(1197, 478, 'بأننا قمنا بمراجعة جميع المستندات المقدمة من شركة /', _s),
      ..._gap(515, 90, 478, 'taxpayer', 'اسم الشركة', 25, group: _gCo, src: FSrc.taxpayer, solid: true),
      nt(1197, 548, 'المسجلة تحت رقم', _s),
      ..._gap(975, 775, 548, 'regNo', 'رقم التسجيل الضريبي', 25, group: _gCo, src: FSrc.regNo, kind: FKind.regNo, solid: true),
      nt(760, 548, 'وذلك لرد ضريبة القيمة المضافة وقدرها', _s),
      ..._gap(290, 90, 548, 'amount', 'مبلغ الضريبة المطلوب ردها', 25, group: _gReq, kind: FKind.amount, solid: true),
      nt(1197, 618, 'خلال الفترة من', _s),
      ..._gap(985, 800, 618, 'periodFrom', 'الفترة من', 25, group: _gReq, kind: FKind.date, solid: true),
      nt(785, 618, 'إلى', _s),
      ..._gap(735, 520, 618, 'periodTo', 'الفترة إلى', 25, group: _gReq, kind: FKind.date, solid: true),
      nt(1197, 690, 'ونرى بعد مراجعة كافة المستندات المقدمة لنا من الشركة والمؤيدة لطلب الرد', _s),
      nt(1197, 740, 'أحقية الشركة في رد مبلغ', _s),
      ..._gap(830, 610, 740, 'amount', 'مبلغ الضريبة المطلوب ردها', 25, input: false, kind: FKind.amount, solid: true),
      nt(590, 740, 'يخص ضريبة', _s),
      ..._gap(420, 170, 740, 'taxKind', 'يخص ضريبة', 25, group: _gReq, solid: true),
      nt(1197, 791, 'خلال الفترة من', _s),
      ..._gap(985, 830, 791, 'periodFrom', 'الفترة من', 24, input: false, kind: FKind.date, solid: true),
      nt(815, 791, 'إلى', _s),
      ..._gap(765, 625, 791, 'periodTo', 'الفترة إلى', 24, input: false, kind: FKind.date, solid: true),
      nt(610, 791, 'وقد تم التأكد من أن الضريبة المطلوب', _s),
      nt(1197, 839, 'ردها لم تقم الشركة بالاستفادة بها سواء بالخصم في الإقرارات أو بأي وسيلة', _s),
      nt(1197, 887, 'أخرى ولم تقم بإدراجها ضمن عناصر التكلفة .', _s),
      nc(423, 1035, 'وهذه شهادة منا بذلك', 29, b: false, u: true),
      nt(598, 1103, 'الاسم :', 30),
      _v(470, 90, 1103, 'accountant', 'اسم المحاسب القانوني', _s, input: false),
      nt(608, 1171, 'التوقيع :', 30),
      nt(867, 1241, 'رقم القيد بسجل المحاسبين :', 30),
      _v(470, 90, 1241, 'accountantNo', 'رقم القيد', _s, input: false),
      nt(691, 1311, 'رقم التسجيل :', 30),
      _v(470, 90, 1311, 'accountantRegNo', 'رقم التسجيل', _s, input: false, kind: FKind.regNo),
    ],
  ],
);

// ---------------- جداول البيانات ----------------

/// عمود: المفتاح، سطرا العنوان، العرض النسبي، نوع الخانة.
typedef RefundCol = (String, List<String>, double, FKind);

/// 1.31 (السايح): الجدول عام لتستعمله شاشة الإدخال (سطر بسطر) وملف Excel بنفس العنوان والأعمدة.
class RefundSheet {
  const RefundSheet({required this.heading, required this.id, required this.title, required this.formNo, required this.prefix, required this.cols, required this.perPage, required this.maxPages, required this.rowH, this.landscape = false, required this.head, this.sums = const [], this.totalFrom = 0});
  final String id, title, formNo, prefix;
  /// العنوان المطبوع أعلى الجدول (هو عنوان Excel).
  final String heading;
  int get maxRows => perPage * maxPages;
  /// أعمدة الإدخال بلا المسلسل.
  List<RefundCol> get inputCols => cols.skip(1).toList();
  int lastFilled(FValues v) => filled(v);
  String sumOf(FValues v, String col) => totals(v)['sum_$col'] ?? '';
  final List<RefundCol> cols;
  final int perPage, maxPages;
  final double rowH;
  final bool landscape;
  /// ما فوق الجدول. [first]: أول صفحة (فيها الإدخال).
  final List<FE> Function(double width, bool first) head;
  /// مفاتيح الأعمدة التي يُجمع إجماليها، و[totalFrom] أول عمود منها؛ صفر = لا سطر إجمالي.
  final List<String> sums;
  final int totalFrom;

  double get w => landscape ? 1754 : 1240;
  double get h => landscape ? 1240 : 1754;

  String key(int row, String col) => '$prefix${row}_$col';

  List<FE> page(int p, int n) {
    const margin = 60.0, top = 250.0, headH = 90.0;
    final right = w - margin, width = w - 2 * margin, total = cols.fold<double>(0, (a, c) => a + c.$3) + 0;
    final xs = <double>[right]; // حدود الأعمدة من اليمين
    for (final c in cols) {
      xs.add(xs.last - width * c.$3 / total);
    }
    final serial = xs[0], bottom = top + headH + rowH * perPage;
    final last = p == n - 1, sumRow = last && sums.isNotEmpty;
    final end = bottom + (sumRow ? 58 : 0);
    return [
      if (n > 1) nc(w / 2, 40, 'صفحة ${p + 1} من $n', 17, b: false),
      ...head(w, p == 0),
      FRect(margin, top, width, end - top, width: 1.6),
      FLineE(margin, top + headH, serial, top + headH, width: 1.2),
      for (var r = 1; r <= perPage; r++)
        if (r < perPage || sumRow) FLineE(margin, top + headH + rowH * r, right, top + headH + rowH * r, width: 1),
      for (var i = 1; i < cols.length; i++) FLineE(xs[i], top, xs[i], bottom, width: 1),
      for (final (i, c) in cols.indexed)
        for (final (j, t) in c.$2.indexed) nc((xs[i] + xs[i + 1]) / 2, top + headH / 2 + (j - (c.$2.length - 1) / 2) * 26, t, landscape ? 17 : 15.5),
      for (var r = 0; r < perPage; r++) ...[
        nc((xs[0] + xs[1]) / 2, top + headH + rowH * (r + .5), '${p * perPage + r + 1}', 17),
        for (var i = 1; i < cols.length; i++)
          FField(key(p * perPage + r + 1, cols[i].$1), cols[i].$2.join(' '), xs[i] - 4, nTop(top + headH + rowH * (r + .5), 17), xs[i] - xs[i + 1] - 8,
              size: 17, kind: cols[i].$4, centerValue: true, own: true, limit: cols[i].$4 == FKind.amount ? 13 : (cols[i].$4 == FKind.date ? null : 10),
              group: 'السطور ${(p * perPage + r) ~/ 8 * 8 + 1} إلى ${math.min((p * perPage + r) ~/ 8 * 8 + 8, perPage * maxPages)}'),
      ],
      if (sumRow) ...[
        for (var i = totalFrom; i < cols.length; i++) FLineE(xs[i], bottom, xs[i], end, width: 1),
        nc((right + xs[totalFrom]) / 2, bottom + 29, 'الإجمالي', 22),
        for (var i = totalFrom; i < cols.length; i++)
          if (sums.contains(cols[i].$1))
            FField('sum_${cols[i].$1}', '', xs[i] - 4, nTop(bottom + 29, 18), xs[i] - xs[i + 1] - 8, size: 18, centerValue: true, own: true, input: false),
      ],
    ];
  }

  /// آخر سطر مكتوب فيه شيء.
  int filled(FValues v) {
    for (var r = perPage * maxPages; r > 0; r--) {
      if (cols.skip(1).any((c) => fv(v, key(r, c.$1)).isNotEmpty)) return r;
    }
    return 0;
  }

  Map<String, String> totals(FValues v) => {
    for (final c in sums)
      'sum_$c': _sum([for (var r = 1; r <= perPage * maxPages; r++) fv(v, key(r, c))]),
  };

  FormDef _def(int n, {bool expands = false}) => FormDef(
    id: id,
    title: title,
    formNo: formNo,
    category: _cat,
    dense: true,
    dotScale: 1.6,
    landscape: landscape,
    crop: [0, 0, w, h],
    derive: sums.isEmpty ? null : totals,
    expand: expands ? (v) => _def(math.max(1, (filled(v) / perPage).ceil())) : null,
    note: 'اكتب السطور بالترتيب، وتزيد صفحات الجدول تلقائياً حتى ${perPage * maxPages} سطراً.',
    pages: [for (var p = 0; p < n; p++) page(p, n)],
  );

  FormDef get def => _def(maxPages, expands: true);
}

/// مجموع المبالغ المكتوبة بقرشين بلا كسور عائمة؛ فارغ إن لم يُكتب شيء.
String _sum(List<String> values) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var total = 0, any = false;
  for (var t in values) {
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(ar[i], '$i');
    }
    final x = double.tryParse(t.replaceAll('٫', '.').replaceAll(RegExp(r'[^0-9.]'), ''));
    if (x == null) continue;
    any = true;
    total += (x * 100).round();
  }
  if (!any) return '';
  final p = total % 100;
  return p == 0 ? '${total ~/ 100}' : '${total ~/ 100}.${p.toString().padLeft(2, '0')}';
}

/// «... خلال الفترة من ...... وحتى ......» سطر تحت العنوان.
List<FE> _period(double w, double c, bool first) => [
  nt(w / 2 + 330, c, 'خلال الفترة من', 24, b: true),
  nd(w / 2 + 160, c, w / 2 - 30, 'periodFrom', 'الفترة من', 24, empty: '....................', group: 'الفترة', input: first),
  nt(w / 2 - 45, c, 'وحتى', 24, b: true),
  nd(w / 2 - 110, c, w / 2 - 300, 'periodTo', 'الفترة إلى', 24, empty: '....................', group: 'الفترة', input: first),
];

final kRefundPurchasesSheet = RefundSheet(
  heading: 'بيان بفواتير الشراء المحلية',
  id: kRefundPurchasesId,
  title: 'بيان بفواتير الشراء المحلية',
  formNo: 'بيان فواتير الشراء',
  prefix: 'p',
  perPage: 10,
  maxPages: 5,
  rowH: 46,
  totalFrom: 5,
  sums: const ['value', 'vat', 'table'],
  head: (w, first) => [nc(w / 2, 115, 'بيان بفواتير الشراء المحلية', 34), ..._period(w, 185, first)],
  cols: const [
    ('n', ['مسلسل'], 7, FKind.text),
    ('no', ['رقم الفاتورة /', 'الإيصال الإلكتروني'], 15, FKind.text),
    ('date', ['تاريخ الفاتورة'], 12, FKind.date),
    ('supplier', ['اسم المورد'], 18, FKind.text),
    ('reg', ['رقم التسجيل', 'الضريبي'], 13, FKind.regNo),
    ('value', ['قيمة الفاتورة'], 12, FKind.amount),
    ('vat', ['ضريبة القيمة', 'المضافة'], 12, FKind.amount),
    ('table', ['ضريبة الجدول'], 11, FKind.amount),
  ],
);
final formRefundPurchases = kRefundPurchasesSheet.def;

final kRefundCustomsSheet = RefundSheet(
  heading: 'أذون الإفراج الجمركي للمدخلات المستخدمة في المنتجات المصدرة',
  id: kRefundCustomsId,
  title: 'بيان أذون الإفراج الجمركي للمدخلات المستخدمة في المنتجات المصدرة',
  formNo: 'بيان أذون الإفراج',
  prefix: 'c',
  perPage: 10,
  maxPages: 5,
  rowH: 70,
  landscape: true,
  totalFrom: 7,
  sums: const ['vat', 'table'],
  head: (w, first) => [nc(w / 2, 115, 'أذون الإفراج الجمركي للمدخلات المستخدمة في المنتجات المصدرة', 32), ..._period(w, 185, first)],
  cols: const [
    ('n', ['مسلسل'], 5, FKind.text),
    ('date', ['تاريخ إذن', 'الإفراج'], 10, FKind.date),
    ('no', ['رقم إذن', 'الإفراج'], 10, FKind.text),
    ('port', ['المنفذ', 'الجمركي'], 10, FKind.text),
    ('system', ['نظام', 'الإفراج'], 9, FKind.text),
    ('receipt', ['رقم إيصال', 'السداد / القسيمة'], 12, FKind.text),
    ('paid', ['تاريخ إيصال', 'السداد / القسيمة'], 11, FKind.date),
    ('vat', ['ضريبة القيمة', 'المضافة بالإيصال'], 13, FKind.amount),
    ('table', ['ضريبة الجدول', 'بالإيصال'], 11, FKind.amount),
    ('kind', ['نوع السداد', 'قطعي / أمانة'], 10, FKind.text),
  ],
);
final formRefundCustoms = kRefundCustomsSheet.def;

final kRefundIncomeSheet = RefundSheet(
  heading: 'حافظة بيانات الشهادات الداعمة لطلب رد الضريبة غير الواردة بتقرير التعاملات',
  id: kRefundIncomeId,
  title: 'حافظة شهادات رد ضريبة الدخل',
  formNo: 'حافظة ضريبة الدخل',
  prefix: 'i',
  perPage: 32,
  maxPages: 4,
  rowH: 42,
  head: (w, first) => [
    nc(w / 2, 108, 'حافظة بيانات الشهادات الداعمة لطلب رد الضريبة غير الواردة بتقرير التعاملات', 24),
    nt(w / 2 + 330, 172, 'الممول /', 24, b: true),
    FField('taxpayer', 'اسم الممول', w / 2 + 230, nTop(172, 24), 430, size: 24, src: FSrc.taxpayer, centerValue: true, own: true, input: first, group: 'بيانات الممول', empty: '.' * 60),
    nt(w / 2 - 215, 172, '( ضريبة دخل )', 24, b: true),
  ],
  cols: const [
    ('n', ['مسلسل'], 6, FKind.text),
    ('year', ['السنة'], 7, FKind.year),
    ('reg', ['رقم تسجيل', 'الجهة'], 13, FKind.regNo),
    ('name', ['اسم الجهة'], 16, FKind.text),
    ('doc', ['رقم مستند', 'السداد'], 11, FKind.text),
    ('type', ['نوع', 'المستند'], 10, FKind.text),
    ('total', ['إجمالي مستند', 'السداد'], 13, FKind.amount),
    ('date', ['تاريخ مستند', 'السداد'], 11, FKind.date),
    ('collected', ['المبلغ المحصل', 'من الممول'], 13, FKind.amount),
  ],
);
final formRefundIncome = kRefundIncomeSheet.def;

/// جدول رد الضريبة لقالب، أو null.
RefundSheet? refundSheetOf(String id) => switch (id) {
  kRefundPurchasesId => kRefundPurchasesSheet,
  kRefundCustomsId => kRefundCustomsSheet,
  kRefundIncomeId => kRefundIncomeSheet,
  _ => null,
};
