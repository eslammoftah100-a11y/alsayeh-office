import '../core/platform.dart';
import '../widgets/law6_badge.dart';
import '../widgets/desktop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../services/export_service.dart';
import '../logic/search.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'file_screen.dart';
import 'new_file_screen.dart';

/// قائمة الملفات (تبويب «الملفات») ونتائج البحث من الرئيسية.
class FilesScreen extends StatefulWidget {
  const FilesScreen({
    super.key,
    this.initialQuery = '',
    this.standalone = false,
  });
  final String initialQuery;
  final bool standalone;
  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  late final _q = TextEditingController(text: widget.initialQuery);
  String _filter = 'الكل';

  List<OfficeFile> _listFor(AppState s, String filter) {
    final q = _q.text.trim();
    final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
    return s.visibleFiles.where((f) {
      if (filter == 'ضريبية' && !f.isTax) return false;
      if (filter == 'قانونية' && f.isTax) return false;
      // الأرشيف: قسم مستقل، ويظهر المؤرشف في البحث بعلامة «مؤرشف».
      if (filter == 'الأرشيف' && !f.archived) return false;
      if (filter != 'الأرشيف' && f.archived && q.isEmpty) return false;
      if (q.isEmpty) return true;
      return textMatches(f.title, q) ||
          textMatches(s.clientNames(f), q) ||
          (digits.length >= 2 &&
              (digitsMatch(f.regNo, q) ||
                  digitsMatch(f.codeLabel, q) ||
                  digitsMatch(f.fileNo.join(), q))) ||
          (digits.isNotEmpty && f.code == int.tryParse(digits));
    }).toList();
  }

  static const _tabs = ['الكل', 'ضريبية', 'قانونية', 'الأرشيف'];
  static const _titles = {'الكل': 'سجل الملفات', 'ضريبية': 'الملفات الضريبية', 'قانونية': 'الملفات القانونية', 'الأرشيف': 'أرشيف الملفات'};

  Widget _searchBox() => HeaderSearch(
        section: 'files',
        controller: _q,
        hint: 'الاسم أو رقم الملف أو رقم التسجيل',
        active: _q.text.isNotEmpty,
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = _listFor(s, _filter);
    void add() => pushFull(context, const NewFileScreen());
    return SearchScope(query: _q.text, section: 'files', child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: isDesktop
                ? '${widget.standalone ? 'نتائج البحث' : _titles[_filter]} (${list.length})'
                : (widget.standalone ? 'نتائج البحث' : 'الملفات'),
            sub: isDesktop ? null : filesCount(list.length),
            showBack: widget.standalone,
            right: [
              if (!isDesktop) HBtn(
                icon: 'export',
                label: 'تصدير قائمة الملفات',
                onTap: () => showExportSheet(context, filesReport(s, list)),
              ),
              if (isDesktop) AddWord('ملف جديد', key: const Key('add-file'), onTap: add),
            ],
            extra: isDesktop
                ? HeaderTools(
                    section: 'files',
                    options: _tabs,
                    selected: _filter,
                    onChanged: (v) => setState(() => _filter = v),
                    controller: _q,
                    hint: 'الاسم أو رقم الملف أو رقم التسجيل',
                    onSearch: (_) => setState(() {}),
                    exportLabel: 'تصدير قائمة الملفات',
                    onExport: () => showExportSheet(context, filesReport(s, list)),
                  )
                : _searchBox(),
          ),
          if (!isDesktop) Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: FilterChips(
              options: _tabs,
              selected: _filter,
              onHeader: false,
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: _tabs,
              selected: _filter,
              onChanged: (v) => setState(() => _filter = v),
              builder: (context, tab) {
                final list = _listFor(s, tab);
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, isDesktop ? 14 : 10, 16, 16),
                  children: [
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا توجد ملفات مطابقة',
                        icon: 'folder',
                      ),
                    for (final f in list) ...[FileTile(file: f), const Gap(10)],
                  ],
                );
              },
            ),
          ),
          if (!isDesktop) BottomActions(
            children: [
              PBtn(
                'ملف جديد',
                icon: 'plus',
                onTap: add,
              ),
            ],
          ),
        ],
      ),
    ));
  }
}

class FileTile extends StatelessWidget {
  const FileTile({super.key, required this.file});
  final OfficeFile file;

  String _why(BuildContext context, AppState s) {
    final q = SearchScope.of(context);
    if (q.isEmpty || highlightRanges(file.title, q).isNotEmpty) return '';
    if (isNumericQuery(q) && digitsMatch(file.regNo, q)) return 'رقم التسجيل ${file.regNo} · ';
    final c = s.clientNames(file);
    return file.isTax && highlightRanges(c, q).isNotEmpty ? 'العميل $c · ' : '';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final f = file;
    final marks = [
      if (f.confidential) Pill('سري', bg: p.ch, fg: p.gold),
      if (f.archived) const Pill('مؤرشف', icon: 'archive'),
    ];
    // الموبايل: لو على السطر شارة القانون تنزل العلامتان مع أنواع الضريبة، فيبقى مكان للاسم.
    final marksBelow = !isDesktop && Law6Badge.shows(s, f.id);
    return PreviewMark(id: 'f-${f.id}', child: AppCard(
      opacity: f.closed ? 0.7 : 1,
      onTap: () => openPreview(context, FileScreen(fileId: f.id), id: 'f-${f.id}'),
      child: recordBox(Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.ch,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('كود', style: txt(9, p.onch2)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${f.codeLabel}',
                      maxLines: 1,
                      style: txt(FS.sub, p.gold, w: FontWeight.w700, height: 1.1),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Law6Line(
                  fileId: f.id,
                  small: false,
                  name: Row(
                    children: [
                      Flexible(
                        child: HiText(
                          f.title,
                          style: txt(FS.data, p.ink, w: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!marksBelow)
                        for (final m in marks) ...[const Gap(6), m],
                    ],
                  ),
                ),
                HiText(
                  // الكمبيوتر: لو البحث وجده برقم التسجيل أو العميل يظهر سبب ظهوره.
                  '${_why(context, s)}${f.isTax ? '${f.isLegalEntity ? 'اعتباري' : 'فردي'}${f.activity.isNotEmpty ? ' · ${f.activity}' : ''}' : 'قانوني · ${f.legalType}'}',
                  style: txt(FS.meta, p.mut),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Gap(3),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (marksBelow) ...marks,
                    for (final t
                        in f.isTax
                            ? f.typeNames
                            : [
                                if (s.clientNames(f).isNotEmpty)
                                  s.clientNames(f),
                              ])
                      Pill(t),
                  ],
                ),
              ],
            ),
          ),
        ],
      )),
    ));
  }
}
