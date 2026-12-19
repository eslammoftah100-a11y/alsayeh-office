import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../state/app_state.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';
import '../widgets/nav.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _phoneFocus = FocusNode();
  final _pwFocus = FocusNode();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _phoneFocus.addListener(() => setState(() {}));
    _pwFocus.addListener(() => setState(() {}));
    final last = context.read<AppState>().lastUser;
    if (last != null) _phone.text = last.phone;
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() => _error = null);
    if (_phone.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _error = 'اكتب رقم التليفون وكلمة المرور');
      return;
    }
    setState(() => _busy = true);
    final err = await context.read<AppState>().loginAsync(_phone.text, _pw.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (err != null) _error = err;
    });
  }

  Future<void> _bio() async {
    final s = context.read<AppState>();
    final last = s.lastUser;
    if (last == null || !s.biometricEnabled) {
      setState(() => _error = 'فعّل الدخول بالبصمة من الخيارات بعد أول دخول بكلمة المرور');
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(localizedReason: 'الدخول إلى تطبيق السايح', biometricOnly: true);
      if (ok) s.loginAs(last);
    } catch (_) {
      setState(() => _error = 'البصمة غير متاحة على هذا الجهاز');
    }
    if (mounted) setState(() => _busy = false);
  }

  InputDecoration _dec() => const InputDecoration(isCollapsed: true, border: InputBorder.none, counterText: '');

  Widget _box(BuildContext context, {required String label, required FocusNode focus, required Widget child}) {
    final p = AppPalette.of(context);
    final a = focus.hasFocus;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: txt(FS.meta, a ? p.gold : p.onch2, w: FontWeight.w600)),
      const Gap(6),
      Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: p.ch,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: a ? p.gold : p.chl, width: a ? 1.5 : 1),
          boxShadow: a ? [BoxShadow(color: p.gold.withValues(alpha: 0.2), spreadRadius: 3)] : null,
        ),
        alignment: Alignment.center,
        child: child,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.deep,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Center(child: LogoPanel(width: 176)),
              const Gap(18),
              Center(child: Text('تسجيل الدخول', style: head(FS.title + 2, p.onch))),
              Center(child: Text('لفريق المكتب فقط', style: txt(FS.body, p.onch2))),
              const Gap(26),
              _box(context,
                  label: 'رقم التليفون',
                  focus: _phoneFocus,
                  child: TextField(controller: _phone, focusNode: _phoneFocus, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: txt(FS.sub, p.onch), cursorColor: p.gold, decoration: _dec().copyWith(hintText: '01x xxxx xxxx', hintStyle: txt(FS.sub, p.onch2)), onSubmitted: (_) => _pwFocus.requestFocus())),
              const Gap(14),
              _box(context, label: 'كلمة المرور', focus: _pwFocus, child: TextField(controller: _pw, focusNode: _pwFocus, obscureText: true, style: txt(FS.sub, p.onch), cursorColor: p.gold, decoration: _dec().copyWith(hintText: '••••••••', hintStyle: txt(FS.sub, p.onch2)), onSubmitted: (_) => _login())),
              if (_error != null) ...[const Gap(10), Text(_error!, textAlign: TextAlign.center, style: txt(FS.meta, const Color(0xFFF08A7E), w: FontWeight.w600))],
              const Gap(18),
              GoldBtn('دخول', onTap: _login),
              const Gap(14),
              Material(
                color: p.ch,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.chl)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _busy ? null : _bio,
                  child: SizedBox(height: 50, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [AppIcon('finger', color: p.gold, size: 20), const Gap(8), Text('الدخول بالبصمة', style: txt(FS.data, p.onch, w: FontWeight.w600))])),
                ),
              ),
              const Gap(26),
              Center(child: Text('الحساب ينشئه مالك المكتب أو مدير المكتب', style: txt(FS.cap, const Color(0xFF8F949C)))),
              if (s.demo) ...[
                const Gap(14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.chl)),
                  child: Text('نسخة تجريبية ببيانات توضيحية:\nالمالك 01000000001 · مدير المكتب 01000000002 · محامٍ 01000000003\nكلمة المرور لكل الحسابات 123456', textAlign: TextAlign.center, style: txt(FS.cap, p.onch2, height: 1.7)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// تفعيل البصمة بعد أول دخول.
Future<void> showFingerprintSetup(BuildContext context) async {
  final s = context.read<AppState>();
  final p = AppPalette.of(context);
  bool supported = false;
  try {
    final auth = LocalAuthentication();
    supported = await auth.canCheckBiometrics || await auth.isDeviceSupported();
  } catch (_) {}
  await s.setBiometricAsked();
  if (!supported || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x59000000),
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 26),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
        decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(28), border: Border.all(color: p.chl), boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, -10))]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(width: 88, height: 88, decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.14), shape: BoxShape.circle, border: Border.all(color: p.gold, width: 1.5)), alignment: Alignment.center, child: AppIcon('finger', color: p.gold, size: 44, weight: 1.6)),
          ),
          const Gap(14),
          Center(child: Text('تفعيل الدخول بالبصمة؟', style: head(FS.title + 2, p.onch))),
          const Gap(10),
          Text('ادخل المرة الجاية ببصمتك بدل كلمة المرور. البصمة محفوظة على جهازك فقط، والتطبيق لا يحتفظ بها.', textAlign: TextAlign.center, style: txt(FS.body, p.onch2, height: 1.75)),
          const Gap(18),
          GoldBtn('تفعيل', onTap: () async {
            try {
              final ok = await LocalAuthentication().authenticate(localizedReason: 'تأكيد البصمة لتفعيل الدخول بها', biometricOnly: true);
              if (ok) await s.setBiometric(true);
            } catch (_) {}
            if (c.mounted) popSelf(c);
          }),
          const Gap(10),
          SizedBox(height: 50, child: OutlinedButton(style: OutlinedButton.styleFrom(side: BorderSide(color: p.chl), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: () => popSelf(c), child: Text('لاحقاً', style: txt(FS.sub, p.onch, w: FontWeight.w600)))),
          const Gap(12),
          Center(child: Text('تقدر تشغّلها أو توقفها من الخيارات', style: txt(FS.cap, const Color(0xFF8F949C)))),
        ]),
      ),
    ),
  );
}
