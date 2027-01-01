// 1.60 الكمبيوتر: كل قسم يبدأ من أوله، والكتابة غير المحفوظة لا تضيع بلا سؤال، و«آخر ما بحثت عنه» لكل قسم.
import 'package:alsayeh_office/core/platform.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:alsayeh_office/screens/file_screen.dart';
import 'package:alsayeh_office/screens/files_screen.dart';
import 'package:alsayeh_office/screens/forms_screen.dart';
import 'package:alsayeh_office/screens/library_screen.dart';
import 'package:alsayeh_office/screens/mail_screen.dart';
import 'package:alsayeh_office/screens/search_screen.dart';
import 'package:alsayeh_office/screens/settings_screens.dart';
import 'package:alsayeh_office/screens/shell.dart';
import 'package:alsayeh_office/screens/tasks_screen.dart';
import 'package:alsayeh_office/screens/tax_guide_screen.dart';
import 'package:alsayeh_office/screens/tax_offices_screen.dart';
import 'package:alsayeh_office/screens/v121_screens.dart';
import 'package:alsayeh_office/screens/vault_screens.dart';
import 'package:alsayeh_office/widgets/nav.dart';
import 'package:alsayeh_office/widgets/side_rail.dart';
import 'package:alsayeh_office/widgets/ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'frame_seam_test.dart' show open, grab, shots;
import 'layout_test.dart' as u;
import 'screens_test.dart' show loadFonts;

Future<void> wait(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 200));
  }
}

Finder get box => find.descendant(of: find.byType(HeaderSearch).hitTestable(), matching: find.byType(EditableText)).first;
String textOf(WidgetTester t) => t.widget<EditableText>(box).controller.text;
final list = find.byKey(const Key('search-history'));

Future<void> rail(WidgetTester t, int i) async {
  await t.tap(find.byKey(Key('rail-$i')));
  await wait(t);
}

String chip(WidgetTester t) => t.widget<FilterChips>(find.byType(FilterChips).hitTestable().first).selected;
double scroll(WidgetTester t, Type screen) {
  for (final e in find.descendant(of: find.byType(screen), matching: find.byType(Scrollable)).evaluate()) {
    final st = (e as StatefulElement).state as ScrollableState;
    if (st.position.axis == Axis.vertical && st.position.maxScrollExtent > 0) return st.position.pixels;
  }
  return 0;
}

void main() {
  setUpAll(loadFonts);
  const size = Size(1920, 1032);

  testWidgets('1.60: القسم من القائمة أو Tab يبدأ من أوله، و«رجوع» يبقى مكانه، واختصار الرئيسية لتبويبه', (t) async {
    await open(t, 'navy_day', 1.25, size);
    for (final byTab in [false, true]) {
      await rail(t, 2);
      await t.tap(find.text('ضريبية').hitTestable());
      await wait(t);
      await t.enterText(box, 'شركة');
      await wait(t);
      await t.tap(find.byType(FileTile).hitTestable().first);
      await wait(t);
      expect(find.byType(FileScreen).hitTestable(), findsOneWidget);
      expect(chip(t), 'ضريبية');
      // رجوع من الملف: نفس التبويب والبحث.
      await t.tap(find.text('إغلاق المعاينة').hitTestable());
      await wait(t);
      expect(chip(t), 'ضريبية');
      expect(textOf(t), 'شركة');
      await t.tap(find.byType(FileTile).hitTestable().first);
      await wait(t);
      await rail(t, 1);
      if (byTab) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await wait(t);
      } else {
        await rail(t, 2);
      }
      expect(MainShellState.current!.index, 2);
      expect(chip(t), 'الكل');
      expect(textOf(t), '');
      expect(find.byType(FileScreen), findsNothing, reason: 'المعاينة مغلقة');
    }
    // التمرير يرجع لأوله.
    await t.drag(find.byType(FileTile).hitTestable().first, const Offset(0, -500));
    await wait(t);
    expect(scroll(t, FilesScreen), greaterThan(0));
    await rail(t, 2);
    expect(scroll(t, FilesScreen), 0);
    // الطلبات: القوالب والكل.
    await rail(t, 5);
    await t.tap(find.textContaining('الطلبات المقدمة').hitTestable().first);
    await wait(t);
    expect(find.byKey(const Key('status-menu')), findsOneWidget);
    await rail(t, 3);
    await t.tap(find.text('نماذج الفحص').hitTestable());
    await wait(t);
    await rail(t, 5);
    expect(find.byKey(const Key('status-menu')), findsNothing);
    expect(chip(t), startsWith('الكل'));
    await rail(t, 3);
    expect(chip(t), 'كل النماذج');
    // الرئيسية ترجع لأولها، واختصارها يفتح التبويب المقصود.
    await rail(t, 0);
    await t.drag(find.byKey(const Key('desktop-home')), const Offset(0, -400));
    await wait(t);
    await rail(t, 1);
    await rail(t, 0);
    expect(t.widget<ListView>(find.byKey(const Key('desktop-home'))).controller!.offset, 0);
    await t.tap(find.textContaining('مواعيد هذا الأسبوع', findRichText: true).hitTestable());
    await wait(t);
    expect(MainShellState.current!.index, 3);
    expect(chip(t), 'مواعيد تقترب');
    await rail(t, 3);
    expect(chip(t), 'كل النماذج');
    // شاشة فوق الرئيسية تُغلق عند الرجوع إليها من القائمة.
    MainShellState.current!.select(0, reset: true);
    await wait(t);
    MainShellState.current!.openHere(const SearchScreen());
    await wait(t);
    await rail(t, 1);
    await rail(t, 0);
    expect(find.byType(SearchScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.60: كتابة غير محفوظة تسأل قبل الانتقال بالماوس وTab، و«إلغاء» يبقيها', (t) async {
    await open(t, 'navy_day', 1.25, size);
    await rail(t, 1);
    final ctx = t.element(find.byType(ClientsScreen));
    push<void>(ctx, const ClientFormScreen());
    await wait(t);
    // بلا كتابة: بلا سؤال.
    await rail(t, 2);
    expect(MainShellState.current!.index, 2);
    await rail(t, 1);
    expect(find.byType(ClientFormScreen), findsNothing);
    push<void>(t.element(find.byType(ClientsScreen)), const ClientFormScreen());
    await wait(t);
    await t.enterText(find.descendant(of: find.byType(ClientFormScreen), matching: find.byType(EditableText)).first, 'عميل جديد للتجربة');
    await wait(t);
    await rail(t, 2);
    expect(find.text('الخروج بدون حفظ؟'), findsOneWidget);
    await grab(t, 'unsaved');
    await t.tap(find.text('إلغاء').last);
    await wait(t);
    expect(MainShellState.current!.index, 1);
    expect(find.text('عميل جديد للتجربة'), findsOneWidget);
    await rail(t, 2);
    await t.tap(find.text('خروج بدون حفظ').last);
    await wait(t);
    expect(MainShellState.current!.index, 2);
    await rail(t, 1);
    expect(find.byType(ClientFormScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.60: «آخر ما بحثت عنه»: آخر 10 لكل قسم وعضو، بلا تكرار، وحذف واحدة أو الكل', (t) async {
    await open(t, 'navy_day', 1.25, size);
    await rail(t, 1);
    await t.tap(box);
    await wait(t, 2);
    expect(list, findsNothing, reason: 'لا شيء محفوظ بعد');
    // كتابة بلا Enter ولا فتح نتيجة: لا تُحفظ.
    await t.enterText(box, 'شر');
    await wait(t, 2);
    expect(u.s.searchesOf('clients'), isEmpty);
    for (var i = 0; i < 12; i++) {
      await t.enterText(box, 'بحث $i');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await wait(t, 1);
    }
    expect(u.s.searchesOf('clients'), [for (var i = 11; i > 1; i--) 'بحث $i']);
    await t.enterText(box, 'شركة النور');
    await wait(t, 2);
    await t.tap(find.byType(AppCard).hitTestable().first);
    await wait(t);
    expect(u.s.searchesOf('clients').first, 'شركة النور', reason: 'فتح نتيجة');
    await u.s.addSearch('clients', 'شركه  النور');
    expect(u.s.searchesOf('clients').where((x) => x.contains('النور')).length, 1, reason: 'بلا تكرار');
    expect(u.s.searchesOf('files'), isEmpty);

    await rail(t, 1);
    expect(textOf(t), '');
    await t.tap(box);
    await wait(t, 2);
    expect(list, findsOneWidget);
    await t.tap(find.byKey(const ValueKey('history-x-بحث 9')));
    await wait(t, 2);
    expect(u.s.searchesOf('clients'), isNot(contains('بحث 9')));
    expect(list, findsOneWidget, reason: 'تبقى مفتوحة بعد حذف واحدة');
    // Esc يغلقها وحدها.
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await wait(t, 2);
    expect(list, findsNothing);
    await t.tap(box);
    await wait(t, 2);
    await t.tap(find.text('بحث 8'));
    await wait(t, 2);
    expect(textOf(t), 'بحث 8');
    expect(list, findsNothing);
    expect(u.s.searchesOf('clients').first, 'بحث 8');
    await t.enterText(box, '');
    await wait(t, 2);
    expect(list, findsOneWidget);
    await t.tap(find.byKey(const Key('search-history-clear')));
    await wait(t, 2);
    expect(list, findsNothing);
    expect(u.s.searchesOf('clients'), isEmpty);
    // عضو آخر على نفس الجهاز لا يرى بحث غيره.
    await u.s.addSearch('clients', 'سامي');
    final me = u.s.me;
    u.s.me = u.s.members.firstWhere((m) => m.id != me!.id);
    expect(u.s.searchesOf('clients'), isEmpty);
    u.s.me = me;
    expect(u.s.searchesOf('clients'), ['سامي']);
    // الضغط خارجها يغلقها، وTab ينقل للقسم التالي ولا يترك أثرها.
    await rail(t, 1);
    await t.tap(box);
    await wait(t, 2);
    expect(list, findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await wait(t);
    expect(list, findsNothing);
    expect(MainShellState.current!.index, 2);
    expect(t.takeException(), isNull);
  });

  testWidgets('1.60: كل شاشة فيها بحث تحفظ بحثها في قسمها', (t) async {
    await open(t, 'navy_day', 1.25, size);
    await rail(t, 4);
    final screens = <String, Widget>{
      'library': const LibraryScreen(), 'mail': const TaxMailScreen(), 'search': const SearchScreen(), 'offices': const TaxOfficesScreen(),
      'taxguide': const TaxGuideScreen(), 'tasks': const MyTasksScreen(), 'forms': const FormsScreen(standalone: true),
    };
    for (final e in screens.entries) {
      MainShellState.current!.openHere(e.value);
      await wait(t);
      final f = find.descendant(of: find.byType(e.value.runtimeType), matching: find.byType(EditableText)).first;
      await t.tap(f);
      await t.enterText(f, 'كلمة ${e.key}');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await wait(t, 2);
      expect(u.s.searchesOf(e.key), ['كلمة ${e.key}'], reason: e.key);
      MainShellState.current!.back();
      await wait(t);
    }
    for (final (mode, name) in [('القوالب', 'templates'), ('الطلبات المقدمة', 'requests')]) {
      await rail(t, 5);
      await t.tap(find.textContaining('$mode (').hitTestable().first);
      await wait(t);
      await t.enterText(box, 'طلب');
      await wait(t, 2);
      await t.tap(find.byType(AppCard).hitTestable().first);
      await wait(t);
      expect(u.s.searchesOf(name), ['طلب'], reason: name);
    }
    expect(t.takeException(), isNull);
  });

  for (final theme in const String.fromEnvironment('THEMES', defaultValue: 'navy_day,navy_night').split(',')) {
    testWidgets('1.60 صورة القائمة: $theme', (t) async {
      await open(t, theme, 1.25, size);
      for (final q in ['0006', 'السلام للأغذية', 'الندى', 'سامي', 'الفجر للمقاولات', 'أحمد محمود', '01000001001', 'مصنع الأمل', '0003', 'شركة النور']) {
        await u.s.addSearch('clients', q);
      }
      await rail(t, 1);
      await t.tap(box);
      await wait(t, 2);
      final m = await t.createGesture(kind: PointerDeviceKind.mouse);
      await m.addPointer(location: Offset.zero);
      addTearDown(m.removePointer);
      await m.moveTo(t.getCenter(find.text('مصنع الأمل')));
      await wait(t, 2);
      expect(list, findsOneWidget);
      await grab(t, 'history_$theme');
      expect(debugDesktop, isTrue);
      expect(find.byType(SideRail), findsOneWidget);
    });
  }

  testWidgets('1.60: أزرار الإضافة أعلى اليسار بجوار «رجوع» في باقي الصفحات، ولا زر أسفلها', (t) async {
    await open(t, 'navy_day', 1.25, size);
    final shell = MainShellState.current!;
    await rail(t, 4);
    for (final (page, key, label, opens) in <(Widget, String, String, String)>[
      (const HolidaysScreen(), 'add-holiday', 'إضافة إجازة', 'إضافة إجازة'),
      (const AssignedTasksScreen(), 'add-task', 'إسناد مهمة جديدة', 'إسناد مهمة'),
      (const DebtsScreen(), 'add-debt', 'مديونية جديدة', 'مديونية على أي ملف؟'),
      (const TaxGuideScreen(), 'add-link', 'رابط جديد', 'رابط جديد'),
    ]) {
      shell.openHere(page);
      await wait(t);
      final b = find.byKey(Key(key)).hitTestable();
      expect(b, findsOneWidget, reason: label);
      expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
      final back = t.getRect(find.widgetWithText(BackWord, 'رجوع').hitTestable().first), r = t.getRect(b);
      expect(r.center.dy, closeTo(back.center.dy, 1), reason: label);
      expect(r.left - back.right, inInclusiveRange(0, 20), reason: label);
      expect(find.byType(BottomActions).hitTestable(), findsNothing, reason: label);
      if (shots.isNotEmpty) await grab(t, key);
      await t.tap(b);
      await wait(t);
      expect(find.text(opens).hitTestable(), findsWidgets, reason: label);
      expect(find.byType(BackWord).hitTestable(), findsWidgets);
      await t.tap(find.byType(BackWord).hitTestable().last);
      await wait(t);
      await rail(t, 4);
    }
  });

  testWidgets('1.60: زر الإضافة لمن له الصلاحية فقط، وعلى الموبايل مكانه كما هو', (t) async {
    await open(t, 'navy_day', 1.25, size);
    await t.runAsync(() => u.s.setVaultPin('2468'));
    await rail(t, 4);
    MainShellState.current!.openHere(const VaultScreen());
    await wait(t);
    final acc = find.byKey(const Key('add-account')).hitTestable();
    expect(acc, findsOneWidget);
    expect(t.getRect(acc).center.dy, closeTo(t.getRect(find.widgetWithText(BackWord, 'رجوع').hitTestable().first).center.dy, 1));
    if (shots.isNotEmpty) await grab(t, 'add-account');
    await rail(t, 4);

    u.s.me = u.s.members.firstWhere((m) => m.active && !(u.s.me = m, u.s.can('holidays.add')).$2);
    for (final (page, key) in <(Widget, String)>[(const HolidaysScreen(), 'add-holiday'), (const TaxGuideScreen(), 'add-link')]) {
      MainShellState.current!.openHere(page);
      await wait(t);
      expect(find.byKey(Key(key)), findsNothing);
      await rail(t, 4);
    }

    u.s.me = u.s.members.firstWhere((m) => m.id == 'm1');
    debugDesktop = false;
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    for (final (page, key, label) in <(Widget, String, String)>[
      (const HolidaysScreen(), 'add-holiday', 'إضافة إجازة'),
      (const AssignedTasksScreen(), 'add-task', 'إسناد مهمة جديدة'),
    ]) {
      await t.pumpWidget(u.host(KeyedSubtree(key: UniqueKey(), child: page), 1));
      await wait(t);
      expect(find.byKey(Key(key)), findsNothing);
      expect(t.getRect(find.text(label).hitTestable()).center.dy, greaterThan(700), reason: label);
    }
    await t.pumpWidget(const SizedBox());
    await wait(t, 10);
  });
}
