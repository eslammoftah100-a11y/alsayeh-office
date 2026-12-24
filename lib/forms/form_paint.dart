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

/// صفحة A4 بالنقاط.
const kA4W = 595.28;
const kA4H = 841.89;
/// المسافة بين نهاية قيمة الزوج وعنوان الزوج التالي في نفس السطر (ببكسل الأصل، 1.29).
const kPairGap = 24.0;

/// خط الرسم وشعار المصلحة؛ يمررهما التطبيق المضيف.
class FormStyle {
  const FormStyle({
    this.emblem,
    this.font = 'IBMPlexSansArabic',
    this.ink = const Color(0xFF111111),
    this.valueInk = const Color(0xFF111111),
  });
  final ui.Image? emblem; // null للقياس فقط
  final String font;
  final Color ink; // نص النموذج
  final Color valueInk; // ما يملؤه العضو (1.24: نفس لون النموذج)
}

/// تحويل إحداثيات الأصل إلى نقاط الصفحة.
class FMap {
  FMap(this.def, [int page = 0]) : crop = def.cropOf(page) {
    final w = crop[2] - crop[0], h = crop[3] - crop[1];
    s = kA4W / w;
    oy = math.max(0, (kA4H - h * s) / 2);
  }
  final FormDef def;
  final List<double> crop;
  late final double s; // نقاط لكل بكسل أصل
  late final double oy;
  double x(double v) => (v - crop[0]) * s;
  double y(double v) => oy + (v - crop[1]) * s;
  double d(double v) => v * s;
}

ui.Paragraph formPara(
  String text, {
  required String font,
  required double size,
  bool bold = false,
  Color color = const Color(0xFF111111),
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
        if (p.maxIntrinsicWidth <= w || i == 11) {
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
          .where((ln) => ln.$2 >= f.y - 2 && ln.$2 <= f.y + h + 5)
          .where((ln) => math.min(ln.$3, f.x) - math.max(ln.$4, f.x - f.w) > f.w * 0.3)
          .toList()
        ..sort((a, b) => a.$2.compareTo(b.$2));
      var k = under.length;
      if (rows > 1 && under.length > 1) {
        // سطور الكلام فقط؛ السطور الباقية الفارغة تبقى نقطاً
        final (vs, vb) = valueStyle(f, els);
        final w = math.max(1.0, D(f.w));
        k = math.min(under.length, (para(v, vs, bold: vb).maxIntrinsicWidth / (w * 0.97)).ceil());
      }
      for (final ln in under.take(k)) {
        out.add(ln.$1);
      }
    }
    return out;
  }

  void paintPage(List<FE> els) {
    final white = Paint()..color = const Color(0xFFFFFFFF);
    c.drawRect(Rect.fromLTWH(0, 0, kA4W * k, kA4H * k), white);
    // الإطارات والظلال أولاً حتى لا تغطي النص
    for (final e in els) {
      if (e is FRect) _rect(e);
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
            color: e.gray ? const Color(0xFF333333) : null,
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
            if (e.empty.isNotEmpty) drawText(e.empty, xr, Y(e.y), e.emptySize ?? e.size);
            break;
          }
          final (vs, vb) = valueStyle(e, els);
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
          _line(Offset(X(e.x1), Y(e.y1)), Offset(X(e.x2), Y(e.y2)), e.width, e.style);
        case FPill():
          final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h));
          final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
          c.drawRRect(rr, white);
          c.drawRRect(rr, stroke(e.width));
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
        case FEmblem():
          final img = style.emblem;
          if (img == null) break;
          c.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(X(e.x), Y(e.y), D(e.d), D(e.d)),
            Paint()..filterQuality = FilterQuality.high,
          );
        case FFlow():
          break; // يُرسم في layoutFlow
        default:
          break;
      }
    }
  }

  void _line(Offset a, Offset b, double w, FLine st) {
    final p = stroke(w);
    if (st == FLine.solid) {
      c.drawLine(a, b, p);
      return;
    }
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    final dash = st == FLine.dashed ? D(10) : D(1.4);
    final gap = st == FLine.dashed ? D(7) : D(3);
    if (st == FLine.dotted) p.strokeCap = StrokeCap.round;
    for (var t = 0.0; t < len; t += dash + gap) {
      c.drawLine(a + dir * t, a + dir * math.min(len, t + dash), p);
    }
  }

  void _rect(FRect e) {
    final r = Rect.fromLTWH(X(e.x), Y(e.y), D(e.w), D(e.h));
    if (e.shadow > 0) {
      final sh = D(e.shadow);
      final g = Paint()..color = const Color(0xFFB4B4B4);
      c.drawRect(Rect.fromLTWH(r.right, r.top + sh, sh, r.height), g);
      c.drawRect(Rect.fromLTWH(r.left + sh, r.bottom, r.width, sh), g);
    }
    c.drawRect(r, Paint()..color = const Color(0xFFFFFFFF));
    if (e.radius > 0) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(D(e.radius))),
        stroke(e.width),
      );
    } else if (e.style != FLine.solid) {
      for (final (a, b) in [
        (r.topLeft, r.topRight),
        (r.topRight, r.bottomRight),
        (r.bottomRight, r.bottomLeft),
        (r.bottomLeft, r.topLeft),
      ]) {
        _line(a, b, e.width, e.style);
      }
    } else {
      c.drawRect(r, stroke(e.width));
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
  for (final b in f.blocks) {
    final lines = flowBlockText(b, values);
    if (lines == null) continue;
    y += P.D(b.before);
    if (b.rule) {
      if (y + P.D(8) > bottom) {
        P.c = newPage();
        y = topNext;
      }
      P.c.drawLine(Offset(left - P.D(40), y), Offset(right + P.D(40), y), P.stroke(1.4));
      y += P.D(6);
      continue;
    }
    if (b.pairs.isNotEmpty) {
      // سطر عناوين وقيم
      final h = P.D(b.size) * 1.5;
      if (y + h > bottom) {
        P.c = newPage();
        y = topNext;
      }
      for (final pr in b.pairs) {
        final x = right - width * pr.at;
        final (lw, base) = P.drawText(pr.label, x, y, b.size, bold: b.bold);
        final v = formValueText(values, pr.key, words: pr.words);
        // حتى بداية الزوج التالي
        final nextAt = b.pairs
            .map((q) => q.at)
            .where((a) => a > pr.at)
            .fold<double>(1.0, math.min);
        if (v.isEmpty && pr.dots) {
          // 1.29: الخانة الفارغة نقط كباقي القوالب
          final x0 = x - lw - P.D(6);
          final x1 = (right - width * nextAt) + P.D(kPairGap);
          if (x0 - x1 > P.D(20)) P.dots(x0, x1, base);
        }
        if (v.isNotEmpty) {
          // 1.29: مسافة ظاهرة قبل عنوان الزوج التالي (كانت 8 فيلتصق النص الطويل به)
          final avail = (x - lw - P.D(6)) - (right - width * nextAt) - P.D(kPairGap);
          P.drawValue(
            v,
            x - lw - P.D(6),
            y,
            avail,
            b.size,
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
      final head = P.para(lines, b.size, bold: b.bold, width: width, height: 1.45);
      var need = head.height;
      for (final nb in f.blocks.skip(i + 1)) {
        final nl = flowBlockText(nb, values);
        if (nl == null) continue;
        if (nb.pairs.isNotEmpty || nb.rule) break;
        final np = P.para(nl, nb.size, bold: nb.bold, width: width - P.D(nb.indent), height: 1.45);
        final m = np.computeLineMetrics();
        need += P.D(nb.before) + m.take(2).fold<double>(0, (a, x) => a + x.height);
        break;
      }
      if (y + need > bottom && y > topNext + P.D(1)) {
        P.c = newPage();
        y = topNext;
      }
    }
    final p = P.para(
      lines,
      b.size,
      bold: b.bold,
      width: width - P.D(b.indent) - (b.bullet ? P.D(22) : 0),
      align: b.align == FAlign.center
          ? TextAlign.center
          : (b.justify ? TextAlign.justify : TextAlign.right),
      height: 1.45,
      color: b.key.isNotEmpty && b.text.isEmpty ? P.style.valueInk : null,
    );
    // قد تطول الفقرة عن الصفحة: نرسمها سطراً سطراً
    final metrics = p.computeLineMetrics();
    final xRight = right - P.D(b.indent);
    var drawnTop = 0.0;
    if (metrics.isEmpty) continue;
    for (var i = 0; i < metrics.length; i++) {
      final lm = metrics[i];
      final lineTop = lm.baseline - lm.ascent;
      final lineH = lm.height;
      if (y + (lineTop - drawnTop) + lineH > bottom) {
        // ارسم ما قبله وابدأ صفحة جديدة
        _drawSlice(P, p, xRight, y, drawnTop, lineTop, b);
        P.c = newPage();
        y = topNext;
        drawnTop = lineTop;
      }
    }
    _drawSlice(P, p, xRight, y, drawnTop, p.height, b);
    if (b.bullet && metrics.isNotEmpty) {
      P.c.drawCircle(
        Offset(xRight - P.D(6), y + metrics.first.baseline - P.D(b.size) * 0.3),
        P.D(b.size) * 0.14,
        Paint()..color = P.style.ink,
      );
    }
    y += p.height - drawnTop;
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
  P.c.clipRect(Rect.fromLTWH(left - 4, y, w + 8 + (b.bullet ? P.D(22) : 0), to - from));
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
  final values = formPrepared(def, raw);
  final out = <ui.Image>[];
  final w = (kA4W * k).round(), h = (kA4H * k).round();
  for (final (pi, els) in def.pages.indexed) {
    final P = _Painter(def, values, style, k, pi);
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
    for (final e in els.whereType<FFlow>()) {
      _paintFlow(P, e, values, start);
    }
    for (final r in recs) {
      out.add(await r.endRecording().toImage(w, h));
    }
  }
  return out;
}

/// 1.30: أحجام القيم كما يرسمها PDF (بالنسبة لحجم خط النموذج) لكل خانة، بلا رسم صور.
/// Word يكتب كل قيمة بنفس حجمها في PDF، فلا يصغّرها أكثر من المطبوع.
Map<Object, double> formValueScales(FormDef def, FValues raw, {String font = 'IBMPlexSansArabic', double k = 3}) {
  final values = formPrepared(def, raw);
  final out = <Object, double>{};
  final style = FormStyle(font: font);
  for (final (pi, els) in def.pages.indexed) {
    final P = _Painter(def, values, style, k, pi)..scales = out;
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
  FormPages(this.images, this.rgba, this.width, this.height, {this.repaired = false});
  final List<ui.Image> images;
  final bool repaired;
  final List<Uint8List> rgba;
  final int width, height;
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
  final w = (kA4W * k).round(), h = (kA4H * k).round();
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
  _PdfJob(title, pages.width, pages.height, pages.rgba),
);

class _PdfJob {
  const _PdfJob(this.title, this.w, this.h, this.pages);
  final String title;
  final int w, h;
  final List<Uint8List> pages;
}

Future<Uint8List> _buildPdf(_PdfJob j) {
  final doc = pw.Document(title: j.title);
  for (final px in j.pages) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.RawImage(bytes: px, width: j.w, height: j.h), fit: pw.BoxFit.fill),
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
  if (k == 'nationalId' || k.endsWith('_nid')) return const FInputRule(digits: true, fixedMax: 14);
  if (i.kind == FKind.amount) return const FInputRule(digits: true, decimal: true);
  if (i.kind == FKind.number) return const FInputRule(digits: true);
  if (k == 'phone' || k.endsWith('_phone')) return const FInputRule(digits: true, fixedMax: 11);
  if (k == 'fax') return const FInputRule(digits: true, extra: ' /');
  if (k.endsWith('_day') || k.endsWith('_month')) return const FInputRule(digits: true, fixedMax: 2);
  if (k.endsWith('GradYear') || k.endsWith('_gradYear')) return const FInputRule(digits: true, fixedMax: 4);
  if (k == 'postalCode') return const FInputRule(digits: true, fixedMax: 5);
  if (i.kind == FKind.year) return const FInputRule(digits: true, fixedMax: 4);
  if (i.kind == FKind.dayMonth) return const FInputRule(digits: true, extra: '/', fixedMax: 5);
  if (k == 'employees' || k == 'vehicles') return const FInputRule(digits: true, fixedMax: 6);
  return const FInputRule();
}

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

  void put(String key, double availPt, double sizePt, bool bold, {int lines = 1}) {
    if (key.isEmpty || availPt <= 0) return;
    final input = def.inputs.where((x) => x.key == key).firstOrNull;
    final rule = input == null ? const FInputRule() : inputRule(input);
    final n = ((availPt * 0.96 / avg(sizePt, bold, rule.digits)).floor()) * lines;
    var lim = math.max(3, n);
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
          put(e.key, xr - xl, P.D(vs), vb, lines: e.lines);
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
              final avail = (x - lw - P.D(6)) - (P.X(e.x1) - width * nextAt) - P.D(kPairGap);
              put(pr.key, avail, P.D(b.size), b.bold);
            }
            if (b.key.isNotEmpty && b.text.isEmpty) out[b.key] = 4000;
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
  // خانات مرسومة داخل نص (مثل {noticeDate}) أو مربعات أرقام: حدها الثابت إن وُجد
  for (final i in def.inputs) {
    final r = inputRule(i);
    if (!out.containsKey(i.key) && r.fixedMax != null) out[i.key] = r.fixedMax!;
  }
  return out;
}

/// نهاية السنة المالية (يوم/شهر): اليوم السابق لبدايتها. 1/1 ← 31/12، 1/7 ← 30/6.
String fyEndOf(int day, int month) {
  final start = DateTime(2001, month, day); // سنة غير كبيسة
  final end = start.subtract(const Duration(days: 1));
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
