import '../data/edit_watch.dart';
import 'package:material_ui/material_ui.dart';

import 'ui.dart' show confirm;

/// 1.59: شاشة إدخال: الرجوع منها بعد كتابة أو اختيار يسأل أولاً، فلا يضيع المكتوب.
abstract interface class EntryScreen {}

Widget guardEntry(Widget page) => page is EntryScreen ? UnsavedGuard(child: page) : page;

/// خانة تغيّرت بيد المستخدم (تكتب أو تُختار).
class FieldEdited extends Notification {}

class UnsavedGuard extends StatefulWidget {
  const UnsavedGuard({super.key, required this.child});
  final Widget child;

  /// هل في شاشات هذا المتصفح كتابة لم تُحفظ؟ (الانتقال من القائمة الجانبية يسأل قبل ضياعها.)
  static bool dirtyIn(NavigatorState? nav) => nav != null && _UnsavedGuardState._live.any((g) => g._dirty && Navigator.maybeOf(g.context) == nav);

  static Future<bool> askLeave(BuildContext context) =>
      confirm(context, 'الخروج بدون حفظ؟', 'ما كتبته في هذه الشاشة لم يُحفظ بعد، ويضيع لو خرجت الآن.', yes: 'خروج بدون حفظ', danger: true);

  @override
  State<UnsavedGuard> createState() => _UnsavedGuardState();
}

class _UnsavedGuardState extends State<UnsavedGuard> {
  bool _dirty = false, _asking = false;
  static final _live = <_UnsavedGuardState>{};

  @override
  void initState() {
    super.initState();
    EditWatch.begin();
    _live.add(this);
  }

  @override
  void dispose() {
    EditWatch.end();
    _live.remove(this);
    super.dispose();
  }

  Future<void> _ask() async {
    if (_asking) return;
    _asking = true;
    final go = await UnsavedGuard.askLeave(context);
    _asking = false;
    // الحفظ يغلق الشاشة بـ popSelf مباشرة، فلا يمر من هنا.
    if (go && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<FieldEdited>(
    onNotification: (_) {
      if (!_dirty) setState(() => _dirty = true);
      return false;
    },
    child: PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (did, _) {
        if (!did) _ask();
      },
      child: widget.child,
    ),
  );
}

/// يفتح شاشة داخل التبويب الحالي (يبقى شريط التنقل ظاهراً).
Future<T?> push<T>(BuildContext context, Widget page) {
  page = guardEntry(page);
  final redirect = context.getInheritedWidgetOfExactType<PushRedirect>();
  if (redirect != null) return redirect.open(page).then((v) => v as T?);
  return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));
}

/// الكمبيوتر: ما يُفتح من القائمة الجانبية المنزلقة يظهر في مساحة التطبيق لا داخلها.
class PushRedirect extends InheritedWidget {
  const PushRedirect({super.key, required this.open, required super.child});
  final Future<Object?> Function(Widget page) open;
  @override
  bool updateShouldNotify(PushRedirect old) => false;
}

/// يفتح شاشة كاملة فوق التطبيق (بدون شريط التنقل) مثل ملف جديد وتسجيل نموذج.
Future<T?> pushFull<T>(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<T>(MaterialPageRoute(builder: (_) => guardEntry(page)));

/// رجوع خطوة واحدة فقط (قرار 2026-12-19 01:15): لا يُغلق إلا الشاشة أو النافذة التي فيها الزر،
/// فلو ضُغط الزر مرتين بسرعة أو انتهى حفظ بعد رجوع سابق لا يرجع خطوة ثانية.
void popSelf<T>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  if (route != null && !route.isCurrent) return;
  Navigator.of(context).pop<T>(result);
}

/// مثل popSelf لكن يحترم PopScope (زر الرجوع في الهيدر).
Future<void> backSelf(BuildContext context) async {
  final route = ModalRoute.of(context);
  if (route != null && !route.isCurrent) return;
  await Navigator.of(context).maybePop();
}
