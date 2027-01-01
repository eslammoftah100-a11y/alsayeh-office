// 1.61 الكمبيوتر: رأس واحد الارتفاع في كل الشاشات، وأيقونات متوسطة بانحناءتين في كل الأقسام.
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/widgets/side_rail.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'frame_seam_test.dart' show open, grab, near;
import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;

RenderFixedHeader? header(WidgetTester t) {
  RenderFixedHeader? found;
  void visit(RenderObject o) {
    if (o is RenderFixedHeader) found ??= o;
    if (found == null) o.visitChildren(visit);
  }

  visit(t.binding.renderViews.first);
  return found;
}

void main() {
  setUpAll(loadFonts);

  for (final (w, k) in [(1426.0, 1.0), (1426.0, 1.24), (990.0, 1.24), (598.0, 1.0), (598.0, 1.24)]) {
    testWidgets('1.61: ارتفاع الرأس واحد في كل شاشة: عرض $w وخط $k', (t) async {
      debugDesktop = true;
      addTearDown(() {
        debugDesktop = null;
        t.view.reset();
      });
      await u.boot(t, 'navy_day');
      await t.runAsync(() => u.s.addDemoRequests());
      t.view.physicalSize = Size(w, 790);
      t.view.devicePixelRatio = 1;
      var seen = 0;
      final old = FlutterError.onError;
      final errs = <String>[];
      for (final e in u.screens.entries) {
        FlutterError.onError = (d) => errs.add('${e.key}: ${d.exceptionAsString().split('\n').first}');
        await t.pumpWidget(u.host(KeyedSubtree(key: UniqueKey(), child: e.value()), k));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 300));
        }
        FlutterError.onError = old;
        final h = header(t);
        if (h == null) continue;
        seen++;
        expect(h.size.height, kDesktopHeader, reason: e.key);
        expect(h.localToGlobal(Offset.zero).dy, 0, reason: e.key);
        expect(h.child!.size.height * h.scale, lessThanOrEqualTo(kDesktopHeader - 11), reason: e.key);
        // التصغير لاسم من نحو 95 حرفاً في معاينة ضيقة أو أصغر نافذة بأكبر خط فقط.
        expect(h.scale, e.key == 'file' && w < 1000 ? greaterThan(0.75) : 1, reason: e.key);
      }
      expect(seen, greaterThan(60));
      expect(errs, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 9)));
  }

  test('1.61: الأيقونات متوسطة، وانحناءة اللسان لا تلمس ركن الصفحة حتى في أقصر نافذة', () {
    for (final n in [5, 6]) {
      for (var h = 539.0; h < 1400; h += 1) {
        final g = RailGeometry.fit(h, kDesktopHeader, n);
        final over = g.top - kDesktopHeader, under = h - (g.topOf(n - 1) + g.item);
        expect(over, closeTo(under, 0.01));
        expect(over - kPageCurve - kTabCurve, greaterThan(8), reason: '$h');
        expect(g.item, inInclusiveRange(40, 72));
      }
    }
  });

  testWidgets('1.61: الركن الملفوف ثم الجزء العمودي ثم انحناءة اللسان نفسها في كل قسم، ومنها الرئيسية', (t) async {
    const dpr = 1.25;
    await open(t, 'navy_day', dpr, const Size(1920, 1032));
    final p = u.s.palette;
    final ch = p.ch.toARGB32() & 0xFFFFFF, bg = p.bg.toARGB32() & 0xFFFFFF;
    final shapes = <String>{};
    for (final i in [0, 1, 2, 3, 5, 4, 0]) {
      await t.tap(find.byKey(Key('rail-$i')));
      for (var k = 0; k < 4; k++) {
        await t.pump(const Duration(milliseconds: 300));
      }
      final f = await grab(t);
      final rail = f.w - (100 * dpr).round();
      final page = ((kTitleBarHeight + desktopHeaderHeight(dpr)) * dpr).round();
      final top = t.getRect(find.byKey(Key('rail-$i'))).top * dpr;
      // جزء عمودي بين الركن والانحناءة: غامق يمين الحافة وفاتح يسارها.
      for (var y = page + (27 * dpr).round(); y < top - 25 * dpr; y++) {
        expect(near(f.at(rail + 1, y), ch) && near(f.at(rail - 2, y), bg), isTrue, reason: '$i $y');
      }
      // شكل الانحناءة العلوية واحد في كل الأقسام.
      shapes.add([for (var d = 0; d < 32; d += 3) for (var x = 0; x < 32; x += 3) near(f.at(rail + x, (top - d).round() - 1), bg) ? 1 : 0].join());
    }
    expect(shapes, hasLength(1));
    expect(shapes.first, contains('1'));
  });

  testWidgets('1.61: المستطيلات الثلاثة أول صفحة الرئيسية وتبقى ظاهرة مع النزول', (t) async {
    await open(t, 'navy_day', 1.25, const Size(1920, 1032));
    final page = kTitleBarHeight + desktopHeaderHeight(1.25);
    for (final x in ['اضغط لعرض الملفات', 'اضغط لعرض المواعيد', 'اضغط لعرض القرارات']) {
      expect(t.getRect(find.text(x)).top, inInclusiveRange(page, page + 76));
    }
    await t.drag(find.byKey(const Key('desktop-home')), const Offset(0, -400));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('اضغط لعرض الملفات').hitTestable(), findsOneWidget);
    await t.tap(find.text('اضغط لعرض الملفات'));
    for (var k = 0; k < 4; k++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(MainShellState.current!.index, 2);
  });

  test('1.61: بنود الإصدار للكمبيوتر وحده', () {
    final n = kReleases.firstWhere((r) => r.version == '1.61');
    expect((n.version, n.build), ('1.61', 61));
    expect(n.mobile, isEmpty);
    debugDesktop = false;
    expect(kShownReleases.map((r) => r.version), isNot(contains('1.61')));
    debugDesktop = null;
  });
}
