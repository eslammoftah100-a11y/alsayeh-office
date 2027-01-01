import '../widgets/desktop.dart';
import '../core/platform.dart';
import 'dart:io';

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../services/export_service.dart';
import '../logic/search.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';
import 'files_screen.dart';
import 'new_file_screen.dart';
import 'v121_screens.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});
  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _q = TextEditingController();
  String _filter = 'الكل';
  static const _filters = ['الكل', 'شركات', 'أفراد', 'مكاتب محاسبة'];
  static const _titles = {'الكل': 'سجل العملاء', 'شركات': 'الشركات', 'أفراد': 'الأفراد', 'مكاتب محاسبة': 'مكاتب المحاسبة'};

  List<Client> _list(AppState s, [String? filter]) {
    final f0 = filter ?? _filter;
    final q = _q.text.trim();
    return s.clients.where((c) {
      if (f0 == 'شركات' && c.type != ClientType.company) return false;
      if (f0 == 'مكاتب محاسبة' && c.type != ClientType.accountingOffice)
        return false;
      if (f0 == 'أفراد' && c.type != ClientType.individual) return false;
      if (q.isEmpty) return true;
      return textMatches(c.name, q) ||
          c.phones.any((x) => textMatches(x, q) || digitsMatch(x, q)) ||
          textMatches(c.email, q) ||
          s
              .filesOfClient(c.id)
              .any(
                (f) =>
                    textMatches(f.title, q) ||
                    f.code == int.tryParse(q) ||
                    digitsMatch(f.regNo, q),
              );
    }).toList()..sort((a, b) {
      final t = kClientTypeOrder
          .indexOf(a.type)
          .compareTo(kClientTypeOrder.indexOf(b.type));
      return t != 0 ? t : a.name.compareTo(b.name);
    });
  }

  /// تحت الاسم: عدد ملفات العميل فقط.
  String _subtitle(AppState s, Client c) =>
      filesCountText(s.filesOfClient(c.id).length);

  /// الضغط على العميل يفتح بياناته الشخصية وقائمة ملفاته، والضغط على الملف يفتح صفحة الملف.
  Future<void> _open(BuildContext context, Client c) async =>
      openPreview(context, ClientDetailScreen(clientId: c.id), id: 'c-${c.id}');

  Widget _searchBox() => HeaderSearch(
        section: 'clients',
        controller: _q,
        hint: 'بحث بالاسم أو التليفون أو رقم الملف',
        active: _q.text.isNotEmpty,
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('clients.view'))
      return const NoAccessScreen(title: 'سجل العملاء', showBack: false);
    final list = _list(s);
    return SearchScope(query: _q.text, section: 'clients', child: Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            // الكمبيوتر: العدد بين قوسين بعد العنوان ويتبع القسم المختار.
            title: isDesktop ? '${_titles[_filter]} (${list.length})' : 'سجل العملاء',
            sub: isDesktop ? null : clientsCount(s.clients.length),
            showBack: false,
            right: [
              if (!isDesktop && s.can('export.lists'))
                HBtn(
                  icon: 'export',
                  label: 'تصدير سجل العملاء',
                  onTap: () =>
                      showExportSheet(context, clientsReport(s, list, _filter)),
                ),
              if (isDesktop && s.can('clients.add'))
                AddWord('عميل جديد', key: const Key('add-client'), onTap: () => pushFull(context, const ClientFormScreen())),
            ],
            extra: isDesktop
                ? HeaderTools(
                    section: 'clients',
                    options: _filters,
                    selected: _filter,
                    onChanged: (v) => setState(() => _filter = v),
                    controller: _q,
                    hint: 'بحث بالاسم أو التليفون أو رقم الملف',
                    onSearch: (_) => setState(() {}),
                    exportLabel: 'تصدير سجل العملاء',
                    onExport: s.can('export.lists') ? () => showExportSheet(context, clientsReport(s, list, _filter)) : null,
                  )
                : _searchBox(),
          ),
          if (!isDesktop) Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: FilterChips(
              options: _filters,
              selected: _filter,
              onHeader: false,
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          Expanded(
            child: SwipeSections(
              tabs: _filters,
              selected: _filter,
              onChanged: (v) => setState(() => _filter = v),
              builder: (context, tab) {
                final list = _list(s, tab);
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, isDesktop ? 14 : 10, 16, 16),
                  children: [
                    if (list.isEmpty)
                      const EmptyState(
                        text: 'لا يوجد عملاء مطابقون',
                        icon: 'users',
                      ),
                    for (final c in list) ...[
                      PreviewMark(id: 'c-${c.id}', child: AppCard(
                        padding: EdgeInsets.fromLTRB(12, isDesktop ? 10 : 8, 12, isDesktop ? 10 : 8),
                        onTap: () => _open(context, c),
                        child: recordBox(Row(
                          children: [
                            Avatar(text: c.initial),
                            const Gap(12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  HiText(
                                    c.name,
                                    style: txt(
                                      FS.data,
                                      p.ink,
                                      w: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _subtitle(s, c),
                                    style: txt(FS.cap, p.mut),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            CallWa(
                              phone: c.phone,
                              onContact: (k) =>
                                  s.startContact(c.id, k, c.phone),
                            ),
                          ],
                        )),
                      )),
                      const Gap(10),
                    ],
                  ],
                );
              },
            ),
          ),
          if (!isDesktop && s.can('clients.add'))
            BottomActions(
              children: [
                PBtn(
                  'عميل جديد',
                  icon: 'plus',
                  onTap: () => pushFull(context, const ClientFormScreen()),
                ),
                PBtn(
                  'من جهات الاتصال',
                  icon: 'contact',
                  onTap: () => importFromContacts(context),
                ),
              ],
            ),
        ],
      ),
    ));
  }
}

Future<void> importFromContacts(BuildContext context) async {
  try {
    if (!Platform.isAndroid && !Platform.isIOS) {
      toast(context, 'الاستيراد من جهات الاتصال متاح على الموبايل');
      return;
    }
    final st = await FlutterContacts.permissions.request(PermissionType.read);
    if (st != PermissionStatus.granted && st != PermissionStatus.limited) {
      if (context.mounted)
        toast(context, 'لازم تسمح للتطبيق بقراءة جهات الاتصال');
      return;
    }
    final c = await FlutterContacts.native.showPicker(
      properties: {ContactProperty.name, ContactProperty.phone},
    );
    if (c == null || !context.mounted) return;
    final phone = c.phones.isNotEmpty ? c.phones.first.number : '';
    pushFull(
      context,
      ClientFormScreen(initialName: c.displayName ?? '', initialPhone: phone),
    );
  } catch (_) {
    if (context.mounted) toast(context, 'تعذّر فتح جهات الاتصال');
  }
}

/// بيانات العميل وملفاته.
class ClientDetailScreen extends StatelessWidget {
  const ClientDetailScreen({super.key, required this.clientId});
  final String clientId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final c = s.client(clientId);
    if (c == null) return const Scaffold();
    final fl = s.filesOfClient(c.id);
    final ref = s.client(c.referrerId);
    final referred = s.clients.where((x) => x.referrerId == c.id).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: c.name,
            sub: '${clientTypeLabel[c.type]} · ${filesCountText(fl.length)}',
            right: [
              // 1.21: تقرير الموقف الضريبي PDF (بصلاحية، والسري مستبعد).
              if (s.can('export.clientReport'))
                HBtn(
                  icon: 'export',
                  label: 'تقرير الموقف الضريبي',
                  onTap: () => showClientReport(context, c),
                ),
              if (s.can('clients.delete'))
                HBtn(
                  icon: 'trash',
                  label: 'حذف العميل',
                  onTap: () async {
                    await deleteClientFlow(context, c.id, popAfter: true);
                  },
                ),
              if (s.can('clients.edit'))
                HBtn(
                  icon: 'edit',
                  label: 'تعديل بيانات العميل',
                  onTap: () =>
                      pushFull(context, ClientFormScreen(clientId: c.id)),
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
                      if (c.phones.isEmpty) Kv('التليفون', ''),
                      for (var i = 0; i < c.phones.length; i++) ...[
                        if (i > 0) const Gap(8),
                        Row(
                          children: [
                            Expanded(
                              child: Kv(
                                c.phones.length == 1
                                    ? 'التليفون'
                                    : (i == 0
                                          ? 'التليفون الأساسي'
                                          : 'تليفون ${i + 1}'),
                                c.phones[i],
                              ),
                            ),
                            CallWa(
                              phone: c.phones[i],
                              onContact: (k) =>
                                  s.startContact(c.id, k, c.phones[i]),
                            ),
                          ],
                        ),
                      ],
                      if (c.email.isNotEmpty) ...[
                        const Gap(8),
                        Row(
                          children: [
                            Expanded(child: Kv('البريد الإلكتروني', c.email)),
                            IBtn(
                              icon: 'mail',
                              label: 'إرسال بريد',
                              size: 40,
                              onTap: () => launchUrl(
                                Uri(scheme: 'mailto', path: c.email),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Gap(8),
                      Row(
                        children: [
                          Expanded(
                            child: Kv('نوع العميل', clientTypeLabel[c.type]!),
                          ),
                          Expanded(child: Kv('محال من', ref?.name ?? '')),
                        ],
                      ),
                      if (c.role.isNotEmpty || c.profession.isNotEmpty) ...[
                        const Gap(8),
                        Row(
                          children: [
                            Expanded(child: Kv('صفة العميل', c.role)),
                            Expanded(child: Kv('المهنة', c.profession)),
                          ],
                        ),
                      ],
                      if (c.notes.isNotEmpty) ...[
                        const Gap(8),
                        Kv('ملاحظات', c.notes),
                      ],
                    ],
                  ),
                ),
                const Gap(14),
                SectionTitle(
                  'ملفات العميل',
                  size: FS.sub,
                  trailing: LinkText(
                    'ملف جديد',
                    icon: 'plus',
                    onTap: () =>
                        pushFull(context, NewFileScreen(clientId: c.id)),
                  ),
                ),
                const Gap(6),
                if (fl.isEmpty)
                  const EmptyState(
                    text: 'لا يوجد ملفات خاصة بالعميل بعد',
                    icon: 'folder',
                  ),
                for (final f in fl) ...[FileTile(file: f), const Gap(8)],
                if (s.can('reports.view') &&
                    s.savingsOfClient(c.id).isNotEmpty) ...[
                  NoteBox(
                    icon: 'chart',
                    text:
                        'ما وفّره المكتب لهذا العميل: ${egp(s.savingsTotal(s.savingsOfClient(c.id)))}',
                    bg: p.wab,
                    fg: p.wai,
                  ),
                  const Gap(8),
                ],
                const Gap(6),
                ContactLogSection(clientId: c.id),
                if (referred.isNotEmpty) ...[
                  const Gap(8),
                  const SectionTitle(
                    'عملاء محالون من هذا المكتب',
                    size: FS.sub,
                  ),
                  const Gap(6),
                  for (final r in referred) ...[
                    AppCard(
                      onTap: () =>
                          push(context, ClientDetailScreen(clientId: r.id)),
                      child: Row(
                        children: [
                          Avatar(text: r.initial, size: 36),
                          const Gap(10),
                          Expanded(
                            child: Text(
                              r.name,
                              style: txt(FS.data, p.ink, w: FontWeight.w600),
                            ),
                          ),
                          AppIcon('chev', color: p.mut, size: 16),
                        ],
                      ),
                    ),
                    const Gap(8),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// إضافة أو تعديل عميل.
class ClientFormScreen extends StatefulWidget implements EntryScreen {
  const ClientFormScreen({
    super.key,
    this.clientId,
    this.initialName = '',
    this.initialPhone = '',
    this.pickMode = false,
  });
  final String? clientId;
  final String initialName;
  final String initialPhone;
  final bool pickMode; // يرجع العميل الجديد للشاشة السابقة
  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  late final Client c;
  late final TextEditingController name, email, profession, notes;
  final List<TextEditingController> phones = [];
  final fc = FormCheck();

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final existing = s.client(widget.clientId);
    c = existing != null
        ? Client.fromMap(existing.toMap())
        : Client(
            id: newId(),
            name: widget.initialName,
            phone: widget.initialPhone,
          );
    name = TextEditingController(text: c.name);
    for (final ph in c.phones.isEmpty ? [''] : c.phones) {
      phones.add(TextEditingController(text: ph));
    }
    email = TextEditingController(text: c.email);
    profession = TextEditingController(text: c.profession);
    notes = TextEditingController(text: c.notes);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    fc.clear();
    if (name.text.trim().isEmpty)
      fc.add(
        'name',
        'اسم العميل إلزامي: اكتب اسم الشركة أو الشخص كما يُعرف في المكتب',
      );
    if (s.clients.any((x) => x.id != c.id && x.name.trim() == name.text.trim()))
      fc.add(
        'name',
        'يوجد عميل مسجل بنفس الاسم، راجع سجل العملاء أو أضف ما يميّزه',
      );
    for (var i = 0; i < phones.length; i++) {
      if (phones[i].text.trim().isNotEmpty && !validPhone(phones[i].text))
        fc.add(
          'phone$i',
          'رقم التليفون ${i == 0 ? 'الأساسي' : 'رقم ${i + 1}'} أرقام فقط، من 8 إلى 15 رقماً (مثل 01xxxxxxxxx)',
        );
    }
    final nums = phones
        .map((x) => x.text.trim())
        .where((x) => x.isNotEmpty)
        .toList();
    if (nums.toSet().length != nums.length)
      fc.add('phone${phones.length - 1}', 'رقم التليفون مكرر في نفس العميل');
    if (email.text.trim().isNotEmpty && !validEmail(email.text))
      fc.add('email', 'البريد الإلكتروني غير صحيح، مثل name@example.com');
    setState(() {});
    if (!fc.report(context)) return;
    c
      ..name = name.text.trim()
      ..phones = nums
      ..email = email.text.trim()
      ..profession = profession.text.trim()
      ..notes = notes.text.trim();
    final existing = s.client(c.id);
    if (existing != null) {
      existing
        ..name = c.name
        ..phones = c.phones
        ..email = c.email
        ..profession = c.profession
        ..role = c.role
        ..type = c.type
        ..notes = c.notes
        ..referrerId = c.referrerId;
      await s.saveClient(existing);
    } else {
      await s.saveClient(c);
    }
    if (mounted) popSelf(context, s.client(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final offices = s.clients
        .where((x) => x.type == ClientType.accountingOffice && x.id != c.id)
        .toList();
    final isEdit = s.client(widget.clientId) != null;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: isEdit ? 'تعديل بيانات العميل' : 'عميل جديد',
            sub: isEdit ? c.name : null,
            right: [
              if (!isEdit)
                HBtn(
                  icon: 'contact',
                  label: 'من جهات الاتصال',
                  onTap: () async {
                    popSelf(context);
                    await importFromContacts(context);
                  },
                ),
              if (isEdit && s.can('clients.delete'))
                HBtn(
                  icon: 'trash',
                  label: 'حذف العميل',
                  onTap: () async {
                    await deleteClientFlow(context, c.id, popToFirst: true);
                  },
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                fc.wrap(
                  'name',
                  AppField(
                    label: 'اسم العميل',
                    controller: name,
                    icon: 'users',
                    required: true,
                    error: fc.err('name'),
                  ),
                ),
                const Gap(12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'نوع العميل',
                      style: txt(FS.meta, p.ink, w: FontWeight.w600),
                    ),
                    const Gap(6),
                    Seg(
                      options: kClientTypeOrder
                          .map((t) => clientTypeLabel[t]!)
                          .toList(),
                      selected: clientTypeLabel[c.type]!,
                      onChanged: (v) => setState(() {
                        c.type = clientTypeLabel.entries
                            .firstWhere((e) => e.value == v)
                            .key;
                        if (c.type != ClientType.individual &&
                            c.role == kRoleOwner)
                          c.role = '';
                      }),
                    ),
                  ],
                ),
                const Gap(12),
                for (var i = 0; i < phones.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: fc.wrap(
                          'phone$i',
                          AppField(
                            label: i == 0
                                ? 'التليفون (اتصال وواتساب)'
                                : 'تليفون ${i + 1}',
                            controller: phones[i],
                            icon: 'phone',
                            keyboard: TextInputType.phone,
                            ltr: true,
                            mic: false,
                            error: fc.err('phone$i'),
                          ),
                        ),
                      ),
                      if (phones.length > 1) ...[
                        const Gap(8),
                        Padding(
                          padding: EdgeInsets.only(
                            bottom: fc.err('phone$i') != null ? 26 : 0,
                          ),
                          child: IBtn(
                            icon: 'x',
                            label: 'حذف الرقم',
                            onTap: () =>
                                setState(() => phones.removeAt(i).dispose()),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Gap(8),
                ],
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LinkText(
                    'إضافة رقم آخر',
                    icon: 'plus',
                    onTap: () =>
                        setState(() => phones.add(TextEditingController())),
                  ),
                ),
                const Gap(12),
                fc.wrap(
                  'email',
                  AppField(
                    label: 'البريد الإلكتروني (اختياري)',
                    controller: email,
                    icon: 'mail',
                    keyboard: TextInputType.emailAddress,
                    ltr: true,
                    mic: false,
                    error: fc.err('email'),
                  ),
                ),
                const Gap(12),
                AppField(
                  label: 'المهنة (اختياري)',
                  controller: profession,
                  icon: 'brief',
                ),
                const Gap(12),
                AppField(
                  label: 'صفة العميل (اختياري)',
                  icon: 'users',
                  dropdown: true,
                  value: c.role,
                  placeholder: 'اختر الصفة',
                  onTap: () async {
                    // «مالك» للعميل الفردي فقط.
                    final base = [
                      for (final r in kClientRoles)
                        if (r != kRoleOwner || c.type == ClientType.individual)
                          r,
                      ...s.clientRoles,
                    ];
                    final opts = [
                      'بدون',
                      ...base,
                      if (c.role.isNotEmpty && !base.contains(c.role)) c.role,
                    ];
                    final r = await pickFromList(
                      context,
                      title: 'صفة العميل',
                      options: opts,
                      selected: c.role.isEmpty ? 'بدون' : c.role,
                      addLabel: 'آخر (إضافة مسمى جديد)',
                    );
                    if (r == null || !context.mounted) return;
                    if (r == '__add__') {
                      final t = await askText(
                        context,
                        title: 'صفة أخرى',
                        label: 'المسمى',
                      );
                      if (t == null || t.trim().isEmpty) return;
                      await s.addClientRole(t);
                      setState(() => c.role = t.trim());
                    } else {
                      setState(() => c.role = r == 'بدون' ? '' : r);
                    }
                  },
                ),
                const Gap(12),
                if (c.type != ClientType.accountingOffice) ...[
                  AppField(
                    label: 'محال من مكتب محاسبة (اختياري)',
                    icon: 'users',
                    dropdown: true,
                    value: s.client(c.referrerId)?.name ?? '',
                    placeholder: offices.isEmpty
                        ? 'لا توجد مكاتب محاسبة مسجلة'
                        : 'بدون',
                    onTap: offices.isEmpty
                        ? null
                        : () async {
                            final r = await pickFromList(
                              context,
                              title: 'مكتب المحاسبة المحيل',
                              options: ['بدون', ...offices.map((o) => o.name)],
                              selected: s.client(c.referrerId)?.name ?? 'بدون',
                            );
                            if (r != null)
                              setState(
                                () => c.referrerId = r == 'بدون'
                                    ? null
                                    : offices.firstWhere((o) => o.name == r).id,
                              );
                          },
                  ),
                  const Gap(12),
                ],
                AppField(label: 'ملاحظات', controller: notes, multiline: true),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn('حفظ العميل', icon: 'check', onTap: _save),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// «لا يوجد ملفات» · «ملف واحد» · «ملفان» · «3 ملفات» · «11 ملفاً».
String filesCountText(int n) => filesCount(n);

/// حذف عميل (للمالك ومدير المكتب): تحذير بعدد ملفاته، ثم البصمة أو كلمة المرور.
Future<bool> deleteClientFlow(
  BuildContext context,
  String clientId, {
  bool popAfter = false,
  bool popToFirst = false,
}) async {
  final s = context.read<AppState>();
  final c = s.client(clientId);
  if (c == null || !s.can('clients.delete')) return false;
  final fl = s.files.where((f) => f.clientIds.contains(c.id)).toList();
  final alone = fl.where((f) => f.clientIds.length == 1).length;
  final body = [
    'سيُنقل «${c.name}» إلى سلة المهملات، ويُحذف نهائياً تلقائياً بعد 30 يوماً. يمكن استرجاعه قبل ذلك بروابطه.',
    if (fl.isNotEmpty)
      'العميل مرتبط بـ ${filesCountText(fl.length)}: لن تُحذف الملفات، وسيُفك ربطها به فقط.',
    if (alone > 0)
      '${alone == 1 ? 'ملف واحد' : filesCountText(alone)} ليس له عميل غيره، وسيبقى في سجل الملفات بلا عميل.',
    'بعد التأكيد سيُطلب منك ${isDesktop ? 'كلمة المرور' : 'البصمة، أو كلمة المرور'}.',
  ].join('\n\n');
  if (!await confirmSecureDelete(context, title: 'حذف العميل؟', body: body))
    return false;
  if (!context.mounted) return false;
  final nav = Navigator.of(context);
  if (popToFirst) {
    nav.popUntil((r) => r.isFirst);
  } else if (popAfter && nav.canPop()) {
    nav.pop();
  }
  await s.deleteClient(c);
  if (nav.mounted)
    doneToast('تم نقل ${c.name} إلى سلة المهملات', context: nav.context);
  return true;
}
