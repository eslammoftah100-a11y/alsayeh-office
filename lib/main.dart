import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/this_device.dart';
import 'services/window.dart';
import 'core/platform.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:provider/provider.dart';

import 'core/build_flags.dart';
import 'core/palette.dart';
import 'data/local_repository.dart';
import 'data/sync_repository.dart';
import 'data/sync_transport.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screens.dart';
import 'screens/setup_screen.dart';
import 'screens/shell.dart';
import 'screens/trial_password_screen.dart';
import 'screens/v121_screens.dart';
import 'screens/welcome_screen.dart';
import 'screens/guide_screens.dart';
import 'state/app_state.dart';
import 'widgets/gate.dart';
import 'widgets/keyboard_nav.dart';
import 'widgets/logo.dart';
import 'widgets/title_bar.dart';
import 'widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final local = LocalRepository();
  final state = AppState(
    repository: kSyncUrl.isEmpty
        ? local
        : SyncRepository(local, HttpSyncTransport(kSyncUrl)),
  );
  AppState.onDone = (m) => doneToast(m);
  if (isDesktop) {
    // الشعار يُجهَّز قبل أول إطار (والنافذة لا تظهر إلا به)، والمظهر المحفوظ من البداية.
    final prefs = await SharedPreferences.getInstance();
    state.themeId = prefs.getString('themeId') ?? state.themeId;
    state.gateNavy = prefs.getBool('gateNavy') ?? false;
    await precacheSplashLogo();
    splashHold.value = true;
  }
  runApp(ChangeNotifierProvider.value(value: state, child: const AlsayehApp()));
  if (isDesktop) {
    unawaited(WidgetsBinding.instance.waitUntilFirstFrameRasterized
        .then((_) => Future<void>.delayed(kSplashMin))
        .then((_) => splashHold.value = false));
  }
  onQuit = state.shutdown;
  await initWindow();
  // المقاس المحفوظ يُطبَّق فوراً لا بعد تحميل البيانات، حتى لا تتغير النافذة وهي مرسومة.
  await applyWindowSize(await savedWindowSize());
  // 1.58: المزامنة السريعة والتطبيق ظاهر فقط، ومزامنة فورية عند الرجوع إليه.
  AppLifecycleListener(
    onStateChange: (st) => state.repo.setForeground(
      st == AppLifecycleState.resumed || st == AppLifecycleState.inactive,
    ),
  );
  GestureBinding.instance.pointerRouter.addGlobalRoute(
    (e) => state.repo.noteActivity(),
  );
  state.repo.device = await readThisDevice();
  await state.init();
}

/// الكمبيوتر: تبقى شاشة الشعار هذه المدة على الأقل، والبيانات تُحمَّل وراءها.
const kSplashMin = Duration(milliseconds: 1500);
final splashHold = ValueNotifier<bool>(false);

/// يفك صورة شعار الفتح ويبقيها في الذاكرة، فلا يظهر مربعها فارغاً.
Future<void> precacheSplashLogo() {
  final done = Completer<void>();
  final stream = const AssetImage('assets/images/logo_light.png').resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener((image, _) {
    image.dispose();
    stream.removeListener(listener);
    if (!done.isCompleted) done.complete();
  }, onError: (_, _) {
    if (!done.isCompleted) done.complete();
  });
  stream.addListener(listener);
  return done.future.timeout(const Duration(seconds: 3), onTimeout: () {});
}

class AlsayehApp extends StatelessWidget {
  const AlsayehApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final pal = s.ready || isDesktop ? s.palette : AppPalette.all.first;
    return MaterialApp(
      title: kTrialBuild ? 'السايح تجريبية' : 'السايح',
      navigatorKey: appNavigator,
      scaffoldMessengerKey: appMessenger,
      debugShowCheckedModeBanner: false,
      // الكمبيوتر بلا لمس: السحب بالماوس يعمل في كل ما يُقلَّب على الموبايل.
      scrollBehavior: isDesktop
          ? const MaterialScrollBehavior().copyWith(dragDevices: {...PointerDeviceKind.values})
          : null,
      theme: buildTheme(pal),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // تكبير الخط من «حجم الخط»: فوق إعداد الهاتف، بحد أعلى 1.5 حتى لا تنكسر الشاشات.
        final scale = (mq.textScaler.scale(1) * s.fontScale).clamp(0.8, 1.5);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(scale)),
          child: isDesktop
              // شريط العنوان كحلي مع شاشات ما قبل الدخول و«ما الجديد»، ثم بلون مظهر البرنامج.
              ? ValueListenableBuilder<bool>(
                  valueListenable: splashHold,
                  child: KeyboardNav(child: child ?? const SizedBox.shrink()),
                  builder: (_, hold, nav) => TitleFrame(palette: !hold && s.ready && s.inside && !s.showWhatsNew ? s.palette : gatePalette, child: nav!),
                )
              : child ?? const SizedBox.shrink(),
        );
      },
      home: const RootGate(),
    );
  }
}

/// يحدد الشاشة الأولى: أول فتح ← الدخول ← التطبيق.
class RootGate extends StatelessWidget {
  const RootGate({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!isDesktop) return _screen(s);
    // الشاشة التالية تظهر بهدوء فوق شعار الفتح دون إطار فارغ بينهما.
    return ValueListenableBuilder<bool>(
      valueListenable: splashHold,
      builder: (context, hold, _) {
        final splash = hold || !s.ready;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeInOutCubic,
          transitionBuilder: (child, a) => child.key == const ValueKey('splash') ? child : FadeTransition(opacity: a, child: child),
          layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: splash
              ? const SplashScreen(key: ValueKey('splash'))
              : KeyedSubtree(key: const ValueKey('app'), child: _screen(s)),
        );
      },
    );
  }

  Widget _screen(AppState s) {
    if (!s.ready) return const SplashScreen();
    if (!s.firstOpenDone) return const WelcomeScreen();
    if (s.needsSetup) return const OwnerSetupScreen();
    if (s.trialPwFresh) return const TrialPasswordScreen();
    if (s.me == null) return const LoginScreen();
    if (s.me!.mustChangePassword)
      return const ChangePasswordScreen(forced: true);
    if (s.askTrialPw) return const TrialPasswordScreen();
    if (s.showWhatsNew) return WhatsNewScreen(onDone: s.markWhatsNewSeen);
    return ContactAskHost(child: MainShell(key: ValueKey(s.me!.id)));
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      isDesktop ? const GateFrame(child: Center(child: LogoPanel(width: kGateLogo))) : DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.deep,
      body: Center(child: const LogoPanel(width: 148)),
    );
  }
}
