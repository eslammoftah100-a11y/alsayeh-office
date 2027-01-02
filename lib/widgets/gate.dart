/// 1.62 الكمبيوتر: شكل واحد لكل شاشة قبل الدخول (الفتح، الدخول، الاستعادة، كود الطوارئ، كلمة السر الجديدة،
/// التعريف والإعداد أول مرة): خلفية فاتحة أو كحلي برسومات خطية هادئة للقانون والضرائب، في نفس أماكنها دائماً.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../state/app_state.dart';
import 'logo.dart';
import 'ui.dart';

/// ألوان ما قبل الدخول ثابتة ولا تتبع لون البرنامج: العضو لا يُعرف قبل دخوله.
final AppPalette gatePalette = AppPalette.byId('navy_day');

/// عرض الشعار في شاشتي الفتح والدخول، ومقاس البطاقة.
const double kGateLogo = 140, kGateCard = 432;

class GateColors {
  const GateColors(this.navy);
  final bool navy;
  static GateColors of(BuildContext context) => GateColors(context.select<AppState, bool>((s) => s.gateNavy));

  Color get title => navy ? Colors.white : const Color(0xFF1D2024);
  Color get sub => navy ? const Color(0xFFC3C9DE) : const Color(0xFF5A606B);
  Color get faint => navy ? const Color(0xFFB4BBD4) : const Color(0xFF7D828B);
}

/// ألوان ثابتة لما يُكتب داخل البطاقة، ولو كان مظهر البرنامج ليلياً.
class GateTheme extends StatelessWidget {
  const GateTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => !isDesktop
      ? child
      : Theme(data: buildTheme(gatePalette), child: child);
}

/// الخلفية ومعها الصفحة كلها.
class GateFrame extends StatelessWidget {
  const GateFrame({super.key, required this.child, this.bottom, this.art = true});
  final Widget child;

  /// false: الصفحة ترسم [GateBackdrop] بنفسها لأن أماكن محتواها تُحسب من مقاس النافذة (1.63).
  final bool art;
  final Widget? bottom;
  @override
  Widget build(BuildContext context) {
    final g = GateColors.of(context);
    return Theme(
      data: buildTheme(gatePalette),
      child: Scaffold(
        backgroundColor: g.navy ? gatePalette.ch : gatePalette.bg,
        bottomNavigationBar: bottom,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (art) const GateBackdrop(),
            child,
          ],
        ),
      ),
    );
  }
}

/// اللون والرسومات. [avoid]: أماكن المحتوى؛ الرسمة التي تلامس أياً منها لا تظهر أصلاً (ولا يظهر نصفها).
class GateBackdrop extends StatelessWidget {
  const GateBackdrop({super.key, this.avoid = const []});
  final List<Rect> avoid;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(key: const Key('gate-art'), painter: GateArt(GateColors.of(context).navy, avoid: avoid), isComplex: true, child: const SizedBox.expand()),
  );
}

/// بطاقة بيضاء بظلها على خلفية ما قبل الدخول.
BoxDecoration gateCardBox(bool navy) => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(22),
  border: Border.all(color: const Color(0xFFE7E6E1)),
  boxShadow: [BoxShadow(color: const Color(0xFF1E2547).withValues(alpha: navy ? 0.5 : 0.16), blurRadius: 40, offset: const Offset(0, 11))],
);

/// الشعار والعنوان ثم بطاقة بيضاء في المنتصف، وتحتها سطور صغيرة.
class GateCard extends StatelessWidget {
  const GateCard({super.key, required this.title, this.sub, required this.child, this.footer = const [], this.wrap, this.logo = kGateLogo});
  final String title;
  final String? sub;
  final Widget child;
  final List<Widget> footer;
  final double logo;

  /// حركة الظهور المتدرج (شاشة الدخول).
  final Widget Function(double from, Widget child)? wrap;

  @override
  Widget build(BuildContext context) {
    final g = GateColors.of(context);
    Widget w(double at, Widget c) => wrap == null ? c : wrap!(at, c);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: SizedBox(
          width: kGateCard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              w(0, Center(child: LogoPanel(width: logo))),
              const Gap(18),
              w(0.1, Text(title, textAlign: TextAlign.center, style: head(21.5, g.title, w: FontWeight.w700))),
              if (sub != null && sub!.isNotEmpty) ...[
                const Gap(2),
                w(0.15, Text(sub!, textAlign: TextAlign.center, style: txt(FS.body, g.sub))),
              ],
              const Gap(18),
              w(
                0.2,
                Container(
                  key: const Key('gate-card'),
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
                  decoration: gateCardBox(g.navy),
                  child: child,
                ),
              ),
              if (footer.isNotEmpty) const Gap(22),
              for (final f in footer) w(0.5, f),
            ],
          ),
        ),
      ),
    );
  }
}

/// صفحة إدخال قبل الدخول: الخانات والأزرار داخل البطاقة نفسها.
class GateForm extends StatelessWidget {
  const GateForm({super.key, required this.title, this.sub, required this.children, this.actions = const [], this.onBack});
  final String title;
  final String? sub;
  final List<Widget> children, actions;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => GateFrame(
    child: GateCard(
      title: title,
      sub: sub,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...children,
          const Gap(20),
          Row(
            children: [
              for (final (i, a) in actions.indexed) ...[if (i > 0) const Gap(8), Expanded(child: a)],
            ],
          ),
          if (onBack != null) ...[
            const Gap(4),
            Center(
              child: InkWell(
                key: const Key('gate-back'),
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(12),
                onTap: onBack,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppIcon('back', color: Color(0xFFA37B2E), size: 16),
                      const Gap(6),
                      Text('رجوع', style: txt(FS.body, const Color(0xFFA37B2E), w: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// اختيار «شاشة الدخول» في «المظهر والعرض»: صورة مصغرة من الشاشة نفسها.
class GateThumb extends StatelessWidget {
  const GateThumb({super.key, required this.name, required this.navy, required this.selected, required this.onTap});
  final String name;
  final bool navy, selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: 'شاشة الدخول: $name',
      child: Tap(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 232,
              height: 124,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? p.gold : p.line, width: selected ? 2.5 : 1),
              ),
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: 1478,
                  height: 790,
                  child: CustomPaint(
                    painter: GateArt(navy),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const LogoPanel(width: kGateLogo),
                          const SizedBox(height: 60),
                          Container(width: kGateCard, height: 314, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFDCDBD5), width: 2))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Gap(6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[AppIcon('check', color: p.goldt, size: 14, weight: 2.4), const Gap(4)],
                Text(name, style: txt(FS.body, selected ? p.goldt : p.ink, w: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// الخلفية: لون، وتوهّج هادئ، ورسومات على الجانبين (من تصميمنا، مسارات على شبكة 24).
/// الأماكن محسوبة من الشاشة المعتمدة 1536×790، وتتوزع على ما يبقى يمين البطاقة ويسارها في أي مقاس.
class GateArt extends CustomPainter {
  GateArt(this.navy, {this.avoid = const []});
  final bool navy;
  final List<Rect> avoid;

  /// ما يُرسم فعلاً في مقاس معيّن: كل رسمة بعيدة بكاملها عن المحتوى.
  List<(String, Offset, double, bool)> visible(Size size) => [
    for (final s in layout(size))
      if (!avoid.any((r) => r.overlaps(Rect.fromCenter(center: s.$2, width: s.$3 + 6, height: s.$3 + 6)))) s,
  ];

  static const _names = ['scales', 'invoice', 'court', 'calc', 'gavel', 'doc', 'book', 'chart', 'nib', 'seal'];

  /// (س، ص، المقاس) بوحدات الرسم المعتمد: جانب عرضه 690، وارتفاع 987 تحت شريط العنوان.
  static const _spots = [
    (150.0, 125.0, 92.0), (390.0, 85.0, 66.0), (560.0, 225.0, 74.0), (270.0, 285.0, 84.0), (95.0, 425.0, 70.0), (430.0, 425.0, 94.0),
    (240.0, 565.0, 80.0), (560.0, 615.0, 68.0), (110.0, 725.0, 88.0), (390.0, 755.0, 74.0), (590.0, 845.0, 80.0), (240.0, 885.0, 64.0),
  ];

  static final Map<String, Path> _art = {for (final e in _shapes.entries) e.key: _draw(e.value)};

  /// أماكن الرسومات في مقاس معيّن: (الاسم، المركز، المقاس، ذهبي).
  static List<(String, Offset, double, bool)> layout(Size size) {
    final side = (size.width - kGateCard) / 2;
    if (side < 170) return const [];
    final sx = side / 690, sy = size.height / 987;
    final k = math.min(sx, sy).clamp(0.45, 1.0);
    return [
      for (final (j, (x, y, z)) in _spots.indexed) ...[
        (_names[j % 10], Offset(x * sx, y * sy), z * k, j % 3 == 1),
        (_names[(j * 3 + 4) % 10], Offset(size.width - x * sx, (y + (j.isOdd ? 18 : -10)) * sy), z * k, j % 3 == 0),
      ],
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = navy ? const Color(0xFF1E2547) : const Color(0xFFF3F3F1));
    final glow = navy ? const Color(0xFF48548C) : const Color(0xFFC9A25A);
    final top = navy ? 0.28 : 0.125;
    final r = navy ? 760.0 : 560.0;
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(
          colors: [for (final a in [1.0, 0.92, 0.7, 0.42, 0.18, 0.05, 0.0]) glow.withValues(alpha: top * a)],
          stops: const [0, 0.2, 0.4, 0.58, 0.75, 0.9, 1],
        ).createShader(Rect.fromCircle(center: Offset(size.width / 2, navy ? size.height * 0.46 : 0), radius: r)),
    );
    for (final (name, at, z, gold) in visible(size)) {
      final k = z / 24;
      canvas
        ..save()
        ..translate(at.dx - z / 2, at.dy - z / 2)
        ..scale(k);
      canvas.drawPath(
        _art[name]!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 / k
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = gold
              ? const Color(0xFFC9A25A).withValues(alpha: navy ? 0.70 : 0.50)
              : (navy ? const Color(0xFFBEC8E8).withValues(alpha: 0.26) : const Color(0xFF1E2547).withValues(alpha: 0.17)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(GateArt old) => old.navy != navy || !listEquals(old.avoid, avoid);

  /// المسارات: نص SVG، و«o» دائرة (س ص نق)، و«r» مستطيل (س1 ص1 س2 ص2 نق).
  static const _shapes = {
    'scales': 'M12 3v18M7.5 21h9M4 6.5h16M4 6.5l-3 7.5M4 6.5l3 7.5M20 6.5l-3 7.5M20 6.5l3 7.5M1 14a3 3 0 0 0 6 0zM17 14a3 3 0 0 0 6 0z|o12 3 1',
    'court': 'M2.5 9l9.5-6 9.5 6zM4.5 9v9M6.5 9v9M9.5 9v9M11.2 9v9M12.8 9v9M14.5 9v9M17.5 9v9M19.5 9v9M3 18h18M1.5 21h21M3 18v3M21 18v3|o12 6.6 .9',
    'gavel': 'M14 3.5l6.5 6.5M10.5 7l6.5 6.5M14 3.5l-3.5 3.5M20.5 10l-3.5 3.5M13 3l-3.5 3.5M21.5 10.5L18 14M12.8 11.2L3.5 20.5M12 21h9M13.5 18.5h6V21',
    'invoice': 'M5.5 2h13v20l-2.2-1.6-2.1 1.6-2.2-1.6-2.1 1.6-2.2-1.6L5.5 22zM9.3 14.2l5.4-6.4M8.5 17h7|o9.6 8.6 1.2|o14.4 13.4 1.2',
    'calc': 'M8.5 12h.01M12 12h.01M15.5 12h.01M8.5 15.2h.01M12 15.2h.01M15.5 15.2h.01M8.5 18.4h.01M12 18.4h3.5|r5 2 19 22 2|r7.8 4.8 16.2 8.6 0',
    'doc': 'M6 2h8l5 5v15H6zM14 2v5h5M9 11h7M9 14h7M9 17h3',
    'book': 'M12 6C10 4.3 6 4.3 2.5 5v14c3.5-.7 7.5-.7 9.5 1 2-1.7 6-1.7 9.5-1V5C18 4.3 14 4.3 12 6zM12 6v14M5 8.5c1.7-.2 3.3 0 4.5.5M5 11.5c1.7-.2 3.3 0 4.5.5M19 8.5c-1.7-.2-3.3 0-4.5.5M19 11.5c-1.7-.2-3.3 0-4.5.5',
    'chart': 'M2 21h20M4 21v-5h2.6v5M9 21v-8h2.6v8M14 21V10h2.6v11M19 21V6.5h2.4V21M2.5 11.5l6-4 4.5 2L20 2.5M16.5 2.5H20V6',
    'nib': 'M12 22L6.5 11 9 3h6l2.5 8zM12 22v-9M9 3h6|o12 11.8 1.2',
    'seal': 'M8 14.2L6.5 22l5.5-3 5.5 3L16 14.2M10 9l1.5 1.5L14.2 7.5|o12 9 6.5|o12 9 4',
  };

  static final _num = RegExp(r'-?\d*\.?\d+');
  static final _cmd = RegExp(r'([MmLlHhVvCcAaZzor])([^MmLlHhVvCcAaZzor|]*)');

  static Path _draw(String d) {
    final p = Path();
    var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
    for (final m in _cmd.allMatches(d)) {
      final c = m[1]!;
      final n = [for (final v in _num.allMatches(m[2]!)) double.parse(v[0]!)];
      final rel = c.toLowerCase() == c;
      switch (c.toLowerCase()) {
        case 'o':
          p.addOval(Rect.fromCircle(center: Offset(n[0], n[1]), radius: n[2]));
        case 'r':
          p.addRRect(RRect.fromLTRBR(n[0], n[1], n[2], n[3], Radius.circular(n[4])));
        case 'z':
          p.close();
          (x, y) = (sx, sy);
        case 'm' || 'l':
          for (var i = 0; i + 1 < n.length; i += 2) {
            (x, y) = rel ? (x + n[i], y + n[i + 1]) : (n[i], n[i + 1]);
            if (i == 0 && c.toLowerCase() == 'm') {
              p.moveTo(x, y);
              (sx, sy) = (x, y);
            } else {
              p.lineTo(x, y);
            }
          }
        case 'h':
          for (final v in n) {
            x = rel ? x + v : v;
            p.lineTo(x, y);
          }
        case 'v':
          for (final v in n) {
            y = rel ? y + v : v;
            p.lineTo(x, y);
          }
        case 'c':
          for (var i = 0; i + 5 < n.length; i += 6) {
            final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
            p.cubicTo(ox + n[i], oy + n[i + 1], ox + n[i + 2], oy + n[i + 3], ox + n[i + 4], oy + n[i + 5]);
            (x, y) = (ox + n[i + 4], oy + n[i + 5]);
          }
        case 'a':
          for (var i = 0; i + 6 < n.length; i += 7) {
            (x, y) = rel ? (x + n[i + 5], y + n[i + 6]) : (n[i + 5], n[i + 6]);
            p.arcToPoint(Offset(x, y), radius: Radius.elliptical(n[i], n[i + 1]), rotation: n[i + 2], largeArc: n[i + 3] == 1, clockwise: n[i + 4] == 1);
          }
      }
    }
    return p;
  }
}
