/// كتابة النموذج إلى Word (docx) بنفس المواضع: كل نص وخانة في مربع نص مثبت على الصفحة،
/// والخطوط والإطارات والدوائر أشكال، والشعار صورة. النص كله قابل للتعديل في Word.
/// المنطقة المتدفقة (صحيفة الطعن) فقرات عادية تتابع على الصفحات.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'form_dsl.dart';
import 'form_paint.dart';

const _emu = 12700; // لكل نقطة

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

class _Docx {
  _Docx(this.def, this.values, this.font, this.measureFont)
    : m = FMap(def);
  final FormDef def;
  final FValues values;
  final String font; // خط Word
  final String measureFont; // خط القياس (نفس خط الرسم)
  FMap m;
  int _id = 1;
  final body = StringBuffer();
  var anchors = StringBuffer();

  int e(double pt) => (pt * _emu).round();

  String _rPr(double sizePt, {bool bold = false, bool underline = false, String color = '000000'}) {
    final hs = (sizePt * 2).round();
    return '<w:rPr><w:rFonts w:ascii="$font" w:hAnsi="$font" w:cs="$font"/>'
        '${bold ? '<w:b/><w:bCs/>' : ''}'
        '${underline ? '<w:u w:val="single"/>' : ''}'
        '<w:color w:val="$color"/>'
        '<w:sz w:val="$hs"/><w:szCs w:val="$hs"/><w:rtl/></w:rPr>';
  }

  String _para(
    String text,
    double sizePt, {
    bool bold = false,
    bool underline = false,
    String jc = 'right',
    String color = '000000',
    double line = 0,
  }) {
    final runs = StringBuffer();
    final parts = text.split('\n');
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) runs.write('<w:r>${_rPr(sizePt)}<w:br/></w:r>');
      runs.write(
        '<w:r>${_rPr(sizePt, bold: bold, underline: underline, color: color)}'
        '<w:t xml:space="preserve">${_x(parts[i])}</w:t></w:r>',
      );
    }
    final sp = line > 0
        ? '<w:spacing w:before="0" w:after="0" w:line="${(line * 20).round()}" w:lineRule="exact"/>'
        : '<w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/>';
    return '<w:p><w:pPr><w:bidi/>$sp<w:jc w:val="$jc"/></w:pPr>$runs</w:p>';
  }

  String _anchorOpen(double x, double y, double w, double h) {
    final id = _id++;
    return '<wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" relativeHeight="${251658240 + id}" '
        'behindDoc="0" locked="0" layoutInCell="1" allowOverlap="1">'
        '<wp:simplePos x="0" y="0"/>'
        '<wp:positionH relativeFrom="page"><wp:posOffset>${e(x)}</wp:posOffset></wp:positionH>'
        '<wp:positionV relativeFrom="page"><wp:posOffset>${e(y)}</wp:posOffset></wp:positionV>'
        '<wp:extent cx="${e(math.max(w, 0.5))}" cy="${e(math.max(h, 0.5))}"/>'
        '<wp:effectExtent l="0" t="0" r="0" b="0"/><wp:wrapNone/>'
        '<wp:docPr id="$id" name="s$id"/><wp:cNvGraphicFramePr/>';
  }

  void _wsp(String inner, double x, double y, double w, double h) {
    anchors.write(
      '<w:r><mc:AlternateContent><mc:Choice Requires="wps"><w:drawing>'
      '${_anchorOpen(x, y, w, h)}'
      '<a:graphic><a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape">'
      '<wps:wsp>$inner</wps:wsp></a:graphicData></a:graphic></wp:anchor></w:drawing>'
      '</mc:Choice><mc:Fallback/></mc:AlternateContent></w:r>',
    );
  }

  String _ln(double width, FLine style, {bool none = false}) {
    if (none) return '<a:ln><a:noFill/></a:ln>';
    final dash = switch (style) {
      FLine.dotted => '<a:prstDash val="sysDot"/>',
      FLine.dashed => '<a:prstDash val="dash"/>',
      FLine.solid => '',
    };
    return '<a:ln w="${e(m.d(width))}"><a:solidFill><a:srgbClr val="000000"/></a:solidFill>$dash</a:ln>';
  }

  /// مربع نص.
  void textBox(
    String text,
    double xPt,
    double yPt,
    double wPt,
    double sizePt, {
    bool bold = false,
    bool underline = false,
    String jc = 'right',
    String color = '000000',
    double? hPt,
    double line = 0,
  }) {
    final h = hPt ?? sizePt * 1.6 * (text.split('\n').length);
    _wsp(
      '<wps:cNvSpPr txBox="1"/><wps:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${e(wPt)}" cy="${e(h)}"/></a:xfrm>'
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/>${_ln(0, FLine.solid, none: true)}</wps:spPr>'
      '<wps:txbx><w:txbxContent>${_para(text, sizePt, bold: bold, underline: underline, jc: jc, color: color, line: line)}</w:txbxContent></wps:txbx>'
      '<wps:bodyPr rot="0" vert="horz" wrap="square" lIns="0" tIns="0" rIns="0" bIns="0" anchor="t" anchorCtr="0"><a:noAutofit/></wps:bodyPr>',
      xPt,
      yPt,
      wPt,
      h,
    );
  }

  void shape(
    String prst,
    double xPt,
    double yPt,
    double wPt,
    double hPt, {
    double width = 1,
    FLine style = FLine.solid,
    bool flipV = false,
    String fill = '<a:solidFill><a:srgbClr val="FFFFFF"/></a:solidFill>',
    String av = '<a:avLst/>',
    bool noLine = false,
  }) {
    _wsp(
      '<wps:cNvSpPr/><wps:spPr><a:xfrm${flipV ? ' flipV="1"' : ''}><a:off x="0" y="0"/><a:ext cx="${e(math.max(wPt, 0.5))}" cy="${e(math.max(hPt, 0.5))}"/></a:xfrm>'
      '<a:prstGeom prst="$prst">$av</a:prstGeom>$fill${_ln(width, style, none: noLine)}</wps:spPr>'
      '<wps:bodyPr rot="0" vert="horz" wrap="square" lIns="0" tIns="0" rIns="0" bIns="0" anchor="ctr"><a:noAutofit/></wps:bodyPr>',
      xPt,
      yPt,
      wPt,
      hPt,
    );
  }

  void line(double x1, double y1, double x2, double y2, double width, FLine st) {
    final x = math.min(x1, x2), y = math.min(y1, y2);
    final flip = (x2 - x1) * (y2 - y1) < 0;
    shape(
      'line',
      x,
      y,
      (x2 - x1).abs(),
      (y2 - y1).abs(),
      width: width,
      style: st,
      flipV: flip,
      fill: '<a:noFill/>',
    );
  }

  void image(double xPt, double yPt, double wPt, double hPt) {
    final id = _id++;
    anchors.write(
      '<w:r><w:drawing>${_anchorOpen(xPt, yPt, wPt, hPt)}'
      '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:pic><pic:nvPicPr><pic:cNvPr id="$id" name="emblem"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rIdEmblem"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${e(wPt)}" cy="${e(hPt)}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
      '</pic:pic></a:graphicData></a:graphic></wp:anchor></w:drawing></w:r>',
    );
  }

  double tw(String t, double sizePt, {bool bold = false}) =>
      formTextWidth(t, sizePt, bold: bold, font: measureFont);

  /// مربع نص سطر واحد بحافة اليمين أو الوسط أو اليسار.
  void text1(
    String t,
    double xPt,
    double yPt,
    double sizePt, {
    bool bold = false,
    bool underline = false,
    FAlign align = FAlign.right,
    String color = '000000',
  }) {
    var w = tw(t, sizePt, bold: bold) * 1.5 + 10;
    var left = switch (align) {
      FAlign.right => xPt - w,
      FAlign.center => xPt - w / 2,
      FAlign.left => xPt,
    };
    if (left < 2) {
      w -= 2 - left;
      left = 2;
    }
    textBox(
      t,
      left,
      yPt,
      w,
      sizePt,
      bold: bold,
      underline: underline,
      jc: switch (align) {
        FAlign.right => 'right',
        FAlign.center => 'center',
        FAlign.left => 'left',
      },
      color: color,
    );
  }

  void dotsText(double xr, double xl, double yPt, double sizePt) {
    final w = xr - xl;
    if (w < 6) return;
    final dw = tw('.', sizePt);
    final n = math.max(3, (w / dw * 0.92).floor());
    textBox('.' * n, xl, yPt, w, sizePt, jc: 'left');
  }

  void page(List<FE> els) {
    const vcol = '0A2A6B';
    for (final el in els) {
      switch (el) {
        case FRect():
          final x = m.x(el.x), y = m.y(el.y), w = m.d(el.w), h = m.d(el.h);
          if (el.shadow > 0) {
            final sh = m.d(el.shadow);
            const g = '<a:solidFill><a:srgbClr val="B4B4B4"/></a:solidFill>';
            shape('rect', x + w, y + sh, sh, h, fill: g, noLine: true);
            shape('rect', x + sh, y + h, w, sh, fill: g, noLine: true);
          }
          shape(
            el.radius > 0 ? 'roundRect' : 'rect',
            x,
            y,
            w,
            h,
            width: el.width,
            style: el.style,
            fill: '<a:noFill/>',
            av: el.radius > 0
                ? '<a:avLst><a:gd name="adj" fmla="val ${(math.min(50000, el.radius / math.min(el.w, el.h) * 100000)).round()}"/></a:avLst>'
                : '<a:avLst/>',
          );
        default:
          break;
      }
    }
    for (final el in els) {
      switch (el) {
        case FText():
          final sz = m.d(el.size);
          if (el.w != null) {
            final w = m.d(el.w!);
            final left = switch (el.align) {
              FAlign.right => m.x(el.x) - w,
              FAlign.center => m.x(el.x) - w / 2,
              FAlign.left => m.x(el.x),
            };
            final lines = (tw(el.text, sz, bold: el.bold) / w).ceil() + 1;
            textBox(
              el.text,
              left,
              m.y(el.y),
              w,
              sz,
              bold: el.bold,
              underline: el.underline,
              jc: el.align == FAlign.center ? 'center' : 'both',
              hPt: sz * el.lineH * lines * 1.1,
            );
          } else {
            text1(
              el.text,
              m.x(el.x),
              m.y(el.y),
              sz,
              bold: el.bold,
              underline: el.underline,
              align: el.align,
            );
          }
        case FLabeled():
          final sz = m.d(el.size);
          final lw = tw(el.label, sz, bold: el.bold);
          text1(el.label, m.x(el.x), m.y(el.y), sz, bold: el.bold);
          final vStart = m.x(el.x) - lw * 1.15 - m.d(el.gap) - 2;
          final v = formValueText(values, el.key, words: el.words);
          final vs = m.d(el.vsize ?? el.size * 0.97);
          var used = 0.0;
          if (v.isNotEmpty) {
            used = math.min(tw(v, vs) * 1.12 + 6, vStart - m.x(el.xEnd));
            textBox(v, vStart - used, m.y(el.y), used, vs, color: vcol, hPt: vs * 1.6 * ((tw(v, vs) * 1.12) / used).ceil());
          }
          if (el.dots) {
            final from = vStart - used - 3;
            if (from > m.x(el.xEnd) + 6) dotsText(from, m.x(el.xEnd), m.y(el.y), sz);
          }
          if (el.tail.isNotEmpty) text1(el.tail, m.x(el.xEnd), m.y(el.y), sz);
        case FField():
          final v = formValueText(values, el.key, words: el.words);
          final sz = m.d(el.size);
          if (v.isEmpty) {
            if (el.empty.isNotEmpty)
              text1(el.empty, m.x(el.x), m.y(el.y), m.d(el.emptySize ?? el.size));
            break;
          }
          final w = m.d(el.w);
          final need = tw(v, sz) * 1.1;
          final lines = math.max(1, math.min(el.lines, (need / w).ceil()));
          textBox(
            v,
            m.x(el.x) - w,
            m.y(el.y),
            w,
            need > w * el.lines ? sz * 0.8 : sz,
            color: vcol,
            jc: switch (el.align) {
              FAlign.right => 'right',
              FAlign.center => 'center',
              FAlign.left => 'left',
            },
            hPt: sz * 1.5 * lines,
          );
        case FDots():
          final y = m.y(el.y);
          line(m.x(el.x1), y, m.x(el.x2), y, el.r * 1.6, FLine.dotted);
        case FLineE():
          line(m.x(el.x1), m.y(el.y1), m.x(el.x2), m.y(el.y2), el.width, el.style);
        case FPill():
          shape(
            'roundRect',
            m.x(el.x),
            m.y(el.y),
            m.d(el.w),
            m.d(el.h),
            width: el.width,
            av: '<a:avLst><a:gd name="adj" fmla="val 50000"/></a:avLst>',
          );
          final sz = m.d(el.size);
          text1(
            el.text,
            m.x(el.x + el.w / 2),
            m.y(el.y + el.h / 2) - sz * 0.75,
            sz,
            bold: true,
            align: FAlign.center,
          );
        case FMark():
          final x = m.x(el.x), y = m.y(el.y), d = m.d(el.d), hh = m.d(el.h ?? el.d);
          final on = el.key.isNotEmpty && fmarked(values, el.key, el.option);
          if (el.width > 0) {
            shape(
              el.square ? (el.rounded ? 'roundRect' : 'rect') : 'ellipse',
              x,
              y,
              d,
              hh,
              width: el.width,
            );
          }
          if (on) {
            if (el.square) {
              final q = math.min(d, hh);
              text1('✓', x + d / 2, y + hh / 2 - q * 0.8, q * 1.1, bold: true, align: FAlign.center, color: vcol);
            } else {
              shape(
                'ellipse',
                x + d * 0.24,
                y + d * 0.24,
                d * 0.52,
                d * 0.52,
                fill: '<a:solidFill><a:srgbClr val="$vcol"/></a:solidFill>',
                noLine: true,
              );
            }
          }
        case FSlots():
          final x = m.x(el.x), y = m.y(el.y), w = m.d(el.w), h = m.d(el.h);
          if (el.box) shape('rect', x, y, w, h, width: 1.1, fill: '<a:noFill/>');
          final at = el.sepAt ?? [for (var i = 1; i < el.parts; i++) i / el.parts];
          final sz = m.d(el.size);
          final emptyV = fv(values, el.key).isEmpty;
          if (emptyV && el.placeholder.isNotEmpty) {
            text1(el.placeholder, x + w / 2, y + h / 2 - sz * 0.75, m.d(el.sepSize ?? el.size), align: FAlign.center);
            break;
          }
          for (final a in at) {
            text1(el.sep, x + w - w * a, y + h / 2 - sz * 0.75, m.d(el.sepSize ?? el.size), align: FAlign.center);
          }
          final parts = slotParts(fv(values, el.key), el.kind, el.parts);
          final edges = [0.0, ...at, 1.0];
          for (var i = 0; i < parts.length && i < edges.length - 1; i++) {
            final idx = el.kind == FKind.date ? i : parts.length - 1 - i;
            final t = parts[idx];
            if (t.isEmpty) continue;
            final xr = x + w - w * edges[i], xl = x + w - w * edges[i + 1];
            text1(t, (xr + xl) / 2, y + h / 2 - sz * 0.75, sz * 0.95, align: FAlign.center, color: vcol);
          }
        case FEmblem():
          image(m.x(el.x), m.y(el.y), m.d(el.d), m.d(el.d));
        default:
          break;
      }
    }
  }

  /// فقرات المنطقة المتدفقة.
  String flow(FFlow f) {
    final out = StringBuffer();
    final widthPt = m.d(f.x1 - f.x2);
    for (final b in f.blocks) {
      final t = flowBlockText(b, values);
      if (t == null) continue;
      final sz = m.d(b.size);
      final before = (m.d(b.before) * 20).round();
      final ind = (m.d(b.indent) * 20).round();
      if (b.rule) {
        out.write(
          '<w:p><w:pPr><w:bidi/><w:pBdr><w:bottom w:val="single" w:sz="8" w:space="1" w:color="000000"/></w:pBdr>'
          '<w:spacing w:before="$before" w:after="60"/></w:pPr></w:p>',
        );
        continue;
      }
      if (b.pairs.isNotEmpty) {
        // سطر عناوين وقيم بعلامات جدولة مقاسة من اليمين
        final tabs = StringBuffer('<w:tabs>');
        for (final pr in b.pairs.skip(1)) {
          tabs.write('<w:tab w:val="right" w:pos="${(widthPt * pr.at * 20).round()}"/>');
        }
        tabs.write('</w:tabs>');
        final runs = StringBuffer();
        for (var i = 0; i < b.pairs.length; i++) {
          final pr = b.pairs[i];
          if (i > 0) runs.write('<w:r>${_rPr(sz)}<w:tab/></w:r>');
          if (i == 0 && pr.at > 0) {
            // إزاحة البداية
          }
          runs.write('<w:r>${_rPr(sz, bold: b.bold)}<w:t xml:space="preserve">${_x(pr.label)} </w:t></w:r>');
          final v = formValueText(values, pr.key, words: pr.words);
          if (v.isNotEmpty)
            runs.write('<w:r>${_rPr(pr.big ? sz * 1.12 : sz, bold: pr.big, color: '0A2A6B')}<w:t xml:space="preserve">${_x(v)}</w:t></w:r>');
        }
        final ind0 = (widthPt * b.pairs.first.at * 20).round();
        out.write(
          '<w:p><w:pPr><w:bidi/>$tabs<w:spacing w:before="$before" w:after="0"/>'
          '<w:ind w:right="${ind0 + ind}"/><w:jc w:val="left"/></w:pPr>$runs</w:p>',
        );
        continue;
      }
      final jc = b.align == FAlign.center ? 'center' : (b.justify ? 'both' : 'right');
      final isValue = b.key.isNotEmpty && b.text.isEmpty;
      final paras = t.split('\n');
      for (var i = 0; i < paras.length; i++) {
        out.write(
          '<w:p><w:pPr><w:bidi/><w:spacing w:before="${i == 0 ? before : 0}" w:after="0" w:line="300" w:lineRule="auto"/>'
          '${b.bullet ? '<w:ind w:right="${ind + 360}" w:hanging="360"/>' : '<w:ind w:right="$ind"/>'}'
          '<w:jc w:val="$jc"/></w:pPr>'
          '${b.bullet ? '<w:r>${_rPr(sz)}<w:t xml:space="preserve">• </w:t></w:r>' : ''}'
          '<w:r>${_rPr(sz, bold: b.bold, underline: b.underline, color: isValue ? '0A2A6B' : '000000')}<w:t xml:space="preserve">${_x(paras[i])}</w:t></w:r></w:p>',
        );
      }
    }
    return out.toString();
  }

  String build() {
    for (var i = 0; i < def.pages.length; i++) {
      anchors = StringBuffer();
      m = FMap(def, i);
      page(def.pages[i]);
      final flows = def.pages[i].whereType<FFlow>().toList();
      if (i > 0) body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
      // فقرة حاملة للأشكال بارتفاع حتى بداية المنطقة المتدفقة (إن وُجدت)
      final topPt = flows.isEmpty ? 0.0 : m.y(flows.first.y) - 36;
      body.write(
        '<w:p><w:pPr><w:bidi/><w:spacing w:before="0" w:after="0" '
        'w:line="${flows.isEmpty ? 240 : math.max(240, (topPt * 20).round())}" w:lineRule="exact"/></w:pPr>$anchors</w:p>',
      );
      for (final f in flows) {
        body.write(flow(f));
      }
    }
    final flowSide = def.pages.any((p) => p.any((e) => e is FFlow))
        ? def.pages.expand((p) => p).whereType<FFlow>().first
        : null;
    final marL = flowSide == null ? 720 : (m.x(flowSide.x2) * 20).round();
    final marR = flowSide == null ? 720 : ((kA4W - m.x(flowSide.x1)) * 20).round();
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:wpc="http://schemas.microsoft.com/office/word/2010/wordprocessingCanvas" '
        'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" '
        'xmlns:o="urn:schemas-microsoft-com:office:office" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math" '
        'xmlns:v="urn:schemas-microsoft-com:vml" '
        'xmlns:wp14="http://schemas.microsoft.com/office/word/2010/wordprocessingDrawing" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:w10="urn:schemas-microsoft-com:office:word" '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml" '
        'xmlns:wpg="http://schemas.microsoft.com/office/word/2010/wordprocessingGroup" '
        'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture" '
        'mc:Ignorable="w14 wp14"><w:body>$body'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="720" w:right="$marR" w:bottom="720" w:left="$marL" w:header="0" w:footer="0" w:gutter="0"/>'
        '<w:bidi/></w:sectPr></w:body></w:document>';
  }
}

/// ملف Word للنموذج. [emblemPng] صورة الشعار.
Uint8List formDocx(
  FormDef def,
  FValues values,
  Uint8List emblemPng, {
  String wordFont = 'Arial',
  String measureFont = 'IBMPlexSansArabic',
}) {
  final doc = _Docx(def, values, wordFont, measureFont).build();
  const ct =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Default Extension="png" ContentType="image/png"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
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
      '<Relationship Id="rIdEmblem" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/emblem.png"/>'
      '</Relationships>';
  final styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="$wordFont" w:hAnsi="$wordFont" w:cs="$wordFont"/>'
      '<w:sz w:val="24"/><w:szCs w:val="24"/><w:lang w:val="ar-EG" w:bidi="ar-EG"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:bidi/><w:spacing w:after="0" w:line="240" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
      '</w:styles>';
  final a = Archive();
  void add(String name, List<int> data) =>
      a.addFile(ArchiveFile(name, data.length, data));
  add('[Content_Types].xml', utf8.encode(ct));
  add('_rels/.rels', utf8.encode(rels));
  add('word/document.xml', utf8.encode(doc));
  add('word/_rels/document.xml.rels', utf8.encode(docRels));
  add('word/styles.xml', utf8.encode(styles));
  add('word/media/emblem.png', emblemPng);
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}
