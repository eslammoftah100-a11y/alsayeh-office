import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:printing/printing.dart';

import '../core/palette.dart';
import '../widgets/ui.dart';

/// عارض داخلي للمرفقات: صورة بتكبير بالأصابع، وPDF صفحة صفحة. وإن تعذّر الـPDF يُفتح بقارئ الموبايل.
class AttachmentViewer extends StatefulWidget {
  const AttachmentViewer({
    super.key,
    required this.path,
    required this.name,
    required this.isImage,
    this.onShare,
    this.onPrint,
  });
  final String path;
  final String name;
  final bool isImage;
  final VoidCallback? onShare;
  final VoidCallback? onPrint;
  @override
  State<AttachmentViewer> createState() => _AttachmentViewerState();
}

class _AttachmentViewerState extends State<AttachmentViewer> {
  final List<Uint8List> _pages = [];
  bool _loading = false;
  bool _failed = false;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    if (!widget.isImage) _renderPdf();
  }

  Future<void> _renderPdf() async {
    setState(() => _loading = true);
    try {
      final bytes = await File(widget.path).readAsBytes();
      await for (final page in Printing.raster(bytes, dpi: 120)) {
        final png = await page.toPng();
        if (!mounted) return;
        setState(() => _pages.add(png));
      }
      if (_pages.isEmpty) _failed = true;
    } catch (_) {
      _failed = true;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (_failed) {
      await OpenFilex.open(widget.path);
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  Widget _zoom(ImageProvider img) => InteractiveViewer(
    minScale: 1,
    maxScale: 6,
    child: Center(
      child: Image(image: img, fit: BoxFit.contain, gaplessPlayback: true),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          TopHeader(
            title: widget.name,
            sub: widget.isImage
                ? 'اضغط بإصبعين للتكبير'
                : (_pages.isEmpty
                      ? 'جارٍ تجهيز الملف…'
                      : 'صفحة ${_index + 1} من ${_pages.length}${_loading ? '+' : ''}'),
            right: [
              if (widget.onShare != null)
                HBtn(icon: 'export', label: 'مشاركة', onTap: widget.onShare!),
              if (widget.onPrint != null)
                HBtn(icon: 'print', label: 'طباعة', onTap: widget.onPrint!),
            ],
          ),
          Expanded(
            child: widget.isImage
                ? _zoom(FileImage(File(widget.path)))
                : (_pages.isEmpty
                      ? Center(
                          child: _failed
                              ? Text(
                                  'تعذّر العرض',
                                  style: txt(FS.body, Colors.white),
                                )
                              : const CircularProgressIndicator(),
                        )
                      : PageView.builder(
                          itemCount: _pages.length,
                          onPageChanged: (i) => setState(() => _index = i),
                          itemBuilder: (_, i) => _zoom(MemoryImage(_pages[i])),
                        )),
          ),
          if (!widget.isImage && _pages.length > 1)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'اسحب يميناً ويساراً للتنقل بين الصفحات',
                style: txt(FS.cap, p.mut),
              ),
            ),
        ],
      ),
    );
  }
}
