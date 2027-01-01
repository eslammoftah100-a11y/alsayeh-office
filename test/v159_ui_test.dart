// 1.59: الشاشات الجديدة والمتغيرة بالضغط الفعلي، موبايل وكمبيوتر.
import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/screens/docs_screen.dart';
import 'package:alsayeh_office/screens/login_screen.dart';
import 'package:alsayeh_office/screens/new_file_screen.dart';
import 'package:alsayeh_office/screens/request_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/services/file_drop.dart';
import 'package:alsayeh_office/widgets/nav.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph, debugDisableShadows;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;
import 'v159_test.dart' show NodeServer, real;

Future<void> size(WidgetTester t, bool desk, [Size? sz]) async {
  debugDesktop = desk;
  t.view.physicalSize = sz ?? (desk ? const Size(1536, 793) : const Size(393, 851));
  t.view.devicePixelRatio = 1;
  addTearDown(() {
    t.view.reset();
    debugDesktop = null;
  });
}

Future<void> wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await t.runAsync(() async {
    for (final e in t.allElements.toList()) {
      if (e.widget is Image) await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
    }
  });
  // الظلال كما تظهر على الجهاز (تُرسم في الاختبار إطاراً أسود).
  debugDisableShadows = false;
  for (final o in t.allRenderObjects) {
    o.markNeedsPaint();
  }
  await t.pump(const Duration(milliseconds: 100));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/screens/159_$name.png'));
  debugDisableShadows = true;
}

Finder field(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is AppField && w.label == label), matching: find.byType(EditableText));

void main() {
  setUpAll(loadFonts);

  for (final desk in [false, true]) {
    final k = desk ? 'desk' : 'mob';
    testWidgets('1.59 $k: أول فتح يطلب البريد، يتأكد بالكود، ثم كود الطوارئ، ثم استعادة كلمة المرور من شاشة الدخول', (t) async {
      await size(t, desk);
      late NodeServer srv;
      await t.runAsync(() async {
        srv = await NodeServer.start();
        final a = await real(srv, 'ui0$k');
        await a.createOwner(name: 'إسلام السايح', phone: kOwnerPhone, password: 'maktab7349');
        await a.repo.sync();
        u.s = await real(srv, 'ui$k');
        await u.s.loginAsync(kOwnerPhone, 'maktab7349');
        await u.s.markWhatsNewSeen();
      });
      addTearDown(srv.stop);
      await t.pumpWidget(u.host(const MainShell(), 1));
      await wait(t, 10);
      expect(find.text('اضغط هنا لإضافة البريد الإلكتروني'), findsOneWidget);
      await shot(t, '${k}_email_notice');
      await t.tap(find.text('اضغط هنا لإضافة البريد الإلكتروني'));
      await wait(t);
      await t.enterText(field('البريد الإلكتروني'), 'owner@example.com');
      await t.enterText(field('كلمة السر الحالية'), 'maktab7349');
      await t.tap(find.text('إرسال الكود'));
      await wait(t);
      final code = (await t.runAsync(() => srv.lastCode('owner@example.com')))!;
      await shot(t, '${k}_email_code');
      await t.enterText(find.byType(EditableText).last, code);
      await t.tap(find.byType(PBtn).last);
      await wait(t, 10);
      expect(u.s.me!.emailOk, isTrue);
      expect(find.text('إصدار كود الطوارئ'), findsWidgets);
      await shot(t, '${k}_emergency_notice');
      await t.tap(find.text('إصدار كود الطوارئ').last);
      await wait(t);
      await shot(t, '${k}_emergency_ask');
      await t.enterText(field('كلمة السر الحالية'), 'maktab7349');
      await t.tap(find.text('إصدار الكود'));
      await wait(t);
      expect(find.textContaining(RegExp(r'([A-Z2-9]{4}-){4}[A-Z2-9]{4}')), findsOneWidget);
      await shot(t, '${k}_emergency');

      await t.runAsync(() => u.s.logout());
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const LoginScreen(), 1)));
      await wait(t, 10);
      await t.ensureVisible(find.byKey(const Key('forgot-password')));
      await wait(t, 1);
      await shot(t, '${k}_login');
      await t.tap(find.byKey(const Key('forgot-password')));
      await wait(t);
      await t.enterText(find.byType(EditableText).hitTestable().first, kOwnerPhone);
      await t.tap(find.byKey(const Key('recover-next')));
      await wait(t);
      final c2 = (await t.runAsync(() => srv.lastCode('owner@example.com')))!;
      await t.enterText(find.byType(EditableText).hitTestable().last, c2);
      await shot(t, '${k}_recover_code');
      await t.tap(find.byKey(const Key('recover-next')));
      await wait(t);
      final pws = find.byType(EditableText).hitTestable();
      await t.enterText(pws.at(0), 'jadida2580');
      await t.enterText(pws.at(1), 'jadida2580');
      await shot(t, '${k}_recover_new');
      await t.tap(find.byKey(const Key('recover-next')));
      await wait(t, 2);
      if (desk) await t.tap(find.text('تأكيد').last);
      await wait(t, 12);
      expect(u.s.me?.phone, kOwnerPhone);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('1.59 $k: الخروج من شاشة فيها كتابة لم تُحفظ يسأل أولاً', (t) async {
      await size(t, desk);
      await u.boot(t, 'charcoal_day');
      await t.pumpWidget(u.host(Builder(builder: (c) => Scaffold(body: Column(children: [
        TextButton(onPressed: () => pushFull(c, RequestFillScreen(templateId: 'eta-1-appeal-petition', fileId: u.f)), child: const Text('open')),
        TextButton(onPressed: () => pushFull(c, const NewFileScreen()), child: const Text('openfile')),
      ]))), 1));
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      for (final b in ['open', 'openfile']) {
        await t.tap(find.text(b));
        await wait(t);
        await nav.maybePop();
        await wait(t);
        expect(find.text(b), findsOneWidget, reason: 'بلا كتابة: رجوع مباشر');
        await t.tap(find.text(b));
        await wait(t);
        await t.enterText(find.byType(EditableText).at(1), '5');
        await wait(t, 2);
        await nav.maybePop();
        await wait(t);
        expect(find.text('الخروج بدون حفظ؟'), findsOneWidget, reason: b);
        if (b == 'open') await shot(t, '${k}_unsaved');
        await t.tap(find.text('خروج بدون حفظ').last);
        await wait(t);
        expect(find.text(b).hitTestable(), findsOneWidget);
      }
    });

    testWidgets('1.59 $k: قائمة المأموريات في القالب: مأمورية الملف أولاً، بحث، واختيار', (t) async {
      await size(t, desk);
      await u.boot(t, 'charcoal_day');
      await t.pumpWidget(u.host(RequestFillScreen(templateId: 'eta-1-accounts', fileId: u.f), 1));
      await wait(t);
      await t.tap(find.byKey(const Key('office-office')));
      await wait(t);
      await shot(t, '${k}_office_list');
      await t.enterText(find.byKey(const Key('office-search')).hitTestable(), 'الجمرك');
      await wait(t);
      final opt = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('office-opt-'));
      expect(opt, findsWidgets);
      await t.tap(opt.first);
      await wait(t);
      expect(find.byKey(const Key('office-search')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('office-office')), matching: find.textContaining('الجمرك')), findsWidgets);
    });
  }

  testWidgets('1.59: «القوالب» و«الطلبات المقدمة» بزر مزدوج، والأقسام والنوع والحالة تصفّي، والتصدير', (t) async {
    await size(t, true);
    await u.boot(t, 'navy_day');
    await t.runAsync(() => u.s.addDemoRequests());
    await t.pumpWidget(u.host(const MainShell(), 1));
    await wait(t);
    await t.tap(find.byKey(const Key('rail-5')));
    await wait(t);
    await t.tap(find.textContaining('الطلبات المقدمة').hitTestable().first);
    await wait(t);
    expect(find.byKey(const Key('export-requests')), findsOneWidget);
    expect(t.getRect(find.byKey(const Key('export-requests'))).left, lessThan(60), reason: 'أقصى اليسار');
    await t.tap(find.textContaining('التسجيل (').hitTestable().first);
    await wait(t);
    await shot(t, 'desk_requests');
    await t.tap(find.byKey(const Key('type-menu')));
    await wait(t);
    await shot(t, 'desk_requests_types');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await wait(t);
    await t.tap(find.byKey(const Key('export-requests')));
    await wait(t);
    expect(find.textContaining('PDF'), findsWidgets);
    expect(find.textContaining('Excel'), findsWidgets);
    await shot(t, 'desk_requests_export');
  });

  testWidgets('1.59: كلمة البحث مظللة في السجلات نهاراً وليلاً على الكمبيوتر وحده', (t) async {
    for (final (desk, theme) in [(true, 'navy_day'), (true, 'navy_night'), (false, 'charcoal_day')]) {
      await size(t, desk);
      await u.boot(t, theme);
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const MainShell(), 1)));
      await wait(t);
      if (desk) {
        await t.tap(find.byKey(const Key('rail-2')));
      } else {
        MainShellState.current!.select(2);
      }
      await wait(t);
      await t.enterText(find.byType(EditableText).hitTestable().first, 'النور');
      await wait(t);
      var lit = 0;
      for (final r in t.allRenderObjects.whereType<RenderParagraph>()) {
        r.text.visitChildren((x) {
          if (x is TextSpan && x.text == 'النور' && x.style?.backgroundColor != null) lit++;
          return true;
        });
      }
      expect(lit > 0, desk, reason: theme);
      if (desk) await shot(t, 'desk_search_$theme');
    }
  });

  testWidgets('1.59: السحب والإفلات في مستندات الملف: الإطار عند المرور، ثم خطوات الإضافة', (t) async {
    await size(t, true);
    await u.boot(t, 'navy_day');
    await t.pumpWidget(u.host(const MainShell(), 1));
    await wait(t);
    MainShellState.current!.openIn(2, DocsScreen(fileId: u.f));
    await wait(t);
    final c = t.getCenter(find.byType(DropZone).hitTestable());
    Future<void> native(String m, Object? a) => t.binding.defaultBinaryMessenger.handlePlatformMessage('alsayeh/drop', const StandardMethodCodec().encodeMethodCall(MethodCall(m, a)), (_) {});
    await native('over', {'x': c.dx, 'y': c.dy});
    await wait(t, 2);
    await shot(t, 'desk_drop');
    expect(find.textContaining('أفلت'), findsOneWidget);
    await native('leave', null);
    await wait(t, 2);
    expect(find.textContaining('أفلت'), findsNothing);
  });

  testWidgets('1.59: زر الإضافة أعلى اليسار على الكمبيوتر وأسفل الشاشة على الموبايل', (t) async {
    for (final desk in [true, false]) {
      await size(t, desk);
      await u.boot(t, 'navy_day');
      await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: u.host(const MainShell(), 1)));
      await wait(t);
      for (final (i, label) in [(1, 'عميل جديد'), (2, 'ملف جديد'), (3, 'تسجيل نموذج أو قرار أو حكم')]) {
        MainShellState.current!.select(i);
        await wait(t);
        final r = t.getRect(find.text(label).hitTestable().first);
        desk ? expect(r.bottom, lessThan(60), reason: label) : expect(r.top, greaterThan(600), reason: label);
        if (desk) expect(r.left, lessThan(200), reason: label);
      }
    }
  });

  testWidgets('1.59: تعديل الخانة نفسها من جهازين يظهر للاختيار', (t) async {
    await size(t, true);
    late NodeServer srv;
    await t.runAsync(() async {
      srv = await NodeServer.start();
      final a = await real(srv, 'c1');
      await a.createOwner(name: 'إسلام السايح', phone: kOwnerPhone, password: 'maktab7349');
      await a.saveClient(Client(id: 'c1', name: 'شركة النور', phones: ['01000000001']));
      await a.repo.sync();
      u.s = await real(srv, 'c2');
      await u.s.loginAsync(kOwnerPhone, 'maktab7349');
      await u.s.markWhatsNewSeen();
      a.clients.single.profession = 'تجارة';
      await a.saveClient(a.clients.single);
      await a.repo.sync();
      u.s.clients.single.profession = 'مقاولات';
      await u.s.saveClient(u.s.clients.single);
      for (var i = 0; i < 3; i++) {
        await u.s.repo.sync();
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    addTearDown(srv.stop);
    expect(u.s.clashes, hasLength(1));
    u.s.emailPrompted = u.s.emergencyPrompted = true;
    await t.pumpWidget(u.host(const MainShell(), 1));
    await wait(t, 10);
    await shot(t, 'desk_clash');
    expect(find.textContaining('شركة النور'), findsWidgets);
    expect(find.text('مقاولات'), findsWidgets);
    expect(find.text('تجارة'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });
}
