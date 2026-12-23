/// عناصر مشتركة بين نماذج مصلحة الضرائب: الترويسة، الشعار، كتلة «مقدمه».
library;

import '../form_dsl.dart';

/// الترويسة أعلى اليمين: «جمهورية مصر العربية / وزارة المالية / مصلحة الضرائب المصرية» (الأخيرة مسطرة).
List<FE> letterhead(
  double xr,
  double y, {
  double gap = 31,
  double size = 14,
  bool bold = true,
  List<double>? xs,
}) => [
  FText(xs?[0] ?? xr, y, 'جمهورية مصر العربية', size: size, bold: bold),
  FText(xs?[1] ?? xr - 22, y + gap, 'وزارة المالية', size: size, bold: bold),
  FText(
    xs?[2] ?? xr + 2,
    y + gap * 2,
    'مصلحة الضرائب المصرية',
    size: size,
    bold: bold,
    underline: true,
  ),
];

/// الشعار أعلى اليسار ورقم النموذج تحته.
List<FE> emblemAndNo(
  double cx,
  double top,
  double d,
  String formNo,
  double noY, {
  double noX = 0,
  double size = 12.5,
  bool bold = false,
}) => [
  FEmblem(cx - d / 2, top, d),
  FText(noX == 0 ? cx : noX, noY, formNo, size: size, align: noX == 0 ? FAlign.center : FAlign.right, bold: bold),
];

/// كتلة «مقدمه» بسطور عنوان ونقط. [labels] بترتيبها، والمفاتيح المقابلة.
List<FE> signerBlock({
  required double headX,
  required double headY,
  String head = 'مقدمـــة',
  double headSize = 15,
  required double x,
  required double y,
  required double step,
  required double xEnd,
  required List<(String, String)> rows,
  double size = 12.5,
}) {
  final out = <FE>[FText(headX, headY, head, size: headSize, bold: true)];
  for (var i = 0; i < rows.length; i++) {
    final (label, key) = rows[i];
    final yy = y + step * i;
    if (key == 'signDate') {
      out.add(FText(x, yy, label, size: size));
      out.add(
        FField(
          key,
          'تاريخ التقديم',
          x - 62,
          yy,
          120,
          size: size,
          kind: FKind.date,
          group: 'مقدّم الطلب',
          empty: '/      /      ٢٠م.',
        ),
      );
      continue;
    }
    out.add(
      FLabeled(
        x,
        yy,
        label,
        key,
        xEnd,
        size: size,
        input: key.isNotEmpty && key != 'sign',
        src: switch (key) {
          'signerName' => FSrc.signerName,
          'signerRole' => FSrc.signerRole,
          _ => FSrc.none,
        },
        inputLabel: switch (key) {
          'signerName' => 'اسم مقدّم الطلب',
          'signerRole' => 'صفة مقدّم الطلب',
          'nationalId' => 'الرقم القومي لمقدّم الطلب',
          'poaNo' => 'رقم التوكيل',
          _ => null,
        },
        group: 'مقدّم الطلب',
      ),
    );
  }
  return out;
}

/// الصفوف المعتادة لكتلة «مقدمه».
const kSignerRows = [
  ('الاســـــم:', 'signerName'),
  ('الصفـــــة :', 'signerRole'),
  ('الرقم القومي :', 'nationalId'),
  ('توكيـل رقم :', 'poaNo'),
  ('التوقيـــــع :', 'sign'),
];

/// خانة واحدة من بيانات مقدّم الطلب خارج كتلة «مقدمه» (مثل صفوف الإقرارات).
List<FE> signerField(double x, double y, String label, String key, double xEnd, {double size = 11.5, double dateGap = 70}) {
  if (key == 'signDate') {
    return [
      FText(x, y, label, size: size),
      FField(key, 'تاريخ التقديم', x - dateGap, y, x - dateGap - xEnd, size: size, kind: FKind.date, group: 'مقدّم الطلب', empty: '/      /      ٢٠م'),
    ];
  }
  return [
    FLabeled(
      x,
      y,
      label,
      key,
      xEnd,
      size: size,
      input: key != 'sign',
      src: switch (key) {
        'signerName' => FSrc.signerName,
        'signerRole' => FSrc.signerRole,
        _ => FSrc.none,
      },
      inputLabel: switch (key) {
        'signerName' => 'اسم مقدّم الطلب',
        'signerRole' => 'صفة مقدّم الطلب',
        'nationalId' => 'الرقم القومي لمقدّم الطلب',
        'poaNo' => 'رقم التوكيل',
        _ => null,
      },
      group: 'مقدّم الطلب',
    ),
  ];
}

// ── أدوات النماذج الكثيفة (نماذج التسجيل): المواضع بمركز السطر لا بأعلاه ──

/// نص يتوسط سطراً مركزه [c].
FText tc(double x, double c, String t, {double size = 11.5, bool bold = false, FAlign align = FAlign.right, bool underline = false}) =>
    FText(x, c - 0.78 * size, t, size: size, bold: bold, align: align, underline: underline);

/// عنوان + نقط + خانة على سطر مركزه [c].
FLabeled lc(
  double x,
  double c,
  String label,
  String key,
  double xEnd, {
  double size = 11.5,
  bool bold = false,
  FKind kind = FKind.text,
  FSrc src = FSrc.none,
  String? inputLabel,
  String group = '',
  bool input = true,
  bool words = false,
}) => FLabeled(x, c - 0.78 * size, label, key, xEnd, size: size, bold: bold, kind: kind, src: src, inputLabel: inputLabel, group: group, input: input, words: words);

/// مستطيل بخانة نص في وسطه. [key] فارغ = مستطيل فقط.
List<FE> boxField(
  double xl,
  double xr,
  double yt,
  double yb,
  String key,
  String label, {
  double size = 10.5,
  FKind kind = FKind.text,
  FSrc src = FSrc.none,
  String group = '',
  double width = 1.1,
}) => [
  FRect(xl, yt, xr - xl, yb - yt, width: width),
  if (key.isNotEmpty)
    FField(key, label, xr - 3, (yt + yb) / 2 - 0.78 * size, xr - xl - 6, size: size, kind: kind, src: src, group: group, align: FAlign.center),
];

/// خانة تاريخ بنص ثابت يظهر وهي فارغة.
FField dateAt(double xr, double c, double w, String key, String label, {double size = 11.5, FKind kind = FKind.date, FSrc src = FSrc.none, String empty = '/      /      ٢٠م.', String group = ''}) =>
    FField(key, label, xr, c - 0.78 * size, w, size: size, kind: kind, src: src, group: group, empty: empty, align: FAlign.center);

/// اختيار بدائرة (أو مربع) وعنوانه يساره.
List<FE> opt(double cx, double c, String label, String key, {String? option, double d = 12.5, double size = 11.5, bool bold = false, double gap = 2.5, bool square = false}) => [
  FMark(cx - d / 2, c - d / 2, d, key: key, option: option ?? label, width: 1, square: square),
  if (label.isNotEmpty) FText(cx - d / 2 - gap, c - 0.78 * size, label, size: size, bold: bold),
];

/// جدول بخطوط وعناوين أعمدة وصفوف خانات.
/// [ys]: حدود الصفوف من أعلى لأسفل (الأول أعلى الجدول، الثاني نهاية صف العناوين، والأخير أسفله).
/// [xs]: حدود الأعمدة من اليمين لليسار (الأول الحد الأيمن والأخير الأيسر).
/// [cols]: لكل عمود (عنوانه المطبوع، اسم خانته، المصدر). العنوان بأسطر مفصولة بـ\n.
List<FE> gridTable({
  required List<double> ys,
  required List<double> xs,
  required List<(String, String, FSrc)> cols,
  required String prefix,
  required String group,
  double headSize = 10,
  bool headBold = false,
  Map<int, double> headSizes = const {},
  Map<int, String> empties = const {},
  double valSize = 9.5,
  double frame = 1.1,
  double line = 0.8,
  int headRows = 1,
}) {
  final out = <FE>[
    FRect(xs.last, ys.first, xs.first - xs.last, ys.last - ys.first, width: frame),
    for (var i = 1; i < ys.length - 1; i++) FLineE(xs.last, ys[i], xs.first, ys[i], width: line),
    for (var j = 1; j < xs.length - 1; j++) FLineE(xs[j], ys.first, xs[j], ys.last, width: line),
  ];
  for (var j = 0; j < cols.length; j++) {
    final (head, _, _) = cols[j];
    final hs = headSizes[j] ?? headSize;
    final lines = head.split('\n');
    final mid = (ys[0] + ys[headRows]) / 2;
    final cx = (xs[j] + xs[j + 1]) / 2;
    for (var k = 0; k < lines.length; k++) {
      final c = mid + (k - (lines.length - 1) / 2) * hs * 1.2;
      out.add(tc(cx, c, lines[k], size: hs, bold: headBold, align: FAlign.center));
    }
  }
  var r = 0;
  for (var i = headRows; i < ys.length - 1; i++) {
    r++;
    final c = (ys[i] + ys[i + 1]) / 2;
    for (var j = 0; j < cols.length; j++) {
      final (head, name, src) = cols[j];
      out.add(
        FField(
          '$prefix${r}_$name',
          head.replaceAll('\n', ' ').replaceAll('*', '').trim(),
          xs[j] - 2,
          c - 0.78 * valSize,
          xs[j] - xs[j + 1] - 4,
          size: valSize,
          kind: empties.containsKey(j) ? FKind.date : FKind.text,
          empty: empties[j] ?? '',
          src: r == 1 ? src : FSrc.none,
          group: ys.length - 1 - headRows > 1 ? '$group $r' : group,
          align: FAlign.center,
        ),
      );
    }
  }
  return out;
}

/// إطار قسم سميك بظل، وعليه لسان العنوان أعلى اليمين.
List<FE> section(double xl, double xr, double yt, double yb, {required double tabL, required double tabR, required double tabT, required double tabB, required String title, double size = 14.5}) => [
  FRect(xl, yt, xr - xl, yb - yt, width: 2.4, shadow: 6),
  FRect(tabL, tabT, tabR - tabL, tabB - tabT, width: 1.3, shadow: 2.5),
  tc(tabR - 8, (tabT + tabB) / 2, title, size: size, bold: true),
];
