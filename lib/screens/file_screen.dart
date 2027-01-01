import '../widgets/law6_badge.dart';
import '../core/platform.dart';
import 'package:flutter/services.dart';

import 'request_screens.dart';
import 'v121_screens.dart';
import 'vault_screens.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/requests.dart';
import '../forms/forms.dart' show kLaw6Basis, kLaw6NoInvoiceId;
import '../data/permissions.dart';
import 'permissions_screen.dart';
import '../logic/dates.dart';
import '../logic/law6.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';
import 'clients_screen.dart';
import 'docs_screen.dart';
import 'forms_screen.dart';
import 'new_file_screen.dart';
import 'returns_screen.dart';
import 'tasks_screen.dart';

/// الملف (ضريبي أو قانوني).
class FileScreen extends StatelessWidget {
  const FileScreen({super.key, required this.fileId});
  final String fileId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final f = s.file(fileId);
    if (f == null)
      return const Scaffold(body: EmptyState(text: 'الملف غير موجود'));
    return f.isTax ? _TaxFileView(f: f) : _LegalFileView(f: f);
  }
}

/// زر «تصدير» ظاهر، وبجواره زر «خيارات» أعلى يسار الملف: الإسناد والمهلة، الأرشيف، الحذف. يترك مساحة الاسم كاملة.
List<Widget> _fileActions(BuildContext context, AppState s, OfficeFile f) => [
  // التصدير ظاهر دائماً بجوار «خيارات» (1.13)، لا داخل القائمة.
  if (s.can('export.fileReport'))
    HBtn(
      icon: 'export',
      label: 'تصدير الملف',
      onTap: () => showExportSheet(context, fileReport(s, f)),
    ),
  OptionsBtn(
    title: 'خيارات الملف',
    sub: 'ملف ${f.codeLabel} · ${f.title}',
    actions: () => [
      ...assignMenu(context, file: f),
      if (s.canSetConfidential)
        MenuAction(
          'lock',
          f.confidential ? 'سرية الملف ومن يراه' : 'جعل الملف سرياً',
          f.confidential
              ? confidentialViewersText(s, f)
              : 'يظهر للمالك ومدير المكتب ومن تختاره فقط',
          () => showConfidentialSheet(context, f),
        ),
      if (s.can('${fileSection(f.kind)}.archive'))
        MenuAction(
          'archive',
          f.archived ? 'إرجاع من الأرشيف' : 'نقل إلى الأرشيف',
          f.archived
              ? 'يعود للملفات النشطة برقمه'
              : 'بعد انتهاء كل إجراءاته، ويحتفظ برقمه',
          () => archiveFileFlow(context, f.id),
        ),
      if (s.can('${fileSection(f.kind)}.delete'))
        MenuAction(
          'trash',
          'حذف الملف',
          'إلى سلة المهملات 30 يوماً، بعد البصمة أو كلمة المرور',
          () => deleteFileFlow(context, f.id, popAfter: true),
          danger: true,
        ),
    ],
  ),
];

/// سطر التاجات: الأنواع و«+ إضافة نوع» تلتف يميناً، و«تعديل» ثابت في أقصى اليسار لا يتحرك مع عدد الأنواع.
Widget _tagsRow({required List<Widget> tags, Widget? edit}) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: tags)),
    if (edit != null) ...[const Gap(8), edit],
  ],
);

/// نقل الملف إلى الأرشيف أو إرجاعه (للمالك ومدير المكتب). النقل مشروط بانتهاء كل إجراءاته، والملف يحتفظ برقمه.
Future<void> archiveFileFlow(BuildContext context, String fileId) async {
  final s = context.read<AppState>();
  final f = s.file(fileId);
  if (f == null || !s.can('${fileSection(f.kind)}.archive')) return;
  if (f.archived) {
    if (await confirm(
      context,
      'إرجاع الملف من الأرشيف؟',
      'يعود الملف ${f.codeLabel} «${f.title}» إلى الملفات النشطة برقمه نفسه، وتعود مواعيده وتنبيهاته.',
      yes: 'إرجاع',
      who: kWhoAll,
      undo: 'نعم: يمكن نقله للأرشيف مرة أخرى',
    )) {
      await s.archiveFile(f, false);
      if (context.mounted)
        doneToast('تم إرجاع الملف ${f.codeLabel} من الأرشيف', context: context);
    }
    return;
  }
  final blockers = s.archiveBlockers(f);
  if (blockers.isNotEmpty) {
    await showAppSheet<void>(
      context,
      title: 'يوجد إجراءات غير منتهية',
      sub:
          'لا يمكن نقل الملف ${f.codeLabel} إلى الأرشيف قبل استكمالها (${blockers.length})',
      children: (c) {
        final p = AppPalette.of(c);
        return [
          for (final b in blockers) ...[
            AppCard(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              onTap: () {
                popSelf(c);
                switch (b.kind) {
                  case ArchiveBlockKind.task:
                    push(context, const AssignedTasksScreen());
                  case ArchiveBlockKind.form:
                    final x = s.forms.where((x) => x.id == b.ref).firstOrNull;
                    if (x != null) showFormDetail(context, x);
                  case ArchiveBlockKind.ret:
                    push(context, ReturnsScreen(fileId: f.id));
                }
              },
              child: Row(
                children: [
                  AppIcon(
                    b.kind == ArchiveBlockKind.task
                        ? 'assign'
                        : (b.kind == ArchiveBlockKind.form ? 'cal' : 'list'),
                    color: p.red,
                    size: 18,
                  ),
                  const Gap(10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.title,
                          style: txt(FS.data, p.ink, w: FontWeight.w600),
                        ),
                        Text(b.sub, style: txt(FS.cap, p.mut)),
                      ],
                    ),
                  ),
                  AppIcon('chev', color: p.mut, size: 16),
                ],
              ),
            ),
            const Gap(8),
          ],
          OBtn('حسناً', onTap: () => popSelf(c)),
        ];
      },
    );
    return;
  }
  if (!context.mounted) return;
  if (await confirm(
    context,
    'نقل الملف إلى الأرشيف؟',
    'انتهت كل إجراءات الملف ${f.codeLabel} «${f.title}». سيُنقل إلى الأرشيف برقمه نفسه، ولا يُعطى رقمه لأي ملف آخر. يبقى للعرض فقط، وتتوقف مواعيده وتنبيهاته، ويمكن إرجاعه في أي وقت.',
    yes: 'نقل إلى الأرشيف',
    who: kWhoAll,
    undo: 'نعم: «إرجاع من الأرشيف» في أي وقت',
  )) {
    await s.archiveFile(f, true);
    if (context.mounted)
      doneToast('تم نقل الملف ${f.codeLabel} إلى الأرشيف', context: context);
  }
}

/// حذف ملف (للمالك ومدير المكتب): تحذير بما سيُحذف، ثم البصمة أو كلمة المرور.
Future<bool> deleteFileFlow(
  BuildContext context,
  String fileId, {
  bool popAfter = false,
}) async {
  final s = context.read<AppState>();
  final f = s.file(fileId);
  if (f == null || !s.can('${fileSection(f.kind)}.delete')) return false;
  final fm = s.forms.where((x) => x.fileId == f.id).length;
  final docs = s.attachmentsOf(f.id).length;
  final tk = s.tasks.where((t) => t.fileId == f.id).length;
  final parts = [
    if (fm > 0) '$fm من النماذج والقرارات والأحكام',
    if (docs > 0) '$docs من المستندات والمرفقات',
  ];
  final body = [
    'سيُنقل الملف ${f.codeLabel} «${f.title}» إلى سلة المهملات، ويُحذف نهائياً تلقائياً بعد 30 يوماً. يمكن للمالك أو مدير المكتب استرجاعه قبل ذلك برقمه وكل محتواه.',
    parts.isEmpty
        ? 'لا توجد عليه نماذج أو مستندات.'
        : 'ويُنقل معه: ${parts.join('، و')}، وسجل إقراراته.',
    if (tk > 0) 'المهام المرتبطة به ($tk) تبقى عند أصحابها بلا ملف.',
    'العميل لا يُحذف. وبعد التأكيد سيُطلب منك ${isDesktop ? 'كلمة المرور' : 'البصمة، أو كلمة المرور'}.',
  ].join('\n\n');
  if (!await confirmSecureDelete(context, title: 'حذف الملف؟', body: body))
    return false;
  if (!context.mounted) return false;
  final nav = Navigator.of(context);
  if (popAfter && nav.canPop()) nav.pop();
  await s.deleteOfficeFile(f);
  if (nav.mounted)
    doneToast(
      'تم نقل الملف ${f.codeLabel} إلى سلة المهملات',
      context: nav.context,
    );
  return true;
}

class _TaxFileView extends StatelessWidget {
  const _TaxFileView({required this.f});
  final OfficeFile f;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final mam = f.mamuriyaText;
    final fy = '${f.fyStartDay} ${kMonths[f.fyStartMonth - 1]}';
    final forms = s.forms.where((x) => x.fileId == f.id && !x.done).length;
    final docs = s.attachmentsOf(f.id).length;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: f.title,
            sub:
                'كود ${f.codeLabel} · ${f.isLegalEntity ? 'اعتباري' : 'فردي'}${f.activity.isNotEmpty ? ' · ${f.activity}' : ''}',
            titleLines: 3,
            right: _fileActions(context, s, f),
            extra: _tagsRow(
              tags: [
                for (final t in f.typeNames) TaxTag(t),
                if (f.law6 && f.law6End == null)
                  Tap(
                    onTap: () => showLaw6Notes(context, f),
                    child: TaxTag(law6Accepted(f, s.requests) ? 'ق6 لسنة 2025' : 'ق6 · ${ReqStatus.label(law6StatusOf(f, s.requests))}'),
                  ),
                if (f.confidential) const TaxTag('سري'),
                if (f.archived) const TaxTag('مؤرشف · للعرض فقط'),
                if (!f.archived && s.can('taxFiles.edit'))
                  DashTag(
                    '+ إضافة نوع',
                    onTap: () => pushFull(context, TaxTagsScreen(fileId: f.id)),
                  ),
              ],
              edit: f.archived || !s.can('taxFiles.edit')
                  ? null
                  : DashTag(
                      'تعديل',
                      solid: true,
                      onTap: () =>
                          pushFull(context, TaxFileEditScreen(fileId: f.id)),
                    ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'رقم الملف الضريبي',
                              style: txt(FS.cap, p.mut),
                            ),
                          ),
                          FileBox(f.fileNo, small: true),
                        ],
                      ),
                      const Gap(10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'رقم التسجيل الضريبي',
                              style: txt(FS.cap, p.mut),
                            ),
                          ),
                          FileBox(f.regParts, small: true),
                        ],
                      ),
                      const Gap(8),
                      Divider(color: p.line, height: 1),
                      const Gap(8),
                      // سطر وحده أعلى يسار البيانات، فلا تنكسر الجملة على سطرين.
                      Law6Badge(f.id, left: true, padding: const EdgeInsets.only(bottom: 4), onTap: () => showLaw6Notes(context, f)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Kv('النشاط', f.activity)),
                          const Gap(8),
                          Expanded(flex: 2, child: Kv('العنوان', f.address)),
                        ],
                      ),
                      const Gap(8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Kv('السجل التجاري', f.commercialRegister),
                          ),
                          const Gap(8),
                          Expanded(
                            child: Kv(
                              f.combined ? 'المأمورية' : 'المأموريات',
                              mam,
                            ),
                          ),
                          const Gap(8),
                          Expanded(child: Kv('بداية السنة المالية', fy)),
                        ],
                      ),
                      const Gap(8),
                      InkWell(
                        mouseCursor: WidgetStateMouseCursor.clickable,
                        onTap: () => _clientsSheet(context, s, f),
                        child: Row(
                          children: [
                            AppIcon('users', color: p.mut, size: 16),
                            const Gap(6),
                            Expanded(
                              child: Text(
                                s.clientNames(f).isEmpty
                                    ? 'بدون عميل مرتبط'
                                    : s.clientNames(f),
                                style: txt(FS.meta, p.ink, w: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            AppIcon('chev', color: p.mut, size: 16),
                          ],
                        ),
                      ),
                      if (f.summary.isNotEmpty) ...[
                        const Gap(8),
                        Text(
                          f.summary,
                          style: txt(FS.meta, p.mut, height: 1.6),
                        ),
                      ],
                    ],
                  ),
                ),
                const Gap(12),
                SectionTitle(
                  'أنواع الضريبة',
                  size: FS.sub,
                  trailing: LinkText(
                    'إضافة نوع آخر',
                    icon: 'plus',
                    onTap: () => pushFull(context, TaxTagsScreen(fileId: f.id)),
                  ),
                ),
                if (f.taxTypes.isEmpty)
                  const EmptyState(
                    text: 'أضف نوع ضريبة واحد على الأقل',
                    icon: 'doc',
                  ),
                for (final t in f.taxTypes) ...[
                  _TaxTypeCard(f: f, t: t),
                  const Gap(8),
                ],
                FileDebtsSection(file: f),
                FileRequestsSection(file: f),
                FileVaultSection(file: f), // 1.34
                _FileNotes(f: f),
              ],
            ),
          ),
          BottomActions(
            children: [
              TileBtn(
                'الإقرارات',
                icon: 'list',
                onTap: () => push(context, ReturnsScreen(fileId: f.id)),
              ),
              TileBtn(
                'النماذج',
                icon: 'cal',
                count: forms,
                onTap: () =>
                    push(context, FormsScreen(fileId: f.id, standalone: true)),
              ),
              TileBtn(
                'المستندات',
                icon: 'doc',
                count: docs,
                onTap: () => push(context, DocsScreen(fileId: f.id)),
              ),
              TileBtn(
                'الخط الزمني',
                icon: 'timeline',
                onTap: () => push(context, TimelineScreen(fileId: f.id)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const kLaw91Label = 'ق91 لسنة 2005';
const kLaw6Label = 'ق6 لسنة 2025';
const kLaw6Statuses = [ReqStatus.submitted, ReqStatus.accepted, ReqStatus.rejected];
const kAutoQuarter = 'تلقائي (الربع التالي للطلب)';

List<Widget> _law6NoteRows(AppPalette p, List<(String, String)> law) => [
  for (final (title, text) in law) ...[
    const Gap(8),
    Text(title, style: txt(FS.meta, p.ink, w: FontWeight.w600)),
    Text(text, style: txt(FS.meta, p.mut, height: 1.7)),
  ],
];

/// ملاحظات القانون 6 في نافذة منبثقة عند الضغط على شارته داخل الملف (وتبقى أسفل الملف أيضاً).
Future<void> showLaw6Notes(BuildContext context, OfficeFile f) {
  final s = context.read<AppState>();
  final p = AppPalette.of(context);
  final law = law6Notes(f, s.requests);
  return showAppSheet<void>(
    context,
    title: 'قانون 6 لسنة 2025',
    sub: 'ملف ${f.codeLabel} · ${f.title}',
    children: (c) => [
      Column(
        key: const Key('law6-notes'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _law6NoteRows(p, law),
      ),
    ],
  );
}

/// ملاحظات أسفل الملف الضريبي: المكتوبة فيه، ثم أثر القانون 6 لو كان خاضعاً له.
class _FileNotes extends StatelessWidget {
  const _FileNotes({required this.f});
  final OfficeFile f;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final law = law6Notes(f, s.requests);
    if (law.isEmpty && f.notes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(14),
        const SectionTitle('ملاحظات', size: FS.sub),
        const Gap(6),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (f.notes.isNotEmpty) Text(f.notes, style: txt(13.5, p.ink, height: 1.7)),
              if (law.isNotEmpty) ...[
                if (f.notes.isNotEmpty) Divider(color: p.line, height: 18),
                Text(
                  f.law6End == null ? 'هذا الملف خاضع للقانون رقم 6 لسنة 2025' : 'عاد هذا الملف إلى القانون 91 لسنة 2005',
                  style: txt(FS.data, p.goldt, w: FontWeight.w700),
                ),
                ..._law6NoteRows(p, law),
              ],
            ],
          ),
        ),
        if (law6Subject(f, s.requests)) ...[
          const Gap(12),
          _Law6Checks(f: f),
        ],
      ],
    );
  }
}

/// قائمة التحقق: شروط الموافقة على الطلب، وشروط «شهادة الخضوع».
class _Law6Checks extends StatelessWidget {
  const _Law6Checks({required this.f});
  final OfficeFile f;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final editable = !f.archived && s.can('taxFiles.edit');
    Widget row((String, String) item) {
      final (key, text) = item;
      final auto = law6AutoCheck(key, f, s.requests);
      final on = law6Checked(key, f, s.requests);
      return InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: !editable || auto != null
            ? null
            : () async {
                law6Toggle(f, key);
                await s.saveFile(f);
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: on ? p.golds : p.surf,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: on ? p.gold : p.line, width: 1.5),
                ),
                alignment: Alignment.center,
                child: on ? AppIcon('check', color: p.goldt, size: 14, weight: 2.6) : null,
              ),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      auto == null ? text : '$text (من بيانات الملف)',
                      style: txt(FS.meta, p.ink, height: 1.6),
                    ),
                    if (key == 'turnover' && law6TurnoverWarning(f, s.requests) != null)
                      Text(law6TurnoverWarning(f, s.requests)!, style: txt(FS.cap, p.red, w: FontWeight.w600, height: 1.6)),
                    if (key == 'noTx' && on && !f.archived && s.can('requests.add'))
                      LinkText('فتح نموذج الإقرار', icon: 'doc', onTap: () => startRequest(context, s.templateDef(kLaw6NoInvoiceId)!, fileId: f.id)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget group(String title, List<(String, String)> items) {
      final (done, total) = law6Progress(items, f, s.requests);
      return AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$title · $done من $total', style: txt(FS.data, p.ink, w: FontWeight.w700)),
            const Gap(4),
            for (final i in items) row(i),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group('شروط الموافقة على الطلب', kLaw6ApprovalChecks),
        const Gap(10),
        group('شهادة الخضوع', kLaw6CertificateChecks),
        const Gap(4),
        Text('علّم البند المستوفى أو غير المنطبق. بندا الفواتير والإقرار بديلان: اختر أحدهما. شهادة الخضوع لا تُمنح إلا باستيفاء بنودها.', style: txt(FS.cap, p.mut, height: 1.6)),
      ],
    );
  }
}

Future<void> _clientsSheet(
  BuildContext context,
  AppState s,
  OfficeFile f,
) async {
  await showAppSheet(
    context,
    title: 'عملاء الملف',
    sub: 'الملف يربط أكثر من عميل أو شريك',
    children: (c) => [
      for (final id in f.clientIds)
        if (s.client(id) != null)
          AppCard(
            onTap: () {
              popSelf(c);
              push(context, ClientDetailScreen(clientId: id));
            },
            child: Row(
              children: [
                Avatar(text: s.client(id)!.initial, size: 36),
                const Gap(10),
                Expanded(
                  child: Text(
                    s.client(id)!.name,
                    style: txt(
                      FS.data,
                      AppPalette.of(c).ink,
                      w: FontWeight.w600,
                    ),
                  ),
                ),
                CallWa(
                  phone: s.client(id)!.phone,
                  onContact: (k) => s.startContact(id, k, s.client(id)!.phone),
                ),
              ],
            ),
          ),
      OBtn(
        'إضافة عميل أو شريك للملف',
        icon: 'plus',
        onTap: () async {
          final others = s.clients
              .where((x) => !f.clientIds.contains(x.id))
              .toList();
          final r = await pickFromList(
            c,
            title: 'إضافة عميل للملف',
            options: others.map((o) => o.name).toList(),
            addLabel: context.read<AppState>().can('clients.add')
                ? 'عميل جديد'
                : null,
          );
          if (r == null) return;
          if (r == '__add__') {
            if (!c.mounted) return;
            final nc = await pushFull<Client?>(
              c,
              const ClientFormScreen(pickMode: true),
            );
            if (nc != null) f.clientIds.add(nc.id);
          } else {
            f.clientIds.add(others.firstWhere((o) => o.name == r).id);
          }
          await s.saveFile(f);
          if (c.mounted) popSelf(c);
        },
      ),
    ],
  );
}

class _TaxTypeCard extends StatelessWidget {
  const _TaxTypeCard({required this.f, required this.t});
  final OfficeFile f;
  final TaxTypeEntry t;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final commercial = t.name == 'أرباح تجارية';
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      onTap: () => editTaxType(context, f, t),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        t.name,
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                    ),
                    const Gap(6),
                    Pill(
                      t.sap ? 'ساب' : 'ورقي',
                      bg: t.sap ? p.ch : p.chip,
                      fg: t.sap ? p.onch : p.ink,
                    ),
                  ],
                ),
                const Gap(4),
                Row(
                  children: [
                    Expanded(child: Kv('الوعاء', t.base)),
                    if (commercial)
                      Expanded(
                        child: Kv(
                          'رقم الأعمال',
                          t.turnover.isEmpty ? 'اختياري' : t.turnover,
                        ),
                      ),
                    Expanded(child: Kv('آخر ربط', t.lastAccountingYear)),
                  ],
                ),
                if (t.tax.trim().isNotEmpty) ...[
                  const Gap(2),
                  Kv(
                    'الضريبة',
                    '${t.tax}${RegExp(r'^[0-9,.]+$').hasMatch(t.tax.trim()) ? ' ج' : ''}',
                  ),
                ],
                if (t.bindingBasis.trim().isNotEmpty) ...[
                  const Gap(2),
                  Kv('أساس الربط', t.bindingBasis),
                ],
                if (t.name == 'دمغة' && law6Accepted(f, context.watch<AppState>().requests)) ...[
                  const Gap(2),
                  Text('معفى من ضريبة الدمغة (ق6 لسنة 2025، م7)', style: txt(FS.cap, p.goldt, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          const Gap(12),
          Container(
            width: 64,
            height: 54,
            decoration: BoxDecoration(
              color: p.ch,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('آخر فحص', style: txt(10, p.onch2)),
                  Text(
                    t.lastExamYear.isEmpty ? '—' : t.lastExamYear,
                    style: txt(FS.num, p.onch, w: FontWeight.w700, height: 1.1),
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

/// خانة «أساس الربط» (اختيارية): قائمة ثابتة + «إضافة جديد» تُحفظ ويشترك فيها كل أنواع الضريبة.
Widget bindingBasisField(
  BuildContext context,
  TextEditingController ctl,
  VoidCallback refresh,
) {
  final s = context.read<AppState>();
  const none = 'بدون';
  return AppField(
    label: 'أساس الربط (اختياري)',
    icon: 'doc',
    dropdown: true,
    value: ctl.text,
    placeholder: 'اختر أساس الربط',
    onTap: () async {
      final names = [...kBindingBases, ...s.bindingBases];
      if (ctl.text.isNotEmpty && !names.contains(ctl.text)) names.add(ctl.text);
      final r = await pickFromList(
        context,
        title: 'أساس الربط',
        options: [none, ...names],
        selected: ctl.text.isEmpty ? none : ctl.text,
        addLabel: 'إضافة جديد',
      );
      if (r == null || !context.mounted) return;
      if (r == '__add__') {
        final n = await askText(
          context,
          title: 'أساس ربط جديد',
          label: 'اسم أساس الربط',
        );
        if (n == null || n.trim().isEmpty) return;
        await s.addBindingBasis(n);
        ctl.text = n.trim();
      } else {
        ctl.text = r == none ? '' : r;
      }
      refresh();
    },
  );
}

/// تعديل بيانات نوع الضريبة: آخر فحص، آخر ربط، أساس الربط، ساب أو ورقي، الوعاء، رقم الأعمال، ملاحظات.
Future<void> editTaxType(
  BuildContext context,
  OfficeFile f,
  TaxTypeEntry t,
) async {
  final s = context.read<AppState>();
  final exam = TextEditingController(text: t.lastExamYear);
  final acc = TextEditingController(text: t.lastAccountingYear);
  final basis = TextEditingController(text: t.bindingBasis);
  final base = TextEditingController(text: t.base);
  final turnover = TextEditingController(text: t.turnover);
  final taxAmt = TextEditingController(text: t.tax);
  final notes = TextEditingController(text: t.notes);
  var sap = t.sap;
  await showAppSheet(
    context,
    title: t.name,
    sub: 'ملف ${f.codeLabel} · ${f.title}',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppField(
                      label: 'آخر فحص',
                      controller: exam,
                      keyboard: TextInputType.number,
                      digitsOnly: true,
                      maxLength: 4,
                      ltr: true,
                      mic: false,
                      compact: true,
                    ),
                  ),
                  const Gap(8),
                  Expanded(
                    child: AppField(
                      label: 'آخر ربط',
                      controller: acc,
                      keyboard: TextInputType.number,
                      digitsOnly: true,
                      maxLength: 4,
                      ltr: true,
                      mic: false,
                      compact: true,
                    ),
                  ),
                ],
              ),
              const Gap(10),
              bindingBasisField(c, basis, () => set(() {})),
              const Gap(10),
              Text(
                'طريقة الفحص',
                style: txt(FS.meta, p.ink, w: FontWeight.w600),
              ),
              const Gap(6),
              Seg(
                options: f.combined ? const ['ساب', 'ورقي'] : const ['ورقي'],
                selected: (sap && f.combined) ? 'ساب' : 'ورقي',
                onChanged: (v) => set(() => sap = v == 'ساب'),
              ),
              if (!f.combined)
                Text('غير المدمجة: الفحص ورقي فقط', style: txt(FS.cap, p.mut)),
              const Gap(10),
              AppField(
                label: 'الوعاء',
                controller: base,
                compact: true,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
              ),
              if (t.name == 'أرباح تجارية') ...[
                const Gap(10),
                AppField(
                  label: 'رقم الأعمال (اختياري)',
                  controller: turnover,
                  compact: true,
                  keyboard: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ],
              const Gap(10),
              AppField(
                label: 'الضريبة (بالجنيه)',
                controller: taxAmt,
                compact: true,
                keyboard: TextInputType.number,
                ltr: true,
              ),
              const Gap(10),
              AppField(
                label: 'ملاحظات',
                controller: notes,
                multiline: true,
                minLines: 2,
                compact: true,
              ),
            ],
          );
        },
      ),
      Row(
        children: [
          Expanded(
            child: PBtn(
              'حفظ',
              icon: 'check',
              onTap: () async {
                if (exam.text.trim().isNotEmpty && !validYear(exam.text))
                  return toast(c, 'آخر فحص: اكتب سنة من 4 أرقام، مثل 2021');
                if (acc.text.trim().isNotEmpty && !validYear(acc.text))
                  return toast(c, 'آخر ربط: اكتب سنة من 4 أرقام، مثل 2023');
                t
                  ..lastExamYear = exam.text.trim()
                  ..lastAccountingYear = acc.text.trim()
                  ..bindingBasis = basis.text.trim()
                  ..sap = sap && f.combined
                  ..base = base.text.trim()
                  ..turnover = turnover.text.trim()
                  ..tax = taxAmt.text.trim()
                  ..notes = notes.text.trim();
                await s.saveFile(f);
                if (c.mounted) popSelf(c);
              },
            ),
          ),
          const Gap(8),
          Expanded(
            child: OBtn(
              'حذف النوع',
              color: AppPalette.of(c).red,
              onTap: () async {
                if (await confirm(
                  c,
                  'حذف ${t.name} من الملف؟',
                  'يُحذف النوع من الملف وتختفي إقراراته ومواعيدها. النماذج المسجلة عليه تبقى.',
                  yes: 'حذف',
                  who: kWhoAll,
                  undo: 'نعم: بإضافة النوع مرة أخرى للملف',
                  danger: true,
                )) {
                  f.taxTypes.remove(t);
                  await s.saveFile(f);
                  if (c.mounted) popSelf(c);
                }
              },
            ),
          ),
        ],
      ),
    ],
  );
}

/// أنواع الضريبة في الملف (تاجات).
class TaxTagsScreen extends StatefulWidget implements EntryScreen {
  const TaxTagsScreen({super.key, required this.fileId});
  final String fileId;
  @override
  State<TaxTagsScreen> createState() => _TaxTagsScreenState();
}

class _TaxTagsScreenState extends State<TaxTagsScreen> {
  late Set<String> on;
  late Set<String> original;
  final extra = <String>[];

  @override
  void initState() {
    super.initState();
    final f = context.read<AppState>().file(widget.fileId)!;
    original = f.typeNames.toSet();
    on = {...original};
    extra.addAll(original.where((t) => !kTaxTypes.contains(t)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(widget.fileId)!;
    Widget box(String t) {
      final sel = on.contains(t);
      final isNew = sel && !original.contains(t);
      return Material(
        color: sel ? p.golds : p.surf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: sel ? p.gold : p.line, width: sel ? 1.5 : 1),
        ),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => sel ? on.remove(t) : on.add(t)),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: sel ? p.gold : null,
                      borderRadius: BorderRadius.circular(6),
                      border: sel
                          ? null
                          : Border.all(
                              color: const Color(0xFFB8B8B2),
                              width: 1.5,
                            ),
                    ),
                    alignment: Alignment.center,
                    child: sel
                        ? const AppIcon(
                            'check',
                            color: Colors.white,
                            size: 14,
                            weight: 2.6,
                          )
                        : null,
                  ),
                  const Gap(8),
                  Expanded(
                    child: Text(
                      t,
                      style: txt(
                        FS.body,
                        sel ? p.goldt : p.ink,
                        w: sel ? FontWeight.w600 : FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isNew)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.ch,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'جديد',
                        style: txt(10, p.gold, w: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final all = [...kTaxTypes, ...extra];
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(
            title: 'أنواع الضريبة في الملف',
            sub: 'تُضاف لكل ملف حسب نشاطه',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              f.title,
                              style: txt(13.5, p.onch, w: FontWeight.w600),
                            ),
                          ),
                          Text(
                            'ملف ${f.codeLabel} · ${on.length} ${on.length == 1 ? 'نوع' : 'أنواع'}',
                            style: txt(FS.cap, p.onch2),
                          ),
                        ],
                      ),
                      const Gap(8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final t in all.where(on.contains)) TaxTag(t),
                        ],
                      ),
                    ],
                  ),
                ),
                const Gap(14),
                SectionTitle(
                  'إضافة نوع ضريبة · ملف ${f.codeLabel}',
                  size: FS.sub,
                ),
                const Gap(10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.4,
                  children: [for (final t in all) box(t)],
                ),
                const Gap(8),
                DashedButton(
                  text: 'نوع آخر باسم حر',
                  height: 44,
                  onTap: () async {
                    final n = await askText(
                      context,
                      title: 'نوع ضريبة باسم حر',
                      label: 'اسم النوع',
                    );
                    if (n != null && !all.contains(n))
                      setState(() {
                        extra.add(n);
                        on.add(n);
                      });
                  },
                ),
                const Gap(12),
                NoteBox(
                  icon: 'doc',
                  bg: p.surf,
                  fg: p.mut,
                  border: p.line,
                  text: 'كل نوع له نفس الخانات: آخر فحص، آخر ربط، أساس الربط، ساب أو ورقي، الوعاء، ملاحظات. التصرفات العقارية بدون مواعيد إقرارات حالياً، وأي نوع آخر يُضاف باسم حر.',
                ),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'حفظ الأنواع',
                icon: 'check',
                onTap: () async {
                  final kept = f.taxTypes
                      .where((t) => on.contains(t.name))
                      .toList();
                  for (final n in all.where(on.contains)) {
                    if (!kept.any((t) => t.name == n))
                      kept.add(TaxTypeEntry(name: n, sap: f.combined));
                  }
                  f.taxTypes = kept;
                  await s.saveFile(f);
                  if (context.mounted) popSelf(context);
                },
              ),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// خانة المأمورية: قائمة من دليل المأموريات بالإسكندرية + «إضافة جديد» باسم حر،
/// ولخانتي الدخل والقيمة المضافة خيار «لا يوجد» (قرار 2026-12-19 00:38).
Widget _officeField(
  BuildContext context,
  TextEditingController ctl,
  TaxOfficeKind kind,
  String label,
  String? hint,
  VoidCallback refresh, {
  String? error,
}) {
  final s = context.read<AppState>();
  return AppField(
    label: label,
    icon: 'map',
    dropdown: true,
    value: ctl.text,
    hint: hint,
    error: error,
    placeholder: 'اختر المأمورية',
    onTap: () async {
      final names = s.officesOf(kind).map((o) => o.name).toList();
      if (ctl.text.isNotEmpty &&
          ctl.text != kNoOffice &&
          !names.contains(ctl.text))
        names.add(ctl.text);
      final opts = [if (kind != TaxOfficeKind.combined) kNoOffice, ...names];
      final r = await pickFromList(
        context,
        title: label,
        options: opts,
        selected: ctl.text,
        addLabel: 'إضافة جديد',
      );
      if (r == null || !context.mounted) return;
      if (r == '__add__') {
        final n = await askText(
          context,
          title: 'مأمورية جديدة',
          label: 'اسم المأمورية',
        );
        if (n == null || n.trim().isEmpty) return;
        await s.addOfficeName(n, kind);
        ctl.text = n.trim();
      } else {
        ctl.text = r;
      }
      refresh();
    },
  );
}

/// ممول مسجل بنفس الرقم أو الاسم (1.26): يظهر أثناء الكتابة في «ملف جديد» و«تعديل بيانات الملف»
/// حتى لا يُفتح ملف مكرر، ومنه يُفتح الملف الموجود. لا يملأ شيئاً.
class ExistingFileHint extends StatelessWidget {
  const ExistingFileHint({super.key, required this.controller, this.excludeId, this.byReg = false});
  final TextEditingController controller;
  final String? excludeId;
  final bool byReg;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (_, v, _) {
        final hits = context.read<AppState>().taxpayerMatches(v.text, byReg: byReg, excludeId: excludeId, limit: 3);
        if (hits.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                byReg ? 'رقم مسجل في ملف موجود بالفعل، فلا داعي لملف جديد:' : 'ممول مسجل باسم مشابه، تأكد أنه ليس نفس الملف:',
                style: txt(FS.cap, p.goldt, w: FontWeight.w600),
              ),
              const Gap(4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in hits)
                    ActionChip(
                      mouseCursor: WidgetStateMouseCursor.clickable,
                      label: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(child: Text('${f.title} · ${f.regNo.isEmpty ? f.codeLabel : f.regNo}', style: txt(FS.cap, p.ink, w: FontWeight.w600))),
                        Law6Badge(f.id, padding: const EdgeInsetsDirectional.only(start: 6)),
                      ]),
                      backgroundColor: p.golds,
                      side: BorderSide(color: p.line),
                      onPressed: () => push(context, FileScreen(fileId: f.id)),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// مسودة بيانات الملف الضريبي، مشتركة بين «ملف جديد» و«تعديل بيانات الملف».
class TaxFileDraft {
  TaxFileDraft(this.f) {
    title = TextEditingController(text: f.title);
    cr = TextEditingController(text: f.commercialRegister);
    reg = TextEditingController(text: f.regNo);
    mam = TextEditingController(text: f.mamuriya);
    mamIn = TextEditingController(text: f.mamuriyaIncome);
    mamVat = TextEditingController(text: f.mamuriyaVat);
    summary = TextEditingController(text: f.summary);
    notes = TextEditingController(text: f.notes);
    activity = TextEditingController(text: f.activity);
    address = TextEditingController(text: f.address);
    law6Turnover = TextEditingController(text: f.law6Turnover);
    fileNo = [for (final x in f.fileNo) TextEditingController(text: x)];
    for (final t in f.taxTypes) {
      _typeCtl(t);
    }
  }
  final OfficeFile f;
  late final TextEditingController title,
      cr,
      reg,
      mam,
      mamIn,
      mamVat,
      summary,
      notes,
      activity,
      address,
      law6Turnover;
  late final List<TextEditingController> fileNo;
  final typeCtl =
      <
        String,
        List<TextEditingController>
      >{}; // فحص، ربط، وعاء، رقم أعمال، أساس الربط، الضريبة

  List<TextEditingController> _typeCtl(TaxTypeEntry t) => typeCtl.putIfAbsent(
    t.name,
    () => [
      TextEditingController(text: t.lastExamYear),
      TextEditingController(text: t.lastAccountingYear),
      TextEditingController(text: t.base),
      TextEditingController(text: t.turnover),
      TextEditingController(text: t.bindingBasis),
      TextEditingController(text: t.tax),
    ],
  );

  void toggleType(String name) {
    final i = f.taxTypes.indexWhere((t) => t.name == name);
    if (i >= 0) {
      f.taxTypes.removeAt(i);
    } else {
      final t = TaxTypeEntry(name: name, sap: f.combined);
      f.taxTypes.add(t);
      _typeCtl(t);
    }
  }

  /// يتحقق من الخانات بترتيب ظهورها، ويكتب سبب كل خطأ والمطلوب.
  void validate(
    FormCheck fc, {
    bool requireTitle = true,
    bool requireTypes = false,
  }) {
    if (requireTitle && title.text.trim().isEmpty)
      fc.add('title', 'اسم الممول إلزامي: اكتب الاسم كما في البطاقة الضريبية');
    final parts = fileNo.map((c) => c.text.trim()).toList();
    if (parts.any((x) => x.isNotEmpty) && parts.any((x) => x.isEmpty))
      fc.add(
        'fileNo',
        'رقم الملف الضريبي ناقص: املأ المربعات الخمسة كلها، أو اتركها كلها فارغة',
      );
    final r = reg.text.trim();
    if (r.isNotEmpty && r.length != 9)
      fc.add(
        'reg',
        'رقم التسجيل الضريبي 9 أرقام بالضبط، والمكتوب ${r.length} ${r.length <= 10 && r.length > 2 ? 'أرقام' : 'رقماً'}',
      );
    if (!f.combined && mamIn.text == kNoOffice && mamVat.text == kNoOffice)
      fc.add(
        'mam',
        'المأمورية: اختر مأمورية الدخل أو مأمورية القيمة المضافة أو كلتيهما، ولا يصح «لا يوجد» في الاثنتين',
      );
    if (requireTypes && f.taxTypes.isEmpty)
      fc.add('types', 'اختر نوع ضريبة واحداً على الأقل (مثل أرباح تجارية)');
    for (final t in f.taxTypes) {
      final c = typeCtl[t.name];
      if (c == null) continue;
      if (c[0].text.trim().isNotEmpty && !validYear(c[0].text))
        fc.add(
          'exam-${t.name}',
          'آخر فحص لـ${t.name}: اكتب سنة من 4 أرقام، مثل 2021',
        );
      if (c[1].text.trim().isNotEmpty && !validYear(c[1].text))
        fc.add(
          'acc-${t.name}',
          'آخر ربط لـ${t.name}: اكتب سنة من 4 أرقام، مثل 2023',
        );
    }
  }

  /// يكتب الخانات في الملف (بعد التحقق).
  void apply() {
    final r = reg.text.trim();
    f
      ..title = title.text.trim().isEmpty ? f.title : title.text.trim()
      ..commercialRegister = cr.text.trim()
      ..regNo = r
      ..fileNo = fileNo.map((c) => c.text.trim()).toList()
      ..mamuriya = mam.text.trim()
      ..mamuriyaIncome = mamIn.text.trim()
      ..mamuriyaVat = mamVat.text.trim()
      ..summary = summary.text.trim()
      ..notes = notes.text.trim()
      ..activity = activity.text.trim()
      ..address = address.text.trim()
      ..law6Turnover = law6Turnover.text.trim();
    for (final t in f.taxTypes) {
      final c = typeCtl[t.name];
      if (c != null) {
        t
          ..lastExamYear = c[0].text.trim()
          ..lastAccountingYear = c[1].text.trim()
          ..base = c[2].text.trim()
          ..turnover = c[3].text.trim()
          ..bindingBasis = c[4].text.trim()
          ..tax = c[5].text.trim();
      }
      if (!f.combined) t.sap = false;
    }
  }
}

/// خانات الملف الضريبي كلها (حسب ما اتفق عليه): الكيان، رقم الملف الضريبي (5 مربعات)، التسجيل (9 أرقام)،
/// النشاط، العنوان، السجل التجاري، بداية السنة المالية، المأمورية، أنواع الضريبة، النبذة.
class TaxFileFields extends StatelessWidget {
  const TaxFileFields({
    super.key,
    required this.d,
    required this.refresh,
    required this.fc,
    this.showTitle = true,
    this.showTypes = false,
  });
  final TaxFileDraft d;
  final FormCheck fc;
  final VoidCallback refresh;
  final bool showTitle;
  final bool showTypes;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final f = d.f;
    Widget label(String t, [String? side]) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(t, style: txt(FS.meta, p.ink, w: FontWeight.w600)),
          ),
          if (side != null) Text(side, style: txt(FS.cap, p.mut)),
        ],
      ),
    );
    final allTypes = [
      ...kTaxTypes,
      ...f.typeNames.where((t) => !kTaxTypes.contains(t)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) ...[
          fc.wrap(
            'title',
            AppField(
              label: 'اسم الممول',
              controller: d.title,
              icon: 'users',
              required: true,
              error: fc.err('title'),
            ),
          ),
          ExistingFileHint(controller: d.title, excludeId: f.id),
          const Gap(12),
        ],
        label('الكيان'),
        Seg(
          options: const ['شخص طبيعي (فردي)', 'شخص اعتباري'],
          selected: f.isLegalEntity ? 'شخص اعتباري' : 'شخص طبيعي (فردي)',
          onChanged: (v) {
            f.isLegalEntity = v == 'شخص اعتباري';
            refresh();
          },
        ),
        const Gap(12),
        label('القانون الخاضع له الممول'),
        Seg(
          options: const [kLaw91Label, kLaw6Label],
          selected: f.law6 && f.law6End == null ? kLaw6Label : kLaw91Label,
          onChanged: (v) {
            // ملف عاد لـ91 بعد العدول يحتفظ بتاريخه؛ اختيار ق6 يلغي العدول.
            if (v == kLaw6Label) {
              f
                ..law6 = true
                ..law6End = null;
            } else if (f.law6End == null) {
              f.law6 = false;
            }
            refresh();
          },
        ),
        if (f.law6 && f.law6End != null) ...[
          const Gap(12),
          AppField(
            label: 'تاريخ العودة للقانون 91 (بعد قبول العدول)',
            dropdown: true,
            value: dmy(f.law6End!),
            onTap: () async {
              final r = await pickDate(context, initial: f.law6End!);
              if (r != null) {
                f.law6End = r;
                refresh();
              }
            },
          ),
        ],
        if (f.law6 && f.law6End == null) ...[
          const Gap(8),
          AppField(
            label: 'تاريخ طلب الاستفادة (اختياري)',
            icon: 'cal',
            dropdown: true,
            value: f.law6Date == null ? '' : dmy(f.law6Date!),
            placeholder: 'اختر التاريخ',
            onTap: () async {
              final r = await pickDate(context, initial: f.law6Date ?? today(), first: kLaw6Start);
              if (r != null) {
                f.law6Date = r;
                refresh();
              }
            },
          ),
          if (f.law6Date != null) ...[
            const Gap(4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LinkText(
                'مسح التاريخ',
                onTap: () {
                  f.law6Date = null;
                  refresh();
                },
              ),
            ),
          ],
          const Gap(4),
          Text(
            'لو تُرك فارغاً يُؤخذ تاريخ نموذج 10/1 المحفوظ في الملف إن وُجد',
            style: txt(FS.cap, p.mut),
          ),
          const Gap(12),
          label('حالة طلب الاستفادة', 'المواعيد تتغير بعد القبول'),
          Seg(
            options: [for (final x in kLaw6Statuses) ReqStatus.label(x)],
            selected: ReqStatus.label(law6StatusOf(f, context.read<AppState>().requests)),
            onChanged: (v) {
              f.law6Status = kLaw6Statuses.firstWhere((x) => ReqStatus.label(x) == v);
              refresh();
            },
          ),
          const Gap(12),
          AppField(
            label: 'حجم الأعمال بالجنيه (لحساب السعر)',
            controller: d.law6Turnover,
            keyboard: TextInputType.number,
            ltr: true,
            mic: false,
          ),
          const Gap(12),
          AppField(
            label: 'مصدر حجم الأعمال (م2)',
            dropdown: true,
            value: f.law6Basis,
            placeholder: 'اختر المعيار',
            onTap: () async {
              final r = await pickFromList(context, title: 'مصدر حجم الأعمال', options: kLaw6Basis, selected: f.law6Basis);
              if (r != null) {
                f.law6Basis = r;
                refresh();
              }
            },
          ),
          const Gap(12),
          AppField(
            label: 'أول فترة ربع سنوية',
            dropdown: true,
            value: f.law6Start == null ? kAutoQuarter : quarterLabel(f.law6Start!),
            onTap: () async {
              final quarters = [
                for (var y = 2025; y <= today().year + 1; y++)
                  for (var m = 1; m <= 10; m += 3) DateTime(y, m),
              ];
              final r = await pickFromList(
                context,
                title: 'أول فترة ربع سنوية',
                options: [kAutoQuarter, ...quarters.map(quarterLabel)],
                selected: f.law6Start == null ? kAutoQuarter : quarterLabel(f.law6Start!),
              );
              if (r != null) {
                f.law6Start = r == kAutoQuarter ? null : quarters.firstWhere((q) => quarterLabel(q) == r);
                refresh();
              }
            },
          ),
        ],
        const Gap(12),
        fc.wrap('fileNo', label('رقم الملف الضريبي')),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const Gap(6),
                Expanded(
                  child: TextField(
                    controller: d.fileNo[i],
                    onChanged: (_) => FieldEdited().dispatch(context),
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    textInputAction: i < 4
                        ? TextInputAction.next
                        : TextInputAction.done,
                    style: txt(FS.h2, p.ink, w: FontWeight.w600),
                    cursorColor: p.goldt,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: p.surf,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color:
                              fc.err('fileNo') != null &&
                                  d.fileNo[i].text.trim().isEmpty
                              ? p.red
                              : p.line,
                          width:
                              fc.err('fileNo') != null &&
                                  d.fileNo[i].text.trim().isEmpty
                              ? 1.5
                              : 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.gold, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (fc.err('fileNo') != null) ...[
          const Gap(4),
          Text(
            fc.err('fileNo')!,
            style: txt(FS.cap, p.red, w: FontWeight.w600),
          ),
        ],
        const Gap(4),
        Text(
          '5 خانات أرقام فقط، تُملأ من اليسار إلى اليمين',
          style: txt(FS.cap, p.mut),
        ),
        const Gap(12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: fc.wrap(
                'reg',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppField(
                      label: 'رقم التسجيل الضريبي',
                      controller: d.reg,
                      keyboard: TextInputType.number,
                      digitsOnly: true,
                      maxLength: 9,
                      ltr: true,
                      mic: false,
                      error: fc.err('reg'),
                    ),
                    ExistingFileHint(controller: d.reg, excludeId: f.id, byReg: true),
                  ],
                ),
              ),
            ),
            const Gap(8),
            Expanded(
              child: AppField(
                label: 'بداية السنة المالية',
                icon: 'cal',
                dropdown: true,
                value: '${f.fyStartDay} ${kMonths[f.fyStartMonth - 1]}',
                onTap: () async {
                  final r = await pickDate(
                    context,
                    initial: DateTime(
                      today().year,
                      f.fyStartMonth,
                      f.fyStartDay,
                    ),
                    help: 'بداية السنة المالية (اليوم والشهر)',
                  );
                  if (r != null) {
                    f.fyStartDay = r.day;
                    f.fyStartMonth = r.month;
                    refresh();
                  }
                },
              ),
            ),
          ],
        ),
        const Gap(4),
        Text(
          'التسجيل 9 أرقام فقط، ويظهر في العرض 3 مربعات',
          style: txt(FS.cap, p.mut),
        ),
        const Gap(12),
        AppField(label: 'النشاط', controller: d.activity, icon: 'brief'),
        const Gap(12),
        AppField(label: 'العنوان', controller: d.address, icon: 'pin'),
        const Gap(12),
        AppField(
          label: 'السجل التجاري',
          controller: d.cr,
          icon: 'doc',
          ltr: true,
        ),
        const Gap(12),
        label(
          'نوع المأمورية',
          f.combined ? 'المدمجة: ساب أو ورقي' : 'غير المدمجة: الفحص ورقي فقط',
        ),
        Seg(
          options: const ['مدمجة', 'غير مدمجة'],
          selected: f.combined ? 'مدمجة' : 'غير مدمجة',
          onChanged: (v) {
            f.combined = v == 'مدمجة';
            refresh();
          },
        ),
        const Gap(12),
        if (f.combined)
          _officeField(
            context,
            d.mam,
            TaxOfficeKind.combined,
            'المأمورية',
            'تحاسب الدخل والقيمة المضافة وكل أنواع الضريبة',
            refresh,
          )
        else ...[
          fc.wrap(
            'mam',
            _officeField(
              context,
              d.mamIn,
              TaxOfficeKind.income,
              'مأمورية ضرائب الدخل',
              null,
              refresh,
              error: fc.err('mam'),
            ),
          ),
          const Gap(12),
          _officeField(
            context,
            d.mamVat,
            TaxOfficeKind.vat,
            'مأمورية ضرائب القيمة المضافة',
            'اختر الاثنتين أو إحداهما، و«لا يوجد» للنوع غير المسجل',
            refresh,
          ),
        ],
        const Gap(12),
        if (showTypes) ...[
          const Gap(16),
          fc.wrap('types', label('أنواع الضريبة', 'اختر نوعاً أو أكثر')),
          if (fc.err('types') != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                fc.err('types')!,
                style: txt(FS.cap, p.red, w: FontWeight.w600),
              ),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in allTypes)
                _TypeChip(
                  text: t,
                  on: f.typeNames.contains(t),
                  onTap: () {
                    d.toggleType(t);
                    refresh();
                  },
                ),
              DashTag(
                '+ نوع آخر',
                onTap: () async {
                  final n = await askText(
                    context,
                    title: 'نوع ضريبة باسم حر',
                    label: 'اسم النوع',
                  );
                  if (n != null && !f.typeNames.contains(n)) {
                    d.toggleType(n);
                    refresh();
                  }
                },
              ),
            ],
          ),
          for (final t in f.taxTypes) ...[
            const Gap(10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surf,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t.name, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                  const Gap(8),
                  Row(
                    children: [
                      Expanded(
                        child: fc.wrap(
                          'exam-${t.name}',
                          AppField(
                            label: 'آخر فحص',
                            controller: d.typeCtl[t.name]![0],
                            keyboard: TextInputType.number,
                            digitsOnly: true,
                            maxLength: 4,
                            ltr: true,
                            mic: false,
                            compact: true,
                            error: fc.err('exam-${t.name}'),
                          ),
                        ),
                      ),
                      const Gap(8),
                      Expanded(
                        child: fc.wrap(
                          'acc-${t.name}',
                          AppField(
                            label: 'آخر ربط',
                            controller: d.typeCtl[t.name]![1],
                            keyboard: TextInputType.number,
                            digitsOnly: true,
                            maxLength: 4,
                            ltr: true,
                            mic: false,
                            compact: true,
                            error: fc.err('acc-${t.name}'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(8),
                  bindingBasisField(context, d.typeCtl[t.name]![4], refresh),
                  const Gap(8),
                  Seg(
                    options: f.combined
                        ? const ['ساب', 'ورقي']
                        : const ['ورقي'],
                    selected: (t.sap && f.combined) ? 'ساب' : 'ورقي',
                    onChanged: (v) {
                      t.sap = v == 'ساب';
                      refresh();
                    },
                  ),
                  const Gap(8),
                  AppField(
                    label: 'الوعاء',
                    controller: d.typeCtl[t.name]![2],
                    compact: true,
                    keyboard: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  if (t.name == 'أرباح تجارية') ...[
                    const Gap(8),
                    AppField(
                      label: 'رقم الأعمال (اختياري)',
                      controller: d.typeCtl[t.name]![3],
                      compact: true,
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ],
                  const Gap(8),
                  AppField(
                    label: 'الضريبة (بالجنيه)',
                    controller: d.typeCtl[t.name]![5],
                    compact: true,
                    keyboard: TextInputType.number,
                    ltr: true,
                  ),
                ],
              ),
            ),
          ],
        ],
        const Gap(12),
        AppField(
          label: 'نبذة',
          controller: d.summary,
          multiline: true,
          minLines: 2,
        ),
        const Gap(12),
        AppField(
          label: 'ملاحظات (اختياري)',
          controller: d.notes,
          multiline: true,
          minLines: 2,
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.text, required this.on, required this.onTap});
  final String text;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: on ? p.golds : p.surf,
      shape: StadiumBorder(
        side: BorderSide(color: on ? p.gold : p.line, width: on ? 1.5 : 1),
      ),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on) ...[
                AppIcon('check', color: p.goldt, size: 14, weight: 2.4),
                const Gap(4),
              ],
              Text(
                text,
                style: txt(
                  FS.body,
                  on ? p.goldt : p.ink,
                  w: on ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تعديل بيانات الملف الضريبي.
class TaxFileEditScreen extends StatefulWidget implements EntryScreen {
  const TaxFileEditScreen({super.key, required this.fileId});
  final String fileId;
  @override
  State<TaxFileEditScreen> createState() => _TaxFileEditScreenState();
}

class _TaxFileEditScreenState extends State<TaxFileEditScreen> {
  late TaxFileDraft d;
  final fc = FormCheck();

  @override
  void initState() {
    super.initState();
    d = TaxFileDraft(
      OfficeFile.fromMap(context.read<AppState>().file(widget.fileId)!.toMap()),
    );
  }

  Future<void> _save() async {
    fc.clear();
    d.validate(fc);
    setState(() {});
    if (!fc.report(context)) return;
    d.apply();
    final s = context.read<AppState>();
    final orig = s.file(widget.fileId)!;
    s.files[s.files.indexOf(orig)] = d.f;
    await s.saveFile(d.f);
    if (mounted) popSelf(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    context.watch<AppState>();
    final f = d.f;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'بيانات الملف الضريبي',
            sub: '${f.title} · كود ${f.codeLabel}',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TaxFileFields(d: d, fc: fc, refresh: () => setState(() {})),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn('حفظ', icon: 'check', onTap: _save),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegalFileView extends StatelessWidget {
  const _LegalFileView({required this.f});
  final OfficeFile f;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final defs = legalFieldDefs(f.legalType);
    final docs = s.attachmentsOf(f.id).length;
    String show(LegalFieldDef d) {
      final v = f.legalFields[d.name] ?? '';
      if (d.kind == LegalKind.date) {
        final dt = DateTime.tryParse(v);
        return dt == null ? v : wdmy(dt);
      }
      return v;
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: f.title,
            sub:
                'كود ${f.codeLabel} · ${legalGroupOf(f.legalType)} · ${f.legalType}',
            titleLines: 3,
            right: _fileActions(context, s, f),
            extra: _tagsRow(
              tags: [
                TaxTag(f.legalType),
                if (f.confidential) const TaxTag('سري'),
                if (f.archived) const TaxTag('مؤرشف · للعرض فقط'),
              ],
              edit: f.archived || !s.can('legalFiles.edit')
                  ? null
                  : DashTag(
                      'تعديل',
                      solid: true,
                      onTap: () =>
                          pushFull(context, NewFileScreen(editFileId: f.id)),
                    ),
            ),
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
                      Wrap(
                        runSpacing: 10,
                        children: [
                          for (final d in defs)
                            SizedBox(
                              width:
                                  (MediaQuery.sizeOf(context).width - 56) / 2,
                              child: Kv(d.name, show(d)),
                            ),
                        ],
                      ),
                      const Gap(10),
                      Divider(color: p.line, height: 1),
                      const Gap(8),
                      InkWell(
                        mouseCursor: WidgetStateMouseCursor.clickable,
                        onTap: () => _clientsSheet(context, s, f),
                        child: Row(
                          children: [
                            AppIcon('users', color: p.mut, size: 16),
                            const Gap(6),
                            Expanded(
                              child: Text(
                                s.clientNames(f).isEmpty
                                    ? 'بدون عميل مرتبط'
                                    : s.clientNames(f),
                                style: txt(FS.meta, p.ink, w: FontWeight.w600),
                              ),
                            ),
                            AppIcon('chev', color: p.mut, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (f.notes.isNotEmpty) ...[
                  const Gap(12),
                  const SectionTitle('ملاحظات', size: FS.sub),
                  const Gap(6),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Text(f.notes, style: txt(13.5, p.ink, height: 1.7)),
                  ),
                ],
                const Gap(12),
                const SectionTitle('المهام على الملف', size: FS.sub),
                const Gap(6),
                ...[
                  for (final t in s.tasks.where((t) => t.fileId == f.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TaskMiniTile(task: t),
                    ),
                ],
                if (!s.tasks.any((t) => t.fileId == f.id))
                  const EmptyState(
                    text: 'لا توجد مهام على هذا الملف',
                    icon: 'assign',
                  ),
              ],
            ),
          ),
          BottomActions(
            children: [
              TileBtn(
                'المستندات',
                icon: 'doc',
                count: docs,
                onTap: () => push(context, DocsScreen(fileId: f.id)),
              ),
              TileBtn(
                'الخط الزمني',
                icon: 'timeline',
                onTap: () => push(context, TimelineScreen(fileId: f.id)),
              ),
              TileBtn(
                'تعديل البيانات',
                icon: 'edit',
                onTap: () => pushFull(context, NewFileScreen(editFileId: f.id)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
