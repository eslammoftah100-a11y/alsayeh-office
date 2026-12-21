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

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final q = _q.text.trim();
    final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
    final list = s.visibleFiles.where((f) {
      if (_filter == 'ضريبية' && !f.isTax) return false;
      if (_filter == 'قانونية' && f.isTax) return false;
      // الأرشيف: قسم مستقل، ويظهر المؤرشف في البحث بعلامة «مؤرشف».
      if (_filter == 'الأرشيف' && !f.archived) return false;
      if (_filter != 'الأرشيف' && f.archived && q.isEmpty) return false;
      if (q.isEmpty) return true;
      return textMatches(f.title, q) ||
          textMatches(s.clientNames(f), q) ||
          (digits.length >= 2 &&
              (digitsMatch(f.regNo, q) ||
                  digitsMatch(f.codeLabel, q) ||
                  digitsMatch(f.fileNo.join(), q))) ||
          (digits.isNotEmpty && f.code == int.tryParse(digits));
    }).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: widget.standalone ? 'نتائج البحث' : 'الملفات',
            sub: filesCount(list.length),
            showBack: widget.standalone,
            right: [
              HBtn(
                icon: 'export',
                label: 'تصدير قائمة الملفات',
                onTap: () => showExportSheet(context, filesReport(s, list)),
              ),
            ],
            extra: HeaderSearch(
              controller: _q,
              hint: 'الاسم أو رقم الملف أو رقم التسجيل',
              active: q.isNotEmpty,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                FilterChips(
                  options: const ['الكل', 'ضريبية', 'قانونية', 'الأرشيف'],
                  selected: _filter,
                  onHeader: false,
                  onChanged: (v) => setState(() => _filter = v),
                ),
                const Gap(10),
                if (list.isEmpty)
                  const EmptyState(
                    text: 'لا توجد ملفات مطابقة',
                    icon: 'folder',
                  ),
                for (final f in list) ...[FileTile(file: f), const Gap(10)],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'ملف جديد',
                icon: 'plus',
                onTap: () => pushFull(context, const NewFileScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FileTile extends StatelessWidget {
  const FileTile({super.key, required this.file});
  final OfficeFile file;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final f = file;
    return AppCard(
      opacity: f.closed ? 0.7 : 1,
      onTap: () => push(context, FileScreen(fileId: f.id)),
      child: Row(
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
                Text(
                  '${f.codeLabel}',
                  style: txt(FS.sub, p.gold, w: FontWeight.w700, height: 1.1),
                ),
              ],
            ),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        f.title,
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (f.confidential) ...[
                      const Gap(6),
                      Pill('سري', bg: p.ch, fg: p.gold),
                    ],
                    if (f.archived) ...[
                      const Gap(6),
                      const Pill('مؤرشف', icon: 'archive'),
                    ],
                  ],
                ),
                Text(
                  f.isTax
                      ? '${f.isLegalEntity ? 'اعتباري' : 'فردي'}${f.activity.isNotEmpty ? ' · ${f.activity}' : ''}'
                      : 'قانوني · ${f.legalType}',
                  style: txt(FS.meta, p.mut),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Gap(3),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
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
      ),
    );
  }
}
