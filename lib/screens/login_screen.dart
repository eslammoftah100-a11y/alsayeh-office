import '../core/platform.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../state/app_state.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';
import '../widgets/nav.dart';
import '../widgets/update_sheet.dart';
import 'recovery_screens.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

// 1.39: لا حالة «تم تسجيل الدخول» على هذه الشاشة: الزر يبقى «جاري تسجيل الدخول…» حتى تفتح الرئيسية،
// والترحيب يظهر داخل التطبيق.
enum _Btn { idle, busy }

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  // الخانتان فارغتان دائماً: لا نملأ رقم آخر مستخدم، حتى بعد الخروج.
  final _phone = TextEditingController();
  final _pw = TextEditingController();
  final _phoneFocus = FocusNode();
  final _pwFocus = FocusNode();
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  String? _error;
  _Btn _btn = _Btn.idle;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _phoneFocus.addListener(() => setState(() {}));
    _pwFocus.addListener(() => setState(() {}));
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    _shake.dispose();
    _phone.dispose();
    _pw.dispose();
    _phoneFocus.dispose();
    _pwFocus.dispose();
    super.dispose();
  }

  void _fail(String msg) {
    setState(() {
      _btn = _Btn.idle;
      _error = msg;
    });
    HapticFeedback.heavyImpact();
    _shake.forward(from: 0);
  }

  Future<void> _login() async {
    if (_btn != _Btn.idle) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (_phone.text.trim().isEmpty || _pw.text.isEmpty) {
      _fail('اكتب رقم التليفون وكلمة المرور');
      return;
    }
    setState(() => _btn = _Btn.busy);
    final s = context.read<AppState>();
    final r = await s.checkLogin(_phone.text, _pw.text);
    if (!mounted) return;
    if (r.$1 != null) {
      _fail(r.$1!);
      return;
    }
    HapticFeedback.mediumImpact();
    s.startSessionFor(r.$2!);
  }

  Future<void> _bio() async {
    if (_btn != _Btn.idle) return;
    final s = context.read<AppState>();
    // 1.37: البصمة تفتح آخر حساب فعّلها على هذا الهاتف، لا آخر من دخل.
    final last = s.biometricUser;
    if (last == null) {
      _fail('فعّل الدخول بالبصمة من الخيارات بعد أول دخول بكلمة المرور');
      return;
    }
    setState(() {
      _error = null;
      _btn = _Btn.busy;
    });
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(
        localizedReason: 'الدخول إلى تطبيق السايح',
        biometricOnly: true,
      );
      if (!mounted) return;
      if (ok) {
        setState(() => _btn = _Btn.busy);
        HapticFeedback.mediumImpact();
        s.loginAs(last);
        return;
      }
    } catch (_) {
      if (mounted) _fail('البصمة غير متاحة على هذا الجهاز');
      return;
    }
    if (mounted) setState(() => _btn = _Btn.idle);
  }

  InputDecoration _dec() => const InputDecoration(
    isCollapsed: true,
    border: InputBorder.none,
    counterText: '',
  );

  /// ظهور متدرج: الشفافية والانزلاق من الأسفل في الفترة [from, from+0.5] من زمن الحركة.
  Widget _in(double from, Widget child) {
    final a = CurvedAnimation(
      parent: _enter,
      curve: Interval(
        from,
        (from + 0.5).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    );
  }

  Widget _box(
    BuildContext context, {
    required String label,
    required FocusNode focus,
    required String icon,
    required Widget child,
    Widget? trailing,
  }) {
    final p = AppPalette.of(context);
    final a = focus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: txt(FS.meta, a ? p.gold : p.onch2, w: FontWeight.w600),
        ),
        const Gap(6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 52,
          padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
          decoration: BoxDecoration(
            color: p.ch,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: a ? p.gold : p.chl, width: a ? 1.5 : 1),
            boxShadow: a
                ? [
                    BoxShadow(
                      color: p.gold.withValues(alpha: 0.2),
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              AppIcon(icon, color: a ? p.gold : p.onch2, size: 18),
              const Gap(10),
              Expanded(child: child),
              ?trailing,
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: p.deep,
      bottomNavigationBar: const LoginUpdateStrip(),
      body: Stack(
        children: [
          // توهّج ذهبي هادئ خلف الشعار
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 420,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topCenter,
                    radius: 0.9,
                    colors: [
                      p.gold.withValues(alpha: 0.20),
                      p.gold.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _in(0.0, const Center(child: LogoPanel(width: 176))),
                    const Gap(20),
                    _in(
                      0.1,
                      Center(
                        child: Text(
                          'تسجيل الدخول',
                          style: head(FS.title + 4, p.onch),
                        ),
                      ),
                    ),
                    const Gap(2),
                    _in(
                      0.15,
                      Center(
                        child: Text(
                          'لفريق المكتب فقط',
                          style: txt(FS.body, p.onch2),
                        ),
                      ),
                    ),
                    const Gap(24),
                    AnimatedBuilder(
                      animation: _shake,
                      builder: (context, child) {
                        final t = _shake.value;
                        final dx = t == 0 || t == 1
                            ? 0.0
                            : math.sin(t * math.pi * 7) * 11 * (1 - t);
                        return Transform.translate(
                          offset: Offset(dx, 0),
                          child: child,
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _in(
                            0.25,
                            _box(
                              context,
                              label: 'رقم التليفون',
                              focus: _phoneFocus,
                              icon: 'phone',
                              child: TextField(
                                controller: _phone,
                                focusNode: _phoneFocus,
                                keyboardType: TextInputType.phone,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.right,
                                style: txt(FS.sub, p.onch),
                                cursorColor: p.gold,
                                decoration: _dec().copyWith(
                                  hintText: 'رقم التليفون',
                                  hintStyle: txt(FS.sub, p.onch2),
                                ),
                                // الكمبيوتر: Enter يدخل متى كانت كلمة المرور مكتوبة.
                                onSubmitted: (_) => isDesktop && _pw.text.isNotEmpty ? _login() : _pwFocus.requestFocus(),
                              ),
                            ),
                          ),
                          const Gap(14),
                          _in(
                            0.32,
                            _box(
                              context,
                              label: 'كلمة المرور',
                              focus: _pwFocus,
                              icon: 'lock',
                              trailing: Semantics(
                                button: true,
                                label: _show
                                    ? 'إخفاء كلمة المرور'
                                    : 'إظهار كلمة المرور',
                                child: InkWell(
                                  mouseCursor: WidgetStateMouseCursor.clickable,
                                  customBorder: const CircleBorder(),
                                  onTap: () => setState(() => _show = !_show),
                                  child: SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Center(
                                      child: AppIcon(
                                        _show ? 'eyeoff' : 'eye',
                                        color: _show ? p.gold : p.onch2,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              child: TextField(
                                controller: _pw,
                                focusNode: _pwFocus,
                                obscureText: !_show,
                                obscuringCharacter: '*',
                                style: txt(FS.sub, p.onch),
                                cursorColor: p.gold,
                                decoration: _dec().copyWith(
                                  hintText: 'كلمة المرور',
                                  hintStyle: txt(FS.sub, p.onch2),
                                ),
                                onSubmitted: (_) => _login(),
                              ),
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 200),
                            alignment: Alignment.topCenter,
                            child: _error == null
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: txt(
                                        FS.meta,
                                        const Color(0xFFF08A7E),
                                        w: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                          ),
                          const Gap(18),
                          _in(0.4, _LoginButton(state: _btn, onTap: _login)),
                          // 1.59: استعادة كلمة السر بكود على البريد المسجل.
                          if (s.repo.isRemote)
                            _in(
                              0.45,
                              Center(
                                child: InkWell(
                                  key: const Key('forgot-password'),
                                  mouseCursor: WidgetStateMouseCursor.clickable,
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _btn == _Btn.idle ? () => push(context, ForgotPasswordScreen(phone: _phone.text)) : null,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                                    child: Text('نسيت كلمة السر؟', style: txt(FS.body, p.gold, w: FontWeight.w600)),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!isDesktop) const Gap(14),
                    if (!isDesktop) _in(
                      0.5,
                      Material(
                        color: p.ch,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: p.chl),
                        ),
                        child: InkWell(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          borderRadius: BorderRadius.circular(16),
                          onTap: _btn == _Btn.idle ? _bio : null,
                          child: SizedBox(
                            height: 50,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon('finger', color: p.gold, size: 20),
                                const Gap(8),
                                Text(
                                  'الدخول بالبصمة',
                                  style: txt(
                                    FS.data,
                                    p.onch,
                                    w: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Gap(22),
                    _in(
                      0.6,
                      Center(
                        child: Text(
                          'الحساب ينشئه مالك المكتب أو مدير المكتب',
                          style: txt(FS.cap, const Color(0xFF8F949C)),
                        ),
                      ),
                    ),
                    if (s.demo) ...[
                      const Gap(14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.ch,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.chl),
                        ),
                        child: Text(
                          'نسخة تجريبية ببيانات توضيحية:\nالمالك 01000000001 · مدير المكتب 01000000002 · محامٍ 01000000003\nكلمة المرور لكل الحسابات 123456',
                          textAlign: TextAlign.center,
                          style: txt(FS.cap, p.onch2, height: 1.7),
                        ),
                      ),
                    ],
                    const Gap(10),
                    _in(0.7, const FooterCredit(showNumber: false)),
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

/// زر الدخول: ذهبي متدرج بظل ناعم، يضغط للداخل عند اللمس، ويتحول إلى مؤشر «جاري تسجيل الدخول…» حتى تفتح الرئيسية.
class _LoginButton extends StatefulWidget {
  const _LoginButton({required this.state, required this.onTap});
  final _Btn state;
  final VoidCallback onTap;
  @override
  State<_LoginButton> createState() => _LoginButtonState();
}

class _LoginButtonState extends State<_LoginButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final st = widget.state;
    const dark = Color(0xFF17191C);
    final colors = [
      Color.lerp(p.gold, Colors.white, 0.18)!,
      p.gold,
      Color.lerp(p.gold, Colors.black, 0.12)!,
    ];
    final glow = p.gold;
    final Widget label = switch (st) {
      _Btn.idle => Row(
        key: const ValueKey('idle'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('دخول', style: txt(FS.h2 + 1, dark, w: FontWeight.w700)),
        ],
      ),
      _Btn.busy => Row(
        key: const ValueKey('busy'),
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: dark),
          ),
          const Gap(10),
          Text(
            'جاري تسجيل الدخول…',
            style: txt(FS.h2, dark, w: FontWeight.w700),
          ),
        ],
      ),
    };
    return Semantics(
      button: true,
      label: 'دخول',
      child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: st == _Btn.idle ? widget.onTap : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: glow.withValues(alpha: _down ? 0.18 : 0.38),
                  blurRadius: _down ? 8 : 20,
                  offset: Offset(0, _down ? 3 : 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: label,
            ),
          ),
        ),
      )),
    );
  }
}

/// تفعيل البصمة بعد أول دخول.
Future<void> showFingerprintSetup(BuildContext context) async {
  final s = context.read<AppState>();
  bool supported = false;
  try {
    final auth = LocalAuthentication();
    supported = await auth.canCheckBiometrics || await auth.isDeviceSupported();
  } catch (_) {}
  await s.setBiometricAsked();
  if (!supported || !context.mounted) return;
  await showFingerprintSheet(context);
}

/// رسالة تفعيل البصمة نفسها. 1.41: تأخذ الارتفاع الذي تحتاجه وتنزلق لو الشاشة أصغر،
/// فلا يُقص زر «لاحقاً» على الشاشات الصغيرة أو مع الخط الكبير.
Future<void> showFingerprintSheet(BuildContext context) {
  final s = context.read<AppState>();
  final p = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x59000000),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (c) => SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          20,
          18,
          26 + MediaQuery.viewPaddingOf(c).bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          decoration: BoxDecoration(
            color: p.ch,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.chl),
            boxShadow: const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 40,
                offset: Offset(0, -10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: p.gold.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(color: p.gold, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: AppIcon(
                    'finger',
                    color: p.gold,
                    size: 44,
                    weight: 1.6,
                  ),
                ),
              ),
              const Gap(14),
              Center(
                child: Text(
                  'تفعيل الدخول بالبصمة؟',
                  style: head(FS.title + 2, p.onch),
                ),
              ),
              const Gap(10),
              Text(
                'ادخل المرة الجاية ببصمتك بدل كلمة المرور. البصمة محفوظة على جهازك فقط، والتطبيق لا يحتفظ بها.',
                textAlign: TextAlign.center,
                style: txt(FS.body, p.onch2, height: 1.75),
              ),
              if (s.biometricOtherName != null) ...[
                const Gap(8),
                Text(
                  'البصمة على هذا الهاتف مفعّلة الآن لحساب «${s.biometricOtherName}». التفعيل ينقلها لحسابك، فلا تفتح حسابه بعد ذلك.',
                  textAlign: TextAlign.center,
                  style: txt(FS.cap, p.onch2, height: 1.6),
                ),
              ],
              const Gap(18),
              GoldBtn(
                'تفعيل',
                onTap: () async {
                  try {
                    final ok = await LocalAuthentication().authenticate(
                      localizedReason: 'تأكيد البصمة لتفعيل الدخول بها',
                      biometricOnly: true,
                    );
                    if (ok) await s.setBiometric(true);
                  } catch (_) {}
                  if (c.mounted) popSelf(c);
                },
              ),
              const Gap(10),
              SizedBox(
                height: 50,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: p.chl),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => popSelf(c),
                  child: Text(
                    'لاحقاً',
                    style: txt(FS.sub, p.onch, w: FontWeight.w600),
                  ),
                ),
              ),
              const Gap(12),
              Center(
                child: Text(
                  'تقدر تشغّلها أو توقفها من الخيارات',
                  style: txt(FS.cap, const Color(0xFF8F949C)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
