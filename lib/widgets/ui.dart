import '../data/edit_watch.dart';
import '../core/platform.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../logic/search.dart';
import '../core/palette.dart';
import '../logic/dates.dart';
import '../services/contact.dart';
import '../services/speech.dart';
import '../state/app_state.dart';
import 'package:provider/provider.dart';
import 'desktop.dart';
import 'nav.dart';
import 'search_history.dart';

const _shadow = [
  BoxShadow(color: Color(0x1214161A), blurRadius: 10, offset: Offset(0, 2)),
];
List<BoxShadow> cardShadow(AppPalette p) => p.dark ? const [] : _shadow;

TextStyle head(double size, Color color, {FontWeight w = FontWeight.w600}) =>
    TextStyle(
      fontFamily: kHeadFont,
      fontSize: size,
      color: color,
      fontWeight: w,
      height: 1.35,
    );
TextStyle txt(
  double size,
  Color color, {
  FontWeight w = FontWeight.w400,
  double? height,
}) => TextStyle(
  fontFamily: kBodyFont,
  fontSize: size,
  color: color,
  fontWeight: w,
  height: height,
);

class Gap extends StatelessWidget {
  const Gap(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}

/// نصف قطر ركني الصفحة العلويين على الكمبيوتر، ومعه انحناءة لسان الشريط.
const double kPageCurve = 26;

/// عرض الشريط الرفيع يسار الصفحة.
const double kPageStrip = 10;

/// يقرّب المقاس لأقرب بكسل كامل على الشاشة بتكبيرها الحالي، فلا تبهت حافته.
double snapPx(double v, double dpr) => (v * dpr).round() / dpr;

/// 1.61 الكمبيوتر: ارتفاع الرأس الغامق واحد في كل الشاشات والصفحات الداخلية، فتبدأ الصفحة الفاتحة
/// من نفس المكان وبنفس المقاس دائماً، مهما كان محتوى الرأس أو حجم الخط.
const double kDesktopHeader = 109;

/// [kDesktopHeader] على بكسل كامل، فتنتهي حافته عند أول الصفحة بلا خط باهت.
double desktopHeaderHeight(double dpr) => (kDesktopHeader * dpr - 0.01).ceil() / dpr;

/// خلفية رأس الشاشة. الموبايل: حوافه السفلية ملفوفة لأسفل بـ[radius].
/// 1.59 الكمبيوتر: الصفحة نافذة ركناها العلويان ملفوفان، والرأس يحيط بهما، ومحتواه متوسط في ارتفاعه الثابت.
class HeaderFrame extends StatelessWidget {
  const HeaderFrame({super.key, required this.radius, required this.padding, required this.child});
  final double radius;
  final EdgeInsets padding;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    if (!isDesktop) {
      return Container(
        decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius))),
        padding: padding,
        child: child,
      );
    }
    return CustomPaint(
      painter: _PageCorners(p.ch),
      child: _FixedHeader(
        dpr: MediaQuery.devicePixelRatioOf(context),
        child: Padding(padding: EdgeInsets.only(left: padding.left, right: padding.right), child: child),
      ),
    );
  }
}

class _FixedHeader extends SingleChildRenderObjectWidget {
  const _FixedHeader({required this.dpr, required super.child});
  final double dpr;
  @override
  RenderObject createRenderObject(BuildContext context) => RenderFixedHeader(dpr);
  @override
  void updateRenderObject(BuildContext context, RenderFixedHeader o) => o.dpr = dpr;
}

/// ارتفاع ثابت والمحتوى متوسط فيه. المحتوى الأطول من المساحة (اسم على ثلاثة أسطر في معاينة ضيقة
/// وخط كبير) يصغر كله بالقدر اللازم فقط، فلا يُقطع منه شيء ولا تتحرك الصفحة.
class RenderFixedHeader extends RenderBox with RenderObjectWithChildMixin<RenderBox> {
  RenderFixedHeader(this._dpr);
  static const _edge = 6.0;
  double _dpr;
  set dpr(double v) {
    if (v == _dpr) return;
    _dpr = v;
    markNeedsLayout();
  }

  double scale = 1, _dy = 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(Size(constraints.maxWidth, desktopHeaderHeight(_dpr)));

  @override
  void performLayout() {
    final w = constraints.maxWidth, h = desktopHeaderHeight(_dpr);
    for (scale = 1; ; scale -= 0.02) {
      child!.layout(BoxConstraints.tightFor(width: w / scale), parentUsesSize: true);
      if (child!.size.height * scale <= h - 2 * _edge + 0.5 || scale < 0.5) break;
    }
    size = constraints.constrain(Size(w, h));
    _dy = snapPx((h - child!.size.height * scale) / 2 - 1, _dpr);
  }

  Matrix4 get _place => Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(0, _dy, 0);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_place);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(transform: _place, position: position, hitTest: (r, at) => child!.hitTest(r, position: at));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (scale == 1) {
      layer = null;
      context.paintChild(child!, offset + Offset(0, _dy));
    } else {
      layer = context.pushTransform(needsCompositing, offset, _place, (c, o) => c.paintChild(child!, o), oldLayer: layer as TransformLayer?);
    }
  }
}

/// ركنا الصفحة تحت الرأس مباشرة.
class _PageCorners extends CustomPainter {
  _PageCorners(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const r = kPageCurve;
    final h = size.height, w = size.width;
    // يبدآن من داخل الرأس ببكسلين، فلا يظهر خط بينه وبينهما.
    const over = 2.0;
    final paint = Paint()..color = color;
    canvas.drawRect(Offset.zero & size, paint);
    canvas.drawPath(
      Path()
        ..moveTo(0, h - over)
        ..lineTo(r, h - over)
        ..lineTo(r, h)
        ..arcToPoint(Offset(0, h + r), radius: const Radius.circular(r), clockwise: false)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w, h - over)
        ..lineTo(w - r, h - over)
        ..lineTo(w - r, h)
        ..arcToPoint(Offset(w, h + r), radius: const Radius.circular(r))
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PageCorners old) => old.color != color;
}

/// هيدر الشاشات الداخلية (فحمي، حواف سفلية 22).
class TopHeader extends StatelessWidget {
  const TopHeader({
    super.key,
    required this.title,
    this.sub,
    this.onBack,
    this.right = const [],
    this.extra,
    this.showBack = true,
    this.titleLines = 1,
    this.titleScale = 1,
    this.fitTitle = false,
    this.badge,
  });
  final String title;

  /// شارة تظهر على اليسار تحت العنوان (مثل شارة ق6 للملف).
  final Widget? badge;

  /// حجم العنوان نسبة لحجمه العادي (مثل 0.88 لعنوان طويل).
  final double titleScale;

  /// العنوان كاملاً في سطر واحد: يصغر ليسع المساحة بدل أن يُقطع.
  final bool fitTitle;

  /// عدد أسطر العنوان: 1 للعادي، وأكثر لأسماء الملفات حتى تظهر كاملة.
  final int titleLines;
  final String? sub;
  final VoidCallback? onBack;
  final List<Widget> right;
  final Widget? extra;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return HeaderFrame(
      radius: 22,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 12,
        16,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (showBack && !isDesktop)
                HBtn(
                  icon: 'back',
                  label: 'رجوع',
                  onTap: onBack ?? () => backSelf(context),
                ),
              if (showBack && !isDesktop) const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (fitTitle)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(title, style: head(FS.title * titleScale, p.onch), maxLines: 1),
                      )
                    else
                      Text(
                        title,
                        style: head(FS.title * titleScale, p.onch),
                        maxLines: titleLines,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (sub != null && sub!.isNotEmpty)
                      Text(
                        sub!,
                        style: txt(FS.meta, p.onch2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              for (final r in right) ...[const Gap(8), r],
              // الكمبيوتر: زر «رجوع» واضح أعلى اليسار.
              if (showBack && isDesktop) ...[
                const Gap(10),
                if (PaneClose.of(context) != null && ModalRoute.of(context)?.settings.name == 'preview')
                  BackWord(label: 'إغلاق المعاينة', icon: 'x', onTap: PaneClose.of(context)!.close)
                else
                  BackWord(onTap: onBack ?? () => backSelf(context)),
              ],
            ],
          ),
          if (badge != null) Align(alignment: AlignmentDirectional.centerEnd, child: badge),
          if (extra != null) ...[const Gap(10), extra!],
        ],
      ),
    );
  }
}

/// زر «رجوع» بسهم وكلمة (الكمبيوتر).
class BackWord extends StatelessWidget {
  const BackWord({super.key, required this.onTap, this.bg, this.fg, this.label = 'رجوع', this.icon = 'back'});
  final String label, icon;
  final VoidCallback onTap;
  final Color? bg;
  final Color? fg;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: bg ?? p.ch2,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.ltr,
              children: [
                AppIcon(icon, color: fg ?? p.gold, size: 17),
                const Gap(8),
                Text(label, style: txt(FS.body, fg ?? p.onch, w: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// الكمبيوتر: نافذة في المنتصف بدل الورقة السفلية، وزر «رجوع» أعلى يسارها.
Future<T?> desktopDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Color? bg,
  bool dismissible = true,
}) {
  final p = AppPalette.of(context);
  return showDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: const Color(0x8C0A0B0D),
    builder: (c) => Dialog(
      backgroundColor: bg ?? p.bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(c).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (dismissible)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: BackWord(onTap: () => popSelf(c), bg: p.chip, fg: p.ink),
                ),
              ),
            Flexible(child: builder(c)),
          ],
        ),
      ),
    ),
  );
}

/// زر دائري 44 فوق الهيدر.
class HBtn extends StatelessWidget {
  const HBtn({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.badge,
    this.bg,
    this.fg,
    this.size = 44,
  });
  final double size;
  final String icon;
  final String label;
  final VoidCallback? onTap;
  final String? badge;
  final Color? bg;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: bg ?? p.ch2,
          shape: const CircleBorder(),
          child: InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AppIcon(icon, color: fg ?? p.onch, size: 19),
                  if (badge != null)
                    Positioned(
                      top: 3,
                      left: 2,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5675A),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badge!,
                          style: txt(10.5, Colors.white, w: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// عداد الأيام الدائري.
class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.days,
    required this.total,
    required this.color,
    this.size = 56,
    this.track,
    this.textColor,
    this.label = '',
  });
  final int days;
  final int total;
  final Color color;
  final double size;
  final Color? track;
  final Color? textColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final frac = total <= 0 ? 1.0 : (days / total).clamp(0.04, 1.0).toDouble();
    return Semantics(
      label: 'باقٍ ${daysCount(days)}',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _RingPainter(frac, color, track ?? p.line),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$days',
                  style: txt(
                    (size * 0.3).floorToDouble(),
                    color,
                    w: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
                Text(
                  label.isNotEmpty
                      ? label
                      : (days.abs() == 1
                            ? 'يوم'
                            : days.abs() == 2
                            ? 'يومان'
                            : (days.abs() % 100 >= 3 && days.abs() % 100 <= 10)
                            ? 'أيام'
                            : 'يوماً'),
                  style: txt(9, textColor ?? p.mut, height: 1.05),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.frac, this.color, this.track);
  final double frac;
  final Color color;
  final Color track;
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2 - 4;
    final c = Offset(s.width / 2, s.height / 2);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * frac,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.frac != frac || o.color != color || o.track != track;
}

/// لون العداد حسب قرب الميعاد.
Color urgencyColor(AppPalette p, int days) =>
    days <= 5 ? p.red : (days <= 13 ? p.org : p.grn);

/// دائرة «متأخر».
class LateDot extends StatelessWidget {
  const LateDot({super.key, required this.days, this.size = 48});
  final int days;
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.redSoft,
        shape: BoxShape.circle,
        border: Border.all(color: p.red, width: 2),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$days',
            style: txt(15, p.red, w: FontWeight.w700, height: 1.05),
          ),
          Text('تأخير', style: txt(8.5, p.red, height: 1.05)),
        ],
      ),
    );
  }
}

class DoneDot extends StatelessWidget {
  const DoneDot({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: p.wab, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: AppIcon('check', color: p.grn, size: 22, weight: 2.4),
    );
  }
}

/// الكمبيوتر: ارتفاع واحد لسطور العملاء والملفات والمواعيد.
const double kRecordHeight = 68;
Widget recordBox(Widget child) => isDesktop ? ConstrainedBox(constraints: const BoxConstraints(minHeight: kRecordHeight), child: child) : child;

/// مثل GestureDetector، ويزيد على الكمبيوتر أنه يُحدد بالأسهم ويُضغط بـEnter.
class Tap extends StatelessWidget {
  const Tap({super.key, this.onTap, this.onLongPress, this.onTapDown, this.onTapUp, this.onTapCancel, this.behavior, required this.child});
  final VoidCallback? onTap, onLongPress, onTapCancel;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final HitTestBehavior? behavior;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final touch = GestureDetector(
      behavior: behavior,
      onTap: onTap,
      onLongPress: onLongPress,
      onTapDown: onTapDown,
      onTapUp: onTapUp,
      onTapCancel: onTapCancel,
      child: child,
    );
    if (!isDesktop || onTap == null) return touch;
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          onTap!();
          return null;
        }),
      },
      child: touch,
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10),
    this.onTap,
    this.border,
    this.radius = 18,
    this.color,
    this.opacity = 1,
  });
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final BoxBorder? border;
  final double radius;
  final Color? color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Opacity(
      opacity: opacity,
      child: Container(
        decoration: BoxDecoration(
          color: color ?? p.surf,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: cardShadow(p),
          border: border,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap == null
                ? null
                : () {
                    SearchScope.opened(context);
                    onTap!();
                  },
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.bg,
    this.fg,
    this.icon,
    this.size = FS.cap,
    this.border,
  });
  final String text;
  final Color? bg;
  final Color? fg;
  final String? icon;
  final double size;
  final Color? border;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = fg ?? p.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: bg ?? p.chip,
        borderRadius: BorderRadius.circular(999),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, color: c, size: 12, weight: 2),
            const Gap(3),
          ],
          Flexible(child: Text(text, style: txt(size, c, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

class TaxTag extends StatelessWidget {
  const TaxTag(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: p.ch2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.chl),
      ),
      child: Text(text, style: txt(FS.meta, p.onch, w: FontWeight.w600)),
    );
  }
}

class DashTag extends StatelessWidget {
  const DashTag(this.text, {super.key, this.onTap, this.solid = false});
  final String text;
  final VoidCallback? onTap;
  final bool solid;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: CustomPaint(
        painter: solid ? null : _DashPainter(p.gold, 999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: solid
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.gold),
                )
              : null,
          child: Text(text, style: txt(FS.meta, p.gold, w: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.radius, {this.width = 1});
  final Color color;
  final double radius;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(math.min(radius, size.height / 2)),
    );
    final path = Path()..addRRect(r.deflate(width / 2));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// زر بحدود متقطعة ذهبية (إضافة نوع آخر / نموذج باسم حر).
class DashedButton extends StatelessWidget {
  const DashedButton({
    super.key,
    required this.text,
    this.onTap,
    this.height = 46,
    this.icon = 'plus',
  });
  final String text;
  final VoidCallback? onTap;
  final double height;
  final String icon;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: CustomPaint(
        painter: _DashPainter(p.gold, 14, width: 1.5),
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, color: p.goldt, size: 16, weight: 2.2),
              const Gap(6),
              Text(text, style: txt(FS.body, p.goldt, w: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class Kv extends StatelessWidget {
  const Kv(this.k, this.v, {super.key, this.vColor});
  final String k;
  final String v;
  final Color? vColor;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          k,
          style: txt(FS.cap, p.mut),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const Gap(2),
        HiText(
          v.isEmpty ? '—' : v,
          // 1.59: القيمة كاملة (الملاحظات كانت تُقص على سطرين).
          style: txt(FS.body, vColor ?? p.ink, w: FontWeight.w600),
        ),
      ],
    );
  }
}

/// يمنع تكرار الضغط على زر حفظ أو إرسال أثناء تنفيذه، فلا يُحفظ مرتين ولا يرجع خطوتين.
class TapGuard extends StatefulWidget {
  const TapGuard({super.key, required this.onTap, required this.builder});
  final VoidCallback? onTap;
  final Widget Function(VoidCallback? tap) builder;
  @override
  State<TapGuard> createState() => _TapGuardState();
}

class _TapGuardState extends State<TapGuard> {
  bool _busy = false;
  Future<void> _run() async {
    if (_busy || widget.onTap == null) return;
    _busy = true;
    try {
      final r = (widget.onTap as dynamic)();
      if (r is Future) await r;
    } finally {
      if (mounted) _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(widget.onTap == null ? null : _run);
}

/// الكمبيوتر: الزر الأساسي في الشاشة أو النافذة، يضغطه Enter (lib/widgets/keyboard_nav.dart).
class EnterTarget extends StatefulWidget {
  const EnterTarget({super.key, required this.label, required this.onEnter, required this.child});
  final String label;
  final VoidCallback? onEnter;
  final Widget child;

  static final all = <EnterTargetState>{};

  /// الحذف والمسح لا يُنفَّذان بـEnter إلا بعد تحديد زرهما نفسه.
  static bool destructive(String label) => label.contains('حذف') || label.contains('مسح') || label.contains('بداية جديدة');

  @override
  State<EnterTarget> createState() => EnterTargetState();
}

class EnterTargetState extends State<EnterTarget> {
  @override
  void initState() {
    super.initState();
    EnterTarget.all.add(this);
  }

  @override
  void dispose() {
    EnterTarget.all.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// زر أساسي فحمي.
class PBtn extends StatelessWidget {
  const PBtn(
    this.text, {
    super.key,
    this.icon,
    this.onTap,
    this.flex = 1,
    this.height = 44,
    this.goldBorder = false,
    this.ask = true,
  });

  /// الكمبيوتر (2026-12-29): تأكيد قبل كل حفظ أو إسناد أو تنفيذ. false لمن له تنبيه خاص به.
  final bool ask;
  final String text;
  final String? icon;
  final VoidCallback? onTap;
  final int flex;
  final double height;
  final bool goldBorder;
  static const _commits = {'إسناد المهمة', 'إعادة الإسناد', 'تم تقديم الإقرار', 'إلغاء «تم التقديم»', 'بدء التنفيذ', 'تم التنفيذ'};

  VoidCallback? _asked(BuildContext context) {
    final run = onTap;
    if (run == null || !isDesktop || !ask || !(text.startsWith('حفظ') || _commits.contains(text))) return run;
    return () async {
      if (!await confirm(context, 'تأكيد: $text؟', 'راجع البيانات قبل المتابعة.', yes: 'تأكيد')) return;
      final r = (run as dynamic)();
      if (r is Future) await r;
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.ch,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: goldBorder
            ? BorderSide(color: p.gold, width: 1.5)
            : BorderSide.none,
      ),
      child: TapGuard(
        onTap: _asked(context),
        builder: (tap) => EnterTarget(
          label: text,
          onEnter: tap,
          child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  AppIcon(
                    icon!,
                    color: p.gold,
                    size: 18,
                    weight: icon == 'check' ? 2.4 : 1.8,
                  ),
                  const Gap(8),
                ],
                Flexible(
                  child: Text(
                    text,
                    style: txt(FS.data, p.onch, w: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }
}

/// زر بحدود ذهبية.
class OBtn extends StatelessWidget {
  const OBtn(
    this.text, {
    super.key,
    this.icon,
    this.onTap,
    this.height = 44,
    this.color,
  });
  final String text;
  final String? icon;
  final VoidCallback? onTap;
  final double height;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = color ?? p.goldt;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color ?? p.gold, width: 1.5),
      ),
      child: TapGuard(
        onTap: onTap,
        builder: (tap) => InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  AppIcon(icon!, color: c, size: 18),
                  const Gap(8),
                ],
                Flexible(
                  child: Text(
                    text,
                    style: txt(FS.data, c, w: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// زر قسم واضح (إطار + أيقونة + ظل خفيف). لا يكون محدداً افتراضياً،
/// ويتحدد بالذهبي فقط عند الضغط عليه وطوال فتح الشاشة التابعة له.
class TileBtn extends StatefulWidget {
  const TileBtn(
    this.text, {
    super.key,
    required this.icon,
    required this.onTap,
    this.count = 0,
  });
  final String text;
  final String icon;
  final int count;
  final Future<void> Function() onTap;
  @override
  State<TileBtn> createState() => _TileBtnState();
}

class _TileBtnState extends State<TileBtn> {
  bool on = false;

  Future<void> _tap() async {
    setState(() => on = true);
    try {
      await widget.onTap();
    } finally {
      if (mounted) setState(() => on = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final fg = on ? p.goldt : p.ink;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: on ? p.golds : p.surf,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: on ? p.gold : p.line, width: on ? 1.6 : 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(16),
          onTapDown: (_) => setState(() => on = true),
          onTapCancel: () => setState(() => on = false),
          onTap: _tap,
          child: SizedBox(
            height: 58,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(widget.icon, color: on ? p.gold : p.ink, size: 19),
                    if (widget.count > 0) ...[
                      const Gap(5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: on ? p.gold : p.ch,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${widget.count}',
                          style: txt(
                            10.5,
                            on ? p.ch : p.gold,
                            w: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const Gap(3),
                Text(
                  widget.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: txt(FS.meta, fg, w: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// زر ذهبي ممتلئ (الشاشات الفاخرة).
class GoldBtn extends StatelessWidget {
  const GoldBtn(
    this.text, {
    super.key,
    this.onTap,
    this.height = 52,
    this.busy = false,
  });
  final String text;
  final VoidCallback? onTap;
  final double height;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.gold,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(16),
        onTap: busy ? null : onTap,
        child: SizedBox(
          height: height,
          child: Center(
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Color(0xFF17191C),
                    ),
                  )
                : Text(
                    text,
                    style: txt(
                      FS.h2,
                      const Color(0xFF17191C),
                      w: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// زر دائري صغير داخل الكروت (اتصال، واتساب، تنزيل، حذف).
/// 1.34: زر صغير واضح بأيقونة وكلمة (نسخ المستخدم، نسخ كلمة المرور، اتصال)، داخل البطاقات.
class ActionPill extends StatelessWidget {
  const ActionPill(this.text, {super.key, required this.icon, this.onTap, this.color});
  final String text;
  final String icon;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = color ?? p.gold;
    return Semantics(
      button: true,
      label: text,
      child: Material(
        color: c.withValues(alpha: 0.10),
        shape: StadiumBorder(side: BorderSide(color: c.withValues(alpha: 0.45))),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(icon, color: c, size: 16),
                  const SizedBox(width: 6),
                  Text(text, style: txt(FS.cap, c, w: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IBtn extends StatelessWidget {
  const IBtn({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.bg,
    this.fg,
    this.size = 44,
  });
  final String icon;
  final String label;
  final VoidCallback? onTap;
  final Color? bg;
  final Color? fg;
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: bg ?? p.chip,
          shape: const CircleBorder(),
          child: InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(child: AppIcon(icon, color: fg ?? p.ink, size: 19)),
            ),
          ),
        ),
      ),
    );
  }
}

class CallWa extends StatelessWidget {
  const CallWa({
    super.key,
    required this.phone,
    this.dark = false,
    this.onContact,
  });
  final String phone;
  final bool dark;

  /// 1.21: يُستدعى عند الاتصال أو الواتساب مع عميل ليُسجَّل في سجل التواصل ('call' أو 'whatsapp').
  final void Function(String kind)? onContact;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final enabled = phone.trim().isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IBtn(
          icon: isDesktop ? 'copy' : 'phone',
          label: isDesktop ? 'نسخ الرقم' : 'اتصال',
          bg: dark ? p.ch2 : null,
          fg: dark ? p.onch : null,
          onTap: enabled
              ? () {
                  if (isDesktop) {
                    Clipboard.setData(ClipboardData(text: phone));
                    toast(context, 'تم نسخ الرقم');
                    return;
                  }
                  onContact?.call('call');
                  callPhone(phone);
                }
              : null,
        ),
        const Gap(6),
        IBtn(
          icon: 'wa',
          label: 'واتساب',
          bg: dark ? p.ch2 : p.wab,
          fg: dark ? const Color(0xFF6FD39B) : p.wai,
          onTap: enabled
              ? () {
                  onContact?.call('whatsapp');
                  openWhatsApp(phone);
                }
              : null,
        ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.text,
    this.photo,
    this.size = 44,
    this.bg,
    this.fg,
    this.borderColor,
  });
  final String text;
  final String? photo;
  final double size;
  final Color? bg;
  final Color? fg;
  final Color? borderColor;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final hasPhoto =
        photo != null && photo!.isNotEmpty && File(photo!).existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg ?? p.ch2,
        shape: BoxShape.circle,
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1.5)
            : null,
        image: hasPhoto
            ? DecorationImage(image: FileImage(File(photo!)), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: hasPhoto
          ? null
          : Text(
              text,
              style: txt(
                (size / 3 + 2).floorToDouble(),
                fg ?? p.onch,
                w: FontWeight.w700,
              ),
            ),
    );
  }
}

/// رقم الملف الضريبي: 5 مربعات، وأرقام التسجيل 3 مربعات (الترتيب من اليسار لليمين).
class FileBox extends StatelessWidget {
  const FileBox(this.parts, {super.key, this.small = false});
  final List<String> parts;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) Gap(small ? 4 : 6),
            (small ? (Widget w) => w : (Widget w) => Expanded(child: w))(
              Container(
                constraints: BoxConstraints(minWidth: small ? 22 : 44),
                height: small ? 24 : 46,
                padding: EdgeInsets.symmetric(horizontal: small ? 4 : 6),
                decoration: BoxDecoration(
                  color: small ? p.chip : p.bg,
                  borderRadius: BorderRadius.circular(small ? 6 : 12),
                  border: Border.all(color: p.line),
                ),
                alignment: Alignment.center,
                child: Text(
                  parts[i].isEmpty ? '—' : parts[i],
                  style: txt(small ? FS.meta : FS.h2, p.ink, w: FontWeight.w600)
                      .copyWith(
                        letterSpacing: 1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// شارة «اتمد من … إلى …».
class ExtBadge extends StatelessWidget {
  const ExtBadge(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: p.extb,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon('cal', color: p.extt, size: 12, weight: 2),
          const Gap(4),
          Flexible(
            child: Text(text, style: txt(FS.cap, p.extt, w: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// «Designed by Eslam Moftah» + الدعم الفني (أول فتح و«عن التطبيق» فقط).
class FooterCredit extends StatelessWidget {
  const FooterCredit({super.key, this.dark = true, this.showNumber = true, this.color});

  /// لون النص والأيقونة (شاشات ما قبل الدخول على الكمبيوتر).
  final Color? color;
  final bool dark;

  /// شاشة الدخول تُخفي الرقم وتُبقي أيقونتي الاتصال والواتساب فقط.
  final bool showNumber;
  static const support = '01200533683';
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = color ?? (dark ? const Color(0xFF8F949C) : p.mut);
    final bt = dark ? p.ch2 : p.chip;
    Widget small(String icon, String label, Color ic, VoidCallback onTap) =>
        Semantics(
          button: true,
          label: label,
          child: InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: bt, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: AppIcon(icon, color: ic, size: 14),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Designed by Eslam Moftah',
            textDirection: TextDirection.ltr,
            style: txt(10, c).copyWith(letterSpacing: 0.4),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                showNumber ? 'الدعم الفني ' : 'الدعم الفني',
                style: txt(10, c),
              ),
              if (showNumber)
                Text(
                  support,
                  textDirection: TextDirection.ltr,
                  style: txt(10, c),
                ),
              small('phone', 'اتصال بالدعم الفني', c, () => callPhone(support)),
              small(
                'wa',
                'واتساب الدعم الفني',
                dark ? const Color(0xFF6FD39B) : p.wai,
                () => openWhatsApp(support),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 1.36 (قراره): إرشاد بخط صغير للمالك عند الإعدادات والخيارات المهمة، سطر مستقل بعرض الشاشة
/// (لا سطراً فرعياً تحت عنوان، حتى لا يضيّق العناوين). [managers]: يظهر لمدير المكتب أيضاً.
class OwnerHint extends StatelessWidget {
  const OwnerHint(this.text, {super.key, this.managers = false, this.pad = const EdgeInsets.only(top: 6)});
  final String text;
  final bool managers;
  final EdgeInsetsGeometry pad;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!(s.isOwner || (managers && s.canManage))) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    return Padding(
      key: const Key('owner-hint'),
      padding: pad,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AppIcon('info', color: p.mut, size: 13),
          ),
          const Gap(6),
          Expanded(
            child: Text(text, style: txt(FS.cap, p.mut, height: 1.55)),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.text, {
    super.key,
    this.trailing,
    this.size = FS.h2,
    this.color,
  });
  final String text;
  final Widget? trailing;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      children: [
        Expanded(child: Text(text, style: head(size, color ?? p.ink))),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class LinkText extends StatelessWidget {
  const LinkText(this.text, {super.key, this.onTap, this.icon});
  final String text;
  final VoidCallback? onTap;
  final String? icon;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              AppIcon(icon!, color: p.goldt, size: 16, weight: 2.2),
              const Gap(4),
            ],
            Text(text, style: txt(FS.meta, p.goldt, w: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// صندوق ملاحظة بأيقونة.
class NoteBox extends StatelessWidget {
  const NoteBox({
    super.key,
    required this.text,
    this.icon = 'bell',
    this.bg,
    this.fg,
    this.border,
  });
  final String text;
  final String icon;
  final Color? bg;
  final Color? fg;
  final Color? border;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = fg ?? p.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg ?? p.chip,
        borderRadius: BorderRadius.circular(14),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, color: c, size: 17),
          const Gap(8),
          Expanded(child: Text(text, style: txt(FS.meta, c, height: 1.55))),
        ],
      ),
    );
  }
}

/// مجموعة اختيار مجزأة.
class Seg extends StatelessWidget {
  const Seg({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 40,
    this.pad = 4,
  });
  final double height, pad;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: p.chip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const Gap(6),
            Expanded(
              child: Semantics(
                selected: options[i] == selected,
                button: true,
                child: Tap(
                  onTap: () => onChanged(options[i]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: height,
                    decoration: BoxDecoration(
                      color: options[i] == selected ? p.ch : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: options[i] == selected
                            ? p.gold
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (options[i] == selected) ...[
                          AppIcon(
                            'check',
                            color: p.gold,
                            size: 15,
                            weight: 2.4,
                          ),
                          const Gap(6),
                        ],
                        Flexible(
                          child: Text(
                            options[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: txt(
                              FS.body,
                              options[i] == selected ? p.onch : p.mut,
                              w: options[i] == selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// شرائح الفلترة (فوق الهيدر أو فوق الخلفية).
class FilterChips extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.onHeader = true,
  });
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  final bool onHeader;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const Gap(6),
            _KeepVisible(
              active: options[i] == selected,
              child: Tap(
                onTap: () => onChanged(options[i]),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: onHeader
                        ? p.ch2
                        : (options[i] == selected ? p.ch : p.surf),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: options[i] == selected
                          ? p.gold
                          : (onHeader ? Colors.transparent : p.line),
                      width: options[i] == selected ? 1.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    options[i],
                    style: txt(
                      FS.meta,
                      options[i] == selected
                          ? (onHeader ? p.gold : p.onch)
                          : (onHeader ? p.onch2 : p.mut),
                      w: options[i] == selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// يُظهر الشريحة المختارة داخل الصف الأفقي لو تغيّرت بالسحب أو من خارجها.
class _KeepVisible extends StatefulWidget {
  const _KeepVisible({required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<_KeepVisible> createState() => _KeepVisibleState();
}

class _KeepVisibleState extends State<_KeepVisible> {
  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted)
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
      );
  });
  @override
  void didUpdateWidget(_KeepVisible old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _show();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// حقل بحث فوق الهيدر.
/// الكمبيوتر: سطر واحد في الرأس، القوائم يميناً وخانة البحث وزر المشاركة في أقصى اليسار بارتفاع أزرارها.
class HeaderTools extends StatelessWidget {
  const HeaderTools({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    required this.controller,
    required this.hint,
    required this.onSearch,
    this.section,
    this.exportLabel = '',
    this.onExport,
  });
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSearch;

  /// اسم القسم في «آخر ما بحثت عنه».
  final String? section;
  final String exportLabel;
  final VoidCallback? onExport;

  static const _h = 36.0;

  @override
  Widget build(BuildContext context) {
    // عرض القوائم كما ستُرسم، وما يبقى للبحث: يضيق البحث أولاً ثم تُمرَّر القوائم.
    var chips = 6.0 * (options.length - 1);
    for (final o in options) {
      final t = TextPainter(
        text: TextSpan(text: o, style: txt(FS.meta, Colors.white, w: FontWeight.w600)),
        textDirection: TextDirection.rtl,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      chips += t.width + 32;
    }
    return LayoutBuilder(
      builder: (context, box) {
        final button = onExport == null ? 0.0 : _h + 8;
        final search = (box.maxWidth - chips - button - 16).clamp(150.0, 370.0);
        return Row(
          children: [
            Expanded(child: FilterChips(options: options, selected: selected, onChanged: onChanged)),
            const Gap(10),
            SizedBox(
              width: search,
              child: HeaderSearch(controller: controller, hint: hint, height: _h, active: controller.text.isNotEmpty, onChanged: onSearch, section: section),
            ),
            if (onExport != null) ...[const Gap(8), HBtn(icon: 'export', label: exportLabel, size: _h, onTap: onExport)],
          ],
        );
      },
    );
  }
}

class HeaderSearch extends StatelessWidget {
  const HeaderSearch({
    super.key,
    required this.controller,
    this.hint = 'بحث',
    this.onChanged,
    this.onSubmitted,
    this.active = false,
    this.autofocus = false,
    this.readOnly = false,
    this.onTap,
    this.focusNode,
    this.height = 46,
    this.section,
  });

  /// الكمبيوتر: القسم الذي تُحفظ له آخر عمليات البحث.
  final String? section;
  final double height;
  final bool autofocus;
  final bool readOnly; // شريط يفتح شاشة البحث عند الضغط
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool active;
  @override
  Widget build(BuildContext context) => section == null || !isDesktop
      ? _field(context, focusNode, onSubmitted, onTap, active)
      : SearchHistoryBox(
          section: section!,
          controller: controller,
          onChanged: onChanged,
          focusNode: focusNode,
          builder: (focus, submit, tap, open) => _field(context, focus, (v) {
            submit();
            onSubmitted?.call(v);
          }, tap, active || open),
        );

  Widget _field(BuildContext context, FocusNode? focusNode, ValueChanged<String>? onSubmitted, VoidCallback? onTap, bool active) {
    final p = AppPalette.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: p.ch2,
        borderRadius: BorderRadius.circular(14),
        border: active ? Border.all(color: p.gold, width: 1.5) : null,
      ),
      child: Row(
        children: [
          AppIcon('search', color: active ? p.gold : p.onch2, size: 18),
          const Gap(8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              readOnly: readOnly,
              onTap: onTap,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: txt(FS.body, p.onch),
              cursorColor: p.gold,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: txt(FS.body, p.onch2),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Tap(
              onTap: () {
                controller.clear();
                onChanged?.call('');
              },
              child: AppIcon('x', color: p.onch2, size: 16),
            ),
        ],
      ),
    );
  }
}

/// زر الميكروفون داخل الخانة.
class MicButton extends StatelessWidget {
  const MicButton({super.key, required this.owner, required this.controller});
  final Object owner;
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) {
    if (isDesktop) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Speech.instance,
      builder: (context, _) {
        final live = Speech.instance.isListening(owner);
        return Semantics(
          button: true,
          label: live ? 'إيقاف الاستماع' : 'إدخال بالصوت',
          child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              final base = controller.text;
              final err = await Speech.instance.toggle(owner, (t, fin) {
                final sep =
                    base.isEmpty || base.endsWith(' ') || base.endsWith('\n')
                    ? ''
                    : ' ';
                controller.text = '$base$sep$t';
                controller.selection = TextSelection.collapsed(
                  offset: controller.text.length,
                );
              });
              if (err != null && context.mounted) toast(context, err);
            },
            child: SizedBox(
              width: 40,
              height: 44,
              child: Center(child: MicDot(live: live)),
            ),
          )),
        );
      },
    );
  }
}

/// دائرة الميكروفون: عند الاستماع تتحول للأحمر وحولها موجتان تتسعان باستمرار
/// وتكبر مع مستوى الصوت، فيظهر أنه جاهز ويسمع.
class MicDot extends StatefulWidget {
  const MicDot({required this.live});
  final bool live;
  @override
  State<MicDot> createState() => MicDotState();
}

class MicDotState extends State<MicDot> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.live) _a.repeat();
  }

  @override
  void didUpdateWidget(covariant MicDot old) {
    super.didUpdateWidget(old);
    if (widget.live && !_a.isAnimating) _a.repeat();
    if (!widget.live && _a.isAnimating) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final live = widget.live;
    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: live ? 34 : 32,
      height: live ? 34 : 32,
      decoration: BoxDecoration(
        color: live ? p.red : p.chip,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: AppIcon(
        'mic',
        color: live ? Colors.white : p.ink,
        size: live ? 17 : 16,
        weight: live ? 2 : 1.8,
      ),
    );
    if (!live) return dot;
    return ValueListenableBuilder<double>(
      valueListenable: Speech.instance.level,
      builder: (context, lv, child) => AnimatedBuilder(
        animation: _a,
        builder: (context, _) => SizedBox(
          width: 40,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              for (final off in const [0.0, 0.5])
                Builder(
                  builder: (_) {
                    final t = (_a.value + off) % 1.0;
                    final d = 34 + 22 * t + 8 * lv;
                    return Container(
                      width: d,
                      height: d,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.red.withValues(alpha: 0.28 * (1 - t)),
                      ),
                    );
                  },
                ),
              Transform.scale(scale: 1 + 0.08 * lv, child: child),
            ],
          ),
        ),
      ),
      child: dot,
    );
  }
}

/// خانة إدخال بالتصميم المعتمد: عنوان + خانة 44 + أيقونة + ميكروفون.
class AppField extends StatefulWidget {
  const AppField({
    super.key,
    required this.label,
    this.controller,
    this.icon,
    this.hint,
    this.placeholder,
    this.mic = true,
    this.keyboard,
    this.obscure = false,
    this.maxLength,
    this.digitsOnly = false,
    this.ltr = false,
    this.onTap,
    this.value,
    this.dropdown = false,
    this.lock = false,
    this.compact = false,
    this.multiline = false,
    this.minLines = 3,
    this.error,
    this.onChanged,
    this.labelColor,
    this.required = false,
    this.matchOk = false,
    this.formatters,
    this.footer,
  });
  final String label;
  final List<TextInputFormatter>? formatters; // قيود إضافية على الكتابة
  final Widget? footer; // سطر صغير تحت الخانة (مثل عداد الحروف)
  final bool matchOk; // علامة ✓ خضراء (مطابقة كلمة المرور)
  final bool required; // خانة إلزامية: تظهر بجانبها علامة *
  final TextEditingController? controller;
  final String? icon;
  final String? hint;
  final String? placeholder;
  final bool mic;
  final TextInputType? keyboard;
  final bool obscure;
  final int? maxLength;
  final bool digitsOnly;
  final bool ltr;
  final VoidCallback? onTap; // للقوائم والتواريخ
  final String? value; // للعرض في وضع الاختيار
  final bool dropdown;
  final bool lock;
  final bool compact;
  final bool multiline;
  final int minLines;
  final String? error;
  final ValueChanged<String>? onChanged;
  final Color? labelColor;

  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  final _focus = FocusNode();
  bool _show = false;
  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    widget.controller?.addListener(_text);
    _was = widget.controller?.text ?? '';
  }

  late String _was;
  void _text() {
    final c = widget.controller;
    if (c == null || c.text == _was) return;
    _was = c.text;
    _edited();
  }

  /// 1.59: يعرف منها [UnsavedGuard] أن في الشاشة شيئاً لم يُحفظ.
  void _edited() {
    if (!mounted || widget.lock) return;
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      FieldEdited().dispatch(context);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) FieldEdited().dispatch(context);
      });
    }
  }

  @override
  void didUpdateWidget(AppField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_text);
      widget.controller?.addListener(_text);
      _was = widget.controller?.text ?? '';
    }
    if (widget.controller == null && (old.value ?? '') != (widget.value ?? '') && old.label == widget.label) _edited();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_text);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final active = _focus.hasFocus;
    final isPicker = widget.onTap != null || widget.controller == null;
    final c = widget.compact;
    final err = widget.error;
    final border = err != null
        ? Border.all(color: p.red, width: 1.5)
        : (active
              ? Border.all(color: p.gold, width: 1.5)
              : Border.all(color: p.line));
    final iconColor = active ? p.goldt : p.mut;
    Widget inner;
    if (isPicker) {
      final empty = (widget.value ?? '').isEmpty;
      inner = Text(
        empty ? (widget.placeholder ?? 'اختر') : widget.value!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: widget.ltr ? TextDirection.ltr : null,
        textAlign: widget.ltr ? TextAlign.right : TextAlign.start,
        style: txt(c ? 13.5 : FS.data, empty ? p.mut : p.ink),
      );
    } else {
      inner = TextField(
        controller: widget.controller,
        focusNode: _focus,
        keyboardType: widget.multiline
            ? TextInputType.multiline
            : widget.keyboard,
        obscureText: widget.obscure && !_show,
        obscuringCharacter: '*',
        maxLines: widget.multiline ? null : 1,
        minLines: widget.multiline ? widget.minLines : 1,
        maxLength: widget.maxLength,
        onChanged: widget.onChanged,
        textDirection: widget.ltr ? TextDirection.ltr : null,
        textAlign: widget.ltr ? TextAlign.right : TextAlign.start,
        inputFormatters: [
          if (widget.digitsOnly) FilteringTextInputFormatter.digitsOnly,
          ...?widget.formatters,
        ],
        style: txt(
          c ? 13.5 : FS.data,
          p.ink,
          height: widget.multiline ? 1.7 : null,
        ),
        cursorColor: p.goldt,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          counterText: '',
          hintText: widget.placeholder,
          hintStyle: txt(c ? 13.5 : FS.data, p.mut),
        ),
      );
    }
    final box = Container(
      constraints: BoxConstraints(minHeight: 44),
      padding: EdgeInsetsDirectional.only(
        start: c ? 12 : 14,
        end: widget.mic && !isPicker && !widget.obscure ? 4 : (c ? 12 : 14),
        top: widget.multiline ? 10 : 0,
        bottom: widget.multiline ? 10 : 0,
      ),
      decoration: BoxDecoration(
        color: widget.lock ? p.chip : p.surf,
        borderRadius: BorderRadius.circular(c ? 12 : 14),
        border: border,
        boxShadow: active
            ? [
                BoxShadow(
                  color: p.gold.withValues(alpha: 0.18),
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: widget.multiline
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            AppIcon(widget.icon!, color: iconColor, size: c ? 16 : 18),
            Gap(c ? 6 : 8),
          ],
          Expanded(
            child: SizedBox(
              height: widget.multiline ? null : 44,
              child: widget.multiline
                  ? inner
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: inner,
                    ),
            ),
          ),
          if (widget.matchOk) ...[
            Gap(6),
            AppIcon('check', color: p.grn, size: 18, weight: 2.6),
          ],
          if (widget.obscure && !isPicker)
            InkResponse(
              mouseCursor: WidgetStateMouseCursor.clickable,
              onTap: () => setState(() => _show = !_show),
              radius: 20,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: AppIcon(
                  _show ? 'eye' : 'eyeoff',
                  color: p.mut,
                  size: 18,
                ),
              ),
            ),
          if (widget.lock) AppIcon('lock', color: p.mut, size: 14),
          if (widget.dropdown)
            AppIcon('down', color: iconColor, size: c ? 16 : 18),
          if (widget.mic &&
              !isPicker &&
              !widget.obscure &&
              widget.controller != null)
            MicButton(
              owner: widget.controller!,
              controller: widget.controller!,
            ),
        ],
      ),
    );
    return TabStop(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: widget.label),
              if (widget.required)
                TextSpan(
                  text: ' *',
                  style: txt(c ? FS.cap : FS.meta, p.red, w: FontWeight.w700),
                ),
            ],
          ),
          style: txt(
            c ? FS.cap : FS.meta,
            widget.labelColor ??
                (err != null ? p.red : (active ? p.goldt : p.ink)),
            w: FontWeight.w600,
          ),
        ),
        Gap(c ? 4 : 6),
        isPicker
            ? InkWell(
                mouseCursor: WidgetStateMouseCursor.clickable,
                borderRadius: BorderRadius.circular(14),
                onTap: widget.lock ? null : widget.onTap,
                child: box,
              )
            : box,
        if (err != null) ...[
          const Gap(4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: AppIcon('info', color: p.red, size: 13, weight: 2.2),
              ),
              const Gap(4),
              Expanded(
                child: Text(
                  err,
                  style: txt(FS.cap, p.red, w: FontWeight.w600, height: 1.5),
                ),
              ),
            ],
          ),
        ] else if (widget.hint != null) ...[
          const Gap(4),
          Text(widget.hint!, style: txt(FS.cap, p.mut)),
        ],
        if (widget.footer != null) ...[const Gap(3), widget.footer!],
      ],
    ));
  }
}

/// محطة لمفتاح Tab: خانة إدخال، أو أزرار الحفظ أسفل النموذج ([last]) وتأتي بعد كل الخانات.
class TabStop extends StatelessWidget {
  const TabStop({super.key, this.last = false, required this.child});
  final bool last;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// 1.59 الكمبيوتر: زر الإضافة أعلى اليسار في رأس الشاشة، بشكل «إضافة قالب»، فلا يأخذ من مساحة البيانات.
class AddWord extends StatelessWidget {
  const AddWord(this.label, {super.key, required this.onTap, this.icon = 'plus'});
  final String label, icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => BackWord(label: label, icon: icon, onTap: onTap);
}

/// شريط أزرار سفلي ثابت.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      color: p.bg,
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        10 + MediaQuery.viewPaddingOf(context).bottom * 0,
      ),
      child: TabStop(last: true, child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Gap(8),
            Expanded(
              flex: children[i] is PBtn ? (children[i] as PBtn).flex : 1,
              child: children[i],
            ),
          ],
        ],
      )),
    );
  }
}

/// التحقق قبل الحفظ في كل شاشات الإدخال: يجمع الأخطاء بترتيب ظهور الخانات، ويكتب تحت كل خانة سبب الخطأ
/// والمطلوب، وينقل الشاشة لأول خطأ، ويُظهر تنبيهاً بعدد الأخطاء.
class FormCheck {
  final _errors = <String, String>{};
  final _keys = <String, GlobalKey>{};

  GlobalKey key(String field) => _keys.putIfAbsent(field, () => GlobalKey());
  String? err(String field) => _errors[field];
  bool get ok => _errors.isEmpty;
  void clear() => _errors.clear();
  void add(String field, String msg) => _errors.putIfAbsent(field, () => msg);
  void clearField(String field) => _errors.remove(field);

  /// يغلّف الخانة بمفتاح حتى ينتقل إليها عند الخطأ.
  Widget wrap(String field, Widget child) =>
      KeyedSubtree(key: key(field), child: child);

  /// يرجع true لو لا أخطاء، وإلا يُظهر التنبيه وينتقل لأول خانة فيها خطأ.
  bool report(BuildContext context) {
    if (_errors.isEmpty) return true;
    final first = _errors.keys.first;
    final ctx = _keys[first]?.currentContext;
    if (ctx != null)
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.15,
      );
    final n = _errors.length;
    toast(
      context,
      n == 1
          ? _errors[first]!
          : '${n == 2 ? 'يوجد خطآن' : 'يوجد $n ${n <= 10 ? 'أخطاء' : 'خطأً'}'}، أولهما: ${_errors[first]}'
                .replaceFirst('أولهما', n == 2 ? 'أولهما' : 'أولها'),
    );
    return false;
  }
}

/// رقم تليفون مقبول: أرقام فقط بعد حذف المسافات، 8 إلى 15 رقماً، وقد يبدأ بعلامة +.
bool validPhone(String v) =>
    RegExp(r'^\+?[0-9]{8,15}$').hasMatch(v.replaceAll(RegExp(r'[\s-]'), ''));

bool validEmail(String v) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v.trim());

/// سنة من 4 أرقام في مدى معقول.
bool validYear(String v) {
  final y = int.tryParse(v.trim());
  return y != null &&
      v.trim().length == 4 &&
      y >= 1950 &&
      y <= DateTime.now().year + 1;
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// مفتاح الرسائل العام، لتظهر «تم ...» بعد أي إجراء حتى لو أُغلقت الشاشة.
final appMessenger = GlobalKey<ScaffoldMessengerState>();

/// رسالة تمام الإجراء: علامة صح + نص، فوق كل الشاشات.
void doneToast(String msg, {BuildContext? context}) {
  final m =
      appMessenger.currentState ??
      (context != null && context.mounted
          ? ScaffoldMessenger.maybeOf(context)
          : null);
  if (m == null) return;
  final ctx = appMessenger.currentContext ?? context!;
  final p = AppPalette.of(ctx);
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2600),
        content: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: p.gold, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AppIcon('check', color: p.ch, size: 16, weight: 2.6),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
      ),
    );
}

/// 1.36 (قراره): قبل كل حذف أو تعديل كبير يظهر تنبيه بالآثار: ماذا سيحدث (والعدد)، ومن يتأثر
/// (هذا الهاتف أو كل أعضاء المكتب)، وهل يمكن التراجع. [who] و[undo] يظهران سطرين مستقلين تحت النص.
Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String yes = 'تأكيد',
  bool danger = false,
  String? who,
  String? undo,
}) async {
  final p = AppPalette.of(context);
  Widget row(String label, String v, Color c) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label: ', style: txt(FS.meta, p.ink, w: FontWeight.w700)),
          TextSpan(text: v, style: txt(FS.meta, c, height: 1.5)),
        ],
      ),
    ),
  );
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: head(FS.h2, p.ink)),
      content: who == null && undo == null
          ? Text(body, style: txt(FS.body, p.mut, height: 1.6))
          : SingleChildScrollView(
              child: Column(
                key: const Key('impact'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(body, style: txt(FS.body, p.mut, height: 1.6)),
                  if (who != null) row('من يتأثر', who, p.mut),
                  if (undo != null) row('هل يمكن التراجع', undo, danger ? p.red : p.mut),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => popSelf(c, false),
          child: Text('إلغاء', style: txt(FS.body, p.mut, w: FontWeight.w600)),
        ),
        EnterTarget(
          label: yes,
          onEnter: danger ? null : () => popSelf(c, true),
          child: TextButton(
            onPressed: () => popSelf(c, true),
            child: Text(
              yes,
              style: txt(FS.body, danger ? p.red : p.goldt, w: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// ورقة سفلية بالتصميم المعتمد.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? sub,
  required List<Widget> Function(BuildContext) children,
  bool dismissible = true,
}) {
  final p = AppPalette.of(context);
  if (isDesktop) {
    return EditWatch.during(desktopDialog<T>(
      context,
      dismissible: dismissible,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title.isNotEmpty) Text(title, style: head(FS.h2, p.ink)),
            if (sub != null) Text(sub, style: txt(FS.meta, p.mut)),
            const Gap(12),
            ...children(c).expand((w) => [w, const Gap(10)]),
          ],
        ),
      ),
    ));
  }
  return EditWatch.during(showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    useSafeArea: true,
    backgroundColor: p.bg,
    barrierColor: const Color(0x8C0A0B0D),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        10,
        18,
        24 + MediaQuery.viewInsetsOf(c).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFC9C9C4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Gap(12),
            if (title.isNotEmpty) Text(title, style: head(FS.h2, p.ink)),
            if (sub != null) Text(sub, style: txt(FS.meta, p.mut)),
            const Gap(12),
            ...children(c).expand((w) => [w, const Gap(10)]),
          ],
        ),
      ),
    ),
  ));
}

/// صف اختيار في الأوراق السفلية.
class OptRow extends StatelessWidget {
  const OptRow({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    this.selected = false,
    this.onTap,
    this.tint,
    this.iconColor,
  });
  final String icon;
  final String title;
  final String sub;
  final bool selected;
  final VoidCallback? onTap;
  final Color? tint;
  final Color? iconColor;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.surf,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? p.gold : p.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint ?? p.chip,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon(icon, color: iconColor ?? p.ink, size: 21),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                    Text(sub, style: txt(FS.meta, p.mut)),
                  ],
                ),
              ),
              selected
                  ? AppIcon('check', color: p.goldt, size: 18, weight: 2.4)
                  : AppIcon('chev', color: p.mut, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// قائمة اختيار بسيطة في ورقة سفلية.
Future<String?> pickFromList(
  BuildContext context, {
  required String title,
  required List<String> options,
  String? selected,
  List<String>? groups,
  String? addLabel,
  Widget? Function(BuildContext sheet, String option)? trailing,
}) {
  final p = AppPalette.of(context);
  final Widget Function(BuildContext) body = (c) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(c).height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gap(10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFC9C9C4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
            child: Text(title, style: head(FS.h2, p.ink)),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                for (final o in options)
                  if (o.startsWith('§'))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 2),
                      child: Text(
                        o.substring(1),
                        style: txt(FS.cap, p.mut, w: FontWeight.w700),
                      ),
                    )
                  else
                    InkWell(
                      mouseCursor: WidgetStateMouseCursor.clickable,
                      onTap: () => popSelf(c, o),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        color: o == selected ? p.golds : null,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                o,
                                style: txt(
                                  13.5,
                                  p.ink,
                                  w: o == selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            if (o == selected)
                              AppIcon(
                                'check',
                                color: p.goldt,
                                size: 16,
                                weight: 2.4,
                              ),
                            ?trailing?.call(c, o),
                          ],
                        ),
                      ),
                    ),
                if (addLabel != null) ...[
                  Divider(color: p.line, height: 9),
                  InkWell(
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    onTap: () => popSelf(c, '__add__'),
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            AppIcon(
                              'plus',
                              color: p.goldt,
                              size: 18,
                              weight: 2.2,
                            ),
                            const Gap(8),
                            Text(
                              addLabel,
                              style: txt(FS.data, p.goldt, w: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  if (isDesktop) return desktopDialog<String>(context, bg: p.surf, builder: body);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: body,
  );
}

Future<String?> askText(
  BuildContext context, {
  required String title,
  String label = 'الاسم',
  String initial = '',
  String? note,
}) async {
  final ctl = TextEditingController(text: initial);
  String? err;
  final r = await showAppSheet<String>(
    context,
    title: title,
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppField(label: label, controller: ctl, required: true, error: err),
            const Gap(10),
            if (note != null && note.isNotEmpty) ...[
              NoteBox(icon: 'info', text: note),
              const Gap(10),
            ],
            Row(
              children: [
                Expanded(
                  child: PBtn(
                    'حفظ',
                    icon: 'check',
                    onTap: () {
                      if (ctl.text.trim().isEmpty)
                        return set(
                          () => err = 'اكتب $label أولاً، ثم اضغط حفظ',
                        );
                      popSelf(c, ctl.text.trim());
                    },
                  ),
                ),
                const Gap(8),
                Expanded(child: OBtn('إلغاء', onTap: () => popSelf(c))),
              ],
            ),
          ],
        ),
      ),
    ],
  );
  return (r == null || r.isEmpty) ? null : r;
}

Future<DateTime?> pickDate(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
  String? help,
}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: first ?? DateTime(now.year - 15),
    lastDate: last ?? DateTime(now.year + 10),
    helpText: help,
    locale: const Locale('ar', 'EG'),
  );
}

/// حالة فارغة.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text, this.icon = 'info'});
  final String text;
  final String icon;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          AppIcon(icon, color: p.mut, size: 30),
          const Gap(8),
          Text(text, textAlign: TextAlign.center, style: txt(FS.body, p.mut)),
        ],
      ),
    );
  }
}

/// 1.59 الكمبيوتر: كلمة البحث الحالية في الشاشة؛ يقرؤها [HiText] ليبرزها داخل النتائج.
class SearchScope extends InheritedWidget {
  const SearchScope({super.key, required this.query, this.section, required super.child});
  final String query;

  /// القسم الذي يُحفظ البحث له عند فتح نتيجة منه.
  final String? section;

  /// فُتحت نتيجة والبحث مكتوب: يُحفظ في «آخر ما بحثت عنه».
  static void opened(BuildContext context) {
    if (!isDesktop) return;
    final scope = context.getInheritedWidgetOfExactType<SearchScope>();
    if (scope?.section case final section?) context.read<AppState>().addSearch(section, scope!.query);
  }

  static String of(BuildContext context) =>
      isDesktop ? (context.dependOnInheritedWidgetOfExactType<SearchScope>()?.query.trim() ?? '') : '';
  @override
  bool updateShouldNotify(SearchScope old) => old.query != query;
}

/// نص عادي، وعلى الكمبيوتر تظهر كلمة البحث فيه بأصفر خفيف.
class HiText extends StatelessWidget {
  const HiText(this.text, {super.key, required this.style, this.maxLines, this.overflow, this.textDirection});
  final String text;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextDirection? textDirection;
  @override
  Widget build(BuildContext context) {
    final q = SearchScope.of(context);
    if (q.isEmpty) return Text(text, style: style, maxLines: maxLines, overflow: overflow, textDirection: textDirection);
    return HText(text, q, style: style, maxLines: maxLines ?? 50, textDirection: textDirection);
  }
}

/// نص يبرز الجزء المطابق للبحث بخلفية صفراء.
class HText extends StatelessWidget {
  const HText(
    this.text,
    this.query, {
    super.key,
    required this.style,
    this.maxLines = 1,
    this.textDirection,
  });
  final String text;
  final String query;
  final TextStyle style;
  final int maxLines;
  final TextDirection? textDirection;
  @override
  Widget build(BuildContext context) {
    final r = highlightRanges(text, query);
    if (r.isEmpty)
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textDirection: textDirection,
      );
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (a, b) in r) {
      if (a > at) spans.add(TextSpan(text: text.substring(at, a)));
      spans.add(
        TextSpan(
          text: text.substring(a, b),
          // 1.59 الكمبيوتر: أصفر أهدأ، ويتبع المظهر الليلي.
          style: isDesktop
              ? TextStyle(backgroundColor: AppPalette.of(context).dark ? const Color(0x59E3C15A) : const Color(0xFFFFF0A6))
              : const TextStyle(
                  backgroundColor: Color(0xFFFFE259),
                  color: Color(0xFF1E2023),
                  fontWeight: FontWeight.w700,
                ),
        ),
      );
      at = b;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textDirection: textDirection,
    );
  }
}

/// خانة بحث داخل جسم الشاشة (لأقسام لا يتسع هيدرها)، تبحث في القسم نفسه فقط.
class BodySearch extends StatelessWidget {
  const BodySearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.section,
  });
  final String? section;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => section == null || !isDesktop
      ? _field(context)
      : SearchHistoryBox(
          section: section!,
          controller: controller,
          onChanged: onChanged,
          builder: (focus, submit, tap, open) => _field(context, focus: focus, submit: submit, tap: tap, open: open),
        );

  Widget _field(BuildContext context, {FocusNode? focus, VoidCallback? submit, VoidCallback? tap, bool open = false}) {
    final p = AppPalette.of(context);
    final active = controller.text.isNotEmpty;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.surf,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active || open ? p.gold : p.line,
          width: active || open ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          AppIcon('search', color: active ? p.gold : p.mut, size: 18),
          const Gap(8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focus,
              onTap: tap,
              onSubmitted: submit == null ? null : (_) => submit(),
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: txt(FS.body, p.ink),
              cursorColor: p.gold,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: txt(FS.body, p.mut),
              ),
            ),
          ),
          if (active)
            Tap(
              onTap: () {
                controller.clear();
                onChanged('');
              },
              child: AppIcon('x', color: p.mut, size: 16),
            ),
        ],
      ),
    );
  }
}

/// حالة رفع المرفق في منتصف الصفحة: دائرة خضراء تدور «جاري رفع المرفق»، ثم علامة ✓ «تم تحميل المرفق».
class UploadStatus extends StatelessWidget {
  const UploadStatus({
    super.key,
    required this.done,
    this.count = 1,
    this.names = const [],
  });
  final bool done;
  final int count;
  final List<String> names; // أسماء ما تم رفعه، تظهر بعد النجاح
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final many = count > 1;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        color: p.wab,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.grn.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          done
              ? Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: p.grn,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: AppIcon(
                      'check',
                      color: Colors.white,
                      size: 26,
                      weight: 2.8,
                    ),
                  ),
                )
              : SizedBox(
                  width: 46,
                  height: 46,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    color: p.grn,
                  ),
                ),
          const Gap(10),
          Text(
            done
                ? (many ? 'تم تحميل المرفقات' : 'تم تحميل المرفق')
                : (many ? 'جاري رفع المرفقات…' : 'جاري رفع المرفق…'),
            style: txt(FS.body, p.grn, w: FontWeight.w700),
          ),
          if (done && names.isNotEmpty) ...[
            const Gap(6),
            for (final n in names.take(4))
              Text(
                '• $n',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: txt(FS.cap, p.ink),
              ),
            if (names.length > 4)
              Text('و${names.length - 4} أخرى', style: txt(FS.cap, p.mut)),
          ],
        ],
      ),
    );
  }
}

/// بند في قائمة «خيارات».
class MenuAction {
  const MenuAction(
    this.icon,
    this.title,
    this.sub,
    this.onTap, {
    this.danger = false,
  });
  final String icon;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final bool danger;
}

/// زر «خيارات» (⋮) أعلى يسار الصفحة: يجمع الإسناد والمهلة والتصدير والأرشيف والحذف في قائمة واحدة.
class OptionsBtn extends StatelessWidget {
  const OptionsBtn({
    super.key,
    required this.title,
    this.sub,
    required this.actions,
  });
  final String title;
  final String? sub;
  final List<MenuAction> Function() actions;
  @override
  Widget build(BuildContext context) => HBtn(
    icon: 'more',
    label: 'خيارات',
    onTap: () =>
        showMenuActions(context, title: title, sub: sub, actions: actions()),
  );
}

/// قائمة خيارات مكتوبة بأسمائها، تُفتح من زر «خيارات».
Future<void> showMenuActions(
  BuildContext context, {
  required String title,
  String? sub,
  required List<MenuAction> actions,
}) async {
  if (actions.isEmpty) return;
  final picked = await showAppSheet<MenuAction>(
    context,
    title: title,
    sub: sub,
    children: (c) {
      final p = AppPalette.of(c);
      return [
        for (final a in actions)
          OptRow(
            icon: a.icon,
            title: a.title,
            sub: a.sub,
            tint: a.danger ? p.redSoft : p.ch,
            iconColor: a.danger ? p.red : p.gold,
            onTap: () => popSelf(c, a),
          ),
        OBtn('إغلاق', onTap: () => popSelf(c)),
      ];
    },
  );
  picked?.onTap();
}

/// زر «خيارات» صغير داخل الكارت (على الخلفية الفاتحة)، يوفّر مساحة صف الأزرار.
class CardOptionsBtn extends StatelessWidget {
  const CardOptionsBtn({
    super.key,
    required this.title,
    this.sub,
    required this.actions,
    this.fill = false,
    this.dots = true,
  });
  final String title;
  final String? sub;
  final List<MenuAction> Function() actions;

  /// لم يعد يغيّر الشكل منذ 1.36 (يبقى للتوافق).
  final bool fill;

  /// 1.36 (قاعدته): زر الخيارات الجانبي في كل مكان ثلاث نقاط فقط بلا إطار ولا كلمة، كالمكتبة.
  final bool dots;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: 'خيارات $title',
      child: Tooltip(
        message: 'خيارات',
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(20),
          onTap: () => showMenuActions(context, title: title, sub: sub, actions: actions()),
          child: SizedBox(
            width: 36,
            height: 44,
            child: Center(child: AppIcon('more', color: p.ink, size: 22)),
          ),
        ),
      ),
    );
  }
}

/// اختيارات سريعة تظهر عند خانة نص لتسهيل الكتابة: الضغط يكتب العبارة في الخانة (أو يضيفها لنهايتها).
class QuickChips extends StatelessWidget {
  const QuickChips({
    super.key,
    required this.controller,
    required this.options,
    this.append = false,
    this.onChanged,
  });
  final TextEditingController controller;
  final List<String> options;
  final bool append;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Material(
                color: p.chip,
                shape: const StadiumBorder(),
                child: InkWell(
                  mouseCursor: WidgetStateMouseCursor.clickable,
                  customBorder: const StadiumBorder(),
                  onTap: () {
                    final cur = controller.text.trim();
                    controller.text = append && cur.isNotEmpty
                        ? (cur.contains(o) ? cur : '$cur، $o')
                        : o;
                    controller.selection = TextSelection.collapsed(
                      offset: controller.text.length,
                    );
                    onChanged?.call();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Text(o, style: txt(FS.meta, p.ink)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// أقسام تُقلَّب بالسحب يميناً ويساراً (1.17): الصفحة كلها تتبع الإصبع، والشرائح فوق تتبعها،
/// والضغط على شريحة يقلب إليها. نفس سلوك النماذج والمواعيد.
class SwipeSections extends StatefulWidget {
  const SwipeSections({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    required this.builder,
  });
  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onChanged;
  final Widget Function(BuildContext context, String tab) builder;
  @override
  State<SwipeSections> createState() => _SwipeSectionsState();
}

class _SwipeSectionsState extends State<SwipeSections> {
  late final PageController _c = PageController(
    initialPage: math.max(0, widget.tabs.indexOf(widget.selected)),
  );
  bool _animating = false;

  @override
  void didUpdateWidget(SwipeSections old) {
    super.didUpdateWidget(old);
    final i = widget.tabs.indexOf(widget.selected);
    if (i < 0 || !_c.hasClients) return;
    if ((_c.page?.round() ?? i) == i) return;
    _animating = true;
    _c
        .animateToPage(
          i,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() => _animating = false);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: _c,
    itemCount: widget.tabs.length,
    onPageChanged: (i) {
      if (_animating) return;
      HapticFeedback.selectionClick();
      widget.onChanged(widget.tabs[i]);
    },
    itemBuilder: (context, i) => KeyedSubtree(
      key: PageStorageKey('sec-${widget.tabs[i]}'),
      child: widget.builder(context, widget.tabs[i]),
    ),
  );
}

/// شاشة كاملة لقسم لا يملك العضو صلاحية عرضه (1.19).
class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key, required this.title, this.showBack = true});
  final String title;
  final bool showBack;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(title: title, showBack: showBack),
          const Expanded(
            child: Center(
              child: EmptyState(
                text: 'ليس لديك صلاحية عرض هذا القسم.\nاطلبها من المالك أو مدير المكتب.',
                icon: 'lock',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
