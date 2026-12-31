import 'services/window.dart';
import 'core/platform.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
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
import 'screens/v121_screens.dart';
import 'screens/welcome_screen.dart';
import 'screens/guide_screens.dart';
import 'state/app_state.dart';
import 'widgets/logo.dart';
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
  runApp(ChangeNotifierProvider.value(value: state, child: const AlsayehApp()));
  onQuit = state.shutdown;
  await initWindow();
  // المقاس المحفوظ يُطبَّق فوراً لا بعد تحميل البيانات، حتى لا تتغير النافذة وهي مرسومة.
  await applyWindowSize(await savedWindowSize());
  await state.init();
}

class AlsayehApp extends StatelessWidget {
  const AlsayehApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final pal = s.ready ? s.palette : AppPalette.all.first;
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
          child: child ?? const SizedBox.shrink(),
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
    if (!s.ready) return const SplashScreen();
    if (!s.firstOpenDone) return const WelcomeScreen();
    if (s.needsSetup) return const OwnerSetupScreen();
    if (s.me == null) return const LoginScreen();
    if (s.me!.mustChangePassword)
      return const ChangePasswordScreen(forced: true);
    if (s.showWhatsNew) return WhatsNewScreen(onDone: s.markWhatsNewSeen);
    return ContactAskHost(child: MainShell(key: ValueKey(s.me!.id)));
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.deep,
      body: Center(child: const LogoPanel(width: 148)),
    );
  }
}
