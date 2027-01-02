import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../data/models.dart';
import '../data/office_device.dart';
import '../data/permissions.dart';
import '../state/app_state.dart';
import '../widgets/desktop.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';

/// 1.64: «أجهزتي»، وبنفس الشكل أجهزة أي عضو للمالك ومن يمنحه «أجهزة الأعضاء».
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.memberId});
  final String memberId;
  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  String? err;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      busy = true;
      err = null;
    });
    final e = await context.read<AppState>().loadDevices();
    if (mounted) setState(() {
      busy = false;
      err = e;
    });
  }

  /// تنويه بما سيحدث، ثم البصمة أو كلمة المرور. [d] = null: كل الأجهزة.
  Future<void> _out(Member m, OfficeDevice? d) async {
    final s = context.read<AppState>();
    final self = m.id == s.me?.id;
    final title = d != null ? 'الخروج من ${d.title}؟' : (self ? 'الخروج من كل الأجهزة الأخرى؟' : 'الخروج من كل أجهزة ${m.name}؟');
    if (!await confirm(context, title, d != null ? signOutNotice(d.title) : signOutAllNotice(self), yes: 'متابعة', danger: true)) return;
    if (!mounted || !await verifyIdentity(context, reason: title)) return;
    if (!mounted || busy) return;
    setState(() => busy = true);
    final e = await s.signOutDevices(m, d: d);
    if (!mounted) return;
    setState(() => busy = false);
    e == null ? doneToast(d != null ? 'تم تسجيل الخروج من ${d.title}' : 'تم تسجيل الخروج من الأجهزة', context: context) : toast(context, '$e، ولم يخرج أي جهاز');
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final m = s.member(widget.memberId);
    if (m == null || !s.canSeeDevices(m)) return const NoAccessScreen(title: 'الأجهزة');
    final self = m.id == s.me?.id;
    final list = s.devicesOf(m.id);
    final can = s.canSignOutDevices(m) && s.repo.isRemote;
    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (list == null)
          err != null
              ? Column(children: [EmptyState(text: err!, icon: 'wifioff'), const Gap(8), OBtn('إعادة المحاولة', icon: 'refresh', onTap: _load)])
              : const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
        else ...[
          if (list.isEmpty) const EmptyState(text: 'لا توجد أجهزة مفتوحة على هذا الحساب الآن.', icon: 'mobile'),
          for (final d in list) ...[
            _DeviceCard(d, onOut: can && !d.me ? () => _out(m, d) : null),
            const Gap(10),
          ],
          if (can && list.any((d) => !d.me)) ...[
            const Gap(4),
            OBtn(self ? 'الخروج من كل الأجهزة الأخرى' : 'الخروج من كل الأجهزة', key: const Key('devices-out-all'), color: p.red, height: 48, onTap: () => _out(m, null)),
            const Gap(12),
          ],
          if (s.repo.isRemote)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: p.chip, borderRadius: BorderRadius.circular(14)),
              child: Text(
                [
                  'الجهاز يخرج عند أول اتصال بالإنترنت ويختفي من القائمة فوراً.',
                  'الشغل الذي لم يُرفع يبقى محفوظاً عليه حتى الدخول.',
                  if (self && !s.isOwner) 'مالك المكتب يرى هذه القائمة، ومن يمنحه صلاحية «أجهزة الأعضاء».',
                ].join('\n'),
                style: txt(FS.meta, p.mut, height: 1.8),
              ),
            ),
        ],
      ],
    );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: self ? 'أجهزتي' : 'أجهزة ${m.name}', sub: self ? 'الأجهزة المفتوحة على حسابك' : 'الأجهزة المفتوحة على هذا الحساب'),
          Expanded(child: isDesktop ? desktopCenter(body, width: 560) : body),
        ],
      ),
    );
  }
}

/// نص التنويه المعتمد قبل الخروج من جهاز.
String signOutNotice(String name) =>
    'سيتم تسجيل الخروج من $name عند أول اتصال له بالإنترنت، ولن يفتح إلا بكلمة المرور. التعديلات التي لم تُرفع تبقى محفوظة عليه. لا تُحذف أي بيانات من المكتب.';
String signOutAllNotice(bool self) =>
    'سيتم تسجيل الخروج من ${self ? 'كل الأجهزة الأخرى' : 'كل أجهزة هذا العضو'} عند أول اتصال لها بالإنترنت، ولن تفتح إلا بكلمة المرور. التعديلات التي لم تُرفع تبقى محفوظة عليها. لا تُحذف أي بيانات من المكتب.';

class _DeviceCard extends StatelessWidget {
  const _DeviceCard(this.d, {this.onOut});
  final OfficeDevice d;
  final VoidCallback? onOut;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      key: ValueKey('device-${d.key}'),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      border: Border.all(color: d.me ? p.gold : p.line, width: d.me ? 1.6 : 1),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.16), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon(d.icon, color: p.goldt, size: 21),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.title, style: txt(FS.data, p.ink, w: FontWeight.w700)),
                const Gap(2),
                Text(d.sub, style: txt(FS.meta, p.mut)),
              ],
            ),
          ),
          const Gap(8),
          if (d.me)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: p.grn.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99), border: Border.all(color: p.grn)),
              child: Text('هذا الجهاز', style: txt(FS.cap, p.grn, w: FontWeight.w600)),
            )
          else if (onOut != null)
            Material(
              color: p.redSoft,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: p.red, width: 1.2)),
              child: InkWell(
                key: ValueKey('device-out-${d.key}'),
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(14),
                onTap: onOut,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Text('خروج', style: txt(FS.body, p.red, w: FontWeight.w600)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// يحمّل أعداد الأجهزة عند فتح «أعضاء المكتب» أو صفحة عضو.
class DevicesLoad extends StatefulWidget {
  const DevicesLoad({super.key});
  @override
  State<DevicesLoad> createState() => _DevicesLoadState();
}

class _DevicesLoadState extends State<DevicesLoad> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = context.read<AppState>();
      if (s.repo.isRemote && s.devicesReady && (s.isOwner || s.can(kDevicesView))) s.loadDevices();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// بعد تغيير كلمة المرور: «تسجيل الخروج من الأجهزة الأخرى؟». لا يظهر إن لم يكن له جهاز آخر مفتوح.
Future<void> askOtherDevices(BuildContext context) async {
  final s = context.read<AppState>();
  final n = await s.otherDevices();
  if (!context.mounted || s.me == null) return;
  if (n == 0) return doneToast('تم تغيير كلمة المرور', context: context);
  // رسالة الترحيب أو «تم» لا تغطي الأزرار.
  (appMessenger.currentState ?? ScaffoldMessenger.maybeOf(context))?.removeCurrentSnackBar();
  final yes = await showAppSheet<bool>(context, title: '', children: (c) => [_AskOthers(unknown: n == null)]);
  if (!context.mounted) return;
  if (yes != true) return doneToast('تم تغيير كلمة المرور', context: context);
  final now = await s.signOutOtherDevices();
  doneToast(now ? 'تم تسجيل الخروج من الأجهزة الأخرى' : 'يتم الخروج من الأجهزة الأخرى فور اتصال هذا الجهاز بالإنترنت');
}

class _AskOthers extends StatelessWidget {
  const _AskOthers({required this.unknown});

  /// بلا إنترنت: عدد الأجهزة غير معروف.
  final bool unknown;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final me = s.me;
    final n = s.devicesOf(me?.id ?? '')?.where((d) => !d.me).length ?? 0;
    Widget choice(Key key, String title, String sub, bool main, bool value) => Material(
      color: main ? p.gold : p.surf,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.gold, width: 1.5)),
      child: InkWell(
        key: key,
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(16),
        onTap: () => popSelf(context, value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Column(
            children: [
              Text(title, textAlign: TextAlign.center, style: txt(FS.data + 1, main ? const Color(0xFF1D2024) : p.ink, w: FontWeight.w700)),
              const Gap(3),
              Text(sub, textAlign: TextAlign.center, style: txt(FS.meta, main ? const Color(0xFF3A3222) : p.mut)),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: p.grn.withValues(alpha: 0.14), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: AppIcon('check', color: p.grn, size: 26),
          ),
        ),
        const Gap(10),
        Text('تم تغيير كلمة المرور', textAlign: TextAlign.center, style: head(FS.h2 + 1, p.ink)),
        const Gap(4),
        Text('تسجيل الخروج من الأجهزة الأخرى؟', textAlign: TextAlign.center, style: txt(FS.data, p.ink, w: FontWeight.w600)),
        const Gap(14),
        choice(const Key('others-keep'), 'لا، تبقى مفتوحة', 'تتحدث تلقائياً بكلمة المرور الجديدة، والمزامنة مستمرة', true, false),
        const Gap(10),
        choice(const Key('others-out'), 'نعم، خروج منها كلها', 'تطلب كلمة المرور الجديدة مرة واحدة', false, true),
        if (!unknown && me != null) ...[
          const Gap(14),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('على حسابك ${_others(n)} · ', style: txt(FS.meta, p.mut)),
              LinkText('عرض الأجهزة', key: const Key('others-list'), onTap: () => pushFull(context, DevicesScreen(memberId: me.id))),
            ],
          ),
        ],
      ],
    );
  }

  static String _others(int n) => switch (n) {
    0 => 'لا أجهزة أخرى مفتوحة',
    1 => 'جهاز آخر مفتوح',
    2 => 'جهازان آخران مفتوحان',
    <= 10 => '$n أجهزة أخرى مفتوحة',
    _ => '$n جهازاً آخر مفتوحاً',
  };
}
