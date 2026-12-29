import '../core/platform.dart';
import '../services/files.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../core/palette.dart';
import '../widgets/desktop.dart';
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
    this.shareName,
    this.downloads,
    @visibleForTesting this.testPages,
  });
  final String path;
  final String name;
  final bool isImage;
  final VoidCallback? onShare;
  final VoidCallback? onPrint;

  /// اسم الملف بامتداده، لـ«تحميل» على الكمبيوتر.
  final String? shareName;

  /// أزرار تحميل بديلة على الكمبيوتر (طلب: PDF وWord بالشعار وبدونه).
  final Widget? downloads;

  /// للاختبار فقط: صفحات جاهزة (PNG) بدل تحويل الملف.
  final List<Uint8List>? testPages;
  @override
  State<AttachmentViewer> createState() => _AttachmentViewerState();
}

class _AttachmentViewerState extends State<AttachmentViewer> {
  final List<Uint8List> _pages = [];
  bool _loading = false;
  bool _failed = false;
  int _index = 0;
  final _scroll = ScrollController();

  /// مقاس كل صفحة (عرض/ارتفاع) من رأس PNG، لتعرف القائمة ارتفاع كل صفحة ورقم الصفحة الظاهرة.
  final List<double> _ratios = [];
  static const double _gap = 10;

  static double _pngRatio(Uint8List png) {
    // رأس PNG: العرض والارتفاع في البايتات 16..23 (big-endian).
    if (png.length < 24) return 1 / 1.414;
    final b = ByteData.sublistView(png);
    final w = b.getUint32(16), h = b.getUint32(20);
    return (w > 0 && h > 0) ? w / h : 1 / 1.414;
  }

  void _addPage(Uint8List png) {
    _pages.add(png);
    _ratios.add(_pngRatio(png));
  }

  /// 1.36: الملفات الكبيرة (قوانين وكتب بمئات الصفحات): التحويل الأول بدقة صغيرة جداً لكل الصفحات
  /// (مقاساتها ونسخة باهتة مكانها)، والصفحة تُحوَّل بالدقة الكاملة عند ظهورها فقط، ويبقى منها
  /// [_keepHi] صفحات حول الصفحة الحالية. كان العارض يحوّل كل الصفحات بالدقة الكاملة مرة واحدة.
  Uint8List? _bytes;
  final Map<int, Uint8List> _hi = {};
  final Set<int> _hiQueue = {};
  bool _hiRunning = false;
  static const int _keepHi = 6;
  static const double _lowDpi = 30;
  static const double _hiDpi = 120;

  void _wantHi(int i) {
    if (_bytes == null || _hi.containsKey(i) || _hiQueue.contains(i)) return;
    _hiQueue.add(i);
    _pumpHi();
  }

  Future<void> _pumpHi() async {
    if (_hiRunning) return;
    _hiRunning = true;
    try {
      while (_hiQueue.isNotEmpty && mounted) {
        // الأقرب للصفحة الحالية أولاً
        final i = (_hiQueue.toList()..sort((a, b) => (a - _index).abs().compareTo((b - _index).abs()))).first;
        _hiQueue.remove(i);
        if ((i - _index).abs() > _keepHi) continue; // مرّ عليها المستخدم
        try {
          await for (final page in Printing.raster(_bytes!, pages: [i], dpi: _hiDpi)) {
            final png = await page.toPng();
            if (!mounted) return;
            setState(() {
              _hi[i] = png;
              _hi.removeWhere((k, _) => (k - _index).abs() > _keepHi);
            });
          }
        } catch (_) {}
      }
    } finally {
      _hiRunning = false;
    }
  }

  /// رقم الصفحة يتبع التمرير: الصفحة التي تغطي ثلث الشاشة العلوي.
  void _onScroll() {
    if (!_scroll.hasClients || _ratios.isEmpty) return;
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    final probe = _scroll.offset + _scroll.position.viewportDimension / 3;
    var y = 0.0;
    var i = 0;
    for (; i < _ratios.length; i++) {
      y += (width - 2 * _gap) / _ratios[i] + _gap;
      if (probe < y) break;
    }
    final idx = i.clamp(0, _ratios.length - 1);
    if (idx != _index) setState(() => _index = idx);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (widget.testPages != null) {
      widget.testPages!.forEach(_addPage);
    } else if (!widget.isImage) {
      _renderPdf();
    }
  }

  Future<void> _renderPdf() async {
    setState(() => _loading = true);
    try {
      final bytes = await File(widget.path).readAsBytes();
      _bytes = bytes;
      if (isDesktop) {
        await _renderInBatches(bytes);
      } else {
        await for (final page in Printing.raster(bytes, dpi: _lowDpi)) {
          final png = await page.toPng();
          if (!mounted) return;
          setState(() => _addPage(png));
          if (_pages.length <= 2) _wantHi(_pages.length - 1);
        }
      }
      if (_pages.isEmpty) _failed = true;
    } catch (_) {
      _failed = true;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (_failed) {
      await openPath(widget.path);
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  /// ويندوز: التحويل يجري على خيط الواجهة، فتُحوَّل الصفحات دفعات صغيرة: الأولى فوراً بالدقة الكاملة،
  /// ثم الباقي أربعاً أربعاً مع فاصل يترك الواجهة تستجيب.
  Future<void> _renderInBatches(Uint8List bytes) async {
    var start = 0;
    while (mounted) {
      final count = start == 0 ? 1 : 4;
      var got = 0;
      await for (final page in Printing.raster(bytes, pages: [for (var i = 0; i < count; i++) start + i], dpi: start == 0 ? _hiDpi : _lowDpi)) {
        final png = await page.toPng();
        if (!mounted) return;
        got++;
        setState(() {
          if (start == 0) _hi[0] = png;
          _addPage(png);
        });
      }
      if (got < count) return;
      start += count;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }

  /// «فتح خارج التطبيق»: نفس الملف ببرنامج على الموبايل. أندرويد يعرض البرامج اللي بتفتح PDF ليختار منها،
  /// إلا لو اختار المستخدم قبل كده برنامجاً «دائماً» فيفتح به مباشرة. المتصفح يظهر فقط لو كان يقبل فتح PDF من الجهاز.
  Future<void> _openOutside() async {
    final ok = await openPath(widget.path, type: 'application/pdf');
    if (!ok && mounted) {
      toast(context, 'لا يوجد تطبيق يفتح ملفات PDF على الهاتف: شاركه أو ثبّت قارئ PDF');
    }
  }

  /// الملف كله من أعلى لأسفل كالبرامج الخارجية: صفحة بعد صفحة.
  /// كل صفحة على ورقة بيضاء بحجمها: التحويل يخرج الصفحة بلا خلفية (شفافة) في ملفات كثيرة، فكان النص الأسود يختفي على خلفية العارض السوداء.
  /// التكبير بإصبعين على الملف كله؛ إصبع واحد لأعلى وأسفل يمرّر الصفحات، ويميناً ويساراً يحرّك المكبَّر.
  Widget _document() => isDesktop
      ? WheelZoomList(
          listKey: const Key('pdf-pages'),
          controller: _scroll,
          padding: const EdgeInsets.all(_gap),
          itemCount: _pages.length,
          itemBuilder: _page,
        )
      : InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          panAxis: PanAxis.horizontal,
          child: ListView.builder(
            key: const Key('pdf-pages'),
            controller: _scroll,
            padding: const EdgeInsets.all(_gap),
            itemCount: _pages.length,
            itemBuilder: _page,
          ),
        );

  Widget _page(BuildContext context, int i) => Padding(
        padding: EdgeInsets.only(bottom: i == _pages.length - 1 ? 0 : _gap),
        child: AspectRatio(
          aspectRatio: _ratios[i],
          child: ColoredBox(
            key: Key('pdf-paper-$i'),
            color: Colors.white,
            child: Builder(
              builder: (_) {
                final hi = _hi[i];
                if (hi == null) _wantHi(i);
                return Image(
                  image: MemoryImage(hi ?? _pages[i]),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                );
              },
            ),
          ),
        ),
      );

  /// الكمبيوتر: الصورة بعرض المعاينة، العجلة تمرّر وCtrl + العجلة تكبّر.
  Widget _image(ImageProvider img) => WheelZoomList(
    itemCount: 1,
    itemBuilder: (_, _) => Image(image: img, fit: BoxFit.fitWidth, gaplessPlayback: true),
  );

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
      bottomNavigationBar: isDesktop ? widget.downloads ?? DownloadBar(path: widget.path, name: widget.shareName ?? widget.path.split(RegExp(r'[\\/]')).last) : null,
      backgroundColor: Colors.black,
      body: Column(
        children: [
          TopHeader(
            title: widget.name,
            sub: widget.isImage
                ? (isDesktop ? 'Ctrl + عجلة الماوس للتكبير' : 'اضغط بإصبعين للتكبير')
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
                ? (isDesktop ? _image(ResizeImage(FileImage(File(widget.path)), width: 2200, policy: ResizeImagePolicy.fit)) : _zoom(FileImage(File(widget.path))))
                : (_pages.isEmpty
                      ? Center(
                          child: _failed
                              ? Text(
                                  'تعذّر العرض',
                                  style: txt(FS.body, Colors.white),
                                )
                              : const CircularProgressIndicator(),
                        )
                      : _document()),
          ),
          if (!widget.isImage && _pages.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ActionPill('فتح خارج التطبيق', key: const Key('pdf-open-outside'), icon: 'doc', onTap: _openOutside),
                  if (_pages.length > 1) ...[
                    const SizedBox(height: 6),
                    Text(isDesktop ? 'العجلة للتنقل بين الصفحات، وCtrl + العجلة للتكبير' : 'اسحب لأعلى وأسفل للتنقل بين الصفحات، وبإصبعين للتكبير', style: txt(FS.cap, p.mut)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// «تحميل الملف» أسفل المعاينة على الكمبيوتر: الملف كما رُفع.
class DownloadBar extends StatelessWidget {
  const DownloadBar({super.key, required this.path, required this.name});
  final String path;
  final String name;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      color: p.bg,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(child: OBtn('فتح', icon: 'eye', onTap: () => openPath(path))),
          const Gap(8),
          Expanded(
            child: PBtn('تحميل الملف', icon: 'download', onTap: () async {
              if (await saveAs(name, await File(path).readAsBytes())) doneToast('تم حفظ الملف');
            }),
          ),
        ],
      ),
    );
  }
}

/// ملف Word مرفوع: لا معاينة داخلية له، فتح أو تحميل.
class WordPreview extends StatelessWidget {
  const WordPreview({super.key, required this.path, required this.name, required this.shareName});
  final String path;
  final String name;
  final String shareName;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      bottomNavigationBar: DownloadBar(path: path, name: shareName),
      body: Column(
        children: [
          TopHeader(title: name, sub: 'ملف Word'),
          Expanded(child: Center(child: Text('ملفات Word تُفتح ببرنامج Word على الكمبيوتر', style: txt(FS.meta, p.mut)))),
        ],
      ),
    );
  }
}
