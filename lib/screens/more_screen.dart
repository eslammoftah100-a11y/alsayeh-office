import '../widgets/desktop.dart';
import '../core/platform.dart';
import 'dart:async';
import 'request_screens.dart';
import 'shell.dart';
import '../widgets/side_rail.dart';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/demo_data.dart';
import '../data/models.dart';
import '../data/office_device.dart';
import '../data/permissions.dart';
import '../logic/dates.dart';
import '../services/contact.dart';
import '../services/update_service.dart';
import '../logic/password.dart';
import '../state/app_state.dart';
import '../widgets/logo.dart';
import 'tax_offices_screen.dart';
import 'permissions_screen.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';
import '../widgets/update_sheet.dart';
import 'tax_guide_screen.dart';
import 'vault_screens.dart';
import 'library_screen.dart';
import 'mail_screen.dart';
import 'profile_screen.dart';
import 'returns_screen.dart';
import 'devices_screen.dart';
import 'guide_screens.dart';
import 'settings_screens.dart';
import 'trash_screen.dart';
import 'tasks_screen.dart';
import 'welcome_screen.dart';
import 'v121_screens.dart';

/// الخيارات (فحمي عميق).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  /// في الوضع النهاري تظهر الخيارات فاتحة مثل باقي التطبيق، وفي الليلي تبقى غامقة.
  @override
  Widget build(BuildContext context) {
    final base = AppPalette.of(context);
    if (base.dark || isDesktop) return _body(context);
    final t = Theme.of(context);
    return Theme(
      data: t.copyWith(extensions: [base.lightPanel()]),
      child: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final me = s.me!;
    final running = s.tasks.where((t) => t.status != TaskStatus.done).length;
    final myOpen = s.myTasks.where((t) => t.status != TaskStatus.done).length;
    final retLeft = s.returnsThisMonth.where((r) => !r.submitted).length;
    final mailNew = s.mailMsgs
        .where(
          (m) =>
              s.mailCheckedAt != null &&
              DateTime.now().difference(m.at).inDays < 3,
        )
        .length;
    // أربع مجموعات بعنوان صغير فوق كل مجموعة؛ البنود حسب الصلاحية، والمجموعة الفارغة لا يظهر عنوانها.
    final groups = <(String, List<_MoreItem>)>[
      (
        'العمل اليومي',
        [
          if (s.canSeeMail)
            _MoreItem(
              'mail',
              'بريد الضرائب',
              mailNew > 0 ? '$mailNew حديثة' : 'رسائل المنظومة للعملاء',
              () => push(context, const TaxMailScreen()),
              highlight: true,
            ),
          (
            'brief',
            'مهامي',
            myOpen > 0 ? '$myOpen مفتوحة' : '',
            () => push(context, const MyTasksScreen()),
          ).item,
          if (s.canAny(kTaskManagePerms))
            (
              'assign',
              'المهام المسندة',
              '$running جارية',
              () => push(context, const AssignedTasksScreen()),
            ).item,
          if (s.can('returns.view'))
            (
              'doc',
              'التزامات الإقرارات',
              '$retLeft هذا الشهر',
              () => push(context, const ObligationsScreen()),
            ).item,
          // 1.21: الحجز والتحصيل (للمالك والمدير افتراضياً، ويُمنح بالصلاحية).
          if (s.can('collection.view'))
            (
              'money',
              'الحجز والتحصيل',
              '${s.openDebts.length} مديونية مفتوحة',
              () => push(context, const DebtsScreen()),
            ).item,
          // 1.23: قوالب الطلبات (للمالك والمدير افتراضياً، ويُمنح بالصلاحية).
          if (s.can('requests.view'))
            (
              'reqform',
              'قوالب الطلبات',
              '${s.visibleRequests.length} طلب مقدَّم',
              // الكمبيوتر: تُفتح في تبويب «الطلبات» فيكون هو الملوَّن.
              () => isDesktop ? MainShell.of(context)?.select(kTemplatesTab, reset: true) : push(context, const RequestTemplatesScreen()),
            ).item,
          // 1.34: مدير الحسابات وكلمات المرور (للمالك ومدير المكتب افتراضياً، ويُمنح بالصلاحية).
          if (s.can('vault.view'))
            (
              'lock',
              kVaultTitle,
              kVaultSub,
              () => push(context, const VaultScreen()),
            ).item,
          // 1.34: دليل مصلحة الضرائب (للجميع): الروابط الرسمية بأقسامها، والاتصال.
          (
            'globe',
            kTaxGuideTitle,
            'روابط المصلحة والاتصال',
            () => push(context, const TaxGuideScreen()),
          ).item,
          if (s.can('library.view'))
            (
              'folder',
              'المكتبة الضريبية والقانونية',
              '${s.libraryItems.length} مادة',
              () => push(context, const LibraryScreen()),
            ).item,
          if (s.can('offices.view'))
            (
              'map',
              'دليل المأموريات',
              'الإسكندرية · ${officesCount(s.taxOffices.length)}',
              () => push(context, const TaxOfficesScreen()),
            ).item,
        ],
      ),
      (
        'إدارة المكتب',
        [
          (
            'users',
            'أعضاء المكتب',
            membersCount(s.activeMembers.length),
            () => push(context, const TeamScreen()),
          ).item,
          if (s.canManage)
            (
              'shield',
              'الصلاحيات ولوحة التحكم',
              '',
              () => push(context, const PermissionsPanelScreen()),
            ).item,
          if (s.can('reports.view'))
            (
              'chart',
              'التقارير',
              'أرقام وتقارير المكتب',
              () => push(context, const ReportsScreen()),
            ).item,
          if (s.canManage)
            (
              'list',
              'الملخص الأسبوعي',
              '',
              () => push(context, const WeeklySummaryScreen()),
            ).item,
          if (s.can('reports.view'))
            (
              'chart',
              'ما وفّره المكتب',
              egp(s.savingsTotal(s.savingsOfFiles(s.visibleFiles))),
              () => push(context, const SavingsScreen()),
            ).item,
          if (s.canManage)
            (
              'backup',
              'النسخ الاحتياطي',
              s.lastBackupAt == null
                  ? ''
                  : 'آخر نسخة ${relative(s.lastBackupAt!)}',
              () => push(context, const BackupScreen()),
            ).item,
          if (s.can('trash.view'))
            (
              'trash',
              'سلة المهملات',
              s.trash.isEmpty
                  ? 'فارغة'
                  : '${itemsCount(s.trash.length)} · تُحذف نهائياً بعد 30 يوماً',
              () => push(context, const TrashScreen()),
            ).item,
          (
            'cal',
            'الإجازات الرسمية',
            'الجمعة والسبت ثابتين',
            () => push(context, const HolidaysScreen()),
          ).item,
          if (s.isOwner)
            (
              'gear',
              'الإعدادات',
              'للمالك فقط',
              () => push(context, const SettingsScreen()),
            ).item,
        ],
      ),
      (
        'الحساب والمظهر',
        [
          // 1.43 (قراره 2026-12-26): بند «صلاحياتي» حُذف من «الخيارات» للجميع.
          (
            'lock',
            'تغيير كلمة المرور',
            '',
            () => push(context, const ChangePasswordScreen()),
          ).item,
          if (!isDesktop)
            const _MoreItem(
              'finger',
              'الدخول بالبصمة',
              '',
              null,
              biometric: true,
            ),
          (
            'palette',
            'المظهر',
            s.palette.name,
            () => push(context, const ThemesScreen()),
          ).item,
          (
            'edit',
            'حجم الخط',
            AppState.fontNames[s.fontStep],
            () => push(context, const FontSizeScreen()),
          ).item,
        ],
      ),
      (
        'المساعدة والتعريف',
        [
          (
            'list',
            'دليل المستخدم',
            s.isOwner
                ? 'كل الأقسام'
                : (s.canManage ? 'أقسام مدير المكتب' : 'حسب صلاحيتك'),
            () => push(context, const GuideScreen()),
          ).item,
          (
            'refresh',
            'ما الجديد',
            'الإصدار $kAppVersion',
            () => push(context, const ReleasesScreen()),
          ).item,
          (
            'info',
            'عن المكتب',
            '',
            () => push(context, const AboutOfficeScreen()),
          ).item,
          (
            'shield',
            'عن التطبيق',
            'الإصدار $kAppVersion',
            () => push(context, const AboutAppScreen()),
          ).item,
        ],
      ),
    ];
    if (isDesktop) return _page(context, groups);
    Widget row(_MoreItem it, bool first) {
      if (it.biometric) {
        return Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(
            border: first ? null : Border(top: BorderSide(color: p.chl)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.ch2,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon('finger', color: p.gold, size: 19),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      it.title,
                      style: txt(FS.data, p.onch, w: FontWeight.w500),
                    ),
                    Text(it.sub, style: txt(FS.cap, p.onch2)),
                  ],
                ),
              ),
              Switch(
                value: s.biometricEnabled,
                onChanged: (v) async {
                  if (!v) return s.setBiometric(false);
                  try {
                    final ok = await LocalAuthentication().authenticate(
                      localizedReason: 'تأكيد البصمة لتفعيل الدخول بها',
                      biometricOnly: true,
                    );
                    if (ok) await s.setBiometric(true);
                  } catch (_) {
                    if (context.mounted)
                      toast(context, 'البصمة غير متاحة على هذا الجهاز');
                  }
                },
              ),
            ],
          ),
        );
      }
      return Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          onTap: it.onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              border: first ? null : Border(top: BorderSide(color: p.chl)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.ch2,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: AppIcon(
                    it.icon,
                    color: it.highlight ? p.grn : p.gold,
                    size: 19,
                  ),
                ),
                const Gap(12),
                // 1.22: العنوان يأخذ المساحة أولاً ولا يُكسر لصالح السطر الفرعي؛
                // الفرعي سطر واحد بحد أقصى لعرضه، وما زاد يُختصر بنقاط.
                Expanded(
                  child: Text(
                    it.title,
                    style: txt(FS.data, p.onch, w: FontWeight.w500),
                  ),
                ),
                if (it.sub.isNotEmpty) ...[
                  const Gap(8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.34,
                    ),
                    child: Text(
                      it.sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                      style: txt(FS.cap, p.onch2),
                    ),
                  ),
                ],
                const Gap(6),
                AppIcon('chev', color: p.onch2, size: 16),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.deep,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          18,
          MediaQuery.paddingOf(context).top + 22,
          18,
          18,
        ),
        children: [
          InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            borderRadius: BorderRadius.circular(16),
            onTap: () => push(context, const ProfileScreen()),
            child: Row(
              children: [
                Avatar(
                  text: me.initial,
                  photo: me.photoPath,
                  size: 56,
                  borderColor: p.gold,
                ),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(me.name, style: head(FS.title + 1, p.onch)),
                      Text(me.job, style: txt(FS.meta, p.gold)),
                      Text('صفحتي الشخصية', style: txt(FS.cap, p.onch2)),
                    ],
                  ),
                ),
                AppIcon('chev', color: p.onch2, size: 16),
              ],
            ),
          ),
          // 1.33: «يوجد تحديث جديد» أعلى الخيارات حتى يُثبَّت التحديث.
          const UpdateAvailableCard(),
          for (final g in groups)
            if (g.$2.isNotEmpty) ...[
              const Gap(16),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6, bottom: 6),
                child: Text(
                  g.$1,
                  style: txt(FS.meta, p.gold, w: FontWeight.w600),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: p.ch,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.chl),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < g.$2.length; i++) row(g.$2[i], i == 0),
                  ],
                ),
              ),
            ],
          const Gap(14),
          Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.chl),
            ),
            child: InkWell(
              mouseCursor: WidgetStateMouseCursor.clickable,
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                if (await confirm(
                  context,
                  isDesktop ? 'هل تريد تسجيل الخروج؟' : 'تسجيل الخروج؟',
                  'هترجع لشاشة الدخول.',
                  yes: 'خروج',
                ))
                  await s.logout();
              },
              child: SizedBox(
                height: 50,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIcon(
                      'logout',
                      color: p.dark ? const Color(0xFFF08A7E) : p.red,
                      size: 18,
                    ),
                    const Gap(8),
                    Text(
                      'تسجيل الخروج',
                      style: txt(
                        FS.data,
                        p.dark ? const Color(0xFFF08A7E) : p.red,
                        w: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ارتفاع سطر عنوان المجموعة في «الخيارات».
const double _optHead = 36;

/// الكمبيوتر: «الخيارات» صفحة كاملة، كل البنود الحقيقية في شاشة واحدة بلا تمرير.
Widget _page(BuildContext context, List<(String, List<_MoreItem>)> groups) {
  final p = AppPalette.of(context);
  final s = context.watch<AppState>();
  final me = s.me!;
  Widget line(_MoreItem it, bool last) => Padding(
    key: Key('opt-${it.title}'),
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: _OptButton(
      onTap: it.onTap,
      builder: (over) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: LayoutBuilder(
          builder: (context, c) {
            final title = txt(FS.data, p.ink, w: FontWeight.w600);
            final sub = txt(FS.cap, p.mut);
            double wide(String t, TextStyle st) => (TextPainter(
              text: TextSpan(text: t, style: st),
              textDirection: TextDirection.rtl,
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout()).width;
            // المساحة المتبقية للوصف؛ يصغر قليلاً ليبقى في نفس السطر، ولا يظهر إن لزم تصغيره كثيراً.
            final room = c.maxWidth - wide(it.title, title) - 92;
            final showSub = it.sub.isNotEmpty && room >= wide(it.sub, sub) * 0.82;
            return Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: over ? (p.dark ? p.surf : Colors.white) : p.chip, borderRadius: BorderRadius.circular(11)),
                  alignment: Alignment.center,
                  child: AppIcon(it.icon, color: it.highlight ? p.grn : p.gold, size: 18),
                ),
                const Gap(10),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(it.title, maxLines: 1, softWrap: false, style: title)),
                  ),
                ),
                if (showSub) ...[
                  const Gap(8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: room),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(it.sub, maxLines: 1, softWrap: false, style: sub)),
                  ),
                ],
                const Gap(8),
                AppIcon('chev', color: p.goldt, size: 14),
              ],
            );
          },
        ),
      ),
    ),
  );
  Widget column(String name, List<_MoreItem> items, int slots) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: _optHead,
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: head(FS.h2, p.goldt))),
        ),
      ),
      Expanded(
        child: Container(
          decoration: BoxDecoration(
            color: Color.alphaBlend(p.gold.withValues(alpha: 0.10), p.surf),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.gold, width: 1.3),
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) Expanded(child: line(items[i], i == items.length - 1 && items.length == slots)),
              if (items.length < slots)
                Expanded(
                  flex: slots - items.length,
                  child: slots - items.length < 3 ? const SizedBox() : Center(
                    child: Opacity(
                      opacity: 0.14,
                      child: Padding(padding: const EdgeInsets.all(24), child: Image.asset(p.dark ? 'assets/images/mark_dark.png' : 'assets/images/mark_light.png', fit: BoxFit.contain)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
  final shown = [for (final g in groups) if (g.$2.isNotEmpty) g];
  final slots = shown.fold<int>(0, (m, g) => g.$2.length > m ? g.$2.length : m);
  return Scaffold(
    backgroundColor: p.bg,
    body: Column(
      children: [
        HeaderFrame(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Text('الخيارات', style: head(FS.title, p.onch)),
              const Spacer(),
              InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                onTap: () => push(context, const ProfileScreen()),
                child: Row(
                  children: [
                    Avatar(text: me.initial, photo: me.photoPath, size: 42, borderColor: p.gold),
                    const Gap(10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(me.name, style: txt(FS.data, p.onch, w: FontWeight.w700)),
                        Text('${me.job} · صفحتي الشخصية', style: txt(FS.cap, p.gold)),
                      ],
                    ),
                  ],
                ),
              ),
              const Gap(18),
              OBtnWrap(
                onTap: () async {
                  if (await confirm(context, 'هل تريد تسجيل الخروج؟', 'هترجع لشاشة الدخول.', yes: 'خروج')) await s.logout();
                },
              ),
            ],
          ),
        ),
        const UpdateAvailableCard(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 3, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, g) in shown.take(2).indexed) ...[
                  if (i > 0) const Gap(12),
                  Expanded(child: column(g.$1, g.$2, g.$2.length)),
                ],
                // العمود الثالث مقسوم: الجزءان القصيران فوق بعضهما، ثم الشعار.
                if (shown.length > 2) ...[
                  const Gap(12),
                  Expanded(child: LayoutBuilder(builder: (context, c) {
                    const head0 = _optHead;
                    final count = shown.skip(2).fold<int>(0, (n, g) => n + g.$2.length);
                    // ارتفاع السطر مثل سطور العمودين الآخرين، ويصغر إن لزم ليتسع العمود.
                    final full = (c.maxHeight - head0 - 12) / slots;
                    final fit = (c.maxHeight - (head0 + 12 + 12) * (shown.length - 2) - 8) / count;
                    final h = full < fit ? full : fit;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, g) in shown.skip(2).indexed) ...[
                          if (i > 0) const Gap(12),
                          SizedBox(height: head0 + h * g.$2.length + 12, child: column(g.$1, g.$2, g.$2.length)),
                        ],
                        Expanded(
                          child: Center(
                            child: Opacity(
                              opacity: p.dark ? 0.85 : 0.16,
                              child: Padding(padding: const EdgeInsets.all(8), child: Image.asset(p.dark ? 'assets/images/mark_dark.png' : 'assets/images/mark_light.png', fit: BoxFit.contain)),
                            ),
                          ),
                        ),
                      ],
                    );
                  })),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// صف «الخيارات» كزر مستقل، وعند مرور الماوس «رمادي ناعم» يناسب المظهر.
class _OptButton extends StatefulWidget {
  const _OptButton({required this.onTap, required this.builder});
  final VoidCallback? onTap;
  final Widget Function(bool over) builder;
  @override
  State<_OptButton> createState() => _OptButtonState();
}

class _OptButtonState extends State<_OptButton> {
  bool _over = false;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    // نهاري ≈ #EDEDEA بلمسة من لون المظهر، وليلي أفتح قليلاً من لون الزر.
    final gray = p.dark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.11), p.surf) : Color.alphaBlend(p.ch.withValues(alpha: 0.03), const Color(0xFFF3F3F0));
    final edge = !_over
        ? p.gold.withValues(alpha: 0.45)
        : (p.dark ? Colors.white.withValues(alpha: 0.28) : Color.alphaBlend(p.ch.withValues(alpha: 0.10), const Color(0xFFDCDCD8)));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: _over ? gray : p.surf,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: edge),
        boxShadow: [BoxShadow(color: const Color(0x22000000), blurRadius: _over ? 7 : 4, offset: Offset(0, _over ? 3 : 2))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: Colors.transparent,
          mouseCursor: WidgetStateMouseCursor.clickable,
          onHover: (v) => setState(() => _over = v),
          onTap: widget.onTap,
          child: widget.builder(_over),
        ),
      ),
    );
  }
}

class OBtnWrap extends StatelessWidget {
  const OBtnWrap({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.ch2,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              const AppIcon('logout', color: Color(0xFFF08A7E), size: 17),
              const Gap(8),
              Text('تسجيل الخروج', style: txt(FS.body, const Color(0xFFF08A7E), w: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreItem {
  const _MoreItem(
    this.icon,
    this.title,
    this.sub,
    this.onTap, {
    this.highlight = false,
    this.biometric = false,
  });
  final String icon;
  final String title;
  final String sub;
  final VoidCallback? onTap;
  final bool highlight; // بريد الضرائب: أيقونته وحدها خضراء، بنفس شكل باقي الأيقونات (قراره 2026-12-21)
  final bool biometric;
}

extension on (String, String, String, VoidCallback) {
  _MoreItem get item => _MoreItem($1, $2, $3, $4);
}

/// رأس الشاشات الفاخرة (عن المكتب، عن التطبيق، الإجازات).
class DeepHeader extends StatelessWidget {
  const DeepHeader({super.key, required this.title, this.sub, this.right = const []});
  final String title;
  final String? sub;

  /// أزرار أعلى اليسار على الكمبيوتر.
  final List<Widget> right;
  @override
  Widget build(BuildContext context) {
    // الكمبيوتر: رأس كباقي الصفحات بلون المظهر، فيتوحد إطار الصفحة مع القائمة
    if (isDesktop) {
      return Theme(
        data: buildTheme(context.watch<AppState>().palette),
        child: TopHeader(title: title, sub: sub, right: right),
      );
    }
    final p = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        MediaQuery.paddingOf(context).top + 14,
        18,
        4,
      ),
      child: Row(
        children: [
          HBtn(
            icon: 'back',
            label: 'رجوع',
            bg: p.ch,
            onTap: () => backSelf(context),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: head(FS.title + 1, p.onch)),
                if (sub != null) Text(sub!, style: txt(FS.meta, p.onch2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// أعضاء المكتب.
class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = s.officeMembers
      ..sort((a, b) => a.role.index.compareTo(b.role.index));
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'أعضاء المكتب',
            sub: membersCount(s.activeMembers.length),
            right: [if (isDesktop && s.canAddMembers) AddWord('إضافة عضو', key: const Key('add-member'), onTap: () => pushFull(context, const AddMemberScreen()))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const DevicesLoad(),
                const OwnerHint(
                  'يدخل العضو برقم هاتفه وكلمة المرور التي تحددها له، ثم يغيّرها عند أول دخول. وإذا ترك المكتب، اجعله «موقوفاً» أو احذفه نهائياً، وفي الحالتين تبقى أعماله باسمه.',
                  managers: true,
                  pad: EdgeInsets.only(bottom: 10),
                ),
                for (final m in list) ...[
                  AppCard(
                    opacity: m.active ? 1 : 0.55,
                    onTap: s.canOpenMember(m)
                        ? () =>
                              pushFull(context, AddMemberScreen(memberId: m.id))
                        : null,
                    child: Row(
                      children: [
                        Avatar(
                          text: m.initial,
                          photo: m.photoPath,
                          size: 48,
                          bg: p.ch,
                          borderColor: m.role == Role.owner ? p.gold : p.ch,
                        ),
                        const Gap(12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: txt(FS.data, p.ink, w: FontWeight.w600),
                              ),
                              const Gap(4),
                              Row(
                                children: [
                                  Pill(
                                    m.job,
                                    bg: m.role == Role.owner ? p.ch : p.chip,
                                    fg: m.role == Role.owner ? p.gold : p.ink,
                                  ),
                                  if (!m.active) ...[
                                    const Gap(6),
                                    Pill('موقوف', bg: p.redSoft, fg: p.red),
                                  ],
                                  // 1.64: عدد أجهزته المفتوحة، والضغط يفتح قائمتها.
                                  if (m.active && s.canSeeDevices(m) && (s.devicesOf(m.id) ?? const []).isNotEmpty) ...[
                                    const Gap(6),
                                    Flexible(
                                      child: Tap(
                                        key: ValueKey('member-devices-${m.id}'),
                                        onTap: () => pushFull(context, DevicesScreen(memberId: m.id)),
                                        child: Pill(devicesCount(s.devicesOf(m.id)!.length), icon: 'mobile', bg: p.surf, fg: p.mut, border: p.line),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (s.canEditPermsOf(m))
                          IBtn(
                            icon: 'shield',
                            label: 'صلاحيات ${m.name}',
                            onTap: () => pushFull(
                              context,
                              MemberPermsScreen(memberId: m.id),
                            ),
                          ),
                        CallWa(phone: m.phone),
                      ],
                    ),
                  ),
                  const Gap(10),
                ],
                NoteBox(
                  icon: 'lock',
                  text: 'الصلاحيات يحددها المالك ومدير المكتب لكل عضو باسمه (زر الدرع بجانب العضو). الإعدادات العامة للمالك وحده.',
                  bg: p.chip,
                ),
              ],
            ),
          ),
          if (!isDesktop && s.canAddMembers)
            BottomActions(
              children: [
                PBtn(
                  'إضافة عضو',
                  icon: 'useradd',
                  onTap: () => pushFull(context, const AddMemberScreen()),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// إضافة عضو أو تعديله.
class AddMemberScreen extends StatefulWidget implements EntryScreen {
  const AddMemberScreen({super.key, this.memberId});
  final String? memberId;
  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  late final TextEditingController name, phone, pw, email;
  String photoRid = '';
  String job = 'محاسب';
  String? photo;
  bool active = true;
  String? err;
  final fc = FormCheck();
  Member? existing;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    existing = s.member(widget.memberId);
    name = TextEditingController(text: existing?.name ?? '');
    phone = TextEditingController(text: existing?.phone ?? '');
    pw = TextEditingController();
    email = TextEditingController(text: existing?.email ?? '');
    photoRid = existing?.photoRemoteId ?? '';
    job = existing?.job ?? 'محاسب';
    photo = existing?.photoPath;
    active = existing?.active ?? true;
  }

  Future<void> _photo() async {
    final repo = context.read<AppState>().repo;
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 600,
      );
      if (x == null) return;
      final path = await repo.storeFile(
        'photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
        await x.readAsBytes(),
      );
      photoRid = repo.remoteIdOf(path) ?? '';
      setState(() => photo = path);
    } catch (_) {
      if (mounted) toast(context, 'تعذّر اختيار الصورة');
    }
  }

  /// 1.58: حذف العضو نهائياً بعد تنبيه بما سيحدث ثم البصمة أو كلمة المرور.
  Future<void> _delete() async {
    final s = context.read<AppState>();
    final m = existing;
    if (m == null || !s.canDeleteMember(m)) return;
    final open = s.openTasksOfMember(m.id);
    final ok = await confirmSecureDelete(
      context,
      title: 'حذف ${m.name} نهائياً؟',
      body: [
        'يختفي اسمه من أعضاء المكتب ومن قوائم الإسناد والصلاحيات، ولا يدخل التطبيق بعد ذلك، ويُمسح رقم تليفونه وبريده وصورته وكلمة مروره.',
        'أعماله لا تُحذف: كل ما أُسند إليه وكل ما قام به يبقى كما هو، واسمه يبقى مكتوباً بجانبه ولا يُزال منه.',
        if (open > 0)
          'لم يُنجز بعد: ${tasksCount(open)}. تبقى باسمه، ويمكن إسنادها لغيره.',
      ].join('\n\n'),
      note: 'الحذف نهائي، وأعماله تبقى باسمه',
      undo: 'لا، الحذف نهائي. للإيقاف المؤقت أغلق «الحساب مفعّل» بدل الحذف',
    );
    if (!ok || !mounted) return;
    if (await s.deleteMember(m) && mounted) popSelf(context);
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    // 1.43: مدير المكتب بلا «إضافة عضو وتعديل بياناته» يغيّر حالة الحساب فقط (لو له «الإيقاف»).
    final ex0 = existing;
    if (ex0 != null && !s.canEditMemberData(ex0)) {
      if (!s.canStopMember(ex0) || ex0.active == active) {
        popSelf(context);
        return;
      }
      if (!active &&
          !await confirm(
            context,
            'إيقاف ${ex0.name}؟',
            '${ex0.name} يتوقف حسابه: لا يدخل التطبيق ولا تصله بيانات المكتب، وتبقى مهامه وسجلاته.',
            yes: 'إيقاف',
            who: '${ex0.name} على هاتفه، وكل أعضاء المكتب مع المزامنة التالية',
            undo: 'نعم: بتفعيل الحساب مرة أخرى',
          ))
        return;
      ex0.active = active;
      await s.saveMember(ex0);
      if (mounted) popSelf(context);
      return;
    }
    final ph = s.normalizePhone(phone.text);
    fc.clear();
    if (name.text.trim().isEmpty)
      fc.add('name', 'اسم العضو إلزامي: اكتب الاسم الأول والثاني على الأقل');
    if (phone.text.trim().isEmpty) {
      fc.add('phone', 'رقم التليفون إلزامي، لأنه يُستخدم في الدخول والاتصال');
    } else if (ph.length < 10 || !validPhone(phone.text)) {
      fc.add(
        'phone',
        'رقم التليفون غير صحيح: اكتب 11 رقماً يبدأ بـ01، مثل 01xxxxxxxxx',
      );
    } else if (s.members.any(
      (m) => m.id != existing?.id && s.normalizePhone(m.phone) == ph,
    )) {
      fc.add('phone', 'هذا الرقم مسجل لعضو آخر، ولا يتكرر رقم الدخول');
    }
    final em = email.text.trim();
    if (em.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(em))
      fc.add('email', 'البريد الإلكتروني غير صحيح، مثل name@example.com');
    if (existing == null && pw.text.isEmpty) {
      fc.add(
        'pw',
        'كلمة المرور إلزامية للعضو الجديد، والعضو يغيّرها بعد أول دخول',
      );
    } else if (pw.text.isNotEmpty && pw.text.length < 6) {
      fc.add('pw', 'كلمة المرور 6 أحرف على الأقل، والمكتوب ${pw.text.length}');
    } else if (pw.text.isNotEmpty && !s.demo) {
      final weak = weakPassword(pw.text, phone: ph, owner: existing?.role == Role.owner);
      if (weak != null) fc.add('pw', weak);
    }
    setState(() => err = null);
    if (!fc.report(context)) return;
    // 1.36 (قراره): تنبيه بالآثار قبل التعديلات الكبيرة على عضو.
    final ex = existing;
    if (ex != null) {
      final self = ex.id == s.me?.id;
      final changes = <String>[
        if (pw.text.isNotEmpty)
          self
              ? 'تتغير كلمة مرورك، وتدخل بها من الآن على كل هواتفك.'
              : 'تتغير كلمة مرور ${ex.name}، ويُطلب منه تغييرها عند الدخول. أجهزته تخرج من الحساب عند أول اتصال وتطلب الجديدة، وما لم يُرفع يبقى محفوظاً عليها.',
        if (ex.active && !active)
          '${ex.name} يتوقف حسابه: لا يدخل التطبيق ولا تصله بيانات المكتب، وتبقى مهامه وسجلاته.',
        if (s.normalizePhone(ex.phone) != ph)
          'رقم دخول ${ex.name} يصير $ph، ويدخل به من الآن.',
      ];
      if (changes.isNotEmpty &&
          !await confirm(
            context,
            'حفظ التعديل؟',
            changes.join('\n\n'),
            yes: 'حفظ',
            who: self ? 'حسابك على كل هواتفك' : '${ex.name} على هاتفه، وكل أعضاء المكتب مع المزامنة التالية',
            undo: 'نعم: بتعديل الحساب مرة أخرى',
          ))
        return;
      if (!mounted) return;
    }
    final role = existing?.role == Role.owner
        ? Role.owner
        : (job == 'مدير المكتب' ? Role.manager : Role.staff);
    final mine = s.repo.isRemote && existing?.id == s.me?.id;
    final mailChanged = !mine && existing != null && existing!.email.toLowerCase() != em.toLowerCase();
    if (existing != null) {
      existing!
        ..name = name.text.trim()
        ..phone = ph
        ..job = existing!.role == Role.owner ? existing!.job : job
        ..role = role
        ..photoPath = photo
        ..photoRemoteId = photoRid
        ..email = mine ? existing!.email : em
        ..active = existing!.role == Role.owner || !s.canStopMember(existing!)
            ? existing!.active
            : active;
      if (pw.text.isNotEmpty) {
        existing!.passwordHash = hashPassword(pw.text);
        existing!.mustChangePassword = existing!.id != s.me?.id;
      }
      await s.saveMember(existing!, emailChanged: mailChanged, passwordChanged: pw.text.isNotEmpty);
      // 1.64: غيّر كلمة مروره هو: نفس سؤال «تغيير كلمة المرور».
      if (pw.text.isNotEmpty && existing!.id == s.me?.id && mounted) await askOtherDevices(context);
    } else {
      await s.saveMember(
        Member(
          id: newId(),
          name: name.text.trim(),
          phone: ph,
          passwordHash: hashPassword(pw.text),
          role: role,
          job: job,
          photoPath: photo,
          photoRemoteId: photoRid,
          email: email.text.trim(),
          mustChangePassword: true,
        ),
      );
    }
    if (mounted) popSelf(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final isOwnerRow = existing?.role == Role.owner;
    final ex = existing;
    // 1.43: ما يقدر العضو الحالي يغيّره في هذا العضو.
    final dataOk = ex == null ? s.canAddMembers : s.canEditMemberData(ex);
    final stopOk = ex != null && s.canStopMember(ex);
    // مدير المكتب لا يضيف مديراً ولا يجعل عضواً مديراً: هذا للمالك وحده.
    final jobs = s.isOwner
        ? s.jobs
        : s.jobs.where((j) => j != 'مدير المكتب').toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: existing != null ? 'تعديل عضو' : 'إضافة عضو',
            sub: existing?.name,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!dataOk) ...[
                  NoteBox(
                    icon: 'lock',
                    text: stopOk
                        ? 'تقدر توقف حساب ${ex.name} أو تفعّله، وتعديل بياناته للمالك.'
                        : 'تعديل بيانات ${ex?.name ?? ''} للمالك.',
                    bg: p.chip,
                  ),
                  const Gap(10),
                ],
                IgnorePointer(
                  ignoring: !dataOk,
                  child: Opacity(
                    opacity: dataOk ? 1 : 0.55,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Tap(
                      onTap: _photo,
                      child: Semantics(
                        button: true,
                        label: 'إضافة صورة العضو',
                        child: photo != null && File(photo!).existsSync()
                            ? Avatar(
                                text: '',
                                photo: photo,
                                size: 72,
                                borderColor: p.gold,
                              )
                            : Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: p.chip,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: p.mut, width: 1.5),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AppIcon('cam', color: p.mut, size: 22),
                                    Text('صورة', style: txt(10, p.mut)),
                                  ],
                                ),
                              ),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: fc.wrap(
                        'name',
                        AppField(
                          label: 'الاسم',
                          controller: name,
                          required: true,
                          error: fc.err('name'),
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(12),
                fc.wrap(
                  'phone',
                  AppField(
                    label: 'رقم التليفون (للدخول والاتصال)',
                    controller: phone,
                    icon: 'contact',
                    keyboard: TextInputType.phone,
                    ltr: true,
                    mic: false,
                    required: true,
                    error: fc.err('phone'),
                  ),
                ),
                const Gap(12),
                // بريد صاحب الحساب يتغير من «صفحتي الشخصية» بكود تأكيد.
                if (!(s.repo.isRemote && ex != null && ex.id == s.me?.id))
                fc.wrap(
                  'email',
                  AppField(
                    label: 'البريد الإلكتروني (لاستعادة كلمة السر)',
                    hint: s.repo.isRemote ? 'يؤكده العضو بكود يصل إليه عند فتح التطبيق' : null,
                    controller: email,
                    icon: 'info',
                    keyboard: TextInputType.emailAddress,
                    ltr: true,
                    mic: false,
                    error: fc.err('email'),
                  ),
                ),
                const Gap(12),
                fc.wrap(
                  'pw',
                  AppField(
                    label: existing != null
                        ? 'كلمة مرور جديدة (اتركها فارغة بدون تغيير)'
                        : 'كلمة المرور (يضعها المالك أو مدير المكتب)',
                    controller: pw,
                    icon: 'lock',
                    obscure: true,
                    mic: false,
                    required: existing == null,
                    error: fc.err('pw'),
                    hint: 'العضو يغيّرها بعد أول دخول',
                  ),
                ),
                const Gap(12),
                if (!isOwnerRow && ex?.id != s.me?.id)
                  AppField(
                    label: 'الوظيفة',
                    icon: 'brief',
                    dropdown: true,
                    value: job,
                    onTap: () async {
                      final r = await pickFromList(
                        context,
                        title: 'اختيار الوظيفة',
                        options: jobs,
                        selected: job,
                        addLabel: 'إضافة وظيفة جديدة',
                      );
                      if (r == '__add__') {
                        if (!context.mounted) return;
                        final n = await askText(
                          context,
                          title: 'وظيفة جديدة',
                          label: 'اسم الوظيفة',
                        );
                        if (n != null) {
                          await s.addJob(n);
                          setState(() => job = n);
                        }
                      } else if (r != null) {
                        setState(() => job = r);
                      }
                    },
                  ),
                if (!isOwnerRow && ex?.id != s.me?.id) ...[
                  const Gap(6),
                  Text(
                    job == 'مدير المكتب'
                        ? 'مدير المكتب يسند المهام ويتابعها، ويرى التقارير والنسخ الاحتياطي'
                        : 'العضو يرى مهامه وينفذها، ولا يحوّلها لزميل',
                    style: txt(FS.cap, p.mut),
                  ),
                ],
                      ],
                    ),
                  ),
                ),
                // 1.64: الأجهزة المفتوحة على حسابه.
                if (ex != null && ex.active && s.repo.isRemote && s.devicesReady && s.canSeeDevices(ex)) ...[
                  const DevicesLoad(),
                  const Gap(12),
                  AppCard(
                    key: const Key('member-devices'),
                    onTap: () => pushFull(context, DevicesScreen(memberId: ex.id)),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Row(
                      children: [
                        AppIcon('mobile', color: p.goldt, size: 20),
                        const Gap(10),
                        Expanded(child: Text('الأجهزة المفتوحة', style: txt(FS.data, p.ink, w: FontWeight.w600))),
                        if (s.devicesOf(ex.id) != null)
                          Text(s.devicesOf(ex.id)!.isEmpty ? 'لا يوجد' : devicesCount(s.devicesOf(ex.id)!.length), style: txt(FS.meta, p.mut)),
                        const Gap(6),
                        AppIcon('chev', color: p.mut, size: 16),
                      ],
                    ),
                  ),
                ],
                if (stopOk) ...[
                  const Gap(12),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'الحساب مفعّل',
                            style: txt(FS.data, p.ink, w: FontWeight.w600),
                          ),
                        ),
                        Switch(
                          value: active,
                          onChanged: (v) => setState(() => active = v),
                        ),
                      ],
                    ),
                  ),
                ],
                if (ex != null && s.canDeleteMember(ex)) ...[
                  const Gap(16),
                  OBtn(
                    'حذف العضو نهائياً',
                    key: const Key('member-delete'),
                    icon: 'trash',
                    color: p.red,
                    onTap: _delete,
                  ),
                  const Gap(6),
                  Text(
                    'يختفي من الأعضاء ولا يرجع، وتبقى أعماله باسمه. للإيقاف المؤقت أغلق «الحساب مفعّل» بدل الحذف.',
                    style: txt(FS.cap, p.mut, height: 1.6),
                  ),
                ],
                if (err != null) ...[
                  const Gap(10),
                  Text(err!, style: txt(FS.meta, p.red, w: FontWeight.w600)),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn('حفظ العضو', icon: 'check', ask: existing == null, onTap: _save),
              OBtn('إلغاء', onTap: () => popSelf(context)),
            ],
          ),
        ],
      ),
    );
  }
}

/// عن المكتب.
class AboutOfficeScreen extends StatelessWidget {
  const AboutOfficeScreen({super.key});
  static const address = '25 ش شامبليون، الأزاريطة، الإسكندرية';
  static const phone = '01111058099';
  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget row(
      String icon,
      String t,
      String v,
      Widget? actions, {
      bool ltr = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: p.ch2,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: AppIcon(icon, color: p.gold, size: 18),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: txt(FS.cap, p.onch2)),
                Text(
                  v,
                  textDirection: ltr ? TextDirection.ltr : null,
                  style: txt(13.5, p.onch, w: FontWeight.w500),
                ),
              ],
            ),
          ),
          ?actions,
        ],
      ),
    );
    return Scaffold(
      backgroundColor: p.deep,
      body: Column(
        children: [
          const DeepHeader(title: 'عن المكتب'),
          Expanded(child: desktopCenter(ListView(
              padding: EdgeInsets.fromLTRB(18, isDesktop ? 24 : 10, 18, 16),
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: p.gold, width: 1.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x73000000),
                          blurRadius: 34,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: Image.asset(
                        'assets/images/founder.jpg',
                        width: 136,
                        height: 170,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.6),
                        semanticLabel: 'صورة الأستاذ إسلام السايح',
                      ),
                    ),
                  ),
                ),
                const Gap(8),
                Center(
                  child: Text('إسلام السايح', style: head(FS.title, p.onch)),
                ),
                Center(
                  child: Text(
                    'مستشار ضريبي · المؤسس',
                    style: txt(FS.meta, p.gold),
                  ),
                ),
                const Gap(6),
                for (final l in const [
                  'ماجستير القانون العام والعلوم الإدارية من حقوق الإسكندرية',
                  'خبرة 26 سنة في المنازعات الضريبية والتحصيل، في ضريبة المبيعات ثم القيمة المضافة وضريبة الدخل',
                  'مدير الحجز بمركز كبار ومتوسطي الممولين بالإسكندرية - سابقاً',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      l,
                      textAlign: TextAlign.center,
                      style: txt(FS.meta, p.onch2, height: 1.65),
                    ),
                  ),
                Center(
                  child: Text(
                    'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية',
                    textAlign: TextAlign.center,
                    style: txt(FS.cap, p.onch2),
                  ),
                ),
                const Gap(12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final a in kWorkAreas) Pill(a, bg: p.ch2, fg: p.onch),
                  ],
                ),
                const Gap(14),
                Container(
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.chl),
                  ),
                  child: Column(
                    children: [
                      row(
                        'pin',
                        'العنوان',
                        address,
                        IBtn(
                          icon: 'map',
                          label: 'فتح على الخريطة',
                          bg: p.ch2,
                          fg: p.onch,
                          onTap: () => openMap('$address، شقة 403'),
                        ),
                      ),
                      Divider(height: 1, color: p.chl),
                      row(
                        'phone',
                        'التليفون',
                        phone,
                        const CallWa(phone: phone, dark: true),
                        ltr: true,
                      ),
                      Divider(height: 1, color: p.chl),
                      row(
                        'globe',
                        'الموقع الإلكتروني',
                        'el-sayeh.com',
                        IBtn(
                          icon: 'chev',
                          label: 'فتح الموقع',
                          bg: p.ch2,
                          fg: p.onch,
                          onTap: () => openWeb('https://el-sayeh.com/'),
                        ),
                        ltr: true,
                      ),
                    ],
                  ),
                ),
              ],
            ))),
        ],
      ),
    );
  }
}

/// عن التطبيق.
class AboutAppScreen extends StatefulWidget {
  const AboutAppScreen({super.key});
  @override
  State<AboutAppScreen> createState() => _AboutAppScreenState();
}

class _AboutAppScreenState extends State<AboutAppScreen> {
  String version = kAppVersion;
  String status = 'اضغط للتحقق من وجود تحديث';
  bool ok = true;
  bool busy = false;
  UpdateInfo? update;
  DateTime? checkedAt;

  @override
  void initState() {
    super.initState();
    final c = UpdateController.I;
    // 1.33: «يوجد تحديث جديد» تظهر عند كل فتح للشاشة حتى يُثبَّت التحديث.
    _sync();
    c.addListener(_sync);
    if (c.stage == UpdStage.idle) {
      c.restore();
    } else {
      c.loadAvailable();
    }
    UpdateService.current().then(
      (v) => mounted ? setState(() => version = shortVersion(v.version)) : null,
    );
  }

  @override
  void dispose() {
    UpdateController.I.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    final a = UpdateController.I.available;
    if (a == null || update?.build == a.build) return;
    void set() {
      update = a;
      status = 'يوجد تحديث جديد ${shortVersion(a.version)}';
      ok = false;
    }
    if (mounted && context.mounted) {
      setState(set);
    } else {
      set();
    }
  }

  Future<void> _check() async {
    setState(() => busy = true);
    try {
      update = await UpdateController.I.check();
      status = update == null
          ? 'أنت تستخدم أحدث إصدار'
          : 'يوجد تحديث جديد ${shortVersion(update!.version)}';
      ok = update == null;
    } catch (_) {
      // فشل التحقق لا يمسح التحديث المعروف من قبل.
      update = UpdateController.I.available;
      status = update != null
          ? 'يوجد تحديث جديد ${shortVersion(update!.version)}'
          : 'تعذّر التحقق، تأكد من الإنترنت';
      ok = false;
    }
    checkedAt = DateTime.now();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.deep,
      body: Column(
        children: [
          const DeepHeader(title: 'عن التطبيق'),
          Expanded(child: desktopCenter(ListView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
              children: [
                Center(child: const LogoTile(size: 112)),
                const Gap(30), // مسافة لظل الشعار حتى لا يغطي السطر
                Center(
                  child: Text(
                    'للاستشارات والمنازعات الضريبية والقانونية',
                    textAlign: TextAlign.center,
                    style: head(FS.sub, p.onch, w: FontWeight.w700),
                  ),
                ),
                Center(
                  child: Text('الإصدار $version', style: txt(FS.body, p.onch2)),
                ),
                const Gap(18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.chl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: ok
                                  ? const Color(0xFF5CC28A)
                                  : const Color(0xFFE89A4C),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const Gap(10),
                          Expanded(
                            child: Text(status, style: txt(FS.body, p.onch)),
                          ),
                          if (checkedAt != null)
                            Text(
                              'آخر تحقق ${hm(checkedAt!)}',
                              style: txt(FS.cap, p.onch2),
                            ),
                        ],
                      ),
                      const Gap(12),
                      ListenableBuilder(
                        listenable: UpdateController.I,
                        builder: (context, _) {
                          final c = UpdateController.I;
                          // بعد اكتمال التنزيل: «التحديث جاهز للتثبيت» دائماً، والضغط يبدأ التثبيت فوراً.
                          if (c.ready) {
                            return Material(
                              color: p.grn,
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                mouseCursor: WidgetStateMouseCursor.clickable,
                                key: const Key('update-ready'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () async {
                                  final ok = await c.install();
                                  if (!ok && context.mounted) {
                                    toast(
                                      context,
                                      'تعذّر فتح التثبيت. أعد المحاولة، ولو تكرر أبلغ الدعم الفني.',
                                    );
                                  }
                                },
                                child: SizedBox(
                                  height: 54,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const AppIcon(
                                        'download',
                                        color: Colors.white,
                                        size: 19,
                                      ),
                                      const Gap(8),
                                      Text(
                                        'التحديث ${c.info?.version ?? ''} جاهز للتثبيت',
                                        style: txt(
                                          FS.sub,
                                          Colors.white,
                                          w: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }
                          // أثناء التنزيل لا مؤشر هنا (1.16): المؤشر واحد فقط، في النافذة أو في الشريط السفلي.
                          if (c.downloading) {
                            return OBtn(
                              'متابعة التحديث ${c.info?.version ?? ''}',
                              icon: 'download',
                              onTap: () => showUpdateSheet(context, c.info!),
                            );
                          }
                          return Material(
                            color: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: p.gold, width: 1.5),
                            ),
                            child: InkWell(
                              mouseCursor: WidgetStateMouseCursor.clickable,
                              borderRadius: BorderRadius.circular(16),
                              onTap: busy
                                  ? null
                                  : (update != null
                                        ? () =>
                                              showUpdateSheet(context, update!)
                                        : _check),
                              child: SizedBox(
                                height: 50,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    busy
                                        ? SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: p.gold,
                                            ),
                                          )
                                        : AppIcon(
                                            update != null
                                                ? 'download'
                                                : 'refresh',
                                            color: p.gold,
                                            size: 19,
                                          ),
                                    const Gap(8),
                                    Text(
                                      update != null
                                          ? 'تحديث الآن'
                                          : 'التحقق من التحديث',
                                      style: txt(
                                        FS.sub,
                                        p.gold,
                                        w: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      if (update != null && update!.notes.isNotEmpty) ...[
                        const Gap(10),
                        for (final n in update!.notes)
                          Text(
                            '• $n',
                            style: txt(FS.meta, p.onch2, height: 1.6),
                          ),
                      ],
                    ],
                  ),
                ),
                const Gap(14),
                Container(
                  decoration: BoxDecoration(
                    color: p.ch,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.chl),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            Text(
                              'مُعدّ خصيصاً لـ',
                              style: txt(FS.body, p.onch2),
                            ),
                            const Spacer(),
                            Text('مكتب السايح', style: txt(FS.body, p.onch)),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: p.chl),
                      Padding(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            Text('حفظ البيانات', style: txt(FS.body, p.onch2)),
                            const Spacer(),
                            Flexible(
                              child: Text(
                                s.repo.storageLabel,
                                textAlign: TextAlign.left,
                                style: txt(FS.body, p.onch),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(10),
                const FooterCredit(),
              ],
            ))),
        ],
      ),
    );
  }
}

/// 1.33: بطاقة «يوجد تحديث جديد» أعلى «الخيارات». تظهر بعد أي تحقق وجد نسخة أحدث، وتبقى حتى التثبيت.
/// الضغط يبدأ التحديث ويفتح نافذته، وأثناء التنزيل وبعده تعكس الحالة بلا مؤشر ثانٍ (1.16).
class UpdateAvailableCard extends StatelessWidget {
  const UpdateAvailableCard({super.key});
  @override
  Widget build(BuildContext context) {
    final c = UpdateController.I;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final p = AppPalette.of(context);
        final info = c.ready || c.downloading ? (c.info ?? c.available) : c.available;
        if (info == null) return const SizedBox.shrink();
        final v = shortVersion(info.version);
        final (title, sub) = c.ready
            ? ('التحديث جاهز للتثبيت', 'الإصدار $v · اضغط للتثبيت')
            : c.downloading
                ? ('جاري تنزيل التحديث', 'الإصدار $v · اضغط للمتابعة')
                : ('يوجد تحديث جديد', 'الإصدار $v · اضغط للتحديث الآن');
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Material(
            color: p.grn,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              mouseCursor: WidgetStateMouseCursor.clickable,
              key: const Key('update-available-card'),
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                if (c.ready) {
                  final ok = await c.install();
                  if (!ok && context.mounted) {
                    toast(context, 'تعذّر فتح التثبيت. أعد المحاولة، ولو تكرر أبلغ الدعم الفني.');
                  }
                  return;
                }
                if (!c.downloading) unawaited(c.start(info));
                if (context.mounted) await showUpdateSheet(context, info);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const AppIcon('download', color: Colors.white, size: 19),
                    ),
                    const Gap(12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: txt(FS.data, Colors.white, w: FontWeight.w700)),
                          Text(sub, style: txt(FS.cap, Colors.white.withValues(alpha: 0.85))),
                        ],
                      ),
                    ),
                    // لا نسبة تنزيل هنا (1.16): المؤشر واحد، في النافذة أو الشريط السفلي.
                    const AppIcon('chev', color: Colors.white, size: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
