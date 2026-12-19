import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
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

Future<void> _addBytes(BuildContext context, OfficeFile f, String name, Uint8List bytes, String mime) async {
  final s = context.read<AppState>();
  var isPoa = false;
  var poaNo = '';
  var notary = '';
  if (!s.attachmentsOf(f.id).any((a) => a.isPoa)) {
    final no = TextEditingController();
    final nt = TextEditingController();
    final r = await showAppSheet<bool>(
      context,
      title: 'هل هذا المستند توكيل العميل؟',
      sub: 'التوكيل أول مستند في الملف ومتاح لكل الأعضاء',
      children: (c) => [
        AppField(label: 'رقم التوكيل', controller: no, compact: true, ltr: true),
        AppField(label: 'مكتب التوثيق', controller: nt, compact: true),
        Row(
          children: [
            Expanded(
              child: PBtn('نعم، توكيل', icon: 'check', onTap: () => popSelf(c, true)),
            ),
            const Gap(8),
            Expanded(child: OBtn('مستند عادي', onTap: () => popSelf(c, false))),
          ],
        ),
      ],
    );
    isPoa = r ?? false;
    poaNo = no.text.trim();
    notary = nt.text.trim();
  }
  if (!context.mounted) return;
  final named = await askText(context, title: 'اسم المستند', label: 'الاسم', initial: isPoa ? 'توكيل العميل' : name);
  await s.addAttachment(f: f, name: named ?? name, bytes: bytes, mime: mime, isPoa: isPoa, poaNo: poaNo, notary: notary);
}

Future<void> captureFromCamera(BuildContext context, OfficeFile f) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 2400);
    if (x == null || !context.mounted) return;
    await _addBytes(context, f, 'صورة ${dm(DateTime.now())}.jpg', await x.readAsBytes(), 'image');
  } catch (_) {
    if (context.mounted) toast(context, 'الكاميرا غير متاحة');
  }
}

Future<void> showAddAttachment(BuildContext context, OfficeFile f) {
  final p = AppPalette.of(context);
  return showAppSheet(
    context,
    title: 'إضافة مرفق',
    sub: 'ملف ${f.codeLabel} · ${f.title}',
    children: (c) => [
      OptRow(
        icon: 'cam',
        title: 'تصوير بالكاميرا',
        sub: 'صورة جديدة للمستند',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () {
          popSelf(c);
          captureFromCamera(context, f);
        },
      ),
      OptRow(
        icon: 'image',
        title: 'اختيار من المعرض',
        sub: 'صورة أو أكثر من الموبايل',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () async {
          popSelf(c);
          try {
            final xs = await ImagePicker().pickMultiImage(imageQuality: 82, maxWidth: 2400);
            for (final x in xs) {
              if (!context.mounted) return;
              await _addBytes(context, f, x.name, await x.readAsBytes(), 'image');
            }
          } catch (_) {
            if (context.mounted) toast(context, 'تعذّر فتح المعرض');
          }
        },
      ),
      OptRow(
        icon: 'doc',
        title: 'ملف PDF',
        sub: 'من الملفات أو التنزيلات',
        tint: p.ch,
        iconColor: p.gold,
        onTap: () async {
          popSelf(c);
          try {
            final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf']);
            for (final pf in r) {
              if (!context.mounted) return;
              await _addBytes(context, f, pf.name, await pf.xFile.readAsBytes(), 'pdf');
            }
          } catch (_) {
            if (context.mounted) toast(context, 'تعذّر فتح الملفات');
          }
        },
      ),
      Text('الرفع يكمل في الخلفية، ولو مفيش إنترنت يترفع لما يرجع', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
      OBtn('إلغاء', onTap: () => popSelf(c)),
    ],
  );
}

Future<void> openAttachment(BuildContext context, Attachment a) async {
  final path = await context.read<AppState>().ensureAttachment(a);
  if (path == null) {
    if (context.mounted) toast(context, 'الملف غير متاح الآن: تأكد من الاتصال بالإنترنت');
    return;
  }
  final r = await OpenFilex.open(path);
  if (r.type != ResultType.done && context.mounted) toast(context, 'لا يوجد تطبيق يفتح هذا الملف');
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
                        _darkBtn(context, 'إضافة التوكيل', 'plus', () => showAddAttachment(context, f), gold: true),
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
