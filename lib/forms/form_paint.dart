/// رسم النموذج إلى صور صفحات A4 ثم PDF. مستقل عن باقي التطبيق (قابل للنقل).
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/painting.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'form_dsl.dart';
import 'office_logo.dart';

/// صفحة A4 بالنقاط.
const kA4W = 595.28;
/// 1.29 (قوالب السايح غير الكثيفة): مسافة ظاهرة بين قيمة الزوج وعنوان الزوج التالي. نماذج الموسوعة 8.
const kPairGap = 24.0;

const kA4H = 841.89;

/// خط الرسم وشعار المصلحة؛ يمررهما التطبيق المضيف.
class FormStyle {
  const FormStyle({
    this.emblem,
    this.officeLogo,
    this.font = 'IBMPlexSansArabic',
    this.ink = const Color(0xFF000000),
    this.valueInk = const Color(0xFF000000),
  });
  final ui.Image? emblem; // null للقياس فقط
  /// 1.45: شعار المكتب أعلى الصفحة الأولى؛ null = «بدون شعار المكتب».
  final ui.Image? officeLogo;
  /// نفس الخط والشعار مع شعار المكتب أو بدونه.
  FormStyle withLogo(ui.Image? logo) => FormStyle(emblem: emblem, officeLogo: logo, font: font, ink: ink, valueInk: valueInk);
  final String font;
  final Color ink; // نص النموذج
  final Color valueInk; // ما يملؤه العضو (1.24: نفس لون النموذج)
}

/// تحويل إحداثيات الأصل إلى نقاط الصفحة.
class FMap {
  FMap(this.def, [this.page = 0]) : crop = def.cropOf(page) {
    final w = crop[2] - crop[0], h = crop[3] - crop[1];
    s = pageW / w;
    oy = math.max(0, (pageH - h * s) / 2);
  }
  final FormDef def;
  final int page;
  double get pageW => def.isLandscape(page) ? kA4H : kA4W;
  double get pageH => def.isLandscape(page) ? kA4W : kA4H;
  final List<double> crop;
  late final double s; // نقاط لكل بكسل أصل
  late final double oy;
  double x(double v) => (v - crop[0]) * s;
  double y(double v) => oy + ((warp?.call(v) ?? v) - crop[1]) * s;
  /// إزاحة رأسية تترك مساحة سطر ثانٍ تحت «المبلغ بالحروف» ([wordsWarp])؛ null = الصفحة كما في الأصل تماماً.
  double Function(double)? warp;
  /// ارتفاع عنصر من [v] بطول [h]: يطول لو كانت المساحة الزائدة داخله.
  double span(double v, double h) => warp == null ? h * s : y(v + h) - y(v);
  double d(double v) => v * s;
}

/// لون من 0xRRGGBB.
Color? formColor(int? rgb) => rgb == null ? null : Color(0xFF000000 | rgb);

ui.Paragraph formPara(
  String text, {
  required String font,
  required double size,
  bool bold = false,
  Color color = const Color(0xFF000000),
  TextAlign align = TextAlign.right,
  double? width,
  double height = 1.35,
  int? maxLines,
  double stroke = 0,
}) {
  final b =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textDirection: ui.TextDirection.rtl,
            textAlign: align,
            fontFamily: font,
            fontSize: size,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            height: height,
            maxLines: maxLines,
            ellipsis: maxLines != null ? '…' : null,
          ),
        )
        ..pushStyle(
          ui.TextStyle(
            color: stroke > 0 ? null : color,
            foreground: stroke > 0
                ? (Paint()
                    ..color = color
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = stroke
                    ..strokeJoin = StrokeJoin.round)
                : null,
            fontFamily: font,
            fontSize: size,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            height: height,
          ),
        )
        ..addText(text);
  final p = b.build();
  p.layout(ui.ParagraphConstraints(width: width ?? 100000));
  if (width == null) {
    final w = p.maxIntrinsicWidth.ceilToDouble() + 1;
    p.layout(ui.ParagraphConstraints(width: w));
  }
  return p;
}

/// عرض نص سطر واحد بالنقاط (يُستخدم أيضاً لمقاسات Word).
double formTextWidth(String t, double sizePt, {bool bold = false, String font = 'IBMPlexSansArabic'}) =>
    formPara(t, font: font, size: sizePt, bold: bold).maxIntrinsicWidth;

/// «المبلغ بالحروف» (قراره 2026-12-24 00:00، ويلغي ما قبله): خط صغير مقروء [kWordsSize] من خط النموذج، ومساحته
/// ثابتة تسع سطرين صغيرين ([wordsWarp])، فلا يتحرك شيء تحته إن نزل سطراً ثانياً. سطر واحد ما دام يسع.
const kWordsSize = 0.8, kWordsMin = 0.74, kWordsPitch = 1.24;
({double size, double pitch, List<String> lines}) formWordLines(String t, double size, double width, {bool bold = false, String font = 'IBMPlexSansArabic'}) {
  double w(String x, double s) => formTextWidth(x, s, bold: bold, font: font);
  final top = size * kWordsSize, one = math.min(top, size * width * 0.97 / math.max(1, w(t, size)));
  if (one >= size * kWordsMin) return (size: one, pitch: 0, lines: [t]);
  final words = t.split(' ');
  var s = top;
  for (var i = 0; i < 60; i++) {
    var a = '';
    var n = 0;
    while (n < words.length && w(a.isEmpty ? words[n] : '$a ${words[n]}', s) <= width * 0.97) {
      a = a.isEmpty ? words[n] : '$a ${words[n]}';
      n++;
    }
    final b = words.sublist(n).join(' ');
    if (n > 0 && w(b, s) <= width * 0.97) return (size: s, pitch: top * kWordsPitch, lines: [a, if (b.isNotEmpty) b]);
    s *= 0.98;
  }
  return (size: one, pitch: 0, lines: [t]);
}

/// مقاس «المبلغ بالحروف» وسطوره في خانته (بالنقاط)، كما يُرسم في PDF وWord.
({double size, double pitch, List<String> lines}) formWordFit(FormDef def, int page, FField e, List<FE> els, FValues prepared, {String font = 'IBMPlexSansArabic'}) {
  final (xr, xl) = formFieldSpan(def, page, e, els, font: font);
  final (vs, vb) = formValueStyle(def, page, e, els, font: font);
  return formWordLines(formValueText(prepared, e.key), vs, xr - xl, bold: vb, font: font);
}

/// مدى العنصر الرأسي (أعلاه وأسفله) ببكسل الأصل.
(double, double)? _extent(FE e) => switch (e) {
  FText() => (e.y, e.y + e.size * 1.35 * (e.w == null ? 1 : 2)),
  FLabeled() => (e.y, e.y + e.size * 1.35),
  FField() => (e.y, e.y + (e.lineGap > 0 && e.lines > 1 ? e.lineGap * e.lines : e.size * 1.35 * e.lines)),
  FDots() => (e.y - 1, e.y + 1),
  FLineE() => (math.min(e.y1, e.y2), math.max(e.y1, e.y2)),
  FRect() => (e.y, e.y + e.h),
  FShade() => (e.y, e.y + e.h),
  FMark() => (e.y, e.y + (e.h ?? e.d)),
  FSlots() => (e.y, e.y + e.h),
  FPill() => (e.y, e.y + e.h),
  FEmblem() => (e.y, e.y + e.d),
  FArrow() => (e.y, e.y + e.h),
  _ => null,
};

/// خريطة رأسية ثابتة للصفحة التي فيها «المبلغ بالحروف»: تحت كل سطر له تُترك مساحة سطر صغير ثانٍ إن لم تكن في الأصل،
/// وتُسترد بالتساوي النسبي من الفراغات التي تحته وهامش أسفل الصفحة. لا تتوقف على المكتوب، فالشكل واحد فارغاً ومملوءاً.
/// null حين تسع فراغات الأصل السطر الثاني كما هي.
double Function(double)? wordsWarp(FormDef def, int page, {String font = 'IBMPlexSansArabic'}) {
  if (def.amountWords.isEmpty) return null;
  final els = def.pages[page];
  final steps = <double, double>{}; // تحت هذا الموضع ينزل بهذا المقدار (بكسل الأصل)
  for (final e in els.whereType<FField>()) {
    if (!def.amountWords.any((w) => w.key == e.key)) continue;
    final y = e.y + e.size * 1.2, sz = e.size * kWordsSize;
    final bottom = e.y + e.size * 0.976 + sz * kWordsPitch + sz * 0.3 + 7; // أسفل السطر الثاني ومسافة تحته
    var next = double.infinity; // أعلى حبر تحت السطر
    for (final o in els) {
      final x = _extent(o);
      if (x == null || (o is FRect && o.width <= 0)) continue;
      final a = o is FText || o is FLabeled || o is FField ? x.$1 + (x.$2 - x.$1) * 0.16 : x.$1;
      if (x.$1 > y) next = math.min(next, a);
      if (x.$1 <= y && x.$2 > y && (o is FRect || o is FShade)) next = math.min(next, x.$2);
    }
    final need = bottom - next;
    if (need > 0) steps[y] = math.max(steps[y] ?? 0, need);
  }
  if (steps.isEmpty) return null;
  final m = FMap(def, page);
  final total = steps.values.fold<double>(0, (a, b) => a + b);
  final from = steps.keys.reduce(math.max);
  // مجموعات العناصر تحت آخر سطر، وما بينها فراغ
  final ink = [
    for (final e in els)
      if (_extent(e) case final x? when x.$2 > from) (math.max(x.$1, from), x.$2),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final gaps = <(double, double)>[]; // بداية المجموعة بعد الفراغ، وما يمكن أخذه منه
  var end = from;
  for (final (a, b) in ink) {
    if (a - end > 1.5) gaps.add((a, a - end));
    end = math.max(end, b);
  }
  if (gaps.isNotEmpty) gaps.removeAt(0); // الفراغ تحت سطر الحروف نفسه لا يُؤخذ منه
  // هامش أسفل الصفحة يبقى منه 14 بكسل على الأقل
  final tail = math.max(0.0, m.crop[3] - 14 - end);
  final room = gaps.fold<double>(0, (a, g) => a + g.$2) + tail;
  final take = room <= 0 ? 0.0 : math.min(1.0, total / room);
  return (v) {
    var d = 0.0;
    for (final st in steps.entries) {
      if (v > st.key) d += st.value;
    }
    for (final g in gaps) {
      if (v >= g.$1) d -= g.$2 * take;
    }
    return v + d;
  };
}

/// خانة ضيقة ([FField.fit]): يصغر كلامها، ثم سطران صغيران داخل ارتفاع الصف [rowH]. المقاسات بالنقاط.
({double size, double pitch, List<String> lines}) formFitLine(String t, double size, double width, {int lines = 1, double rowH = 0, bool bold = false, String font = 'IBMPlexSansArabic'}) {
  double w(String x, double s) => formTextWidth(x, s, bold: bold, font: font);
  final one = math.min(size, size * width * 0.97 / math.max(1, w(t, size)));
  if (lines <= 1 || one >= size * 0.8) return (size: one, pitch: 0, lines: [t]);
  final pitch = math.min(rowH * 0.46, size * 0.95);
  var s = math.min(size * 0.86, pitch / 1.12);
  while (s > one) {
    final out = <String>[''];
    for (final word in t.split(' ')) {
      final next = out.last.isEmpty ? word : '${out.last} $word';
      if (out.last.isNotEmpty && w(next, s) > width * 0.97) {
        out.add(word);
      } else {
        out.last = next;
      }
    }
    if (out.length <= 2 && out.every((x) => w(x, s) <= width * 0.97)) {
      // سطران لا يكبّران الكلام فعلاً يزحمان الصف بلا فائدة: يبقى سطراً واحداً
      return s < one * 1.15 ? (size: one, pitch: 0, lines: [t]) : (size: s, pitch: pitch, lines: out);
    }
    s *= 0.97;
  }
  return (size: one, pitch: 0, lines: [t]);
}

/// نص قيمة الخانة كما يُطبع. 1.24 (قراره): لا تفقيط في الطلبات؛ المبلغ بالأرقام كما كُتب.
/// القيمة التي هي «[...]» كاملة (نص توضيحي لم يُستبدل) تُعامل فارغة.
String formValueText(FValues v, String key, {bool words = false}) {
  final t = fv(v, key);
  if (isPlaceholderValue(t)) return '';
  return t;
}

/// نص توضيحي بين قوسين مربعين مثل «[العنوان]»: ليس بياناً حقيقياً.
bool isPlaceholderValue(String t) => RegExp(r'^\s*\[[^\]]*\]\s*$').hasMatch(t);

/// 125000.5 ← 125,000.5 (الأرقام فقط؛ أي نص آخر يبقى كما هو).
String groupDigits(String t) {
  final m = RegExp(r'^(\d+)(\.\d+)?$').firstMatch(t.replaceAll(',', '').trim());
  if (m == null) return t;
  final d = m[1]!;
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && (d.length - i) % 3 == 0) b.write(',');
    b.write(d[i]);
  }
  return '$b${m[2] ?? ''}';
}

class _Painter {
  _Painter(this.def, this.values, this.style, this.k, [int page = 0])
    : m = FMap(def, page);
  final FormDef def;
  final FValues values;
  final FormStyle style;
  final double k; // بكسل الرسم لكل نقطة
  final FMap m;
  late ui.Canvas c;

  /// 1.30: نسبة حجم كل قيمة مرسومة إلى حجم خط النموذج (1 = بلا تصغير)، ليكتبها Word بنفس الحجم.
  Map<Object, double>? scales;

  double X(double v) => m.x(v) * k;
  double Y(double v) => m.y(v) * k;
  double D(double v) => m.d(v) * k;

  Paint stroke(double w, {Color? color}) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(0.6, D(w))
    ..color = color ?? style.ink;

  ui.Paragraph para(
    String t,
    double size, {
    bool bold = false,
    Color? color,
    TextAlign align = TextAlign.right,
    double? width,
    double height = 1.35,
  }) => formPara(
    t,
    font: style.font,
    size: D(size),
    bold: bold,
    color: color ?? style.ink,
    align: align,
    width: width,
    height: height,
  );

  /// يرسم نصاً بحافته (حسب المحاذاة) عند x وأعلاه عند y (بالرسم). يعيد عرضه وخط أساسه.
  (double, double) drawText(
    String t,
    double x,
    double y,
    double size, {
    bool bold = false,
    bool underline = false,
    FAlign align = FAlign.right,
    Color? color,
    double? width,
    double height = 1.35,
  }) {
    final p = para(
      t,
      size,
      bold: bold,
      color: color,
      width: width,
      height: height,
      align: width != null
          ? (align == FAlign.center
                ? TextAlign.center
                : (align == FAlign.left ? TextAlign.left : TextAlign.right))
          : TextAlign.right,
    );
    final w = width ?? p.width;
    final left = switch (align) {
      FAlign.right => x - w,
      FAlign.center => x - w / 2,
      FAlign.left => x,
    };
    c.drawParagraph(p, Offset(left, y));
    if (bold) {
      // خط النماذج الرسمية أثقل من الخط العريض: نضيف حدّاً رفيعاً حول الحروف
      final p2 = formPara(
        t,
        font: style.font,
        size: D(size),
        bold: true,
        color: color ?? style.ink,
        width: width ?? p.width,
        height: height,
        align: width != null
            ? (align == FAlign.center
                  ? TextAlign.center
                  : (align == FAlign.left ? TextAlign.left : TextAlign.right))
            : TextAlign.right,
        stroke: D(size) * 0.035,
      );
      c.drawParagraph(p2, Offset(left, y));
    }
    final base = y + p.alphabeticBaseline;
    if (underline) {
      final lw = width == null ? p.maxIntrinsicWidth : w;
      final l0 = width == null ? left + (w - lw) : left;
      c.drawLine(
        Offset(l0, base + D(size) * 0.18),
        Offset(l0 + lw, base + D(size) * 0.18),
        stroke(size * 0.07, color: color),
      );
    }
    return (width == null ? p.maxIntrinsicWidth : w, base);
  }

  void dots(double x1, double x2, double base, {double step = 4.2, double r = 0.75}) {
    final a = math.min(x1, x2), b = math.max(x1, x2);
    final st = D(step * def.dotScale), rr = math.max(0.5, D(r * def.dotScale));
    final pt = Paint()..color = style.ink;
    for (var x = b - rr; x >= a + rr; x -= st) {
      c.drawCircle(Offset(x, base - rr), rr, pt);
    }
  }

  /// قيمة في مساحة: من الحافة اليمنى xr (بالرسم) بعرض w، بخط النموذج نفسه (حجماً ووزناً ولوناً).
  /// سطر واحد يُوضع في منتصف مساحته، ويصغر قليلاً فقط لو تجاوزها (الشاشة تمنع ذلك بحد الحروف).
  /// يعيد (العرض المستخدم، يسار النص).
  (double, double) drawValue(
    String t,
    double xr,
    double top,
    double w,
    double size, {
    int lines = 1,
    double lineGap = 0,
    FAlign align = FAlign.center,
    bool bold = false,
    Object? tag,
  }) {
    if (t.isEmpty || w <= 4) return (0, xr);
    void note(double sz) {
      final log = scales;
      if (tag != null && log != null) log[tag] = math.min(log[tag] ?? 1.0, sz / size);
    }
    var sz = size;
    if (lines <= 1) {
      for (var i = 0; i < 12; i++) {
        final p = para(t, sz, color: style.valueInk, bold: bold);
        if (i == 11 && p.maxIntrinsicWidth > w) {
          // 1.59: أطول من أن يسعه التصغير المعتاد: يصغر بقدر مساحته بالضبط، فلا يخرج منها على ما بجانبها.
          sz *= w / p.maxIntrinsicWidth * 0.995;
          drawText(t, xr, top + D(size - sz) * 0.6, sz, bold: bold, color: style.valueInk);
          note(sz);
          return (w, xr - w);
        }
        if (p.maxIntrinsicWidth <= w) {
          final pw0 = math.min(p.maxIntrinsicWidth, w);
          final dy = D(size - sz) * 0.6;
          final left = switch (align) {
            FAlign.right => xr - pw0,
            FAlign.center => xr - w / 2 - pw0 / 2,
            FAlign.left => xr - w,
          };
          note(sz);
          drawText(t, left + pw0, top + dy, sz, bold: bold, color: style.valueInk);
          return (pw0, left);
        }
        sz *= 0.95;
      }
    }
    // عدة سطور: يلتف النص من اليمين ويصغر حتى يسع السطور
    final gap = lineGap > 0 ? D(lineGap) / D(sz) : 1.3;
    for (var i = 0; i < 10; i++) {
      final p = para(t, sz, color: style.valueInk, width: w, height: gap, bold: bold);
      if (p.computeLineMetrics().length <= lines || i == 9) {
        note(sz);
        drawText(t, xr, top, sz, bold: bold, color: style.valueInk, width: w, height: gap);
        return (w, xr - w);
      }
      sz *= 0.94;
    }
    return (w, xr - w);
  }

  /// الحافة اليمنى الفعلية للخانة (بالرسم): لو امتد نص مطبوع على نفس السطر فوق بداية الخانة
  /// (خط الرسم أعرض قليلاً من خط الأصل) تبدأ الخانة بعده، فلا تتراكب القيمة على العنوان.
  (double, double) fieldSpan(FField e, List<FE> els) {
    var xr = X(e.x);
    var xl = X(e.x - e.w);
    final cy = e.y + e.size * 0.6;
    double? leftNeighbor; // الحافة اليمنى لأقرب نص على يسار الخانة
    for (final o in els) {
      if (o is! FText || o.w != null || o.align != FAlign.right) continue;
      if ((o.y + o.size * 0.6 - cy).abs() > math.max(o.size, e.size) * 0.55) continue;
      final tr = X(o.x);
      final tl = tr - para(o.text, o.size, bold: o.bold).maxIntrinsicWidth;
      if (tr >= xr - D(2)) {
        if (tl < xr && tl > xl) xr = tl - D(4);
      } else if (leftNeighbor == null || tr > leftNeighbor) {
        leftNeighbor = tr;
      }
    }
    // لو ضاقت الخانة بإزاحتها: تمتد يساراً في الفراغ حتى النص التالي
    final shift = X(e.x) - xr;
    if (shift > 0) {
      final limit = leftNeighbor == null ? xl - shift : math.max(leftNeighbor + D(6), xl - shift);
      xl = math.min(xl, limit);
    }
    return (xr, xl);
  }

  /// حجم الخط ووزنه للقيمة: مثل أقرب نص مطبوع على نفس السطر (عنوان الخانة).
  (double, bool) valueStyle(FField e, List<FE> els) {
    if (e.own) return (e.size, false);
    if (e.bold) return (e.size, true);
    double? best;
    var res = (e.size, false);
    final cy = e.y + e.size * 0.6;
    for (final o in els) {
      final (ox, oy, osz, ob) = switch (o) {
        FText() when o.w == null => (o.x, o.y, o.size, o.bold),
        FLabeled() => (o.x, o.y, o.size, o.bold),
        _ => (double.nan, 0.0, 0.0, false),
      };
      if (ox.isNaN) continue;
      final oc = oy + osz * 0.6;
      if ((oc - cy).abs() > math.max(osz, e.size) * 0.55) continue;
      final dx = (ox - e.x).abs() < (ox - (e.x - e.w)).abs() ? (ox - e.x).abs() : (ox - (e.x - e.w)).abs();
      if (best == null || dx < best) {
        best = dx;
        res = (osz, ob);
      }
    }
    return res;
  }

  /// خطوط النقط التي يغطيها كلام مكتوب (1.24: لا نقط في سطر فيه كلام). الفارغة تبقى نقطاً.
  Set<FE> filledLines(List<FE> els) {
    final out = <FE>{};
    final lines = <(FE, double, double, double)>[]; // العنصر، y، يمين، يسار (بكسل الأصل)
    for (final e in els) {
      if (e is FDots) lines.add((e, e.y, math.max(e.x1, e.x2), math.min(e.x1, e.x2)));
      if (e is FLineE && e.style == FLine.dotted && (e.y1 - e.y2).abs() <= 1) {
        lines.add((e, e.y1, math.max(e.x1, e.x2), math.min(e.x1, e.x2)));
      }
    }
    for (final f in els.whereType<FField>()) {
      final v = formValueText(values, f.key, words: f.words);
      if (v.isEmpty) continue;
      final rows = math.max(1, f.lines);
      final h = (f.lineGap > 0 ? f.lineGap : f.size * 1.35) * rows;
      final under = lines
          .where((ln) => ln.$2 >= f.y - 2 + (def.dense && rows > 1 && f.lineGap > 0 ? f.lineGap * 0.3 + 2 : 0) && ln.$2 <= f.y + h + 5)
          .where((ln) => math.min(ln.$3, f.x) - math.max(ln.$4, f.x - f.w) > f.w * 0.3)
          .toList()
        ..sort((a, b) => a.$2.compareTo(b.$2));
      var k = under.length;
      if (rows > 1 && under.length > 1) {
        // سطور الكلام فقط؛ السطور الباقية الفارغة تبقى نقطاً
        final (vs, vb) = valueStyle(f, els);
        final w = math.max(1.0, D(f.w));
        // كل سطر جديد كتبه المستخدم (Enter) يبدأ على سطر نقط جديد
        k = math.min(under.length, [for (final p in v.split('\n')) math.max(1, (para(p, vs, bold: vb).maxIntrinsicWidth / (w * 0.97)).ceil())].fold(0, (a, b) => a + b));
      }
      for (final ln in under.take(k)) {
        out.add(ln.$1);
      }
    }
    return out;
  }

  void paintPage(List<FE> els) {
    final white = Paint()..color = const Color(0xFFFFFFFF);
    c.drawRect(Rect.fromLTWH(0, 0, m.pageW * k, m.pageH * k), white);
    for (final e in els.whereType<FTint>()) {
      final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h));
      if (e.fill != null) c.drawRect(r, Paint()..color = formColor(e.fill)!);
      if (e.width > 0) c.drawRect(r, stroke(e.width, color: formColor(e.color)));
    }
    // الإطارات والظلال أولاً حتى لا تغطي النص
    for (final e in els) {
      if (e is FRect) _rect(e);
    }
    for (final e in els.whereType<FShade>()) {
      c.drawRect(Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), m.span(e.y, e.h) * k), Paint()..color = Color.fromARGB(255, e.gray, e.gray, e.gray));
      for (final r in els.whereType<FRect>()) {
        // الإطار نفسه يُعاد فوق التظليل
        if (r.width > 0 && r.radius == 0 && r.style == FLine.solid && r.x <= e.x + 2 && r.y <= e.y + 2 && r.x + r.w >= e.x + e.w - 2 && r.y + r.h >= e.y + e.h - 2) {
          c.drawRect(Rect.fromLTWH(X(r.x), Y(r.y), D(r.w), m.span(r.y, r.h) * k), stroke(r.width));
        }
      }
    }
    final hidden = filledLines(els);
    for (final e in els) {
      if (hidden.contains(e)) continue;
      switch (e) {
        case FRect():
          break;
        case FText() when !fshow(e.showIf, values, (v, k) => formValueText(v, k)):
          break;
        case FText():
          drawText(
            e.text,
            X(e.x),
            Y(e.y),
            e.size,
            bold: e.bold,
            underline: e.underline,
            align: e.align,
            width: e.w == null ? null : D(e.w!),
            height: e.lineH,
            color: e.gray ? const Color(0xFF333333) : formColor(e.color),
          );
        case FLabeled():
          final (lw, base) = drawText(
            e.label,
            X(e.x),
            Y(e.y),
            e.size,
            bold: e.bold,
          );
          final vStart = X(e.x) - lw - D(e.gap);
          final xEnd = X(e.xEnd);
          final v = formValueText(values, e.key, words: e.words);
          if (v.isEmpty) {
            if (e.dots && vStart > xEnd) dots(vStart, xEnd, base);
          } else {
            // 1.24 (قراره): الكلام يحل محل النقط، ملاصقاً للعنوان من اليمين؛ لا نقط في سطر فيه كلام
            drawValue(
              v,
              vStart - D(3),
              Y(e.y),
              vStart - xEnd - D(6),
              e.vsize ?? e.size,
              bold: e.bold,
              align: FAlign.right,
              tag: e,
            );
          }
          if (e.tail.isNotEmpty)
            drawText(e.tail, X(e.xEnd) - D(1), Y(e.y), e.size);
        case FField():
          final v = formValueText(values, e.key, words: e.words);
          final (xr, xl) = fieldSpan(e, els);
          if (v.isEmpty) {
            // «/ / ٢٠م» المطبوعة في جملة عريضة عريضة مثلها (نماذج الموسوعة)
            final eb = def.dense && e.kind == FKind.date && !e.own && e.empty.contains('/') && valueStyle(e, els).$2;
            if (e.empty.isNotEmpty) drawText(e.empty, xr, Y(e.y), e.emptySize ?? e.size, bold: eb);
            break;
          }
          final (vs, vb) = valueStyle(e, els);
          if (def.amountWords.any((w) => w.key == e.key)) {
            // السطر الأول على سطر الجملة، والثاني تحته في مساحته الثابتة ([wordsWarp])
            final f = formWordLines(v, D(vs), xr - xl, bold: vb, font: style.font);
            final mid = f.lines.length == 1 && def.amountWords.any((w) => w.key == e.key && w.boxed) ? D(vs) * kWordsSize * kWordsPitch / 2 : 0.0;
            for (final (i, t) in f.lines.indexed) {
              drawText(t, xr, Y(e.y) + mid + D(e.size) * 0.976 + i * f.pitch - f.size * 0.976, f.size / D(1), bold: vb, color: style.valueInk);
            }
            break;
          }
          if (e.fit) {
            final f = formFitLine(v, D(vs), xr - xl, lines: 2, rowH: D(e.lineGap), bold: vb, font: style.font);
            final mid = Y(e.y) + D(e.size) * 0.65;
            for (final (i, t) in f.lines.indexed) {
              // سطر واحد: على سطر الجملة نفسه؛ سطران: يتوسطان الصف
              final base = f.lines.length == 1 ? mid + D(e.size) * 0.326 - (D(e.size) - f.size) * 0.1 : mid + f.size * 0.326 + (i - 0.5) * f.pitch;
              final wl = para(t, f.size / D(1), bold: vb).maxIntrinsicWidth;
              drawText(t, e.centerValue ? (xr + xl) / 2 + wl / 2 : xr, base - f.size * 0.976, f.size / D(1), bold: vb, color: style.valueInk);
            }
            break;
          }
          drawValue(
            v,
            xr,
            Y(e.y) - D(vs - e.size) * 0.5,
            xr - xl,
            vs,
            lines: e.lines,
            lineGap: e.lineGap,
            align: e.centerValue ? FAlign.center : FAlign.right,
            bold: vb,
            tag: e,
          );
        case FDots():
          dots(X(e.x1), X(e.x2), Y(e.y), step: e.step, r: e.r);
        case FLineE():
          _line(Offset(X(e.x1), Y(e.y1)), Offset(X(e.x2), Y(e.y2)), e.width, e.style, color: formColor(e.color));
        case FCross():
          c.drawLine(Offset(X(e.x), Y(e.y)), Offset(X(e.x + e.w), Y(e.y + e.h)), stroke(e.width));
          c.drawLine(Offset(X(e.x + e.w), Y(e.y)), Offset(X(e.x), Y(e.y + e.h)), stroke(e.width));
        case FPill():
          final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h));
          final rr = def.dense && !e.round ? RRect.fromRectXY(r, r.width / 2, r.height / 2) : RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
          c.drawRRect(rr, e.fill == null ? white : (Paint()..color = formColor(e.fill)!));
          if (e.width > 0) c.drawRRect(rr, stroke(e.width, color: formColor(e.color)));
          final p = para(e.text, e.size, bold: true);
          c.drawParagraph(
            p,
            Offset(r.center.dx - p.width / 2, r.center.dy - p.height / 2),
          );
        case FMark():
          final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.d), D(e.h ?? e.d));
          if (e.width <= 0) {
            // علامة بلا إطار (خانة جدول): تُرسم العلامة وحدها عند الاختيار.
          } else if (e.square) {
            c.drawRect(r, white);
            if (e.rounded) {
              c.drawRRect(
                RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.3)),
                stroke(e.width),
              );
            } else {
              c.drawRect(r, stroke(e.width));
            }
          } else {
            c.drawOval(r, white);
            c.drawOval(r, stroke(e.width));
          }
          if (e.key.isNotEmpty && fmarked(values, e.key, e.option)) {
            if (e.square) {
              final q = Rect.fromCenter(
                center: r.center,
                width: math.min(r.width, r.height),
                height: math.min(r.width, r.height),
              );
              final path = Path()
                ..moveTo(q.left + q.width * 0.2, q.top + q.height * 0.52)
                ..lineTo(q.left + q.width * 0.42, q.top + q.height * 0.75)
                ..lineTo(q.left + q.width * 0.82, q.top + q.height * 0.24);
              c.drawPath(
                path,
                stroke(math.min(e.d, e.h ?? e.d) * 0.14, color: style.valueInk)
                  ..strokeCap = StrokeCap.round
                  ..strokeJoin = StrokeJoin.round,
              );
            } else {
              c.drawOval(
                r.deflate(r.width * 0.24),
                Paint()..color = style.valueInk,
              );
            }
          }
        case FSlots():
          _slots(e);
        case FArrow():
          final a = Offset(X(e.x), Y(e.y)), t = Offset(X(e.x + e.w), Y(e.y + e.h / 2)), b2 = Offset(X(e.x), Y(e.y + e.h)), n = Offset(X(e.x + e.w * 0.32), Y(e.y + e.h / 2));
          c.drawPath(Path()..addPolygon([a, t, b2, n], true), stroke(0.8));
          c.drawPath(Path()..addPolygon([n, t, b2], true), Paint()..color = const Color(0xFF000000));
        case FEmblem():
          final img = style.emblem;
          if (img == null) break;
          c.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(X(e.x), Y(e.y), D(e.d), D(e.d)),
            Paint()..filterQuality = FilterQuality.high,
          );
        case FRibbon():
          for (final l in ribbonLines(e.w, e.h)) {
            c.drawPath(Path()..addPolygon([for (final (a, b) in l) Offset(X(e.x + a), Y(e.y + b))], false), stroke(e.width));
          }
        case FOrnament():
          _ornament(e);
        case FFlow():
          break; // يُرسم في layoutFlow
        default:
          break;
      }
    }
  }

  void _ornament(FOrnament e) {
    if (e.lines.isNotEmpty) {
      for (final (x1, y1, x2, y2, w) in e.lines) {
        c.drawLine(Offset(X(x1), Y(y1)), Offset(X(x2), Y(y2)), stroke(w)..strokeCap = StrokeCap.square);
      }
      return;
    }
    final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h)), b = D(e.band);
    if (e.wave) {
      c.drawDRRect(RRect.fromRectAndRadius(r, Radius.zero), RRect.fromRectAndRadius(r.deflate(b), Radius.zero), Paint()..color = style.ink);
      for (final at in kWaveRules) {
        c.drawRect(r.deflate(b * at), stroke(e.band * 0.035, color: const Color(0xFFFFFFFF)));
      }
      for (final p in wavePolys(e.w, e.h, e.band)) {
        c.drawPath(Path()..addPolygon([for (final (a, q) in p) Offset(r.left + D(a), r.top + D(q))], true), Paint()..color = const Color(kWaveColor));
      }
      return;
    }
    c.drawDRRect(RRect.fromRectAndRadius(r, Radius.zero), RRect.fromRectAndRadius(r.deflate(b), Radius.zero), Paint()..color = style.ink);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = b * 0.085
      ..color = const Color(0xFFFFFFFF);
    for (final (cx, cy) in ornamentCenters(e.w, e.h, e.band)) {
      final o = Offset(r.left + D(cx), r.top + D(cy));
      final path = Path();
      for (var i = 0; i <= 60; i++) {
        final t = i / 60 * ornamentTurns * 2 * math.pi;
        final q = b * (0.06 + 0.36 * i / 60);
        final pt = o + Offset(math.cos(t), math.sin(t)) * q;
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path, p);
    }
  }

  void _line(Offset a, Offset b, double w, FLine st, {Color? color}) {
    final p = stroke(w, color: color);
    if (st == FLine.solid) {
      c.drawLine(a, b, p);
      return;
    }
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    final dash = st == FLine.dashed ? D(10) : (st == FLine.grid ? D(0.1) : D(1.4));
    final gap = st == FLine.dashed ? D(7) : (st == FLine.grid ? D(2.1) : D(3));
    if (st == FLine.dotted || st == FLine.grid) p.strokeCap = StrokeCap.round;
    for (var t = 0.0; t < len; t += dash + gap) {
      c.drawLine(a + dir * t, a + dir * math.min(len, t + dash), p);
    }
  }

  void _rect(FRect e) {
    if (e.comb.isNotEmpty) {
      if (e.fill != null) c.drawRect(Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h)), Paint()..color = formColor(e.fill)!);
      for (final (x1, y1, x2, y2, w) in combLines(e)) {
        c.drawLine(Offset(X(e.x + x1), Y(e.y + y1)), Offset(X(e.x + x2), Y(e.y + y2)), stroke(w, color: formColor(e.color))..strokeCap = StrokeCap.square);
      }
      return;
    }
    final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), m.span(e.y, e.h) * k);
    if (e.width <= 0) {
      // إطار بلا حدود: يجمع عناصره في Word، ويُلوَّن لو له تعبئة
      if (e.fill != null) c.drawRect(r, Paint()..color = formColor(e.fill)!);
      return;
    }
    if (e.shadow > 0) {
      final sh = D(e.shadow);
      final g = Paint()..color = const Color(0xFFB4B4B4);
      c.drawRect(Rect.fromLTWH(r.right, r.top + sh, sh, r.height), g);
      c.drawRect(Rect.fromLTWH(r.left + sh, r.bottom, r.width, sh), g);
    }
    if (!e.pdfOnly) c.drawRect(r, Paint()..color = formColor(e.fill) ?? const Color(0xFFFFFFFF));
    if (e.openTop) {
      c.drawPath(Path()..addPolygon([r.topLeft, r.bottomLeft, r.bottomRight, r.topRight], false), stroke(e.width, color: formColor(e.color)));
      return;
    }
    if (e.radius > 0) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(D(e.radius))),
        stroke(e.width, color: formColor(e.color)),
      );
    } else if (e.style != FLine.solid) {
      for (final (a, b) in [
        (r.topLeft, r.topRight),
        (r.topRight, r.bottomRight),
        (r.bottomRight, r.bottomLeft),
        (r.bottomLeft, r.topLeft),
      ]) {
        _line(a, b, e.width, e.style, color: formColor(e.color));
      }
    } else {
      c.drawRect(r, stroke(e.width, color: formColor(e.color)));
    }
  }

  void _slots(FSlots e) {
    final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h));
    if (e.box) {
      c.drawRect(r, Paint()..color = const Color(0xFFFFFFFF));
      c.drawRect(r, stroke(1.1));
    }
    final at = e.sepAt ?? [for (var i = 1; i < e.parts; i++) i / e.parts];
    final v = fv(values, e.key);
    final parts = slotParts(v, e.kind, e.parts);
    final hasV = parts.any((p) => p.isNotEmpty);
    if (!hasV && e.placeholder.isNotEmpty) {
      final p = para(e.placeholder, e.sepSize ?? e.size);
      c.drawParagraph(p, Offset(r.center.dx - p.width / 2, r.center.dy - p.height / 2));
      return;
    }
    // الفواصل
    for (final a in at) {
      final x = r.right - r.width * a;
      final p = para(e.sep, e.sepSize ?? e.size);
      c.drawParagraph(
        p,
        Offset(x - p.width / 2, r.center.dy - p.height / 2),
      );
    }
    if (!hasV) return;
    final edges = [0.0, ...at, 1.0];
    for (var i = 0; i < parts.length && i < edges.length - 1; i++) {
      // الأجزاء من اليمين لليسار للتاريخ، ومن اليسار لليمين للأرقام
      final idx = e.kind == FKind.date ? i : parts.length - 1 - i;
      final t = parts[idx];
      if (t.isEmpty) continue;
      final xr = r.right - r.width * edges[i];
      final xl = r.right - r.width * edges[i + 1];
      final p = para(t, e.size, color: style.valueInk);
      final pw0 = math.min(p.maxIntrinsicWidth, xr - xl);
      c.drawParagraph(
        p,
        Offset((xr + xl) / 2 - pw0 / 2, r.center.dy - p.height / 2),
      );
    }
  }
}

/// خطوط الخانة المشطية ([FRect.comb]) من ركنها الأيسر الأعلى: القاعدة والجانبان ثم الفواصل، وسُمك كل خط.
List<(double, double, double, double, double)> combLines(FRect e) => [
  (0, e.h, e.w, e.h, e.width),
  (0, 0, 0, e.h, e.width),
  (e.w, 0, e.w, e.h, e.width),
  for (final (x, tall) in e.comb) (x, tall ? 0 : e.h * 0.5, x, e.h, tall ? e.width : e.width * 0.6),
];

/// خطوط شريط الزينة [FRibbon] من ركنه الأيسر الأعلى: الوسط ثم الطيتان ثم الطرفان المشقوقان.
List<List<(double, double)>> ribbonLines(double w, double h) => [
  [(w * .25, h * .82), (w * .25, 0), (w * .75, 0), (w * .75, h * .82), (w * .25, h * .82)],
  for (final m in const [false, true])
    for (final l in const [
      [(.25, .2), (.0, .2), (.12, .6), (.0, 1.0), (.37, 1.0), (.37, .82)],
      [(.25, .82), (.37, 1.0)],
    ])
      [for (final (a, b) in l) ((m ? 1 - a : a) * w, b * h)],
];

/// الإطار المتموج ([FOrnament.wave]): لون الشريط، وموضعا الخطين الأبيضين نسبة من عرض الإطار.
const kWaveColor = 0xFFFFFFFF; // أبيض: كل النماذج أبيض وأسود (قراره 2026-12-24 19:40)
const kWaveRules = [0.19, 0.94];

/// مضلعات الشريط المتموج من ركن الإطار الأيسر الأعلى: موجة لكل خطوة على الأضلاع الأربعة، وقطعة في كل ركن.
List<List<(double, double)>> wavePolys(double w, double h, double band) {
  // مقيسة على الأصل: إطار عرضه 11.8 وخطوته 19.1
  const tile = [(.0, 7.4), (.28, 3.8), (.46, 3.0), (.66, 3.8), (.78, 5.0), (.93, 6.8), (1.0, 7.5), (1.0, 8.4), (.78, 8.6), (.61, 7.9), (.45, 6.3), (.35, 5.5), (.25, 5.8), (.09, 7.9), (.0, 8.7)];
  const corner = [(6.7, 15.9), (3.9, 10.8), (3.3, 7.4), (4.6, 4.7), (7.3, 3.7), (9.0, 3.7), (11.1, 3.7), (12.8, 5.0), (14.1, 6.4), (15.8, 7.4), (15.8, 8.4), (12.4, 7.4), (11.1, 6.4), (8.7, 6.4), (7.3, 7.4), (6.3, 9.1), (6.3, 11.5), (7.7, 13.9), (8.4, 15.9)];
  final k = band / 11.8, c0 = 15.8 * k;
  final out = <List<(double, double)>>[];
  final nx = ((w - 2 * c0) / (19.1 * k)).round(), ny = ((h - 2 * c0) / (19.1 * k)).round();
  final sx = (w - 2 * c0) / nx, sy = (h - 2 * c0) / ny;
  for (var i = 0; i < nx; i++) {
    out.add([for (final (a, d) in tile) (c0 + (i + a) * sx, d * k)]);
    out.add([for (final (a, d) in tile) (c0 + (i + a) * sx, h - d * k)]);
  }
  for (var i = 0; i < ny; i++) {
    out.add([for (final (a, d) in tile) (d * k, c0 + (i + 1 - a) * sy)]);
    out.add([for (final (a, d) in tile) (w - d * k, c0 + (i + 1 - a) * sy)]);
  }
  for (final (l, t) in const [(true, true), (true, false), (false, true), (false, false)]) {
    out.add([for (final (a, b) in corner) (l ? a * k : w - a * k, t ? b * k : h - b * k)]);
  }
  return out;
}

/// عدد لفات حلزون الإطار المزخرف.
const ornamentTurns = 2.6;

/// مراكز حلزونات [FOrnament] بوحدات الأصل من ركنه الأيسر الأعلى.
List<(double, double)> ornamentCenters(double w, double h, double band) {
  final nx = (w / band).round(), ny = (h / band).round();
  return [
    for (var i = 0; i < nx; i++) ...[((i + 0.5) * w / nx, band / 2), ((i + 0.5) * w / nx, h - band / 2)],
    for (var i = 1; i < ny - 1; i++) ...[(band / 2, (i + 0.5) * h / ny), (w - band / 2, (i + 0.5) * h / ny)],
  ];
}

/// تقسيم قيمة على خانات: رقم التسجيل 3 مجموعات، والتاريخ يوم/شهر/سنة.
List<String> slotParts(String v, FKind kind, int parts) {
  final t = toLatinDigits(v).trim();
  if (t.isEmpty) return List.filled(parts, '');
  if (kind == FKind.date) {
    final d = t.split(RegExp(r'[/\-.\s]+')).where((x) => x.isNotEmpty).toList();
    // يُكتب سنة/شهر/يوم أو يوم/شهر/سنة: نرتبها يوم، شهر، سنة
    if (d.length == 3 && d[0].length == 4) return [d[2], d[1], d[0]];
    while (d.length < parts) {
      d.add('');
    }
    return d.take(parts).toList();
  }
  final digits = t.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 9 && parts == 3)
    return [digits.substring(0, 3), digits.substring(3, 6), digits.substring(6)];
  final out = t.split(RegExp(r'[/\-\s]+')).where((x) => x.isNotEmpty).toList();
  if (out.length == parts) return out;
  return [t, ...List.filled(parts - 1, '')];
}

String toLatinDigits(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v;
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  return t;
}

// ---------------- المنطقة المتدفقة (صحيفة الطعن) ----------------

/// ضغط المنطقة المتدفقة (1.3): صحيفة الطعن صفحة واحدة كالأصل، فإن زاد المكتوب قليلاً ضاقت
/// الفواصل ثم السطور ثم الخط بالتدريج حتى يتسع. [t] من 0 (المقاس الأصلي) إلى 1 (أقصى ضغط مقروء).
class FlowTight {
  const FlowTight(this.t);
  final double t;
  double get gap => 1 - 0.6 * t;
  double get line => 1.45 - 0.22 * t;
  double get row => 1.5 - 0.24 * t;
  double get font => 1 - 0.1 * t;
}

/// أقل ضغط تبقى معه المنطقة في صفحتها؛ وما لا يتسع بأقصى ضغط يعود لمقاسه الأصلي ويتابع في صفحة تالية.
FlowTight flowTight(FormDef def, int page, FFlow f, FValues values, {String font = 'IBMPlexSansArabic'}) => _flowTight(_Painter(def, values, FormStyle(font: font), 1, page), f, values);

FlowTight _flowTight(_Painter P, FFlow f, FValues values) {
  final width = P.X(f.x1) - P.X(f.x2), room = P.Y(P.m.crop[3]) - P.D(40) - P.Y(f.y);
  for (var i = 0; i <= 20; i++) {
    final k = FlowTight(i / 20);
    if (_flowHeight(P, f.blocks, values, width, k) <= room) return k;
  }
  return const FlowTight(0);
}

double _flowHeight(_Painter P, Iterable<FBlock> blocks, FValues values, double width, FlowTight k) {
  var h = 0.0;
  for (final b in blocks) {
    final t = flowBlockText(b, values);
    if (t == null) continue;
    h += P.D(b.before) * k.gap;
    if (b.rule) {
      h += P.D(6);
    } else if (b.pairs.isNotEmpty) {
      h += P.D(b.size) * k.font * k.row;
    } else {
      h += flowTextHeight(P.para(t, b.size * k.font, bold: b.bold, width: width - P.D(b.indent) - (b.bullet ? P.D(22) : 0), height: k.line).height, P.D(1), b);
    }
  }
  return h;
}

/// ارتفاع فقرة: خانة السطور المطبوعة [FBlock.rows] لا تقل عن مساحة سطورها. [d] نقطة لكل بكسل أصل.
double flowTextHeight(double h, double d, FBlock b) => math.max(h, b.rows * b.rowGap * d);

/// ارتفاع خانة نص حر كما يرسمها PDF (بالنقاط)، ليترك Word تحتها نفس الفراغ.
double flowFreeHeight(FormDef def, int page, FFlow f, FBlock b, FValues values, FlowTight k, {String font = 'IBMPlexSansArabic'}) {
  final P = _Painter(def, values, FormStyle(font: font), 1, page);
  return P.para(fv(values, b.key), b.size * k.font, bold: b.bold, width: P.X(f.x1) - P.X(f.x2) - P.D(b.indent), height: k.line).height;
}

/// كتلة التوقيع كاملة (الختام ثم سطور الاسم والصفة والتوقيع): لا تنقسم بين صفحتين.
/// ترجع فقراتها إن كانت [b] أولها، وإلا فارغة.
List<FBlock> flowSignBlocks(FFlow f, FBlock b) {
  final i = f.blocks.indexOf(b), n = f.blocks.length;
  if (i < 1 || b.pairs.isNotEmpty || b.rule || b.underline || b.key.isNotEmpty || b.align != FAlign.center) return const [];
  var j = i + 1;
  while (j < n && f.blocks[j].pairs.isNotEmpty) {
    j++;
  }
  return j == i + 1 ? const [] : f.blocks.sublist(i, j);
}

/// يرسم الفقرات المتدفقة ويعيد عدد الصفحات المستخدمة (الأولى + المتابعة).
/// [newPage] يُستدعى لبدء صفحة جديدة ويعيد Canvas جديداً.
void _paintFlow(
  _Painter P,
  FFlow f,
  FValues values,
  ui.Canvas Function() newPage,
) {
  final left = P.X(f.x2), right = P.X(f.x1);
  final width = right - left;
  final bottom = P.Y(P.m.crop[3]) - P.D(40);
  final topNext = P.Y(P.m.crop[1]) + P.D(70);
  var y = P.Y(f.y);
  final k = _flowTight(P, f, values);
  for (final b in f.blocks) {
    final lines = flowBlockText(b, values);
    if (lines == null) continue;
    final size = b.size * k.font;
    y += P.D(b.before) * k.gap;
    final sign = flowSignBlocks(f, b);
    if (sign.isNotEmpty && y > topNext + P.D(1) && y - P.D(b.before) * k.gap + _flowHeight(P, sign, values, width, k) > bottom) {
      P.c = newPage();
      y = topNext;
    }
    if (b.rule) {
      if (y + P.D(8) > bottom) {
        P.c = newPage();
        y = topNext;
      }
      if (b.dash > 0) {
        final w = width * b.dash, x0 = left + (width - w) / 2;
        for (var x = x0; x < x0 + w; x += P.D(10)) {
          P.c.drawLine(Offset(x, y), Offset(x + P.D(6.5), y), P.stroke(1.8));
        }
      } else {
        P.c.drawLine(Offset(left - P.D(40), y), Offset(right + P.D(40), y), P.stroke(1.4));
      }
      y += P.D(6);
      continue;
    }
    if (b.rows > 0 && lines.isEmpty) {
      for (var i = 0; i < b.rows; i++) {
        P.dots(right, left, y + P.D(b.rowGap) * (i + .55), step: 4, r: .75);
      }
      y += P.D(b.rowGap) * b.rows;
      continue;
    }
    final freeTop = y;
    var broke = false;
    if (b.pairs.isNotEmpty) {
      // سطر عناوين وقيم
      final h = P.D(size) * k.row;
      if (y + h > bottom) {
        P.c = newPage();
        y = topNext;
      }
      for (final pr in b.pairs) {
        final x = right - width * pr.at;
        final (lw, base) = P.drawText(pr.label, x, y, size, bold: b.bold);
        final v = formValueText(values, pr.key, words: pr.words);
        // حتى بداية الزوج التالي
        final nextAt = b.pairs
            .map((q) => q.at)
            .where((a) => a > pr.at)
            .fold<double>(1.0, math.min);
        if (P.def.dense) {
          if (v.isEmpty && pr.dots) P.dots(x - lw - P.D(6), left, y + P.D(size) * 1.2, step: 4.2, r: .78);
        } else if (v.isEmpty) {
          // 1.29 (قوالب السايح): الخانة الفارغة نقط حتى الزوج التالي
          final x0 = x - lw - P.D(6);
          final x1 = (right - width * nextAt) + P.D(kPairGap);
          if (x0 - x1 > P.D(20)) P.dots(x0, x1, base);
        }
        if (v.isNotEmpty) {
          final avail = (x - lw - P.D(6)) - (right - width * nextAt) - P.D(P.def.dense ? 8 : kPairGap);
          P.drawValue(
            v,
            x - lw - P.D(6),
            y,
            avail,
            size,
            align: FAlign.right,
            bold: b.bold,
            tag: pr,
          );
        }
      }
      y += h;
      continue;
    }
    // 1.26: عنوان قسم (مسطّر) لا يبقى وحده آخر الصفحة: إن لم يتسع بعده أول سطرين من
    // نص القسم يبدأ هو صفحة جديدة.
    if (b.underline && b.text.isNotEmpty) {
      final i = f.blocks.indexOf(b);
      final head = P.para(lines, size, bold: b.bold, width: width, height: k.line);
      var need = head.height;
      for (final nb in f.blocks.skip(i + 1)) {
        final nl = flowBlockText(nb, values);
        if (nl == null) continue;
        if (nb.pairs.isNotEmpty || nb.rule) break;
        final np = P.para(nl, nb.size * k.font, bold: nb.bold, width: width - P.D(nb.indent), height: k.line);
        final m = np.computeLineMetrics();
        need += P.D(nb.before) * k.gap + m.take(2).fold<double>(0, (a, x) => a + x.height);
        break;
      }
      if (y + need > bottom && y > topNext + P.D(1)) {
        P.c = newPage();
        y = topNext;
      }
    }
    final p = P.para(
      lines,
      size,
      bold: b.bold,
      width: width - P.D(b.indent) - (b.bullet ? P.D(22) : 0),
      align: b.align == FAlign.center
          ? TextAlign.center
          : (b.justify ? TextAlign.justify : TextAlign.right),
      height: k.line,
      color: b.key.isNotEmpty && b.text.isEmpty ? P.style.valueInk : null,
    );
    // قد تطول الفقرة عن الصفحة: نرسمها سطراً سطراً
    final metrics = p.computeLineMetrics();
    final xRight = right - P.D(b.indent);
    var drawnTop = 0.0;
    if (metrics.isEmpty) continue;
    double topOf(int i) => metrics[i].baseline - metrics[i].ascent;
    for (var i = 0; i < metrics.length; i++) {
      // السطر الأخير لا ينتقل وحده لصفحة جديدة: ينتقل معه الذي قبله
      final last = i == metrics.length - 2 ? i + 1 : i;
      final lineTop = topOf(i);
      if (y + (topOf(last) - drawnTop) + metrics[last].height > bottom) {
        // ارسم ما قبله وابدأ صفحة جديدة
        _drawSlice(P, p, xRight, y, drawnTop, lineTop, b);
        P.c = newPage();
        y = topNext;
        broke = true;
        drawnTop = lineTop;
      }
    }
    _drawSlice(P, p, xRight, y, drawnTop, p.height, b);
    if (b.bullet && metrics.isNotEmpty) {
      P.c.drawCircle(
        Offset(xRight - P.D(6), y + metrics.first.baseline - P.D(size) * 0.3),
        P.D(size) * 0.14,
        Paint()..color = P.style.ink,
      );
    }
    y += p.height - drawnTop;
    if (b.rows > 0 && !broke) y = math.max(y, math.min(freeTop + P.D(b.rowGap) * b.rows, math.max(y, bottom)));
  }
}

void _drawSlice(
  _Painter P,
  ui.Paragraph p,
  double xRight,
  double y,
  double from,
  double to,
  FBlock b,
) {
  final w = p.width;
  final left = xRight - w - (b.bullet ? P.D(22) : 0);
  P.c.save();
  // القص بين الصفحتين وحده؛ أول الفقرة وآخرها بلا قص حتى لا تضيع نقطة أو تنوين مع السطور الضيقة
  // وبداية التكملة بعد ذيول حروف السطر السابق
  final up = from <= 0 ? P.D(b.size) : -P.D(b.size) * 0.14, down = to >= p.height ? P.D(b.size) : 0.0;
  P.c.clipRect(Rect.fromLTRB(left - 4, y - up, left + w + 4 + (b.bullet ? P.D(22) : 0), y + to - from + down));
  P.c.drawParagraph(p, Offset(left, y - from));
  P.c.restore();
  if (b.underline) {
    final lm = p.computeLineMetrics();
    for (final l in lm) {
      if (l.baseline < from || l.baseline > to) continue;
      final base = y - from + l.baseline + P.D(b.size) * 0.18;
      final x0 = left + l.left;
      P.c.drawLine(
        Offset(x0, base),
        Offset(x0 + l.width, base),
        P.stroke(b.size * 0.07),
      );
    }
  }
}

/// نص الفقرة بعد استبدال {key}، أو null لو لا تُعرض.
String? flowBlockText(FBlock b, FValues v) {
  if (b.signer) return null;
  if (b.rule) return '';
  if (b.pairs.isNotEmpty) {
    if (b.onlyIfFilled && b.pairs.every((p) => fv(v, p.key).isEmpty))
      return null;
    return '';
  }
  if (b.key.isNotEmpty) {
    final t = fv(v, b.key);
    if (t.isEmpty && b.onlyIfFilled) return null;
    if (b.text.isEmpty) return t;
  }
  var miss = false;
  final out = b.text.replaceAllMapped(RegExp(r'\{(\w+)(!w)?\}'), (mm) {
    final t = formValueText(v, mm[1]!, words: mm[2] != null);
    if (t.isEmpty) miss = true;
    return t;
  });
  if (b.onlyIfFilled && miss) return null;
  return out;
}

/// صور الصفحات. [k] بكسل لكل نقطة (3 للطباعة، 1.6 للمعاينة).
Future<List<ui.Image>> renderForm(
  FormDef def,
  FValues raw,
  FormStyle style, {
  double k = 3,
}) async {
  def = def.expand?.call(raw) ?? def;
  final values = formPrepared(def, raw);
  final out = <ui.Image>[];
  for (final (pi, all) in def.pages.indexed) {
    final els = fshown(all, values);
    final wide = def.isLandscape(pi), w = ((wide ? kA4H : kA4W) * k).round(), h = ((wide ? kA4W : kA4H) * k).round();
    final P = _Painter(def, values, style, k, pi)..m.warp = wordsWarp(def, pi, font: style.font);
    final recs = <ui.PictureRecorder>[];
    ui.Canvas start() {
      final r = ui.PictureRecorder();
      recs.add(r);
      final c = ui.Canvas(r);
      c.drawRect(
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      return c;
    }

    P.c = start();
    P.paintPage(els);
    final logo = style.officeLogo;
    if (pi == 0 && logo != null) paintOfficeLogo(P.c, logo, officeLogoBox(def.id), k);
    for (final e in els.whereType<FFlow>()) {
      _paintFlow(P, e, values, start);
    }
    for (final r in recs) {
      out.add(await r.endRecording().toImage(w, h));
    }
  }
  return out;
}

/// 1.45: شعار المكتب في موضعه من الصفحة الأولى ([b] بنقاط A4، و[k] بكسل لكل نقطة).
void paintOfficeLogo(ui.Canvas c, ui.Image logo, LogoBox b, double k) {
  c.drawImageRect(
    logo,
    Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
    Rect.fromLTWH(b.x * k, b.y * k, b.w * k, b.h * k),
    Paint()..filterQuality = FilterQuality.high,
  );
}

/// 1.30: أحجام القيم كما يرسمها PDF (بالنسبة لحجم خط النموذج) لكل خانة، بلا رسم صور.
/// Word يكتب كل قيمة بنفس حجمها في PDF، فلا يصغّرها أكثر من المطبوع. [def] بعد [FormDef.expand].
Map<Object, double> formValueScales(FormDef def, FValues raw, {String font = 'IBMPlexSansArabic', double k = 3}) {
  final values = formPrepared(def, raw);
  final out = <Object, double>{};
  final style = FormStyle(font: font);
  for (final (pi, all) in def.pages.indexed) {
    final els = fshown(all, values);
    final P = _Painter(def, values, style, k, pi)
      ..m.warp = wordsWarp(def, pi, font: font)
      ..scales = out;
    ui.Canvas start() => ui.Canvas(ui.PictureRecorder());
    P.c = start();
    P.paintPage(els);
    for (final e in els.whereType<FFlow>()) {
      _paintFlow(P, e, values, start);
    }
  }
  return out;
}

Future<Uint8List> pngOf(ui.Image img) async =>
    (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

/// صفحات مرسومة ومتحقَّق منها (1.26): الصور للعرض، والبكسلات (RGBA) لبناء PDF.
class FormPages {
  FormPages(this.images, this.rgba, this.width, this.height, {this.repaired = false}) : sizes = [for (final i in images) (i.width, i.height)];
  final List<ui.Image> images;
  final bool repaired;
  final List<Uint8List> rgba;
  final int width, height;
  /// مقاس كل صفحة (الصفحات بالعرض في نموذج مختلط).
  final List<(int, int)> sizes;
  void dispose() {
    for (final i in images) {
      i.dispose();
    }
  }
}

/// تعذّر الحصول على رسم ثابت للصفحات بعد عدة محاولات.
class FormRenderException implements Exception {
  const FormRenderException();
  @override
  String toString() => 'تعذّر تجهيز صفحات الطلب، حاول مرة أخرى';
}

/// بصمة 64 بت لبكسلات صفحة (FNV-1a).
int formPixelPrint(Uint8List rgba) {
  final u = rgba.buffer.asUint32List(rgba.offsetInBytes, rgba.lengthInBytes ~/ 4);
  var h = 0xcbf29ce484222325;
  for (var i = 0; i < u.length; i++) {
    h = (h ^ u[i]) * 0x100000001b3;
  }
  return h;
}

/// عدد مرات الرسم في آخر نداء لـ[renderFormChecked] (للاختبار والقياس).
int lastFormRenderTries = 0;

/// رسم محمي (1.26): على الموبايل قد يخرج أول رسم بعد التشغيل ناقص الحروف (حروف مفقودة
/// أو كلمات مفرغة). لذلك تُرسم الصفحات مرة للإحماء، ثم تُرسم مرة بعد مرة (بينها فاصل قصير
/// حتى لا تقع الرسمتان في نفس اللحظة) حتى تتطابق رسمتان متتاليتان بكسلاً بكسلاً، فلا يُعرض
/// ولا يُحفظ إلا رسم ثابت. بعد [maxTries] بلا تطابق يُرمى [FormRenderException] بدل حفظ
/// صفحة مشكوك فيها. [FormPages.repaired] = ظهر رسم مختلف وتم تجاوزه (يُسجَّل للمتابعة).
Future<FormPages> renderFormChecked(
  FormDef def,
  FValues values,
  FormStyle style, {
  double k = 3,
  int maxTries = 5,
  Duration gap = const Duration(milliseconds: 60),
  Future<List<ui.Image>> Function(int attempt)? draw, // للاختبار: محاكاة رسم ناقص
}) async {
  final w = ((def.isLandscape(0) ? kA4H : kA4W) * k).round(), h = ((def.isLandscape(0) ? kA4W : kA4H) * k).round();
  var attempt = 0;
  Future<(List<ui.Image>, List<Uint8List>, List<int>)> once() async {
    final imgs = draw != null ? await draw(attempt++) : await renderForm(def, values, style, k: k);
    final data = <Uint8List>[];
    for (final im in imgs) {
      final b = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
      data.add(b!.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
    }
    return (imgs, data, [for (final d in data) formPixelPrint(d)]);
  }

  final warm = await once();
  for (final im in warm.$1) {
    im.dispose();
  }
  final seen = <List<int>>[warm.$3];
  List<int>? prev;
  for (var t = 1; t <= maxTries; t++) {
    lastFormRenderTries = t + 1;
    if (gap > Duration.zero) await Future<void>.delayed(gap);
    final (imgs, data, fps) = await once();
    if (prev != null && _sameList(prev, fps)) {
      final repaired = seen.any((x) => !_sameList(x, fps));
      return FormPages(imgs, data, w, h, repaired: repaired);
    }
    seen.add(fps);
    prev = fps;
    for (final im in imgs) {
      im.dispose();
    }
  }
  throw const FormRenderException();
}

bool _sameList(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// PDF بصفحات A4 مرسومة بدقة الطباعة، من رسم محمي، ويُبنى الملف في خيط منفصل.
Future<Uint8List> formPdf(
  FormDef def,
  FValues values,
  FormStyle style, {
  String title = '',
}) async {
  final pages = await renderFormChecked(def, values, style, k: 3);
  pages.dispose();
  return formPdfFromPages(pages, title.isEmpty ? def.title : title);
}

/// PDF من صفحات جاهزة (المعاينة تبنيه عند المشاركة أو الطباعة فقط).
Future<Uint8List> formPdfFromPages(FormPages pages, String title) => compute(
  _buildPdf,
  _PdfJob(title, pages.sizes, pages.rgba),
);

class _PdfJob {
  const _PdfJob(this.title, this.sizes, this.pages);
  final String title;
  final List<(int, int)> sizes;
  final List<Uint8List> pages;
}

Future<Uint8List> _buildPdf(_PdfJob j) {
  final doc = pw.Document(title: j.title);
  for (final (i, px) in j.pages.indexed) {
    final (w, h) = j.sizes[i];
    doc.addPage(
      pw.Page(
        pageFormat: w > h ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.RawImage(bytes: px, width: w, height: h), fit: pw.BoxFit.fill),
      ),
    );
  }
  return doc.save();
}


// ---------------- حدود الكتابة (1.24) ----------------

/// قاعدة الكتابة في خانة: أرقام فقط، كسر عشري، وحد ثابت (مثل 9 لرقم التسجيل و14 للرقم القومي).
class FInputRule {
  const FInputRule({this.digits = false, this.decimal = false, this.extra = '', this.fixedMax});
  final bool digits; // أرقام فقط
  final bool decimal; // يسمح بنقطة عشرية واحدة (المبالغ)
  final String extra; // رموز مسموحة مع الأرقام (مثل «/» في تليفون / فاكس)
  final int? fixedMax;
}

/// القيود المتعارف عليها (قراره 2026-12-23): رقم التسجيل 9 أرقام، الرقم القومي 14 رقماً،
/// وكل خانة رقمية أرقام فقط، ما عدا رقم التوكيل (أرقام ونص).
FInputRule inputRule(FInput i) {
  final k = i.key;
  if (k == 'poaNo' || k == 'poa') return const FInputRule();
  if (i.kind == FKind.regNo || k == 'regNo' || k.endsWith('RegNo') || k.endsWith('_regNo')) {
    return const FInputRule(digits: true, fixedMax: 9);
  }
  // 1.31: الرقم القومي للمفوض ومقدّم الطلب في نماذج الإيصال الإلكتروني كالرقم القومي
  if (k == 'nationalId' || k.endsWith('_nid') || k == 'delegateId' || k == 'signerId') return const FInputRule(digits: true, fixedMax: 14);
  // التليفون قبل «رقم»: خانة التليفون الرقمية (نماذج الموسوعة) بحد 11 كذلك
  if (k == 'phone' || k.endsWith('_phone') || k == 'delegatePhone' || k == 'signerPhone') return const FInputRule(digits: true, fixedMax: 11);
  if (i.kind == FKind.amount) return const FInputRule(digits: true, decimal: true);
  if (i.kind == FKind.number) return const FInputRule(digits: true);
  if (k == 'fax' || k == 'office_fax') return const FInputRule(digits: true, extra: ' /');
  if (k.endsWith('_day') || k.endsWith('_month')) return const FInputRule(digits: true, fixedMax: 2);
  if (k.endsWith('GradYear') || k.endsWith('_gradYear')) return const FInputRule(digits: true, fixedMax: 4);
  if (k == 'postalCode') return const FInputRule(digits: true, fixedMax: 5);
  if (i.kind == FKind.year) return const FInputRule(digits: true, fixedMax: 4);
  if (i.kind == FKind.dayMonth) return const FInputRule(digits: true, extra: '/', fixedMax: 5);
  if (k == 'employees' || k == 'vehicles') return const FInputRule(digits: true, fixedMax: 6);
  return const FInputRule();
}

const _mail = 'example.company.name@example.com';

/// أصغر خط مقروء لكلام مكتوب في صف ضيق (بالنقاط).
const kReadable = 5.5;

/// طول أكبر مبلغ يُكتب بالحروف: 999999999.99
const kAmountMax = 12;

/// أقصى عدد حروف لكل خانة: محسوب من المساحة المخصصة لها في النموذج وحجم خطها،
/// فلا يتجاوز المكتوب مكانه. الفقرات الحرة في المنطقة المتدفقة (متن الطعن) تتابع على صفحات فحدها كبير.
Map<String, int> formInputLimits(FormDef def, {String font = 'IBMPlexSansArabic'}) {
  final out = <String, int>{};
  final st = FormStyle(font: font);
  double avg(double sizePt, bool bold, bool digits) {
    const ar = 'شركة النموذج للتجارة والتوريدات العامة بالإسكندرية';
    const dg = '0123456789';
    final t = digits ? dg : ar;
    return formTextWidth(t, sizePt, bold: bold, font: font) / t.length;
  }

  final byKey = {for (final i in def.inputs) i.key: i};
  void put(String key, double availPt, double sizePt, bool bold, {int lines = 1}) {
    if (key.isEmpty || availPt <= 0) return;
    final input = byKey[key];
    final rule = input == null ? const FInputRule() : inputRule(input);
    final n = ((availPt * 0.96 / avg(sizePt, bold, rule.digits)).floor()) * lines;
    var lim = math.max(3, n);
    // 1.3: البريد حروف لاتينية أعرض، والعنوان الكامل أهم من حجم خطه: ما يسعه المكان بعد تصغير مقروء
    if (def.dense && (key == 'email' || key == 'office_email')) lim = math.min(50, (availPt * 0.96 / (formTextWidth(_mail, sizePt, bold: bold, font: font) / _mail.length * 0.62)).floor());
    // رقم التسجيل والرقم القومي بطولهما الكامل دائماً؛ التليفون بحد 11 أو مساحته أيهما أقل
    if (rule.fixedMax != null) lim = rule.fixedMax! == 9 || rule.fixedMax! == 14 ? rule.fixedMax! : math.min(lim, rule.fixedMax!);
    out[key] = out.containsKey(key) ? math.min(out[key]!, lim) : lim;
  }

  for (final (pi, els) in def.pages.indexed) {
    final P = _Painter(def, const {}, st, 1, pi);
    for (final e in els) {
      switch (e) {
        case FLabeled() when e.input:
          final lw = formTextWidth(e.label, P.D(e.size), bold: e.bold, font: font);
          final vStart = P.X(e.x) - lw - P.D(e.gap);
          put(e.key, vStart - P.X(e.xEnd) - P.D(6), P.D(e.vsize ?? e.size), e.bold);
        case FField() when (e.input || def.extraInputs.any((x) => x.key == e.key)) && e.kind != FKind.date && e.kind != FKind.choice && e.kind != FKind.multi && e.kind != FKind.dayMonth:
          final (xr, xl) = P.fieldSpan(e, els);
          final (vs, vb) = P.valueStyle(e, els);
          if (e.fit) {
            // سطران صغيران داخل الصف ([formFitLine])
            final pitch = math.min(P.D(e.lineGap) * 0.46, P.D(vs) * 0.95);
            final two = math.min(P.D(vs) * 0.86, pitch / 1.12) * 0.92;
            // 1.3: صف لا يسع سطرين مقروءين (أسماء الشركاء في التحصيل الجبري): الحد سطر واحد مقروء
            two < 5.4 ? put(e.key, (xr - xl) * 0.92, math.min(P.D(vs), kReadable), vb) : put(e.key, (xr - xl) * 0.92, two, vb, lines: 2);
          } else {
            put(e.key, xr - xl, P.D(vs), vb, lines: e.lines);
          }
          if (e.limit != null && out.containsKey(e.key)) out[e.key] = math.max(out[e.key]!, e.limit!);
          // قواعد السايح الثابتة تغلب حد الخانة الصريح: التسجيل 9، القومي 14، التليفون 11 أو مساحته
          if (out.containsKey(e.key) && byKey[e.key] != null) {
            if (inputRule(byKey[e.key]!).fixedMax case final fx?) out[e.key] = fx == 9 || fx == 14 ? fx : math.min(out[e.key]!, fx);
          }
        case FSlots() when e.key.isNotEmpty && e.kind == FKind.text:
          // 1.26: رقم الملف في نموذج 25 (خمس خانات): ما يسعه الإطار كله
          put(e.key, P.D(e.w) - P.D(6), P.D(e.size), false);
        case FFlow():
          final width = P.X(e.x1) - P.X(e.x2);
          for (final b in e.blocks) {
            for (final pr in b.pairs) {
              final x = P.X(e.x1) - width * pr.at;
              final lw = formTextWidth(pr.label, P.D(b.size), bold: b.bold, font: font);
              final nextAt = b.pairs.map((q) => q.at).where((a) => a > pr.at).fold<double>(1.0, math.min);
              final avail = (x - lw - P.D(6)) - (P.X(e.x1) - width * nextAt) - P.D(def.dense ? 8 : kPairGap);
              put(pr.key, avail, P.D(b.size), b.bold);
            }
            if (b.key.isNotEmpty && b.text.isEmpty) out[b.key] = b.limit;
            // خانة داخل جملة (مثل «عن الفترة : {period}»): ما يتبقى من سطرها بعد نصها الثابت
            final inline = RegExp(r'\{(\w+)(!w)?\}').allMatches(b.text).map((mm) => mm[1]!).toList();
            if (inline.isNotEmpty) {
              final fixed = b.text.replaceAll(RegExp(r'\{\w+(!w)?\}'), '');
              var rest = width - formTextWidth(fixed, P.D(b.size), bold: b.bold, font: font) - P.D(8);
              if (rest < width * 0.3) rest = width * 0.5;
              for (final k in inline) {
                put(k, rest / inline.length, P.D(b.size), b.bold);
              }
            }
          }
        default:
          break;
      }
    }
  }
  // مبلغ له «المبلغ بالحروف» (الموسوعة): حتى 999999999.99 مهما ضاقت نقطه؛ الزائد عن مكانه يصغر رقمه
  for (final w in def.amountWords) {
    if (out.containsKey(w.amountKey)) out[w.amountKey] = math.max(out[w.amountKey]!, kAmountMax);
  }
  // خانات مرسومة داخل نص (مثل {noticeDate}) أو مربعات أرقام: حدها الثابت إن وُجد
  for (final i in def.inputs) {
    final r = inputRule(i);
    if (!out.containsKey(i.key) && r.fixedMax != null) out[i.key] = r.fixedMax!;
    if (!out.containsKey(i.key) && i.limit != null) out[i.key] = i.limit!;
  }
  return out;
}

/// نهاية السنة المالية (يوم/شهر): اليوم السابق لبدايتها. 1/1 ← 31/12، 1/7 ← 30/6.
String fyEndOf(int day, int month) {
  final end = DateTime(2001, month, day - 1); // سنة غير كبيسة
  return '${end.day}/${end.month}';
}

/// خط القيمة (حجماً ووزناً) لخانة كما في الرسم، بالنقاط — يستخدمه Word ليطابق PDF.
(double, bool) formValueStyle(FormDef def, int page, FField e, List<FE> els, {String font = 'IBMPlexSansArabic'}) {
  final P = _Painter(def, const {}, FormStyle(font: font), 1, page);
  final (s, b) = P.valueStyle(e, els);
  return (P.D(s), b);
}

/// مساحة الخانة الفعلية (يمين، يسار) بالنقاط بعد تجنّب تراكبها على نص السطر.
(double, double) formFieldSpan(FormDef def, int page, FField e, List<FE> els, {String font = 'IBMPlexSansArabic'}) {
  final P = _Painter(def, const {}, FormStyle(font: font), 1, page);
  return P.fieldSpan(e, els);
}
