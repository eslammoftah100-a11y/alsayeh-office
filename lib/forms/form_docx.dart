/// كتابة النموذج إلى Word (docx) قالباً عادياً قابلاً للتعديل: فقرات وجداول فقط، بلا مربعات نص عائمة
/// (1.24: المربعات العائمة كانت تظهر صفحة بيضاء على الموبايل ومتداخلة على Word الكمبيوتر).
///
/// الطريقة: عناصر الصفحة (بنفس مواضعها في PDF) تُجمع صفوفاً من أعلى لأسفل، وكل صف جدول بلا حدود
/// بعرض المنطقة، خلاياه في نفس مواضع العناصر (والفراغات خلايا فارغة). الإطارات خلايا بحدود،
/// والجداول المرسومة (بخطوطها الداخلية) جداول Word حقيقية، وخط النقط حد سفلي منقط للخانة
/// فيُكتب فوقه مباشرة. صحيفة الطعن فقرات متدفقة عادية. الشعار صورة داخل السطر.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'form_dsl.dart';
import 'form_paint.dart';

const _emu = 12700; // لكل نقطة
const _pageL = 18.0, _pageR = kA4W - 18.0, _pageT = 6.0;

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

int _tw(double pt) => (pt * 20).round();

// في فقرة عربية (bidi) يقرأ Word قيم المحاذاة منطقياً: left = البداية (يمين الصفحة)، right = النهاية (يسارها).
const _jcR = 'left', _jcL = 'right';

enum _K { text, para, labeled, field, mark, slots, emblem, pill, hline }

typedef _Ln = (double, double, double, double, FLine, double);

/// هامش أمان صغير بين عرض النص المقيس وعرض خلية Word (نفس الخط المضمّن في الاثنين).
const kWordFitRoom = 0.998;

/// الحجم كما يكتبه Word (أنصاف نقاط).
double hp(double z) => (z * 2).round().clamp(2, 400) / 2;

/// عنصر أو إطار بحدوده بالنقاط.
class _N {
  _N(this.k, this.l, this.r, this.t, this.b, this.el);
  final _K? k; // null = إطار
  double l, r, t, b;
  final Object el;
  bool dotted = false; // خانة فوق خط نقط (أو خط متصل)
  String uline = 'dotted';
  final dotYs = <double>[]; // سطور النقط تحت خانة متعددة السطور
  double vs = 0; // حجم خط القيمة
  bool vb = false;
  final kids = <_N>[]; // للإطار
  final lines = <_Ln>[]; // خطوط داخل الإطار
  bool get isBox => k == null;
  double get cx => (l + r) / 2;
  double get cy => (t + b) / 2;
  double get area => (r - l) * (b - t);
}

typedef _Cell = (double, String, String, String); // عرض، محتوى، حدود، محاذاة رأسية
typedef _X = (String, double); // XML، الارتفاع الفعلي

class _W {
  _W(this.def, this.values, this.font, this.mfont, this.scales, [this.debugSizes]);
  final FormDef def;
  final FValues values;
  final String font; // خط Word
  final String mfont; // خط القياس (خط الرسم)
  final Map<Object, double> scales; // 1.30: حجم كل قيمة في PDF
  final Map<Object, (double, double)>? debugSizes; // للاختبار: (حجم Word، حجم PDF) لكل قيمة
  late FMap m;
  int _id = 1;

  double tw(String t, double sizePt, {bool bold = false}) =>
      formTextWidth(t, sizePt, bold: bold, font: mfont);

  /// حجم القيمة في Word (1.30): نفس حجمها في PDF ([el] هو عنصرها في النموذج)، فلا تصغر عن المطبوع.
  /// يصغر عنه فقط لو لم تتسع خلية Word لها بهذا الحجم (حتى لا تلتف ولا تتراكب)، بخطوات PDF نفسها:
  /// 5% لسطر واحد و6% لعدة سطور. بلا [el] (أو عنصر لم يرسمه PDF) يبدأ من حجم النموذج.
  double fit(String t, double size, double width, {int lines = 1, bool bold = false, Object? el}) {
    if (t.isEmpty || width <= 0) return size;
    var s = size * (el == null ? 1.0 : (scales[el] ?? 1.0));
    // يُقاس بالحجم الذي يكتبه Word فعلاً (أنصاف نقاط)
    bool fits(double z) => lines <= 1
        ? tw(t, hp(z), bold: bold) <= width * kWordFitRoom
        : wrapLines(t, hp(z), width, bold: bold).length <= lines;
    if (!fits(s)) {
      // أقرب نصف نقطة أصغر قبل خطوات التصغير
      final down = ((s * 2).ceil() - 1) / 2;
      if (down > 0 && down < hp(s) && fits(down) && down >= s * 0.95) {
        s = down;
      } else {
        for (var i = 0; i < 11 && !fits(s); i++) {
          s *= lines <= 1 ? 0.95 : 0.94;
        }
      }
    }
    if (el != null && scales.containsKey(el)) debugSizes?[el] = (hp(s), size * scales[el]!);
    return s;
  }

  // ---------------- XML ----------------

  String rPr(double sizePt, {bool bold = false, bool underline = false, bool rtl = true, String? f}) {
    final hs = (sizePt * 2).round().clamp(2, 400);
    final ff = f ?? font;
    return '<w:rPr><w:rFonts w:ascii="$ff" w:hAnsi="$ff" w:cs="$ff"/>'
        '${bold ? '<w:b/><w:bCs/>' : ''}'
        '<w:color w:val="000000"/><w:sz w:val="$hs"/><w:szCs w:val="$hs"/>'
        '${underline ? '<w:u w:val="single"/>' : ''}${rtl ? '<w:rtl/>' : ''}</w:rPr>';
  }

  String run(String t, double sizePt, {bool bold = false, bool underline = false, bool rtl = true, String? f}) {
    if (t.isEmpty) return '';
    final parts = t.split('\n');
    final b = StringBuffer();
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) b.write('<w:r>${rPr(sizePt)}<w:br/></w:r>');
      b.write(
        '<w:r>${rPr(sizePt, bold: bold, underline: underline, rtl: rtl, f: f)}'
        '<w:t xml:space="preserve">${_x(parts[i])}</w:t></w:r>',
      );
    }
    return b.toString();
  }

  /// فقرة: [jc] center أو both، و[line] أقل ارتفاع للسطر بالنقاط (0 = تلقائي).
  String par(
    String runs, {
    String jc = 'center',
    double line = 0,
    double sizePt = 10,
    bool bidi = true,
    String pPrExtra = '',
    bool exact = false,
    double before = 0,
    String bdr = '',
    String tabs = '',
    bool keepNext = false,
  }) {
    final bf = before > 0.3 ? _tw(before) : 0;
    // الحد السفلي للفقرة يضيف سُمكه لارتفاعها؛ يُخصم من السطر ليبقى الارتفاع كما في PDF
    if (bdr.isNotEmpty && line > 2) line -= 1.1;
    final sp = line > 0
        ? '<w:spacing w:before="$bf" w:after="0" w:line="${_tw(line)}" w:lineRule="${exact ? 'exact' : 'atLeast'}"/>'
        : '<w:spacing w:before="$bf" w:after="0" w:line="240" w:lineRule="auto"/>';
    final hs = (sizePt * 2).round().clamp(2, 400);
    return '<w:p><w:pPr>${keepNext ? '<w:keepNext/>' : ''}$bdr$tabs${bidi ? '<w:bidi/>' : '<w:bidi w:val="0"/>'}$sp$pPrExtra<w:jc w:val="$jc"/>'
        '<w:rPr><w:sz w:val="$hs"/><w:szCs w:val="$hs"/></w:rPr></w:pPr>$runs</w:p>';
  }

  /// فقرة فاصلة بارتفاع ثابت (المسافة الرأسية بين الصفوف كما في النموذج).
  /// [force]: لازمة بين جدولين (وإلا يدمجهما Word جدولاً واحداً).
  String spacer(double gapPt, {bool pageBreak = false, bool force = false}) {
    if (gapPt < 0.6 && !pageBreak && !force) return '';
    final g = math.max(0.6, gapPt);
    return '<w:p><w:pPr>${pageBreak ? '<w:pageBreakBefore/>' : ''}'
        '<w:spacing w:before="0" w:after="0" w:line="${_tw(g)}" w:lineRule="exact"/>'
        '<w:rPr><w:sz w:val="2"/><w:szCs w:val="2"/></w:rPr></w:pPr></w:p>';
  }

  /// سُمك الحدين العلوي والسفلي في صف (يضيفه Word لارتفاعه؛ يُخصم ليبقى الصف بمقاسه في PDF).
  double _bordersH(List<_Cell> row) {
    var mx = 0.0;
    for (final c in row) {
      if (c.$3.isEmpty) continue;
      var h = 0.0;
      for (final mm in RegExp(r'<w:(top|bottom) w:val="\w+" w:sz="(\d+)"').allMatches(c.$3)) {
        h += int.parse(mm[2]!) / 8;
      }
      mx = math.max(mx, h);
    }
    return mx;
  }

  String get _tail => par('', sizePt: 1, line: 0.6, exact: true);

  String border(String side, String val, double szPt) =>
      '<w:$side w:val="$val" w:sz="${(szPt * 8).round().clamp(2, 96)}" w:space="0" w:color="000000"/>';

  /// جدول بخلايا من اليمين لليسار (bidiVisual).
  String table(List<List<_Cell>> rows, List<double> heights) {
    double q(double v) => (v * 4).roundToDouble() / 4;
    final cuts = <double>{0};
    for (final row in rows) {
      var acc = 0.0;
      for (final c in row) {
        acc += c.$1;
        cuts.add(q(acc));
      }
    }
    final cs = cuts.toList()..sort();
    final total = cs.last;
    final b = StringBuffer(
      '<w:tbl><w:tblPr><w:bidiVisual/><w:tblW w:w="${_tw(total)}" w:type="dxa"/>'
      '<w:tblBorders><w:top w:val="nil"/><w:left w:val="nil"/><w:bottom w:val="nil"/><w:right w:val="nil"/>'
      '<w:insideH w:val="nil"/><w:insideV w:val="nil"/></w:tblBorders><w:tblLayout w:type="fixed"/>'
      '<w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/>'
      '<w:bottom w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tblCellMar>'
      '<w:tblLook w:val="0000"/></w:tblPr><w:tblGrid>',
    );
    for (var i = 1; i < cs.length; i++) {
      b.write('<w:gridCol w:w="${_tw(cs[i] - cs[i - 1])}"/>');
    }
    b.write('</w:tblGrid>');
    for (var ri = 0; ri < rows.length; ri++) {
      b.write(
        '<w:tr><w:trPr><w:cantSplit/><w:trHeight w:val="${_tw(math.max(1, heights[ri] - _bordersH(rows[ri])))}" w:hRule="atLeast"/></w:trPr>',
      );
      var acc = 0.0;
      for (final c in rows[ri]) {
        final a0 = q(acc);
        acc += c.$1;
        final a1 = q(acc);
        final span = cs.where((x) => x > a0 + 0.01 && x <= a1 + 0.01).length;
        var bdr = c.$3, vm = '';
        if (bdr.startsWith('VM:')) {
          final k = bdr.indexOf('|');
          vm = bdr.substring(3, k) == 'restart' ? '<w:vMerge w:val="restart"/>' : '<w:vMerge/>';
          bdr = bdr.substring(k + 1);
        }
        b.write(
          '<w:tc><w:tcPr><w:tcW w:w="${_tw(a1 - a0)}" w:type="dxa"/>'
          '${span > 1 ? '<w:gridSpan w:val="$span"/>' : ''}$vm'
          '${bdr.isEmpty ? '' : '<w:tcBorders>$bdr</w:tcBorders>'}'
          '<w:vAlign w:val="${c.$4}"/></w:tcPr>',
        );
        final content = c.$2.isEmpty ? _tail : c.$2;
        b.write(content.endsWith('</w:p>') ? content : '$content$_tail');
        b.write('</w:tc>');
      }
      b.write('</w:tr>');
    }
    b.write('</w:tbl>');
    return b.toString();
  }

  /// جدول داخل خلية لأجزاء [FSlots] (1.29). [bracket]: خطوط بين الأجزاء وعلى الجانبين وتحت، بلا خط علوي.
  String slotTable(List<_Cell> cells, double h, {bool bracket = false}) {
    double q(double v) => (v * 4).roundToDouble() / 4;
    final ln = border('bottom', 'single', 1.1);
    final bdr = bracket
        ? '<w:top w:val="nil"/>${border('left', 'single', 1.1)}$ln${border('right', 'single', 1.1)}'
            '<w:insideH w:val="nil"/>${border('insideV', 'single', 1.1)}'
        : '<w:top w:val="nil"/><w:left w:val="nil"/><w:bottom w:val="nil"/><w:right w:val="nil"/><w:insideH w:val="nil"/><w:insideV w:val="nil"/>';
    final total = cells.fold(0.0, (a, c) => a + q(c.$1));
    final b = StringBuffer(
      '<w:tbl><w:tblPr><w:bidiVisual/><w:tblW w:w="${_tw(total)}" w:type="dxa"/>'
      '<w:tblBorders>$bdr</w:tblBorders><w:tblLayout w:type="fixed"/>'
      '<w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/>'
      '<w:bottom w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tblCellMar>'
      '<w:tblLook w:val="0000"/></w:tblPr><w:tblGrid>',
    );
    for (final c in cells) {
      b.write('<w:gridCol w:w="${_tw(q(c.$1))}"/>');
    }
    b.write('</w:tblGrid><w:tr><w:trPr><w:cantSplit/><w:trHeight w:val="${_tw(math.max(1, h - (bracket ? 1.1 : 0)))}" w:hRule="exact"/></w:trPr>');
    for (final c in cells) {
      b.write('<w:tc><w:tcPr><w:tcW w:w="${_tw(q(c.$1))}" w:type="dxa"/><w:vAlign w:val="${c.$4}"/></w:tcPr>');
      b.write(c.$2.isEmpty ? _tail : c.$2);
      b.write('</w:tc>');
    }
    b.write('</w:tr></w:tbl>');
    return b.toString();
  }

  String image(double sizePt) {
    final id = _id++;
    final e = (sizePt * _emu).round();
    return '<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
        '<wp:extent cx="$e" cy="$e"/><wp:effectExtent l="0" t="0" r="0" b="0"/>'
        '<wp:docPr id="$id" name="emblem$id"/><wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>'
        '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic><pic:nvPicPr><pic:cNvPr id="$id" name="emblem.png"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="rIdEmblem"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$e" cy="$e"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
        '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
  }

  // ---------------- العناصر ----------------

  List<_N> collect(int pi, List<FE> els) {
    final nodes = <_N>[];
    final boxes = <_N>[];
    final lineEls = <_Ln>[];
    double h(double size) => m.d(size) * 1.35;
    for (final e in els) {
      switch (e) {
        case FText():
          if (!fshow(e.showIf, values, (v, k) => formValueText(v, k))) break;
          final sz = m.d(e.size);
          if (e.w != null) {
            final w = m.d(e.w!);
            final l = switch (e.align) {
              FAlign.right => m.x(e.x) - w,
              FAlign.center => m.x(e.x) - w / 2,
              FAlign.left => m.x(e.x),
            };
            final n = math.max(1, (tw(e.text, sz, bold: e.bold) / w).ceil());
            nodes.add(_N(_K.para, l, l + w, m.y(e.y), m.y(e.y) + sz * e.lineH * n, e));
          } else {
            final w = tw(e.text, sz, bold: e.bold) + 1.5;
            final l = switch (e.align) {
              FAlign.right => m.x(e.x) - w,
              FAlign.center => m.x(e.x) - w / 2,
              FAlign.left => m.x(e.x),
            };
            nodes.add(_N(_K.text, l, l + w, m.y(e.y), m.y(e.y) + h(e.size), e));
          }
        case FLabeled():
          final lw = tw(e.label, m.d(e.size), bold: e.bold) * 1.02 + m.d(e.gap) + 2;
          nodes.add(_N(_K.labeled, math.min(m.x(e.xEnd), m.x(e.x) - lw), m.x(e.x), m.y(e.y), m.y(e.y) + h(e.size), e));
        case FField():
          final (xr, xl) = formFieldSpan(def, pi, e, els, font: mfont);
          final (vs, vb) = formValueStyle(def, pi, e, els, font: mfont);
          nodes.add(
            _N(_K.field, xl, xr, m.y(e.y), m.y(e.y) + (e.lineGap > 0 && e.lines > 1 ? m.d(e.lineGap) * e.lines : math.max(h(e.size), vs * 1.35) * math.max(1, e.lines)), e)
              ..vs = vs
              ..vb = vb,
          );
        case FMark():
          nodes.add(_N(_K.mark, m.x(e.x), m.x(e.x + e.d), m.y(e.y), m.y(e.y + (e.h ?? e.d)), e));
        case FSlots():
          nodes.add(_N(_K.slots, m.x(e.x), m.x(e.x + e.w), m.y(e.y), m.y(e.y + e.h), e));
        case FEmblem():
          nodes.add(_N(_K.emblem, m.x(e.x), m.x(e.x + e.d), m.y(e.y), m.y(e.y + e.d), e));
        case FPill():
          nodes.add(_N(_K.pill, m.x(e.x), m.x(e.x + e.w), m.y(e.y), m.y(e.y + e.h), e));
        case FRect():
          boxes.add(_N(null, m.x(e.x), m.x(e.x + e.w), m.y(e.y), m.y(e.y + e.h), e));
        case FLineE() when !e.pdfOnly:
          lineEls.add((m.x(e.x1), m.y(e.y1), m.x(e.x2), m.y(e.y2), e.style, e.width));
        case FDots():
          lineEls.add((m.x(e.x1), m.y(e.y), m.x(e.x2), m.y(e.y), FLine.dotted, 0.8));
        default:
          break;
      }
    }
    boxes.sort((a, b) => a.area.compareTo(b.area));
    bool inside(_N box, double x, double y, [double tol = 1.5]) =>
        x >= box.l - tol && x <= box.r + tol && y >= box.t - tol && y <= box.b + tol;
    _N? ownerOf(double x, double y) {
      for (final bx in boxes) {
        if (inside(bx, x, y)) return bx;
      }
      return null;
    }

    final top = <_N>[];
    for (final bx in boxes) {
      _N? parent;
      for (final o in boxes) {
        if (identical(o, bx) || o.area <= bx.area) continue;
        if (inside(o, bx.l, bx.t, 3) && inside(o, bx.r, bx.b, 3)) {
          parent = o;
          break;
        }
      }
      (parent?.kids ?? top).add(bx);
    }
    // خط النقط تحت خانة على نفس السطر يصير حداً سفلياً منقطاً للخانة
    final used = <int>{};
    for (var i = 0; i < lineEls.length; i++) {
      final ln = lineEls[i];
      if ((ln.$2 - ln.$4).abs() > 1) continue;
      final y = ln.$2, a = math.min(ln.$1, ln.$3), z = math.max(ln.$1, ln.$3);
      for (final n in nodes) {
        if (n.k != _K.field) continue;
        if (y < n.t - 2 || y > n.b + 5) continue;
        if (math.min(z, n.r) - math.max(a, n.l) < (n.r - n.l) * 0.3) continue;
        n.dotted = true;
        n.uline = switch (ln.$5) {
          FLine.dotted => 'dotted',
          FLine.dashed => 'dashed',
          FLine.solid => 'single',
        };
        if (ln.$5 == FLine.dotted) n.l = math.min(n.l, a);
        if (ln.$5 == FLine.dotted) n.dotYs.add(y);
        n.b = math.max(n.b, y + 1);
        used.add(i);
      }
    }
    for (var i = 0; i < lineEls.length; i++) {
      if (used.contains(i)) continue;
      final ln = lineEls[i];
      final horiz = (ln.$2 - ln.$4).abs() <= 1;
      // أصغر إطار يحوي الخط كله (خطوط الجدول قد تمتد حتى الإطار الخارجي في الإطار المزدوج)
      _N? owner;
      for (final bx in boxes) {
        if (inside(bx, ln.$1, ln.$2, 6) && inside(bx, ln.$3, ln.$4, 6)) {
          owner = bx;
          break;
        }
      }
      final hl = horiz
          ? _N(_K.hline, math.min(ln.$1, ln.$3), math.max(ln.$1, ln.$3), ln.$2 - 3, ln.$2 + 0.5, ln)
          : null;
      if (owner != null) {
        if (ln.$5 == FLine.dotted) {
          if (hl != null) owner.kids.add(hl);
        } else {
          owner.lines.add(ln);
        }
        continue;
      }
      if (hl != null) top.add(hl);
    }
    for (final n in nodes) {
      final owner = ownerOf(n.cx, n.cy);
      (owner?.kids ?? top).add(n);
    }
    return top;
  }

  // ---------------- التخطيط ----------------
  // كل دالة ترجع (XML، الارتفاع الفعلي بالنقاط) ليبقى موضع كل صف في Word كما في PDF.

  /// تسلسل رأسي لعناصر منطقة بعرض [l]..[r] يبدأ عند [t].
  _X flowOf(List<_N> nodes, double l, double r, double t, {bool pageBreak = false}) {
    if (nodes.isEmpty) return ('', 0);
    final sorted = [...nodes]..sort((a, b) => a.t.compareTo(b.t));
    final bands = <List<_N>>[];
    var bandB = -1e9, bandT = -1e9;
    for (final n in sorted) {
      // تراكب صغير (حافة نص فوق إطار، أو لسان عنوان القسم فوق إطاره) لا يجعلهما صفاً واحداً
      final tol = math.min(12.0, math.min(n.b - n.t, bandB - bandT) * 0.45);
      // عنصر بجانب عنصر أطول منه (سطور الترويسة بجانب الشعار): يبقى في صفه ليُرتب عموداً بجانبه
      final beside = bands.isNotEmpty &&
          n.t < bandB - 1 &&
          bands.last.where((o) => o.b > n.t + 1).every((o) => o.r <= n.l + 1 || o.l >= n.r - 1);
      if (bands.isEmpty || (n.t > bandB - tol && !beside)) {
        bands.add([n]);
        bandB = n.b;
        bandT = n.t;
      } else {
        bands.last.add(n);
        bandB = math.max(bandB, n.b);
      }
    }
    final out = StringBuffer();
    var y = t; // موضع المؤشر الفعلي في Word
    var first = true;
    for (final band in bands) {
      // إطار يبدأ قبل نهاية الصف السابق (متراكب معه): يُقص أعلاه بدل أن يُزاح كله لأسفل
      if (band.length == 1 && band.first.isBox) trimTop(band.first, y);
      final bt = bt0(band);
      final want = bt - y;
      final sp = spacer(want, pageBreak: pageBreak && first, force: !first);
      if (sp.isNotEmpty) y += math.max(0.6, want);
      first = false;
      out.write(sp);
      final (x, h) = bandXml(band, l, r);
      out.write(x);
      y += h;
    }
    return (out.toString(), y - t);
  }

  /// إطار صغير بلا خطوط داخلية وفيه عنصر واحد بسيط على الأكثر (مربع خانة): خلية بحدود في صفها.
  bool simpleBox(_N b) =>
      b.isBox &&
      b.lines.every((ln) => ln.$5 == FLine.dotted) &&
      b.kids.length <= 1 &&
      b.kids.every((k) => !k.isBox && k.k != _K.labeled && k.k != _K.para);

  String boxBorders(_N bx) {
    final e = bx.el as FRect;
    final w = math.max(0.6, m.d(e.width) * 0.8);
    final val = switch (e.style) {
      FLine.dotted => 'dotted',
      FLine.dashed => 'dashed',
      FLine.solid => 'single',
    };
    final sh = e.shadow > 0 ? w + m.d(e.shadow) * 0.6 : w;
    return [border('top', val, w), border('left', val, w), border('bottom', val, sh), border('right', val, sh)].join();
  }

  /// إطار يبدأ قبل موضع المؤشر (لسان عنوان القسم فوق حافته): يُقص أعلاه حتى أول عنصر فيه.
  void trimTop(_N bx, double y) {
    if (bx.t >= y) return;
    final firstKid = bx.kids.isEmpty ? bx.b : bx.kids.map((k) => k.t).reduce(math.min);
    bx.t = math.min(y, math.max(bx.t, firstKid - 2));
  }

  double bt0(List<_N> band) => band.map((n) => n.t).reduce(math.min);

  _X bandXml(List<_N> band, double l, double r) {
    // أعمدة: مجموعات لا تتداخل أفقياً
    final cols = <List<_N>>[];
    final sorted = [...band]..sort((a, b) => b.r.compareTo(a.r));
    var colL = 1e9;
    var lastW = 0.0;
    for (final n in sorted) {
      // تراكب أفقي صغير (نص أعرض قليلاً من مكانه) لا يجمع العنصرين في عمود واحد
      final ov = n.r - colL;
      if (cols.isEmpty || ov < math.min(12.0, 0.3 * math.min(n.r - n.l, lastW))) {
        cols.add([n]);
        colL = n.l;
        lastW = n.r - n.l;
      } else {
        cols.last.add(n);
        colL = math.min(colL, n.l);
      }
    }
    if (cols.length == 1) return stack(band, l, r);
    final hs = band.map((n) => n.b - n.t);
    final mixed = hs.reduce(math.max) > 1.8 * hs.reduce(math.min) && band.length > 1;
    if (!mixed && cols.every((c) => c.length == 1 && (!c.first.isBox || simpleBox(c.first)))) return rowXml(band, l, r);
    final bt = band.map((n) => n.t).reduce(math.min);
    final cells = <_Cell>[];
    var hMax = 1.0;
    var cur = r;
    for (final c in cols) {
      final cr = math.min(cur, c.map((n) => n.r).reduce(math.max));
      final cl = math.max(l, c.map((n) => n.l).reduce(math.min));
      if (cr - cl < 1) continue;
      if (cur - cr > 0.3) cells.add((cur - cr, '', '', 'top'));
      final (x, h) = flowOf(c, cl, cr, bt);
      hMax = math.max(hMax, h + (x.endsWith('</w:tbl>') ? 0.6 : 0));
      cells.add((cr - cl, x, '', 'top'));
      cur = cl;
    }
    if (cur - l > 0.3) cells.add((cur - l, '', '', 'top'));
    return (table([cells], [1]), hMax);
  }

  /// عمود واحد: الإطارات واحداً بعد الآخر، والعناصر الحرة صفوفاً.
  _X stack(List<_N> nodes, double l, double r) {
    final sorted = [...nodes]..sort((a, b) => a.t.compareTo(b.t));
    final out = StringBuffer();
    final t0 = sorted.first.t;
    var y = t0;
    var i = 0;
    while (i < sorted.length) {
      final n = sorted[i];
      if (i > 0) {
        final want = n.t - y;
        out.write(spacer(want, force: true));
        y += math.max(0.6, want);
      }
      if (n.isBox) {
        trimTop(n, y);
        final (x, h) = boxXml(n, l, r);
        out.write(x);
        y += h;
        i++;
        continue;
      }
      final row = <_N>[n];
      var rb = n.b;
      var j = i + 1;
      while (j < sorted.length &&
          !sorted[j].isBox &&
          sorted[j].t < rb - math.min(3.0, (sorted[j].b - sorted[j].t) * 0.3)) {
        row.add(sorted[j]);
        rb = math.max(rb, sorted[j].b);
        j++;
      }
      final (x, h) = rowXml(row, l, r);
      out.write(x);
      y += h;
      i = j;
    }
    return (out.toString(), y - t0);
  }

  /// صف عناصر حرة: جدول بلا حدود بعرض المنطقة، كل عنصر في خلية بمكانه.
  /// النص الثابت يأخذ الفراغ المجاور من جهة امتداده، فلا ينكسر لو خط الجهاز أعرض قليلاً.
  _X rowXml(List<_N> row, double l, double r) {
    final items = [...row]..sort((a, b) => b.r.compareTo(a.r));
    final spans = <(double, double, _N)>[];
    var cur = r;
    for (final n in items) {
      final nr = math.min(n.r, cur);
      final nl = math.max(n.l, l);
      if (nr - nl < 2) continue;
      spans.add((nr, nl, n));
      cur = nl;
    }
    if (spans.isEmpty) return ('', 0);
    final ext = <(double, double, _N, String)>[];
    for (var i = 0; i < spans.length; i++) {
      var (nr, nl, n) = spans[i];
      final rightLimit = i == 0 ? r : spans[i - 1].$2;
      final leftLimit = i + 1 < spans.length ? spans[i + 1].$1 : l;
      var jc = 'center';
      if (n.k == _K.text) {
        final e = n.el as FText;
        final gr = rightLimit - nr, gl = nl - leftLimit;
        switch (e.align) {
          case FAlign.right:
            nl -= gl * (i + 1 < spans.length ? 0.6 : 1);
            jc = _jcR;
          case FAlign.left:
            nr += gr * (i > 0 ? 0.6 : 1);
            jc = _jcL;
          case FAlign.center:
            final g = math.min(gr, gl) * 0.6;
            nr += g;
            nl -= g;
        }
      }
      ext.add((nr, nl, n, jc));
    }
    final cells = <_Cell>[];
    final rt = row.map((n) => n.t).reduce(math.min);
    var hMax = row.map((n) => n.b).reduce(math.max) - rt;
    cur = r;
    for (final (nr0, nl0, n, jc) in ext) {
      final off = n.t - rt;
      final nr = math.min(nr0, cur), nl = nl0;
      if (cur - nr > 0.3) cells.add((cur - nr, '', '', 'top'));
      if (n.k == _K.labeled) {
        // العنوان وقيمته في فقرة واحدة: الكلام ملاصق للعنوان من اليمين (1.24)، والفارغة نقط بعده
        final e = n.el as FLabeled;
        final sz = m.d(e.size);
        final w = nr - nl;
        final lw = tw(e.label, sz, bold: e.bold);
        final v = formValueText(values, e.key, words: e.words);
        final tailT = e.tail.isNotEmpty ? ' ${e.tail}' : '';
        final spW = math.max(0.5, tw('          ', sz) / 10);
        final gapN = ((m.d(e.gap) + m.d(3)) / spW).round().clamp(1, 8);
        final rest = w - lw - gapN * spW - 6;
        // 1.30: مساحة القيمة بالقياس الفعلي في Word (العنوان بحجمه المكتوب) وبهامش 2 بدل 6
        final restV = w - tw(e.label, hp(sz), bold: e.bold) - gapN * spW - 2;
        final String body;
        double vsz = m.d(e.vsize ?? e.size);
        if (v.isEmpty) {
          final tailW = tailT.isEmpty ? 0.0 : tw(tailT, sz);
          body = e.dots && rest - tailW > 8 ? dotsRun(rest - tailW, sz * 0.9) : '';
        } else {
          vsz = fit('$v$tailT', vsz, restV, bold: e.bold, el: e);
          body = run(v, vsz, bold: e.bold);
        }
        cells.add((
          w,
          par(
            '${run(e.label, sz, bold: e.bold)}${run(' ' * gapN, sz)}$body${run(tailT, v.isEmpty ? sz : vsz)}',
            jc: _jcR,
            line: sz * 1.35,
            sizePt: sz,
            exact: true,
            before: off,
          ),
          '',
          'top',
        ));
        hMax = math.max(hMax, off + sz * 1.35);
      } else {
        final c = cellOf(n, jc: jc, width: nr - nl, before: off)!;
        cells.add((nr - nl, c.$1, c.$2, c.$3));
        hMax = math.max(hMax, c.$4);
      }
      cur = nl;
    }
    if (cur - l > 0.3) cells.add((cur - l, '', '', 'top'));
    return (table([cells], [row.map((n) => n.b).reduce(math.max) - rt]), hMax);
  }

  /// نقط حقيقية (حروف نقطة) بعرض [w] تقريباً، كما في النموذج. نص عادي يظهر في كل برامج Word ويُكتب فوقه.
  String dotsRun(double w, double size) {
    final dw = math.max(0.5, tw('..........', size) / 10);
    // 0.9: هامش حتى لا ينكسر سطر النقط عند اختلاف القياس قليلاً بين البرامج
    final n = ((w - 3) / dw * 0.9).floor().clamp(1, 400);
    return run('.' * n, size);
  }

  /// خانة فارغة: نقط بعرض الخانة، وما بعدها ([tail]) في آخرها. [w] عرض الخلية بالنقاط.
  /// (1.24: الخانة المملوءة يحل كلامها محل النقط، فلا تمر بهذه الدالة.)
  String dotPar(
    String valueRuns,
    double w,
    double dotSize, {
    required double line,
    required double sizePt,
    double before = 0,
    bool exact = true,
    String tail = '',
  }) {
    if (valueRuns.isNotEmpty) {
      return par(valueRuns, jc: _jcR, line: line, sizePt: sizePt, exact: exact, before: before);
    }
    final tailW = tail.isEmpty ? 0.0 : tw(tail, sizePt) + 1;
    return par(
      '${dotsRun(w - tailW, dotSize * 0.9)}${run(tail, sizePt)}',
      jc: _jcR,
      line: line,
      sizePt: sizePt,
      exact: exact,
      before: before,
    );
  }

  /// سطر نقط فارغ في خانة متعددة السطور.
  String dotLine(String runs, double w, double dotSize, {required double line, required double sizePt, double before = 0}) =>
      par(
        runs.isEmpty ? dotsRun(w, dotSize * 0.9) : runs,
        jc: _jcR,
        line: line,
        sizePt: sizePt,
        exact: true,
        before: before,
      );

  /// تقسيم النص على سطور بعرض [w] بلا قطع كلمة.
  List<String> wrapLines(String t, double size, double w, {bool bold = false, double room = kWordFitRoom}) {
    final out = <String>[];
    for (final para in t.split('\n')) {
      var cur = '';
      for (final word in para.split(RegExp(r'\s+'))) {
        if (word.isEmpty) continue;
        final next = cur.isEmpty ? word : '$cur $word';
        if (cur.isNotEmpty && tw(next, size, bold: bold) > w * room) {
          out.add(cur);
          cur = word;
        } else {
          cur = next;
        }
      }
      out.add(cur);
    }
    return out;
  }

  /// خط النقط تحت القيمة: حد سفلي منقط للفقرة نفسها (يُكتب فوقه مباشرة).
  String get dots => lineUnder('dotted');
  String lineUnder(String val) =>
      '<w:pBdr><w:bottom w:val="$val" w:sz="${val == 'single' ? 10 : 8}" w:space="0" w:color="000000"/></w:pBdr>';

  /// محتوى خلية لعنصر واحد: (XML، حدود الخلية، محاذاة رأسية، ارتفاع المحتوى من أعلى الصف).
  (String, String, String, double)? cellOf(_N n, {String jc = 'center', double? width, double before = 0}) {
    final cw = width ?? (n.r - n.l);
    final nh = n.b - n.t;
    switch (n.k) {
      case _K.text:
        final e = n.el as FText;
        final sz = m.d(e.size);
        // سطر واحد دائماً: يصغر قليلاً فقط لو ضاقت خليته عنه
        var ts = sz;
        // هامش 3% لأن برامج Word تقيس النص أعرض قليلاً فتكسر السطر
        while (ts > sz * 0.8 && tw(e.text, ts, bold: e.bold) > cw * 0.97 - 1) {
          ts *= 0.97;
        }
        return (
          par(run(e.text, ts, bold: e.bold, underline: e.underline), jc: jc, line: sz * 1.35, sizePt: ts, exact: true, before: before),
          '',
          'top',
          before + sz * 1.35,
        );
      case _K.para:
        final e = n.el as FText;
        final sz = m.d(e.size);
        final lines = math.max(1, (tw(e.text, sz, bold: e.bold) / math.max(1, cw)).ceil());
        return (
          par(
            run(e.text, sz, bold: e.bold, underline: e.underline),
            jc: e.align == FAlign.center ? 'center' : 'both',
            line: sz * e.lineH,
            sizePt: sz,
            exact: true,
            before: before,
          ),
          '',
          'top',
          before + sz * e.lineH * lines,
        );
      case _K.labeled:
        return null;
      case _K.field:
        final e = n.el as FField;
        final v = formValueText(values, e.key, words: e.words);
        final sz = m.d(e.size);
        final dotted = n.dotted && n.uline == 'dotted';
        final bdr = n.dotted && !dotted ? lineUnder(n.uline) : '';
        final String xml;
        double h;
        // 1.28: خانة فارغة على أكثر من سطر نقط تُطبع بكل سطورها كالـPDF (كانت تُطبع بسطر واحد)
        if (v.isEmpty && !(dotted && n.dotYs.length > 1 && e.empty.isEmpty)) {
          final es = fit(e.empty, m.d(e.emptySize ?? e.size), cw);
          xml = dotted
              ? dotPar(e.empty.isEmpty ? '' : run(e.empty, es), cw, sz * 1.0, line: math.max(sz, n.vs) * 1.35, sizePt: es, before: before)
              : par(run(e.empty, es), line: math.max(sz, n.vs) * 1.35, sizePt: es, exact: true, before: before, bdr: bdr);
          h = math.max(sz, n.vs) * 1.35;
        } else if (dotted && n.dotYs.length > 1) {
          // سطور نقط كالنموذج: النص يلتف عليها، وكل سطر يُكمل بالنقط حتى نهايته
          final ys = [...n.dotYs]..sort();
          final gap = (ys.last - ys.first) / (ys.length - 1);
          final vs = fit(v, n.vs, cw - 4, lines: ys.length, bold: n.vb, el: n.el);
          final lines = v.isEmpty ? const <String>[] : wrapLines(v, hp(vs), cw - 4, bold: n.vb);
          final out = StringBuffer();
          for (var li = 0; li < ys.length; li++) {
            final t = li < lines.length ? lines[li] : '';
            final first = li == 0 ? math.max(0.0, before + ys.first - n.t - gap * 0.85) : 0.0;
            out.write(t.isEmpty
                ? dotLine('', cw, sz, line: gap, sizePt: vs, before: first)
                : par(run(t, vs, bold: n.vb), jc: _jcR, line: gap, sizePt: vs, exact: true, before: first));
          }
          xml = out.toString();
          h = ys.last - n.t + gap * 0.15;
        } else if (e.lines > 1) {
          final vs = fit(v, n.vs, cw, lines: e.lines, bold: n.vb, el: n.el);
          // 1.30: السطور مكسورة بنفس قياس الحجم (لا يلتف Word بطريقته فيزيد سطراً)
          final wl = wrapLines(v, hp(vs), cw, bold: n.vb);
          final k = math.max(1, wl.length);
          xml = par(run(wl.join('\n'), vs, bold: n.vb), jc: _jcR, line: vs * 1.4, sizePt: vs, exact: true, before: before, bdr: bdr);
          h = k * vs * 1.4;
        } else {
          final vs = fit(v, n.vs, cw, bold: n.vb, el: n.el);
          xml = par(run(v, vs, bold: n.vb), jc: e.centerValue ? 'center' : _jcR, line: math.max(sz, n.vs) * 1.35, sizePt: vs, exact: true, before: before, bdr: bdr);
          h = math.max(sz, n.vs) * 1.35;
        }
        return (xml, '', 'top', before + h);
      case _K.mark:
        final e = n.el as FMark;
        final on = e.key.isNotEmpty && fmarked(values, e.key, e.option);
        final d = math.min(n.r - n.l, nh);
        // مربع اختيار عريض (كمربعات أنواع الضريبة): إطار حقيقي وعلامة ✓ في وسطه كالنموذج
        if (e.square && e.width > 0 && (n.r - n.l) > nh * 1.6) {
          final bd = ['top', 'left', 'bottom', 'right'].map((x) => border(x, 'single', math.max(0.6, m.d(e.width) * 0.8))).join();
          return (
            par(on ? run('✓', nh * 0.9, f: 'Segoe UI Symbol') : '', line: nh * 0.95, sizePt: nh * 0.8, exact: true),
            bd,
            'center',
            before + nh,
          );
        }
        final glyph = e.width <= 0 ? (on ? '✓' : '') : (e.square ? (on ? '☑' : '☐') : (on ? '◉' : '○'));
        return (
          par(run(glyph, math.max(6, d * 1.1), f: 'Segoe UI Symbol'), line: math.max(d, 7), sizePt: d, exact: true, before: before),
          '',
          'top',
          before + math.max(d, 7),
        );
      case _K.slots:
        final e = n.el as FSlots;
        final parts = slotParts(fv(values, e.key), e.kind, e.parts);
        final sz = m.d(e.size);
        final hasV = parts.any((p) => p.isNotEmpty);
        final bd = e.box ? ['top', 'left', 'bottom', 'right'].map((s) => border(s, 'single', 0.9)).join() : '';
        final pad = math.max(0.0, (nh - sz * 1.3) / 2);
        if (!hasV && e.placeholder.isNotEmpty) {
          final ts = fit(e.placeholder, m.d(e.sepSize ?? e.size), cw - 4);
          return (par(run(e.placeholder, ts, rtl: false), line: sz * 1.3, sizePt: ts, bidi: false, exact: true, before: pad), bd, 'top', nh);
        }
        // 1.29: الأجزاء في خلايا بعرض نسب sepAt كما في PDF، فالفواصل في أماكنها والخانة فارغة أو مملوءة.
        // بلا إطار وبلا فاصل (نموذج 25): قوس بخطوط بين الأجزاء وتحتها، كأقواس PDF.
        final bracket = !e.box && e.sep.isEmpty;
        final at = e.sepAt ?? [for (var i = 1; i < e.parts; i++) i / e.parts];
        final edges = [0.0, ...at, 1.0];
        final ss = m.d(e.sepSize ?? e.size);
        final sepW = e.sep.isEmpty ? 0.0 : tw(e.sep, ss) + 2;
        final cells = <_Cell>[]; // من اليمين لليسار
        for (var i = 0; i < edges.length - 1; i++) {
          final idx = e.kind == FKind.date ? i : parts.length - 1 - i;
          final t = idx >= 0 && idx < parts.length ? parts[idx] : '';
          var w = (edges[i + 1] - edges[i]) * cw;
          if (sepW > 0) w -= (i > 0 ? sepW / 2 : 0) + (i < edges.length - 2 ? sepW / 2 : 0);
          w = math.max(2, w);
          final ts = t.isEmpty ? sz : fit(t, sz, w - 2);
          cells.add((w, par(t.isEmpty ? '' : run(t, ts, rtl: false), line: sz * 1.3, sizePt: ts, bidi: false, exact: true), '', 'center'));
          if (sepW > 0 && i < edges.length - 2) {
            cells.add((sepW, par(run(e.sep, ss, rtl: false), line: sz * 1.3, sizePt: ss, bidi: false, exact: true), '', 'center'));
          }
        }
        return (slotTable(cells, nh, bracket: bracket), bd, 'top', nh);
      case _K.emblem:
        final e = n.el as FEmblem;
        final d = m.d(e.d);
        return (par(image(d), line: d + 1, sizePt: 10, before: before), '', 'top', before + d + 1);
      case _K.pill:
        final e = n.el as FPill;
        final sz = m.d(e.size);
        final bd = ['top', 'left', 'bottom', 'right'].map((s) => border(s, 'single', e.width * 0.8)).join();
        final pad = math.max(0.0, (nh - sz * 1.35) / 2);
        return (par(run(e.text, sz, bold: true), line: sz * 1.35, sizePt: sz, exact: true, before: pad), bd, 'top', nh);
      case _K.hline:
        final ln = n.el as _Ln;
        final val = switch (ln.$5) {
          FLine.dotted => 'dotted',
          FLine.dashed => 'dashed',
          FLine.solid => 'single',
        };
        final w = (math.max(0.5, m.d(ln.$6) * 0.8) * 8).round().clamp(2, 96);
        return (
          par(
            '',
            line: math.max(1.0, nh - 1),
            sizePt: 1,
            exact: true,
            before: before,
            bdr: '<w:pBdr><w:bottom w:val="$val" w:sz="$w" w:space="0" w:color="000000"/></w:pBdr>',
          ),
          '',
          'top',
          before + nh,
        );
      case null:
        if (!simpleBox(n)) return null;
        // مربع خانة: محتواه في نفس الخلية بحدود الإطار (يبدأ من أعلى الصف بإزاحته)
        final kid = n.kids.isEmpty ? null : n.kids.first;
        final inner = kid == null ? null : cellOf(kid, width: cw - 4, before: math.max(0, kid.t - n.t - 1.4));
        return (
          before > 0.3 ? '${spacerIn(before)}${inner?.$1 ?? _tail}' : (inner?.$1 ?? _tail),
          boxBorders(n),
          'top',
          before + nh,
        );
    }
  }

  /// فراغ رأسي داخل خلية قبل محتواها.
  String spacerIn(double h) =>
      '<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="${_tw(math.max(0.6, h))}" w:lineRule="exact"/>'
      '<w:rPr><w:sz w:val="2"/><w:szCs w:val="2"/></w:rPr></w:pPr></w:p>';

  /// إطار: خلية بحدود في مكانه، محتواها صفوفه؛ والإطار بخطوط داخلية جدول حقيقي.
  _X boxXml(_N bx, double l, double r) {
    final e = bx.el as FRect;
    final w = math.max(0.6, m.d(e.width) * 0.8);
    final val = switch (e.style) {
      FLine.dotted => 'dotted',
      FLine.dashed => 'dashed',
      FLine.solid => 'single',
    };
    final sh = e.shadow > 0 ? w + m.d(e.shadow) * 0.6 : w;
    final bd = [
      border('top', val, w),
      border('left', val, w),
      border('bottom', val, sh),
      border('right', val, sh),
    ].join();
    final br = math.min(bx.r, r), bl = math.max(bx.l, l);
    final gapR = r - br, gapL = bl - l;
    final bh = bx.b - bx.t;
    final solid = bx.lines.where((ln) => ln.$5 != FLine.dotted);
    final hs = solid
        .where((ln) => (ln.$2 - ln.$4).abs() <= 1 && (ln.$1 - ln.$3).abs() >= (bx.r - bx.l) * 0.5)
        .map((ln) => ln.$2)
        .toList()
      ..sort();
    final vs = solid
        .where((ln) => (ln.$1 - ln.$3).abs() <= 1 && (ln.$2 - ln.$4).abs() >= math.min(8, bh * 0.3))
        .toList();
    if (hs.isEmpty && vs.isEmpty) {
      final (inner, ih) = flowOf(bx.kids, bl + 3, br - 3, bx.t + 2.5);
      final cells = <_Cell>[
        if (gapR > 0.3) (gapR, '', '', 'top'),
        (br - bl, inner, bd, 'top'),
        if (gapL > 0.3) (gapL, '', '', 'top'),
      ];
      return (table([cells], [bh]), math.max(bh, ih + 2 + (inner.endsWith('</w:tbl>') ? 0.6 : 0)));
    }
    // خطوط أفقية جزئية (تحت عنوان يجمع عدة أعمدة): صف إضافي، والأعمدة التي لا يمر بها تُدمج رأسياً
    final hLines = solid.where((ln) => (ln.$2 - ln.$4).abs() <= 1 && (ln.$1 - ln.$3).abs() >= 8).toList();
    final partial = hLines
        .where((ln) => (ln.$1 - ln.$3).abs() < (bx.r - bx.l) * 0.5)
        .map((ln) => ln.$2)
        .toList();
    final ys = <double>[bx.t];
    for (final y in {...hs, ...partial}.toList()..sort()) {
      if (y - ys.last > 3 && bx.b - y > 3) ys.add(y);
    }
    ys.add(bx.b);
    // هل يمر خط أفقي عند [y] تحت المدى [x1..x0]؟
    bool covered(double y, double x1, double x0) {
      if ((y - bx.t).abs() < 1 || (y - bx.b).abs() < 1) return true;
      for (final ln in hLines) {
        if ((ln.$2 - y).abs() > 1.5) continue;
        final a = math.min(ln.$1, ln.$3), z = math.max(ln.$1, ln.$3);
        if (math.min(z, x0) - math.max(a, x1) > (x0 - x1) * 0.5) return true;
      }
      return false;
    }

    final rows = <List<_Cell>>[];
    final heights = <double>[];
    var total = 0.0;
    final rest = [...bx.kids];
    for (var i = 0; i < ys.length - 1; i++) {
      final y0 = ys[i], y1 = ys[i + 1], ym = (y0 + y1) / 2;
      final xs = <double>[br];
      final vx = vs
          .where((ln) => math.min(ln.$2, ln.$4) <= ym && math.max(ln.$2, ln.$4) >= ym)
          .map((ln) => ln.$1)
          .toList()
        ..sort((a, b) => b.compareTo(a));
      for (final x in vx) {
        if (xs.last - x > 3 && x - bl > 3) xs.add(x);
      }
      xs.add(bl);
      final cells = <_Cell>[if (gapR > 0.3) (gapR, '', '', 'top')];
      var rh = y1 - y0;
      for (var j = 0; j < xs.length - 1; j++) {
        final x0 = xs[j], x1 = xs[j + 1];
        // خلية تكمل خلية فوقها (لا خط بينهما)
        if (!covered(y0, x1, x0)) {
          cells.add((x0 - x1, '', 'VM:continue|$bd', 'center'));
          continue;
        }
        // امتداد الخلية لأسفل حتى أول خط يمر تحتها
        var k = i + 1;
        while (k < ys.length - 1 && !covered(ys[k], x1, x0)) {
          k++;
        }
        final yEnd = ys[k];
        final merged = k > i + 1;
        final inCell = rest
            .where((n) => n.cx <= x0 + 1 && n.cx >= x1 - 1 && n.cy >= y0 - 1 && n.cy <= yEnd + 1)
            .toList();
        rest.removeWhere(inCell.contains);
        for (final n in inCell) {
          // العنصر لا يتجاوز خليته
          n.l = math.max(n.l, x1 + 1);
          n.r = math.min(n.r, x0 - 1);
        }
        final bdx = merged ? 'VM:restart|$bd' : bd;
        final single = inCell.length == 1 && !inCell.first.isBox && inCell.first.k != _K.labeled;
        if (single) {
          final c = cellOf(inCell.first, width: x0 - x1 - 2)!;
          cells.add((x0 - x1, c.$1, bdx, 'center'));
          if (!merged) rh = math.max(rh, c.$4 - (inCell.first.t - y0) + 2);
        } else {
          final (x, h) = flowOf(inCell, x1 + 2, x0 - 2, y0 + 2);
          cells.add((x0 - x1, x, bdx, 'top'));
          if (!merged) rh = math.max(rh, h + 1 + (x.endsWith('</w:tbl>') ? 0.6 : 0));
        }
      }
      if (gapL > 0.3) cells.add((gapL, '', '', 'top'));
      rows.add(cells);
      heights.add(y1 - y0);
      total += rh;
    }
    return (table(rows, heights), total);
  }

  // ---------------- المنطقة المتدفقة (صحيفة الطعن) ----------------

  String flow(FFlow f, double l, double r) {
    final out = StringBuffer();
    final fr = m.x(f.x1), fl = m.x(f.x2);
    final width = fr - fl;
    for (final b in f.blocks) {
      final t = flowBlockText(b, values);
      if (t == null) continue;
      final sz = m.d(b.size);
      final ind = '<w:ind w:left="${_tw(math.max(0, fl - l))}" w:right="${_tw(math.max(0, r - fr) + m.d(b.indent))}"/>';
      out.write(spacer(m.d(b.before)));
      if (b.rule) {
        out.write(par(
          '',
          line: 1,
          sizePt: 1,
          bdr: '<w:pBdr><w:bottom w:val="single" w:sz="8" w:space="1" w:color="000000"/></w:pBdr>',
          pPrExtra: ind,
        ));
        continue;
      }
      if (b.pairs.isNotEmpty) {
        final cells = <_Cell>[];
        var cur = r;
        if (r - fr > 0.3) {
          cells.add((r - fr, '', '', 'bottom'));
          cur = fr;
        }
        final pairs = [...b.pairs]..sort((a, z) => a.at.compareTo(z.at));
        for (var i = 0; i < pairs.length; i++) {
          final pr = pairs[i];
          final x = fr - width * pr.at;
          if (cur - x > 0.3) {
            cells.add((cur - x, '', '', 'bottom'));
            cur = x;
          }
          final next = i + 1 < pairs.length ? fr - width * pairs[i + 1].at : fl;
          // العنوان وقيمته في فقرة واحدة، والقيمة تصغر لتسع مكانها كما في PDF (فلا تلتف ولا تلتصق بالتالي)
          final cw = cur - next;
          final v = formValueText(values, pr.key, words: pr.words);
          final lw = tw(pr.label, sz, bold: b.bold);
          final spW = math.max(0.5, tw('          ', sz) / 10);
          final avail = cw - lw - 2 * spW - 10;
          final availV = cw - tw(pr.label, hp(sz), bold: b.bold) - 2 * spW - 3; // 1.30: هامش 3 بدل 10
          final vsz = v.isEmpty ? sz : fit(v, sz, availV, bold: b.bold, el: pr);
          cells.add((
            cw,
            // 1.29: الفارغة نقط حتى الزوج التالي كما في PDF
            par('${run(pr.label, sz, bold: b.bold)}${v.isEmpty ? (pr.dots && avail > 20 ? '${run(' ', sz)}${dotsRun(avail - 8, sz * 0.9)}' : '') : '${run('  ', sz)}${run(v, vsz, bold: b.bold)}'}', jc: _jcR, line: sz * 1.3, sizePt: sz),
            '',
            'bottom',
          ));
          cur = next;
        }
        if (cur - l > 0.3) cells.add((cur - l, '', '', 'bottom'));
        out.write(table([cells], [sz * 1.4]));
        continue;
      }
      final jc = b.align == FAlign.center ? 'center' : 'both';
      for (final p in t.split('\n')) {
        out.write(par(
          '${b.bullet ? run('•  ', sz) : ''}${run(p, sz, bold: b.bold, underline: b.underline)}',
          jc: jc,
          line: sz * 1.45,
          sizePt: sz,
          pPrExtra: ind,
          keepNext: b.underline, // 1.26: عنوان القسم لا يبقى وحده آخر الصفحة
        ));
      }
    }
    return out.toString();
  }

  String build() {
    final body = StringBuffer();
    for (var i = 0; i < def.pages.length; i++) {
      m = FMap(def, i);
      final els = def.pages[i];
      final top = collect(i, els);
      final flows = els.whereType<FFlow>().toList();
      if (flows.isNotEmpty) {
        final fy = m.y(flows.first.y);
        top.removeWhere((n) => n.t > fy + 2);
      }
      body.write(flowOf(top, _pageL, _pageR, _pageT, pageBreak: i > 0).$1);
      for (final f in flows) {
        body.write(flow(f, _pageL, _pageR));
      }
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<w:body>$body$_tail'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="${_tw(_pageT)}" w:right="${_tw(kA4W - _pageR)}" w:bottom="${_tw(2)}" '
        'w:left="${_tw(_pageL)}" w:header="0" w:footer="0" w:gutter="0"/>'
        '<w:bidi/></w:sectPr></w:body></w:document>';
  }
}

/// يخفي الخط المضمّن كما تطلب مواصفة Word (XOR لأول 32 بايت بمفتاح الـGUID مقلوباً).
Uint8List _obfuscate(Uint8List font, String guid) {
  final hex = guid.replaceAll(RegExp(r'[{}\-]'), '');
  final key = [for (var i = 0; i < 16; i++) int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16)].reversed.toList();
  final out = Uint8List.fromList(font);
  for (var i = 0; i < 32 && i < out.length; i++) {
    out[i] ^= key[i % 16];
  }
  return out;
}

const _kFontName = 'IBM Plex Sans Arabic';
const _kKeyR = '{6A3C2B1E-4D5F-4A7B-9C8D-1E2F3A4B5C6D}';
const _kKeyB = '{7B4D3C2F-5E6A-4B8C-AD9E-2F3A4B5C6D7E}';

/// ملف Word للنموذج. [emblemPng] صورة الشعار.
/// مع [fontRegular] و[fontBold] يُضمَّن خط النموذج نفسه في الملف، فيظهر Word بنفس مقاسات PDF.
Uint8List formDocx(
  FormDef def,
  FValues values,
  Uint8List emblemPng, {
  Uint8List? fontRegular,
  Uint8List? fontBold,
  String? wordFont,
  String measureFont = 'IBMPlexSansArabic',
  Map<Object, (double, double)>? debugSizes,
}) {
  final embed = fontRegular != null;
  final wf = wordFont ?? (embed ? _kFontName : 'Arial');
  final doc = _W(def, formPrepared(def, values), wf, measureFont, formValueScales(def, values, font: measureFont), debugSizes).build();
  const ct =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Default Extension="png" ContentType="image/png"/>'
      '<Default Extension="odttf" ContentType="application/vnd.openxmlformats-officedocument.obfuscatedFont"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '<Override PartName="/word/settings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>'
      '<Override PartName="/word/fontTable.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.fontTable+xml"/>'
      '</Types>';
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  const docRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '<Relationship Id="rIdSettings" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings" Target="settings.xml"/>'
      '<Relationship Id="rIdFonts" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/fontTable" Target="fontTable.xml"/>'
      '<Relationship Id="rIdEmblem" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/emblem.png"/>'
      '</Relationships>';
  final fontRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '${embed ? '<Relationship Id="rIdF1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/font" Target="fonts/font1.odttf"/>' : ''}'
      '${fontBold != null ? '<Relationship Id="rIdF2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/font" Target="fonts/font2.odttf"/>' : ''}'
      '</Relationships>';
  final fontTable =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:fonts xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:font w:name="$wf"><w:charset w:val="B2"/><w:family w:val="swiss"/><w:pitch w:val="variable"/>'
      '${embed ? '<w:embedRegular r:id="rIdF1" w:fontKey="$_kKeyR"/>' : ''}'
      '${fontBold != null ? '<w:embedBold r:id="rIdF2" w:fontKey="$_kKeyB"/>' : ''}'
      '</w:font><w:font w:name="Segoe UI Symbol"><w:family w:val="swiss"/></w:font></w:fonts>';
  final styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="$wf" w:hAnsi="$wf" w:cs="$wf"/>'
      '<w:sz w:val="22"/><w:szCs w:val="22"/><w:lang w:val="ar-EG" w:bidi="ar-EG"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:bidi/><w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:pPr><w:bidi/></w:pPr></w:style>'
      '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/>'
      '<w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/>'
      '<w:bottom w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>'
      '</w:styles>';
  final settings =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '${embed ? '<w:embedTrueTypeFonts/>' : ''}'
      '<w:defaultTabStop w:val="720"/><w:compat><w:compatSetting w:name="compatibilityMode" '
      'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat>'
      '</w:settings>';
  final a = Archive();
  void add(String name, List<int> data) => a.addFile(ArchiveFile(name, data.length, data));
  add('[Content_Types].xml', utf8.encode(ct));
  add('_rels/.rels', utf8.encode(rels));
  add('word/document.xml', utf8.encode(doc));
  add('word/_rels/document.xml.rels', utf8.encode(docRels));
  add('word/styles.xml', utf8.encode(styles));
  add('word/settings.xml', utf8.encode(settings));
  add('word/fontTable.xml', utf8.encode(fontTable));
  add('word/_rels/fontTable.xml.rels', utf8.encode(fontRels));
  if (embed) add('word/fonts/font1.odttf', _obfuscate(fontRegular, _kKeyR));
  if (fontBold != null) add('word/fonts/font2.odttf', _obfuscate(fontBold, _kKeyB));
  add('word/media/emblem.png', emblemPng);
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}
