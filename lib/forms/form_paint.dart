/// رسم النموذج إلى صور صفحات A4 ثم PDF. مستقل عن باقي التطبيق (قابل للنقل).
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'arabic_words.dart';
import 'form_dsl.dart';

/// صفحة A4 بالنقاط.
const kA4W = 595.28;
const kA4H = 841.89;

/// خط الرسم وشعار المصلحة؛ يمررهما التطبيق المضيف.
class FormStyle {
  const FormStyle({
    required this.emblem,
    this.font = 'IBMPlexSansArabic',
    this.ink = const Color(0xFF111111),
    this.valueInk = const Color(0xFF0A2A6B),
  });
  final ui.Image emblem;
  final String font;
  final Color ink; // نص النموذج
  final Color valueInk; // ما يملؤه العضو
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

/// نص قيمة الخانة كما يُطبع (المبلغ يُكتب بالحروف بعده).
String formValueText(FValues v, String key, {bool words = false}) {
  final t = fv(v, key);
  if (t.isEmpty || !words) return t;
  final w = amountInWords(t);
  return w.isEmpty ? t : '${groupDigits(t)} ج ( $w )';
}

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

  /// قيمة في مساحة: من الحافة اليمنى xr (بالرسم) بعرض w، تصغر حتى 65% ثم تلتف حتى [lines].
  double drawValue(
    String t,
    double xr,
    double top,
    double w,
    double size, {
    int lines = 1,
    double lineGap = 0,
    FAlign align = FAlign.right,
  }) {
    if (t.isEmpty || w <= 4) return 0;
    var sz = size;
    for (var i = 0; i < 8; i++) {
      final p = para(t, sz, color: style.valueInk);
      if (p.maxIntrinsicWidth <= w) {
        final dy = D(size - sz) * 0.6;
        final left = switch (align) {
          FAlign.right => xr - p.maxIntrinsicWidth,
          FAlign.center => xr - w / 2 - p.maxIntrinsicWidth / 2,
          FAlign.left => xr - w,
        };
        c.drawParagraph(p, Offset(left, top + dy));
        return p.maxIntrinsicWidth;
      }
      if (sz <= size * 0.66) break;
      sz *= 0.93;
    }
    // التفاف
    final gap = lineGap > 0 ? D(lineGap) / D(sz) : 1.3;
    final p = para(t, sz, color: style.valueInk, width: w, height: gap);
    c.drawParagraph(p, Offset(xr - w, top));
    return w;
  }

  void paintPage(List<FE> els) {
    final white = Paint()..color = const Color(0xFFFFFFFF);
    c.drawRect(Rect.fromLTWH(0, 0, kA4W * k, kA4H * k), white);
    // الإطارات والظلال أولاً حتى لا تغطي النص
    for (final e in els) {
      if (e is FRect) _rect(e);
    }
    for (final e in els) {
      switch (e) {
        case FRect():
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
          final v = formValueText(values, e.key, words: e.words);
          var used = 0.0;
          if (v.isNotEmpty) {
            used = drawValue(
              v,
              vStart,
              Y(e.y) - D((e.vsize ?? e.size) * 0.05),
              vStart - X(e.xEnd),
              e.vsize ?? e.size * 0.97,
            );
          }
          if (e.dots) {
            final from = used > 0 ? vStart - used - D(6) : vStart;
            if (from > X(e.xEnd)) dots(from, X(e.xEnd), base);
          }
          if (e.tail.isNotEmpty)
            drawText(e.tail, X(e.xEnd) - D(1), Y(e.y), e.size);
        case FField():
          final v = formValueText(values, e.key, words: e.words);
          if (v.isEmpty && e.empty.isNotEmpty) {
            drawText(e.empty, X(e.x), Y(e.y), e.emptySize ?? e.size);
            break;
          }
          drawValue(
            v,
            X(e.x),
            Y(e.y),
            D(e.w),
            e.size,
            lines: e.lines,
            lineGap: e.lineGap,
            align: e.align,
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
      final p = para(t, e.size * 0.95, color: style.valueInk);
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
        final (lw, _) = P.drawText(pr.label, x, y, b.size, bold: b.bold);
        final v = formValueText(values, pr.key, words: pr.words);
        if (v.isNotEmpty) {
          // حتى بداية الزوج التالي
          final nextAt = b.pairs
              .map((q) => q.at)
              .where((a) => a > pr.at)
              .fold<double>(1.0, math.min);
          final avail = (x - lw - P.D(6)) - (right - width * nextAt) - P.D(8);
          P.drawValue(
            v,
            x - lw - P.D(6),
            y - P.D(b.size * (pr.big ? 0.12 : 0)),
            avail,
            pr.big ? b.size * 1.12 : b.size,
          );
        }
      }
      y += h;
      continue;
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
  FValues values,
  FormStyle style, {
  double k = 3,
}) async {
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

Future<Uint8List> pngOf(ui.Image img) async =>
    (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

/// PDF بصفحات A4 مرسومة بدقة الطباعة.
Future<Uint8List> formPdf(
  FormDef def,
  FValues values,
  FormStyle style, {
  String title = '',
}) async {
  final imgs = await renderForm(def, values, style, k: 3);
  final doc = pw.Document(title: title.isEmpty ? def.title : title);
  for (final im in imgs) {
    final bytes = await pngOf(im);
    im.dispose();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.fill),
      ),
    );
  }
  return doc.save();
}
