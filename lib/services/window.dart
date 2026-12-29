import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/platform.dart';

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
  await windowManager.setTitle('السايح — إدارة المكتب');
  await windowManager.setMinimumSize(const Size(1100, 700));
}

/// يطبّق المقاس المختار. «تلقائي» = النافذة مكبَّرة على قد الشاشة.
Future<void> applyWindowSize(String v) async {
  if (!isDesktop) return;
  try {
    await windowManager.setFullScreen(v == 'full');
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
  await windowManager.setFullScreen(!await windowManager.isFullScreen());
}
