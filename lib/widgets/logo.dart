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
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 26,
              spreadRadius: -6,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: _CenteredAsset(
          name: 'logo_light_3d', // المجسّم (قراره 2026-12-26)؛ المطبوعات تبقى بالمسطّح
          width: width,
          oldRatio: 719 / 800,
          widen: 881 / 800,
        ),
      ),
    );
  }
}

/// ملفات الشعار أُعيد توسيطها (تمت إضافة حافة شفافة على جانب واحد حتى يقع محور القلم والاسم في منتصف الصورة)،
/// فعرض الملف أكبر قليلاً من الأصل. هذا المكوّن يُبقي الحجم المرئي كما كان ويجعل المحور في منتصف الصندوق تماماً.
class _CenteredAsset extends StatelessWidget {
  const _CenteredAsset({
    required this.name,
    required this.width,
    required this.oldRatio,
    required this.widen,
  });
  final String name;
  final double width;
  final double oldRatio;
  final double widen;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = width.isFinite ? width : box.maxWidth;
      final h = w * oldRatio;
      return SizedBox(
        width: w,
        height: h,
        child: OverflowBox(
          minWidth: w * widen,
          maxWidth: w * widen,
          minHeight: h,
          maxHeight: h,
          child: Image.asset(
            'assets/images/$name.png',
            fit: BoxFit.contain,
            semanticLabel: 'شعار السايح',
          ),
        ),
      );
    },
  );
}

/// اللوجو بلا إطار: النسخة الفاتحة فوق الخلفيات الفاتحة، والغامقة فوق الغامقة.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    required this.width,
    this.part = LogoPart.full,
    this.onDark,
  });
  final double width;
  final LogoPart part;
  final bool? onDark; // تُحدَّد تلقائياً من سطوع الخلفية إن لم تُمرَّر
  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    final (name, ratio, widen) = switch (part) {
      LogoPart.full => ('logo', 719 / 800, 881 / 800),
      LogoPart.mark => ('mark', 642 / 800, 881 / 800),
      LogoPart.emblem => ('emblem', 394 / 640, 702 / 640),
    };
    return _CenteredAsset(
      name: '${name}_${dark ? 'dark' : 'light'}',
      width: width,
      oldRatio: ratio,
      widen: widen,
    );
  }
}

enum LogoPart { full, mark, emblem }

/// مربع الأيقونة: الشعار و«السايح» فقط على أبيض بحواف دائرية، مثل أيقونة التطبيق.
class LogoTile extends StatelessWidget {
  const LogoTile({super.key, this.size = 104, this.shadow = true});
  final double size;
  final bool shadow;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(size * 0.26),
      boxShadow: shadow
          ? const [
              BoxShadow(
                color: Color(0x59000000),
                blurRadius: 30,
                offset: Offset(0, 12),
              ),
            ]
          : null,
    ),
    child: const _CenteredAsset(
      name: 'mark_light_3d', // المجسّم مثل أيقونة التطبيق
      width: double.infinity,
      oldRatio: 642 / 800,
      widen: 881 / 800,
    ),
  );
}
