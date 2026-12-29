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
import 'clients_screen.dart';
import 'files_screen.dart';
import 'forms_screen.dart';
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

class MainShellState extends State<MainShell> {
  static MainShellState? current;
  int index = 0;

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

  final _keys = List.generate(5, (_) => GlobalKey<NavigatorState>());

  // ===== الكمبيوتر: لوحة معاينة على اليسار لكل تبويب =====
  final _panes = List.generate(5, (_) => GlobalKey<NavigatorState>());
  final _shown = List.filled(5, 0); // عمق المعاينة
  final _owner = List.filled(5, 0); // عمق القائمة وقت فتح المعاينة
  final _selected = List.generate(5, (_) => ValueNotifier<String?>(null));
  late final _listObs = List.generate(5, (i) => _RouteObserver(() => _listChanged(i)));
  late final _paneObs = List.generate(5, (i) => _RouteObserver(() => _paneChanged(i)));
  bool _menu = false;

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
    _owner[i] = _listObs[i].depth;
    _selected[i].value = id;
    _panes[i].currentState?.pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => page,
        transitionDuration: const Duration(milliseconds: 220),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
      (r) => r.isFirst,
    );
  }

  /// الرجوع: القائمة الجانبية، ثم المعاينة، ثم القائمة.
  bool _back() {
    if (_menu) {
      setState(() => _menu = false);
      return true;
    }
    for (final nav in [if (isDesktop) _panes[index].currentState, _keys[index].currentState]) {
      if (nav != null && nav.canPop()) {
        nav.maybePop();
        return true;
      }
    }
    return false;
  }

  bool _visible(int i) => _previewList(i) || _shown[i] > 1;

  Widget _tab(int i, Widget root, double width) {
    Widget list = Navigator(
      key: _keys[i],
      observers: isDesktop ? [_listObs[i]] : const [],
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => root),
    );
    if (!isDesktop) return list;
    return Builder(
      builder: (context) {
        final p = AppPalette.of(context);
        // المكتبة: المعاينة 60% والقائمة 40%.
        final library = _listObs[i].top is LibraryScreen;
        final fraction = library ? 0.6 : context.select<AppState, double>((s) => s.paneFraction);
        final most = width - 420;
        final paneWidth = (width * fraction).clamp(0.0, most < 0 ? 0.0 : most);
        return Row(
          textDirection: TextDirection.rtl,
          children: [
            // القائمة يميناً، والمعاينة يساراً.
            Expanded(child: PreviewScope(open: showPreview, selected: _selected[i], child: list)),
            SizedBox(
              width: _visible(i) ? paneWidth : 0,
              child: ClipRect(
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border(right: BorderSide(color: p.line))),
                  child: Navigator(
                    key: _panes[i],
                    observers: [_paneObs[i]],
                    onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const PreviewPlaceholder()),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// الكمبيوتر: «الخيارات» قائمة تنزلق من اليسار فوق التطبيق بربع الشاشة، وظل خفيف خلفها.
  Widget _sideMenu(Widget body) {
    if (!isDesktop) return body;
    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth * 0.25).clamp(320.0, 420.0);
        return Stack(
          children: [
            Positioned.fill(child: body),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_menu,
                child: GestureDetector(
                  key: const Key('menu-barrier'),
                  onTap: () => setState(() => _menu = false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    color: _menu ? const Color(0x400A0B0D) : const Color(0x000A0B0D),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              left: _menu ? 0 : -w - 30,
              top: 0,
              bottom: 0,
              width: w,
              child: DecoratedBox(
                decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 26)]),
                child: Opacity(
                  opacity: 0.97,
                  child: PushRedirect(
                    open: (page) {
                      setState(() => _menu = false);
                      final nav = _keys[index].currentState!;
                      nav.popUntil((r) => r.isFirst);
                      return nav.push<Object?>(MaterialPageRoute(builder: (_) => page));
                    },
                    child: ExcludeFocus(
                      excluding: !_menu,
                      child: _menu || _menuBuilt ? const MoreScreen() : const SizedBox(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _menuBuilt = false;

  void toggleMenu() => setState(() {
    _menu = !_menu;
    _menuBuilt = true;
  });

  /// اختصارات لوحة المفاتيح.
  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final s = context.read<AppState>();
    const digits = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5];
    return {
      for (var i = 0; i < 4; i++) SingleActivator(digits[i], control: true): () => select(i),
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
    ('cal', 'المواعيد'),
    ('grid', 'الخيارات'),
  ];

  /// التبويبات بترتيب فتحها، ليرجع زر الرجوع للتبويب السابق مباشرة لا للرئيسية.
  final List<int> _history = [];

  void select(int i, {bool reset = false}) {
    _menu = false;
    if (i == index || reset) {
      _keys[i].currentState?.popUntil((r) => r.isFirst);
      _panes[i].currentState?.popUntil((r) => r.isFirst);
    }
    if (i != index) {
      _history
        ..remove(index)
        ..add(index);
    }
    setState(() => index = i);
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
      const FormsScreen(),
      const MoreScreen(),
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
        backgroundColor: p.bg,
        body: _sideMenu(LayoutBuilder(
          builder: (context, c) => IndexedStack(
            index: index,
            children: [for (var i = 0; i < 5; i++) _tab(i, roots[i], c.maxWidth)],
          ),
        )),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const UpdateStrip(),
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
            _dock(p, Container(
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
                        selected: i == _dockIndex,
                        button: true,
                        label: _items[i].$2,
                        child: InkWell(
                          onTap: () => isDesktop && i == 4 ? toggleMenu() : select(i),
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
                                    color: i == _dockIndex
                                        ? p.gold.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: i == _dockIndex
                                          ? p.gold
                                          : Colors.transparent,
                                      width: 1.5,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: AppIcon(
                                    _items[i].$1,
                                    color: i == _dockIndex ? p.gold : p.navMut,
                                    size: 21,
                                    weight: i == _dockIndex ? 2 : 1.8,
                                  ),
                                ),
                                const Gap(3),
                                Text(
                                  _items[i].$2,
                                  style: txt(
                                    FS.cap,
                                    i == _dockIndex ? p.gold : p.navMut,
                                    w: i == _dockIndex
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
            )),
          ],
        ),
      )),
    );
  }

  int get _dockIndex => _menu ? 4 : index;

  /// على الكمبيوتر: الأيقونات السفلية بنفس شكلها في شريط عائم بالمنتصف.
  Widget _dock(AppPalette p, Widget bar) => !isDesktop
      ? bar
      : ColoredBox(
          color: p.bg,
          child: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Center(
              heightFactor: 1,
              child: SizedBox(
                width: 600,
                child: ClipRRect(borderRadius: BorderRadius.circular(24), child: bar),
              ),
            ),
          ),
        );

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
