import 'package:flutter/services.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/platform.dart';
import '../services/file_drop.dart';
import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../logic/search.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'docs_screen.dart';

/// المكتبة الضريبية والقانونية: مواد خاصة بالمكتب (كتب دورية، تعليمات تنفيذية، قوانين)، ببحث مستقل عن العملاء والملفات.
/// لون رمز ملفات Word (أزرق) في المكتبة.
const Color kWordBlue = Color(0xFF2B6CC4);

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _q = TextEditingController();
  String _cat = 'الكل';

  // 1.17: أقسام المكتبة صفحات تُقلَّب بالسحب يميناً ويساراً، بنفس تقليب النماذج والمواعيد.
  final PageController _pages = PageController();
  static List<String> get _tabs => ['الكل', ...kLibraryCategories];

  @override
  void dispose() {
    _pages.dispose();
    _q.dispose();
    super.dispose();
  }

  void _goTo(String v) {
    final i = _tabs.indexOf(v);
    if (i < 0) return;
    setState(() => _cat = v);
    _pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  List<Attachment> _listFor(AppState s, String cat) {
    final q = _q.text.trim();
    return s.libraryItems
        .where(
          (a) =>
              (cat == 'الكل' || a.category == cat) &&
              (q.isEmpty ||
                  textMatches(a.name, q) ||
                  textMatches(a.category, q)),
        )
        .toList();
  }

  /// اسم المادة اختياري: يمتلئ باسم الملف الحقيقي (بدون الامتداد) ويُعدَّل، مع اختيار التصنيف.
  /// صورة الكاميرا لا اسم حقيقياً لها فيُستخدم اسم تلقائي. الإغلاق بلا حفظ = تخطي هذا الملف.
  Future<({String name, String cat})?> _askMeta(
    BuildContext context,
    PickedDoc d,
    int i,
    int total,
  ) async {
    final p = AppPalette.of(context);
    final ctl = TextEditingController(text: d.realName);
    var cat = kLibraryCategories.first;
    return showAppSheet<({String name, String cat})>(
      context,
      title: total == 1 ? 'اسم المادة (اختياري)' : 'المادة ${i + 1} من $total',
      sub: d.fromCamera
          ? 'صورة من الكاميرا: اكتب اسماً أو اتركه للاسم التلقائي'
          : 'الملف: ${d.name}',
      children: (c) => [
        StatefulBuilder(
          builder: (c, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (d.isImage)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      d.bytes,
                      height: 120,
                      fit: BoxFit.cover,
                      cacheHeight: 240,
                    ),
                  ),
                )
              else
                Center(child: AppIcon('doc', color: p.gold, size: 44)),
              const Gap(10),
              AppField(
                label: 'اسم المادة',
                controller: ctl,
                placeholder: d.fromCamera
                    ? 'اسم تلقائي بالتصنيف والتاريخ'
                    : 'مثل: الكتاب الدوري 12 لسنة 2024',
              ),
              const Gap(4),
              Text(
                d.fromCamera
                    ? 'اكتب اسماً تبحث به لاحقاً، أو اتركه فارغاً'
                    : 'يمكنك تعديل اسم الملف قبل حفظه',
                style: txt(FS.cap, p.mut, w: FontWeight.w300),
              ),
              const Gap(10),
              Text('التصنيف', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
              const Gap(6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in kLibraryCategories)
                    Tap(
                      onTap: () => set(() => cat = k),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: cat == k
                              ? p.gold.withValues(alpha: 0.18)
                              : p.chip,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: cat == k ? p.gold : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          k,
                          style: txt(FS.meta, cat == k ? p.goldt : p.ink),
                        ),
                      ),
                    ),
                ],
              ),
              const Gap(14),
              PBtn(
                'حفظ في المكتبة',
                icon: 'check',
                onTap: () {
                  final n = ctl.text.trim();
                  popSelf(c, (
                    name: n.isNotEmpty
                        ? n
                        : (d.realName.isNotEmpty
                              ? d.realName
                              : '$cat ${dmy(DateTime.now())}'),
                    cat: cat,
                  ));
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async => _addDocs(
    context,
    await chooseDocs(
      context,
      title: 'إضافة إلى المكتبة',
      sub: 'صور من الكاميرا أو المعرض، أو ملفات PDF أو Word',
      askName: false,
    ),
  );

  /// الاسم والتصنيف لكل ملف ثم الرفع (من الزر، أو بالسحب والإفلات على الكمبيوتر).
  Future<void> _addDocs(BuildContext context, List<PickedDoc> docs) async {
    final s = context.read<AppState>();
    if (docs.isEmpty || !context.mounted) return;
    final metas = <({String name, String cat})?>[];
    for (var i = 0; i < docs.length; i++) {
      if (!context.mounted) return;
      metas.add(await _askMeta(context, docs[i], i, docs.length));
    }
    if (!context.mounted) return;
    final todo = [
      for (var i = 0; i < docs.length; i++)
        if (metas[i] != null) i,
    ];
    if (todo.isEmpty) return;
    final state = ValueNotifier<bool>(false);
    final nav = Navigator.of(context, rootNavigator: true);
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
                  builder: (_, d, _) => UploadStatus(
                    done: d,
                    count: todo.length,
                    names: d
                        ? [for (final i in todo) metas[i]!.name]
                        : const [],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    try {
      for (final i in todo) {
        await s.addLibraryItem(
          name: metas[i]!.name,
          category: metas[i]!.cat,
          bytes: docs[i].bytes,
          mime: docs[i].mime,
          ext: docs[i].ext,
        );
      }
      state.value = true;
      await Future<void>.delayed(const Duration(milliseconds: 2200));
    } finally {
      nav.pop();
    }
    doneToast(
      todo.length == 1
          ? 'تم رفع المادة بنجاح'
          : 'تم رفع ${todo.length} مواد بنجاح',
    );
  }

  Future<void> _edit(BuildContext context, Attachment a) async {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    final ctl = TextEditingController(text: a.name);
    var cat = a.category.isEmpty ? kLibraryCategories.last : a.category;
    String? err;
    await showAppSheet<void>(
      context,
      title: 'تعديل المادة',
      children: (c) => [
        StatefulBuilder(
          builder: (c, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(label: 'اسم المادة', controller: ctl, error: err),
              const Gap(4),
              Text(
                'يمكنك تعديل اسم الملف قبل حفظه، والبحث يكون بالاسم المحفوظ',
                style: txt(FS.cap, p.mut, w: FontWeight.w300),
              ),
              const Gap(10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in kLibraryCategories)
                    Tap(
                      onTap: () => set(() => cat = k),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: cat == k
                              ? p.gold.withValues(alpha: 0.18)
                              : p.chip,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: cat == k ? p.gold : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          k,
                          style: txt(FS.meta, cat == k ? p.goldt : p.ink),
                        ),
                      ),
                    ),
                ],
              ),
              const Gap(14),
              PBtn(
                'حفظ',
                icon: 'check',
                onTap: () async {
                  await s.renameLibraryItem(
                    a,
                    ctl.text.trim().isEmpty ? a.name : ctl.text.trim(),
                    cat,
                  );
                  if (c.mounted) popSelf(c);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('library.view'))
      return const NoAccessScreen(title: 'المكتبة الضريبية والقانونية');
    final q = _q.text.trim();
    final all = s.libraryItems;
    final list = _listFor(s, _cat);
    return DropZone(
      label: 'أفلت الملف هنا لإضافته إلى المكتبة',
      enabled: s.can('library.add'),
      onDocs: (docs) => _addDocs(context, docs),
      child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'المكتبة الضريبية والقانونية',
            sub: '${list.length} من ${all.length} مادة · خاصة بالمكتب',
            right: [if (isDesktop && s.can('library.add')) AddWord('إضافة إلى المكتبة', key: const Key('add-library'), onTap: () => _add(context))],
            // الكمبيوتر: الأقسام والبحث في سطر واحد كالعملاء والملفات.
            extra: isDesktop
                ? HeaderTools(
                    section: 'library',
                    options: _tabs,
                    selected: _cat,
                    onChanged: _goTo,
                    controller: _q,
                    hint: 'ابحث في المكتبة بالاسم أو جزء منه',
                    onSearch: (_) => setState(() {}),
                  )
                : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HeaderSearch(
                  section: 'library',
                  controller: _q,
                  hint: 'ابحث في المكتبة بالاسم أو جزء منه',
                  active: q.isNotEmpty,
                  onChanged: (_) => setState(() {}),
                ),
                const Gap(10),
                FilterChips(options: _tabs, selected: _cat, onChanged: _goTo),
              ],
            ),
          ),
          Expanded(
            child: SearchScope(query: q, section: 'library', child: PageView.builder(
              controller: _pages,
              itemCount: _tabs.length,
              onPageChanged: (i) {
                HapticFeedback.selectionClick();
                setState(() => _cat = _tabs[i]);
              },
              itemBuilder: (context, pi) {
                final list = _listFor(s, _tabs[pi]);
                return list.isEmpty
                    ? EmptyState(
                        text: all.isEmpty
                            ? 'المكتبة فارغة: أضف الكتب الدورية والتعليمات والقوانين المهمة'
                            : 'لا توجد مواد مطابقة',
                        icon: 'folder',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        key: PageStorageKey('lib-${_tabs[pi]}'),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Gap(10),
                        itemBuilder: (c, i) {
                          final a = list[i];
                          final own = a.addedBy == s.me?.id;
                          final canEdit = own || s.can('library.edit');
                          final canDel = own || s.can('library.delete');
                          return AppCard(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                            onTap: () => openAttachment(context, a),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: a.isImage
                                        ? p.chip
                                        : (a.isWord
                                              ? kWordBlue.withValues(
                                                  alpha: 0.12,
                                                )
                                              : p.redSoft),
                                    borderRadius: BorderRadius.circular(10),
                                    image:
                                        a.isImage &&
                                            File(a.localPath).existsSync()
                                        ? DecorationImage(
                                            image: ResizeImage(
                                              FileImage(File(a.localPath)),
                                              width: 130,
                                            ),
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                                  ),
                                  alignment: Alignment.center,
                                  // 1.17: Word بالأزرق وPDF بالأحمر، والصورة مصغّرتها كما هي.
                                  child: a.isImage
                                      ? null
                                      : AppIcon(
                                          'doc',
                                          color: a.isWord ? kWordBlue : p.red,
                                          size: 20,
                                        ),
                                ),
                                const Gap(10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      HText(
                                        a.name,
                                        q,
                                        style: txt(
                                          FS.body,
                                          p.ink,
                                          w: FontWeight.w600,
                                        ),
                                        // الاسم كاملاً على أكثر من سطر، والبطاقة تطول على قده.
                                        maxLines: 50,
                                      ),
                                      Text(
                                        '${a.category.isEmpty ? 'أخرى' : a.category} · ${a.kindLabel} · ${dm(a.addedAt)}',
                                        style: txt(FS.cap, p.mut),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                // ⋮ واحدة بدل الأزرار الثلاثة: تحميل وتعديل وحذف بنفس تصرفها وصلاحياتها.
                                const Gap(4),
                                LibraryItemMenu(
                                  name: a.name,
                                  actions: () => [
                                    MenuAction('download', 'تحميل', '', () => shareAttachment(context, a)),
                                    if (canEdit) MenuAction('edit', 'تعديل', '', () => _edit(context, a)),
                                    if (canDel) MenuAction('trash', 'حذف', '', () => deleteAttachmentFlow(context, a), danger: true),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
              },
            )),
          ),
          if (!isDesktop && s.can('library.add'))
            BottomActions(
              children: [
                PBtn(
                  'إضافة إلى المكتبة',
                  icon: 'plus',
                  onTap: () => _add(context),
                ),
              ],
            ),
        ],
      ),
    ));
  }
}

/// زر ⋮ (ثلاث نقاط فوق بعض) بجوار كل مادة في المكتبة، يفتح خياراتها.
class LibraryItemMenu extends StatelessWidget {
  const LibraryItemMenu({super.key, required this.name, required this.actions});
  final String name;
  final List<MenuAction> Function() actions;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: 'خيارات $name',
      child: Tooltip(
        message: 'خيارات',
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          key: Key('lib-menu-$name'),
          borderRadius: BorderRadius.circular(20),
          onTap: () => showMenuActions(context, title: name, actions: actions()),
          child: SizedBox(
            width: 36,
            height: 44,
            child: Center(child: AppIcon('more', color: p.ink, size: 22)),
          ),
        ),
      ),
    );
  }
}
