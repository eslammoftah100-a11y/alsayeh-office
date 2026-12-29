import 'package:material_ui/material_ui.dart';

/// يفتح شاشة داخل التبويب الحالي (يبقى شريط التنقل ظاهراً).
Future<T?> push<T>(BuildContext context, Widget page) {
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
).push<T>(MaterialPageRoute(builder: (_) => page));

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
