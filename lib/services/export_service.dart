import 'files.dart';
import '../core/platform.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:excel/excel.dart' as xl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/palette.dart';
import '../data/models.dart';
import '../data/tax_offices.dart';
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../data/requests.dart';
import '../logic/law6.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';
import '../widgets/nav.dart';

/// جدول تقرير يصلح للتصدير إلى Excel أو PDF.
class Report {
  Report({
    required this.title,
    required this.subtitle,
    required this.headers,
    required List<List<String>> rows,
    this.summary = '',
    this.widths,
    this.redRows = const {},
    this.fileName = 'تقرير',
  }) : rows = [for (final r in rows) [for (final v in r) reportCell(v)]];
  final String title;
  final String subtitle;
  final List<String> headers;
  final List<List<String>> rows;
  final String summary;
  final List<double>? widths;
  final Set<int> redRows;
  final String fileName;
}

const _months = 'يناير|فبراير|مارس|أبريل|مايو|يونيو|يوليو|أغسطس|سبتمبر|أكتوبر|نوفمبر|ديسمبر';
final _longDate = RegExp('(?:(?:الاثنين|الثلاثاء|الأربعاء|الخميس|الجمعة|السبت|الأحد)[ \\u00A0]+)?(?<![\\d/])(\\d{1,2})[ \\u00A0]+($_months)[ \\u00A0]+(\\d{4})(?!\\d)');
final _isoDate = RegExp(r'(?<![\d/-])(\d{4})([/-])(\d{1,2})\2(\d{1,2})(?![\d/-])');
final _padDate = RegExp(r'(?<![\d/])(\d{1,2})/(\d{1,2})/(\d{4})(?![\d/])');
const _date = r'\d{1,2}/\d{1,2}/\d{4}';
final _period = RegExp('^($_date) *[-–] *($_date)\$');

/// 1.62 (قراره): التواريخ داخل جداول التقارير أرقام فقط «يوم/شهر/سنة» بلا اسم اليوم ولا الشهر،
/// والفترة بين تاريخين: البداية فوق والنهاية تحتها.
String reportCell(String v) {
  String date(String d, String m, String y) => '${int.parse(d)}/${int.parse(m)}/$y';
  bool ok(String d, String m) => int.parse(d) >= 1 && int.parse(d) <= 31 && int.parse(m) >= 1 && int.parse(m) <= 12;
  return v
      .replaceAllMapped(_longDate, (m) => date(m[1]!, '${kMonths.indexOf(m[2]!) + 1}', m[3]!))
      .replaceAllMapped(_isoDate, (m) => ok(m[4]!, m[3]!) ? date(m[4]!, m[3]!, m[1]!) : m[0]!)
      .replaceAllMapped(_padDate, (m) => ok(m[1]!, m[2]!) ? date(m[1]!, m[2]!, m[3]!) : m[0]!)
      .split('\n')
      .map((l) => l.trim().replaceFirstMapped(_period, (m) => '${m[1]}\n${m[2]}'))
      .join('\n');
}

final _atomic = RegExp(r'^[\d٠-٩ \u00A0/\-–—.,٫٬:+%]+(?:[ \u00A0]?(?:ج|جنيه|ص|م))?$');

/// سطر لا يتجزأ: مسلسل أو رقم ملف أو تليفون أو مبلغ أو تاريخ أو وقت.
bool reportAtomic(String line) => _atomic.hasMatch(line.trim()) && RegExp('[0-9٠-٩]').hasMatch(line);

/// نص الخلية للرسم: الرقم وما معه لا ينكسر، والكلمة التي فيها «/» أو «-» لا تنقسم، والتاريخ من اليسار لليمين دائماً.
String _unbroken(String v) => v
    .split('\n')
    .map((l) {
      var t = l.trim();
      if (reportAtomic(t)) t = t.replaceAll(' ', '\u00A0');
      return t
          .replaceAllMapped(RegExp(r'(\d) (ج|جنيه|ص|م)(?=$|[ ·،,.)])'), (m) => '${m[1]}\u00A0${m[2]}')
          .replaceAllMapped(RegExp(r'(?<=[^\s])([/\-–])(?=[^\s])'), (m) => '${m[1]}\u2060')
          .replaceAllMapped(RegExp('\\d{1,2}/\u2060\\d{1,2}/\u2060\\d{4}|\\+?\\d{7,}'), (m) => '\u2066${m[0]}\u2069');
    })
    .join('\n');

const _office = 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية';
const _footer = '25 ش شامبليون، الأزاريطة، الإسكندرية · 01111058099';

/// مكتبة PDF لا تشكّل العربية تشكيلاً كاملاً (تُسقط مسافات بعد بعض الحروف، وتخطئ موضع التنوين والشدة،
/// وتعكس ترتيب الأعمدة). لذلك يُرسم كل نص عربي بمحرك نصوص Flutter نفسه (نفس ما تعرضه الشاشات)
/// ثم يوضع في الصفحة صورةً بدقة عالية، فيخرج الخط والمسافات والتنوين «اً» والاتجاه كما في التطبيق تماماً.
final _arabic = RegExp(r'[\u0600-\u06FF]');
String pdfText(String v) => v.replaceAll(' ', '\u2009 ');

class _Ras {
  _Ras(this.img, this.w, this.h);
  final pw.MemoryImage img;
  final double w, h;
  pw.Widget get widget => pw.Image(img, width: w, height: h);
}

const _scale = 3.0;

ui.Paragraph _para(String t, {required double size, required FontWeight weight, required Color color, required TextAlign align, required double height}) {
  final pb = ui.ParagraphBuilder(
    ui.ParagraphStyle(
      textDirection: ui.TextDirection.rtl,
      textAlign: align,
      fontFamily: 'IBMPlexSansArabic',
      fontSize: size * _scale,
      fontWeight: weight,
      height: height,
    ),
  )
    ..pushStyle(
      ui.TextStyle(
        color: color,
        fontFamily: 'IBMPlexSansArabic',
        fontSize: size * _scale,
        fontWeight: weight,
        height: height,
      ),
    )
    ..addText(t);
  return pb.build();
}

Future<_Ras> _ras(
  String text, {
  required double width,
  double size = 11,
  FontWeight weight = FontWeight.w400,
  Color color = const Color(0xFF1D2024),
  TextAlign align = TextAlign.right,
  double height = 1.4,
}) async {
  final t = text.trim().isEmpty ? '—' : text.trim();
  final para = _para(t, size: size, weight: weight, color: color, align: align, height: height)
    ..layout(ui.ParagraphConstraints(width: width * _scale));
  final pw0 = (width * _scale).ceil();
  final ph = para.height.ceil().clamp(1, 100000);
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawParagraph(para, Offset.zero);
  final img = await rec.endRecording().toImage(pw0, ph);
  final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer
      .asUint8List();
  img.dispose();
  return _Ras(pw.MemoryImage(bytes), width, ph / _scale);
}

/// أعمدة الجدول بعد القياس: العرض، وحجم خط كل عمود.
class ReportColumns {
  ReportColumns(this.widths, this.sizes, this.atomic);
  final List<double> widths, sizes;

  /// عمود كله أرقام أو تواريخ.
  final List<bool> atomic;
}

/// أكبر كلمة وأطول سطر في النص بحجم معيّن (بوحدة الصفحة).
(double, double) _need(String text, double size, FontWeight weight) {
  final t = text.trim().isEmpty ? '—' : text.trim();
  final para = _para(t, size: size, weight: weight, color: const Color(0xFF000000), align: TextAlign.center, height: 1.4)
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  return ((para.minIntrinsicWidth / _scale) + 0.8, (para.maxIntrinsicWidth / _scale) + 0.8);
}

const double _cellSize = 11, _headSize = 11.5;

FontWeight _cellWeight(Report r, int i, int c) =>
    (r.redRows.contains(i) && c == r.headers.length - 1) || (c == 0 && r.headers.length == 2) ? FontWeight.w600 : FontWeight.w400;

/// 1.62: عرض كل عمود من بياناته نفسها: الأرقام والتواريخ تأخذ ما يكفيها في سطر واحد (ولو بخط أصغر قليلاً)،
/// والباقي يتوزع على النصوص بحيث لا تنقسم كلمة على سطرين.
ReportColumns reportColumns(Report r, double room) {
  final n = r.headers.length;
  final rows = r.rows;
  String at(int i, int c) => c < rows[i].length ? rows[i][c] : '';
  final atomic = [
    for (var c = 0; c < n; c++)
      rows.isNotEmpty &&
          Iterable<int>.generate(rows.length).any((i) => reportAtomic(at(i, c).split('\n').first)) &&
          Iterable<int>.generate(rows.length).every((i) => at(i, c).split('\n').every((l) => l.trim().isEmpty || l.trim() == '—' || reportAtomic(l))),
  ];
  // القياس مرة واحدة بالحجم الأصلي، والعرض يتناسب مع الحجم.
  final headW = [for (final h in r.headers) _need(_unbroken(h), _headSize, FontWeight.w600)];
  final word = List.filled(n, 0.0), full = List.filled(n, 0.0);
  final seen = <(String, FontWeight), (double, double)>{};
  for (var c = 0; c < n; c++) {
    for (var i = 0; i < rows.length; i++) {
      final w = _cellWeight(r, i, c);
      final (a, b) = seen.putIfAbsent((at(i, c), w), () => _need(_unbroken(at(i, c)), _cellSize, w));
      if (a > word[c]) word[c] = a;
      if (b > full[c]) full[c] = b;
    }
  }
  var numK = 1.0, allK = 1.0;
  List<double> mins() => [
    for (var c = 0; c < n; c++)
      () {
        final k = allK * (atomic[c] ? numK : 1);
        final head = headW[c].$1 * allK;
        final cell = word[c] * k;
        return head > cell ? head : cell;
      }(),
  ];
  double sum(List<double> l) => l.fold(0, (a, b) => a + b);
  var min = mins();
  while (sum(min) > room && numK > 0.82) {
    numK -= 0.03;
    min = mins();
  }
  while (sum(min) > room && allK > 0.6) {
    allK -= 0.03;
    min = mins();
  }
  // رابط أو بريد أطول من الصفحة: يأخذ ما يبقى وينكسر، ولا يُقص شيء.
  if (sum(min) > room) {
    final over = sum(min) - room;
    final big = min.indexOf(min.reduce((a, b) => a > b ? a : b));
    min[big] = min[big] - over < 30 ? 30 : min[big] - over;
  }
  final out = [...min];
  var left = room - sum(out);
  if (left > 0) {
    // النصوص أولاً حتى تكفي سطورها، بنسب التقرير المعتادة.
    final flex = r.widths ?? List.filled(n, 1.0);
    for (var round = 0; round < 12 && left > 0.5; round++) {
      final open = [for (var c = 0; c < n; c++) if (!atomic[c] && out[c] < full[c] * allK) c];
      if (open.isEmpty) break;
      final total = open.fold<double>(0, (a, c) => a + flex[c] * (full[c] * allK - out[c]));
      final give = left;
      for (final c in open) {
        final want = full[c] * allK - out[c];
        final add = give * flex[c] * want / total;
        final take = add > want ? want : add;
        out[c] += take;
        left -= take;
      }
    }
    // ما يزيد يتوزع على كل الأعمدة بالتساوي.
    if (left > 0) {
      for (var c = 0; c < n; c++) {
        out[c] += left / n;
      }
    }
  }
  return ReportColumns(out, [for (var c = 0; c < n; c++) _cellSize * allK * (atomic[c] ? numK : 1)], atomic);
}

/// عدد سطور كل خلية كما ستُطبع (للاختبار).
@visibleForTesting
List<List<int>> reportLines(Report r) {
  final cols = reportColumns(r, kReportRoom(r.headers.length));
  return [
    for (final row in [r.headers, ...r.rows])
      [
        for (final (c, v) in row.indexed)
          (_para(_unbroken(v), size: identical(row, r.headers) ? _headSize : cols.sizes[c], weight: identical(row, r.headers) ? FontWeight.w600 : _cellWeight(r, r.rows.indexOf(row), c), color: const Color(0xFF000000), align: TextAlign.center, height: 1.4)
                ..layout(ui.ParagraphConstraints(width: cols.widths[c] * _scale)))
              .numberOfLines,
      ],
  ];
}

/// كلمات انقسمت على سطرين في خلية (للاختبار): نهاية سطر ليست نهاية كلمة.
@visibleForTesting
List<String> reportSplitWords(Report r, ReportColumns cols, int i, int c) {
  final t = _unbroken(r.rows[i][c]);
  if (t.trim().isEmpty) return const [];
  final para = _para(t, size: cols.sizes[c], weight: _cellWeight(r, i, c), color: const Color(0xFF000000), align: TextAlign.center, height: 1.4)
    ..layout(ui.ParagraphConstraints(width: cols.widths[c] * _scale));
  final out = <String>[];
  for (var at = 0; at < t.length;) {
    final end = para.getLineBoundary(ui.TextPosition(offset: at)).end;
    if (end <= at) break;
    if (end < t.length && !RegExp(r'\s').hasMatch(t[end - 1]) && !RegExp(r'\s').hasMatch(t[end])) out.add(t.substring(at, end));
    at = end < t.length && RegExp(r'\s').hasMatch(t[end]) ? end + 1 : end;
  }
  return out;
}

const double _rowPadH = 4, _cellPadH = 4, _margin = 40;

/// ما يبقى للنصوص من عرض الصفحة بعد حواف الخلايا.
double kReportRoom(int n) => PdfPageFormat.a4.width - _margin * 2 - _rowPadH * 2 - _cellPadH * 2 * n;

Future<Uint8List> buildPdf(Report r, String printedBy) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
  );
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/logo_light.png')).buffer
        .asUint8List(),
  );
  const ink = Color(0xFF1D2024);
  const mut = Color(0xFF5A606B);
  const ch = PdfColor.fromInt(0xFF23262B);
  const gold = PdfColor.fromInt(0xFFC9A45C);
  const red = Color(0xFFC0392B);
  const zebra = PdfColor.fromInt(0xFFF6F6F4);
  final now = DateTime.now();
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular));

  const page = PdfPageFormat.a4;
  const margin = _margin;
  final contentW = page.width - margin * 2;
  const logoW = 112.0;

  // الترويسة والتذييل
  final title = await _ras(
    r.title,
    width: contentW - logoW - 12,
    size: 19,
    weight: FontWeight.w700,
    height: 1.3,
  );
  final sub = await _ras(
    r.subtitle,
    width: contentW - logoW - 12,
    size: 12.5,
    color: mut,
  );
  final office = await _ras(
    _office,
    width: contentW - logoW - 12,
    size: 11.5,
    color: mut,
  );
  final half = contentW / 2 - 6;
  final dateLine = await _ras(
    'تاريخ الاستخراج: ${wdmy(now)} · ${hm(now)}',
    width: half,
    size: 11.5,
  );
  final byLine = await _ras(
    'تمت الطباعة بواسطة: ${printedBy.isEmpty ? '—' : printedBy}',
    width: half,
    size: 11.5,
    align: TextAlign.left,
  );
  final footer = await _ras(
    _footer,
    width: contentW * 0.72,
    size: 10,
    color: mut,
  );
  final summary = r.summary.isEmpty
      ? null
      : await _ras(
          r.summary,
          width: contentW,
          size: 12,
          weight: FontWeight.w600,
        );
  final empty = r.rows.isEmpty
      ? await _ras('لا توجد بيانات', width: contentW - 24, size: 11, color: mut)
      : null;

  // الجدول: أول عمود أقصى اليمين، وكل خلية مرسومة بعرض عمودها فتلتف السطور داخلها.
  final cols = reportColumns(r, kReportRoom(r.headers.length));
  final head = [
    for (var i = 0; i < r.headers.length; i++)
      await _ras(
        _unbroken(r.headers[i]),
        width: cols.widths[i],
        size: _headSize,
        weight: FontWeight.w600,
        color: const Color(0xFFFFFFFF),
        align: TextAlign.center,
      ),
  ];
  // الخلية المتكررة (تاريخ أو اسم أو حالة) تُرسم مرة واحدة، فالملف أصغر وأسرع.
  final made = <(String, int, FontWeight, Color), _Ras>{};
  final cells = <List<_Ras>>[];
  for (var i = 0; i < r.rows.length; i++) {
    final row = <_Ras>[];
    for (var c = 0; c < r.headers.length; c++) {
      final v = c < r.rows[i].length ? r.rows[i][c] : '';
      final color = r.redRows.contains(i) && c == r.headers.length - 1 ? red : ink;
      final weight = _cellWeight(r, i, c);
      row.add(
        made[(v, c, weight, color)] ??= await _ras(
          _unbroken(v),
          width: cols.widths[c],
          size: cols.sizes[c],
          weight: weight,
          color: color,
          align: TextAlign.center,
        ),
      );
    }
    cells.add(row);
  }

  pw.Widget tableRow(List<_Ras> rs, {PdfColor? bg}) => pw.Container(
    color: bg,
    padding: const pw.EdgeInsets.symmetric(horizontal: _rowPadH, vertical: 6),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        for (final x in rs)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: _cellPadH),
            child: x.widget,
          ),
      ],
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: page,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.fromLTRB(margin, 34, margin, 28),
      header: (c) => c.pageNumber > 1
          ? pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: tableRow(head, bg: ch),
            )
          : pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.SizedBox(height: 8),
                          title.widget,
                          pw.SizedBox(height: 2),
                          sub.widget,
                          office.widget,
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.SizedBox(
                      width: logoW,
                      height: 100,
                      child: pw.Image(logo, fit: pw.BoxFit.contain),
                    ),
                  ],
                ),
                pw.SizedBox(height: 12),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 7),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: ch, width: 2),
                      bottom: pw.BorderSide(color: gold, width: 1),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [dateLine.widget, byLine.widget],
                  ),
                ),
                pw.SizedBox(height: 14),
                tableRow(head, bg: ch),
              ],
            ),
      footer: (c) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColor.fromInt(0xFFE2E2DE)),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            footer.widget,
            pw.Text(
              pdfText('صفحة ${c.pageNumber} من ${c.pagesCount}'),
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColor.fromInt(0xFF5A606B),
              ),
            ),
          ],
        ),
      ),
      build: (c) => [
        for (var i = 0; i < cells.length; i++)
          tableRow(cells[i], bg: i.isOdd ? zebra : null),
        if (empty != null)
          pw.Padding(padding: const pw.EdgeInsets.all(12), child: empty.widget),
        if (summary != null) ...[pw.SizedBox(height: 12), summary.widget],
      ],
    ),
  );
  return doc.save();
}

Uint8List buildExcel(Report r, String printedBy) {
  final book = xl.Excel.createExcel();
  // ملاحظة: إعادة تسمية الورقة تُفقدها اتجاه اليمين لليسار في مكتبة excel، فتبقى الورقة الافتراضية.
  final name = book.getDefaultSheet() ?? 'Sheet1';
  final sheet = book[name];
  sheet.isRTL = true;
  final now = DateTime.now();
  final n = r.headers.length;
  const font = 'Arial';
  final titleSt = xl.CellStyle(
    bold: true,
    fontSize: 15,
    fontFamily: font,
    horizontalAlign: xl.HorizontalAlign.Right,
  );
  final mutSt = xl.CellStyle(
    fontSize: 11,
    fontFamily: font,
    fontColorHex: xl.ExcelColor.fromHexString('#5A606B'),
    horizontalAlign: xl.HorizontalAlign.Right,
  );
  final headSt = xl.CellStyle(
    bold: true,
    fontSize: 11,
    fontFamily: font,
    fontColorHex: xl.ExcelColor.white,
    backgroundColorHex: xl.ExcelColor.fromHexString('#23262B'),
    horizontalAlign: xl.HorizontalAlign.Center,
    verticalAlign: xl.VerticalAlign.Center,
    textWrapping: xl.TextWrapping.WrapText,
  );
  xl.CellStyle body(bool zebra, {bool red = false, bool bold = false}) =>
      xl.CellStyle(
        fontSize: 11,
        fontFamily: font,
        bold: bold || red,
        fontColorHex: red
            ? xl.ExcelColor.fromHexString('#C0392B')
            : xl.ExcelColor.black,
        backgroundColorHex: zebra
            ? xl.ExcelColor.fromHexString('#F6F6F4')
            : xl.ExcelColor.none,
        horizontalAlign: xl.HorizontalAlign.Center,
        verticalAlign: xl.VerticalAlign.Center,
        textWrapping: xl.TextWrapping.WrapText,
      );

  var row = 0;
  void line(String text, xl.CellStyle st) {
    sheet.updateCell(
      xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
      xl.TextCellValue(
        _arabic.hasMatch(text) && !_arabic.hasMatch(text[0])
            ? '\u200F$text'
            : text,
      ),
      cellStyle: st,
    );
    if (n > 1)
      sheet.merge(
        xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        xl.CellIndex.indexByColumnRow(columnIndex: n - 1, rowIndex: row),
      );
    row++;
  }

  line(r.title, titleSt);
  line(r.subtitle, mutSt);
  line(_office, mutSt);
  line(
    'تاريخ الاستخراج: ${wdmy(now)} · ${hm(now)} · تمت الطباعة بواسطة: ${printedBy.isEmpty ? '—' : printedBy}',
    mutSt,
  );
  row++;
  for (var c = 0; c < n; c++) {
    sheet.updateCell(
      xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row),
      xl.TextCellValue(r.headers[c]),
      cellStyle: headSt,
    );
  }
  row++;
  for (var i = 0; i < r.rows.length; i++) {
    for (var c = 0; c < n; c++) {
      final v = c < r.rows[i].length
          ? r.rows[i][c].replaceAll('\u00A0', ' ').trim()
          : '';
      final st = body(
        i.isOdd,
        red: r.redRows.contains(i) && c == n - 1,
        bold: c == 0 && n == 2,
      );
      final asNum = int.tryParse(v);
      // الأرقام الصريحة (مثل «م») أرقاماً، وما عداها نصاً حتى لا تُحذف الأصفار من أكواد مثل 0001.
      // نص عربي يبدأ برقم (مثل «9 ديسمبر 2026») يُثبَّت اتجاهه من اليمين لليسار بعلامة اتجاه غير مرئية.
      // والتاريخ والرقم بلا كلام يُثبَّتان من اليسار لليمين.
      final txt = v.isEmpty
          ? '—'
          : v
                .split('\n')
                .map((l) => l.isEmpty
                    ? l
                    : _arabic.hasMatch(l)
                    ? (_arabic.hasMatch(l[0]) ? l : '\u200F$l')
                    : (RegExp('^$_date\$').hasMatch(l) ? '\u200E$l\u200E' : l))
                .join('\n');
      final cell = asNum != null && !v.startsWith('0') && v.length < 6
          ? xl.IntCellValue(asNum)
          : xl.TextCellValue(txt);
      sheet.updateCell(
        xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: row),
        cell,
        cellStyle: st,
      );
    }
    row++;
  }
  if (r.rows.isEmpty) line('لا توجد بيانات', mutSt);
  if (r.summary.isNotEmpty) {
    row++;
    line(
      r.summary,
      xl.CellStyle(
        bold: true,
        fontSize: 11,
        fontFamily: font,
        horizontalAlign: xl.HorizontalAlign.Right,
      ),
    );
  }
  // 1.62: عرض العمود من بياناته: الرقم والتاريخ في سطر واحد، والنص يلتف على كلمات كاملة.
  for (var c = 0; c < n; c++) {
    sheet.setColumnWidth(c, excelWidth(r, c));
  }
  return Uint8List.fromList(book.encode()!);
}

/// عرض عمود Excel بعدد الحروف.
double excelWidth(Report r, int c) {
  var need = 0.0, line = 0.0;
  for (final (i, row) in [r.headers, ...r.rows].indexed) {
    if (c >= row.length) continue;
    for (final l in row[c].split('\n')) {
      final t = l.trim();
      // العنوان الغامق أعرض قليلاً.
      final k = i == 0 ? 1.25 : 1.12;
      final longest = reportAtomic(t) ? t.length : t.split(' ').fold<int>(0, (a, w) => w.length > a ? w.length : a);
      if (longest * k > need) need = longest * k;
      if (t.length * 1.0 > line) line = t.length * 1.0;
    }
  }
  final cap = r.headers.length <= 3 ? 70.0 : 34.0;
  final text = line > cap ? cap : line;
  return ((text > need ? text : need) + 2.5).clamp(7, 90).toDouble();
}

String _safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

/// 1.59: طباعة مباشرة بلا نافذة التصدير. true لو أُرسلت للطابعة.
Future<bool> printReport(Report r) async {
  try {
    return await Printing.layoutPdf(name: r.title, onLayout: (_) => buildPdf(r, ''));
  } catch (_) {
    return false;
  }
}

/// حفظ PDF على الكمبيوتر، أو مشاركته من الموبايل.
Future<bool> savePdf(Report r) async {
  try {
    final name = '${_safe(r.fileName)} ${dmy(DateTime.now())}.pdf';
    final bytes = await buildPdf(r, '');
    if (isDesktop) return await saveAs(name, bytes);
    final dir = Directory.systemTemp.createTempSync('alsayeh');
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes);
    final res = await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], title: r.title));
    return res.status != ShareResultStatus.dismissed;
  } catch (_) {
    return false;
  }
}

Future<void> showExportSheet(BuildContext context, Report r) async {
  final p = AppPalette.of(context);
  final s = context.read<AppState>();
  final by = s.me?.name ?? '';
  var pdf = true;
  await showAppSheet(
    context,
    title: 'تصدير ${r.title}',
    sub: r.subtitle,
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          children: [
            OptRow(
              icon: 'grid',
              title: 'ملف Excel',
              sub: 'جدول بكل الخانات، قابل للتعديل والفرز',
              selected: !pdf,
              tint: p.dark ? p.chip : const Color(0xFFE3F1E8),
              iconColor: p.dark ? p.grn : const Color(0xFF1E6B41),
              onTap: () => set(() => pdf = false),
            ),
            const Gap(10),
            OptRow(
              icon: 'doc',
              title: 'ملف PDF',
              sub: 'بلوجو المكتب وتاريخ الاستخراج واسم من طبعه',
              selected: pdf,
              tint: p.dark ? p.chip : const Color(0xFFF7E5E2),
              iconColor: p.dark ? p.red : const Color(0xFF9B2C20),
              onTap: () => set(() => pdf = true),
            ),
          ],
        ),
      ),
      Row(
        children: [
          Expanded(
            child: PBtn(
              'تصدير',
              icon: 'export',
              onTap: () async {
                popSelf(c);
                try {
                  final bytes = pdf ? await buildPdf(r, by) : buildExcel(r, by);
                  final dir = Directory.systemTemp.createTempSync('alsayeh');
                  final file = File(
                    '${dir.path}/${_safe(r.fileName)} ${dmy(DateTime.now())}.${pdf ? 'pdf' : 'xlsx'}',
                  );
                  await file.writeAsBytes(bytes);
                  s.log('تصدير ${r.title} (${pdf ? 'PDF' : 'Excel'})');
                  if (isDesktop) {
                    if (await saveAs(file.uri.pathSegments.last, await file.readAsBytes())) doneToast('تم حفظ ${r.title}');
                    return;
                  }
                  final res = await SharePlus.instance.share(
                    ShareParams(files: [XFile(file.path)], title: r.title),
                  );
                  if (res.status == ShareResultStatus.success)
                    doneToast('تم إرسال ${r.title}');
                  if (res.status == ShareResultStatus.unavailable)
                    doneToast('تم تجهيز ${r.title} ${pdf ? 'PDF' : 'Excel'}');
                } catch (e) {
                  if (context.mounted) toast(context, 'تعذّر التصدير');
                }
              },
            ),
          ),
          const Gap(8),
          Expanded(
            child: OBtn(
              'طباعة',
              icon: 'print',
              onTap: () async {
                popSelf(c);
                await Printing.layoutPdf(
                  name: r.title,
                  onLayout: (_) => buildPdf(r, by),
                );
              },
            ),
          ),
        ],
      ),
    ],
  );
}

// ---------------- التقارير ----------------
Report clientsReport(AppState s, List<Client> list, String filter) => Report(
  title: 'سجل العملاء',
  subtitle: '${clientsCount(list.length)} · $filter',
  fileName: 'سجل العملاء',
  headers: const ['م', 'العميل', 'النوع', 'الصفة', 'التليفون', 'الملفات'],
  widths: const [0.5, 2.6, 1.1, 1.3, 1.6, 1.6],
  rows: [
    for (var i = 0; i < list.length; i++)
      [
        '${i + 1}',
        list[i].name,
        clientTypeLabel[list[i].type]!,
        list[i].role,
        list[i].phones.join('\n'),
        s.filesOfClient(list[i].id).map((f) => f.codeLabel).join('، '),
      ],
  ],
);

/// 1.59: الطلبات المقدمة كما تظهر في الشاشة (النوع المختار والبحث). [type] اسم نوع الطلب، و[taxpayer] و[period] من بياناته.
Report requestsReport(
  AppState s,
  List<OfficeRequest> list,
  String filter, {
  required String Function(OfficeRequest) type,
  required String Function(OfficeRequest) period,
}) => Report(
  title: 'الطلبات المقدمة',
  subtitle: '${requestsCount(list.length)}${filter.isEmpty ? '' : ' · $filter'}',
  fileName: 'الطلبات المقدمة',
  headers: const ['م', 'اسم الطلب', 'نوعه', 'الممول', 'رقم الملف', 'الفترة', 'تاريخ التقديم', 'الحالة'],
  widths: const [0.45, 2.3, 1.5, 1.9, 0.85, 1.2, 1.2, 1],
  rows: [
    for (final (i, r) in list.indexed)
      [
        '${i + 1}',
        r.title,
        type(r),
        s.file(r.fileId)?.title ?? '${r.values['taxpayer'] ?? ''}',
        s.file(r.fileId)?.codeLabel ?? '—',
        period(r).isEmpty ? '—' : period(r),
        nb(dmy(r.submittedAt)),
        ReqStatus.label(r.status),
      ],
  ],
);

Report taxOfficesReport(List<TaxOffice> list, String filter) => Report(
  title: 'دليل المأموريات الضريبية بالإسكندرية',
  subtitle: '${officesCount(list.length)} · $filter',
  fileName: 'دليل المأموريات بالإسكندرية',
  headers: const ['م', 'المأمورية', 'النوع', 'المنطقة الضريبية', 'العنوان'],
  widths: const [0.5, 2.2, 1.0, 1.7, 3.2],
  rows: [
    for (var i = 0; i < list.length; i++)
      [
        '${i + 1}',
        list[i].name,
        taxOfficeKindLabel[list[i].kind]!,
        list[i].region,
        list[i].address.isEmpty ? 'غير متوفر' : list[i].address,
      ],
  ],
  summary: 'المصدر: $kOfficesSource',
);

Report filesReport(AppState s, List<OfficeFile> list) => Report(
  title: 'الملفات',
  subtitle: filesCount(list.length),
  fileName: 'الملفات',
  headers: const ['الكود', 'الاسم', 'النوع', 'التفاصيل', 'العملاء'],
  widths: const [0.7, 2.2, 1, 2.4, 2],
  rows: [
    for (final f in list)
      [
        f.codeLabel,
        f.title,
        f.isTax ? 'ضريبي' : 'قانوني',
        f.isTax ? f.typeNames.join('، ') : f.legalType,
        s.clientNames(f),
      ],
  ],
);

Report formsReport(AppState s, List<TaxForm> list) => Report(
  title: 'المواعيد والنماذج',
  subtitle:
      '${itemsCount(list.length)} من النماذج والفحص والقرارات والأحكام · مرتبة بأقرب ميعاد',
  fileName: 'المواعيد',
  headers: const ['م', 'الملف', 'البند', 'تاريخ البدء', 'آخر ميعاد', 'الحالة'],
  widths: const [0.4, 2.1, 2, 1.6, 1.7, 1.3],
  redRows: {
    for (var i = 0; i < list.length; i++)
      if (!list[i].done &&
          list[i].appealable &&
          daysLeft(s.formDue(list[i]).effective) < 0)
        i,
  },
  rows: [
    for (var i = 0; i < list.length; i++)
      () {
        final f = list[i];
        final d = s.formDue(f);
        final file = s.file(f.fileId);
        final left = daysLeft(d.effective);
        if (!f.appealable)
          return [
            '${i + 1}',
            '${file?.codeLabel} · ${file?.title}',
            '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
            nb(dmy(f.noticeDate)),
            f.isExam && f.examNotice && f.examDate != null
                ? 'الفحص ${weekday(f.examDate!)} ${nb(dmy(f.examDate!))}'
                : '—',
            f.done ? f.doneLabel : (f.isExam ? 'بلا مهلة' : daysText(f.days)),
          ];
        return [
          '${i + 1}',
          '${file?.codeLabel} · ${file?.title}',
          '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}',
          nb(dmy(f.noticeDate)),
          '${weekday(d.effective)} ${nb(dmy(d.effective))}',
          f.done
              ? f.doneLabel
              : (left < 0
                    ? 'فات الميعاد منذ ${daysCount(-left)}'
                    : (left == 0
                          ? 'آخر يوم اليوم'
                          : 'باقٍ ${daysCount(left)}')),
        ];
      }(),
  ],
);

Report obligationsReport(AppState s, List<ReturnDue> list, String sub) {
  final late = list
      .where((r) => !r.submitted && r.effectiveDue.isBefore(today()))
      .length;
  return Report(
    title: 'تقرير التزامات الإقرارات',
    subtitle: '$sub · كل العملاء',
    fileName: 'التزامات الإقرارات',
    headers: const [
      'م',
      'العميل',
      'الملف',
      'الإقرار',
      'الفترة',
      'آخر ميعاد',
      'الحالة',
    ],
    widths: const [0.4, 2.2, 0.7, 1.1, 1.3, 1.5, 1.3],
    redRows: {
      for (var i = 0; i < list.length; i++)
        if (!list[i].submitted && list[i].effectiveDue.isBefore(today())) i,
    },
    rows: [
      for (var i = 0; i < list.length; i++)
        [
          '${i + 1}',
          list[i].file.title,
          list[i].file.codeLabel,
          list[i].taxType,
          list[i].periodLabel,
          nb(dmy(list[i].effectiveDue)),
          list[i].submitted
              ? 'قُدِّم'
              : (list[i].effectiveDue.isBefore(today())
                    ? 'متأخر ${daysCount(daysBetween(list[i].effectiveDue, today()))}'
                    : 'لم يُقدَّم'),
        ],
    ],
    summary:
        'الإجمالي ${returnsCount(list.length)} · قُدِّم ${list.where((r) => r.submitted).length} · لم يُقدَّم ${list.where((r) => !r.submitted).length}، منها متأخر $late',
  );
}

Report tasksReport(AppState s, List<TaskItem> list) => Report(
  title: 'المهام المسندة',
  subtitle: tasksCount(list.length),
  fileName: 'المهام المسندة',
  headers: const ['م', 'المهمة', 'العضو', 'الملف', 'الميعاد', 'الحالة'],
  widths: const [0.4, 2.6, 1.4, 0.7, 1.6, 0.9],
  redRows: {
    for (var i = 0; i < list.length; i++)
      if (list[i].status != TaskStatus.done && list[i].due.isBefore(today())) i,
  },
  rows: [
    for (var i = 0; i < list.length; i++)
      [
        '${i + 1}',
        list[i].title,
        s.member(list[i].assigneeId)?.name ?? '',
        s.file(list[i].fileId)?.codeLabel ?? '—',
        '${weekday(list[i].due)} ${nb(dmy(list[i].due))}',
        list[i].status == TaskStatus.done
            ? 'تمت'
            : (list[i].due.isBefore(today())
                  ? 'متأخرة'
                  : (list[i].status == TaskStatus.doing ? 'جارية' : 'جديدة')),
      ],
  ],
);

Report fileReport(AppState s, OfficeFile f) {
  String v(String x) => x.trim().isEmpty || x.trim() == '0' ? '—' : x.trim();
  String yr(String x) =>
      x.trim().isEmpty || x.trim() == '0' ? 'غير مسجلة' : x.trim();
  final rows = <List<String>>[
    ['الكود', f.codeLabel],
    ['الاسم', v(f.title)],
    ['العملاء', v(s.clientNames(f))],
  ];
  if (f.isTax) {
    final fileNo = f.fileNo.any((x) => x.trim().isNotEmpty)
        ? f.fileNo.map((x) => x.trim().isEmpty ? '—' : x.trim()).join(' / ')
        : '—';
    final mam = f.mamuriyaText;
    rows.addAll([
      ['الكيان', f.isLegalEntity ? 'شخص اعتباري' : 'شخص طبيعي'],
      ['النشاط', v(f.activity)],
      ['العنوان', v(f.address)],
      ['رقم الملف الضريبي', fileNo],
      ['رقم التسجيل الضريبي', v(f.regNo)],
      ['السجل التجاري', v(f.commercialRegister)],
      ['المأمورية', v(mam)],
      ['بداية السنة المالية', '${f.fyStartDay} ${kMonths[f.fyStartMonth - 1]}'],
      for (final t in f.taxTypes)
        [
          t.name,
          'آخر فحص: ${yr(t.lastExamYear)} · آخر ربط: ${yr(t.lastAccountingYear)}${t.bindingBasis.trim().isNotEmpty ? ' (${t.bindingBasis.trim()})' : ''} · ${t.sap ? 'ساب' : 'ورقي'}${t.base.trim().isNotEmpty ? ' · الوعاء: ${t.base.trim()}' : ''}',
        ],
    ]);
    if (f.law6) {
      if (f.notes.isNotEmpty) rows.add(['ملاحظات', f.notes]);
      rows.add(['القانون', f.law6End == null ? 'خاضع للقانون رقم 6 لسنة 2025' : 'عاد إلى القانون 91 لسنة 2005 اعتباراً من ${dmy(f.law6End!)}']);
      for (final (title, text) in law6Notes(f, s.requests)) {
        rows.add([title, text]);
      }
    }
    if (f.archived)
      rows.add([
        'الحالة',
        'مؤرشف${f.archivedAt != null ? ' منذ ${dmy(f.archivedAt!)}' : ''}',
      ]);
    for (final fm in s.forms.where((x) => x.fileId == f.id)) {
      rows.add([
        '${fm.name}${fm.taxType.isNotEmpty ? ' · ${fm.taxType}' : ''}',
        '${fm.isExam && fm.examNotice && fm.examDate != null ? 'موعد الفحص ${fm.examMode}: ${weekday(fm.examDate!)} ${nb(dmy(fm.examDate!))} · ' : ''}${fm.baseDateLabel}: ${nb(dmy(fm.noticeDate))} · ${fm.appealable ? '${fm.isExam ? 'آخر يوم في المهلة' : 'آخر ميعاد'}: ${weekday(s.formDue(fm).effective)} ${nb(dmy(s.formDue(fm).effective))}' : (fm.isExam ? 'بلا مهلة' : daysText(fm.days))}${fm.isRuling && fm.verdict.isNotEmpty ? ' · المنطوق: ${fm.verdict}' : ''}${fm.isExam && fm.examiner.isNotEmpty ? ' · المأمور: ${fm.examiner}' : ''}${fm.done ? ' · ${fm.doneLabel}' : ''}',
      ]);
    }
  } else {
    rows.add(['نوع العمل', v(f.legalType)]);
    for (final e in f.legalFields.entries) {
      final d = DateTime.tryParse(e.value);
      rows.add([
        e.key,
        d != null && e.value.contains('T') ? wdmy(d) : v(e.value),
      ]);
    }
    if (f.notes.isNotEmpty) rows.add(['ملاحظات', f.notes]);
  }
  return Report(
    title: 'ملف ${f.codeLabel} · ${f.title}',
    subtitle: f.isTax ? 'ملف ضريبي' : 'ملف قانوني',
    fileName: 'ملف ${f.codeLabel}',
    headers: const ['البيان', 'القيمة'],
    widths: const [1.5, 4],
    rows: rows,
  );
}

Report summaryReport(AppState s) {
  final t = today();
  final month = s.returnsThisMonth;
  return Report(
    title: 'ملخص المكتب',
    subtitle: monthYear(t),
    fileName: 'ملخص المكتب',
    headers: const ['البند', 'العدد'],
    widths: const [3, 1],
    rows: [
      ['العملاء', '${s.clients.length}'],
      ['الملفات النشطة', '${s.files.where((f) => !f.closed).length}'],
      ['الملفات المؤرشفة', '${s.files.where((f) => f.closed).length}'],
      ['الملفات الضريبية', '${s.files.where((f) => f.isTax).length}'],
      ['الملفات القانونية', '${s.files.where((f) => !f.isTax).length}'],
      ['نماذج وقرارات مفتوحة', '${s.openForms.length}'],
      [
        'مواعيد خلال 7 أيام',
        '${s.openForms.where((f) => daysLeft(s.formDue(f).effective) <= 7).length}',
      ],
      ['إقرارات هذا الشهر', '${month.length}'],
      [
        'إقرارات متبقية هذا الشهر',
        '${month.where((r) => !r.submitted).length}',
      ],
      ['إقرارات متأخرة', '${s.lateReturns.length}'],
      [
        'مهام جارية',
        '${s.tasks.where((x) => x.status != TaskStatus.done).length}',
      ],
      [
        'مهام متأخرة',
        '${s.tasks.where((x) => x.status != TaskStatus.done && x.due.isBefore(t)).length}',
      ],
    ],
  );
}

Report logReport(AppState s, List<LogEntry> list) => Report(
  title: 'سجل النظام',
  subtitle: opsCount(list.length),
  fileName: 'سجل النظام',
  headers: const ['التاريخ', 'العضو', 'العملية'],
  widths: const [1.4, 1.4, 4],
  rows: [
    for (final e in list)
      [
        '${nb(dmy(e.at))} ${hm(e.at)}',
        s.member(e.userId)?.name ?? '',
        e.action,
      ],
  ],
);

// ================= 1.21 =================

/// تقرير الموقف الضريبي للعميل: الملفات، أنواع الضريبة وآخر فحص وربط، النزاعات وحالتها، المواعيد القادمة،
/// المديونيات، وما وفّره المكتب. الملفات السرية مستبعدة دائماً (قراره).
Report clientPositionReport(AppState s, Client c) {
  String yr(String x) =>
      x.trim().isEmpty || x.trim() == '0' ? 'غير مسجلة' : x.trim();
  final fl = s.filesOfClient(c.id).where((f) => !f.confidential).toList();
  final rows = <List<String>>[];
  final t = today();
  for (final f in fl) {
    rows.add([
      'ملف ${f.codeLabel}',
      '${f.title}${f.isTax ? '' : ' · ${f.legalType}'}${f.archived ? ' · مؤرشف' : ''}',
    ]);
    if (f.isTax) {
      for (final ty in f.taxTypes)
        rows.add([
          '  ${ty.name}',
          'آخر فحص: ${yr(ty.lastExamYear)} · آخر ربط: ${yr(ty.lastAccountingYear)}${ty.bindingBasis.trim().isNotEmpty ? ' (${ty.bindingBasis.trim()})' : ''}',
        ]);
      final disputes =
          s.forms
              .where(
                (x) =>
                    x.fileId == f.id &&
                    (x.isForm || x.isDecision || x.isRuling),
              )
              .toList()
            ..sort((a, b) => b.noticeDate.compareTo(a.noticeDate));
      for (final x in disputes) {
        final state = x.done
            ? x.doneLabel
            : x.appealable
            ? 'آخر ميعاد ${weekday(s.formDue(x).effective)} ${nb(dmy(s.formDue(x).effective))}'
            : (x.isRuling && x.verdict.isNotEmpty
                  ? 'المنطوق: ${x.verdict}'
                  : 'لا ميعاد');
        rows.add([
          '  ${x.name}',
          [
            if (x.taxType.isNotEmpty) x.taxType,
            if (x.periodFrom.isNotEmpty)
              'الفترة ${x.periodFrom}${x.periodTo.isEmpty ? '' : ' - ${x.periodTo}'}',
            if (x.impact.isNotEmpty) 'الأثر ${x.impact}',
            state,
            if (x.hasSuit &&
                x.suitHearing != null &&
                !dayOnly(x.suitHearing!).isBefore(t))
              'الجلسة ${nb(dmy(x.suitHearing!))}',
          ].join(' · '),
        ]);
      }
    }
    for (final d in s.debtsOf(f.id).where((d) => !d.closed)) {
      final next = d.unpaid.firstOrNull;
      rows.add([
        '  مديونية',
        [
          egp(money(d.amount) ?? 0),
          if (d.taxType.isNotEmpty) d.taxType,
          if (d.activeSeizures.isNotEmpty)
            'حجز قائم (${d.activeSeizures.length})',
          if (next != null)
            'القسط القادم ${egp(money(next.amount) ?? 0)} في ${nb(dmy(next.due))}',
        ].join(' · '),
      ]);
    }
  }
  final ids = fl.map((f) => f.id).toSet();
  final coming = s
      .upcoming()
      .where((u) => ids.contains(u.fileId) && !u.due.isBefore(t))
      .toList();
  if (coming.isNotEmpty) {
    rows.add(['المواعيد القادمة', '']);
    for (final u in coming)
      rows.add(['  ${weekday(u.due)} ${nb(dmy(u.due))}', u.title]);
  }
  final saved = s.savingsOfFiles(fl);
  final total = s.savingsTotal(saved);
  if (saved.isNotEmpty)
    rows.add([
      'ما وفّره المكتب',
      '${egp(total)} (الفرق بين الربط الأصلي وآخر قرار أو حكم في ${saved.length} ${saved.length == 1 ? 'ربط' : 'ربوط'})',
    ]);
  return Report(
    title: 'تقرير الموقف الضريبي · ${c.name}',
    subtitle: "${filesCount(fl.length)} · ${dmy(t)}",
    fileName: 'تقرير موقف ${c.name}',
    headers: const ['البند', 'الموقف'],
    widths: const [1.6, 4],
    rows: rows.isEmpty
        ? [
            ['—', 'لا توجد ملفات'],
          ]
        : rows,
  );
}

Report savingsReport(AppState s, List<SavingRow> rows) => Report(
  title: 'ما وفّره المكتب',
  subtitle: 'الإجمالي ${egp(s.savingsTotal(rows))}',
  fileName: 'ما وفره المكتب',
  headers: const ['العميل', 'الملف', 'الربط', 'الأصلي', 'النهائي', 'التخفيض'],
  widths: const [1.6, 1.6, 1.8, 1.2, 1.2, 1.2],
  rows: [
    for (final r in rows)
      [
        s.clientNames(r.file),
        '${r.file.codeLabel} ${r.file.title}',
        '${r.binding.name} ${r.binding.taxType} ${r.binding.periodFrom}${r.binding.periodTo.isEmpty ? '' : '-${r.binding.periodTo}'}',
        egp(r.original),
        egp(r.finalAmount),
        egp(r.saved),
      ],
  ],
);

Report weeklyReport(AppState s, WeeklySummary w) => Report(
  title: 'الملخص الأسبوعي',
  subtitle: 'من ${dm(w.from)} إلى ${dm(w.to)}',
  fileName: 'الملخص الأسبوعي',
  headers: const ['القسم', 'البند', 'التاريخ'],
  widths: const [1.3, 4, 1.4],
  redRows: {for (var i = 0; i < w.overdue.length; i++) i},
  rows: [
    for (final x in w.overdue)
      ['متأخر', '${x.$1}${x.$2.isEmpty ? '' : ' · ${x.$2}'}', nb(dmy(x.$3))],
    for (final x in w.coming)
      [
        'الأسبوع القادم',
        '${x.$1}${x.$2.isEmpty ? '' : ' · ${x.$2}'}',
        nb(dmy(x.$3)),
      ],
    for (final m in w.perMember)
      ['إنجاز العضو', m.$1.name, '${m.$2} مهام · ${m.$3} إجراء'],
  ],
);
