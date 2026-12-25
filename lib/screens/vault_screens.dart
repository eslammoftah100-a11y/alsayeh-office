/// 1.34: مدير الحسابات وكلمات المرور (حسابات منظومات الضرائب).
/// على طريقة مدير كلمات مرور جوجل: بحث باسم الممول، سطر لكل حساب، كلمة مرور مخفية، إظهار ونسخ وفتح المنظومة.
/// الفتح بالبصمة أو قفل الهاتف مرة كل فتح للشاشة (ويعود القفل عند الخروج منها أو من التطبيق)، وكلمة سر الخزنة (4 أرقام يضعها المالك) مرة واحدة على كل جهاز.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../data/vault.dart';
import '../logic/search.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/pickers.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';

const kVaultTitle = 'مدير الحسابات وكلمات المرور';
const kVaultSub = 'حسابات منظومات الضرائب';
const kVaultLine = 'لإدارة حسابات الممولين على المنظومات وكلمات المرور الخاصة بها';

/// للاختبارات: تخطي البصمة وقفل الهاتف.
@visibleForTesting
bool vaultSkipDeviceAuth = false;

/// للاختبارات: عدد مرات طلب البصمة أو قفل الهاتف.
@visibleForTesting
int vaultAuthCount = 0;

/// البصمة أو قفل الهاتف (رقم أو نمط) حسب المسجل على الجهاز؛ وإن لم يكن للهاتف قفل: كلمة مرور الحساب.
Future<bool> verifyDevice(BuildContext context, String reason) async {
  vaultAuthCount++;
  if (vaultSkipDeviceAuth) return true;
  final auth = LocalAuthentication();
  try {
    if (await auth.isDeviceSupported()) {
      return await auth.authenticate(localizedReason: reason, biometricOnly: false);
    }
  } catch (_) {}
  if (!context.mounted) return false;
  return verifyIdentity(context, reason: reason);
}

/// نسخ مع مسح الحافظة بعد 45 ثانية لو بقي فيها نفس النص.
Future<void> copySecret(BuildContext context, String text, String label) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, 'تم نسخ $label، ويُمسح من الحافظة بعد 45 ثانية');
  Timer(const Duration(seconds: 45), () async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text == text) await Clipboard.setData(const ClipboardData(text: ''));
  });
}

Future<void> openVaultUrl(BuildContext context, String url) async {
  final u = Uri.tryParse(url.trim());
  if (u == null || !u.hasScheme) {
    toast(context, 'الرابط غير صحيح');
    return;
  }
  final ok = await launchUrl(u, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'تعذّر فتح الرابط');
}

/// الشاشة الرئيسية: من «الخيارات»، أو من الملف (حسابات الملف فقط).
class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, this.fileId});
  final String? fileId;
  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> with WidgetsBindingObserver {
  bool checked = false; // البصمة أو قفل الهاتف، مرة كل فتح
  bool busy = true;
  bool _authing = false; // نافذة البصمة أو قفل الهاتف نفسها قد تُخرج التطبيق مؤقتاً
  bool _away = false;
  String tab = 'الحسابات';
  final q = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  /// الخروج من التطبيق يقفل الخزنة، والرجوع يطلب البصمة أو قفل الهاتف من جديد.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (_authing || !mounted) return;
    if (st == AppLifecycleState.paused || st == AppLifecycleState.hidden) {
      if (!checked) return;
      _away = true;
      _state?.lockVault(notify: true);
      setState(() {
        checked = false;
        busy = true;
      });
    } else if (st == AppLifecycleState.resumed && _away) {
      _away = false;
      _open();
    }
  }

  Future<void> _open() async {
    final s = context.read<AppState>();
    if (!s.can('vault.view')) return;
    _authing = true;
    final ok = await verifyDevice(context, 'فتح $kVaultTitle');
    // حالات الخروج والرجوع التي تسببها نافذة التحقق نفسها لا تُحسب.
    Future.delayed(const Duration(milliseconds: 800), () => _authing = false);
    if (!mounted) return;
    if (!ok) {
      // يرجع لما قبل الخزنة كلها، ولو كانت شاشة حساب مفتوحة فوقها.
      final route = ModalRoute.of(context);
      if (route != null) Navigator.of(context).popUntil((r) => r == route);
      popSelf(context);
      return;
    }
    await s.restoreVaultKey();
    if (mounted) setState(() {
      checked = true;
      busy = false;
    });
  }

  @override
  void dispose() {
    // المفتاح لا يبقى في الذاكرة بعد الخروج من الشاشة.
    WidgetsBinding.instance.removeObserver(this);
    _state?.lockVault();
    q.dispose();
    super.dispose();
  }

  AppState? _state;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    _state = s;
    if (!s.can('vault.view')) return const NoAccessScreen(title: kVaultTitle);
    final f = s.file(widget.fileId);
    final header = TopHeader(
      title: kVaultTitle,
      sub: f != null ? 'ملف ${f.codeLabel} · ${f.title}' : kVaultSub,
      titleLines: 2,
      extra: checked && s.vaultReady && s.vaultUnlocked
          ? FilterChips(
              options: const ['الحسابات', 'روابط هامة'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
            )
          : null,
      right: [
        if (checked && s.vaultUnlocked && s.can('vault.add'))
          HBtn(
            icon: 'plus',
            label: tab == 'روابط هامة' ? 'رابط جديد' : 'حساب جديد',
            onTap: () => tab == 'روابط هامة'
                ? editVaultLink(context)
                : _newAccount(context, s),
          ),
        if (checked && s.vaultUnlocked && s.isOwner)
          OptionsBtn(
            title: kVaultTitle,
            actions: () => [
              MenuAction('lock', 'تغيير كلمة سر الخزنة', '4 أرقام، وتُطلب مرة على كل جهاز', () => push(context, const VaultPinScreen(change: true))),
            ],
          ),
      ],
    );
    Widget body;
    if (!checked || busy) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!s.vaultReady) {
      body = s.isOwner
          ? const VaultPinForm(change: false)
          : const _VaultNote(text: 'لم يضع المالك كلمة سر الخزنة بعد. تظهر الحسابات هنا بعد أن يضعها.');
    } else if (!s.vaultUnlocked) {
      body = const VaultUnlockForm();
    } else {
      body = SwipeSections(
        tabs: const ['الحسابات', 'روابط هامة'],
        selected: tab,
        onChanged: (t) => setState(() => tab = t),
        builder: (c, t) => t == 'الحسابات' ? _accounts(c, s, p) : _links(c, s, p),
      );
    }
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(children: [header, Expanded(child: body)]),
    );
  }

  Future<void> _newAccount(BuildContext context, AppState s) async {
    var fid = widget.fileId;
    if (fid == null) {
      final f = await chooseFile(context, taxOnly: true, title: 'حساب لأي ملف؟');
      if (f == null) return;
      fid = f.id;
    }
    if (context.mounted) pushFull(context, VaultAccountForm(fileId: fid));
  }

  Widget _accounts(BuildContext c, AppState s, AppPalette p) {
    final text = q.text.trim();
    final all = widget.fileId == null ? s.vaultAccounts : s.vaultAccountsOf(widget.fileId!);
    final rows = <(VaultItem, OfficeFile, VaultSecret?)>[];
    for (final a in all) {
      final f = s.file(a.fileId);
      if (f == null) continue;
      final sec = s.vaultSecretOf(a);
      final hit = text.isEmpty ||
          textMatches(f.title, text) ||
          textMatches(s.clientNames(f), text) ||
          (isNumericQuery(text) && digitsMatch(f.regNo, text)) ||
          textMatches(s.vaultSystem(a.system).name, text) ||
          textMatches(sec?.username ?? '', text);
      if (hit) rows.add((a, f, sec));
    }
    rows.sort((x, y) => x.$2.title.compareTo(y.$2.title));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.fileId == null) ...[
          Text(kVaultLine, style: txt(FS.meta, p.mut)),
          const Gap(10),
          BodySearch(
            controller: q,
            hint: 'ابحث باسم الممول أو رقم التسجيل أو المنظومة',
            onChanged: (_) => setState(() {}),
          ),
          const Gap(10),
        ],
        if (rows.isEmpty)
          EmptyState(
            text: text.isNotEmpty
                ? 'لا توجد حسابات مطابقة'
                : 'لا توجد حسابات بعد${s.can('vault.add') ? '. اضغط «حساب جديد» لإضافة أول حساب' : ''}',
            icon: 'lock',
          ),
        for (final r in rows) ...[
          VaultAccountTile(item: r.$1, file: r.$2, secret: r.$3, showFile: widget.fileId == null),
          const Gap(8),
        ],
      ],
    );
  }

  Widget _links(BuildContext c, AppState s, AppPalette p) {
    final list = s.vaultLinks;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (list.isEmpty) const EmptyState(text: 'لا توجد روابط بعد', icon: 'link'),
        for (final l in list) ...[VaultLinkTile(item: l), const Gap(8)],
      ],
    );
  }
}

class _VaultNote extends StatelessWidget {
  const _VaultNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(children: [EmptyState(text: text, icon: 'lock')]),
  );
}

/// سطر الحساب: الممول والمنظومة واسم المستخدم، والضغط يفتح التفاصيل.
class VaultAccountTile extends StatelessWidget {
  const VaultAccountTile({super.key, required this.item, required this.file, this.secret, this.showFile = true});
  final VaultItem item;
  final OfficeFile file;
  final VaultSecret? secret;
  final bool showFile;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final sys = s.vaultSystem(item.system);
    final user = secret?.username ?? '';
    return AppCard(
      onTap: () => pushFull(context, VaultAccountScreen(itemId: item.id)),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: p.ch2, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: AppIcon('lock', color: p.gold, size: 19),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(showFile ? file.title : sys.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                Text(
                  [if (showFile) sys.name, if (user.isNotEmpty) user].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: txt(FS.cap, p.mut),
                ),
              ],
            ),
          ),
          AppIcon('chev', color: p.mut, size: 16),
        ],
      ),
    );
  }
}

class VaultLinkTile extends StatelessWidget {
  const VaultLinkTile({super.key, required this.item});
  final VaultItem item;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return AppCard(
      onTap: () => openVaultUrl(context, item.url),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: AppIcon('link', color: p.gold, size: 18)),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                if (item.desc.isNotEmpty) ...[
                  const Gap(2),
                  Text(item.desc, style: txt(FS.cap, p.mut, height: 1.5)),
                ],
                const Gap(2),
                Text(item.url, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: txt(FS.cap, p.gold)),
              ],
            ),
          ),
          if (s.can('vault.edit') || s.can('vault.delete'))
            CardOptionsBtn(
              title: item.title,
              actions: () => [
                if (s.can('vault.edit')) MenuAction('edit', 'تعديل الرابط', '', () => editVaultLink(context, item: item)),
                if (s.can('vault.delete'))
                  MenuAction('trash', 'حذف الرابط', '', () async {
                    if (await confirm(context, 'حذف الرابط؟', '«${item.title}» يُحذف من الروابط الهامة.', yes: 'حذف', danger: true)) {
                      await s.deleteVaultItem(item);
                    }
                  }, danger: true),
              ],
            ),
        ],
      ),
    );
  }
}

/// تفاصيل الحساب: كلمة المرور مخفية، والإظهار والنسخ بلا تحقق جديد بعد فتح الخزنة، ويُسجَّل في سجل النظام.
class VaultAccountScreen extends StatefulWidget {
  const VaultAccountScreen({super.key, required this.itemId});
  final String itemId;
  @override
  State<VaultAccountScreen> createState() => _VaultAccountScreenState();
}

class _VaultAccountScreenState extends State<VaultAccountScreen> {
  bool shown = false;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final a = s.vaultAccounts.where((x) => x.id == widget.itemId).firstOrNull;
    if (a == null) {
      return const Scaffold(body: EmptyState(text: 'هذا الحساب لم يعد متاحاً'));
    }
    if (!s.vaultUnlocked) {
      // قُفلت الخزنة بالخروج من التطبيق: تُخفى كلمة المرور حتى يعود التحقق.
      shown = false;
      return Scaffold(backgroundColor: p.bg, body: const EmptyState(text: 'الخزنة مقفلة. افتحها بالبصمة أو قفل الهاتف للمتابعة.'));
    }
    final f = s.file(a.fileId)!;
    final sys = s.vaultSystem(a.system);
    final sec = s.vaultSecretOf(a) ?? VaultSecret();
    // التحقق تم عند فتح الخزنة؛ الإظهار والنسخ يُسجَّلان فقط.
    Future<bool> guard(String what) async {
      s.logVaultUse(a, what);
      return true;
    }

    Widget row(String label, String value, {bool secret = false, bool ltr = true, bool copy = true}) {
      final shownValue = secret && !shown ? '••••••••' : (value.isEmpty ? '—' : value);
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: txt(FS.cap, p.mut)),
                  const Gap(2),
                  Text(
                    shownValue,
                    textDirection: ltr && value.isNotEmpty ? TextDirection.ltr : null,
                    textAlign: TextAlign.start,
                    style: txt(FS.data, p.ink, w: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (secret && value.isNotEmpty)
              IconButton(
                tooltip: shown ? 'إخفاء' : 'إظهار',
                onPressed: () async {
                  if (shown) return setState(() => shown = false);
                  if (await guard('إظهار كلمة المرور')) setState(() => shown = true);
                },
                icon: AppIcon(shown ? 'eyeoff' : 'eye', color: p.gold, size: 20),
              ),
            if (copy && value.isNotEmpty)
              IconButton(
                tooltip: 'نسخ',
                onPressed: () async {
                  if (secret && !await guard('نسخ كلمة المرور')) return;
                  if (!secret) s.logVaultUse(a, 'نسخ $label');
                  if (context.mounted) await copySecret(context, value, label);
                },
                icon: AppIcon('copy', color: p.gold, size: 19),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: f.title,
            sub: 'ملف ${f.codeLabel} · ${sys.name}',
            titleLines: 2,
            right: [
              if (s.can('vault.edit') || s.can('vault.delete'))
                OptionsBtn(
                  title: 'خيارات الحساب',
                  actions: () => [
                    if (s.can('vault.edit'))
                      MenuAction('edit', 'تعديل الحساب', '', () => pushFull(context, VaultAccountForm(fileId: a.fileId, itemId: a.id))),
                    if (s.can('vault.delete'))
                      MenuAction('trash', 'حذف الحساب', 'يُحذف نهائياً', () async {
                        if (!await confirm(context, 'حذف الحساب؟', 'حساب ${sys.name} لـ${f.title} يُحذف نهائياً ولا يدخل سلة المهملات.', yes: 'حذف', danger: true)) return;
                        if (!context.mounted || !await verifyDevice(context, 'حذف الحساب')) return;
                        await s.deleteVaultItem(a);
                        if (context.mounted) popSelf(context);
                      }, danger: true),
                  ],
                ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Row(
                          children: [
                            AppIcon('globe', color: p.gold, size: 18),
                            const Gap(8),
                            Expanded(child: Text(sys.name, style: txt(FS.data, p.ink, w: FontWeight.w600))),
                          ],
                        ),
                      ),
                      row('اسم المستخدم', sec.username),
                      row('كلمة المرور', sec.password, secret: true),
                      row('البريد المسجل', sec.email),
                      row('هاتف رمز التحقق', sec.otpPhone),
                      row('صفة الحساب', sec.role, ltr: false, copy: false),
                      row('ملاحظات', sec.notes, ltr: false, copy: false),
                    ],
                  ),
                ),
                const Gap(12),
                NoteBox(
                  icon: 'shield',
                  text: 'البصمة أو قفل الهاتف مرة عند فتح الخزنة، وتُقفل عند الخروج منها أو من التطبيق. كل إظهار ونسخ يُسجَّل في سجل النظام، والنسخ يُمسح من الحافظة بعد 45 ثانية.',
                  bg: p.wab,
                  fg: p.wai,
                ),
              ],
            ),
          ),
          if (sys.url.isNotEmpty)
            BottomActions(children: [PBtn('فتح ${sys.name}', icon: 'globe', onTap: () => openVaultUrl(context, sys.url))]),
        ],
      ),
    );
  }
}

/// إضافة حساب أو تعديله.
class VaultAccountForm extends StatefulWidget {
  const VaultAccountForm({super.key, required this.fileId, this.itemId});
  final String fileId;
  final String? itemId;
  @override
  State<VaultAccountForm> createState() => _VaultAccountFormState();
}

class _VaultAccountFormState extends State<VaultAccountForm> {
  late final VaultItem a;
  late final TextEditingController user, pass, email, phone, notes;
  String role = '';
  String? err;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final ex = s.vaultAccounts.where((x) => x.id == widget.itemId).firstOrNull;
    final f = s.file(widget.fileId);
    a = ex ?? VaultItem(id: newId(), kind: VaultKind.acct, fileId: widget.fileId, system: f == null ? kSysNew : s.defaultVaultSystem(f));
    final sec = ex == null ? VaultSecret() : (s.vaultSecretOf(ex) ?? VaultSecret());
    user = TextEditingController(text: sec.username);
    pass = TextEditingController(text: sec.password);
    email = TextEditingController(text: sec.email);
    phone = TextEditingController(text: sec.otpPhone);
    notes = TextEditingController(text: sec.notes);
    role = sec.role;
  }

  @override
  void dispose() {
    for (final c in [user, pass, email, phone, notes]) c.dispose();
    super.dispose();
  }

  Future<void> _pickSystem(AppState s) async {
    const other = 'منظومة أخرى…';
    final systems = s.vaultSystems;
    final r = await pickFromList(
      context,
      title: 'المنظومة',
      options: [...systems.map((x) => x.name), if (s.can('vault.add')) other],
      selected: s.vaultSystem(a.system).name,
    );
    if (r == null || !mounted) return;
    if (r == other) {
      final id = await addVaultSystemSheet(context);
      if (id != null) setState(() => a.system = id);
      return;
    }
    final pick = systems.where((x) => x.name == r).firstOrNull;
    if (pick != null) setState(() => a.system = pick.id);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final f = s.file(widget.fileId);
    final isEdit = widget.itemId != null;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: isEdit ? 'تعديل الحساب' : 'حساب جديد', sub: f == null ? null : 'ملف ${f.codeLabel} · ${f.title}'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppField(label: 'المنظومة', value: s.vaultSystem(a.system).name, dropdown: true, onTap: () => _pickSystem(s)),
                const Gap(10),
                AppField(label: 'اسم المستخدم', controller: user, mic: false, ltr: true, error: err, required: true),
                const Gap(10),
                AppField(
                  label: 'كلمة المرور',
                  controller: pass,
                  mic: false,
                  ltr: true,
                  obscure: true,
                ),
                const Gap(10),
                AppField(label: 'البريد المسجل', controller: email, mic: false, ltr: true, keyboard: TextInputType.emailAddress),
                const Gap(10),
                AppField(label: 'هاتف رمز التحقق', controller: phone, mic: false, ltr: true, digitsOnly: true, maxLength: 11, keyboard: TextInputType.phone),
                const Gap(10),
                AppField(
                  label: 'صفة الحساب',
                  value: role.isEmpty ? null : role,
                  placeholder: 'صاحب الحساب أو وكيل أو محاسب',
                  dropdown: true,
                  onTap: () async {
                    final r = await pickFromList(context, title: 'صفة الحساب', options: kVaultRoles, selected: role);
                    if (r != null) setState(() => role = r);
                  },
                ),
                const Gap(10),
                AppField(label: 'ملاحظات', controller: notes, multiline: true, minLines: 3),
                const Gap(10),
                NoteBox(icon: 'shield', text: 'كلمة المرور وكل بيانات الحساب تُشفَّر على الموبايل قبل الحفظ والرفع.', bg: p.wab, fg: p.wai),
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'حفظ',
                icon: 'check',
                onTap: () async {
                  if (user.text.trim().isEmpty) {
                    setState(() => err = 'اكتب اسم المستخدم على المنظومة');
                    return;
                  }
                  final ok = await s.saveVaultAccount(
                    a,
                    VaultSecret(
                      username: user.text.trim(),
                      password: pass.text,
                      email: email.text.trim(),
                      otpPhone: phone.text.trim(),
                      role: role,
                      notes: notes.text.trim(),
                    ),
                  );
                  if (ok && context.mounted) popSelf(context);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// «منظومة أخرى»: اسمها ورابط الدخول عليها، وتُحفظ في القائمة.
Future<String?> addVaultSystemSheet(BuildContext context) async {
  final s = context.read<AppState>();
  final name = TextEditingController(), url = TextEditingController();
  String? err;
  final ok = await showAppSheet<bool>(
    context,
    title: 'منظومة أخرى',
    sub: 'تُحفظ في قائمة المنظومات لكل الحسابات',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppField(label: 'اسم المنظومة', controller: name, error: err, required: true),
            const Gap(10),
            AppField(label: 'رابط الدخول (اختياري)', controller: url, mic: false, ltr: true, placeholder: 'https://', keyboard: TextInputType.url),
            const Gap(14),
            PBtn('حفظ', icon: 'check', onTap: () {
              if (name.text.trim().isEmpty) return set(() => err = 'اكتب اسم المنظومة');
              popSelf(c, true);
            }),
          ],
        ),
      ),
    ],
  );
  if (ok != true) return null;
  return s.addVaultSystem(name.text, url.text);
}

/// إضافة رابط هام أو تعديله: الاسم، والرابط، والوصف تحته.
Future<void> editVaultLink(BuildContext context, {VaultItem? item}) async {
  final s = context.read<AppState>();
  final t = TextEditingController(text: item?.title), u = TextEditingController(text: item?.url ?? 'https://'), d = TextEditingController(text: item?.desc);
  String? e1, e2;
  final ok = await showAppSheet<bool>(
    context,
    title: item == null ? 'رابط جديد' : 'تعديل الرابط',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppField(label: 'اسم الرابط', controller: t, error: e1, required: true, placeholder: 'مثلاً: الدخول على بوابة الممول'),
            const Gap(10),
            AppField(label: 'الرابط', controller: u, error: e2, mic: false, ltr: true, required: true, keyboard: TextInputType.url),
            const Gap(10),
            AppField(label: 'الوصف', controller: d, multiline: true, minLines: 2),
            const Gap(14),
            PBtn('حفظ', icon: 'check', onTap: () {
              final uri = Uri.tryParse(u.text.trim());
              set(() {
                e1 = t.text.trim().isEmpty ? 'اكتب اسم الرابط' : null;
                e2 = uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty ? 'اكتب رابطاً يبدأ بـ https://' : null;
              });
              if (e1 == null && e2 == null) popSelf(c, true);
            }),
          ],
        ),
      ),
    ],
  );
  if (ok != true) return;
  final l = item ?? VaultItem(id: newId(), kind: VaultKind.link);
  l
    ..title = t.text.trim()
    ..url = u.text.trim()
    ..desc = d.text.trim();
  await s.saveVaultLink(l);
}

/// إدخال كلمة سر الخزنة على جهاز لأول مرة.
class VaultUnlockForm extends StatefulWidget {
  const VaultUnlockForm({super.key});
  @override
  State<VaultUnlockForm> createState() => _VaultUnlockFormState();
}

class _VaultUnlockFormState extends State<VaultUnlockForm> {
  final pin = TextEditingController();
  String? err;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Gap(10),
        Center(child: AppIcon('lock', color: p.gold, size: 40)),
        const Gap(10),
        Text('كلمة سر الخزنة', textAlign: TextAlign.center, style: head(FS.sub, p.ink)),
        const Gap(4),
        Text('تُطلب مرة واحدة على هذا الجهاز، ثم يكفي بعدها البصمة أو قفل الهاتف.', textAlign: TextAlign.center, style: txt(FS.meta, p.mut)),
        const Gap(16),
        AppField(label: 'كلمة سر الخزنة (4 أرقام)', controller: pin, obscure: true, digitsOnly: true, maxLength: 4, mic: false, ltr: true, keyboard: TextInputType.number, error: err),
        const Gap(14),
        PBtn(busy ? 'جاري الفتح…' : 'فتح', icon: 'lock', onTap: busy ? null : () async {
          setState(() {
            busy = true;
            err = null;
          });
          final r = await s.unlockVault(pin.text.trim());
          if (mounted) setState(() {
            busy = false;
            err = r;
          });
        }),
      ],
    );
  }
}

/// وضع كلمة سر الخزنة أو تغييرها (للمالك فقط): 4 أرقام مرتين.
class VaultPinForm extends StatefulWidget {
  const VaultPinForm({super.key, required this.change});
  final bool change;
  @override
  State<VaultPinForm> createState() => _VaultPinFormState();
}

class _VaultPinFormState extends State<VaultPinForm> {
  final a = TextEditingController(), b = TextEditingController();
  String? err;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.read<AppState>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Gap(10),
        Center(child: AppIcon('lock', color: p.gold, size: 40)),
        const Gap(10),
        Text(widget.change ? 'كلمة سر جديدة للخزنة' : 'ضع كلمة سر الخزنة', textAlign: TextAlign.center, style: head(FS.sub, p.ink)),
        const Gap(4),
        Text(
          'أربعة أرقام تعطيها لمن تمنحه صلاحية الاطلاع، ويُدخلها مرة على جهازه. ${widget.change ? 'الأجهزة الأخرى ستطلبها من جديد.' : ''}',
          textAlign: TextAlign.center,
          style: txt(FS.meta, p.mut),
        ),
        const Gap(16),
        AppField(label: 'كلمة السر (4 أرقام)', controller: a, obscure: true, digitsOnly: true, maxLength: 4, mic: false, ltr: true, keyboard: TextInputType.number, onChanged: (_) => setState(() {})),
        const Gap(10),
        AppField(
          label: 'أعد كتابتها',
          controller: b,
          obscure: true,
          digitsOnly: true,
          maxLength: 4,
          mic: false,
          ltr: true,
          keyboard: TextInputType.number,
          matchOk: a.text.length == 4 && a.text == b.text,
          error: err,
          onChanged: (_) => setState(() {}),
        ),
        const Gap(14),
        PBtn(busy ? 'جاري الحفظ…' : 'حفظ', icon: 'check', onTap: busy ? null : () async {
          if (!validVaultPin(a.text)) return setState(() => err = 'كلمة السر 4 أرقام فقط');
          if (a.text != b.text) return setState(() => err = 'الكتابتان غير متطابقتين');
          setState(() {
            busy = true;
            err = null;
          });
          final r = await s.setVaultPin(a.text);
          if (!mounted) return;
          setState(() {
            busy = false;
            err = r;
          });
          if (r == null && widget.change) popSelf(context);
        }),
      ],
    );
  }
}

class VaultPinScreen extends StatelessWidget {
  const VaultPinScreen({super.key, required this.change});
  final bool change;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(children: [const TopHeader(title: 'كلمة سر الخزنة'), Expanded(child: VaultPinForm(change: change))]),
    );
  }
}

/// قسم «حسابات المنظومات» داخل الملف الضريبي: المنظومات فقط، والتفاصيل بعد الفتح.
class FileVaultSection extends StatelessWidget {
  const FileVaultSection({super.key, required this.file});
  final OfficeFile file;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    if (!s.can('vault.view') || !file.isTax) return const SizedBox.shrink();
    final list = s.vaultAccountsOf(file.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(14),
        SectionTitle(
          'حسابات المنظومات',
          size: FS.sub,
          trailing: LinkText(list.isEmpty && s.can('vault.add') ? 'حساب جديد' : 'فتح', icon: list.isEmpty && s.can('vault.add') ? 'plus' : 'lock', onTap: () => push(context, VaultScreen(fileId: file.id))),
        ),
        const Gap(6),
        if (list.isEmpty)
          const EmptyState(text: 'لا توجد حسابات منظومات لهذا الملف', icon: 'lock'),
        for (final a in list) ...[
          AppCard(
            onTap: () => push(context, VaultScreen(fileId: file.id)),
            child: Row(
              children: [
                AppIcon('lock', color: p.gold, size: 18),
                const Gap(10),
                Expanded(child: Text(s.vaultSystem(a.system).name, style: txt(FS.data, p.ink, w: FontWeight.w600))),
                Text('••••••', style: txt(FS.data, p.mut)),
              ],
            ),
          ),
          const Gap(8),
        ],
      ],
    );
  }
}
