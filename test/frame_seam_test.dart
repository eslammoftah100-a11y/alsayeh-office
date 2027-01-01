// 1.60: إطار الكمبيوتر (القائمة والرأس والشريط الأيسر) قطعة واحدة: فحص بكسلات حافتي الصفحة
// بكل تكبير لويندوز وكل لون، والشاشة ثابتة وأثناء التنقل بالماوس وبـTab السريع.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/widgets/keyboard_nav.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;

class Frame {
  Frame(this.w, this.h, this.px);
  final int w, h;
  final Uint8List px;
  int at(int x, int y) {
    final i = (y * w + x) * 4;
    return px[i] << 16 | px[i + 1] << 8 | px[i + 2];
  }
}

const shots = String.fromEnvironment('SHOTS');

Future<Frame> grab(WidgetTester t, [String? name]) async {
  final view = t.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  return (await t.runAsync(() async {
    final img = await layer.toImage(Offset.zero & view.configuration.toPhysicalSize(view.size));
    final d = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    if (shots != '' && name != null) {
      final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('build/screens/$shots$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png.buffer.asUint8List());
    }
    final f = Frame(img.width, img.height, d.buffer.asUint8List());
    img.dispose();
    return f;
  }))!;
}

bool near(int a, int b) => ((a >> 16) - (b >> 16)).abs() <= 1 && ((a >> 8 & 255) - (b >> 8 & 255)).abs() <= 1 && ((a & 255) - (b & 255)).abs() <= 1;

/// بكسلات شاذة عند حافتي الصفحة: الشريط الأيسر كله، وصفوف الرأس على الناحيتين.
/// [sliding]: كلام المعاينة يعبر الحافة وهي تنزلق، فلا يُحسب.
int bad(Frame f, double dpr, AppPalette p, {bool sliding = false}) {
  final ch = p.ch.toARGB32() & 0xFFFFFF;
  final strip = (10 * dpr).round(), rail = f.w - (100 * dpr).round();
  final top = (20 * dpr).round(), head = ((kTitleBarHeight + 60) * dpr).round();
  var n = 0;
  for (var y = top; y < f.h; y++) {
    for (var x = 0; x < strip - 1; x++) {
      if (!near(f.at(x, y), ch)) n++;
    }
  }
  for (var y = (kTitleBarHeight * dpr).round() - 3; y < head; y++) {
    for (var x = strip - 1; x < strip + 6 && !sliding; x++) {
      if (!near(f.at(x, y), ch)) n++;
    }
    for (var x = rail - 6; x < rail + 6; x++) {
      if (!near(f.at(x, y), ch)) n++;
    }
  }
  // صف كامل أعلى الرأس من أول الشاشة لآخر القائمة: لون واحد، والمعاينة والفاصل من ضمنه.
  for (var y = ((kTitleBarHeight + 2) * dpr).round(); y < ((kTitleBarHeight + 8) * dpr).round(); y++) {
    for (var x = 0; x < f.w; x++) {
      if (!near(f.at(x, y), ch)) n++;
    }
  }
  return n;
}

/// والشاشة ثابتة: حافتا الرأس كله حتى بداية انحناءة الصفحة، والتصاق لسان القسم بصفحته.
int joints(WidgetTester t, Frame f, double dpr, AppPalette p) {
  final ch = p.ch.toARGB32() & 0xFFFFFF, bg = p.bg.toARGB32() & 0xFFFFFF;
  final strip = (10 * dpr).round(), rail = f.w - (100 * dpr).round();
  final head = t.getRect(find.byType(HeaderFrame).hitTestable().first);
  final home = MainShellState.current!.index == 0;
  var n = 0;
  for (var y = (head.top * dpr).round(); y < ((head.bottom + 3) * dpr).floor(); y++) {
    if (!near(f.at(strip, y), ch)) n++;
    if (!home && !near(f.at(rail - 1, y), ch)) n++;
    if (!home && !near(f.at(rail, y), ch)) n++;
  }
  final tab = t.getRect(find.byKey(Key('rail-${MainShellState.current!.index}')));
  for (var y = ((tab.top + 4) * dpr).ceil(); y < ((tab.bottom - 4) * dpr).floor(); y++) {
    for (var x = rail - 3; x < rail + 4; x++) {
      if (!near(f.at(x, y), bg)) n++;
    }
  }
  return n;
}

Future<void> open(WidgetTester t, String theme, double dpr, Size size) async {
  debugDesktop = true;
  customTitleBar.value = true;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = dpr;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('window_manager'), (c) async => c.method == 'isMaximized' ? true : null);
  addTearDown(() {
    t.view.reset();
    debugDesktop = null;
    customTitleBar.value = false;
  });
  await u.boot(t, theme);
  await t.runAsync(() => u.s.addDemoRequests());
  await t.pumpWidget(ChangeNotifierProvider<AppState>.value(
    value: u.s,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(u.s.palette),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorKey: appNavigator,
      builder: (_, child) => TitleFrame(palette: u.s.palette, child: KeyboardNav(child: child!)),
      home: const MainShell(),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 200));
  }
  await t.runAsync(() async {
    for (final e in t.allElements.toList()) {
      if (e.widget is Image) await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
    }
  });
  await t.pump();
}

void main() {
  setUpAll(loadFonts);
  const size = Size(1920, 1032);
  final themes = const String.fromEnvironment('THEMES', defaultValue: 'navy_day,navy_night,green_day').split(',');
  for (final dpr in const [1.0, 1.25, 1.5, 1.1, 1.75]) {
    for (final theme in themes) {
      testWidgets('1.60 الإطار قطعة واحدة: $theme بتكبير ${(dpr * 100).round()}%', (t) async {
        await open(t, theme, dpr, size);
        expect(u.s.palette.id, theme);
        final p = u.s.palette;
        final tag = '${theme}_${(dpr * 100).round()}_';
        final found = <String, int>{};
        Future<void> check(String name, [bool save = false]) async {
          final f = await grab(t, save ? '$tag$name' : null);
          var n = bad(f, dpr, p, sliding: name.contains('pane_'));
          if (name.startsWith('rest')) n += joints(t, f, dpr, p);
          if (n > 0) found[name] = n;
        }

        await check('rest_home', true);
        // بالماوس: كل قسم، أثناء الظهور وبعده.
        for (final i in [1, 2, 3, 5, 4, 0]) {
          await t.tap(find.byKey(Key('rail-$i')));
          await t.pump();
          for (final ms in [40, 60, 80]) {
            await t.pump(Duration(milliseconds: ms));
            await check('mouse_${i}_$ms', i == 2);
          }
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
          await check('rest_$i', i == 2);
        }
        // Tab السريع والمستمر.
        for (final gap in [33, 90]) {
          for (var k = 0; k < 9; k++) {
            await t.sendKeyEvent(LogicalKeyboardKey.tab);
            await t.pump();
            await t.pump(Duration(milliseconds: gap));
            await check('tab${gap}_$k', k >= 7);
            // بعد أول ضغطة: القسم كامل الوضوح من أول إطار، لا كلام فوق كلام.
            if (k > 0) expect(find.byWidgetPredicate((w) => w is RawImage && w.fit == BoxFit.none), findsNothing);
          }
          await t.pump(const Duration(milliseconds: 500));
          await t.pump(const Duration(milliseconds: 500));
          await check('after_tab$gap');
        }
        // المعاينة تنزلق وتُغلق بجوار القائمة.
        MainShellState.current!.select(2, reset: true);
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        MainShellState.current!.showPreview(FileScreen(fileId: u.f), u.f);
        await t.pump();
        for (final ms in [50, 70, 90, 110, 120]) {
          await t.pump(Duration(milliseconds: ms));
          await check('pane_$ms', true);
        }
        await t.pump(const Duration(milliseconds: 500));
        await check('pane', true);
        MainShellState.current!.back();
        await t.pump();
        for (final ms in [50, 70, 90, 110, 120]) {
          await t.pump(Duration(milliseconds: ms));
          await check('unpane_$ms');
        }
        await t.pump(const Duration(milliseconds: 500));
        // صفحة داخلية تفتح وترجع داخل «الخيارات».
        await t.tap(find.byKey(const Key('rail-4')));
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        MainShellState.current!.openHere(const HolidaysScreen());
        await t.pump();
        for (final ms in [40, 60, 60, 80]) {
          await t.pump(Duration(milliseconds: ms));
          await check('push_$ms', ms == 80);
        }
        await t.pump(const Duration(milliseconds: 500));
        await check('pushed');
        MainShellState.current!.back();
        await t.pump();
        for (final ms in [40, 60, 60, 80]) {
          await t.pump(Duration(milliseconds: ms));
          await check('pop_$ms');
        }
        await t.pump(const Duration(milliseconds: 500));
        expect(found, isEmpty);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
