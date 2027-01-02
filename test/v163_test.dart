// 1.63 الكمبيوتر: «ما الجديد» بشكل شاشة الدخول، كل التعديلات بلا تمرير ولا قص ولا تداخل في أي مقاس.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alsayeh_office/core/palette.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/local_repository.dart';
import 'package:alsayeh_office/data/releases.dart';
import 'package:alsayeh_office/main.dart' show AlsayehApp, splashHold;
import 'package:alsayeh_office/screens/guide_screens.dart';
import 'package:alsayeh_office/screens/whats_new_desktop.dart';
import 'package:alsayeh_office/services/window.dart';
import 'package:alsayeh_office/state/app_state.dart';
import 'package:alsayeh_office/widgets/gate.dart';
import 'package:alsayeh_office/widgets/keyboard_nav.dart';
import 'package:alsayeh_office/widgets/title_bar.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens_test.dart' show loadFonts;

const shots = bool.fromEnvironment('SHOTS163');
late AppState s;

Future<void> save(WidgetTester t, String name) async {
  if (!shots) return;
  await t.runAsync(() async {
    for (final e in t.allElements.toList()) {
      if (e.widget is Image) await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
    }
  });
  debugDisableShadows = false;
  for (final o in t.allRenderObjects) {
    o.markNeedsPaint();
  }
  await t.pump(const Duration(milliseconds: 100));
  final view = t.binding.renderViews.first;
  await t.runAsync(() async {
    final img = await (view.debugLayer! as OffsetLayer).toImage(Offset.zero & view.configuration.toPhysicalSize(view.size));
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File('build/screens/v163/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png.buffer.asUint8List());
    img.dispose();
  });
  debugDisableShadows = true;
}

Future<void> boot(WidgetTester t, {bool navy = false, String theme = 'navy_day', int seen = 62}) async {
  debugDesktop = true;
  customTitleBar.value = true;
  addTearDown(() {
    debugDesktop = null;
    customTitleBar.value = false;
    t.view.reset();
  });
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({'firstOpenDone': true, 'biometricAsked': true, 'themeId': theme, 'sessionUserId': 'm1', 'lastBackupAt': DateTime.now().toIso8601String(), 'lastSeenBuild-m1': seen});
    s = AppState(repository: LocalRepository(rootOverride: Directory.systemTemp.createTempSync('v163')), demoMode: true);
    await s.init();
    s.gateNavy = navy;
  });
}

void window(WidgetTester t, Size physical, double dpr) {
  t.view.physicalSize = physical;
  t.view.devicePixelRatio = dpr;
}

Widget app(ReleaseNote r, double scale, [VoidCallback? done]) => ChangeNotifierProvider.value(
  value: s,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(s.palette),
    locale: const Locale('ar', 'EG'),
    supportedLocales: const [Locale('ar', 'EG')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (c, child) => MediaQuery(
      data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
      child: TitleFrame(palette: gatePalette, child: KeyboardNav(child: child!)),
    ),
    home: WhatsNewDesktop(release: r, onDone: done ?? () {}),
  ),
);

/// يفحص ما رُسم فعلاً، ويعيد تكبير الخط الفعلي.
double check(WidgetTester t, ReleaseNote r, double own, String at) {
  expect(t.takeException(), isNull, reason: at);
  expect(find.byType(Scrollable), findsNothing, reason: at);
  final win = Offset(0, kTitleBarHeight) & Size(t.view.physicalSize.width / t.view.devicePixelRatio, t.view.physicalSize.height / t.view.devicePixelRatio - kTitleBarHeight);
  final card = t.getRect(find.byKey(const Key('gate-card')));
  final logo = t.getRect(find.byKey(const Key('news-logo')));
  final title = t.getRect(find.byKey(const Key('news-title'))).expandToInclude(t.getRect(find.text('الإصدار ${r.version}')));
  final btn = t.getRect(find.widgetWithText(GoldBtn, 'متابعة'));
  void inside(Rect a, Rect b, String what) => expect(b.inflate(0.01).contains(a.topLeft) && b.inflate(0.01).contains(a.bottomRight), isTrue, reason: '$at: $what $a خارج $b');
  void apart(Rect a, Rect b, String what) => expect(a.overlaps(b), isFalse, reason: '$at: $what $a فوق $b');
  for (final (x, n) in [(card, 'البطاقة'), (logo, 'الشعار'), (title, 'العنوان')]) {
    inside(x, win.deflate(8), n);
  }
  apart(logo.inflate(6), card, 'الشعار والبطاقة');
  apart(logo.inflate(6), title, 'الشعار والعنوان');
  apart(title, card, 'العنوان والبطاقة');
  expect(logo.width, greaterThan(win.height < 600 ? 60 : 70), reason: '$at: الشعار واضح');
  expect(logo.left, lessThan(30));
  expect((card.center.dx - win.center.dx).abs(), lessThan(0.6));
  expect((btn.center.dx - card.center.dx).abs(), lessThan(0.6));
  expect((btn.width, btn.height), (200, 44));
  inside(btn, card, 'الزر');
  final texts = <Rect>[];
  for (final item in r.shown) {
    final f = find.descendant(of: find.byKey(const Key('gate-card')), matching: find.text(item));
    expect(f, findsOneWidget, reason: '$at: $item');
    final box = t.getRect(f);
    inside(box, card.deflate(20), item);
    apart(box, btn.inflate(8), item);
    final p = t.renderObject<RenderParagraph>(find.descendant(of: f, matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    expect(p.size.height, closeTo(p.getMaxIntrinsicHeight(p.size.width), 0.6), reason: '$at: $item مقصوص');
    for (final o in texts) {
      apart(box.deflate(0.1), o, item);
    }
    texts.add(box);
  }
  final art = t.widget<CustomPaint>(find.byKey(const Key('gate-art'))).painter! as GateArt;
  for (final (_, c, z, _) in art.visible(win.size)) {
    final a = Rect.fromCenter(center: c + win.topLeft, width: z, height: z);
    for (final x in [card, logo, title]) {
      apart(a, x, 'رسمة');
    }
  }
  expect(art.visible(win.size), isNotEmpty, reason: '$at: الرسومات');
  final k = MediaQuery.textScalerOf(t.element(find.byKey(const Key('news-title')))).scale(1);
  return k / own;
}

void main() {
  setUpAll(loadFonts);
  ReleaseNote note(String v) => kReleases.firstWhere((r) => r.version == v);

  // (بكسل، تكبير ويندوز): أصغر نافذة، والشاشات الشائعة، وملء الشاشة.
  const windows = [
    (Size(1100, 700), 1.0), (Size(1375, 875), 1.25), (Size(1650, 1050), 1.5), (Size(1366, 728), 1.0), (Size(1366, 728), 1.25),
    (Size(1536, 864), 1.0), (Size(1920, 1080), 1.25), (Size(1920, 1032), 1.0), (Size(1920, 1032), 1.25), (Size(1920, 1032), 1.5), (Size(1920, 1080), 1.0), (Size(1920, 1080), 1.5), (Size(2560, 1440), 1.0), (Size(3840, 2160), 1.5),
  ];
  for (final (size, dpr) in windows) {
    testWidgets('1.63: كل الإصدارات في ${size.width.round()}×${size.height.round()} بتكبير ${(dpr * 100).round()}%', (t) async {
      await boot(t);
      window(t, size, dpr);
      for (final scale in [1.0, 1.24, 1.5]) {
        var least = 1.0;
        var who = '';
        for (final r in kReleases) {
          await t.pumpWidget(app(r, scale));
          await t.pump(const Duration(milliseconds: 400));
          final k = check(t, r, scale, '${r.version} بخط $scale');
          if (k < least) (least, who) = (k, r.version);
        }
        if (least < 1) debugPrint('${size.width.round()}x${size.height.round()}@$dpr خط $scale: أصغر ${(least * 100).round()}% من المختار ($who) = ${(13 * scale * least).toStringAsFixed(1)}');
        // الكلام لا ينزل عن مقاس مقروء مهما كثرت التعديلات.
        expect(13 * scale * least, greaterThan(size == const Size(1366, 728) && dpr == 1.25 ? 9.5 : 11), reason: who);
      }
    });
  }

  testWidgets('1.63: المقاس الأدنى، ثم تطول البطاقة، ثم عمودان', (t) async {
    await boot(t);
    window(t, const Size(1920, 1032), 1.25);
    Future<Rect> card(ReleaseNote r) async {
      await t.pumpWidget(app(r, 1));
      await t.pump(const Duration(milliseconds: 400));
      return t.getRect(find.byKey(const Key('gate-card')));
    }

    final few = await card(const ReleaseNote('9', 9, ['بند واحد']));
    expect((few.width, few.height), (kNewsCard, kNewsCardMin));
    expect((await card(note('1.62'))).width, kNewsCard);
    final more = await card(ReleaseNote('9', 9, [for (var i = 0; i < 14; i++) 'تعديل رقم $i']));
    expect(more.width, kNewsCard);
    expect(more.height, greaterThan(few.height));
    expect((await card(note('1.59'))).width, kNewsCardWide);
  });

  testWidgets('1.63: تتبع حجم النافذة لحظياً من أصغرها إلى ملء الشاشة', (t) async {
    await boot(t);
    window(t, const Size(1920, 1080), 1);
    for (final v in ['1.62', '1.59']) {
      await t.pumpWidget(app(note(v), 1));
      for (var w = 1920.0, h = 1080.0; w >= 1100; w -= 41, h = (h - 19).clamp(700, 1080)) {
        window(t, Size(w, h), 1);
        await t.pump();
        check(t, note(v), 1, '$v ${w}x$h');
      }
    }
  });

  testWidgets('1.63: في البرنامج نفسه: تظهر مرة بعد التحديث، وشريط العنوان كحلي، و«متابعة» تفتح الرئيسية', (t) async {
    await boot(t, theme: 'green_day');
    window(t, const Size(1920, 1032), 1.25);
    splashHold.value = false;
    await t.pumpWidget(ChangeNotifierProvider.value(value: s, child: const AlsayehApp()));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(WhatsNewScreen), findsOneWidget);
    expect(find.byType(WhatsNewDesktop), findsOneWidget);
    expect(find.text('تمام'), findsNothing);
    expect(t.widget<TitleFrame>(find.byType(TitleFrame)).palette.id, 'navy_day');
    check(t, kCurrentRelease, 1, 'البرنامج');
    await t.tap(find.text('متابعة'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(WhatsNewScreen), findsNothing);
    expect(s.showWhatsNew, isFalse);
    expect(t.widget<TitleFrame>(find.byType(TitleFrame)).palette.id, 'green_day');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('1.63: الموبايل كما هو: «تمام» والقائمة', (t) async {
    await boot(t);
    debugDesktop = false;
    window(t, const Size(393, 851), 1);
    await t.pumpWidget(ChangeNotifierProvider.value(value: s, child: MaterialApp(theme: buildTheme(s.palette), locale: const Locale('ar', 'EG'), supportedLocales: const [Locale('ar', 'EG')], localizationsDelegates: GlobalMaterialLocalizations.delegates, home: WhatsNewScreen(onDone: () {}))));
    expect(find.text('تمام'), findsOneWidget);
    expect(find.byType(WhatsNewDesktop), findsNothing);
    expect(kShownReleases.any((r) => r.version == '1.63'), isFalse);
  });

  testWidgets('1.63: الصور', (t) async {
    for (final navy in [false, true]) {
      await boot(t, navy: navy);
      final c = navy ? 'كحلي' : 'فاتح';
      for (final (name, size, dpr, v, scale) in [
        ('1.62 نافذة مكبرة', const Size(1920, 1032), 1.25, '1.62', 1.0),
        ('1.63 نافذة مكبرة', const Size(1920, 1032), 1.25, '1.63', 1.0),
        ('1.59 بـ22 بنداً نافذة مكبرة', const Size(1920, 1032), 1.25, '1.59', 1.0),
        ('1.59 أصغر نافذة', const Size(1375, 875), 1.25, '1.59', 1.0),
        ('1.62 أصغر نافذة', const Size(1375, 875), 1.25, '1.62', 1.0),
        ('1.59 أصغر نافذة وأكبر خط', const Size(1375, 875), 1.25, '1.59', 1.24),
        ('1.59 ملء الشاشة 100%', const Size(1920, 1080), 1.0, '1.59', 1.0),
        ('1.59 تكبير 150%', const Size(1920, 1032), 1.5, '1.59', 1.0),
      ]) {
        window(t, size, dpr);
        await t.pumpWidget(app(note(v), scale));
        await t.pump(const Duration(milliseconds: 400));
        check(t, note(v), scale, name);
        await save(t, '$name - $c');
      }
    }
  }, skip: !shots);
}
