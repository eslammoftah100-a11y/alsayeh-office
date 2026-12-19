import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';
import 'viewer_screen.dart';
import '../widgets/nav.dart';

/// أيقونة الرفع في الهيدر، تظهر فقط أثناء الرفع أو التحميل.
class UploadIcon extends StatelessWidget {
  const UploadIcon({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (s.uploads.isEmpty) return const SizedBox.shrink();
    final active = s.uploads.where((u) => u.state != UploadState.done).toList();
    final prog = active.isEmpty ? 1.0 : active.map((u) => u.progress).reduce((a, b) => a + b) / active.length;
    return Semantics(
      button: true,
      label: active.isEmpty ? 'تم الرفع' : 'جاري الرفع: ${elementsCount(active.length)}',
      child: GestureDetector(
        onTap: () => showUploadPanel(context),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(color: p.ch2, shape: BoxShape.circle),
              ),
              SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(value: prog, strokeWidth: 2.5, color: p.gold, backgroundColor: p.chl),
              ),
              AppIcon(active.isEmpty ? 'check' : 'cloud', color: p.gold, size: 20),
              if (active.isNotEmpty)
                Positioned(
                  top: -2,
                  left: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: p.gold, borderRadius: BorderRadius.circular(9)),
                    alignment: Alignment.center,
                    child: Text('${active.length}', style: txt(10.5, p.deep, w: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showUploadPanel(BuildContext context) {
  final s = context.read<AppState>();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق',
    barrierColor: const Color(0x800A0B0D),
    pageBuilder: (c, _, _) => ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        final p = AppPalette.of(c);
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, MediaQuery.paddingOf(c).top + 70, 12, 20),
            child: Material(
              color: p.surf,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              elevation: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Row(
                      children: [
                        AppIcon('cloud', color: p.goldt, size: 20),
                        const Gap(8),
                        Text(s.repo.isRemote ? 'جاري الرفع' : 'الحفظ في الخلفية', style: head(FS.sub, p.ink)),
                        const Spacer(),
                        Text(elementsCount(s.uploads.length), style: txt(FS.meta, p.mut)),
                      ],
                    ),
                  ),
                  for (final u in s.uploads)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.line)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: p.chip, borderRadius: BorderRadius.circular(10)),
                            alignment: Alignment.center,
                            child: AppIcon(u.kind, color: p.ink, size: 17),
                          ),
                          const Gap(10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: txt(FS.body, p.ink, w: FontWeight.w600),
                                ),
                                Text(u.sub, style: txt(FS.cap, u.state == UploadState.wait ? p.org : p.mut)),
                                if (u.state == UploadState.up) ...[
                                  const Gap(4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(value: u.progress, minHeight: 5, color: p.gold, backgroundColor: p.chip),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Gap(8),
                          if (u.state == UploadState.up) Text('${(u.progress * 100).round()}%', style: txt(FS.meta, p.goldt, w: FontWeight.w700)),
                          if (u.state == UploadState.done) AppIcon('check', color: p.grn, size: 18, weight: 2.4),
                          if (u.state == UploadState.wait) AppIcon('wifioff', color: p.org, size: 18),
                        ],
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    color: p.bg,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Text('كل ده شغال في الخلفية، تقدر تقفل التطبيق أو تفتحه عادي. والأيقونة بتختفي لما الرفع يخلص.', style: txt(FS.cap, p.mut, height: 1.6)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

enum DocSource { camera, gallery, pdf }

/// يختار الملفات من المصدر: الكاميرا (تصوير متعدد: يُسأل بعد كل صورة «تصوير صفحة أخرى؟»)، أو المعرض (اختيار متعدد)، أو ملفات PDF (اختيار متعدد).
Future<List<PickedDoc>> pickDocs(BuildContext context, DocSource src) async {
  final out = <PickedDoc>[];
  try {
    switch (src) {
      case DocSource.camera:
        while (true) {
          final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 2400);
          if (x == null) break;
          out.add(PickedDoc(x.name, await x.readAsBytes(), 'image'));
          if (!context.mounted) break;
          final more = await _askMorePages(context, out.length);
          if (!more) break;
        }
      case DocSource.gallery:
        final xs = await ImagePicker().pickMultiImage(imageQuality: 82, maxWidth: 2400);
        for (final x in xs) {
          out.add(PickedDoc(x.name, await x.readAsBytes(), 'image'));
        }
      case DocSource.pdf:
        final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf']);
        for (final pf in r) {
          out.add(PickedDoc(pf.name, await pf.xFile.readAsBytes(), 'pdf'));
        }
    }
  } catch (_) {
    if (context.mounted) toast(context, src == DocSource.camera ? 'الكاميرا غير متاحة' : (src == DocSource.gallery ? 'تعذّر فتح المعرض' : 'تعذّر فتح الملفات'));
  }
  return out;
}

Future<bool> _askMorePages(BuildContext context, int count) async {
  final p = AppPalette.of(context);
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text('تصوير صفحة أخرى؟', style: head(FS.h2, p.ink)),
      content: Text(count == 1 ? 'تم تصوير صفحة واحدة.' : 'تم تصوير $count صفحات.', style: txt(FS.body, p.mut, height: 1.6)),
      actions: [
        TextButton(onPressed: () => popSelf(c, false), child: Text('تم، إنهاء', style: txt(FS.body, p.mut, w: FontWeight.w600))),
        TextButton(onPressed: () => popSelf(c, true), child: Text('تصوير صفحة أخرى', style: txt(FS.body, p.goldt, w: FontWeight.w700))),
      ],
    ),
  );
  return r ?? false;
}

/// ورقة «إضافة مرفق»: كاميرا أو معرض أو PDF، وكلها متعددة. ترجع الملفات المختارة (فارغة عند الإلغاء).
Future<List<PickedDoc>> chooseDocs(BuildContext context, {String title = 'إضافة مرفق', String? sub, bool askName = true, String nameHint = 'مستند'}) async {
  final p = AppPalette.of(context);
  final src = await showAppSheet<DocSource>(
    context,
    title: title,
    sub: sub,
    children: (c) => [
      OptRow(icon: 'cam', title: 'تصوير بالكاميرا', sub: 'صفحة أو أكثر، وتُسأل بعد كل صورة', tint: p.ch, iconColor: p.gold, onTap: () => popSelf(c, DocSource.camera)),
      OptRow(icon: 'image', title: 'اختيار من المعرض', sub: 'صورة أو أكثر من الموبايل', tint: p.ch, iconColor: p.gold, onTap: () => popSelf(c, DocSource.gallery)),
      OptRow(icon: 'doc', title: 'ملف PDF', sub: 'ملف أو أكثر من الملفات أو التنزيلات', tint: p.ch, iconColor: p.gold, onTap: () => popSelf(c, DocSource.pdf)),
      Text('الرفع يكمل في الخلفية، ولو مفيش إنترنت يترفع لما يرجع', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
      OBtn('إلغاء', onTap: () => popSelf(c)),
    ],
  );
  if (src == null || !context.mounted) return const [];
  final docs = await pickDocs(context, src);
  if (docs.isEmpty || !askName || !context.mounted) return docs;
  await askDocsName(context, docs, hint: nameHint);
  return docs;
}

/// اسم اختياري للمرفق ليسهل البحث عنه لاحقاً: الفارغ = الاسم التلقائي. مع عدة مرفقات يُضاف رقم تسلسلي.
Future<void> askDocsName(BuildContext context, List<PickedDoc> docs, {String hint = 'مستند'}) async {
  final p = AppPalette.of(context);
  final ctl = TextEditingController();
  final go = await showAppSheet<bool>(
    context,
    title: docs.length == 1 ? 'اسم المرفق (اختياري)' : 'اسم المرفقات (اختياري)',
    sub: 'اكتب اسماً تبحث به لاحقاً، مثل: توكيل خاص، عقد إيجار. اتركه فارغاً للاسم التلقائي.',
    children: (c) => [
      AppField(label: 'الاسم', controller: ctl, compact: true, placeholder: hint),
      if (docs.length > 1) Text('يُضاف رقم تسلسلي لكل مرفق: (1)، (2)…', style: txt(FS.cap, p.mut)),
      Row(children: [
        Expanded(child: PBtn('حفظ', icon: 'check', onTap: () => popSelf(c, true))),
        const Gap(8),
        Expanded(child: OBtn('تخطي', onTap: () => popSelf(c, false))),
      ]),
    ],
  );
  final base = ctl.text.trim();
  if (go != true || base.isEmpty) return;
  for (var i = 0; i < docs.length; i++) {
    docs[i].customName = docs.length == 1 ? base : '$base (${i + 1})';
  }
}

/// يحفظ مستندات الملف. التسمية تلقائية («مستند 1…») أو بالاسم الاختياري الذي كتبه المستخدم.
/// سؤال التوكيل لا يظهر إلا عند «إضافة التوكيل» صراحةً (poa = true): أول مستند هو التوكيل.
Future<void> addDocsToFile(BuildContext context, OfficeFile f, List<PickedDoc> docs, {bool poa = false}) async {
  if (docs.isEmpty) return;
  final s = context.read<AppState>();
  var poaNo = '';
  var notary = '';
  if (poa) {
    final no = TextEditingController();
    final nt = TextEditingController();
    final r = await showAppSheet<bool>(
      context,
      title: 'بيانات التوكيل',
      sub: 'التوكيل أول مستند في الملف ومتاح لكل الأعضاء',
      children: (c) => [
        AppField(label: 'رقم التوكيل', controller: no, compact: true, ltr: true),
        AppField(label: 'مكتب التوثيق', controller: nt, compact: true),
        Row(children: [
          Expanded(child: PBtn('حفظ التوكيل', icon: 'check', onTap: () => popSelf(c, true))),
          const Gap(8),
          Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c, false))),
        ]),
      ],
    );
    if (r != true) return;
    poaNo = no.text.trim();
    notary = nt.text.trim();
  }
  if (!context.mounted) return;
  final state = ValueNotifier<bool>(false);
  final nav = Navigator.of(context, rootNavigator: true);
  // مؤشر الرفع في منتصف الصفحة بدون الخروج منها
  unawaited(showDialog<void>(context: context, barrierDismissible: false, barrierColor: const Color(0x80000000), builder: (_) => PopScope(canPop: false, child: Center(child: Material(color: Colors.transparent, child: SizedBox(width: 260, child: ValueListenableBuilder<bool>(valueListenable: state, builder: (_, d, _) => UploadStatus(done: d, count: docs.length))))))));
  var n = s.attachments.where((a) => a.fileId == f.id && a.formId.isEmpty && !a.isPoa).length;
  try {
    for (var i = 0; i < docs.length; i++) {
      final isPoa = poa && i == 0;
      if (!isPoa) n++;
      await s.addAttachment(f: f, name: isPoa ? 'توكيل العميل' : (docs[i].customName ?? 'مستند $n'), bytes: docs[i].bytes, mime: docs[i].mime, isPoa: isPoa, poaNo: poaNo, notary: notary, quiet: true);
    }
    state.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 1300));
  } finally {
    nav.pop();
  }
}

/// «إضافة مرفق» لملف العميل (نفس الورقة من الرئيسية ومن شاشة المستندات).
Future<void> showAddAttachment(BuildContext context, OfficeFile f, {bool poa = false}) async {
  final docs = await chooseDocs(context, title: poa ? 'إضافة التوكيل' : 'إضافة مرفق', sub: 'ملف ${f.codeLabel} · ${f.title}', askName: !poa);
  if (!context.mounted) return;
  await addDocsToFile(context, f, docs, poa: poa);
}

Future<void> openAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) {
    if (context.mounted) toast(context, 'الملف غير متاح الآن: تأكد من الاتصال بالإنترنت');
    return;
  }
  if (!context.mounted) return;
  // عرض داخل التطبيق بدل «فتح بواسطة»
  await push(context, AttachmentViewer(path: path, name: a.name, isImage: a.isImage, onShare: () => shareAttachment(context, a), onPrint: () => printAttachment(context, a)));
}

Future<void> shareAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) return;
  final res = await SharePlus.instance.share(ShareParams(files: [XFile(path)], fileNameOverrides: ['${a.name}${a.isImage ? (a.name.endsWith('.jpg') ? '' : '.jpg') : (a.name.endsWith('.pdf') ? '' : '.pdf')}'], title: a.name));
  if (res.status == ShareResultStatus.success) doneToast('تم إرسال ${a.name}');
}

Future<void> printAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) return;
  final f = File(path);
  final bytes = await f.readAsBytes();
  if (a.isImage) {
    await Printing.layoutPdf(
      name: a.name,
      onLayout: (format) async {
        final doc = pw.Document();
        final img = pw.MemoryImage(bytes);
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (_) => pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
          ),
        );
        return doc.save();
      },
    );
  } else {
    await Printing.layoutPdf(name: a.name, onLayout: (_) async => bytes);
  }
}

/// صف مرفق مختصر (صورة مصغرة، الاسم، فتح، تنزيل، وحذف اختياري).
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({super.key, required this.a, this.onDelete});
  final Attachment a;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      onTap: () => openAttachment(context, a),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(10),
              image: a.isImage && File(a.localPath).existsSync() ? DecorationImage(image: ResizeImage(FileImage(File(a.localPath)), width: 120), fit: BoxFit.cover) : null,
            ),
            alignment: Alignment.center,
            child: a.isImage ? null : AppIcon('doc', color: p.ink, size: 18),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name, style: txt(FS.body, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${a.isImage ? 'صورة' : 'PDF'} · ${dm(a.addedAt)} · ${s.member(a.addedBy)?.name ?? ''}', style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IBtn(icon: 'download', label: 'تنزيل ${a.name}', onTap: () => shareAttachment(context, a)),
          if (onDelete != null) ...[const Gap(6), IBtn(icon: 'trash', label: 'حذف ${a.name}', bg: p.redSoft, fg: p.red, onTap: onDelete)],
        ],
      ),
    );
  }
}

/// مرفق مختار لم يُحفظ بعد (في شاشة تسجيل نموذج جديد أو تعديله).
class PendingDocTile extends StatelessWidget {
  const PendingDocTile({super.key, required this.doc, required this.onRemove});
  final PickedDoc doc;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: p.chip, borderRadius: BorderRadius.circular(10), image: doc.isImage ? DecorationImage(image: ResizeImage(MemoryImage(doc.bytes), width: 120), fit: BoxFit.cover) : null),
            alignment: Alignment.center,
            child: doc.isImage ? null : AppIcon('doc', color: p.ink, size: 18),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doc.name, style: txt(FS.body, p.ink, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${doc.isImage ? 'صورة' : 'PDF'} · ${(doc.bytes.length / 1048576).toStringAsFixed(1)} ميجا · يُحفظ مع السجل', style: txt(FS.meta, p.mut)),
              ],
            ),
          ),
          IBtn(icon: 'x', label: 'إزالة ${doc.name}', onTap: onRemove),
        ],
      ),
    );
  }
}

String _recordKind(TaxForm f) => f.isRuling ? 'حكم' : (f.isDecision ? 'قرار' : (f.isExam ? 'نموذج فحص' : 'نموذج'));

/// المستندات والتوكيلات.
class DocsScreen extends StatelessWidget {
  const DocsScreen({super.key, required this.fileId});
  final String fileId;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(fileId)!;
    final all = s.attachmentsOf(f.id);
    final poa = all.where((a) => a.isPoa).firstOrNull;
    final docs = all.where((a) => !a.isPoa).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: 'المستندات', sub: 'ملف ${f.codeLabel} · ${f.title}', right: const [UploadIcon()]),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: p.dark ? null : const [BoxShadow(color: Color(0x3814161A), blurRadius: 22, offset: Offset(0, 8))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 84,
                            decoration: BoxDecoration(
                              color: p.ch2,
                              borderRadius: BorderRadius.circular(10),
                              image: poa != null && poa.isImage && File(poa.localPath).existsSync() ? DecorationImage(image: FileImage(File(poa.localPath)), fit: BoxFit.cover) : null,
                            ),
                            alignment: Alignment.center,
                            child: poa != null && poa.isImage ? null : Text(poa == null ? 'صورة التوكيل' : 'PDF', textAlign: TextAlign.center, style: txt(10, p.onch2)),
                          ),
                          const Gap(12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('أول مستند في الملف', style: txt(FS.cap, p.gold, w: FontWeight.w600)),
                                Text(poa?.name ?? 'توكيل العميل', style: head(FS.h2, p.onch)),
                                Text(poa == null ? 'لم يُضف التوكيل بعد' : 'رقم ${poa.poaNo.isEmpty ? '[—]' : poa.poaNo} · ${poa.notary.isEmpty ? '[مكتب التوثيق]' : poa.notary}', style: txt(FS.cap, p.onch2)),
                                Text('متاح لكل أعضاء المكتب', style: txt(FS.cap, p.onch2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Gap(12),
                      if (poa != null)
                        Row(
                          children: [
                            Expanded(child: _darkBtn(context, 'فتح', null, () => openAttachment(context, poa), gold: true)),
                            const Gap(8),
                            Expanded(child: _darkBtn(context, 'تنزيل', 'download', () => shareAttachment(context, poa))),
                            const Gap(8),
                            Expanded(child: _darkBtn(context, 'طباعة', 'print', () => printAttachment(context, poa))),
                          ],
                        )
                      else
                        _darkBtn(context, 'إضافة التوكيل', 'plus', () => showAddAttachment(context, f, poa: true), gold: true),
                    ],
                  ),
                ),
                const Gap(12),
                SectionTitle(
                  'مستندات الملف',
                  size: FS.sub,
                  trailing: Text(docsCount(docs.length), style: txt(FS.meta, p.mut)),
                ),
                const Gap(8),
                if (docs.isEmpty) const EmptyState(text: 'لا توجد مستندات بعد', icon: 'doc'),
                for (final a in docs) ...[
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    onTap: () => openAttachment(context, a),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: p.chip,
                            borderRadius: BorderRadius.circular(12),
                            image: a.isImage && File(a.localPath).existsSync() ? DecorationImage(image: ResizeImage(FileImage(File(a.localPath)), width: 120), fit: BoxFit.cover) : null,
                          ),
                          alignment: Alignment.center,
                          child: a.isImage ? null : AppIcon('doc', color: p.ink, size: 20),
                        ),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.name,
                                style: txt(FS.body, p.ink, w: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text('${a.isImage ? 'صورة' : 'PDF'} · ${dm(a.addedAt)} · ${s.member(a.addedBy)?.name ?? ''}', style: txt(FS.meta, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                              if (a.formId.isNotEmpty && s.forms.any((x) => x.id == a.formId)) Text('${_recordKind(s.forms.firstWhere((x) => x.id == a.formId))}: ${s.forms.firstWhere((x) => x.id == a.formId).name}', style: txt(FS.cap, p.goldt, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        IBtn(icon: 'download', label: 'تنزيل ${a.name}', onTap: () => shareAttachment(context, a)),
                        if (s.canManage) ...[
                          const Gap(6),
                          IBtn(
                            icon: 'trash',
                            label: 'حذف ${a.name}',
                            bg: p.redSoft,
                            fg: p.red,
                            onTap: () async {
                              if (await confirm(context, 'حذف المستند؟', 'سيُحذف «${a.name}» من الملف.', yes: 'حذف', danger: true)) await s.deleteAttachment(a);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(8),
                ],
                Text('أي عضو يقدر يستعرض المرفق وينزّله، والحذف للمالك ومدير المكتب فقط', style: txt(FS.cap, p.mut)),
                if (poa != null && s.canManage)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LinkText(
                      'حذف التوكيل',
                      onTap: () async {
                        if (await confirm(context, 'حذف التوكيل؟', 'سيُحذف التوكيل من الملف.', yes: 'حذف', danger: true)) await s.deleteAttachment(poa);
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (f.archived)
            const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: NoteBox(icon: 'archive', text: 'الملف في الأرشيف للعرض فقط. أرجعه من الأرشيف لإضافة مرفق.'))
          else
            BottomActions(
              children: [PBtn('إضافة مرفق', icon: 'plus', onTap: () => showAddAttachment(context, f))],
            ),
        ],
      ),
    );
  }

  Widget _darkBtn(BuildContext context, String t, String? icon, VoidCallback onTap, {bool gold = false}) {
    final p = AppPalette.of(context);
    return Material(
      color: gold ? p.gold : p.ch2,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[AppIcon(icon, color: gold ? p.deep : p.onch, size: 15), const Gap(5)],
              Text(t, style: txt(FS.body, gold ? const Color(0xFF17191C) : p.onch, w: gold ? FontWeight.w700 : FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
