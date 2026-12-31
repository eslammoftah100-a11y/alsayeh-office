import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../core/platform.dart';
import '../widgets/title_bar.dart';
import '../widgets/ui.dart';

/// متصفح التطبيق، لإظهار تأكيد الخروج من خارج الشاشات.
final appNavigator = GlobalKey<NavigatorState>();

/// شريط العنوان المرسوم من البرنامج مفعّل (على ويندوز فقط، لا في الاختبارات).
final customTitleBar = ValueNotifier<bool>(false);

/// ملء الشاشة: يختفي شريط العنوان.
final windowFullScreen = ValueNotifier<bool>(false);

/// زر إغلاق نافذة ويندوز (X): يسأل قبل الخروج.
class _CloseGuard with WindowListener {
  bool _asking = false;
  @override
  void onWindowClose() async {
    final context = appNavigator.currentContext;
    if (context == null) {
      await _quit();
      return;
    }
    if (_asking) return;
    _asking = true;
    final ok = await confirm(context, 'هل تريد الخروج من البرنامج؟', 'هتقفل البرنامج، وبياناتك محفوظة وتسجيل دخولك يبقى كما هو.', yes: 'خروج');
    _asking = false;
    if (ok) await _quit();
  }

  /// تختفي النافذة فوراً، ثم يُستكمل الحفظ والمزامنة، ثم ينتهي البرنامج.
  Future<void> _quit() async {
    // مهلة قصوى حتى لا تبقى العملية معلقة في الخلفية.
    Timer(const Duration(seconds: 30), () => exit(0));
    try {
      await windowManager.hide();
    } catch (_) {}
    try {
      await onQuit?.call().timeout(const Duration(seconds: 25));
    } catch (_) {}
    await windowManager.destroy();
  }
}

/// ما يُستكمل بعد اختفاء النافذة وقبل إنهاء البرنامج.
Future<void> Function()? onQuit;

final _closeGuard = _CloseGuard();

/// مقاسات النافذة المتاحة على الكمبيوتر.
const Map<String, String> kWindowSizes = {
  'auto': 'تلقائي',
  '1366x768': '1366 × 768',
  '1600x900': '1600 × 900',
  '1920x1080': '1920 × 1080',
  'full': 'ملء الشاشة',
};

Future<void> initWindow() async {
  if (!isDesktop) return;
  await windowManager.ensureInitialized();
  await windowManager.setTitle(kWindowTitle);
  // ويندوز 10 لا يلوّن شريطه، فيُخفى ويرسمه البرنامج (lib/widgets/title_bar.dart).
  await windowManager.setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility: false);
  customTitleBar.value = true;
  await windowManager.setMinimumSize(const Size(1100, 700));
  windowManager.addListener(_closeGuard);
  await windowManager.setPreventClose(true);
}

/// المقاس المحفوظ على هذا الجهاز («تلقائي» = مكبَّرة على قد الشاشة).
Future<String> savedWindowSize() async {
  if (!isDesktop) return 'auto';
  return (await SharedPreferences.getInstance()).getString('windowSize') ?? 'auto';
}

/// يطبّق المقاس المختار. «تلقائي» = النافذة مكبَّرة على قد الشاشة.
Future<void> applyWindowSize(String v) async {
  if (!isDesktop) return;
  try {
    await windowManager.setFullScreen(v == 'full');
    windowFullScreen.value = v == 'full';
    if (v == 'full') return;
    if (v == 'auto') return await windowManager.maximize();
    final wh = v.split('x').map(double.parse).toList();
    await windowManager.unmaximize();
    await windowManager.setSize(Size(wh[0], wh[1]));
    await windowManager.center();
  } catch (_) {}
}

Future<void> toggleFullScreen() async {
  if (!isDesktop) return;
  final full = !await windowManager.isFullScreen();
  await windowManager.setFullScreen(full);
  windowFullScreen.value = full;
}
