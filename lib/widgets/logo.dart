import 'package:material_ui/material_ui.dart';

/// اللوجو الجديد v3 (قرار 2026-12-19): ذو الخلفية البيضاء كاملاً (الشعار + «السايح» + السطر الفرعي)
/// داخل مربع أبيض دائري الحواف، يظهر واضحاً فوق أي خلفية فاتحة أو غامقة.
class LogoPanel extends StatelessWidget {
  const LogoPanel({super.key, required this.width});
  final double width;
  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'شعار مكتب السايح للاستشارات والمنازعات الضريبية والقانونية',
      child: Container(
        padding: EdgeInsets.all(width * 0.11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(width * 0.16),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 26, spreadRadius: -6, offset: Offset(0, 12))],
        ),
        child: Image.asset('assets/images/logo_light.png', width: width, height: width * 719 / 800, fit: BoxFit.contain),
      ),
    );
  }
}

/// اللوجو بلا إطار: النسخة الفاتحة فوق الخلفيات الفاتحة، والغامقة فوق الغامقة.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.width, this.part = LogoPart.full, this.onDark});
  final double width;
  final LogoPart part;
  final bool? onDark; // تُحدَّد تلقائياً من سطوع الخلفية إن لم تُمرَّر
  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final (name, ratio) = switch (part) { LogoPart.full => ('logo', 719 / 800), LogoPart.mark => ('mark', 642 / 800), LogoPart.emblem => ('emblem', 394 / 640) };
    return Image.asset('assets/images/${name}_${dark ? 'dark' : 'light'}.png', width: width, height: width * ratio, fit: BoxFit.contain, semanticLabel: 'شعار السايح');
  }
}

enum LogoPart { full, mark, emblem }

/// مربع الأيقونة: الشعار و«السايح» فقط على أبيض بحواف دائرية، مثل أيقونة التطبيق.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 104});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.26),
          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 12))],
        ),
        child: const AppLogo(width: double.infinity, part: LogoPart.mark, onDark: false),
      );
}
