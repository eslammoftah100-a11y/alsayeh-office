import '../services/file_drop.dart';
import '../widgets/law6_badge.dart';
import 'request_screens.dart' show showFormPreview, DownloadForms;
import '../widgets/desktop.dart';
import '../core/platform.dart';
import '../services/files.dart';
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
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
import '../widgets/secure_delete.dart';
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
    final prog = active.isEmpty
        ? 1.0
        : active.map((u) => u.progress).reduce((a, b) => a + b) / active.length;
    return Semantics(
      button: true,
      label: active.isEmpty
          ? 'تم الرفع'
          : 'جاري الرفع: ${elementsCount(active.length)}',
      child: Tap(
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
                child: CircularProgressIndicator(
                  value: prog,
                  strokeWidth: 2.5,
                  color: p.gold,
                  backgroundColor: p.chl,
                ),
              ),
              AppIcon(
                active.isEmpty ? 'check' : 'cloud',
                color: p.gold,
                size: 20,
              ),
              if (active.isNotEmpty)
                Positioned(
                  top: -2,
                  left: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: p.gold,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${active.length}',
                      style: txt(10.5, p.deep, w: FontWeight.w700),
                    ),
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
            padding: EdgeInsets.fromLTRB(
              12,
              MediaQuery.paddingOf(c).top + 70,
              12,
              20,
            ),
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
                        Text(
                          s.repo.isRemote ? 'جاري الرفع' : 'الحفظ في الخلفية',
                          style: head(FS.sub, p.ink),
                        ),
                        const Spacer(),
                        Text(
                          elementsCount(s.uploads.length),
                          style: txt(FS.meta, p.mut),
                        ),
                      ],
                    ),
                  ),
                  for (final u in s.uploads)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.line)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: p.chip,
                              borderRadius: BorderRadius.circular(10),
                            ),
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
                                  style: txt(
                                    FS.body,
                                    p.ink,
                                    w: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  u.sub,
                                  style: txt(
                                    FS.cap,
                                    u.state == UploadState.wait ? p.org : p.mut,
                                  ),
                                ),
                                if (u.state == UploadState.up) ...[
                                  const Gap(4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: u.progress,
                                      minHeight: 5,
                                      color: p.gold,
                                      backgroundColor: p.chip,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const Gap(8),
                          if (u.state == UploadState.up)
                            Text(
                              '${(u.progress * 100).round()}%',
                              style: txt(FS.meta, p.goldt, w: FontWeight.w700),
                            ),
                          if (u.state == UploadState.done)
                            AppIcon(
                              'check',
                              color: p.grn,
                              size: 18,
                              weight: 2.4,
                            ),
                          if (u.state == UploadState.wait)
                            AppIcon('wifioff', color: p.org, size: 18),
                        ],
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    color: p.bg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Text(
                      'كل ده شغال في الخلفية، تقدر تقفل التطبيق أو تفتحه عادي. والأيقونة بتختفي لما الرفع يخلص.',
                      style: txt(FS.cap, p.mut, height: 1.6),
                    ),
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
          final x = await ImagePicker().pickImage(
            source: ImageSource.camera,
            imageQuality: 82,
            maxWidth: 2400,
          );
          if (x == null) break;
          out.add(
            PickedDoc(x.name, await x.readAsBytes(), 'image', fromCamera: true),
          );
          if (!context.mounted) break;
          final more = await _askMorePages(context, out.length);
          if (!more) break;
        }
      case DocSource.gallery:
        final xs = await ImagePicker().pickMultiImage(
          imageQuality: 82,
          maxWidth: 2400,
        );
        for (final x in xs) {
          out.add(PickedDoc(x.name, await x.readAsBytes(), 'image'));
        }
      case DocSource.pdf:
        final r = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['pdf', 'doc', 'docx'],
        );
        for (final pf in r) {
          out.add(
            PickedDoc(
              pf.name,
              await pf.xFile.readAsBytes(),
              mimeOfName(pf.name),
            ),
          );
        }
    }
  } catch (_) {
    if (context.mounted)
      toast(
        context,
        src == DocSource.camera
            ? 'الكاميرا غير متاحة'
            : (src == DocSource.gallery
                  ? 'تعذّر فتح المعرض'
                  : 'تعذّر فتح الملفات'),
      );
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
      content: Text(
        count == 1 ? 'تم تصوير صفحة واحدة.' : 'تم تصوير $count صفحات.',
        style: txt(FS.body, p.mut, height: 1.6),
      ),
      actions: [
        TextButton(
          onPressed: () => popSelf(c, false),
          child: Text(
            'تم، إنهاء',
            style: txt(FS.body, p.mut, w: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: () => popSelf(c, true),
          child: Text(
            'تصوير صفحة أخرى',
            style: txt(FS.body, p.goldt, w: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// ورقة «إضافة مرفق»: كاميرا أو معرض أو PDF، وكلها متعددة. ترجع الملفات المختارة (فارغة عند الإلغاء).
Future<List<PickedDoc>> chooseDocs(
  BuildContext context, {
  String title = 'إضافة مرفق',
  String? sub,
  bool askName = true,
  String nameHint = 'مستند',
}) async {
  final p = AppPalette.of(context);
  final src = await showAppSheet<DocSource>(
    context,
    title: title,
    sub: sub,
    children: (c) => [
      if (!isDesktop) OptRow(
        icon: 'cam',
        title: 'تصوير بالكاميرا',
        sub: 'صفحة أو أكثر، وتُسأل بعد كل صورة',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () => popSelf(c, DocSource.camera),
      ),
      OptRow(
        icon: 'image',
        title: isDesktop ? 'اختيار صورة' : 'اختيار من المعرض',
        sub: isDesktop ? 'صورة أو أكثر من الكمبيوتر' : 'صورة أو أكثر من الموبايل',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () => popSelf(c, DocSource.gallery),
      ),
      OptRow(
        icon: 'doc',
        title: 'ملف PDF أو Word',
        sub: 'ملف أو أكثر من الملفات أو التنزيلات',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () => popSelf(c, DocSource.pdf),
      ),
      Text(
        'الرفع يكمل في الخلفية، ولو مفيش إنترنت يترفع لما يرجع',
        textAlign: TextAlign.center,
        style: txt(FS.cap, p.mut),
      ),
      OBtn('إلغاء', onTap: () => popSelf(c)),
    ],
  );
  if (src == null || !context.mounted) return const [];
  final docs = await pickDocs(context, src);
  if (docs.isEmpty || !askName || !context.mounted) return docs;
  await askDocsName(context, docs, hint: nameHint);
  return docs;
}

/// اسم المرفق اختياري: يمتلئ تلقائياً باسم الملف الحقيقي (بدون الامتداد) ويُعدَّل قبل الحفظ.
/// صورة الكاميرا لا اسم حقيقياً لها فتبقى فارغة = الاسم التلقائي. مع عدة ملفات يظهر الاسم الحقيقي لكل ملف.
Future<void> askDocsName(
  BuildContext context,
  List<PickedDoc> docs, {
  String hint = 'مستند',
}) async {
  final ctls = [for (final d in docs) TextEditingController(text: d.realName)];
  final go = await showAppSheet<bool>(
    context,
    title: docs.length == 1
        ? 'اسم المرفق (اختياري)'
        : 'أسماء المرفقات (اختيارية)',
    sub: docs.length == 1
        ? 'الاسم الذي تبحث به لاحقاً'
        : '${docs.length} ملفات، ولكل ملف اسمه الحقيقي',
    children: (c) {
      final p = AppPalette.of(c);
      return [
        for (var i = 0; i < docs.length; i++) ...[
          if (docs.length > 1)
            Text(
              docs[i].fromCamera
                  ? 'صورة ${i + 1} من الكاميرا'
                  : 'الملف ${i + 1}: ${docs[i].name}',
              style: txt(FS.meta, p.goldt, w: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          AppField(
            label: docs.length == 1 ? 'الاسم' : 'اسم الملف ${i + 1}',
            controller: ctls[i],
            compact: true,
            placeholder: docs[i].fromCamera ? '$hint (اسم تلقائي)' : hint,
          ),
          Text(
            docs[i].fromCamera
                ? 'اتركه فارغاً للاسم التلقائي، أو اكتب اسماً'
                : 'يمكنك تعديل اسم الملف قبل حفظه',
            style: txt(FS.cap, p.mut, w: FontWeight.w300),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: PBtn('حفظ', icon: 'check', onTap: () => popSelf(c, true)),
            ),
            const Gap(8),
            Expanded(
              child: OBtn('الاسم التلقائي', onTap: () => popSelf(c, false)),
            ),
          ],
        ),
      ];
    },
  );
  for (var i = 0; i < docs.length; i++) {
    docs[i].customName = go == true
        ? ctls[i].text.trim()
        : (go == null ? docs[i].realName : '');
  }
}

/// يحفظ مستندات الملف. التسمية تلقائية («مستند 1…») أو بالاسم الاختياري الذي كتبه المستخدم.
/// سؤال التوكيل لا يظهر إلا عند «إضافة التوكيل» صراحةً (poa = true): أول مستند هو التوكيل.
Future<void> addDocsToFile(
  BuildContext context,
  OfficeFile f,
  List<PickedDoc> docs, {
  bool poa = false,
}) async {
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
        AppField(
          label: 'رقم التوكيل',
          controller: no,
          compact: true,
          ltr: true,
        ),
        AppField(label: 'مكتب التوثيق', controller: nt, compact: true),
        Row(
          children: [
            Expanded(
              child: PBtn(
                'حفظ التوكيل',
                icon: 'check',
                onTap: () => popSelf(c, true),
              ),
            ),
            const Gap(8),
            Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c, false))),
          ],
        ),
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
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x80000000),
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: SizedBox(
              width: 260,
              child: ValueListenableBuilder<bool>(
                valueListenable: state,
                builder: (_, d, _) => UploadStatus(done: d, count: docs.length),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  var n = s.attachments
      .where((a) => a.fileId == f.id && a.formId.isEmpty && !a.isPoa)
      .length;
  try {
    for (var i = 0; i < docs.length; i++) {
      final isPoa = poa && i == 0;
      if (!isPoa) n++;
      final c = docs[i].customName?.trim() ?? '';
      await s.addAttachment(
        f: f,
        name: isPoa ? 'توكيل العميل' : (c.isNotEmpty ? c : 'مستند $n'),
        bytes: docs[i].bytes,
        mime: docs[i].mime,
        ext: docs[i].ext,
        isPoa: isPoa,
        poaNo: poaNo,
        notary: notary,
        quiet: true,
      );
    }
    state.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 1300));
  } finally {
    nav.pop();
  }
}

/// «إضافة مرفق» لملف العميل (نفس الورقة من الرئيسية ومن شاشة المستندات).
Future<void> showAddAttachment(
  BuildContext context,
  OfficeFile f, {
  bool poa = false,
}) async {
  final docs = await chooseDocs(
    context,
    title: poa ? 'إضافة التوكيل' : 'إضافة مرفق',
    sub: 'ملف ${f.codeLabel} · ${f.title}',
    askName: !poa,
  );
  if (!context.mounted) return;
  await addDocsToFile(context, f, docs, poa: poa);
}

/// 1.59 الكمبيوتر: ملفات أُفلتت على الملف المفتوح: الاسم ثم الحفظ كالإضافة العادية.
Future<void> dropIntoFile(BuildContext context, OfficeFile f, List<PickedDoc> docs) async {
  await askDocsName(context, docs);
  if (context.mounted) await addDocsToFile(context, f, docs);
}

Future<void> openAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) {
    if (context.mounted)
      toast(context, 'الملف غير متاح الآن: تأكد من الاتصال بالإنترنت');
    return;
  }
  if (!context.mounted) return;
  if (isDesktop) {
    final s = context.read<AppState>();
    // ملف طلب محفوظ: يُفتح الملف المحفوظ نفسه فوراً، ومعه PDF وWord بالشعار وبدونه.
    final r = s.visibleRequests.where((r) => r.pdfId == a.id || r.wordId == a.id).firstOrNull;
    final def = r == null ? null : s.templateDef(r.templateId);
    var file = path;
    var shown = a;
    if (r != null && def != null && a.isWord) {
      final pdf = s.attachments.where((x) => x.id == r.pdfId).firstOrNull;
      final pdfPath = pdf == null ? null : await s.ensureAttachment(pdf);
      if (!context.mounted) return;
      if (pdf == null || pdfPath == null) return showFormPreview(context, def, r.values, r.title, id: 'att-${a.id}');
      file = pdfPath;
      shown = pdf;
    }
    await openPreview(
      context,
      shown.isWord
          ? WordPreview(path: file, name: shown.name, shareName: shown.shareName)
          : AttachmentViewer(
              path: file,
              name: shown.name,
              isImage: shown.isImage,
              shareName: shown.shareName,
              onPrint: () => printAttachment(context, shown),
              downloads: r != null && def != null ? DownloadForms(def: def, values: r.values, name: r.title) : null,
            ),
      id: 'att-${a.id}',
    );
    return;
  }
  if (a.isWord) {
    // العارض الداخلي لا يعرض Word: يُفتح بتطبيق على الهاتف (Word أو غيره)
    final ok = await openPath(await _withExt(path, a.shareName));
    if (!ok && context.mounted)
      toast(
        context,
        'لا يوجد تطبيق يفتح ملفات Word على الهاتف: شاركه أو ثبّت Microsoft Word',
      );
    return;
  }
  // عرض داخل التطبيق بدل «فتح بواسطة»
  await push(
    context,
    AttachmentViewer(
      path: path,
      name: a.name,
      isImage: a.isImage,
      onShare: () => shareAttachment(context, a),
      onPrint: () => printAttachment(context, a),
    ),
  );
}

Future<void> shareAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) return;
  final res = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(path)],
      fileNameOverrides: [a.shareName],
      title: a.name,
    ),
  );
  if (res.status == ShareResultStatus.success) doneToast('تم إرسال ${a.name}');
}

/// نسخة مؤقتة بالامتداد الصحيح لفتح الملف بتطبيق آخر.
Future<String> _withExt(String path, String shareName) async {
  final dot = shareName.lastIndexOf('.');
  final ext = dot < 0 ? '' : shareName.substring(dot).toLowerCase();
  if (ext.isEmpty || path.toLowerCase().endsWith(ext)) return path;
  final dir = await getTemporaryDirectory();
  final out = File(
    '${dir.path}/${shareName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}',
  );
  await File(path).copy(out.path);
  return out.path;
}

/// حذف أي مرفق أو مادة في المكتبة: صفحة تحذير، ثم البصمة، أو كلمة المرور (للمالك ومدير المكتب).
Future<bool> deleteAttachmentFlow(BuildContext context, Attachment a) async {
  final s = context.read<AppState>();
  final where = a.isLibrary
      ? 'من المكتبة الضريبية والقانونية'
      : (a.isPoa
            ? 'من الملف (التوكيل)'
            : (a.taskId.isNotEmpty
                  ? 'من المهمة'
                  : (a.formId.isNotEmpty
                        ? 'من السجل ومن مستندات الملف'
                        : 'من مستندات الملف')));
  final ok = await confirmSecureDelete(
    context,
    title: a.isLibrary
        ? 'حذف من المكتبة؟'
        : (a.isPoa ? 'حذف التوكيل؟' : 'حذف المرفق؟'),
    body:
        'سيُحذف «${a.name}» (${a.kindLabel}) $where، ومن حساب المكتب.\n\nالحذف نهائي ولا يُنقل إلى سلة المهملات.\n\nبعد التأكيد سيُطلب منك ${isDesktop ? 'كلمة المرور' : 'البصمة، أو كلمة المرور'}.',
    note: 'الحذف النهائي لا يمكن التراجع عنه',
    undo: kUndoNever,
  );
  if (!ok) return false;
  await s.deleteAttachment(a);
  return true;
}

Future<void> printAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) return;
  if (a.isWord) {
    await openPath(await _withExt(path, a.shareName));
    return;
  }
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
            build: (_) =>
                pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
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
    return PreviewMark(id: 'att-${a.id}', child: AppCard(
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
              image: a.isImage && File(a.localPath).existsSync()
                  ? DecorationImage(
                      image: ResizeImage(
                        FileImage(File(a.localPath)),
                        width: 120,
                      ),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            alignment: Alignment.center,
            child: a.isImage ? null : AppIcon('doc', color: p.ink, size: 18),
          ),
          const Gap(10),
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
                Text(
                  '${a.kindLabel} · ${dm(a.addedAt)} · ${s.member(a.addedBy)?.name ?? ''}',
                  style: txt(FS.meta, p.mut),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IBtn(
            icon: 'download',
            label: 'تنزيل ${a.name}',
            onTap: () => shareAttachment(context, a),
          ),
          if (onDelete != null) ...[
            const Gap(6),
            IBtn(
              icon: 'trash',
              label: 'حذف ${a.name}',
              bg: p.redSoft,
              fg: p.red,
              onTap: onDelete,
            ),
          ],
        ],
      ),
    ));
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
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(10),
              image: doc.isImage
                  ? DecorationImage(
                      image: ResizeImage(MemoryImage(doc.bytes), width: 120),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            alignment: Alignment.center,
            child: doc.isImage ? null : AppIcon('doc', color: p.ink, size: 18),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (doc.customName ?? '').isNotEmpty
                      ? doc.customName!
                      : doc.name,
                  style: txt(FS.body, p.ink, w: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${doc.kindLabel} · ${(doc.bytes.length / 1048576).toStringAsFixed(1)} ميجا · يُحفظ عند الحفظ',
                  style: txt(FS.meta, p.mut),
                ),
              ],
            ),
          ),
          IBtn(icon: 'x', label: 'إزالة ${doc.name}', onTap: onRemove),
        ],
      ),
    );
  }
}

String _recordKind(TaxForm f) => f.isRuling
    ? 'حكم'
    : (f.isDecision ? 'قرار' : (f.isExam ? 'نموذج فحص' : 'نموذج'));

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
    final canAdd = !f.archived && s.can('docs.upload');
    return DropZone(
      label: 'أفلت الملف هنا لإضافته إلى مستندات الملف',
      enabled: canAdd,
      onDocs: (d) => dropIntoFile(context, f, d),
      child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'المستندات',
            sub: 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f.id, padding: const EdgeInsets.only(top: 6)),
            right: [const UploadIcon(), if (isDesktop && canAdd) AddWord('إضافة مرفق', key: const Key('add-doc'), onTap: () => showAddAttachment(context, f))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: p.dark
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x3814161A),
                              blurRadius: 22,
                              offset: Offset(0, 8),
                            ),
                          ],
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
                              image:
                                  poa != null &&
                                      poa.isImage &&
                                      File(poa.localPath).existsSync()
                                  ? DecorationImage(
                                      image: FileImage(File(poa.localPath)),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: poa != null && poa.isImage
                                ? null
                                : Text(
                                    poa == null ? 'صورة التوكيل' : 'PDF',
                                    textAlign: TextAlign.center,
                                    style: txt(10, p.onch2),
                                  ),
                          ),
                          const Gap(12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'أول مستند في الملف',
                                  style: txt(
                                    FS.cap,
                                    p.gold,
                                    w: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  poa?.name ?? 'توكيل العميل',
                                  style: head(FS.h2, p.onch),
                                ),
                                Text(
                                  poa == null
                                      ? 'لم يُضف التوكيل بعد'
                                      : 'رقم ${poa.poaNo.isEmpty ? '[—]' : poa.poaNo} · ${poa.notary.isEmpty ? '[مكتب التوثيق]' : poa.notary}',
                                  style: txt(FS.cap, p.onch2),
                                ),
                                Text(
                                  'متاح لكل أعضاء المكتب',
                                  style: txt(FS.cap, p.onch2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Gap(12),
                      if (poa != null)
                        Row(
                          children: [
                            Expanded(
                              child: _darkBtn(
                                context,
                                'فتح',
                                null,
                                () => openAttachment(context, poa),
                                gold: true,
                              ),
                            ),
                            const Gap(8),
                            Expanded(
                              child: _darkBtn(
                                context,
                                'تنزيل',
                                'download',
                                () => shareAttachment(context, poa),
                              ),
                            ),
                            const Gap(8),
                            Expanded(
                              child: _darkBtn(
                                context,
                                'طباعة',
                                'print',
                                () => printAttachment(context, poa),
                              ),
                            ),
                          ],
                        )
                      else if (s.can('poa.upload'))
                        _darkBtn(
                          context,
                          'إضافة التوكيل',
                          'plus',
                          () => showAddAttachment(context, f, poa: true),
                          gold: true,
                        ),
                    ],
                  ),
                ),
                const Gap(12),
                SectionTitle(
                  'مستندات الملف',
                  size: FS.sub,
                  trailing: Text(
                    docsCount(docs.length),
                    style: txt(FS.meta, p.mut),
                  ),
                ),
                const Gap(8),
                if (docs.isEmpty)
                  const EmptyState(text: 'لا توجد مستندات بعد', icon: 'doc'),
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
                            image: a.isImage && File(a.localPath).existsSync()
                                ? DecorationImage(
                                    image: ResizeImage(
                                      FileImage(File(a.localPath)),
                                      width: 120,
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: a.isImage
                              ? null
                              : AppIcon('doc', color: p.ink, size: 20),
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
                              Text(
                                '${a.kindLabel} · ${dm(a.addedAt)} · ${s.member(a.addedBy)?.name ?? ''}',
                                style: txt(FS.meta, p.mut),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (a.formId.isNotEmpty &&
                                  s.forms.any((x) => x.id == a.formId))
                                Text(
                                  '${_recordKind(s.forms.firstWhere((x) => x.id == a.formId))}: ${s.forms.firstWhere((x) => x.id == a.formId).name}',
                                  style: txt(
                                    FS.cap,
                                    p.goldt,
                                    w: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        IBtn(
                          icon: 'download',
                          label: 'تنزيل ${a.name}',
                          onTap: () => shareAttachment(context, a),
                        ),
                        if (s.can('docs.delete')) ...[
                          const Gap(6),
                          IBtn(
                            icon: 'trash',
                            label: 'حذف ${a.name}',
                            bg: p.redSoft,
                            fg: p.red,
                            onTap: () => deleteAttachmentFlow(context, a),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(8),
                ],
                Text(
                  'الرفع والتنزيل والحذف حسب صلاحيات كل عضو',
                  style: txt(FS.cap, p.mut),
                ),
                if (poa != null && s.can('poa.delete'))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LinkText(
                      'حذف التوكيل',
                      onTap: () => deleteAttachmentFlow(context, poa),
                    ),
                  ),
              ],
            ),
          ),
          if (f.archived)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: NoteBox(
                icon: 'archive',
                text:
                    'الملف في الأرشيف للعرض فقط. أرجعه من الأرشيف لإضافة مرفق.',
              ),
            )
          else if (!isDesktop && canAdd)
            BottomActions(
              children: [
                PBtn(
                  'إضافة مرفق',
                  icon: 'plus',
                  onTap: () => showAddAttachment(context, f),
                ),
              ],
            ),
        ],
      ),
    ));
  }

  Widget _darkBtn(
    BuildContext context,
    String t,
    String? icon,
    VoidCallback onTap, {
    bool gold = false,
  }) {
    final p = AppPalette.of(context);
    return Material(
      color: gold ? p.gold : p.ch2,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                AppIcon(icon, color: gold ? p.deep : p.onch, size: 15),
                const Gap(5),
              ],
              Text(
                t,
                style: txt(
                  FS.body,
                  gold ? const Color(0xFF17191C) : p.onch,
                  w: gold ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
