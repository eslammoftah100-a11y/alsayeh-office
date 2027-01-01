import '../core/platform.dart';
import '../widgets/law6_badge.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/search.dart';
import '../logic/returns.dart' show returnTitle;
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'clients_screen.dart';
import 'docs_screen.dart';
import 'file_screen.dart';
import 'forms_screen.dart';
import 'request_screens.dart' show RequestDetailScreen, requestSummary, requestTypeName;
import '../data/requests.dart' show ReqStatus;
import 'tasks_screen.dart';

class SearchHit {
  SearchHit(this.group, this.icon, this.title, this.sub, this.open, {this.fileId});
  final String? fileId;
  final String group;
  final String icon;
  final String title;
  final String sub;
  final void Function(BuildContext) open;
}

String regText(OfficeFile f) => f.regNo.length == 9
    ? '${f.regNo.substring(0, 3)}-${f.regNo.substring(3, 6)}-${f.regNo.substring(6)}'
    : f.regNo;

/// بحث شامل: عملاء، ملفات، نماذج وقرارات وأحكام، إقرارات، طلبات مقدمة، مهام. يبحث أثناء الكتابة.
List<SearchHit> runGlobalSearch(AppState s, String q) {
  final out = <SearchHit>[];
  if (q.trim().isEmpty) return out;
  final numeric = isNumericQuery(q) && digitsOf(q).length >= 2;
  bool t(String h) => textMatches(h, q);
  bool d(String h) => numeric && digitsMatch(h, q);

  for (final c in s.can('clients.view') ? s.clients : const <Client>[]) {
    final files = s.filesOfClient(c.id);
    final regHit = files.where((f) => d(f.regNo)).firstOrNull;
    final phoneHit = c.phones.where((x) => d(x) || t(x)).firstOrNull;
    if (t(c.name) || phoneHit != null || t(c.email) || regHit != null) {
      final sub = regHit != null
          ? 'رقم التسجيل ${regText(regHit)}'
          : (phoneHit ?? filesCountText(files.length));
      out.add(
        SearchHit(
          'العملاء',
          'users',
          c.name,
          sub,
          (ctx) => push(ctx, ClientDetailScreen(clientId: c.id)),
        ),
      );
    }
  }
  for (final f in s.visibleFiles) {
    final cn = s.clientNames(f);
    final fileNo = f.fileNoJoined;
    final hit =
        t(f.title) ||
        t(cn) ||
        d(f.regNo) ||
        d(f.codeLabel) ||
        t(f.codeLabel) ||
        d(fileNo) ||
        t(fileNo);
    if (!hit) continue;
    final parts = <String>[
      'ملف ${f.codeLabel}',
      if (cn.isNotEmpty && cn != f.title) cn,
      if (f.regNo.isNotEmpty) 'تسجيل ${regText(f)}',
      if (fileNo.isNotEmpty) 'رقم الملف $fileNo',
      if (f.archived) 'مؤرشف',
    ];
    out.add(
      SearchHit(
        'الملفات',
        'folder',
        f.title,
        parts.join(' · '),
        (ctx) => push(ctx, FileScreen(fileId: f.id)),
        fileId: f.id,
      ),
    );
  }
  final vis = {for (final f in s.visibleFiles) f.id: f};
  for (final x in s.forms) {
    final f = vis[x.fileId];
    if (f == null) continue;
    final hay = [
      x.name,
      x.decisionNo,
      x.outgoingNo,
      x.caseNo,
      x.court,
      x.taxType,
      x.verdict,
      x.notes,
    ];
    final hit =
        hay.any(t) ||
        t(f.title) ||
        d(f.regNo) ||
        d(x.decisionNo) ||
        d(x.caseNo) ||
        d(x.outgoingNo);
    if (!hit) continue;
    final extra = [
      if (x.decisionNo.isNotEmpty) 'رقم ${x.decisionNo}',
      if (x.caseNo.isNotEmpty) 'دعوى ${x.caseNo}',
      if (x.court.isNotEmpty) x.court,
    ];
    out.add(
      SearchHit(
        categoryLabel(x.category),
        x.isExam ? 'search' : (x.isDecision || x.isRuling ? 'scale' : 'doc'),
        x.name,
        [f.title, ...extra].join(' · '),
        (ctx) => showFormDetail(ctx, x),
        fileId: x.fileId,
      ),
    );
  }
  for (final r in s.returnRecords) {
    final f = vis[r.fileId];
    if (f == null) continue;
    // 1.30: اسم الإقرار بالعربي (كان يظهر المفتاح الداخلي مثل vat-2026-9)
    final label = returnTitle(r.key);
    if (t(label) || t(f.title) || d(f.regNo)) {
      out.add(
        SearchHit(
          'الإقرارات',
          'cal',
          label,
          f.title,
          (ctx) => push(ctx, FileScreen(fileId: f.id)),
          fileId: f.id,
        ),
      );
    }
  }
  // 1.33: الطلبات المقدمة، لمن يرى «قوالب الطلبات»، والملف السري لمن يراه فقط (visibleRequests)
  for (final r in s.visibleRequests) {
    final f = vis[r.fileId];
    if (f == null) continue;
    String v(String k) => '${r.values[k] ?? ''}';
    final type = requestTypeName(s, r);
    final hit =
        t(r.title) ||
        t(type) ||
        t(v('taxpayer')) ||
        t(f.title) ||
        t(ReqStatus.label(r.status)) ||
        t(r.notes) ||
        d(v('regNo')) ||
        d(f.regNo) ||
        d(v('fileNo'));
    if (!hit) continue;
    out.add(
      SearchHit(
        'الطلبات المقدمة',
        'reqform',
        r.title.isEmpty ? type : r.title,
        '${requestSummary(s, r)} · ${ReqStatus.label(r.status)}',
        (ctx) => push(ctx, RequestDetailScreen(requestId: r.id)),
      ),
    );
  }
  for (final a in s.attachments) {
    if (a.isLibrary) {
      // البحث بالاسم المحفوظ فقط (الحقيقي لو لم يُعدَّل، أو المعدّل)
      if (t(a.name))
        out.add(
          SearchHit(
            'المكتبة',
            a.isImage ? 'image' : 'doc',
            a.name,
            a.category.isEmpty ? 'المكتبة الضريبية والقانونية' : a.category,
            (ctx) => openAttachment(ctx, a),
          ),
        );
      continue;
    }
    final f = vis[a.fileId];
    if (f == null) continue;
    if (t(a.name) || (a.isPoa && t('توكيل'))) {
      out.add(
        SearchHit(
          'المرفقات',
          a.isImage ? 'image' : 'doc',
          a.name,
          f.title,
          (ctx) => openAttachment(ctx, a),
          fileId: a.fileId,
        ),
      );
    }
  }
  for (final k in s.tasks) {
    final who = s.member(k.assigneeId)?.name ?? '';
    final f = s.file(k.fileId);
    if (t(k.title) || t(k.details) || t(who) || (f != null && t(f.title))) {
      out.add(
        SearchHit(
          'المهام',
          'brief',
          k.title,
          [who, if (f != null) f.title].where((e) => e.isNotEmpty).join(' · '),
          (ctx) => push(
            ctx,
            k.assigneeId == s.me?.id
                ? const MyTasksScreen()
                : const AssignedTasksScreen(),
          ),
          fileId: k.fileId,
        ),
      );
    }
  }
  return out;
}

/// شاشة البحث الشامل (على طريقة جوجل): الخانة جاهزة للكتابة، والنتائج فورية ومجمّعة.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _q = TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  String _applied = '';

  @override
  void initState() {
    super.initState();
    _applied = widget.initialQuery;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {}); // زر المسح
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _applied = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final q = _applied.trim();
    final hits = runGlobalSearch(s, q);
    final groups = <String>[];
    for (final h in hits) {
      if (!groups.contains(h.group)) groups.add(h.group);
    }
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'بحث شامل',
            sub: q.isEmpty
                ? 'عميل أو ممول أو رقم تسجيل أو نموذج أو مهمة'
                : '${hits.length} نتيجة',
            extra: HeaderSearch(
              section: 'search',
              height: isDesktop ? 36 : 46,
              controller: _q,
              autofocus: true,
              hint: 'اكتب الاسم أو رقم التسجيل',
              active: _q.text.isNotEmpty,
              onChanged: _changed,
            ),
          ),
          Expanded(
            child: q.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'ابدأ بالكتابة وستظهر النتائج فوراً من كل أقسام التطبيق، ويُبرز الجزء المطابق باللون الأصفر',
                        textAlign: TextAlign.center,
                        style: txt(FS.meta, p.mut, height: 1.8),
                      ),
                    ),
                  )
                : hits.isEmpty
                ? const EmptyState(text: 'لا توجد نتائج مطابقة', icon: 'search')
                : SearchScope(query: q, section: 'search', child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      for (final g in groups) ...[
                        SectionTitle(
                          '$g · ${hits.where((h) => h.group == g).length}',
                          size: FS.sub,
                        ),
                        const Gap(6),
                        for (final h
                            in hits.where((h) => h.group == g).take(40)) ...[
                          AppCard(
                            onTap: () => h.open(context),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: p.chip,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  alignment: Alignment.center,
                                  child: AppIcon(
                                    h.icon,
                                    color: p.goldt,
                                    size: 18,
                                  ),
                                ),
                                const Gap(10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      HText(
                                        h.title,
                                        q,
                                        style: txt(
                                          FS.body,
                                          p.ink,
                                          w: FontWeight.w600,
                                        ),
                                      ),
                                      if (h.sub.isNotEmpty)
                                        HText(
                                          h.sub,
                                          q,
                                          style: txt(FS.cap, p.mut),
                                        ),
                                      Law6Badge(h.fileId, left: true, padding: const EdgeInsets.only(top: 4)),
                                    ],
                                  ),
                                ),
                                AppIcon('chev', color: p.mut, size: 16),
                              ],
                            ),
                          ),
                          const Gap(8),
                        ],
                        const Gap(8),
                      ],
                    ],
                  )),
          ),
        ],
      ),
    );
  }
}
