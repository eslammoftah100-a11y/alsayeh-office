import 'dart:io';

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
import '../logic/dates.dart';
import '../logic/returns.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';

/// جدول تقرير يصلح للتصدير إلى Excel أو PDF.
class Report {
  Report({required this.title, required this.subtitle, required this.headers, required this.rows, this.summary = '', this.widths, this.redRows = const {}, this.fileName = 'تقرير'});
  final String title;
  final String subtitle;
  final List<String> headers;
  final List<List<String>> rows;
  final String summary;
  final List<double>? widths;
  final Set<int> redRows;
  final String fileName;
}

const _office = 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية';
const _footer = '25 ش شامبليون، الأزاريطة، الإسكندرية · 01111058099';

Future<Uint8List> buildPdf(Report r, String printedBy) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'));
  final head = pw.Font.ttf(await rootBundle.load('assets/fonts/ReadexPro-Bold.ttf'));
  final logo = pw.MemoryImage((await rootBundle.load('assets/images/logo.png')).buffer.asUint8List());
  const ink = PdfColor.fromInt(0xFF1D2024);
  const mut = PdfColor.fromInt(0xFF5A606B);
  const ch = PdfColor.fromInt(0xFF23262B);
  const gold = PdfColor.fromInt(0xFFC9A45C);
  const red = PdfColor.fromInt(0xFFC0392B);
  final now = DateTime.now();
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 28),
      header: (c) => c.pageNumber > 1
          ? pw.SizedBox()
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
                          pw.Text(
                            r.title,
                            style: pw.TextStyle(font: head, fontSize: 21, color: ink),
                          ),
                          pw.Text(r.subtitle, style: const pw.TextStyle(fontSize: 12.5, color: mut)),
                          pw.Text(_office, style: const pw.TextStyle(fontSize: 11.5, color: mut)),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 112, height: 100, child: pw.Image(logo, fit: pw.BoxFit.contain)),
                  ],
                ),
                pw.SizedBox(height: 12),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 8),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: ch, width: 2),
                      bottom: pw.BorderSide(color: gold, width: 1),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('تاريخ الاستخراج: ${wdmy(now)} · ${hm(now)}', style: const pw.TextStyle(fontSize: 12, color: ink)),
                      pw.Text('تمت الطباعة بواسطة: $printedBy', style: const pw.TextStyle(fontSize: 12, color: ink)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),
              ],
            ),
      footer: (c) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColor.fromInt(0xFFE2E2DE))),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(_footer, style: const pw.TextStyle(fontSize: 10.5, color: mut)),
            pw.Text('صفحة ${c.pageNumber} من ${c.pagesCount}', style: const pw.TextStyle(fontSize: 10.5, color: mut)),
          ],
        ),
      ),
      build: (c) => [
        pw.TableHelper.fromTextArray(
          headers: r.headers,
          data: r.rows,
          headerStyle: pw.TextStyle(font: bold, fontSize: 11.5, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: ch),
          cellStyle: const pw.TextStyle(fontSize: 11, color: ink),
          cellAlignment: pw.Alignment.centerRight,
          headerAlignment: pw.Alignment.centerRight,
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          border: null,
          oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF6F6F4)),
          columnWidths: r.widths == null ? null : {for (var i = 0; i < r.widths!.length; i++) i: pw.FlexColumnWidth(r.widths![i])},
          textStyleBuilder: (col, data, row) => r.redRows.contains(row - 1) && col == r.headers.length - 1 ? pw.TextStyle(font: bold, fontSize: 11, color: red) : null,
        ),
        if (r.summary.isNotEmpty) ...[pw.SizedBox(height: 12), pw.Text(r.summary, style: const pw.TextStyle(fontSize: 12, color: ink))],
      ],
    ),
  );
  return doc.save();
}

Uint8List buildExcel(Report r, String printedBy) {
  final book = xl.Excel.createExcel();
  final name = book.getDefaultSheet() ?? 'Sheet1';
  final sheet = book[name];
  sheet.isRTL = true;
  final now = DateTime.now();
  book.appendRow(name, [xl.TextCellValue(r.title)]);
  book.appendRow(name, [xl.TextCellValue(r.subtitle)]);
  book.appendRow(name, [xl.TextCellValue('$_office · تاريخ الاستخراج ${dmy(now)} ${hm(now)} · بواسطة $printedBy')]);
  book.appendRow(name, []);
  book.appendRow(name, r.headers.map((h) => xl.TextCellValue(h)).toList());
  for (final row in r.rows) {
    book.appendRow(name, row.map((c) => xl.TextCellValue(c)).toList());
  }
  if (r.summary.isNotEmpty) {
    book.appendRow(name, []);
    book.appendRow(name, [xl.TextCellValue(r.summary)]);
  }
  return Uint8List.fromList(book.encode()!);
}

String _safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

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
            OptRow(icon: 'grid', title: 'ملف Excel', sub: 'جدول بكل الخانات، قابل للتعديل والفرز', selected: !pdf, tint: p.dark ? p.chip : const Color(0xFFE3F1E8), iconColor: p.dark ? p.grn : const Color(0xFF1E6B41), onTap: () => set(() => pdf = false)),
            const Gap(10),
            OptRow(icon: 'doc', title: 'ملف PDF', sub: 'بلوجو المكتب وتاريخ الاستخراج واسم من طبعه', selected: pdf, tint: p.dark ? p.chip : const Color(0xFFF7E5E2), iconColor: p.dark ? p.red : const Color(0xFF9B2C20), onTap: () => set(() => pdf = true)),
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
                Navigator.pop(c);
                try {
                  final bytes = pdf ? await buildPdf(r, by) : buildExcel(r, by);
                  final dir = Directory.systemTemp.createTempSync('alsayeh');
                  final file = File('${dir.path}/${_safe(r.fileName)} ${dmy(DateTime.now())}.${pdf ? 'pdf' : 'xlsx'}');
                  await file.writeAsBytes(bytes);
                  s.log('تصدير ${r.title} (${pdf ? 'PDF' : 'Excel'})');
                  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], title: r.title));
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
                Navigator.pop(c);
                await Printing.layoutPdf(name: r.title, onLayout: (_) => buildPdf(r, by));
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
  subtitle: '${list.length} عميلاً · $filter',
  fileName: 'سجل العملاء',
  headers: const ['م', 'العميل', 'النوع', 'التليفون', 'الملفات'],
  widths: const [0.5, 2.8, 1.2, 1.6, 1.8],
  rows: [
    for (var i = 0; i < list.length; i++) ['${i + 1}', list[i].name, clientTypeLabel[list[i].type]!, list[i].phone, s.filesOfClient(list[i].id).map((f) => f.codeLabel).join('، ')],
  ],
);

Report filesReport(AppState s, List<OfficeFile> list) => Report(
  title: 'الملفات',
  subtitle: '${list.length} ملفاً',
  fileName: 'الملفات',
  headers: const ['الكود', 'الاسم', 'النوع', 'التفاصيل', 'العملاء'],
  widths: const [0.7, 2.2, 1, 2.4, 2],
  rows: [
    for (final f in list) ['${f.codeLabel}', f.title, f.isTax ? 'ضريبي' : 'قانوني', f.isTax ? f.typeNames.join('، ') : f.legalType, s.clientNames(f)],
  ],
);

Report formsReport(AppState s, List<TaxForm> list) => Report(
  title: 'المواعيد والنماذج',
  subtitle: '${list.length} نموذجاً وقراراً وحكماً · مرتبة بأقرب ميعاد',
  fileName: 'المواعيد',
  headers: const ['م', 'الملف', 'البند', 'تاريخ البدء', 'آخر ميعاد', 'الحالة'],
  widths: const [0.5, 2.4, 2, 1.3, 1.5, 1.2],
  redRows: {
    for (var i = 0; i < list.length; i++)
      if (!list[i].done && list[i].appealable && daysLeft(s.formDue(list[i]).effective) < 0) i,
  },
  rows: [
    for (var i = 0; i < list.length; i++)
      () {
        final f = list[i];
        final d = s.formDue(f);
        final file = s.file(f.fileId);
        final left = daysLeft(d.effective);
        if (!f.appealable) return ['${i + 1}', '${file?.codeLabel} · ${file?.title}', '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}', dm(f.noticeDate), '—', daysText(f.days)];
        return ['${i + 1}', '${file?.codeLabel} · ${file?.title}', '${f.name}${f.taxType.isNotEmpty ? ' · ${f.taxType}' : ''}', dm(f.noticeDate), wdm(d.effective), f.done ? 'تم الطعن' : (left < 0 ? 'فات ${-left} يوماً' : 'باقٍ $left يوماً')];
      }(),
  ],
);

Report obligationsReport(AppState s, List<ReturnDue> list, String sub) {
  final late = list.where((r) => !r.submitted && r.effectiveDue.isBefore(today())).length;
  return Report(
    title: 'تقرير التزامات الإقرارات',
    subtitle: '$sub · كل العملاء',
    fileName: 'التزامات الإقرارات',
    headers: const ['م', 'العميل', 'الملف', 'الإقرار', 'الفترة', 'آخر ميعاد', 'الحالة'],
    widths: const [0.45, 2.3, 0.7, 1.2, 1.3, 1.2, 1.3],
    redRows: {
      for (var i = 0; i < list.length; i++)
        if (!list[i].submitted && list[i].effectiveDue.isBefore(today())) i,
    },
    rows: [
      for (var i = 0; i < list.length; i++) ['${i + 1}', list[i].file.title, '${list[i].file.codeLabel}', list[i].taxType, list[i].periodLabel, dm(list[i].effectiveDue), list[i].submitted ? 'قُدّم' : (list[i].effectiveDue.isBefore(today()) ? 'متأخر ${today().difference(list[i].effectiveDue).inDays} يوماً' : 'لم يُقدَّم')],
    ],
    summary: 'الإجمالي ${list.length} إقرارات · متبقي ${list.where((r) => !r.submitted).length} · متأخر $late',
  );
}

Report tasksReport(AppState s, List<TaskItem> list) => Report(
  title: 'المهام المسندة',
  subtitle: '${list.length} مهمة',
  fileName: 'المهام المسندة',
  headers: const ['م', 'المهمة', 'العضو', 'الملف', 'الميعاد', 'الحالة'],
  widths: const [0.45, 2.8, 1.4, 0.8, 1.3, 1],
  redRows: {
    for (var i = 0; i < list.length; i++)
      if (list[i].status != TaskStatus.done && list[i].due.isBefore(today())) i,
  },
  rows: [
    for (var i = 0; i < list.length; i++) ['${i + 1}', list[i].title, s.member(list[i].assigneeId)?.name ?? '', '${s.file(list[i].fileId)?.codeLabel ?? '—'}', wdm(list[i].due), list[i].status == TaskStatus.done ? 'تمت' : (list[i].due.isBefore(today()) ? 'متأخرة' : (list[i].status == TaskStatus.doing ? 'جارية' : 'جديدة'))],
  ],
);

Report fileReport(AppState s, OfficeFile f) {
  final rows = <List<String>>[
    ['الكود', '${f.codeLabel}'],
    ['الاسم', f.title],
    ['العملاء', s.clientNames(f)],
  ];
  if (f.isTax) {
    rows.addAll([
      ['الكيان', f.isLegalEntity ? 'شخص اعتباري' : 'شخص طبيعي'],
      ['النشاط', f.activity],
      ['العنوان', f.address],
      ['رقم الملف الضريبي', f.fileNo.join(' / ')],
      ['رقم التسجيل الضريبي', f.regNo],
      ['السجل التجاري', f.commercialRegister],
      ['المأمورية', f.combined ? f.mamuriya : '${f.mamuriyaIncome} / ${f.mamuriyaVat}'],
      ['بداية السنة المالية', '${f.fyStartDay} ${kMonths[f.fyStartMonth - 1]}'],
      ['مجال العمل', f.workArea],
      for (final t in f.taxTypes) [t.name, 'آخر فحص ${t.lastExamYear.isEmpty ? '—' : t.lastExamYear} · آخر محاسبة ${t.lastAccountingYear.isEmpty ? '—' : t.lastAccountingYear} · ${t.sap ? 'ساب' : 'ورقي'}${t.base.isNotEmpty ? ' · الوعاء ${t.base}' : ''}'],
    ]);
    for (final fm in s.forms.where((x) => x.fileId == f.id)) {
      rows.add([fm.name, '${fm.baseDateLabel} ${dm(fm.noticeDate)} · ${fm.appealable ? 'آخر ميعاد ${wdmy(s.formDue(fm).effective)}' : daysText(fm.days)}${fm.isRuling && fm.verdict.isNotEmpty ? ' · المنطوق: ${fm.verdict}' : ''}${fm.done ? ' · تم الطعن' : ''}']);
    }
  } else {
    rows.add(['نوع العمل', f.legalType]);
    for (final e in f.legalFields.entries) {
      final d = DateTime.tryParse(e.value);
      rows.add([e.key, d != null && e.value.contains('T') ? wdmy(d) : e.value]);
    }
    if (f.notes.isNotEmpty) rows.add(['ملاحظات', f.notes]);
  }
  return Report(title: 'ملف ${f.codeLabel} · ${f.title}', subtitle: f.isTax ? 'ملف ضريبي' : 'ملف قانوني', fileName: 'ملف ${f.codeLabel}', headers: const ['البيان', 'القيمة'], widths: const [1.4, 4], rows: rows);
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
      ['الملفات الضريبية', '${s.files.where((f) => f.isTax).length}'],
      ['الملفات القانونية', '${s.files.where((f) => !f.isTax).length}'],
      ['نماذج وقرارات مفتوحة', '${s.openForms.length}'],
      ['مواعيد خلال 7 أيام', '${s.openForms.where((f) => daysLeft(s.formDue(f).effective) <= 7).length}'],
      ['إقرارات هذا الشهر', '${month.length}'],
      ['إقرارات متبقية هذا الشهر', '${month.where((r) => !r.submitted).length}'],
      ['إقرارات متأخرة', '${s.lateReturns.length}'],
      ['مهام جارية', '${s.tasks.where((x) => x.status != TaskStatus.done).length}'],
      ['مهام متأخرة', '${s.tasks.where((x) => x.status != TaskStatus.done && x.due.isBefore(t)).length}'],
    ],
  );
}

Report logReport(AppState s, List<LogEntry> list) => Report(
  title: 'سجل النظام',
  subtitle: '${list.length} عملية',
  fileName: 'سجل النظام',
  headers: const ['التاريخ', 'العضو', 'العملية'],
  widths: const [1.4, 1.4, 4],
  rows: [
    for (final e in list) ['${dm(e.at)} ${hm(e.at)}', s.member(e.userId)?.name ?? '', e.action],
  ],
);
