import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../screens/shell.dart';
import '../services/window.dart';
import 'side_rail.dart';
import 'ui.dart';

/// الكمبيوتر: التحكم بلوحة المفاتيح في كل الشاشات من مكان واحد.
/// الأسهم تنقل التحديد حسب موضع العناصر على الشاشة، وEnter يضغط المحدد، وBackspace يرجع خطوة.
/// داخل خانات الكتابة تبقى المفاتيح للكتابة، وAlt+F4 يبقى لنظام ويندوز (ويمر بتأكيد الخروج).
class KeyboardNav extends StatefulWidget {
  const KeyboardNav({super.key, required this.child});
  final Widget child;

  /// إطار التحديد (للاختبارات).
  static const markKey = Key('keyboard-mark');

  @override
  State<KeyboardNav> createState() => _KeyboardNavState();
}

class _KeyboardNavState extends State<KeyboardNav> {
  /// الإطار يظهر لمن يستعمل لوحة المفاتيح فقط.
  bool _active = false;
  Rect? _mark;
  FocusNode? _last;

  /// ما فُتح منه بـEnter، ليعود التحديد إليه بعد الرجوع.
  final List<FocusNode> _openers = [];

  static _KeyboardNavState? _current;
  static bool _hooked = false;

  @override
  void initState() {
    super.initState();
    _current = this;
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    FocusManager.instance.addListener(_refresh);
    if (!_hooked) {
      _hooked = true;
      // الإطار يتبع العنصر أثناء التمرير والحركة.
      WidgetsBinding.instance.addPersistentFrameCallback((_) => _current?._refresh());
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    FocusManager.instance.removeListener(_refresh);
    if (_current == this) _current = null;
    super.dispose();
  }

  bool _pending = false;
  void _refresh() {
    if (_pending || (!_active && _mark == null)) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!mounted) return;
      final n = FocusManager.instance.primaryFocus;
      // القائمة الجانبية بلا إطار: القسم المفتوح معلَّم بالأبيض.
      var r = _active && n != null && _isControl(n) && !_isField(n) && !_inRail(n.context!) ? _rect(n) : null;
      // الإطار يُرسم داخل هذه المساحة (تحت شريط العنوان)، و_rect بإحداثيات النافذة كلها.
      final box = context.findRenderObject();
      if (r != null && box is RenderBox && box.hasSize) r = r.shift(-box.localToGlobal(Offset.zero));
      if (r != _mark) setState(() => _mark = r);
    });
  }

  // ───────── العناصر ─────────

  static bool _isField(FocusNode n) {
    final c = n.context;
    if (c == null) return false;
    final w = c.widget;
    return w is EditableText || c.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  static EditableText? get _focusedField {
    final c = FocusManager.instance.primaryFocus?.context;
    if (c == null) return null;
    final w = c.widget;
    return w is EditableText ? w : c.findAncestorWidgetOfExactType<EditableText>();
  }

  /// زر الدخول أو الفتح أو التأكيد الذي يضغطه Enter: من خانة في نموذج أو كلمة سر زرُّ نموذجها،
  /// ومن غير تحديد زرُّ النافذة المفتوحة. عند تعدد الأزرار يُؤخذ زر الحفظ أو التأكيد وحده، وإلا فلا شيء.
  VoidCallback? _primary(EditableText? field) {
    final focus = FocusManager.instance.primaryFocus?.context;
    ModalRoute<Object?>? route;
    if (field != null) {
      final form = field.obscureText || _stopOf(FocusManager.instance.primaryFocus!) != null;
      route = ModalRoute.of(focus!);
      if (!form && route is! PopupRoute) return null;
    }
    var found = <EnterTarget>[];
    for (final t in EnterTarget.all) {
      final w = t.widget;
      if (!t.mounted || w.onEnter == null || EnterTarget.destructive(w.label)) continue;
      final r = ModalRoute.of(t.context);
      if (r == null || !r.isCurrent) continue;
      if (field != null ? r != route : (r is! PopupRoute || !_visible(t.context))) continue;
      found.add(w);
    }
    if (found.length > 1) {
      found = found.where((w) => const ['حفظ', 'تأكيد', 'دخول', 'تسجيل الدخول', 'فتح', 'موافق', 'متابعة'].any(w.label.startsWith)).toList();
    }
    return found.length == 1 ? found.single.onEnter : null;
  }

  bool _visible(BuildContext c) {
    final target = c.findRenderObject();
    if (target is! RenderBox || !target.hasSize) return false;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, target.localToGlobal(target.size.center(Offset.zero)), View.of(context).viewId);
    for (final e in result.path) {
      var o = e.target is RenderObject ? e.target as RenderObject : null;
      while (o != null) {
        if (o == target) return true;
        o = o.parent;
      }
    }
    return false;
  }

  /// المؤشر في خانة قابلة للتعديل: المفاتيح للكتابة حتى لو كانت فارغة.
  static bool get _typing {
    final c = FocusManager.instance.primaryFocus?.context;
    if (c == null) return false;
    final w = c.widget;
    final field = w is EditableText ? w : c.findAncestorWidgetOfExactType<EditableText>();
    return field != null && !field.readOnly;
  }

  static Rect? _rect(FocusNode n) {
    final c = n.context;
    if (c == null || !c.mounted) return null;
    final ro = c.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize || ro.size.isEmpty) return null;
    return Rect.fromPoints(ro.localToGlobal(Offset.zero), ro.localToGlobal(ro.size.bottomRight(Offset.zero)));
  }

  /// عنصر يُضغط أو يُكتب فيه، لا حاوية تغطي الشاشة.
  bool _isControl(FocusNode n) {
    if (n is FocusScopeNode || !n.canRequestFocus || n.skipTraversal) return false;
    final r = _rect(n);
    if (r == null) return false;
    final s = MediaQuery.sizeOf(context);
    return r.width * r.height < s.width * s.height * 0.3 && r.height < s.height * 0.6;
  }

  /// ظاهر فعلاً: ليس تحت نافذة ولا في قسم مخفي.
  bool _onScreen(FocusNode n) {
    final r = _rect(n);
    if (r == null) return false;
    final target = n.context!.findRenderObject();
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, r.center, View.of(context).viewId);
    for (final e in result.path) {
      var o = e.target is RenderObject ? e.target as RenderObject : null;
      while (o != null) {
        if (o == target) return true;
        o = o.parent;
      }
    }
    return false;
  }

  Iterable<FocusNode> get _controls => FocusManager.instance.rootScope.descendants.where(_isControl);

  FocusNode? get _selected {
    for (final n in [FocusManager.instance.primaryFocus, _last]) {
      if (n != null && n.context != null && _isControl(n) && _onScreen(n)) return n;
    }
    return null;
  }

  /// أول سطر في محتوى الشاشة: الأعلى ثم الأيمن.
  FocusNode? _first() {
    final all = _controls.where((n) => !_isField(n) && _onScreen(n)).toList();
    if (all.isEmpty) return null;
    int rank(FocusNode n) {
      final c = n.context!;
      if (c.findAncestorWidgetOfExactType<SideRail>() != null) return 2;
      return Scrollable.maybeOf(c)?.axisDirection == AxisDirection.down ? 0 : 1;
    }

    all.sort((a, b) {
      final k = rank(a).compareTo(rank(b));
      if (k != 0) return k;
      final ra = _rect(a)!, rb = _rect(b)!;
      final t = ra.top.round().compareTo(rb.top.round());
      return t != 0 ? t : rb.right.compareTo(ra.right);
    });
    return all.first;
  }

  FocusNode? _next(FocusNode from, TraversalDirection d) {
    final f = _rect(from)!;
    final list = Scrollable.maybeOf(from.context!);
    final vertical = d == TraversalDirection.up || d == TraversalDirection.down;
    FocusNode? best;
    var score = double.infinity;
    for (final n in _controls) {
      if (n == from) continue;
      final field = _isField(n);
      if (field && !vertical) continue;
      final r = _rect(n)!;
      final ahead = switch (d) {
        TraversalDirection.down => r.center.dy - f.center.dy,
        TraversalDirection.up => f.center.dy - r.center.dy,
        TraversalDirection.right => r.center.dx - f.center.dx,
        TraversalDirection.left => f.center.dx - r.center.dx,
      };
      // عنصر في نفس الصف لا يُعد تحت أو فوق، والعكس.
      final clear = switch (d) {
        TraversalDirection.down => r.top >= f.center.dy,
        TraversalDirection.up => r.bottom <= f.center.dy,
        TraversalDirection.right => r.left >= f.center.dx,
        TraversalDirection.left => r.right <= f.center.dx,
      };
      if (ahead <= 1 || !clear) continue;
      final gap = vertical
          ? math.max(0.0, math.max(r.left - f.right, f.left - r.right))
          : math.max(0.0, math.max(r.top - f.bottom, f.top - r.bottom));
      final off = vertical ? (r.center.dx - f.center.dx).abs() : (r.center.dy - f.center.dy).abs();
      final s = ahead + gap * 4 + off * 0.1 + (field ? 400 : 0);
      if (s >= score) continue;
      // خارج مجال الرؤية لا يُقبل إلا في نفس القائمة (تتمرر معه).
      if (!_onScreen(n) && !(list != null && Scrollable.maybeOf(n.context!) == list)) continue;
      best = n;
      score = s;
    }
    return best;
  }

  void _select(FocusNode n, [TraversalDirection? d]) {
    _last = n;
    n.requestFocus();
    Scrollable.ensureVisible(
      n.context!,
      duration: const Duration(milliseconds: 140),
      alignmentPolicy: d == TraversalDirection.up ? ScrollPositionAlignmentPolicy.keepVisibleAtStart : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    setState(() => _active = true);
    _refresh();
  }

  // ───────── Tab داخل النماذج ─────────

  static TabStop? _stopOf(FocusNode n) => n.context?.findAncestorWidgetOfExactType<TabStop>();

  /// محطات النموذج المعروض بترتيب القراءة: من أعلى لأسفل ومن اليمين لليسار، ثم أزرار الحفظ.
  /// محطة واحدة لكل خانة (خانة الكتابة لا أيقونة الميكروفون).
  List<FocusNode> _stops(ModalRoute<Object?> route) {
    final byStop = <TabStop, FocusNode>{};
    final buttons = <FocusNode>[];
    for (final n in FocusManager.instance.rootScope.descendants) {
      if (n is FocusScopeNode || !n.canRequestFocus || n.skipTraversal || _rect(n) == null) continue;
      final stop = _stopOf(n);
      if (stop == null || ModalRoute.of(n.context!) != route) continue;
      if (stop.last) {
        buttons.add(n);
      } else if (!byStop.containsKey(stop) || _isField(n)) {
        byStop[stop] = n;
      }
    }
    int order(FocusNode a, FocusNode b) {
      final ra = _rect(a)!, rb = _rect(b)!;
      // خانات الصف الواحد قد تختلف قممها قليلاً.
      if ((ra.top - rb.top).abs() > 24) return ra.top.compareTo(rb.top);
      return rb.right.compareTo(ra.right);
    }

    return [...byStop.values.toList()..sort(order), ...buttons..sort(order)];
  }

  bool _tabbing = false;

  Future<void> _tab(ModalRoute<Object?> route, bool back) async {
    if (_tabbing) return;
    _tabbing = true;
    try {
      ScrollPosition? page;
      for (final n in _stops(route)) {
        if (!_stopOf(n)!.last) {
          page = Scrollable.maybeOf(n.context!, axis: Axis.vertical)?.position;
          break;
        }
      }
      final from = FocusManager.instance.primaryFocus;
      // القائمة لا تبني إلا القريب من الظاهر: تُمرَّر حتى تظهر الخانة التالية.
      for (var tries = 0; tries < 30 && mounted; tries++) {
        final stops = _stops(route);
        if (stops.isEmpty) return;
        var i = from == null ? -1 : stops.indexOf(from);
        if (i < 0 && from?.context != null) {
          // المؤشر على أيقونة داخل الخانة (ميكروفون مثلاً): تُحسب من خانتها.
          final stop = _stopOf(from!);
          i = stops.indexWhere((n) => stop != null && _stopOf(n) == stop);
        }
        final to = i < 0 ? (back ? stops.length - 1 : 0) : i + (back ? -1 : 1);
        final next = to >= 0 && to < stops.length ? stops[to] : null;
        final onButtons = i >= 0 && _stopOf(stops[i])!.last;
        double? jump;
        if (page != null) {
          final step = page.viewportDimension * 0.7;
          if (!back && i >= 0 && !onButtons && (next == null || _stopOf(next)!.last) && page.pixels < page.maxScrollExtent - 0.5) {
            jump = math.min(page.maxScrollExtent, page.pixels + step);
          } else if (!back && (next == null || i < 0) && page.pixels > 0.5) {
            // بعد الحفظ، أو أول ضغطة: من أول النموذج.
            jump = 0;
          } else if (back && onButtons && (next == null || !_stopOf(next)!.last) && page.pixels < page.maxScrollExtent - 0.5) {
            jump = page.maxScrollExtent;
          } else if (back && !onButtons && i >= 0 && next == null && page.pixels > 0.5) {
            jump = math.max(0, page.pixels - step);
          }
        }
        if (jump != null) {
          page!.jumpTo(jump);
          await WidgetsBinding.instance.endOfFrame;
          continue;
        }
        final target = next ?? (back ? stops.last : stops.first);
        _last = target;
        target.requestFocus();
        if (!_stopOf(target)!.last) {
          await Scrollable.ensureVisible(target.context!, alignment: 0.4, duration: const Duration(milliseconds: 140));
        }
        if (!mounted) return;
        setState(() => _active = true);
        _refresh();
        return;
      }
    } finally {
      _tabbing = false;
    }
  }

  // ───────── Tab: داخل الإدخال المفتوح، وإلا بين الأقسام ─────────

  static bool _inSearch(BuildContext c) =>
      c.findAncestorWidgetOfExactType<HeaderSearch>() != null || c.findAncestorWidgetOfExactType<BodySearch>() != null;

  static bool _inRail(BuildContext c) => c.findAncestorWidgetOfExactType<SideRail>() != null;

  /// خانة إدخال بيانات (لا خانة بحث، ولا زر «جديد» أسفل القوائم).
  bool _isEntry(FocusNode n) =>
      n is! FocusScopeNode && n.context != null && _rect(n) != null && !n.skipTraversal &&
      (_isField(n) || _stopOf(n)?.last == false) && !_inSearch(n.context!);

  ModalRoute<Object?>? get _topRoute {
    Route<Object?>? top;
    appNavigator.currentState?.popUntil((r) {
      top = r;
      return true;
    });
    return top is ModalRoute<Object?> ? top as ModalRoute<Object?> : null;
  }

  /// الشاشة أو النافذة المفتوحة للإدخال، وإلا null (فيتنقل Tab بين الأقسام).
  ModalRoute<Object?>? _entryRoute() {
    final top = _topRoute;
    if (top is PopupRoute) return top;
    final now = FocusManager.instance.primaryFocus;
    if (now != null && _isEntry(now)) return ModalRoute.of(now.context!);
    for (final n in FocusManager.instance.rootScope.descendants) {
      if (_isEntry(n) && _onScreen(n)) return ModalRoute.of(n.context!);
    }
    // صفحة كاملة فوق الأقسام: يبقى Tab داخلها.
    return (appNavigator.currentState?.canPop() ?? false) ? top : null;
  }

  /// نموذج بلا شريط حفظ: خاناته وأزراره بترتيب القراءة، دورة مغلقة داخله.
  Future<bool> _cycle(ModalRoute<Object?> route, bool back) async {
    final byKey = <Object, FocusNode>{};
    var hasEntry = false;
    for (final n in FocusManager.instance.rootScope.descendants) {
      if (n is FocusScopeNode || !n.canRequestFocus || n.skipTraversal || n.context == null || _rect(n) == null) continue;
      if (ModalRoute.of(n.context!) != route || _inRail(n.context!)) continue;
      if (_isEntry(n)) hasEntry = true;
      final key = _stopOf(n) ?? n;
      if (!byKey.containsKey(key) || _isField(n)) byKey[key] = n;
    }
    if (!hasEntry) return false;
    final all = byKey.values.toList()
      ..sort((a, b) {
        final ra = _rect(a)!, rb = _rect(b)!;
        if ((ra.center.dy - rb.center.dy).abs() > 24) return ra.center.dy.compareTo(rb.center.dy);
        return rb.right.compareTo(ra.right);
      });
    final from = FocusManager.instance.primaryFocus;
    var i = from == null ? -1 : all.indexOf(from);
    if (i < 0 && from?.context != null && _stopOf(from!) != null) i = all.indexWhere((n) => _stopOf(n) == _stopOf(from));
    final FocusNode next;
    if (i < 0) {
      next = all.firstWhere(_isField, orElse: () => all.first);
    } else {
      next = all[(i + (back ? -1 : 1)) % all.length];
    }
    _last = next;
    next.requestFocus();
    await Scrollable.ensureVisible(next.context!, alignment: 0.4, duration: const Duration(milliseconds: 140));
    if (mounted) {
      setState(() => _active = true);
      _refresh();
    }
    return true;
  }

  KeyEventResult _onTab(bool back) {
    final route = _entryRoute();
    if (route == null) return _railTab(back) ? KeyEventResult.handled : KeyEventResult.ignored;
    if (_stops(route).any((n) => _stopOf(n)!.last)) {
      _tab(route, back);
      return KeyEventResult.handled;
    }
    // نوافذ التأكيد والتقويم بلا خانات: Tab المعتاد داخل النافذة.
    final entry = FocusManager.instance.rootScope.descendants.any((n) => _isEntry(n) && ModalRoute.of(n.context!) == route);
    if (!entry) return KeyEventResult.ignored;
    _cycle(route, back);
    return KeyEventResult.handled;
  }

  static int _tabOf(FocusNode n) => n.context!.findAncestorWidgetOfExactType<RailSlot>()!.tab;

  int _railRun = 0;

  /// على الأقسام بلا إدخال مفتوح: كل ضغطة Tab تفتح القسم التالي وتبقي التحديد على زره،
  /// وبعد الخيارات تعود للرئيسية. Shift+Tab بالعكس.
  bool _railTab(bool back) {
    final shell = MainShellState.current;
    if (shell == null) return false;
    final rail = [
      for (final n in _controls)
        if (_inRail(n.context!)) n,
    ]..sort((a, b) => _rect(a)!.top.compareTo(_rect(b)!.top));
    if (rail.isEmpty || !_onScreen(rail.first)) return false;
    final now = FocusManager.instance.primaryFocus;
    // بعد الماوس يبدأ من القسم المفتوح، لا من تحديد قديم.
    var i = !_active || now == null ? -1 : rail.indexOf(now);
    if (i < 0) i = rail.indexWhere((n) => _tabOf(n) == shell.index);
    final to = (i + (back ? -1 : 1)) % rail.length;
    final node = rail[to];
    _openSection(shell, node);
    return true;
  }

  Future<void> _openSection(MainShellState shell, FocusNode node) async {
    if (!await shell.select(_tabOf(node), reset: true) || !mounted || node.context == null) return;
    _select(node);
    // الصفحة الجديدة قد تطلب التركيز لنفسها: يعود لزر القائمة.
    final run = ++_railRun;
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted && run == _railRun && _active && node.context != null) node.requestFocus();
    });
  }

  // ───────── المفاتيح ─────────

  static final _arrows = {
    LogicalKeyboardKey.arrowUp: TraversalDirection.up,
    LogicalKeyboardKey.arrowDown: TraversalDirection.down,
    LogicalKeyboardKey.arrowLeft: TraversalDirection.left,
    LogicalKeyboardKey.arrowRight: TraversalDirection.right,
  };

  static bool _isEnter(LogicalKeyboardKey k) => k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter;

  KeyEventResult _onKey(KeyEvent e) {
    if (e is KeyUpEvent || !mounted) return KeyEventResult.ignored;
    final k = HardwareKeyboard.instance;
    if (k.isControlPressed || k.isAltPressed || k.isMetaPressed) return KeyEventResult.ignored;
    if (_isEnter(e.logicalKey)) {
      final field = _focusedField;
      // الخانة متعددة السطور: Enter سطر جديد.
      if (field != null && !field.readOnly && field.maxLines != 1) return KeyEventResult.ignored;
      // الاستمرار على Enter لا يكرر الضغط، فلا يرسل مرتين ولا يؤكد من غير قصد.
      if (e is KeyRepeatEvent) return KeyEventResult.handled;
      final n = FocusManager.instance.primaryFocus;
      // التحديد على زر أو سطر: يضغطه هو.
      if (field == null && n != null && _isControl(n)) {
        _openers.add(n);
        return KeyEventResult.ignored;
      }
      final press = _primary(field);
      if (press == null) return KeyEventResult.ignored;
      press();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.tab) return _onTab(k.isShiftPressed);
    if (_typing) return KeyEventResult.ignored;
    final d = _arrows[e.logicalKey];
    if (d != null) {
      // التقويم له تنقله الخاص بالأسهم.
      if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<CalendarDatePicker>() != null) {
        return KeyEventResult.ignored;
      }
      final from = _selected;
      // بعد الماوس: أول ضغطة تُظهر التحديد على مكانه.
      // وتحديد قديم على الشريط (بلا إطار) لا يُعتد به بعد الماوس: يبدأ من محتوى الصفحة.
      final to = from == null || (!_active && _inRail(from.context!)) ? _first() : (_active ? _next(from, d) : from);
      if (to != null) _select(to, d);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      _restore();
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      if (e is KeyRepeatEvent) return KeyEventResult.handled;
      final root = appNavigator.currentState;
      if (root == null) return KeyEventResult.ignored;
      // صفحة كاملة أو نافذة فوق الشاشة، وإلا فالرجوع داخل القسم كما يفعل Esc.
      var done = root.canPop();
      if (done) {
        root.maybePop();
      } else {
        done = MainShellState.current?.back() ?? false;
      }
      if (done) _restore();
      return done ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  /// بعد الرجوع: إن ضاع التحديد يعود إلى العنصر الذي فُتح منه.
  void _restore() {
    if (!_active) return;
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final now = FocusManager.instance.primaryFocus;
      while (_openers.isNotEmpty) {
        final n = _openers.removeLast();
        if (n.context != null && _isControl(n) && _onScreen(n)) {
          if (now == null || !_isControl(now) || !_onScreen(now)) _select(n);
          return;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Listener(
      onPointerDown: (_) {
        if (_active) setState(() => _active = false);
        if (_mark != null) setState(() => _mark = null);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_mark case final r?)
            Positioned.fromRect(
              rect: r,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: KeyboardNav.markKey,
                  decoration: BoxDecoration(
                    color: dark ? const Color(0x1FFFFFFF) : const Color(0x1C6E6E68),
                    borderRadius: BorderRadius.circular(math.min(16, r.height / 2)),
                    border: Border.all(color: const Color(0xFFB9975B), width: 1.8),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
