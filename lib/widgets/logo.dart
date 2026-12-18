import 'package:material_ui/material_ui.dart';

import '../core/palette.dart';

/// اللوجو على لوحة كريمية بإطار ذهبي فوق الفحمي.
class LogoPanel extends StatelessWidget {
  const LogoPanel({super.key, required this.width});
  final double width;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      image: true,
      label: 'شعار مكتب السايح للاستشارات والمنازعات الضريبية والقانونية',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: kCream,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.gold, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 28, spreadRadius: -6, offset: Offset(0, 12))],
        ),
        child: Image.asset('assets/images/logo.png', width: width, height: width * 466 / 520, fit: BoxFit.contain),
      ),
    );
  }
}
