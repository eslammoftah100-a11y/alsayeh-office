// 1.23: «قوالب الطلبات» — القائمة الجانبية، ملء الطلب، «الطلبات المقدمة» في الملف ومع السجل المرتبط.
// الرسم والإخراج (PDF وWord) من محرك lib/forms المستقل.
import '../logic/law6.dart';
import '../widgets/law6_badge.dart';
import '../widgets/desktop.dart';
import '../core/platform.dart';
import '../services/files.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/requests.dart';
import '../forms/forms.dart';
import '../logic/dates.dart';
import '../logic/returns.dart' show kKindWindowNote, kindLeftLine, kindEditLeftText;
import '../logic/search.dart';
import '../services/export_service.dart' show requestsReport, showExportSheet;
import '../services/refund_excel.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll, kUndoNever;
import 'docs_screen.dart';
import 'viewer_screen.dart';

// ======================= أدوات الرسم =======================

FormStyle? _style;
ui.Image? _officeLogo;

/// شعار المصلحة وخط التطبيق لرسم القوالب (يُحمَّل مرة واحدة).
/// 1.45: مع [logo] يُرسم شعار المكتب أعلى الصفحة الأولى.
Future<FormStyle> loadFormStyle({bool logo = false}) async {
  if (_style == null) {
    final data = await rootBundle.load('assets/images/eta_emblem.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    _style = FormStyle(emblem: frame.image, font: 'IBMPlexSansArabic');
  }
  if (!logo) return _style!;
  if (_officeLogo == null) {
    final data = await rootBundle.load('assets/images/office_logo.png');
    _officeLogo = (await (await ui.instantiateImageCodec(data.buffer.asUint8List())).getNextFrame()).image;
  }
  return _style!.withLogo(_officeLogo);
}

/// شعار أصغر لملف Word (1.26: 29 ك بدل 445 ك، بنفس الشكل عند الطباعة).
Future<Uint8List> _emblemPng() async =>
    (await rootBundle.load('assets/images/eta_emblem_docx.png')).buffer.asUint8List();

Future<Uint8List> _asset(String p) async => (await rootBundle.load(p)).buffer.asUint8List();

/// Word القالب بخط النموذج نفسه مضمّناً في الملف، وبشعار المكتب مع [logo] (1.45).
Future<Uint8List> requestDocx(FormDef def, FValues v, {bool logo = false}) async => formDocx(
  def,
  v,
  await _emblemPng(),
  officeLogoPng: logo ? await _asset('assets/images/office_logo_docx.png') : null,
  fontRegular: await _asset('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
  fontBold: await _asset('assets/fonts/IBMPlexSansArabic-Bold.ttf'),
);

const kWithOfficeLogo = 'بشعار المكتب', kNoOfficeLogo = 'بدون شعار المكتب';

/// 1.45: اختيار «بشعار المكتب / بدون شعار المكتب» للطباعة والإخراج؛ الهاتف يتذكر آخر اختيار.
class OfficeLogoSeg extends StatelessWidget {
  const OfficeLogoSeg({super.key, this.onChanged});
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Seg(
      key: const Key('office-logo-seg'),
      height: isDesktop ? 28 : 40,
      pad: isDesktop ? 2 : 4,
      options: const [kWithOfficeLogo, kNoOfficeLogo],
      selected: s.officeLogoOnForms ? kWithOfficeLogo : kNoOfficeLogo,
      onChanged: (o) {
        final on = o == kWithOfficeLogo;
        if (on == s.officeLogoOnForms) return;
        s.setOfficeLogoOnForms(on);
        onChanged?.call(on);
      },
    );
  }
}

/// يعرض PDF من بايتات في العارض الداخلي بمشاركة وطباعة.
Future<void> showPdfBytes(
  BuildContext context,
  Uint8List bytes,
  String name,
) async {
  final dir = await getTemporaryDirectory();
  final safe = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  final f = File('${dir.path}/$safe.pdf');
  await f.writeAsBytes(bytes, flush: true);
  if (!context.mounted) return;
  await openPreview(
    context,
    AttachmentViewer(
      shareName: '$safe.pdf',
      path: f.path,
      name: name,
      isImage: false,
      onShare: () => SharePlus.instance.share(
        ShareParams(files: [XFile(f.path)], fileNameOverrides: ['$safe.pdf'], title: name),
      ),
      onPrint: () => Printing.layoutPdf(onLayout: (_) async => bytes, name: name),
    ),
  );
}

/// معاينة قالب (1.26): الصفحات المرسومة تُعرض مباشرة بلا بناء PDF ثم تحويله صوراً من جديد.
/// PDF يُبنى فقط عند «مشاركة» أو «طباعة» من نفس الصفحات، فالمطبوع هو المعروض نفسه.
/// 1.45: أعلى المعاينة اختيار «بشعار المكتب / بدون شعار المكتب»، والمشاركة والطباعة بالمعروض.
Future<void> showFormPreview(BuildContext context, FormDef def, FValues values, String title, {String? id}) async {
  final name = title.trim().isEmpty ? def.title : title.trim();
  final s = context.read<AppState>();
  final pages = await _renderPages(context, def, values, s.officeLogoOnForms, name);
  if (pages == null) return;
  if (!context.mounted) {
    pages.dispose();
    return;
  }
  await openPreview(context, FormPreviewScreen(key: ObjectKey(pages), pages: pages, name: name, def: def, values: values), id: id);
}

Future<FormPages?> _renderPages(BuildContext context, FormDef def, FValues values, bool logo, String name) async {
  FormPages? pages;
  try {
    pages = await _busy(context, 'جارٍ تجهيز المعاينة…', () async => renderFormChecked(def, values, await loadFormStyle(logo: logo)));
  } on FormRenderException catch (e) {
    if (context.mounted) toast(context, '$e');
    return null;
  }
  if (pages != null && pages.repaired && context.mounted) context.read<AppState>().noteRenderRepaired(name);
  return pages;
}

class FormPreviewScreen extends StatefulWidget {
  const FormPreviewScreen({super.key, required this.pages, required this.name, this.def, this.values = const {}});
  final FormPages pages;
  final String name;
  /// القالب وبياناته لإعادة الرسم عند تغيير اختيار شعار المكتب (1.45).
  final FormDef? def;
  final FValues values;
  @override
  State<FormPreviewScreen> createState() => _FormPreviewScreenState();
}

class _FormPreviewScreenState extends State<FormPreviewScreen> {
  int _index = 0;
  Future<Uint8List>? _pdf;
  late FormPages _pages = widget.pages;

  Future<Uint8List> _bytes() => _pdf ??= formPdfFromPages(_pages, widget.name);

  String get _safe => widget.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  Future<void> _share() async {
    final b = await _busy(context, 'جارٍ تجهيز PDF…', _bytes);
    if (b == null) return;
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$_safe.pdf');
    await f.writeAsBytes(b, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], fileNameOverrides: ['$_safe.pdf'], title: widget.name));
  }

  Future<void> _print() => Printing.layoutPdf(onLayout: (_) => _bytes(), name: widget.name);

  Future<void> _relogo(bool logo) async {
    final def = widget.def;
    if (def == null) return;
    final pages = await _renderPages(context, def, widget.values, logo, widget.name);
    if (pages == null) return;
    if (!mounted) {
      pages.dispose();
      return;
    }
    final old = _pages;
    setState(() {
      _pages = pages;
      _pdf = null;
      _index = _index.clamp(0, pages.images.length - 1);
    });
    old.dispose();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final imgs = _pages.images;
    return Scaffold(
      backgroundColor: Colors.black,
      bottomNavigationBar: isDesktop && widget.def != null ? DownloadForms(def: widget.def!, values: widget.values, name: widget.name, merged: true) : null,
      body: Column(
        children: [
          TopHeader(
            title: widget.name,
            sub: 'صفحة ${_index + 1} من ${imgs.length}',
            right: [
              HBtn(icon: 'export', label: 'مشاركة', onTap: _share),
              HBtn(icon: 'print', label: 'طباعة', onTap: _print),
            ],
          ),
          if (widget.def != null)
            Padding(
              padding: isDesktop ? const EdgeInsets.fromLTRB(12, 4, 12, 2) : const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: OfficeLogoSeg(onChanged: _relogo),
            ),
          Expanded(
            child: PageView.builder(
              key: ValueKey(_pages),
              itemCount: imgs.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => InteractiveViewer(
                minScale: 1,
                maxScale: 6,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: imgs[i].width / imgs[i].height,
                    child: RawImage(image: imgs[i], fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                  ),
                ),
              ),
            ),
          ),
          if (imgs.length > 1)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('اسحب يميناً ويساراً للتنقل بين الصفحات', style: txt(FS.cap, p.mut)),
            ),
        ],
      ),
    );
  }
}

/// ملفا الطلب: PDF من رسم محمي، وWord (1.26).
/// 1.45: بشعار المكتب مع [logo] (الاختيار وقت الحفظ).
Future<(Uint8List, Uint8List)> requestFiles(FormDef def, FValues v, String title, {bool logo = false}) async {
  final pdf = await formPdf(def, v, await loadFormStyle(logo: logo), title: title);
  final docx = await requestDocx(def, v, logo: logo);
  return (pdf, docx);
}

/// تنفيذ مهمة طويلة بمؤشر انتظار.
Future<T?> _busy<T>(BuildContext context, String msg, Future<T> Function() job) async {
  final p = AppPalette.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: p.gold),
              const Gap(12),
              Text(msg, style: txt(FS.meta, p.ink)),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    return await job();
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}

/// PDF فارغ للقالب (للعرض أو التنزيل بلا كتابة).
Future<void> showBlankTemplate(BuildContext context, FormDef d) => showFormPreview(context, d, const {}, d.title, id: 'tpl-${d.id}');

String _defaultTitle(FormDef d, Map<String, dynamic> v) {
  if (d.id == 'eta-1-appeal-petition') {
    final t = '${v['formType'] ?? ''}'.trim();
    return t.isEmpty ? 'صحيفة طعن' : 'صحيفة طعن على نموذج $t';
  }
  return d.title;
}

// ======================= القائمة الجانبية: قوالب الطلبات =======================

const kLargeCentre = 'مركز كبار ومتوسطي الممولين وجه بحري';
const kLargeCentreShort = 'مركز كبار ومتوسطي وجه بحري';

/// الكمبيوتر: «مركز كبار ومتوسطي وجه بحري» في خانات النموذج التي لا تسع الاسم الكامل،
/// ومنه ما قُصّ سابقاً. الاسم الكامل يبقى في بيانات الملف.
String officeForField(String v, int? limit) {
  if (!isDesktop || limit == null || limit >= kLargeCentre.length || limit < kLargeCentreShort.length) return v;
  final t = v.trim();
  return t.length > 20 && kLargeCentre.startsWith(t) ? kLargeCentreShort : v;
}

/// ملاحظة: القوالب نفسها مشتركة مع الموبايل، والتغيير في القيمة المكتوبة فقط.
class RequestTemplatesScreen extends StatelessWidget {
  const RequestTemplatesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('requests.view')) return const NoAccessScreen(title: 'قوالب الطلبات');
    if (isDesktop) return const _DesktopTemplates();
    final all = s.requestTemplates;
    final cats = <String>[];
    for (final d in all) {
      final c = d.category.isEmpty ? 'أخرى' : d.category;
      if (!cats.contains(c)) cats.add(c);
    }
    String catOf(FormDef d) => d.category.isEmpty ? 'أخرى' : d.category;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'قوالب الطلبات',
            sub: '${all.length} قالب · ${s.visibleRequests.length} طلب مقدَّم',
            right: [
              if (s.can('requests.templates'))
                HBtn(
                  icon: 'plus',
                  label: 'إضافة نموذج',
                  onTap: () => pushFull(context, const CustomTemplateScreen()),
                ),
            ],
          ),
          Expanded(
            child: Builder(builder: (context) {
              final children = <Widget>[
                const NoteBox(icon: 'info', text: kTemplatesGuide),
                const Gap(10),
                AppCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => push(context, const SubmittedRequestsScreen()),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: p.golds, borderRadius: BorderRadius.circular(12)),
                        alignment: Alignment.center,
                        child: AppIcon('list', color: p.goldt, size: 20),
                      ),
                      const Gap(10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('الطلبات المقدمة', style: txt(FS.data, p.ink, w: FontWeight.w600)),
                            Text('${s.visibleRequests.length} طلب في كل الملفات · حسب النوع', style: txt(FS.cap, p.mut)),
                          ],
                        ),
                      ),
                      AppIcon('chev', color: p.mut, size: 18),
                    ],
                  ),
                ),
                for (final c in cats) ...[
                  const Gap(14),
                  SectionTitle(c, size: FS.sub),
                  const Gap(6),
                  for (final d in all.where((x) => catOf(x) == c)) ...[
                    TemplateTile(def: d),
                    const Gap(8),
                  ],
                ],
              ];
              return ListView(padding: const EdgeInsets.all(16), children: children);
            }),
          ),
        ],
      ),
    );
  }
}

/// الكمبيوتر: «القوالب | الطلبات المقدمة»، والأقسام نفسها تصفّي الاثنين وبجوار كل قسم عدده (1.59).
class _DesktopTemplates extends StatefulWidget {
  const _DesktopTemplates();
  @override
  State<_DesktopTemplates> createState() => _DesktopTemplatesState();
}

class _DesktopTemplatesState extends State<_DesktopTemplates> {
  static const _all = 'الكل', _allTypes = 'كل الأنواع';
  final _q = TextEditingController();
  bool _sent = false;
  String _cat = _all, _type = _allTypes, _status = '';

  static String _catOf(FormDef d) => d.category.isEmpty ? 'أخرى' : d.category;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final all = s.requestTemplates;
    final cats = <String>[];
    for (final d in all) {
      if (!cats.contains(_catOf(d))) cats.add(_catOf(d));
    }
    final catById = {for (final d in all) d.id: _catOf(d)};
    final sentAll = s.visibleRequests;
    String catOfReq(OfficeRequest r) => catById[r.templateId] ?? 'أخرى';
    // طلب من قالب حُذف: يبقى ظاهراً في «أخرى».
    if (_sent && sentAll.any((r) => catOfReq(r) == 'أخرى') && !cats.contains('أخرى')) cats.add('أخرى');
    final q = _q.text.trim();
    bool hitT(FormDef d) => q.isEmpty || textMatches(d.title, q) || textMatches(d.formNo, q);
    bool hitR(OfficeRequest r) {
      final f = s.file(r.fileId);
      return q.isEmpty ||
          textMatches(r.title, q) ||
          textMatches(f?.title ?? '', q) ||
          (isNumericQuery(q) && ((f != null && digitsMatch(f.codeLabel, q)) || digitsMatch(f?.regNo ?? '', q)));
    }

    final tpl = all.where(hitT).toList();
    final req = sentAll.where(hitR).toList();
    int count(String c) => _sent
        ? (c == _all ? req.length : req.where((r) => catOfReq(r) == c).length)
        : (c == _all ? tpl.length : tpl.where((d) => _catOf(d) == c).length);
    final names = [_all, ...cats];
    if (!names.contains(_cat)) _cat = _all;
    final labels = {for (final c in names) c: '$c (${count(c)})'};
    String back(String label) => names.firstWhere((c) => labels[c] == label, orElse: () => _all);
    void pick(String c) => setState(() {
      _cat = c;
      _type = _allTypes;
    });

    // الطلبات المقدمة داخل القسم: النوع ثم الحالة.
    final inCat = req.where((r) => _cat == _all || catOfReq(r) == _cat).toList();
    final types = <String, int>{};
    for (final r in inCat) {
      final t = requestTypeName(s, r);
      types[t] = (types[t] ?? 0) + 1;
    }
    if (!types.containsKey(_type)) _type = _allTypes;
    List<OfficeRequest> sentOf(String cat) => [
      for (final r in req)
        if ((cat == _all || catOfReq(r) == cat) && (cat != _cat || _type == _allTypes || requestTypeName(s, r) == _type) && (_status.isEmpty || r.status == _status)) r,
    ];
    final sent = sentOf(_cat);
    final filter = [
      if (_cat != _all) _cat,
      if (_type != _allTypes) _type,
      if (_status.isNotEmpty) 'الحالة: ${ReqStatus.label(_status)}',
      if (q.isNotEmpty) 'بحث: $q',
    ].join(' · ');
    final tplLabel = 'القوالب (${all.length})', sentLabel = 'الطلبات المقدمة (${sentAll.length})';

    final section = _sent ? 'requests' : 'templates';
    return SearchScope(
      query: q,
      section: section,
      child: Scaffold(
        backgroundColor: p.bg,
        body: Column(
          children: [
            HeaderFrame(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(alignment: AlignmentDirectional.centerStart, child: _ModeSwitch(
                          options: [tplLabel, sentLabel],
                          selected: _sent ? sentLabel : tplLabel,
                          onChanged: (v) => setState(() {
                            _sent = v == sentLabel;
                            _type = _allTypes;
                            _status = '';
                          }),
                        )),
                      ),
                      const Gap(12),
                      if (_sent && s.can('export.lists') && sent.isNotEmpty)
                        BackWord(key: const Key('export-requests'), label: 'تصدير القائمة', icon: 'export', onTap: () => showExportSheet(context, requestsReport(s, sent, filter, type: (r) => requestTypeName(s, r), period: requestPeriod))),
                      if (!_sent && s.can('requests.templates'))
                        BackWord(key: const Key('add-template'), label: 'إضافة قالب', icon: 'plus', onTap: () => pushFull(context, const CustomTemplateScreen())),
                      if (Navigator.of(context).canPop()) ...[const Gap(8), BackWord(onTap: () => backSelf(context))],
                    ],
                  ),
                  const Gap(10),
                  // العرض الكامل: الأقسام والبحث في سطر. وبعد التضييق: الأقسام في قائمة واحدة والبحث بجوارها.
                  LayoutBuilder(builder: (context, box) {
                    final hint = _sent ? 'اسم الطلب أو الملف' : 'اسم القالب أو رقمه';
                    if (box.maxWidth >= 1150) {
                      return HeaderTools(
                        options: [for (final c in names) labels[c]!],
                        selected: labels[_cat]!,
                        onChanged: (v) => pick(back(v)),
                        controller: _q,
                        hint: hint,
                        section: section,
                        onSearch: (_) => setState(() {}),
                      );
                    }
                    return Row(
                      children: [
                        _Drop(
                          key: const Key('cats-menu'),
                          label: box.maxWidth < 640 ? '' : 'القسم',
                          value: _cat,
                          onHeader: true,
                          width: box.maxWidth < 640 ? 190 : 260,
                          options: [for (final c in names) (c, count(c))],
                          onChanged: pick,
                        ),
                        const Gap(8),
                        Expanded(child: HeaderSearch(section: section, controller: _q, hint: box.maxWidth < 640 ? 'بحث' : hint, height: 36, active: _q.text.isNotEmpty, onChanged: (_) => setState(() {}))),
                      ],
                    );
                  }),
                ],
              ),
            ),
            if (_sent && sentAll.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: LayoutBuilder(
                  builder: (context, box) => Row(
                    children: [
                      if (types.length > 1) ...[
                        _Drop(
                          key: const Key('type-menu'),
                          label: 'نوع الطلب',
                          value: _type,
                          width: (box.maxWidth * 0.36).clamp(180.0, 300.0),
                          options: [(_allTypes, inCat.length), for (final t in types.entries) (t.key, t.value)],
                          onChanged: (v) => setState(() => _type = v),
                        ),
                        const Gap(12),
                      ],
                      _Drop(
                        key: const Key('status-menu'),
                        label: 'الحالة',
                        value: _status.isEmpty ? _all : ReqStatus.label(_status),
                        width: (box.maxWidth * 0.3).clamp(150.0, 220.0),
                        options: [
                          (_all, inCat.where((r) => _type == _allTypes || requestTypeName(s, r) == _type).length),
                          for (final st in ReqStatus.all)
                            (ReqStatus.label(st), inCat.where((r) => r.status == st && (_type == _allTypes || requestTypeName(s, r) == _type)).length),
                        ],
                        onChanged: (v) => setState(() => _status = v == _all ? '' : ReqStatus.all.firstWhere((x) => ReqStatus.label(x) == v)),
                      ),
                      const Gap(14),
                      Expanded(
                        child: Text(
                          '${requestsCount(sent.length)}${_cat == _all ? '' : ' في «$_cat»'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: txt(FS.meta, p.mut),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: SwipeSections(
                key: ValueKey(_sent),
                tabs: names,
                selected: _cat,
                onChanged: pick,
                builder: (context, tab) {
                  const pad = EdgeInsets.fromLTRB(20, 14, 20, 16);
                  if (_sent) {
                    final list = sentOf(tab);
                    return ListView(
                      padding: pad,
                      children: [
                        if (list.isEmpty) EmptyState(text: sentAll.isEmpty ? 'لا توجد طلبات مقدمة بعد' : 'لا توجد طلبات مطابقة', icon: 'reqform'),
                        for (final r in list) ...[RequestTile(request: r, showFile: true), const Gap(8)],
                      ],
                    );
                  }
                  final list = [for (final d in tpl) if (tab == _all || _catOf(d) == tab) d];
                  // القوالب كلها مبنية، ليبقى المختار ظاهراً بعد تضييق القائمة.
                  return SingleChildScrollView(
                    padding: pad,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (list.isEmpty) const EmptyState(text: 'لا توجد قوالب مطابقة', icon: 'reqform'),
                        for (final c in cats)
                          if (list.any((d) => _catOf(d) == c)) ...[
                            if (tab == _all) ...[SectionTitle(c, size: FS.sub), const Gap(6)],
                            for (final d in list.where((x) => _catOf(x) == c)) ...[TemplateTile(def: d), const Gap(8)],
                            if (tab == _all) const Gap(6),
                          ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر مزدوج كبير في رأس الصفحة: المختار أبيض.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.options, required this.selected, required this.onChanged});
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.ch2, borderRadius: BorderRadius.circular(999)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in options)
              Semantics(
                selected: o == selected,
                button: true,
                child: Material(
                  color: o == selected ? p.bg : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onChanged(o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
                      child: Text(o, style: head(FS.h2, o == selected ? p.ink : p.onch2)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// قائمة منسدلة بعدد بجوار كل اختيار.
class _Drop extends StatelessWidget {
  const _Drop({super.key, required this.label, required this.value, required this.options, required this.onChanged, required this.width, this.onHeader = false});
  final String label, value;
  final List<(String, int)> options;
  final ValueChanged<String> onChanged;
  final double width;
  final bool onHeader;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: label.isEmpty ? 'القسم' : label,
      position: PopupMenuPosition.under,
      color: p.surf,
      constraints: BoxConstraints(minWidth: width, maxWidth: width + 60, maxHeight: 460),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.line)),
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final (o, n) in options)
          PopupMenuItem(
            value: o,
            height: 42,
            child: Row(
              children: [
                Expanded(child: Text(o, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.body, p.ink, w: o == value ? FontWeight.w700 : FontWeight.w400))),
                const Gap(10),
                Text('$n', style: txt(FS.meta, p.mut)),
              ],
            ),
          ),
      ],
      child: Container(
        width: width,
        height: onHeader ? 36 : 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: onHeader ? p.ch2 : p.surf,
          borderRadius: BorderRadius.circular(onHeader ? 999 : 14),
          border: Border.all(color: onHeader ? p.gold : p.line),
        ),
        child: Row(
          children: [
            if (label.isNotEmpty) Text('$label:  ', style: txt(FS.meta, onHeader ? p.onch2 : p.mut)),
            Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.body, onHeader ? p.onch : p.ink, w: FontWeight.w600))),
            AppIcon('down', color: onHeader ? p.gold : p.ink, size: 16),
          ],
        ),
      ),
    );
  }
}

/// فترة الطلب كما كُتبت فيه: نص، أو السنتان «من / إلى»، أو تاريخان.
String requestPeriod(OfficeRequest r) {
  String v(String k) => '${r.values[k] ?? ''}'.trim();
  for (final k in const ['periods', 'period']) {
    if (v(k).isNotEmpty) return v(k);
  }
  final years = [v('yearFrom'), v('yearTo')].where((x) => x.isNotEmpty).toSet();
  if (years.isNotEmpty) return years.join(' / ');
  final dates = [v('periodFrom'), v('periodTo')].where((x) => x.isNotEmpty).toSet();
  return dates.join(' - ');
}

class TemplateTile extends StatelessWidget {
  const TemplateTile({super.key, required this.def, this.fileId});
  final FormDef def;
  final String? fileId; // من داخل ملف: الملء مباشرة على هذا الملف
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final d = def;
    final isCustom = d.id.startsWith(ReqTplIds.customPrefix);
    return PreviewMark(id: 'tpl-${d.id}', child: AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => isDesktop && fileId == null && !isCustom ? showBlankTemplate(context, d) : _templateActions(context, d, fileId: fileId),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: AppIcon('reqform', color: p.gold, size: 20),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HiText(d.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                HiText(
                  [
                    if (d.formNo.isNotEmpty && d.id != kDisputeId) d.formNo,
                    if (d.id == kDisputeId) 'القانون رقم ${s.disputeLawNo} لسنة ${s.disputeLawYear}',
                    if (d.pages.length > 1) d.expand != null ? 'يزيد حتى ${d.pages.length} صفحات' : '${d.pages.length} صفحات',
                    if (isCustom) 'قالب المكتب',
                  ].join(' · '),
                  style: txt(FS.cap, p.mut),
                ),
              ],
            ),
          ),
          if (s.can('requests.add'))
            IBtn(
              icon: 'edit',
              size: 38,
              label: 'ملء الطلب',
              onTap: () => startRequest(context, d, fileId: fileId),
            ),
          IBtn(
            icon: 'eye',
            size: 38,
            label: 'عرض القالب فارغاً',
            onTap: () => showBlankTemplate(context, d),
          ),
        ],
      ),
    ));
  }
}

Future<void> _templateActions(BuildContext context, FormDef d, {String? fileId}) async {
  final s = context.read<AppState>();
  final isCustom = d.id.startsWith(ReqTplIds.customPrefix);
  await showAppSheet<void>(
    context,
    title: d.title,
    sub: d.id == kDisputeId ? 'القانون رقم ${s.disputeLawNo} لسنة ${s.disputeLawYear}' : d.formNo,
    children: (c) => [
      if (s.can('requests.add'))
        OptRow(
          icon: 'edit',
          title: 'ملء الطلب',
          sub: 'بيانات الملف تُملأ تلقائياً وتقبل التعديل، ويُحفظ PDF وWord في الملف',
          onTap: () {
            popSelf(c);
            startRequest(context, d, fileId: fileId);
          },
        ),
      OptRow(
        icon: 'eye',
        title: 'عرض القالب فارغاً',
        sub: 'PDF للعرض أو الطباعة أو المشاركة بلا كتابة',
        onTap: () {
          popSelf(c);
          showBlankTemplate(context, d);
        },
      ),
      if (refundSheetOf(d.id) != null)
        OptRow(
          icon: 'table',
          title: 'Excel فارغ',
          sub: 'الجدول بعنوانه وأعمدته للكتابة عليه مباشرة في Excel',
          onTap: () {
            popSelf(c);
            openRefundExcel(context, d, const {}, d.title);
          },
        ),
      if (d.id == kDisputeId && s.can('requests.templates'))
        OptRow(
          icon: 'law',
          title: 'رقم القانون وسنته',
          sub: 'عند تجديد إنهاء المنازعات بقانون جديد. باقي الطلب ثابت كما صدر',
          onTap: () {
            popSelf(c);
            editDisputeLaw(context);
          },
        ),
      if (isCustom && s.can('requests.templates')) ...[
        OptRow(
          icon: 'edit',
          title: 'تعديل القالب',
          sub: 'العنوان والنص ومسميات الخانات',
          onTap: () {
            popSelf(c);
            pushFull(context, CustomTemplateScreen(id: d.id));
          },
        ),
        OptRow(
          icon: 'trash',
          title: 'حذف القالب',
          sub: 'الطلبات المحفوظة منه تبقى في ملفاتها',
          tint: AppPalette.of(context).red,
          onTap: () async {
            popSelf(c);
            if (await confirm(context, 'حذف القالب؟', 'يُحذف «${d.title}» من قوالب الطلبات. الطلبات المحفوظة منه تبقى في ملفاتها.', yes: 'حذف', danger: true, who: kWhoAll, undo: kUndoNever)) {
              await s.deleteCustomTemplate(d.id);
            }
          },
        ),
      ],
    ],
  );
}

Future<void> editDisputeLaw(BuildContext context) async {
  final s = context.read<AppState>();
  final no = TextEditingController(text: s.disputeLawNo);
  final yr = TextEditingController(text: s.disputeLawYear);
  String? err;
  await showAppSheet<void>(
    context,
    title: 'قانون إنهاء المنازعات',
    sub: 'يتغير في الطلب رقم القانون وسنته فقط',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          children: [
            Row(
              children: [
                Expanded(child: AppField(label: 'رقم القانون', controller: no, keyboard: TextInputType.number, digitsOnly: true, mic: false, error: err)),
                const Gap(10),
                Expanded(child: AppField(label: 'لسنة', controller: yr, keyboard: TextInputType.number, digitsOnly: true, maxLength: 4, mic: false)),
              ],
            ),
            const Gap(12),
            PBtn(
              'حفظ',
              icon: 'check',
              onTap: () async {
                if (no.text.trim().isEmpty || yr.text.trim().length != 4) {
                  set(() => err = 'اكتب رقم القانون، والسنة 4 أرقام');
                  return;
                }
                await s.setDisputeLaw(no.text, yr.text);
                if (c.mounted) popSelf(c);
              },
            ),
          ],
        ),
      ),
    ],
  );
}

/// بدء طلب: من داخل ملف يُملأ على الملف مباشرة؛ ومن القائمة الجانبية يُختار الملف أولاً،
/// أو «غير مسجل» فيُفتح ملف جديد تلقائياً من بيانات الطلب عند الحفظ.
Future<void> startRequest(BuildContext context, FormDef d, {String? fileId}) async {
  if (fileId != null) {
    await pushFull(context, RequestFillScreen(templateId: d.id, fileId: fileId));
    return;
  }
  final p = AppPalette.of(context);
  // طلب العدول لا يكون إلا لملف مسجل خاضع لقانون 6.
  final r = d.id == kLaw6WithdrawalId ? 'file' : await showAppSheet<String>(
    context,
    title: 'الطلب على أي ملف؟',
    sub: d.title,
    children: (c) => [
      OptRow(
        icon: 'folder',
        title: 'ملف مسجل',
        sub: 'اختر الملف لتُملأ بياناته تلقائياً',
        onTap: () => popSelf(c, 'file'),
      ),
      OptRow(
        icon: 'plus',
        title: 'رقم التسجيل غير موجود في الملفات',
        sub: 'اكتب البيانات في الطلب، ويُفتح ملف جديد تلقائياً عند الحفظ',
        iconColor: p.gold,
        onTap: () => popSelf(c, 'new'),
      ),
    ],
  );
  if (r == null || !context.mounted) return;
  if (r == 'new') {
    await pushFull(context, RequestFillScreen(templateId: d.id));
    return;
  }
  final f = await chooseFile(context, taxOnly: true, title: 'اختر الملف');
  if (f != null && context.mounted) {
    await pushFull(context, RequestFillScreen(templateId: d.id, fileId: f.id));
  }
}

// ======================= ملء الطلب =======================

/// حد الخانة بلا قطع لبيان أطول منها نزل من الملف: التعديل عليه يقصره ولا يطيله.
class _Limit extends TextInputFormatter {
  _Limit(this.max);
  final int max;
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    if (now.text.length <= max || now.text.length <= old.text.length) return now;
    if (old.text.length >= max) return old;
    return TextEditingValue(text: now.text.substring(0, max), selection: TextSelection.collapsed(offset: max));
  }
}

class RequestFillScreen extends StatefulWidget implements EntryScreen {
  const RequestFillScreen({
    super.key,
    required this.templateId,
    this.fileId,
    this.requestId,
    this.recordId = '',
  });
  final String templateId;
  final String? fileId;
  final String? requestId; // تعديل طلب محفوظ
  final String recordId;
  @override
  State<RequestFillScreen> createState() => _RequestFillScreenState();
}

class _RequestFillScreenState extends State<RequestFillScreen> {
  late FormDef def;
  final values = <String, dynamic>{};
  final ctrls = <String, TextEditingController>{};
  final _last = <String, String>{}; // آخر نص في كل خانة
  late final TextEditingController title;
  late final TextEditingController notes;
  String recordId = '';
  String status = ReqStatus.submitted;
  DateTime submitted = DateTime.now();
  String? fileId;
  bool titleTouched = false;
  bool _saving = false;
  String? err;
  late final Map<String, int> limits; // أقصى حروف لكل خانة من مساحتها في النموذج
  /// 1.31: جداول رد الضريبة (فواتير الشراء، أذون الإفراج، شهادات الدخل): السطور تُكتب سطراً سطراً.
  RefundSheet? sheet;
  int rows = 1;

  /// يتغير مع كل كتابة ليتحدّث رسم المعاينة الحية على الكمبيوتر.
  final _typed = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    def = s.templateDef(widget.templateId)!;
    final ex = s.request(widget.requestId);
    fileId = ex?.fileId ?? widget.fileId;
    if (ex != null) {
      values.addAll(ex.values);
      recordId = ex.recordId;
      status = ex.status;
      submitted = ex.submittedAt;
      titleTouched = true;
    } else {
      values.addAll(s.requestAutofill(def, s.file(fileId)));
      recordId = widget.recordId;
    }
    limits = formInputLimits(def);
    // الكمبيوتر: خانة المأمورية الأضيق (صحيفة الطعن، 24) تسع الاسم المختصر بتصغير خفيف في النموذج.
    if (isDesktop) {
      for (final i in def.inputs) {
        final lim = limits[i.key];
        if (i.src == FSrc.office && lim != null && lim >= 24 && lim < kLargeCentreShort.length) limits[i.key] = kLargeCentreShort.length;
      }
    }
    sheet = refundSheetOf(def.id);
    if (_gated && fileId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted && !await _law6Gate(s.file(fileId)) && mounted) popSelf(context);
      });
    }
    if (sheet != null) rows = math.max(1, sheet!.lastFilled(values));
    for (final i in def.inputs) {
      if (_isText(i.kind)) {
        // طلب جديد فقط: المحفوظ يبقى كما كُتب.
        if (ex == null && i.src == FSrc.office && values[i.key] != null) values[i.key] = officeForField('${values[i.key]}', limits[i.key]);
        final c = TextEditingController(text: '${values[i.key] ?? ''}');
        _last[i.key] = c.text;
        ctrls[i.key] = c
          ..addListener(() {
            // الكمبيوتر: اسم المركز المختصر في الخانة التي لا تسع الاسم الكامل.
            if (i.src == FSrc.office) {
              final short = officeForField(c.text, limits[i.key]);
              if (short != c.text) {
                c.value = TextEditingValue(text: short, selection: TextSelection.collapsed(offset: short.length));
                return;
              }
            }
            // الحد يُفرض أيضاً على ما يُكتب بالميكروفون: يُقطع عند آخر كلمة كاملة تسعها الخانة.
            // 1.59: بيان نزل من الملف أطول من الخانة لا يُقطع وهو يُعدَّل: يقصر ولا يطول.
            final lim = limits[i.key];
            final was = _last[i.key] ?? '';
            if (lim != null && c.text.length > lim && was.length > lim) {
              if (c.text.length > was.length) {
                c.value = TextEditingValue(text: was, selection: TextSelection.collapsed(offset: was.length));
                return;
              }
            } else if (lim != null && c.text.length > lim) {
              var t = c.text.substring(0, lim);
              final sp = t.lastIndexOf(' ');
              if (sp > lim * 0.6) t = t.substring(0, sp);
              c.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
              return;
            }
            _last[i.key] = c.text;
            values[i.key] = c.text;
            _typed.value++;
            if (i.key == 'formType' && !titleTouched) title.text = _defaultTitle(def, values);
            if (i.key == 'regNo' && fileId == null) _matchRegNo(c.text);
          });
      }
    }
    title = TextEditingController(text: ex?.title ?? _defaultTitle(def, values));
    notes = TextEditingController(text: ex?.notes ?? '');
  }

  bool _isText(FKind k) =>
      k == FKind.text || k == FKind.long || k == FKind.number || k == FKind.amount || k == FKind.regNo || k == FKind.dayMonth || k == FKind.year;

  /// طلب عدول جديد (11/1) يخضع لشرط القانون 6.
  bool get _gated => def.id == kLaw6WithdrawalId && widget.requestId == null;

  /// يمنع طلب العدول لملف غير خاضع، وينبّه قبل مضي 5 سنوات. false = لا يُستكمل.
  Future<bool> _law6Gate(OfficeFile? f) async {
    final s = context.read<AppState>();
    final block = law6WithdrawalBlock(f, s.requests);
    final note = block == null ? law6EarlyWithdrawalNote(f!, s.requests) : null;
    if (block == null && note == null) return true;
    final p = AppPalette.of(context);
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text(block ?? 'تنبيه', style: head(FS.h2, p.ink)),
        content: note == null ? null : Text(note, style: txt(FS.body, p.mut, height: 1.6)),
        actions: [
          TextButton(onPressed: () => popSelf(c, false), child: Text('رجوع', style: txt(FS.body, p.mut, w: FontWeight.w700))),
          if (block == null)
            EnterTarget(label: 'متابعة', onEnter: () => popSelf(c, true), child: TextButton(onPressed: () => popSelf(c, true), child: Text('متابعة', style: txt(FS.body, p.goldt, w: FontWeight.w700)))),
        ],
      ),
    );
    return go ?? false;
  }

  /// ربط الطلب بملف مسجل: تنزل بيانات الممول كلها (من الملف والعميل) وتبقى قابلة للتعديل.
  Future<void> _applyFile(OfficeFile f) async {
    if (_gated && (!await _law6Gate(f) || !mounted)) return;
    final s = context.read<AppState>();
    final auto = s.requestAutofill(def, f);
    const keep = {FSrc.signerName, FSrc.signerRole, FSrc.today, FSrc.none};
    setState(() {
      fileId = f.id;
      for (final i in def.inputs) {
        final fromFile = !keep.contains(i.src) || i.key == 'taxTypes' || i.key == 'taxType' || (i.src == FSrc.none && '${values[i.key] ?? ''}'.trim().isEmpty);
        if (!fromFile) continue;
        final v = auto[i.key];
        if (v == null) continue;
        values[i.key] = v;
        final c = ctrls[i.key];
        if (c != null && c.text != '$v') {
          _last[i.key] = '$v';
          c.text = '$v';
        }
      }
    });
    toast(context, 'تم ملء بيانات «${f.title}» من الملف');
  }

  void _matchRegNo(String t) {
    final reg = normSearch(t).replaceAll(RegExp(r'[^0-9]'), '');
    if (reg.length != 9) return;
    final f = context.read<AppState>().visibleFiles.where((x) => x.regNo == reg).firstOrNull;
    if (f != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _applyFile(f) : null);
  }

  /// اقتراحات الملفات المسجلة أثناء كتابة اسم الممول (طلب بلا ملف).
  Widget _taxpayerSuggestions(TextEditingController c, {bool byReg = false}) {
    final p = AppPalette.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: c,
      builder: (_, v, _) {
        if (fileId != null) return const SizedBox.shrink();
        final s = context.read<AppState>();
        // 1.26: الرقم يُطابق من أول رقمين، والاسم بأي جزء منه؛ ولا يظهر ما اختير بالفعل
        final hits = s
            .taxpayerMatches(v.text, byReg: byReg)
            .where((f) => !('${values['regNo'] ?? ''}'.trim() == f.regNo && '${values['taxpayer'] ?? ''}'.trim() == f.title.trim()))
            .toList();
        if (hits.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ممول مسجل؟ اختره لتنزل بياناته كلها', style: txt(FS.cap, p.mut)),
              const Gap(4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in hits)
                    ActionChip(
                      mouseCursor: WidgetStateMouseCursor.clickable,
                      label: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: Text('${f.title} · ${f.codeLabel}', style: txt(FS.cap, p.ink, w: FontWeight.w600))),
                        Law6Badge(f.id, padding: const EdgeInsetsDirectional.only(start: 6)),
                      ]),
                      backgroundColor: p.golds,
                      side: BorderSide(color: p.line),
                      onPressed: () => _applyFile(f),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// عداد الحروف تحت الخانة: المكتوب / الحد المسموح به في النموذج.
  Widget? _counter(FInput i, TextEditingController c) {
    final lim = limits[i.key];
    if (lim == null || lim >= 4000) return null;
    final p = AppPalette.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: c,
      builder: (_, v, _) => Text(
        v.text.length > lim
            ? '${v.text.length} / $lim حرفاً · أطول من مساحتها، فتُطبع بخط أصغر. اختصرها لو أردت'
            : '${v.text.length} / $lim ${inputRule(i).digits ? 'رقماً' : 'حرفاً'} · حد مساحتها في النموذج',
        style: txt(FS.cap, v.text.length > lim ? p.red : (v.text.length == lim ? p.goldt : p.mut)),
      ),
    );
  }

  /// 1.31: مبلغ يُطبع معه تفقيطه في النموذج الأصلي (إقرار المسئولية): التفقيط يظهر تحت الخانة كما سيُطبع.
  Widget _withWords(FInput i, TextEditingController c) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ?_counter(i, c),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: c,
          builder: (_, v, _) => v.text.trim().isEmpty ? const SizedBox.shrink() : Text(amountText(v.text), style: txt(FS.cap, p.ink)),
        ),
      ],
    );
  }

  /// أقسام الإدخال بالترتيب الموحد (1.25)، والخانة المشروطة (لجنة الطعن أو المحكمة) تظهر حسب الاختيار.
  List<(String, List<FInput>)> get _groups => [
    for (final (g, items) in formInputSections(def))
      if (items.where((i) => fwhen(i.when, values) && !_isRowKey(i.key)).toList() case final l when l.isNotEmpty) (g, l),
  ];

  bool _isRowKey(String k) => sheet != null && RegExp('^${sheet!.prefix}\\d+_').hasMatch(k);
  String _rowKey(int r, String col) => '${sheet!.prefix}${r}_$col';

  /// يحذف سطراً من الجدول وتصعد السطور التي بعده مكانه، فلا تبقى فجوة في المطبوع.
  void _deleteRow(int r) {
    final sh = sheet!;
    setState(() {
      for (var i = r; i <= sh.maxRows; i++) {
        for (final (c, _, _, _) in sh.inputCols) {
          final next = i < sh.maxRows ? values[_rowKey(i + 1, c)] : null;
          if (next == null || '$next'.isEmpty) {
            values.remove(_rowKey(i, c));
          } else {
            values[_rowKey(i, c)] = next;
          }
          final ct = ctrls[_rowKey(i, c)];
          if (ct != null && ct.text != '${values[_rowKey(i, c)] ?? ''}') ct.text = '${values[_rowKey(i, c)] ?? ''}';
        }
      }
      rows = math.max(1, rows - 1);
    });
  }

  /// سطور الجدول: بطاقة لكل سطر بخانات أعمدته، و«إضافة سطر» حتى أقصى ما يسعه النموذج، والإجمالي يتحدث مع الكتابة.
  List<Widget> _sheetRows() {
    final sh = sheet!;
    final p = AppPalette.of(context);
    final byKey = {for (final i in def.inputs) i.key: i};
    final amounts = [for (final c in sh.sums) for (var r = 1; r <= sh.maxRows; r++) ?ctrls[_rowKey(r, c)]];
    return [
      const Gap(16),
      SectionTitle('سطور الجدول', size: FS.sub),
      const Gap(4),
      Text('اكتب السطور بالترتيب، وتزيد صفحات الجدول تلقائياً حتى ${sh.maxRows} سطراً. يُستخرج الجدول أيضاً ملف Excel.', style: txt(FS.cap, p.mut)),
      for (var r = 1; r <= rows; r++) ...[
        const Gap(10),
        AppCard(
          key: ValueKey('row$r'),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('السطر $r', style: txt(FS.data, p.ink, w: FontWeight.w600))),
                  if (rows > 1 || sh.inputCols.any((c) => '${values[_rowKey(r, c.$1)] ?? ''}'.isNotEmpty))
                    IBtn(icon: 'trash', size: 34, label: 'حذف السطر', onTap: () => _deleteRow(r)),
                ],
              ),
              for (final (c, _, _, _) in sh.inputCols)
                if (byKey[_rowKey(r, c)] case final i?) ...[const Gap(8), _field(i)],
            ],
          ),
        ),
      ],
      if (rows < sh.maxRows) ...[
        const Gap(10),
        OBtn('إضافة سطر', icon: 'plus', onTap: () => setState(() => rows++)),
      ],
      if (sh.sums.isNotEmpty) ...[
        const Gap(10),
        ListenableBuilder(
          listenable: Listenable.merge(amounts),
          builder: (_, _) {
            final cols = {for (final c in sh.cols) c.$1: c.$2.join(' ')};
            final parts = [for (final c in sh.sums) if (sh.sumOf(values, c) case final t when t.isNotEmpty) '${cols[c]}: $t'];
            return Text(parts.isEmpty ? 'الإجمالي يُحسب تلقائياً من السطور' : 'الإجمالي · ${parts.join(' · ')}', style: txt(FS.meta, p.ink, w: FontWeight.w600));
          },
        ),
      ],
    ];
  }

  String _show(String k) {
    final v = values[k];
    if (v is List) return v.join('، ');
    return '${v ?? ''}';
  }

  Future<void> _pickChoice(FInput i, {List<String>? opts}) async {
    final s = context.read<AppState>();
    final options = opts ?? (i.key == 'formType' ? s.appealFormTypes : i.options);
    final isType = i.key == 'formType';
    final r = await pickFromList(
      context,
      title: i.label,
      options: options,
      selected: _show(i.key),
      addLabel: isType ? 'إضافة جديد' : null,
      // 1.44: رقم النموذج المضاف يُعدَّل أو يُحذف خلال 24 ساعة من إضافته (المالك ومدير المكتب).
      trailing: isType
          ? (c, o) => s.canEditAppealType(o)
                ? CardOptionsBtn(
                    key: Key('appeal-opts-$o'),
                    title: o,
                    sub: kindLeftLine(s.appealTypeEditLeft(o)!),
                    actions: () => [
                      MenuAction('edit', 'تعديل الاسم', 'يسري على الطلبات المحفوظة به', () => popSelf(c, '__edit__$o')),
                      MenuAction('trash', 'حذف من القائمة', 'الطلبات المحفوظة به تبقى كما هي', () => popSelf(c, '__del__$o'), danger: true),
                    ],
                  )
                : null
          : null,
    );
    if (r == null || !mounted) return;
    if (r.startsWith('__edit__') || r.startsWith('__del__')) {
      await _editAppealType(r);
      return;
    }
    var v = r;
    if (r == '__add__') {
      final t = await askText(context, title: 'نموذج جديد', label: 'رقم النموذج واسمه', initial: '', note: kKindWindowNote);
      if (t == null || t.trim().isEmpty) return;
      v = t.trim();
      await s.addAppealFormType(v);
    }
    setState(() {
      final old = _show(i.key);
      values[i.key] = v;
      if (i.key == 'formType' && def.id == 'eta-1-appeal-petition') appealTaxFromForm(values, old, v);
      if (i.key == 'formType' && !titleTouched) title.text = _defaultTitle(def, values);
    });
  }

  /// 1.44: تعديل أو حذف رقم نموذج مضاف في قائمة صحيفة الطعن خلال مهلته.
  Future<void> _editAppealType(String r) async {
    final s = context.read<AppState>();
    final del = r.startsWith('__del__');
    final o = r.substring(del ? 7 : 8);
    final n = s.requestsOfAppealType(o);
    String? err;
    if (del) {
      final ok = await confirm(
        context,
        'حذف «$o» من القائمة؟',
        n > 0 ? 'يختفي من قائمة النماذج، والطلبات المحفوظة به ($n) تبقى كما هي.' : 'يختفي من قائمة النماذج، ولا توجد طلبات محفوظة به.',
        yes: 'حذف',
        danger: true,
        who: kWhoAll,
        undo: 'لا يمكن التراجع، ويمكن إضافته من جديد',
      );
      if (!ok || !mounted) return;
      err = await s.deleteAppealFormType(o);
      if (err == null && '${values['formType'] ?? ''}' == o) setState(() {});
    } else {
      final left = s.appealTypeEditLeft(o);
      final t = await askText(
        context,
        title: 'تعديل «$o»',
        label: 'رقم النموذج واسمه',
        initial: o,
        note: [
          if (n > 0) 'يتعدل أيضاً في ${n == 1 ? 'طلب محفوظ' : '$n طلبات محفوظة'} به. ملفات PDF وWord التي أُخرجت من قبل تبقى كما هي، وتتجدد عند تعديل الطلب وحفظه.',
          if (left != null) 'بعد ${kindEditLeftText(left).replaceFirst('خلال ', '')} يصبح الاسم نهائياً.',
        ].join(' '),
      );
      if (t == null || !mounted) return;
      err = await s.renameAppealFormType(o, t);
      if (err == null && '${values['formType'] ?? ''}' == o) {
        setState(() {
          values['formType'] = t.trim().replaceAll(RegExp(r'\s+'), ' ');
          if (!titleTouched) title.text = _defaultTitle(def, values);
        });
      }
    }
    if (err != null && mounted) toast(context, err);
  }

  Future<void> _pickMulti(FInput i) async {
    final cur = <String>{...(values[i.key] as List? ?? []).map((e) => '$e')};
    final p = AppPalette.of(context);
    final r = await showAppSheet<Set<String>>(
      context,
      title: i.label,
      sub: 'اختر واحداً أو أكثر',
      children: (c) => [
        StatefulBuilder(
          builder: (c, set) => Column(
            children: [
              for (final o in i.options)
                CheckboxListTile(
                  value: cur.contains(o),
                  onChanged: (v) => set(() => v == true ? cur.add(o) : cur.remove(o)),
                  title: Text(o, style: txt(FS.data, p.ink)),
                  activeColor: p.gold,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
              const Gap(8),
              PBtn('تم', icon: 'check', onTap: () => popSelf(c, cur)),
            ],
          ),
        ),
      ],
    );
    if (r != null) setState(() => values[i.key] = [for (final o in i.options) if (r.contains(o)) o]);
  }

  Future<void> _pickDate(FInput i) async {
    final d = await pickDate(context, help: i.label);
    if (d == null) return;
    setState(() => values[i.key] = '${d.day}/${d.month}/${d.year}');
  }

  /// اختيار لجنة الطعن أو المحكمة من سجلات الملف (طلب إنهاء المنازعة).
  Future<void> _fromRecords(String which) async {
    final s = context.read<AppState>();
    final recs = s.forms.where((x) => x.fileId == fileId).toList();
    final list = which == 'committee'
        ? recs.where((x) => x.isDecision).toList()
        : recs.where((x) => x.isRuling || x.hasSuit).toList();
    if (list.isEmpty) {
      toast(context, which == 'committee' ? 'لا توجد قرارات لجان مسجلة في الملف: اكتبها' : 'لا توجد دعاوى أو أحكام مسجلة في الملف: اكتبها');
      return;
    }
    String label(TaxForm x) => which == 'committee'
        ? [x.name, if (x.decisionNo.isNotEmpty) 'رقم ${x.decisionNo}', if (x.taxType.isNotEmpty) x.taxType].join(' · ')
        : [x.isRuling ? (x.court.isEmpty ? x.name : x.court) : x.suitCourt, if ((x.isRuling ? x.caseNo : x.suitNo).isNotEmpty) 'دعوى ${x.isRuling ? x.caseNo : x.suitNo}'].join(' · ');
    final r = await pickFromList(context, title: which == 'committee' ? 'لجنة الطعن من سجلات الملف' : 'المحكمة من سجلات الملف', options: list.map(label).toList());
    if (r == null) return;
    final x = list[list.map(label).toList().indexOf(r)];
    setState(() {
      if (which == 'committee') {
        ctrls['committee']?.text = x.name;
        ctrls['appealNo']?.text = x.decisionNo;
      } else {
        ctrls['court']?.text = x.isRuling ? x.court : x.suitCourt;
        ctrls['caseNo']?.text = x.isRuling ? '${x.caseNo}${x.judicialYear.isEmpty ? '' : ' لسنة ${x.judicialYear}'}' : '${x.suitNo}${x.suitYear.isEmpty ? '' : ' لسنة ${x.suitYear}'}';
      }
    });
  }

  Widget _field(FInput i) {
    final s = context.read<AppState>();
    final f = s.file(fileId);
    // 1.59: كل خانة مأمورية قائمة من دليل المأموريات، ومأمورية الملف أولها.
    if (i.src == FSrc.office || i.key == 'office_name') {
      return AppField(
        key: Key('office-${i.key}'),
        label: i.label,
        icon: 'pin',
        value: _show(i.key).isEmpty ? null : _show(i.key),
        dropdown: true,
        placeholder: 'اختر المأمورية',
        onTap: () async {
          final r = await pickTaxOffice(context, first: s.fileOffices(f), selected: _show(i.key));
          if (r == null || !mounted) return;
          setState(() {
            final v = officeForField(r, limits[i.key]);
            _last[i.key] = v;
            ctrls[i.key]?.text = v;
            values[i.key] = v;
            // منطقتها وعنوانها من الدليل لو القالب يطلبهما.
            s.officeDetails(def, r).forEach((k, d) {
              _last[k] = d;
              ctrls[k]?.text = d;
              values[k] = d;
            });
          });
        },
      );
    }
    switch (i.kind) {
      case FKind.choice:
        return AppField(
          label: i.label,
          value: _show(i.key).isEmpty ? null : _show(i.key),
          dropdown: true,
          placeholder: 'اختر',
          onTap: () => _pickChoice(i),
        );
      case FKind.multi:
        return AppField(
          label: i.label,
          value: _show(i.key).isEmpty ? null : _show(i.key),
          dropdown: true,
          placeholder: 'اختر واحداً أو أكثر',
          onTap: () => _pickMulti(i),
        );
      case FKind.date:
        return AppField(
          label: i.label,
          value: _show(i.key).isEmpty ? null : _show(i.key),
          dropdown: true,
          placeholder: 'اختر التاريخ',
          onTap: () => _pickDate(i),
        );
      default:
        final c = ctrls[i.key]!;
        final rule = inputRule(i);
        final lim = limits[i.key];
        final allowed = '0-9٠-٩${rule.decimal ? '.٫' : ''}${RegExp.escape(rule.extra)}';
        final field = AppField(
          label: i.label,
          controller: c,
          multiline: i.kind == FKind.long,
          minLines: i.kind == FKind.long ? 4 : 3,
          keyboard: rule.digits
              ? (rule.decimal || rule.extra.isNotEmpty
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.number)
              : null,
          formatters: [
            if (rule.digits) FilteringTextInputFormatter.allow(RegExp('[$allowed]')),
            if (lim != null && lim < 4000) _Limit(lim),
          ],
          ltr: rule.digits,
          mic: !rule.digits && (i.kind == FKind.text || i.kind == FKind.long),
          hint: i.kind == FKind.dayMonth ? 'يوم/شهر بلا سنة، مثل 1/7' : (i.kind == FKind.year ? 'سنة من 4 أرقام، مثل 2020' : (i.hint.isEmpty ? null : i.hint)),
          footer: def.amountWords.any((w) => w.amountKey == i.key) ? _withWords(i, c) : _counter(i, c),
        );
        final extra = (def.id == kDisputeId && (i.key == 'committee' || i.key == 'court') && fileId != null)
            ? Align(
                alignment: AlignmentDirectional.centerStart,
                child: LinkText('من سجلات الملف', icon: 'list', onTap: () => _fromRecords(i.key)),
              )
            : null;
        // شجرة ثابتة: الخانة أول عنصر دائماً حتى لا تفقد المؤشر أثناء الكتابة
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            field,
            if (i.src == FSrc.taxpayer) _taxpayerSuggestions(c),
            if (i.key == 'regNo') _taxpayerSuggestions(c, byReg: true),
            if (extra != null) Padding(padding: const EdgeInsets.only(top: 4), child: extra),
          ],
        );
    }
  }

  Map<String, dynamic> _cleanValues() {
    final hidden = {for (final i in def.inputs) if (!fwhen(i.when, values)) i.key};
    return {
      for (final e in values.entries)
        if (!hidden.contains(e.key) && (e.value is List ? (e.value as List).isNotEmpty : '${e.value ?? ''}'.trim().isNotEmpty))
          e.key: e.value is List ? e.value : '${e.value}'.trim(),
    };
  }

  Future<void> _preview() async {
    if (isDesktop) {
      setState(() => _live = !_live);
      return;
    }
    await showFormPreview(context, def, _cleanValues(), title.text);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    final v = _cleanValues();
    final name = title.text.trim().isEmpty ? _defaultTitle(def, v) : title.text.trim();
    var f = s.file(fileId);
    if (f == null) {
      final reg = '${v['regNo'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '');
      final tp = '${v['taxpayer'] ?? ''}'.trim();
      if (reg.isEmpty && tp.isEmpty) {
        setState(() => err = 'اكتب اسم الممول أو رقم التسجيل ليُفتح الملف الجديد بهما');
        return;
      }
      // رقم التسجيل موجود في ملف مسجل: يُحفظ الطلب فيه بدل فتح ملف جديد.
      if (reg.isNotEmpty) f = s.visibleFiles.where((x) => x.regNo == reg).firstOrNull;
    }
    // المنع عند الحفظ أيضاً: ملف مطابق برقم التسجيل، أو طلب بلا ملف مسجل.
    if (_gated) {
      final block = law6WithdrawalBlock(f, s.requests);
      if (block != null) {
        await _law6Gate(f);
        return;
      }
    }
    if (_saving) return;
    _saving = true;
    try {
      // 1.26: الطلب يُسجَّل فوراً وتُغلق الشاشة، والملفات تُجهَّز وتُرفع في الخلفية.
      final r = await s.saveRequest(
        def: def,
        values: v,
        title: name,
        f: f,
        editing: s.request(widget.requestId),
        recordId: recordId,
        submittedAt: submitted,
        status: status,
        notes: notes.text.trim(),
      );
      if (r == null) return;
      final logo = s.officeLogoOnForms;
      unawaited(s.attachRequestFiles(r, () => requestFiles(def, v, name, logo: logo)));
      if (mounted) {
        popSelf(context);
        if (widget.requestId == null) push(context, RequestDetailScreen(requestId: r.id));
      }
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = _form(context);
    if (!isDesktop) return form;
    final s = context.read<AppState>();
    final byStep = context.select<AppState, double>((s) => s.paneFraction);
    return LayoutBuilder(
      builder: (context, c) => ValueListenableBuilder<double?>(
        valueListenable: s.paneRatio,
        builder: (context, ratio, _) {
          final paneWidth = paneWidthFor(c.maxWidth, ratio ?? byStep);
          return Row(
            textDirection: TextDirection.rtl,
            children: [
              Expanded(child: form),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: _live ? 1 : 0),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeInOutCubic,
                builder: (context, v, _) => v == 0
                    ? const SizedBox()
                    : SizedBox(
                        width: paneWidth * v,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerRight,
                            minWidth: paneWidth,
                            maxWidth: paneWidth,
                            child: Row(
                              textDirection: TextDirection.rtl,
                              children: [
                                PaneSplitter(
                                  // من القيمة الحالية لا من آخر رسم، حتى لا تضيع حركة بين إطارين.
                        onDrag: (dx) => s.paneRatio.value = paneWidthFor(c.maxWidth, (paneWidthFor(c.maxWidth, s.paneRatio.value ?? byStep) + dx) / c.maxWidth) / c.maxWidth,
                                  onEnd: s.savePaneRatio,
                                  onReset: () => s.setPaneRatio(null),
                                ),
                                Expanded(
                                  child: ValueListenableBuilder(
                                    valueListenable: _typed,
                                    builder: (_, _, _) => _LiveFormPreview(def: def, values: _cleanValues(), onClose: () => setState(() => _live = false)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// الكمبيوتر: المعاينة الحية مخفية حتى يضغط «معاينة».
  bool _live = false;

  Widget _form(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(fileId);
    final recs = s.forms.where((x) => x.fileId == fileId).toList();
    final rec = recs.where((x) => x.id == recordId).firstOrNull;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: widget.requestId == null ? def.title : 'تعديل الطلب',
            sub: f == null ? 'ملف جديد يُفتح تلقائياً عند الحفظ' : 'ملف ${f.codeLabel} · ${f.title}',
            badge: Law6Badge(f?.id, padding: const EdgeInsets.only(top: 6)),
            right: [HBtn(icon: 'eye', label: 'معاينة', onTap: _preview)],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const NoteBox(icon: 'info', text: kTemplatesGuide),
                if (f == null) ...[
                  const Gap(8),
                  NoteBox(
                    icon: 'folder',
                    text: 'رقم التسجيل غير موجود في الملفات: عند الحفظ يُفتح ملف ضريبي جديد باسم الممول ورقم تسجيله من بيانات الطلب، بلا عميل، ويُحفظ فيه الطلب.',
                    bg: p.golds,
                    fg: p.goldt,
                  ),
                ],
                const Gap(12),
                AppField(
                  label: 'اسم الطلب',
                  controller: title,
                  hint: 'اسم ملفي PDF وWord في مستندات الملف',
                  error: err,
                  onChanged: (_) => titleTouched = true,
                ),
                for (final (g, items) in _groups) ...[
                  const Gap(16),
                  SectionTitle(g, size: FS.sub),
                  for (final i in items) ...[const Gap(8), _field(i)],
                ],
                if (sheet != null) ..._sheetRows(),
                const Gap(16),
                const SectionTitle('المتابعة', size: FS.sub),
                const Gap(8),
                if (f != null && recs.isNotEmpty) ...[
                  AppField(
                    label: 'السجل المرتبط (اختياري)',
                    value: rec == null ? null : '${rec.name}${rec.decisionNo.isEmpty ? '' : ' ${rec.decisionNo}'}',
                    dropdown: true,
                    placeholder: 'نموذج أو قرار أو حكم في الملف',
                    hint: 'يظهر الطلب أيضاً مع هذا السجل',
                    onTap: () async {
                      final opts = ['بلا ربط', ...recs.map((x) => '${x.name}${x.decisionNo.isEmpty ? '' : ' ${x.decisionNo}'} · ${x.periodTo.isEmpty ? dmy(x.createdAt) : x.periodTo}')];
                      final r = await pickFromList(context, title: 'السجل المرتبط', options: opts);
                      if (r == null) return;
                      setState(() => recordId = r == 'بلا ربط' ? '' : recs[opts.indexOf(r) - 1].id);
                    },
                  ),
                  const Gap(8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: AppField(
                        label: 'تاريخ التقديم',
                        value: dmy(submitted),
                        dropdown: true,
                        onTap: () async {
                          final d = await pickDate(context, initial: submitted);
                          if (d != null) setState(() => submitted = d);
                        },
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: AppField(
                        label: 'الحالة',
                        value: ReqStatus.label(status),
                        dropdown: true,
                        onTap: () async {
                          final r = await pickFromList(context, title: 'حالة الطلب', options: ReqStatus.all.map(ReqStatus.label).toList(), selected: ReqStatus.label(status));
                          if (r != null) setState(() => status = ReqStatus.all.firstWhere((x) => ReqStatus.label(x) == r));
                        },
                      ),
                    ),
                  ],
                ),
                const Gap(8),
                AppField(label: 'ملاحظات', controller: notes, multiline: true, minLines: 2),
                const Gap(14),
                Text('ملفا PDF وWord', style: txt(FS.meta, AppPalette.of(context).mut)),
                const Gap(6),
                const OfficeLogoSeg(),
                const Gap(20),
              ],
            ),
          ),
          BottomActions(
            children: [
              OBtn('معاينة', icon: 'eye', onTap: _preview),
              const Gap(10),
              PBtn('حفظ في الملف', icon: 'check', flex: 2, onTap: _save),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================= الطلبات المقدمة =======================

Color _statusColor(AppPalette p, String st) => switch (st) {
  ReqStatus.accepted => p.grn,
  ReqStatus.rejected => p.red,
  ReqStatus.reviewing => p.org,
  _ => p.goldt,
};

/// قسم «الطلبات المقدمة» داخل الملف.
class FileRequestsSection extends StatelessWidget {
  const FileRequestsSection({super.key, required this.file});
  final OfficeFile file;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.can('requests.view') || !file.isTax) return const SizedBox.shrink();
    final list = s.requestsOf(file.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(14),
        SectionTitle(
          'الطلبات المقدمة',
          size: FS.sub,
          trailing: s.can('requests.add') && !file.archived
              ? LinkText('طلب جديد', icon: 'plus', onTap: () => chooseTemplateFor(context, file.id))
              : null,
        ),
        const Gap(6),
        if (list.isEmpty) const EmptyState(text: 'لا توجد طلبات مقدمة في هذا الملف', icon: 'reqform'),
        for (final r in list.take(5)) ...[RequestTile(request: r), const Gap(8)],
        if (list.isNotEmpty)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: OBtn(
                  list.length > 5 ? 'عرض كل الطلبات (${list.length})' : 'عرض الطلبات حسب النوع',
                  icon: 'list',
                  onTap: () => push(context, SubmittedRequestsScreen(fileId: file.id)),
                ),
              ),
              if (s.can('export.lists')) ...[
                const Gap(8),
                Expanded(
                  flex: 2,
                  child: OBtn(
                    'تصدير',
                    key: const Key('export-file-requests'),
                    icon: 'export',
                    onTap: () => showExportSheet(
                      context,
                      requestsReport(s, list, 'ملف ${file.codeLabel} · ${file.title}', type: (r) => requestTypeName(s, r), period: requestPeriod),
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// اسم قصير لنوع الطلب في تبويبات «الطلبات المقدمة».
String requestTypeName(AppState s, OfficeRequest r) {
  const short = {
    kDisputeId: 'إنهاء منازعة',
    'eta-1-accounts': 'الموقف الضريبي',
    'eta-6-appeal-settlement': 'تسوية الخلاف',
    'eta-1-4-field-visit': 'الزيارة الميدانية',
    'eta-4-registration-replacement': 'بدل فاقد / تالف',
    'eta-5-registration-renew': 'تجديد البطاقة',
    'eta-6-registration-data-change': 'تعديل بيانات',
    'eta-2-registration-legal-entities': 'تسجيل اعتباري',
    'eta-1-registration-natural-persons': 'تسجيل طبيعي',
    'eta-1-appeal-petition': 'صحيفة طعن',
    'eta-25-cessation': 'التوقف عن النشاط',
    // 1.31: نماذج الموسوعة
    'eta-refund-1-declaration': 'إقرار المسئولية',
    'eta-refund-2-accountant': 'شهادة المحاسب',
    'eta-refund-3-purchases': 'فواتير الشراء',
    'eta-refund-4-customs': 'أذون الإفراج',
    'eta-refund-5-income': 'شهادات ضريبة الدخل',
    'eta-advance-1-request': 'تطبيق الدفعات المقدمة',
    'eta-advance-4-withdrawal': 'العدول عن الدفعات',
    'eta-ereceipt-2-voluntary': 'الانضمام للإيصال',
    'eta-ereceipt-1-authorization': 'تفويض التسجيل',
    'eta-10-1-simplified-request': 'استفادة قانون 6',
    'eta-11-1-simplified-withdrawal': 'العودة لقانون 91',
    'law6-no-invoice-declaration': 'إقرار عدم تعاملات',
  };
  return short[r.templateId] ?? s.templateDef(r.templateId)?.title ?? 'أخرى';
}

/// سطر يميّز الطلب دون فتحه: اسم الممول · الفترة أو السنوات · تاريخ التقديم.
String requestSummary(AppState s, OfficeRequest r) {
  String v(String k) => '${r.values[k] ?? ''}'.trim();
  final tp = v('taxpayer').isNotEmpty ? v('taxpayer') : (s.file(r.fileId)?.title ?? '');
  final period = requestPeriod(r);
  return [if (tp.isNotEmpty) tp, if (period.isNotEmpty) period, 'قُدِّم ${dmy(r.submittedAt)}'].join(' · ');
}

/// كل الطلبات المقدمة إلكترونياً في شاشة واحدة: «الكل» ثم كل نوع، والتنقل بينها بالسحب يميناً ويساراً.
/// من «قوالب الطلبات» لكل الملفات، ومن داخل الملف لطلباته.
class SubmittedRequestsScreen extends StatefulWidget {
  const SubmittedRequestsScreen({super.key, this.fileId});
  final String? fileId;
  @override
  State<SubmittedRequestsScreen> createState() => _SubmittedRequestsScreenState();
}

class _SubmittedRequestsScreenState extends State<SubmittedRequestsScreen> {
  String tab = 'الكل';

  void _export(BuildContext context, AppState s, List<OfficeRequest> all, OfficeFile? f) {
    final list = tab == 'الكل' ? all : all.where((r) => requestTypeName(s, r) == tab).toList();
    showExportSheet(
      context,
      requestsReport(
        s,
        list,
        [if (f != null) 'ملف ${f.codeLabel} · ${f.title}', if (tab != 'الكل') tab].join(' · '),
        type: (r) => requestTypeName(s, r),
        period: requestPeriod,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('requests.view')) return const NoAccessScreen(title: 'الطلبات المقدمة');
    final f = widget.fileId == null ? null : s.file(widget.fileId);
    final all = f == null ? s.visibleRequests : s.requestsOf(f.id);
    final types = <String>[];
    for (final r in all) {
      final t = requestTypeName(s, r);
      if (!types.contains(t)) types.add(t);
    }
    final tabs = ['الكل', ...types];
    if (!tabs.contains(tab)) tab = 'الكل';
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الطلبات المقدمة',
            sub: f == null ? 'كل الملفات · ${all.length} طلب' : 'ملف ${f.codeLabel} · ${f.title}',
            right: [
              // 1.59: PDF أو Excel بالنوع المعروض.
              if (all.isNotEmpty && s.can('export.lists'))
                if (isDesktop)
                  BackWord(key: const Key('export-requests'), label: 'تصدير القائمة', icon: 'export', onTap: () => _export(context, s, all, f))
                else
                  HBtn(key: const Key('export-requests'), icon: 'export', label: 'تصدير الطلبات المقدمة', onTap: () => _export(context, s, all, f)),
            ],
          ),
          if (tabs.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: FilterChips(options: tabs, selected: tab, onHeader: false, onChanged: (v) => setState(() => tab = v)),
            ),
          Expanded(
            child: SwipeSections(
              tabs: tabs,
              selected: tab,
              onChanged: (v) => setState(() => tab = v),
              builder: (context, t) {
                final list = t == 'الكل' ? all : all.where((r) => requestTypeName(s, r) == t).toList();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  children: [
                    if (list.isEmpty) const EmptyState(text: 'لا توجد طلبات مقدمة بعد', icon: 'reqform'),
                    for (final r in list) ...[RequestTile(request: r, showFile: f == null), const Gap(8)],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// الطلبات المرتبطة بسجل (نموذج أو قرار أو حكم)، تظهر في صفحته.
class RecordRequestsSection extends StatelessWidget {
  const RecordRequestsSection({super.key, required this.recordId, required this.fileId});
  final String recordId;
  final String fileId;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.can('requests.view')) return const SizedBox.shrink();
    final list = s.requestsOfRecord(recordId);
    if (list.isEmpty && !s.can('requests.add')) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(14),
        SectionTitle(
          'الطلبات المقدمة',
          size: FS.sub,
          trailing: s.can('requests.add')
              ? LinkText('طلب جديد', icon: 'plus', onTap: () => chooseTemplateFor(context, fileId, recordId: recordId))
              : null,
        ),
        const Gap(6),
        for (final r in list) ...[RequestTile(request: r), const Gap(8)],
      ],
    );
  }
}

Future<void> chooseTemplateFor(BuildContext context, String fileId, {String recordId = ''}) async {
  final s = context.read<AppState>();
  final all = s.requestTemplates;
  final r = await pickFromList(context, title: 'أي طلب؟', options: all.map((d) => d.title).toList());
  if (r == null || !context.mounted) return;
  final d = all.firstWhere((x) => x.title == r);
  await pushFull(context, RequestFillScreen(templateId: d.id, fileId: fileId, recordId: recordId));
}

class RequestTile extends StatelessWidget {
  const RequestTile({super.key, required this.request, this.showFile = false});
  final OfficeRequest request;
  final bool showFile;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final r = request;
    final f = s.file(r.fileId);
    final c = _statusColor(p, r.status);
    return PreviewMark(id: 'req-${r.id}', child: AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => openPreview(context, RequestDetailScreen(requestId: r.id), id: 'req-${r.id}'),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: AppIcon('reqform', color: p.gold, size: 20),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HiText(r.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                if (showFile && f != null) HiText('ملف ${f.codeLabel}', style: txt(FS.cap, p.ink)),
                HiText(requestSummary(s, r), maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(FS.cap, p.mut)),
              ],
            ),
          ),
          Pill(ReqStatus.label(r.status), fg: c, bg: c.withValues(alpha: 0.12)),
        ],
      ),
    ));
  }
}

/// ملف Word مؤقت يُخرج من بيانات الطلب (طلب بلا مرفقات، مثل طلبات التجربة).
Future<String> _tempDocx(FormDef def, OfficeRequest r, {bool logo = false}) async {
  final bytes = await requestDocx(def, r.values, logo: logo);
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${r.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.docx');
  await f.writeAsBytes(bytes);
  return f.path;
}

/// 1.31: جدول رد الضريبة ملف Excel يُخرج الآن من بيانات الطلب (أو فارغاً من القالب)، ثم يُفتح أو يُشارك.
Future<void> openRefundExcel(BuildContext context, FormDef def, FValues values, String title, {bool share = false}) async {
  final sh = refundSheetOf(def.id);
  if (sh == null) return;
  final path = await _busy(context, 'جارٍ تجهيز Excel…', () async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.xlsx');
    await f.writeAsBytes(refundSheetXlsx(sh, values));
    return f.path;
  });
  if (path == null || !context.mounted) return;
  context.read<AppState>().log('استخراج Excel: $title');
  if (!share) {
    if (await openPath(path)) return;
    if (context.mounted) toast(context, 'لا يوجد تطبيق يفتح ملفات Excel على الهاتف: شاركه أو ثبّت Microsoft Excel');
  }
  await SharePlus.instance.share(ShareParams(files: [XFile(path)], title: title));
}

class RequestDetailScreen extends StatelessWidget {
  const RequestDetailScreen({super.key, required this.requestId});
  final String requestId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final r = s.request(requestId);
    if (r == null || !s.can('requests.view')) {
      return const Scaffold(body: EmptyState(text: 'هذا الطلب لم يعد موجوداً'));
    }
    final f = s.file(r.fileId);
    final pdf = s.attachments.where((a) => a.id == r.pdfId).firstOrNull;
    final word = s.attachments.where((a) => a.id == r.wordId).firstOrNull;
    final rec = s.forms.where((x) => x.id == r.recordId).firstOrNull;
    final def = s.templateDef(r.templateId);
    final canEdit = s.can('requests.edit');
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: r.title,
            sub: f == null ? null : 'ملف ${f.codeLabel} · ${f.title}',
            right: [
              OptionsBtn(
                title: 'خيارات الطلب',
                sub: r.title,
                actions: () => [
                  if (canEdit && def != null)
                    MenuAction('edit', 'تعديل الطلب', 'يُعاد إخراج PDF وWord بالبيانات الجديدة', () => pushFull(context, RequestFillScreen(templateId: r.templateId, requestId: r.id))),
                  if (s.can('requests.delete'))
                    MenuAction('trash', 'حذف الطلب', 'من «الطلبات المقدمة»، وملفا PDF وWord يبقيان في مستندات الملف', () async {
                      if (await confirm(context, 'حذف الطلب؟', 'يُحذف «${r.title}» من الطلبات المقدمة. ملفا PDF وWord يبقيان في مستندات الملف.', yes: 'حذف', danger: true, who: kWhoAll, undo: kUndoNever)) {
                        await s.deleteRequest(r);
                        if (context.mounted) popSelf(context);
                      }
                    }, danger: true),
                ],
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Kv('تاريخ التقديم', dmy(r.submittedAt))),
                          Expanded(child: Kv('الحالة', ReqStatus.label(r.status), vColor: _statusColor(p, r.status))),
                        ],
                      ),
                      if (rec != null) ...[const Gap(8), Kv('السجل المرتبط', '${rec.name}${rec.decisionNo.isEmpty ? '' : ' ${rec.decisionNo}'}')],
                      if (r.notes.isNotEmpty) ...[const Gap(8), Kv('ملاحظات', r.notes)],
                    ],
                  ),
                ),
                if (canEdit) ...[
                  const Gap(14),
                  const SectionTitle('المتابعة', size: FS.sub),
                  const Gap(6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final st in ReqStatus.all)
                        ChoiceChip(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          label: Text(ReqStatus.label(st), style: txt(FS.meta, st == r.status ? Colors.white : p.ink, w: FontWeight.w600)),
                          selected: st == r.status,
                          selectedColor: _statusColor(p, st),
                          backgroundColor: p.chip,
                          side: BorderSide.none,
                          showCheckmark: false,
                          onSelected: (_) async {
                            final warn = await s.setRequestStatus(r, status: st);
                            if (warn == null || !context.mounted) return;
                            await showDialog<void>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: Text('تنبيه', style: head(FS.h2, p.ink)),
                                content: Text(warn, style: txt(FS.body, p.mut, height: 1.6)),
                                actions: [EnterTarget(label: 'موافق', onEnter: () => popSelf(c), child: TextButton(onPressed: () => popSelf(c), child: Text('حسناً', style: txt(FS.body, p.goldt, w: FontWeight.w700))))],
                              ),
                            );
                          },
                        ),
                      ActionChip(
                        mouseCursor: WidgetStateMouseCursor.clickable,
                        avatar: AppIcon('cal', color: p.ink, size: 15),
                        label: Text('تاريخ التقديم', style: txt(FS.meta, p.ink)),
                        backgroundColor: p.chip,
                        side: BorderSide.none,
                        onPressed: () async {
                          final d = await pickDate(context, initial: r.submittedAt);
                          if (d != null) await s.setRequestStatus(r, submittedAt: d);
                        },
                      ),
                    ],
                  ),
                ],
                const Gap(14),
                const SectionTitle('الطلب', size: FS.sub),
                const Gap(6),
                if (pdf != null)
                  OptRow(icon: 'doc', title: 'PDF للطباعة', sub: pdf.shareName, onTap: () => openAttachment(context, pdf)),
                if (word != null)
                  OptRow(icon: 'edit', title: 'Word للتعديل', sub: word.shareName, onTap: () => openAttachment(context, word)),
                if (s.requestFilesPending.contains(r.id))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('جارٍ تجهيز ملفي PDF وWord ورفعهما في الخلفية…', style: txt(FS.meta, p.mut)),
                  ),
                if (def != null && refundSheetOf(def.id) != null) ...[
                  OptRow(
                    icon: 'table',
                    title: 'Excel للجدول',
                    sub: 'نفس عنوان الجدول وأعمدته، يُخرج الآن من بيانات الطلب ويقبل إضافة سطور وأعمدة',
                    onTap: () => openRefundExcel(context, def, r.values, r.title),
                  ),
                  OBtn('مشاركة Excel', icon: 'export', onTap: () => openRefundExcel(context, def, r.values, r.title, share: true)),
                  const Gap(6),
                ],
                if (pdf != null || word != null) ...[
                  const Gap(6),
                  Row(
                    children: [
                      if (pdf != null) Expanded(child: OBtn('مشاركة PDF', icon: 'export', onTap: () => shareAttachment(context, pdf))),
                      if (pdf != null && word != null) const Gap(8),
                      if (word != null) Expanded(child: OBtn('مشاركة Word', icon: 'export', onTap: () => shareAttachment(context, word))),
                    ],
                  ),
                ],
                if (def != null) ...[
                  if (pdf != null || word != null) ...[
                    const Gap(10),
                    Text('إخراج من بيانات الطلب', style: txt(FS.meta, p.mut)),
                    const Gap(6),
                  ],
                  const OfficeLogoSeg(),
                  const Gap(6),
                  OptRow(
                    icon: 'doc',
                    title: 'PDF للطباعة',
                    sub: 'يُخرج الآن من بيانات الطلب',
                    onTap: () => showFormPreview(context, def, r.values, r.title),
                  ),
                  OptRow(
                    icon: 'edit',
                    title: 'Word للتعديل',
                    sub: 'يُخرج الآن من بيانات الطلب ويُفتح بتطبيق Word',
                    onTap: () async {
                      final path = await _busy(context, 'جارٍ التجهيز…', () => _tempDocx(def, r, logo: s.officeLogoOnForms));
                      if (path == null) return;
                      final ok = await openPath(path);
                      if (!ok && context.mounted) {
                        toast(context, 'لا يوجد تطبيق يفتح ملفات Word على الهاتف: شاركه أو ثبّت Microsoft Word');
                      }
                    },
                  ),
                  const Gap(6),
                  OBtn(
                    'مشاركة Word',
                    icon: 'export',
                    onTap: () async {
                      final path = await _busy(context, 'جارٍ التجهيز…', () => _tempDocx(def, r, logo: s.officeLogoOnForms));
                      if (path == null) return;
                      await SharePlus.instance.share(ShareParams(files: [XFile(path)], title: r.title));
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= إضافة نموذج (قالب المكتب) =======================

class CustomTemplateScreen extends StatefulWidget implements EntryScreen {
  const CustomTemplateScreen({super.key, this.id});
  final String? id;
  @override
  State<CustomTemplateScreen> createState() => _CustomTemplateScreenState();
}

class _CustomTemplateScreenState extends State<CustomTemplateScreen> {
  late final TextEditingController title, formNo, addressee, body, closing;
  final fields = <TextEditingController>[];
  String? err;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final ex = s.customTemplates.where((x) => x.id == widget.id).firstOrNull;
    title = TextEditingController(text: ex?.title ?? '');
    formNo = TextEditingController(text: ex?.formNo ?? '');
    addressee = TextEditingController(text: ex?.addressee ?? 'السيد الأستاذ / رئيس مأمورية ضرائب');
    body = TextEditingController(text: ex?.body ?? '');
    closing = TextEditingController(text: ex?.closing ?? 'وتفضلوا بقبول فائق الاحترام ،،،');
    for (final f in ex?.fields ?? const ['اسم الممول', 'رقم التسجيل الضريبي']) {
      fields.add(TextEditingController(text: f));
    }
  }

  CustomFormSpec _spec() => CustomFormSpec(
    id: widget.id ?? '${ReqTplIds.customPrefix}${newId()}',
    title: title.text.trim(),
    formNo: formNo.text.trim(),
    addressee: addressee.text.trim(),
    body: body.text.trim(),
    fields: [for (final c in fields) if (c.text.trim().isNotEmpty) c.text.trim()],
    closing: closing.text.trim(),
  );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('requests.templates')) return const NoAccessScreen(title: 'إضافة نموذج');
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: widget.id == null ? 'إضافة نموذج' : 'تعديل القالب', sub: 'بترويسة المصلحة وشعارها، مثل باقي القوالب'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppField(label: 'عنوان الطلب', controller: title, required: true, error: err, placeholder: 'مثلاً: طلب صورة من ملف'),
                const Gap(8),
                AppField(label: 'رقم النموذج (اختياري)', controller: formNo, placeholder: 'يُطبع تحت الشعار'),
                const Gap(8),
                AppField(label: 'المرسل إليه', controller: addressee),
                const Gap(8),
                AppField(label: 'نص الطلب', controller: body, multiline: true, minLines: 4, hint: 'نص ثابت يُطبع قبل الخانات'),
                const Gap(16),
                SectionTitle(
                  'الخانات',
                  size: FS.sub,
                  trailing: LinkText('خانة', icon: 'plus', onTap: () => setState(() => fields.add(TextEditingController()))),
                ),
                const Gap(4),
                Text('كل خانة تُطبع بعنوانها، ويُكتب أمامها ما يملؤه العضو.', style: txt(FS.cap, p.mut)),
                for (final (i, c) in fields.indexed) ...[
                  const Gap(8),
                  Row(
                    children: [
                      Expanded(child: AppField(label: 'الخانة ${i + 1}', controller: c, compact: true)),
                      IBtn(icon: 'trash', size: 38, label: 'حذف الخانة', onTap: () => setState(() => fields.removeAt(i))),
                    ],
                  ),
                ],
                const Gap(16),
                AppField(label: 'الختام', controller: closing),
                const Gap(8),
                Text('مقدّم الطلب (الاسم والصفة والرقم القومي والتوقيع وتاريخ التحرير) يُضاف تلقائياً في آخر الطلب.', style: txt(FS.cap, p.mut)),
                const Gap(20),
              ],
            ),
          ),
          BottomActions(
            children: [
              OBtn('معاينة', icon: 'eye', onTap: () => showBlankTemplate(context, customForm(_spec()))),
              const Gap(10),
              PBtn(
                'حفظ القالب',
                icon: 'check',
                flex: 2,
                onTap: () async {
                  if (title.text.trim().isEmpty) {
                    setState(() => err = 'عنوان الطلب إلزامي');
                    return;
                  }
                  await s.saveCustomTemplate(_spec());
                  if (context.mounted) popSelf(context);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// على الكمبيوتر: PDF وWord من المعاينة، بشعار المكتب وبدونه، وExcel لبيانات رد الضريبة.
class DownloadForms extends StatelessWidget {
  const DownloadForms({super.key, required this.def, required this.values, required this.name, this.merged = false});
  final FormDef def;
  final FValues values;
  final String name;
  /// صف واحد، والتحميل يتبع اختيار الشعار الظاهر أعلى المعاينة.
  final bool merged;

  Future<void> _save(BuildContext context, {required bool word, required bool logo}) async {
    final bytes = await _busy(context, 'جارٍ التجهيز…', () async => word
        ? await requestDocx(def, values, logo: logo)
        : await formPdf(def, values, await loadFormStyle(logo: logo), title: name));
    if (bytes == null) return;
    final ok = await saveAs('$name${logo ? '' : ' بدون شعار'}.${word ? 'docx' : 'pdf'}', bytes);
    if (ok && context.mounted) {
      context.read<AppState>().log('تحميل ${word ? 'Word' : 'PDF'}: $name');
      doneToast('تم حفظ الملف', context: context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final sheet = refundSheetOf(def.id);
    Widget row(bool word) => Row(
      children: [
        Expanded(child: PBtn('${word ? 'Word' : 'PDF'} بشعار المكتب', icon: 'download', onTap: () => _save(context, word: word, logo: true))),
        const Gap(8),
        Expanded(child: OBtn('${word ? 'Word' : 'PDF'} بدون شعار', icon: 'download', onTap: () => _save(context, word: word, logo: false))),
      ],
    );
    if (merged) {
      final logo = context.watch<AppState>().officeLogoOnForms;
      final buttons = <Widget>[
        if (values.isEmpty && s.can('requests.add')) PBtn('ملء الطلب', icon: 'edit', height: 40, onTap: () => startRequest(context, def)),
        OBtn('تحميل PDF', icon: 'download', height: 40, onTap: () => _save(context, word: false, logo: logo)),
        OBtn('تحميل Word', icon: 'download', height: 40, onTap: () => _save(context, word: true, logo: logo)),
        if (sheet != null)
          OBtn('تحميل Excel', icon: 'table', height: 40, onTap: () async {
            if (await saveAs('$name.xlsx', refundSheetXlsx(sheet, values))) doneToast('تم حفظ الملف');
          }),
      ];
      return Container(
        color: p.bg,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Row(
          children: [
            for (final (i, b) in buttons.indexed) ...[
              if (i > 0) const Gap(8),
              Expanded(child: b),
            ],
          ],
        ),
      );
    }
    return Container(
      color: p.bg,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(false),
          const Gap(8),
          row(true),
          if (sheet != null) ...[
            const Gap(8),
            OBtn('تحميل Excel', icon: 'table', onTap: () async {
              if (await saveAs('$name.xlsx', refundSheetXlsx(sheet, values))) doneToast('تم حفظ الملف');
            }),
          ],
          if (values.isEmpty && s.can('requests.add')) ...[
            const Gap(8),
            PBtn('ملء الطلب', icon: 'edit', onTap: () => startRequest(context, def)),
          ],
        ],
      ),
    );
  }
}

/// معاينة حية على اليسار أثناء ملء الطلب: يُعاد الرسم بعد توقف الكتابة.
class _LiveFormPreview extends StatefulWidget {
  const _LiveFormPreview({required this.def, required this.values, required this.onClose});
  final VoidCallback onClose;
  final FormDef def;
  final FValues values;
  @override
  State<_LiveFormPreview> createState() => _LiveFormPreviewState();
}

class _LiveFormPreviewState extends State<_LiveFormPreview> {
  FormPages? _pages;
  Timer? _wait;
  String _drawn = '';
  bool _busyDrawing = false;
  bool _failed = false;

  String _signature(bool logo) => '$logo|${widget.values.entries.map((e) => '${e.key}=${e.value}').join('|')}';

  void _schedule(bool logo) {
    if (_signature(logo) == _drawn) return;
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 600), () => _draw(logo));
  }

  Future<void> _draw(bool logo) async {
    if (!mounted) return;
    if (_busyDrawing) return _schedule(logo);
    _busyDrawing = true;
    final sig = _signature(logo);
    try {
      final pages = await renderFormChecked(widget.def, Map.of(widget.values), await loadFormStyle(logo: logo));
      if (!mounted) {
        pages.dispose();
        return;
      }
      final old = _pages;
      setState(() {
        _pages = pages;
        _failed = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _drawn = sig;
      _busyDrawing = false;
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final logo = context.select<AppState, bool>((s) => s.officeLogoOnForms);
    _schedule(logo);
    final pages = _pages;
    return Scaffold(
      backgroundColor: p.bg,
      bottomNavigationBar: DownloadForms(def: widget.def, values: widget.values, name: _defaultTitle(widget.def, widget.values), merged: true),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                const Expanded(child: OfficeLogoSeg()),
                const Gap(8),
                BackWord(label: 'إغلاق المعاينة', icon: 'x', onTap: widget.onClose),
              ],
            ),
          ),
          Expanded(
            child: _failed
                ? Center(child: Text('تعذّر رسم المعاينة', style: txt(FS.meta, p.red)))
                : pages == null
                ? Center(child: CircularProgressIndicator(color: p.gold))
                : isDesktop
                ? WheelZoomList(
                    padding: const EdgeInsets.all(12),
                    itemCount: pages.images.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AspectRatio(
                        aspectRatio: pages.images[i].width / pages.images[i].height,
                        child: RawImage(image: pages.images[i], fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                      ),
                    ),
                  )
                : InteractiveViewer(
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        for (final i in pages.images)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AspectRatio(
                              aspectRatio: i.width / i.height,
                              child: RawImage(image: i, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
