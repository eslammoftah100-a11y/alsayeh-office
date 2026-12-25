/// 1.31 (قراره 2026-12-25): بيانات رد الضريبة الثلاثة (فواتير الشراء، أذون الإفراج الجمركي، شهادات ضريبة الدخل)
/// تُستخرج أيضاً ملف Excel بنفس عنوان Word وأعمدته وترتيبها، طولياً أو عرضياً حسب الجدول، وبلا شعار لأن الأصل بلا شعار.
/// الورقة مفتوحة: تُضاف إليها سطور أو أعمدة، والإجمالي معادلة SUM تتسع لما يُدرج داخل السطور.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;

import '../forms/forms.dart';

/// رقم من المكتوب (أرقام عربية أو هندية، بفاصلة أو بدونها)، أو null.
double? _num(String t) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll(RegExp(r'[^0-9.]'), '');
  return t.isEmpty ? null : double.tryParse(t);
}

String _col(int i) {
  var n = i + 1, s = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    s = String.fromCharCode(65 + r) + s;
    n = (n - 1) ~/ 26;
  }
  return s;
}

/// سطور الملف: المكتوب كله، ولا تقل عن سطور صفحة واحدة من النموذج (الفارغ يُطبع صفحة واحدة).
int refundExcelRows(RefundSheet sh, FValues v) => sh.lastFilled(v) < sh.perPage ? sh.perPage : sh.lastFilled(v);

Uint8List refundSheetXlsx(RefundSheet sh, FValues v) {
  final book = xl.Excel.createExcel();
  // إعادة تسمية الورقة تُفقدها اتجاه اليمين لليسار في مكتبة excel، فتبقى الورقة الافتراضية (كما في buildExcel)
  final sheet = book[book.getDefaultSheet() ?? 'Sheet1'];
  sheet.isRTL = true;
  const font = 'Arial';
  final thin = xl.Border(borderStyle: xl.BorderStyle.Thin);
  final thick = xl.Border(borderStyle: xl.BorderStyle.Medium);
  xl.CellStyle box({bool bold = false, int size = 11, xl.NumFormat? fmt, bool top = false}) => xl.CellStyle(
    fontFamily: font,
    fontSize: size,
    bold: bold,
    horizontalAlign: xl.HorizontalAlign.Center,
    verticalAlign: xl.VerticalAlign.Center,
    textWrapping: xl.TextWrapping.WrapText,
    leftBorder: thin,
    rightBorder: thin,
    topBorder: top ? thick : thin,
    bottomBorder: thin,
    numberFormat: fmt ?? xl.NumFormat.standard_0,
  );
  final n = sh.cols.length;
  // المبالغ بفاصل الآلاف وقرشين، والصفر لا يُكتب (الإجمالي الفارغ يبقى فارغاً كالمطبوع)
  final money = xl.NumFormat.custom(formatCode: '#,##0.00;-#,##0.00;');
  final total = sh.cols.fold<double>(0, (a, c) => a + c.$3);
  final pageChars = sh.landscape ? 150.0 : 100.0;
  double widthOf(int c) => (pageChars * sh.cols[c].$3 / total).clamp(6, 60).toDouble();
  xl.CellIndex at(int c, int r) => xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r);
  void line(int r, String text, {int size = 13, bool bold = true}) {
    sheet.updateCell(
      at(0, r),
      xl.TextCellValue(text),
      cellStyle: xl.CellStyle(fontFamily: font, fontSize: size, bold: bold, horizontalAlign: xl.HorizontalAlign.Center, verticalAlign: xl.VerticalAlign.Center),
    );
    sheet.merge(at(0, r), at(n - 1, r));
  }

  // العنوان ثم سطر الفترة (أو الممول) كما في Word
  line(0, sh.heading, size: 15);
  sheet.setRowHeight(0, 26);
  if (sh.prefix == 'i') {
    final tp = fv(v, 'taxpayer').trim();
    line(1, 'الممول / ${tp.isEmpty ? '\u200F${'.' * 40}\u200F' : tp}   ( ضريبة دخل )');
  } else {
    // النقط بين علامتي اتجاه حتى لا تنقلب أطراف السطر في عرض اليمين لليسار
    String d(String k) => fv(v, k).trim().isEmpty ? '\u200F....................\u200F' : fv(v, k).trim();
    line(1, 'خلال الفترة من ${d('periodFrom')}   وحتى ${d('periodTo')}');
  }
  sheet.setRowHeight(1, 22);

  // رأس الأعمدة
  const head = 3;
  for (final (c, col) in sh.cols.indexed) {
    sheet.updateCell(at(c, head), xl.TextCellValue(col.$2.join(' ')), cellStyle: box(bold: true));
  }
  sheet.setRowHeight(head, 34);

  // السطور
  final count = refundExcelRows(sh, v);
  for (var r = 1; r <= count; r++) {
    final row = head + r;
    sheet.updateCell(at(0, row), xl.IntCellValue(r), cellStyle: box());
    for (final (c, col) in sh.cols.indexed.skip(1)) {
      final t = fv(v, sh.key(r, col.$1)).trim();
      final amount = col.$4 == FKind.amount;
      final x = amount ? _num(t) : null;
      sheet.updateCell(
        at(c, row),
        x != null ? xl.DoubleCellValue(x) : xl.TextCellValue(t),
        cellStyle: box(fmt: amount ? money : null),
      );
    }
    // ارتفاع السطر يسع أطول ما فيه ملتفاً (الاسم الطويل سطران): الحرف العربي بخط Arial نحو 0.76 من وحدة عرض العمود
    var lines = 1;
    for (var c = 1; c < n; c++) {
      final t = fv(v, sh.key(r, sh.cols[c].$1)).trim();
      final k = (t.length * 0.76 / widthOf(c)).ceil();
      if (k > lines) lines = k;
    }
    sheet.setRowHeight(row, 5 + 15.0 * lines.clamp(1, 6));
  }

  // الإجمالي: معادلة على عمود السطور، فما يُدرج من سطور داخل الجدول يدخل فيه.
  // ناتجها محفوظ بجانبها أيضاً، فيظهر صحيحاً في عارض لا يحسب (معاينة الهاتف) قبل أي إعادة حساب
  final results = <String, String>{};
  if (sh.sums.isNotEmpty) {
    final row = head + count + 1;
    sheet.updateCell(at(0, row), xl.TextCellValue('الإجمالي'), cellStyle: box(bold: true, top: true));
    for (var c = 1; c < sh.totalFrom; c++) {
      sheet.updateCell(at(c, row), xl.TextCellValue(''), cellStyle: box(top: true));
    }
    sheet.merge(at(0, row), at(sh.totalFrom - 1, row));
    for (var c = sh.totalFrom; c < n; c++) {
      final key = sh.cols[c].$1;
      final L = _col(c);
      if (sh.sums.contains(key)) {
        var t = 0.0;
        for (var r = 1; r <= count; r++) {
          t += _num(fv(v, sh.key(r, key))) ?? 0;
        }
        results['SUM($L${head + 2}:$L${head + count + 1})'] = t == t.roundToDouble() ? '${t.round()}' : t.toStringAsFixed(2);
      }
      sheet.updateCell(
        at(c, row),
        sh.sums.contains(key) ? xl.FormulaCellValue('SUM($L${head + 2}:$L${head + count + 1})') : xl.TextCellValue(''),
        cellStyle: box(bold: true, top: true, fmt: money),
      );
    }
    sheet.setRowHeight(row, 22);
  }

  // عرض الأعمدة بنسبها في النموذج: الورقة كلها بعرض الصفحة
  for (var c = 0; c < n; c++) {
    sheet.setColumnWidth(c, widthOf(c));
  }
  final bytes = book.encode()!;
  return _pageSetup(Uint8List.fromList(bytes), landscape: sh.landscape, printRows: '\$${head + 1}:\$${head + 1}', results: results);
}

/// مكتبة excel لا تكتب إعداد الطباعة: يُضاف للورقة اتجاه الصفحة (A4 طولي أو عرضي) وملاءمة العرض لصفحة واحدة،
/// وتكرار رأس الأعمدة أعلى كل صفحة مطبوعة.
Uint8List _pageSetup(Uint8List xlsx, {required bool landscape, required String printRows, Map<String, String> results = const {}}) {
  final arc = ZipDecoder().decodeBytes(xlsx);
  final out = Archive();
  String? sheetName;
  for (final f in arc.files) {
    if (!f.isFile) continue;
    var data = f.content as List<int>;
    if (f.name == 'xl/worksheets/sheet1.xml') {
      var x = utf8.decode(data);
      if (x.contains('</sheetPr>')) {
        x = x.replaceFirst('</sheetPr>', '<pageSetUpPr fitToPage="1"/></sheetPr>');
      } else {
        x = x.replaceFirst(RegExp(r'<sheetPr\s*/>'), '');
        x = x.replaceFirstMapped(RegExp(r'<worksheet[^>]*>'), (m) => '${m[0]}<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>');
      }
      x = x.replaceAll(RegExp(r'<pageMargins[^>]*/>'), '').replaceAll(RegExp(r'<pageSetup[^>]*/>'), '');
      final setup = '<pageMargins left="0.4" right="0.4" top="0.5" bottom="0.5" header="0.3" footer="0.3"/>'
          '<pageSetup paperSize="9" orientation="${landscape ? 'landscape' : 'portrait'}" fitToWidth="1" fitToHeight="0"/>';
      // بعد mergeCells وقبل ما يليها حسب ترتيب المخطط
      final tail = RegExp(r'<(headerFooter|drawing|legacyDrawing|tableParts|extLst)\b').firstMatch(x);
      x = tail == null ? x.replaceFirst('</worksheet>', '$setup</worksheet>') : x.replaceRange(tail.start, tail.start, setup);
      for (final e in results.entries) {
        x = x.replaceAll('<f>${e.key}</f><v></v>', '<f>${e.key}</f><v>${e.value}</v>');
      }
      data = utf8.encode(x);
    }
    if (f.name == 'xl/workbook.xml') {
      var x = utf8.decode(data);
      // Excel يعيد حساب المعادلات عند الفتح
      x = x.replaceFirst('<calcPr/>', '<calcPr fullCalcOnLoad="1"/>');
      sheetName = RegExp(r'<sheet [^>]*name="([^"]+)"').firstMatch(x)?[1];
      if (sheetName != null && !x.contains('_xlnm.Print_Titles')) {
        final dn = "<definedName name=\"_xlnm.Print_Titles\" localSheetId=\"0\">'$sheetName'!$printRows</definedName>";
        if (x.contains('<definedNames/>')) {
          x = x.replaceFirst('<definedNames/>', '<definedNames>$dn</definedNames>');
        } else if (x.contains('<definedNames>')) {
          x = x.replaceFirst('<definedNames>', '<definedNames>$dn');
        } else {
          x = x.replaceFirst('</sheets>', '</sheets><definedNames>$dn</definedNames>');
        }
      }
      data = utf8.encode(x);
    }
    out.addFile(ArchiveFile(f.name, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(out)!);
}
