import 'package:material_ui/material_ui.dart';

/// يفتح شاشة داخل التبويب الحالي (يبقى شريط التنقل ظاهراً).
Future<T?> push<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// يفتح شاشة كاملة فوق التطبيق (بدون شريط التنقل) مثل ملف جديد وتسجيل نموذج.
Future<T?> pushFull<T>(BuildContext context, Widget page) => Navigator.of(context, rootNavigator: true).push<T>(MaterialPageRoute(builder: (_) => page));
