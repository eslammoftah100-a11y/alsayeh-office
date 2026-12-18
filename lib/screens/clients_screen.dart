import 'dart:io';

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';
import 'files_screen.dart';
import 'new_file_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});
  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _q = TextEditingController();
  String _filter = 'الكل';
  static const _filters = ['الكل', 'شركات', 'مكاتب محاسبة', 'أفراد'];

  List<Client> _list(AppState s) {
    final q = _q.text.trim();
    return s.clients.where((c) {
      if (_filter == 'شركات' && c.type != ClientType.company) return false;
      if (_filter == 'مكاتب محاسبة' && c.type != ClientType.accountingOffice) return false;
      if (_filter == 'أفراد' && c.type != ClientType.individual) return false;
      if (q.isEmpty) return true;
      return c.name.contains(q) || c.phone.contains(q) || s.filesOfClient(c.id).any((f) => f.code == int.tryParse(q) || f.regNo.contains(q));
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  /// تحت الاسم: عدد ملفات العميل فقط.
  String _subtitle(AppState s, Client c) => filesCountText(s.filesOfClient(c.id).length);

  /// الضغط على العميل يفتح بياناته الشخصية وقائمة ملفاته، والضغط على الملف يفتح صفحة الملف.
  Future<void> _open(BuildContext context, Client c) async => push(context, ClientDetailScreen(clientId: c.id));

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = _list(s);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'سجل العملاء',
            sub: '${s.clients.length} عميلاً',
            showBack: false,
            right: [HBtn(icon: 'export', label: 'تصدير سجل العملاء', onTap: () => showExportSheet(context, clientsReport(s, list, _filter)))],
            extra: HeaderSearch(controller: _q, hint: 'بحث بالاسم أو التليفون أو رقم الملف', active: _q.text.isNotEmpty, onChanged: (_) => setState(() {})),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                FilterChips(options: _filters, selected: _filter, onHeader: false, onChanged: (v) => setState(() => _filter = v)),
                const Gap(10),
                if (list.isEmpty) const EmptyState(text: 'لا يوجد عملاء مطابقون', icon: 'users'),
                for (final c in list) ...[
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    onTap: () => _open(context, c),
                    child: Row(
                      children: [
                        Avatar(text: c.initial),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                              Text(_subtitle(s, c), style: txt(FS.cap, p.mut), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        CallWa(phone: c.phone),
                      ],
                    ),
                  ),
                  const Gap(10),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn('عميل جديد', icon: 'plus', onTap: () => pushFull(context, const ClientFormScreen())),
              OBtn('من جهات الاتصال', icon: 'contact', onTap: () => importFromContacts(context)),
            ],
          ),
        ],
      ),
    );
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
      if (context.mounted) toast(context, 'لازم تسمح للتطبيق بقراءة جهات الاتصال');
      return;
    }
    final c = await FlutterContacts.native.showPicker(properties: {ContactProperty.name, ContactProperty.phone});
    if (c == null || !context.mounted) return;
    final phone = c.phones.isNotEmpty ? c.phones.first.number : '';
    pushFull(context, ClientFormScreen(initialName: c.displayName ?? '', initialPhone: phone));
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
              if (s.canManage)
                HBtn(
                  icon: 'trash',
                  label: 'حذف العميل',
                  onTap: () async {
                    await deleteClientFlow(context, c.id, popAfter: true);
                  },
                ),
              HBtn(
                icon: 'edit',
                label: 'تعديل بيانات العميل',
                onTap: () => pushFull(context, ClientFormScreen(clientId: c.id)),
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
                          Expanded(child: Kv('التليفون', c.phone)),
                          CallWa(phone: c.phone),
                        ],
                      ),
                      const Gap(8),
                      Row(
                        children: [
                          Expanded(child: Kv('نوع العميل', clientTypeLabel[c.type]!)),
                          Expanded(child: Kv('محال من', ref?.name ?? '')),
                        ],
                      ),
                      if (c.notes.isNotEmpty) ...[const Gap(8), Kv('ملاحظات', c.notes)],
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
                    onTap: () => pushFull(context, NewFileScreen(clientId: c.id)),
                  ),
                ),
                const Gap(6),
                if (fl.isEmpty) const EmptyState(text: 'لا يوجد ملفات خاصة بالعميل بعد', icon: 'folder'),
                for (final f in fl) ...[FileTile(file: f), const Gap(8)],
                if (referred.isNotEmpty) ...[
                  const Gap(8),
                  const SectionTitle('عملاء محالون من هذا المكتب', size: FS.sub),
                  const Gap(6),
                  for (final r in referred) ...[
                    AppCard(
                      onTap: () => push(context, ClientDetailScreen(clientId: r.id)),
                      child: Row(
                        children: [
                          Avatar(text: r.initial, size: 36),
                          const Gap(10),
                          Expanded(
                            child: Text(r.name, style: txt(FS.data, p.ink, w: FontWeight.w600)),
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
class ClientFormScreen extends StatefulWidget {
  const ClientFormScreen({super.key, this.clientId, this.initialName = '', this.initialPhone = '', this.pickMode = false});
  final String? clientId;
  final String initialName;
  final String initialPhone;
  final bool pickMode; // يرجع العميل الجديد للشاشة السابقة
  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  late final Client c;
  late final TextEditingController name, phone, notes;
  final fc = FormCheck();

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final existing = s.client(widget.clientId);
    c = existing != null ? Client.fromMap(existing.toMap()) : Client(id: newId(), name: widget.initialName, phone: widget.initialPhone);
    name = TextEditingController(text: c.name);
    phone = TextEditingController(text: c.phone);
    notes = TextEditingController(text: c.notes);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    fc.clear();
    if (name.text.trim().isEmpty) fc.add('name', 'اسم العميل إلزامي: اكتب اسم الشركة أو الشخص كما يُعرف في المكتب');
    if (s.clients.any((x) => x.id != c.id && x.name.trim() == name.text.trim())) fc.add('name', 'يوجد عميل مسجل بنفس الاسم، راجع سجل العملاء أو أضف ما يميّزه');
    if (phone.text.trim().isNotEmpty && !validPhone(phone.text)) fc.add('phone', 'رقم التليفون أرقام فقط، من 8 إلى 15 رقماً (مثل 01xxxxxxxxx)');
    setState(() {});
    if (!fc.report(context)) return;
    c
      ..name = name.text.trim()
      ..phone = phone.text.trim()
      ..notes = notes.text.trim();
    final existing = s.client(c.id);
    if (existing != null) {
      existing
        ..name = c.name
        ..phone = c.phone
        ..type = c.type
        ..notes = c.notes
        ..referrerId = c.referrerId;
      await s.saveClient(existing);
    } else {
      await s.saveClient(c);
    }
    if (mounted) Navigator.pop(context, s.client(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final offices = s.clients.where((x) => x.type == ClientType.accountingOffice && x.id != c.id).toList();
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
                    Navigator.pop(context);
                    await importFromContacts(context);
                  },
                ),
              if (isEdit && s.canManage)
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
                fc.wrap('name', AppField(label: 'اسم العميل', controller: name, icon: 'users', required: true, error: fc.err('name'))),
                const Gap(12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('نوع العميل', style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                    const Gap(6),
                    Seg(options: ClientType.values.map((t) => clientTypeLabel[t]!).toList(), selected: clientTypeLabel[c.type]!, onChanged: (v) => setState(() => c.type = clientTypeLabel.entries.firstWhere((e) => e.value == v).key)),
                  ],
                ),
                const Gap(12),
                fc.wrap('phone', AppField(label: 'التليفون (اتصال وواتساب)', controller: phone, icon: 'phone', keyboard: TextInputType.phone, ltr: true, mic: false, error: fc.err('phone'))),
                const Gap(12),
                if (c.type != ClientType.accountingOffice) ...[
                  AppField(
                    label: 'محال من مكتب محاسبة (اختياري)',
                    icon: 'users',
                    dropdown: true,
                    value: s.client(c.referrerId)?.name ?? '',
                    placeholder: offices.isEmpty ? 'لا توجد مكاتب محاسبة مسجلة' : 'بدون',
                    onTap: offices.isEmpty
                        ? null
                        : () async {
                            final r = await pickFromList(context, title: 'مكتب المحاسبة المحيل', options: ['بدون', ...offices.map((o) => o.name)], selected: s.client(c.referrerId)?.name ?? 'بدون');
                            if (r != null) setState(() => c.referrerId = r == 'بدون' ? null : offices.firstWhere((o) => o.name == r).id);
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
              OBtn('إلغاء', onTap: () => Navigator.pop(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// «لا يوجد ملفات» · «ملف واحد» · «ملفان» · «3 ملفات» · «11 ملفاً».
String filesCountText(int n) {
  if (n == 0) return 'لا يوجد ملفات';
  if (n == 1) return 'ملف واحد';
  if (n == 2) return 'ملفان';
  if (n <= 10) return '$n ملفات';
  return '$n ملفاً';
}

/// حذف عميل (للمالك ومدير المكتب): تحذير بعدد ملفاته، ثم البصمة أو كلمة المرور.
Future<bool> deleteClientFlow(BuildContext context, String clientId, {bool popAfter = false, bool popToFirst = false}) async {
  final s = context.read<AppState>();
  final c = s.client(clientId);
  if (c == null || !s.canManage) return false;
  final fl = s.files.where((f) => f.clientIds.contains(c.id)).toList();
  final alone = fl.where((f) => f.clientIds.length == 1).length;
  final body = [
    'سيُنقل «${c.name}» إلى سلة المهملات، ويُحذف نهائياً تلقائياً بعد 30 يوماً. يمكن استرجاعه قبل ذلك بروابطه.',
    if (fl.isNotEmpty) 'العميل مرتبط بـ ${filesCountText(fl.length)}: لن تُحذف الملفات، وسيُفك ربطها به فقط.',
    if (alone > 0) '${alone == 1 ? 'ملف واحد' : filesCountText(alone)} ليس له عميل غيره، وسيبقى في سجل الملفات بلا عميل.',
    'بعد التأكيد سيُطلب منك البصمة أو كلمة المرور.',
  ].join('\n\n');
  if (!await confirmSecureDelete(context, title: 'حذف العميل؟', body: body)) return false;
  if (!context.mounted) return false;
  final nav = Navigator.of(context);
  if (popToFirst) {
    nav.popUntil((r) => r.isFirst);
  } else if (popAfter && nav.canPop()) {
    nav.pop();
  }
  await s.deleteClient(c);
  if (nav.mounted) toast(nav.context, 'نُقل ${c.name} إلى سلة المهملات');
  return true;
}
