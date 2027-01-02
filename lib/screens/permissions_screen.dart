import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/permissions.dart';
import '../logic/dates.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import '../widgets/secure_delete.dart' show kWhoAll;

/// عدد الصلاحيات «X من Y». [manager]: مدير المكتب، وله بند «إدارة الأعضاء» زيادة.
String permsCountText(int n, {bool manager = false}) =>
    '$n من ${permsTotalFor(manager: manager)} صلاحية';

/// جدول الصلاحيات: مجموعات، وفي كل بند مربعات صغيرة (عرض، إضافة، تعديل، حذف...).
/// [onChanged] = null يعني للعرض فقط.
class PermGrid extends StatelessWidget {
  const PermGrid({
    super.key,
    required this.value,
    this.onChanged,
    this.manager = false,
    this.locked = const {},
  });
  final Set<String> value;
  final ValueChanged<Set<String>>? onChanged;

  /// 1.43: مدير المكتب، فيظهر له بند «إدارة الأعضاء».
  final bool manager;

  /// 1.43: صلاحيات لا يملكها مدير المكتب نفسه، فلا يمنحها ولا يسحبها (تظهر بلا ضغط).
  final Set<String> locked;

  void _toggle(String key) {
    final next = {...value};
    final sec = key.split('.').first;
    final ps = permSection(sec)!;
    if (next.contains(key)) {
      next.remove(key);
      // إلغاء «عرض» يلغي باقي البند.
      if (key == ps.k('view')) next.removeAll(ps.keys);
    } else {
      next.add(key);
    }
    HapticFeedback.selectionClick();
    onChanged!(normalizePerms(next));
  }

  void _toggleRow(PermSection ps) {
    final keys = ps.keys.where((k) => !locked.contains(k)).toList();
    if (keys.isEmpty) return;
    // 1.58: «حذف عضو نهائياً» لا يُفعَّل مع الصف كله، بل بالضغط عليه وحده.
    final bulk = keys.where((k) => k != kTeamDelete);
    final all = bulk.every(value.contains);
    final next = {...value};
    all ? next.removeAll(keys) : next.addAll(bulk);
    HapticFeedback.selectionClick();
    onChanged!(normalizePerms(next));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final ro = onChanged == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in kPermGroups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Text(g, style: txt(FS.meta, p.mut, w: FontWeight.w600)),
          ),
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Column(
              children: [
                for (final (i, ps) in permSectionsFor(
                  manager: manager,
                ).where((x) => x.group == g).indexed) ...[
                  if (i > 0) Divider(height: 1, color: p.line),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          onTap: ro ? null : () => _toggleRow(ps),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ps.title,
                                  key: ValueKey('perm-row-${ps.key}'),
                                  style: txt(
                                    FS.body,
                                    p.ink,
                                    w: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${ps.keys.where(value.contains).length}/${ps.actions.length}',
                                style: txt(FS.cap, p.mut),
                              ),
                            ],
                          ),
                        ),
                        const Gap(6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final a in ps.actions)
                              _PermBox(
                                key: ValueKey('perm-${ps.k(a.key)}'),
                                label: a.label,
                                on: value.contains(ps.k(a.key)),
                                onTap: ro || locked.contains(ps.k(a.key))
                                    ? null
                                    : () => _toggle(ps.k(a.key)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Gap(8),
        ],
      ],
    );
  }
}

class _PermBox extends StatelessWidget {
  const _PermBox({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final String label;
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: on ? p.ch : p.surf,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? p.gold : p.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: on ? p.gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: on ? p.gold : p.mut, width: 1.4),
                ),
                child: on
                    ? Center(child: AppIcon('check', color: p.ch, size: 12))
                    : null,
              ),
              const Gap(6),
              Text(
                label,
                style: txt(FS.meta, on ? p.gold : p.ink, w: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// محرر صلاحيات بأزرار سريعة وشريط حفظ، مشترك بين العضو وقالب الوظيفة.
class _PermEditor extends StatefulWidget {
  const _PermEditor({
    required this.title,
    required this.sub,
    required this.initial,
    required this.onSave,
    this.head,
    this.templateOf,
    this.copyFrom,
    this.extraActions = const [],
    this.who = 'العضو على هاتفه، مع المزامنة التالية',
    this.manager = false,
    this.locked = const {},
  });
  final bool manager;
  final Set<String> locked;
  final String who;
  final String title;
  final String sub;
  final Set<String> initial;
  final Future<void> Function(Set<String>) onSave;
  final Widget? head;
  final Set<String> Function()? templateOf;
  final List<Member>? copyFrom;
  final List<Widget> extraActions;
  @override
  State<_PermEditor> createState() => _PermEditorState();
}

class _PermEditorState extends State<_PermEditor> {
  late Set<String> v = {...widget.initial};
  late Set<String> saved = {...widget.initial};
  int get changes => v.difference(saved).length + saved.difference(v).length;

  /// 1.43: البنود الظاهرة لهذا العضو فقط، وما لا يملكه مدير المكتب يبقى كما كان.
  Set<String> _fit(Set<String> x) {
    final shown = {
      for (final ps in permSectionsFor(manager: widget.manager)) ...ps.keys,
    };
    return normalizePerms({
      ...x.where((k) => shown.contains(k) && !widget.locked.contains(k)),
      ...widget.initial.where(widget.locked.contains),
    });
  }

  /// الأزرار السريعة لا تمنح «حذف عضو نهائياً» ولا «أجهزة الأعضاء» ولا تسحبهما: المالك يضغط عليهما بنفسه.
  Set<String> _bulk(Set<String> x) => _fit({
    ...x.where((k) => !isOwnerGrant(k)),
    ...v.where(isOwnerGrant),
  });

  Widget _quick(String label, String icon, VoidCallback onTap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6, bottom: 6),
    child: QuickChip(label: label, icon: icon, onTap: onTap),
  );

  Future<void> _copy() async {
    final list = widget.copyFrom ?? const <Member>[];
    final r = await pickFromList(
      context,
      title: 'نسخ الصلاحيات من عضو',
      options: list.map((m) => '${m.name} · ${m.job}').toList(),
    );
    if (r == null) return;
    final m = list.firstWhere((m) => '${m.name} · ${m.job}' == r);
    setState(() => v = _bulk(effectivePerms(m)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return PopScope(
      canPop: changes == 0,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (await confirm(
              context,
              'الخروج بدون حفظ؟',
              'فيه ${changes == 1 ? 'تغيير واحد' : '$changes تغييرات'} لم تُحفظ.',
              yes: 'خروج',
            ) &&
            context.mounted) {
          setState(() => saved = {...v});
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: Column(
          children: [
            TopHeader(title: widget.title, sub: widget.sub),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  ?widget.head,
                  Wrap(
                    children: [
                      _quick(
                        'كل الصلاحيات',
                        'check',
                        () => setState(() => v = _bulk(kAllPerms.toSet())),
                      ),
                      _quick(
                        'عرض فقط',
                        'eye',
                        () => setState(
                          () => v = _fit({
                            for (final s in kPermSections)
                              if (s.hasView && !isOwnerGrant(s.k('view'))) s.k('view'),
                          }),
                        ),
                      ),
                      if (widget.templateOf != null)
                        _quick(
                          'قالب الوظيفة',
                          'brief',
                          () => setState(() => v = _bulk(widget.templateOf!())),
                        ),
                      if ((widget.copyFrom ?? const []).isNotEmpty)
                        _quick('نسخ من عضو', 'copy', _copy),
                      _quick('إلغاء الكل', 'x', () => setState(() => v = _fit({}))),
                      ...widget.extraActions,
                    ],
                  ),
                  Text(
                    'اضغط على المربع لتفعيله أو إلغائه، وعلى اسم البند لتفعيل صفه كله. أي إضافة أو تعديل أو حذف تفعّل «عرض» معها.',
                    style: txt(FS.cap, p.mut, height: 1.6),
                  ),
                  const Gap(8),
                  if (widget.locked.isNotEmpty) ...[
                    Text(
                      'المربعات التي لا تُضغط صلاحيات ليست لك، فتبقى كما هي.',
                      style: txt(FS.cap, p.mut, height: 1.6),
                    ),
                    const Gap(6),
                  ],
                  PermGrid(
                    value: v,
                    manager: widget.manager,
                    locked: widget.locked,
                    onChanged: (x) => setState(() => v = _fit(x)),
                  ),
                ],
              ),
            ),
            BottomActions(
              children: [
                PBtn(ask: false, 
                  changes == 0
                      ? 'لا تغييرات'
                      : 'حفظ · ${changes == 1 ? 'تغيير واحد' : '$changes تغييرات'}',
                  icon: 'check',
                  onTap: changes == 0
                      ? null
                      : () async {
                          // 1.36 (قراره): تنبيه بالآثار قبل تغيير الصلاحيات.
                          final add = v.difference(saved).length;
                          final rem = saved.difference(v).length;
                          if (!await confirm(
                            context,
                            'حفظ الصلاحيات؟',
                            [
                              if (add > 0) 'تُضاف ${add == 1 ? 'صلاحية واحدة' : '$add صلاحيات'}.',
                              if (rem > 0)
                                'تُسحب ${rem == 1 ? 'صلاحية واحدة' : '$rem صلاحيات'}، وما يخصها من بيانات يُمسح من الهاتف ولا يصل له بعد ذلك.',
                            ].join(' '),
                            yes: 'حفظ',
                            who: widget.who,
                            undo: 'نعم: بتعديل الصلاحيات مرة أخرى',
                          ))
                            return;
                          await widget.onSave(v);
                          if (mounted) setState(() => saved = {...v});
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// جدول صلاحيات عضو باسمه.
class MemberPermsScreen extends StatelessWidget {
  const MemberPermsScreen({super.key, required this.memberId});
  final String memberId;
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = AppPalette.of(context);
    final m = s.member(memberId);
    if (m == null || !s.canEditPermsOf(m))
      return const NoAccessScreen(title: 'الصلاحيات');
    return _PermEditor(
      title: 'صلاحيات ${m.name}',
      sub: m.job,
      initial: effectivePerms(m),
      manager: m.role == Role.manager,
      locked: s.isOwner
          ? const {}
          : kAllPerms.where((k) => !s.myPerms.contains(k)).toSet(),
      templateOf: () => s.templateOf(m.job),
      copyFrom: s.activeMembers
          .where((x) => x.id != m.id && x.role != Role.owner)
          .toList(),
      head: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          child: Row(
            children: [
              Avatar(text: m.initial, photo: m.photoPath, size: 44, bg: p.ch),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      style: txt(FS.data, p.ink, w: FontWeight.w600),
                    ),
                    Text(
                      m.role == Role.manager ? 'مدير المكتب' : m.job,
                      style: txt(FS.cap, p.mut),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      onSave: (v) => s.setMemberPerms(m, v),
    );
  }
}

/// قالب صلاحيات وظيفة (للأعضاء الجدد في هذه الوظيفة).
class TemplatePermsScreen extends StatelessWidget {
  const TemplatePermsScreen({super.key, required this.job});
  final String job;
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = AppPalette.of(context);
    final n = s.activeMembers
        .where((m) => m.job.trim() == job.trim() && s.canEditPermsOf(m))
        .length;
    return _PermEditor(
      who: 'الأعضاء الجدد في وظيفة «$job» فقط؛ الحاليون لا يتغيرون إلا بـ«تطبيق على أعضاء الوظيفة»',
      title: 'قالب $job',
      sub: 'يُطبَّق على الأعضاء الجدد في هذه الوظيفة',
      initial: s.templateOf(job),
      locked: s.isOwner
          ? const {}
          : kAllPerms.where((k) => !s.myPerms.contains(k)).toSet(),
      head: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: NoteBox(
          icon: 'info',
          text: 'تعديل القالب لا يغيّر صلاحيات الأعضاء الحاليين. لتطبيقه عليهم احفظه ثم اضغط «تطبيق على أعضاء الوظيفة».',
          bg: p.chip,
        ),
      ),
      extraActions: [
        if (n > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6, bottom: 6),
            child: QuickChip(
              icon: 'users',
              label: 'تطبيق على أعضاء الوظيفة ($n)',
              onTap: () async {
                if (await confirm(
                  context,
                  'تطبيق القالب المحفوظ على $n؟',
                  'تُستبدل صلاحيات كل أعضاء وظيفة «$job» ($n) بالقالب المحفوظ، وما لم يعد لهم يختفي من هواتفهم.',
                  yes: 'تطبيق',
                  who: 'أعضاء وظيفة «$job» على هواتفهم، مع المزامنة التالية',
                  undo: 'نعم: بتعديل صلاحياتهم مرة أخرى',
                )) {
                  await s.applyTemplateToJob(job);
                }
              },
            ),
          ),
      ],
      onSave: (v) => s.setPermTemplate(job, v),
    );
  }
}

/// لوحة التحكم في الصلاحيات (المالك ومدير المكتب).
class PermissionsPanelScreen extends StatefulWidget {
  const PermissionsPanelScreen({super.key});
  @override
  State<PermissionsPanelScreen> createState() => _PermissionsPanelScreenState();
}

class _PermissionsPanelScreenState extends State<PermissionsPanelScreen> {
  static const tabs = [
    'الأعضاء',
    'حسب البند',
    'قوالب الوظائف',
    'الملفات السرية',
  ];
  String tab = tabs.first;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = AppPalette.of(context);
    if (!s.canManage)
      return const NoAccessScreen(title: 'الصلاحيات ولوحة التحكم');
    final secret = s.files.where((f) => f.confidential).length;
    final lastLog = s.logEntries
        .where((e) => e.action.contains('صلاحيات') || e.action.contains('قالب'))
        .fold<LogEntry?>(
          null,
          (a, b) => a == null || b.at.isAfter(a.at) ? b : a,
        );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'الصلاحيات ولوحة التحكم',
            sub:
                '${membersCount(s.activeMembers.length)} · ${secret == 0 ? 'لا ملفات سرية' : (secret == 1 ? 'ملف سري واحد' : '${filesCount(secret)} سرية')}',
            extra: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (lastLog != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'آخر تعديل: ${lastLog.action} · ${s.member(lastLog.userId)?.name ?? ''}',
                      style: txt(FS.cap, p.onch2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                FilterChips(
                  options: tabs,
                  selected: tab,
                  onChanged: (t) => setState(() => tab = t),
                ),
              ],
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: tabs,
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
              builder: (c, t) => switch (t) {
                'الأعضاء' => _members(c, s),
                'حسب البند' => _byItem(c, s),
                'قوالب الوظائف' => _templates(c, s),
                _ => _secret(c, s),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _members(BuildContext context, AppState s) {
    final p = AppPalette.of(context);
    final list = s.activeMembers.toList()
      ..sort((a, b) => a.role.index.compareTo(b.role.index));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const OwnerHint(
          'لا يرى العضو إلا الأقسام المسموح له بها. وإذا ألغيت «عرض» قسم، تُزال بياناته من هاتفه عند المزامنة التالية. والملف السري لا يظهر إلا لمن تختاره.',
          managers: true,
          pad: EdgeInsets.only(bottom: 10),
        ),
        for (final m in list) ...[
          AppCard(
            onTap: s.canEditPermsOf(m)
                ? () => pushFull(context, MemberPermsScreen(memberId: m.id))
                : null,
            child: Row(
              children: [
                Avatar(
                  text: m.initial,
                  photo: m.photoPath,
                  size: 44,
                  bg: p.ch,
                  borderColor: m.role == Role.owner ? p.gold : p.ch,
                ),
                const Gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.name,
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                      Text(
                        m.role == Role.owner
                            ? 'المالك · كل الصلاحيات دائماً'
                            : '${m.job} · ${permsCountText(effectivePerms(m).length, manager: m.role == Role.manager)}',
                        style: txt(FS.cap, p.mut),
                      ),
                      const Gap(6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value:
                              effectivePerms(m).length /
                              permsTotalFor(manager: m.role != Role.staff),
                          minHeight: 5,
                          backgroundColor: p.chip,
                          color: p.gold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.canEditPermsOf(m)) ...[
                  const Gap(8),
                  AppIcon('chev', color: p.mut, size: 16),
                ],
              ],
            ),
          ),
          const Gap(10),
        ],
        if (!s.isOwner)
          NoteBox(
            icon: 'info',
            text: s.canManagePerms
                ? 'مدير المكتب يعدّل صلاحيات الأعضاء في حدود صلاحياته، وصلاحيات المديرين يعدّلها المالك.'
                : 'تعديل الصلاحيات للمالك، أو لمدير المكتب إذا منحه المالك «إدارة الصلاحيات».',
            bg: p.chip,
          ),
      ],
    );
  }

  Widget _byItem(BuildContext context, AppState s) {
    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'اختر صلاحية لترى من يملكها وتغيّرها لكل عضو.',
          style: txt(FS.cap, p.mut),
        ),
        const Gap(8),
        for (final ps in kPermSections) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ps.title, style: txt(FS.body, p.ink, w: FontWeight.w600)),
                if (ps.managerOnly)
                  Text('لمدير المكتب فقط', style: txt(FS.cap, p.mut)),
                const Gap(6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final a in ps.actions)
                      _PermBox(
                        label:
                            '${a.label} · ${_holders(s, ps).where((m) => effectivePerms(m).contains(ps.k(a.key))).length}',
                        on: false,
                        onTap: () => _whoHas(context, ps, a),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Gap(8),
        ],
      ],
    );
  }

  /// 1.43: من يظهر في البند: «إدارة الأعضاء» للمالك ومديري المكتب فقط.
  List<Member> _holders(AppState s, PermSection ps) => s.activeMembers
      .where((m) => !ps.managerOnly || m.role != Role.staff)
      .toList();

  Future<void> _whoHas(BuildContext context, PermSection ps, PermAction a) {
    final key = ps.k(a.key);
    return showAppSheet<void>(
      context,
      title: '${ps.title}: ${a.label}',
      sub: 'من يملك هذه الصلاحية',
      children: (c) => [
        StatefulBuilder(
          builder: (c, set) {
            final s = c.watch<AppState>();
            final p = AppPalette.of(c);
            return Column(
              children: [
                for (final m in _holders(s, ps))
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${m.name} · ${m.role == Role.owner ? 'المالك' : m.job}',
                          style: txt(FS.body, p.ink),
                        ),
                      ),
                      Switch(
                        value: effectivePerms(m).contains(key),
                        onChanged:
                            s.canEditPermsOf(m) &&
                                (s.isOwner || s.myPerms.contains(key))
                            ? (v) async {
                                final cur = effectivePerms(m);
                                if (v) {
                                  cur.add(key);
                                } else {
                                  cur.remove(key);
                                  if (a.key == 'view') cur.removeAll(ps.keys);
                                }
                                await s.setMemberPerms(m, cur);
                                set(() {});
                              }
                            : null,
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _templates(BuildContext context, AppState s) {
    final p = AppPalette.of(context);
    final jobs = s.jobs.where((j) => j != 'مدير المكتب').toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        NoteBox(
          icon: 'info',
          text: 'القالب يُطبَّق تلقائياً على العضو الجديد حسب وظيفته، ثم تعدّل صلاحياته كما تريد. الوظيفة الجديدة تأخذ قالب «موظف».',
          bg: p.chip,
        ),
        const Gap(10),
        for (final j in jobs) ...[
          AppCard(
            onTap: s.canManagePerms
                ? () => pushFull(context, TemplatePermsScreen(job: j))
                : null,
            child: Row(
              children: [
                AppIcon('brief', color: p.gold, size: 20),
                const Gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(j, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                      Text(
                        permsCountText(s.templateOf(j).length),
                        style: txt(FS.cap, p.mut),
                      ),
                    ],
                  ),
                ),
                AppIcon('chev', color: p.mut, size: 16),
              ],
            ),
          ),
          const Gap(8),
        ],
      ],
    );
  }

  Widget _secret(BuildContext context, AppState s) {
    final p = AppPalette.of(context);
    final list = s.files.where((f) => f.confidential).toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (list.isEmpty)
          const EmptyState(
            text:
                'لا توجد ملفات سرية.\nاجعل الملف سرياً من الثلاث نقاط داخل الملف.',
            icon: 'lock',
          ),
        for (final f in list) ...[
          AppCard(
            onTap: () => showConfidentialSheet(context, f),
            child: Row(
              children: [
                AppIcon('lock', color: p.gold, size: 20),
                const Gap(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${f.codeLabel} · ${f.title}',
                        style: txt(FS.data, p.ink, w: FontWeight.w600),
                      ),
                      Text(
                        confidentialViewersText(s, f),
                        style: txt(FS.cap, p.mut),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Gap(8),
        ],
      ],
    );
  }
}

/// «يراه: ...» للملف السري.
String confidentialViewersText(AppState s, OfficeFile f) {
  final names = s.activeMembers
      .where((m) => m.role == Role.staff && s.memberSeesFile(m, f))
      .map((m) => m.name)
      .toList();
  return names.isEmpty
      ? 'يراه المالك ومدير المكتب فقط'
      : 'يراه المالك ومدير المكتب و${names.join('، ')}';
}

/// سرية الملف: مفتاح «ملف سري» ومربعات «من يرى هذا الملف» (المالك ومدير المكتب).
Future<void> showConfidentialSheet(BuildContext context, OfficeFile f) {
  final s = context.read<AppState>();
  var on = f.confidential;
  // ملف غير سري بعد: يبدأ الاختيار بمن عنده مهمة مفتوحة عليه حتى لا تختفي مهمته عنه.
  final chosen = <String>{
    for (final m in s.activeMembers)
      if (m.role == Role.staff &&
          (f.confidential
              ? s.memberSeesFile(m, f)
              : s.openTasksOf(fileId: f.id).any((t) => t.assigneeId == m.id)))
        m.id,
  };
  return showAppSheet<void>(
    context,
    title: 'سرية الملف ${f.codeLabel}',
    sub: f.title,
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          final staff = s.activeMembers
              .where((m) => m.role == Role.staff)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AppIcon('lock', color: p.gold, size: 20),
                  const Gap(8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ملف سري',
                          style: txt(FS.data, p.ink, w: FontWeight.w600),
                        ),
                        Text(
                          'لا يظهر الملف ولا نماذجه ولا مواعيده ولا مرفقاته إلا لمن تختاره',
                          style: txt(FS.cap, p.mut),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const ValueKey('confidential-switch'),
                    value: on,
                    onChanged: (v) => set(() => on = v),
                  ),
                ],
              ),
              if (on) ...[
                const Gap(12),
                Text(
                  'من يرى هذا الملف',
                  style: txt(FS.meta, p.ink, w: FontWeight.w600),
                ),
                Text(
                  'المالك ومدير المكتب يرونه دائماً',
                  style: txt(FS.cap, p.mut),
                ),
                const Gap(6),
                if (staff.isEmpty)
                  Text('لا يوجد أعضاء آخرون', style: txt(FS.meta, p.mut)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in staff)
                      _PermBox(
                        key: ValueKey('viewer-${m.id}'),
                        label: '${m.name} · ${m.job}',
                        on: chosen.contains(m.id),
                        onTap: () => set(
                          () => chosen.contains(m.id)
                              ? chosen.remove(m.id)
                              : chosen.add(m.id),
                        ),
                      ),
                  ],
                ),
              ],
              const Gap(14),
              PBtn(ask: false, 
                'حفظ',
                icon: 'check',
                onTap: () async {
                  // 1.36 (قراره): تنبيه بالآثار قبل تغيير السرية.
                  if (on != f.confidential &&
                      !await confirm(
                        c,
                        on ? 'جعل الملف سرياً؟' : 'إلغاء سرية الملف؟',
                        on
                            ? 'الملف ${f.codeLabel} وكل ما فيه (النماذج والمستندات والطلبات والمهام) يختفي من هواتف الأعضاء الذين لا يرونه، ولا يصل لهم بعد ذلك.'
                            : 'الملف ${f.codeLabel} وكل ما فيه يظهر لكل أعضاء المكتب حسب صلاحياتهم.',
                        yes: on ? 'جعله سرياً' : 'إلغاء السرية',
                        who: kWhoAll,
                        undo: on ? 'نعم: بإلغاء السرية أو إضافة من يراه' : 'نعم: بجعله سرياً مرة أخرى',
                      ))
                    return;
                  if (!c.mounted) return;
                  popSelf(c);
                  await s.setFileConfidential(f, on, chosen);
                },
              ),
            ],
          );
        },
      ),
    ],
  );
}

/// زر صغير بأيقونة واسم (الأزرار السريعة في جدول الصلاحيات).
class QuickChip extends StatelessWidget {
  const QuickChip({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final String icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.chip,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, color: p.ink, size: 15),
              const Gap(6),
              Text(label, style: txt(FS.meta, p.ink, w: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
