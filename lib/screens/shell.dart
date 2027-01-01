import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import '../services/window.dart';
import 'new_file_screen.dart';
import 'search_screen.dart';
import '../widgets/nav.dart';
import '../widgets/desktop.dart';
import '../core/platform.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';
import '../widgets/update_sheet.dart';
import '../widgets/ui.dart';
import '../widgets/clash_sheet.dart';
import '../widgets/side_rail.dart';
import 'clients_screen.dart';
import 'files_screen.dart';
import 'forms_screen.dart';
import 'home_desktop.dart' show homeToTop;
import 'home_screen.dart';
import 'more_screen.dart';
import 'library_screen.dart';
import 'request_screens.dart';
import 'viewer_screen.dart';

/// الهيكل الرئيسي: 5 تبويبات، ولكل تبويب مسار تنقل خاص حتى يبقى شريط التنقل ظاهراً داخل الملف.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// من أي شاشة، حتى المفتوحة فوق التطبيق كله (ملف جديد مثلاً).
  static MainShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainShellState>() ??
      MainShellState.current;
  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> with TickerProviderStateMixin {
  static MainShellState? current;
  int index = 0;

  bool _closing = false;
  int _closeRun = 0;

  /// «إغلاق المعاينة»: تنزلق للخارج وحدها، وتعود القائمة لكامل الشاشة.
  Future<void> _closePane() async {
    final i = index;
    final run = ++_closeRun;
    setState(() => _closing = true);
    await Future<void>.delayed(const Duration(milliseconds: 440));
    if (!mounted || run != _closeRun) return;
    _panes[i].currentState?.popUntil((r) => r.isFirst);
    _shown[i] = 1;
    _selected[i].value = null;
    setState(() => _closing = false);
  }

  late final _page = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);

  /// صورة الشاشة السابقة تبقى تحت الجديدة حتى تكتمل، فلا يظهر فراغ ولا وميض.
  ui.Image? _old;
  final _snapKey = GlobalKey();

  /// يعمل بعد كل انتقال: انتقال آخر قبل انتهائه يُعد متتابعاً.
  late final _recent = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));

  void _dropSnapshot() {
    _old?.dispose();
    _old = null;
  }

  void _snapshot() {
    _dropSnapshot();
    final box = _snapKey.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return;
    try {
      _old = box.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    } catch (_) {}
  }

  /// الكمبيوتر: شريط التنقل يمين الشاشة، وكل قسم يظهر بهدوء فوق السابق.
  Widget _railLayout(Widget body) {
    if (!isDesktop) return body;
    final p = AppPalette.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // 1.60: القائمة والرأس والشريط الأيسر قطعة واحدة: أرضية غامقة واحدة تحت كل شيء، وحافتا الصفحة
    // على بكسل كامل مهما كان تكبير ويندوز، فلا يظهر لون الصفحة بينها.
    return ColoredBox(color: p.ch, child: LayoutBuilder(builder: (context, box) => ValueListenableBuilder<double>(
      valueListenable: homeHeaderHeight,
      builder: (context, header, _) {
        final tabs = railTabs(context.watch<AppState>().can('requests.view'));
        final geo = RailGeometry.fit(box.maxHeight, header, tabs.length);
        return Row(
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SideRail(geo: geo, tabs: tabs, selected: index, flush: index == 0 && _listObs[0].depth <= 1, onTap: (i) => select(i, reset: true)),
            Expanded(
              child: RepaintBoundary(
                key: _snapKey,
                child: AnimatedBuilder(
                  animation: _page,
                  child: body,
                  builder: (_, child) {
                    final moving = _page.value < 1;
                    // الشجرة واحدة دائماً حتى لا تُعاد الشاشة من أولها عند انتهاء الحركة.
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // بكسل مقابل بكسل بلا مط.
                        if (moving && _old != null)
                          RawImage(image: _old, scale: dpr, fit: BoxFit.none, alignment: Alignment.topLeft, filterQuality: FilterQuality.none)
                        else
                          const SizedBox(),
                        Opacity(opacity: moving ? Curves.easeInOutCubic.transform(_page.value) : 1, child: ColoredBox(color: p.bg, child: child)),
                      ],
                    );
                  },
                ),
              ),
            ),
            // 1.59: الصفحة نافذة داخل الإطار: شريط رفيع من أرضيته يسارها، وهي ممتدة لآخر الشاشة.
            SizedBox(width: snapPx(kPageStrip, dpr)),
          ],
        );
      },
    )));
  }

  static const _app = MethodChannel('alsayeh/app');

  @override
  void initState() {
    super.initState();
    current = this;
    UpdateController.I.addListener(_onUpdate);
  }

  @override
  void dispose() {
    UpdateController.I.removeListener(_onUpdate);
    _page.dispose();
    _recent.dispose();
    _old?.dispose();
    if (current == this) current = null;
    super.dispose();
  }

  bool _readyShown = false;

  /// اكتمل التنزيل والتطبيق في الخلفية: أول ما يرجع تظهر «التحديث جاهز للتثبيت».
  void _onUpdate() {
    final c = UpdateController.I;
    if (!c.ready || !c.promptReady || _readyShown || !mounted) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    _readyShown = true;
    c.promptReady = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await showUpdateReadySheet(context);
      _readyShown = false;
    });
  }

  /// الخروج أثناء تنزيل التحديث: التطبيق ينتقل للخلفية بدل أن يُغلق، فيكمل التنزيل.
  Future<void> _exit() async {
    if (UpdateController.I.downloading) {
      try {
        await _app.invokeMethod<void>('moveToBack');
        return;
      } catch (_) {}
    }
    await SystemNavigator.pop();
  }

  final _keys = List.generate(6, (_) => GlobalKey<NavigatorState>());

  // ===== الكمبيوتر: لوحة معاينة على اليسار لكل تبويب =====
  final _panes = List.generate(6, (_) => GlobalKey<NavigatorState>());
  final _shown = List.filled(6, 0); // عمق المعاينة
  final _owner = List.filled(6, 0); // عمق القائمة وقت فتح المعاينة
  final _selected = List.generate(6, (_) => ValueNotifier<String?>(null));
  late final _listObs = List.generate(6, (i) => _RouteObserver(() => _listChanged(i)));
  final _epoch = List.filled(6, 0); // كل بداية جديدة للقسم
  late final _paneObs = List.generate(6, (i) => _RouteObserver(() => _paneChanged(i)));
  void _later(VoidCallback f) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) f();
  });

  /// انتقل المستخدم لشاشة أخرى في القائمة: المعاينة القديمة لا تخصها.
  void _listChanged(int i) => _later(() {
    if (_shown[i] > 1 && _listObs[i].depth != _owner[i]) _panes[i].currentState?.popUntil((r) => r.isFirst);
    setState(() {});
  });

  void _paneChanged(int i) {
    final d = _paneObs[i].depth;
    if (d == _shown[i]) return;
    _shown[i] = d;
    _later(() {
      if (d <= 1) _selected[i].value = null;
      setState(() {});
    });
  }

  /// قاعدة المعاينة (2026-12-29): المكتبة، قوالب الطلبات، المقدمة، العملاء، الملفات، المواعيد،
  /// والمرفقات عند فتحها. ما عداها بلا معاينة.
  bool _previewList(int i) {
    final w = _listObs[i].top;
    if (w == null) return i >= 1 && i <= 3;
    return w is ClientsScreen || w is FilesScreen || w is FormsScreen || w is LibraryScreen || w is RequestTemplatesScreen || w is SubmittedRequestsScreen;
  }

  static bool _isDocument(Widget w) => w is AttachmentViewer || w is WordPreview || w is FormPreviewScreen;

  /// يفتح في معاينة التبويب الحالي بدل ما قبلها.
  void showPreview(Widget page, [String? id]) {
    final i = index;
    if (!_previewList(i) && !_isDocument(page)) {
      openHere(page);
      return;
    }
    _closeRun++;
    if (_closing) setState(() => _closing = false);
    PreviewMark.openedAt = DateTime.now();
    _owner[i] = _listObs[i].depth;
    _selected[i].value = id;
    _panes[i].currentState?.pushAndRemoveUntil(
      PageRouteBuilder(
        settings: const RouteSettings(name: 'preview'),
        pageBuilder: (_, _, _) => page,
        // أول فتح: الانزلاق وحده يكفي، فلا يبهت رأس المعاينة فوق أرضية فارغة.
        transitionDuration: Duration(milliseconds: _shown[i] > 1 ? 220 : 0),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
      (r) => r.isFirst,
    );
  }

  /// الرجوع: المعاينة أولاً ثم القائمة.
  bool _back() {
    final pane = isDesktop ? _panes[index].currentState : null;
    if (pane != null && pane.canPop()) {
      if (_shown[index] == 2) {
        _closePane();
      } else {
        pane.maybePop();
      }
      return true;
    }
    final nav = _keys[index].currentState;
    if (nav != null && nav.canPop()) {
      nav.maybePop();
      return true;
    }
    return false;
  }

  bool back() => _back();

  bool _visible(int i) => _shown[i] > 1;

  Widget _tab(int i, Widget root, double width) {
    Widget list = Navigator(
      key: _keys[i],
      observers: isDesktop ? [_listObs[i]] : const [],
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => root),
    );
    if (!isDesktop) return list;
    return Builder(
      builder: (context) {
        // المكتبة: المعاينة أعرض ما لم يسحب المستخدم الفاصل (مقاس واحد لكل الشاشات بعد السحب).
        final library = _listObs[i].top is LibraryScreen;
        final s = context.read<AppState>();
        final byStep = context.select<AppState, double>((s) => s.paneFraction);
        return ValueListenableBuilder<double?>(
          valueListenable: s.paneRatio,
          builder: (context, ratio, _) {
            final dpr = MediaQuery.devicePixelRatioOf(context);
            final paneWidth = snapPx(paneWidthFor(width, ratio ?? (library ? 0.6 : byStep)), dpr);
            return Row(
              textDirection: TextDirection.rtl,
              children: [
                // القائمة يميناً، والمعاينة يساراً.
                Expanded(child: PreviewScope(open: showPreview, selected: _selected[i], child: list)),
                TweenAnimationBuilder<double>(
                  key: ValueKey(_epoch[i]),
                  tween: Tween(end: _visible(i) && !(_closing && i == index) ? 1 : 0),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeInOutCubic,
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      PaneSplitter(
                        // من القيمة الحالية لا من آخر رسم، حتى لا تضيع حركة بين إطارين.
                        onDrag: (dx) => s.paneRatio.value = paneWidthFor(width, (paneWidthFor(width, s.paneRatio.value ?? (library ? 0.6 : byStep)) + dx) / width) / width,
                        onEnd: s.savePaneRatio,
                        onReset: () => s.setPaneRatio(null),
                      ),
                      Expanded(
                        child: PaneClose(
                          close: _closePane,
                          child: Navigator(
                            key: _panes[i],
                            observers: [_paneObs[i]],
                            onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const PreviewPlaceholder()),
                          ),
                        ),
                      ),
                    ],
                  ),
                  builder: (_, v, child) => SizedBox(
                    width: snapPx(paneWidth * v, dpr),
                    child: ClipRect(
                      child: OverflowBox(alignment: Alignment.centerRight, minWidth: paneWidth, maxWidth: paneWidth, child: child),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// «الخيارات» على الكمبيوتر صفحة كاملة.
  void toggleMenu() => select(4, reset: isDesktop);

  /// اختصارات لوحة المفاتيح.
  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final s = context.read<AppState>();
    const digits = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5];
    return {
      for (var i = 0; i < 4; i++) SingleActivator(digits[i], control: true): () => select(i, reset: true),
      SingleActivator(digits[4], control: true): toggleMenu,
      const SingleActivator(LogicalKeyboardKey.escape): _back,
      const SingleActivator(LogicalKeyboardKey.f11): toggleFullScreen,
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => openHere(const SearchScreen()),
      if (s.can('clients.add'))
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () => pushFull(context, const ClientFormScreen()),
      if (s.canAny(['taxFiles.add', 'legalFiles.add']))
        const SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true): () => pushFull(context, const NewFileScreen()),
    };
  }
  static const _items = [
    ('home', 'الرئيسية'),
    ('users', 'العملاء'),
    ('folder', 'الملفات'),
    ('cal', 'النماذج'),
    ('grid', 'الخيارات'),
  ];

  /// التبويبات بترتيب فتحها، ليرجع زر الرجوع للتبويب السابق مباشرة لا للرئيسية.
  final List<int> _history = [];

  /// الكمبيوتر: [reset] يفتح القسم من بدايته (أول تبويب فيه أو [filter]، أول القائمة، بحث فارغ، بلا معاينة).
  /// يرجع false لو بقي المستخدم مكانه لأن في الشاشة كتابة لم تُحفظ.
  Future<bool> select(int i, {bool reset = false, String? filter}) async {
    if (isDesktop && reset && !_asking) {
      if (_dirty(index)) {
        _asking = true;
        final go = await UnsavedGuard.askLeave(context);
        _asking = false;
        if (!go || !mounted) return false;
        _fresh(index);
      }
      // كتابة متروكة في القسم نفسه: يُفتح كما هو، ولا تضيع.
      if (i != index && _dirty(i)) reset = false;
    }
    _select(i, reset, filter);
    return true;
  }

  bool _asking = false;
  bool _dirty(int i) => UnsavedGuard.dirtyIn(_keys[i].currentState) || UnsavedGuard.dirtyIn(_panes[i].currentState);

  /// أول تبويب يُفتح به القسم (من اختصارات الرئيسية).
  String? _want;

  /// يبدأ القسم من جديد فوراً بلا حركة رجوع. الرئيسية تبقى كما هي وترجع لأولها فقط.
  void _fresh(int i, [String? filter]) {
    _closeRun++;
    _closing = false;
    _paneObs[i] = _RouteObserver(() => _paneChanged(i));
    _panes[i] = GlobalKey<NavigatorState>();
    _selected[i].value = null;
    _shown[i] = 0;
    _epoch[i]++;
    if (i == 0) {
      final nav = _keys[0].currentState;
      for (final r in _listObs[0].above) {
        nav?.removeRoute(r);
      }
      homeToTop.value++;
      return;
    }
    _want = filter;
    _listObs[i] = _RouteObserver(() => _listChanged(i));
    _keys[i] = GlobalKey<NavigatorState>();
  }

  void _select(int i, bool reset, String? filter) {
    final changed = i != index;
    // التنقل المتتابع (Tab مضغوطاً) يفتح القسم فوراً: لا صورة لشاشة لم تكتمل، ولا كلام فوق كلام.
    final calm = _page.value == 1 && !_recent.isAnimating;
    if (changed && isDesktop) {
      _recent.forward(from: 0);
      calm ? _snapshot() : _dropSnapshot();
    }
    if (isDesktop && reset) {
      _fresh(i, filter);
    } else if (i == index || reset) {
      _keys[i].currentState?.popUntil((r) => r.isFirst);
      _panes[i].currentState?.popUntil((r) => r.isFirst);
    }
    if (i != index) {
      _history
        ..remove(index)
        ..add(index);
    }
    setState(() => index = i);
    if (changed && isDesktop) calm ? _page.forward(from: 0) : _page.value = 1;
  }

  /// يفتح شاشة داخل التبويب الحالي، فيرجع منها للشاشة التي جاء منها.
  void openHere(Widget page) =>
      _keys[index].currentState?.push(MaterialPageRoute(builder: (_) => page));

  /// يفتح شاشة داخل تبويب معين.
  void openIn(int tab, Widget page) {
    select(tab, reset: true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _keys[tab].currentState?.push(
        MaterialPageRoute(builder: (_) => page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final roots = <Widget>[
      const HomeScreen(),
      const ClientsScreen(),
      const FilesScreen(),
      FormsScreen(initialFilter: _want ?? 'كل النماذج'),
      const MoreScreen(),
      // الكمبيوتر: «الطلبات» في الشريط الجانبي.
      isDesktop && context.select<AppState, bool>((s) => s.can('requests.view')) ? const RequestTemplatesScreen() : const SizedBox(),
    ];
    final alert = context.select<AppState, String?>((s) => s.repo.syncAlert);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_back()) {
        } else if (_history.isNotEmpty) {
          setState(() => index = _history.removeLast());
        } else if (index != 0) {
          setState(() => index = 0);
        } else {
          final dl = UpdateController.I.downloading;
          final ok = await confirm(
            context,
            'الخروج من التطبيق؟',
            dl
                ? 'تنزيل التحديث هيكمل في الخلفية، وأول ما يخلص هتلاقي «التحديث جاهز للتثبيت».'
                : 'هتقفل التطبيق، وبياناتك محفوظة.',
            yes: 'خروج',
          );
          if (ok) await _exit();
        }
      },
      child: _withShortcuts(Scaffold(
        backgroundColor: isDesktop ? p.ch : p.bg,
        body: _railLayout(LayoutBuilder(
          builder: (context, c) => IndexedStack(
            index: index,
            children: [for (var i = 0; i < 6; i++) _tab(i, roots[i], c.maxWidth)],
          ),
        )),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const UpdateStrip(),
            const ClashStrip(),
            if (alert != null)
              Container(
                width: double.infinity,
                color: p.redSoft,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    AppIcon('info', color: p.red, size: 18),
                    const Gap(8),
                    Expanded(
                      child: Text(
                        alert,
                        style: txt(
                          FS.meta,
                          p.red,
                          w: FontWeight.w600,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (!isDesktop) Container(
              // الشريط الفاتح («أزرق وأخضر» النهاري) بخط رفيع فوقه يفصله عن الصفحة.
              decoration: BoxDecoration(
                color: p.navBg,
                border: p.navBg.computeLuminance() > 0.5 ? Border(top: BorderSide(color: p.line)) : null,
              ),
              padding: EdgeInsets.fromLTRB(
                6,
                6,
                6,
                8 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        label: _items[i].$2,
                        child: InkWell(
                          mouseCursor: WidgetStateMouseCursor.clickable,
                          onTap: () => select(i),
                          child: SizedBox(
                            height: 52,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 52,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: i == index
                                        ? p.gold.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: i == index
                                          ? p.gold
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: AppIcon(
                                    _items[i].$1,
                                    color: i == index ? p.gold : p.navMut,
                                    size: 21,
                                    weight: i == index ? 2 : 1.8,
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  _items[i].$2,
                                  style: txt(
                                    FS.cap,
                                    i == index ? p.gold : p.navMut,
                                    w: i == index
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }

  Widget _withShortcuts(Widget child) => !isDesktop
      ? child
      : CallbackShortcuts(bindings: _shortcuts, child: Focus(autofocus: true, child: child));
}

/// يتابع شاشات المتصفح: العمق، وأعلى شاشة (لتحديد هل لها معاينة).
class _RouteObserver extends NavigatorObserver {
  _RouteObserver(this.onChange);
  final VoidCallback onChange;
  final List<Route<dynamic>> _stack = [];
  final Map<Route<dynamic>, Widget> _pages = {};

  int get depth => _stack.length;

  /// الشاشات المفتوحة فوق الأولى، من الأعلى.
  List<Route<dynamic>> get above => [..._stack.skip(1)].reversed.toList();
  Widget? get top => _stack.isEmpty ? null : _pages[_stack.last];

  void _add(Route route) {
    if (route is! PageRoute) return;
    _stack.add(route);
    if (route is MaterialPageRoute) {
      final context = navigator?.context;
      if (context != null) _pages[route] = route.builder(context);
    }
    onChange();
  }

  void _drop(Route route) {
    if (!_stack.remove(route)) return;
    _pages.remove(route);
    onChange();
  }

  @override
  void didPush(Route route, Route? previousRoute) => _add(route);
  @override
  void didPop(Route route, Route? previousRoute) => _drop(route);
  @override
  void didRemove(Route route, Route? previousRoute) => _drop(route);
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (oldRoute != null) _drop(oldRoute);
    if (newRoute != null) _add(newRoute);
  }
}
