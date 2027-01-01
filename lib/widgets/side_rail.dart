import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../services/update_service.dart';
import 'logo.dart';
import 'ui.dart';

const kRailItems = [('home', 'الرئيسية'), ('users', 'العملاء'), ('folder', 'الملفات'), ('cal', 'النماذج'), ('grid', 'الخيارات')];

/// تبويب «الطلبات» (قوالب الطلبات) على الكمبيوتر، ويظهر في الشريط قبل «الخيارات».
const kTemplatesTab = 5;

/// ترتيب التبويبات في الشريط من أعلى لأسفل.
List<int> railTabs(bool templates) => [0, 1, 2, 3, if (templates) kTemplatesTab, 4];

(String, String) _railItem(int tab) => tab == kTemplatesTab ? ('reqform', 'الطلبات') : kRailItems[tab];

/// موضع زر في الشريط، ويعرف به تنقل Tab أي تبويب يفتح.
class RailSlot extends StatelessWidget {
  const RailSlot({super.key, required this.tab, required this.child});
  final int tab;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// لون رقم الإصدار: بيج هادئ على الشريط الداكن.
const kRailBeigeDim = Color(0xFFBFB08F);

/// الكمبيوتر: شريط التنقل رأسياً يمين الشاشة. القسم المختار لسان بلون صفحته ملتصق بها،
/// وعند الانتقال ينزلق اللسان إلى الأيقونة الجديدة.
class SideRail extends StatelessWidget {
  const SideRail({super.key, required this.tabs, required this.selected, required this.onTap, required this.geo, this.flush = false});
  final List<int> tabs;
  final int selected;
  final ValueChanged<int> onTap;

  /// الرئيسية نفسها ظاهرة: أعلى اللسان وأعلى الصفحة خط واحد بلا انحناءة فوقه.
  final bool flush;

  /// مواضع الأيقونات ثابتة في كل الشاشات، وأولها بمستوى أعلى صفحة الرئيسية.
  final RailGeometry geo;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final now = tabs.indexOf(selected);
    // بلا لون: يُرسم على أرضية الإطار الواحدة.
    return SizedBox(
      width: snapPx(100, MediaQuery.devicePixelRatioOf(context)),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: now.toDouble()),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (context, at, _) => CustomPaint(
          painter: _Tab(geo.top + at * (geo.item + geo.gap), geo.item, p.bg, flush && at < 0.02),
          child: Stack(
            children: [
              // شعار المكتب ثابت أعلى الشريط في كل الشاشات.
              const Positioned(top: 14, left: 0, right: 0, child: Center(child: LogoTile(size: 78, shadow: false))),
              const Positioned(bottom: 8, left: 0, right: 0, child: _Version()),
              for (var i = 0; i < tabs.length; i++)
                Positioned(
                  top: geo.topOf(i),
                  left: 9,
                  right: 9,
                  height: geo.item,
                  child: RailSlot(
                    tab: tabs[i],
                    child: Semantics(
                    selected: i == now,
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('rail-${tabs[i]}'),
                        mouseCursor: WidgetStateMouseCursor.clickable,
                        borderRadius: BorderRadius.circular(18),
                        // اللسان نفسه هو علامة الضغط؛ لا مربع رمادي فوقه.
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        hoverColor: i == now ? Colors.transparent : p.onch.withValues(alpha: 0.08),
                        focusColor: p.onch.withValues(alpha: 0.10),
                        onTap: () => onTap(tabs[i]),
                        // اللون يتبع اللسان أثناء انزلاقه.
                        child: Builder(builder: (context) {
                          final k = (1 - (at - i).abs()).clamp(0.0, 1.0);
                          final icon = Color.lerp(p.onch, p.goldt, k)!;
                          final text = Color.lerp(p.onch, p.ink, k)!;
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(_railItem(tabs[i]).$1, color: icon, size: 25, weight: i == now ? 2.1 : 1.8),
                                const Gap(6),
                                Text(_railItem(tabs[i]).$2, maxLines: 1, style: txt(FS.cap, text, w: i == now ? FontWeight.w700 : FontWeight.w400)),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ارتفاع الشريط العلوي للرئيسية بعد رسمه (يتغير بحجم الخط).
final homeHeaderHeight = ValueNotifier<double>(196);

/// أماكن أيقونات الشريط حسب ارتفاع النافذة.
class RailGeometry {
  const RailGeometry(this.top, this.item, this.gap);

  factory RailGeometry.fit(double height, double header, [int count = 6]) {
    final top = header < 108 ? 108.0 : header;
    const gap = 8.0;
    // يبقى أسفل الأيقونات مكان لرقم الإصدار.
    final item = ((height - top - 32 - gap * (count - 1)) / count).clamp(44.0, 76.0);
    return RailGeometry(top, item, gap);
  }

  final double top, item, gap;
  double topOf(int i) => top + i * (item + gap);
}

/// يبلّغ ارتفاع ما بداخله بعد كل رسم.
class ReportHeight extends SingleChildRenderObjectWidget {
  const ReportHeight({super.key, required this.to, required super.child});
  final ValueNotifier<double> to;
  @override
  RenderObject createRenderObject(BuildContext context) => _ReportHeight(to);
}

class _ReportHeight extends RenderProxyBox {
  _ReportHeight(this.to);
  final ValueNotifier<double> to;
  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != to.value) WidgetsBinding.instance.addPostFrameCallback((_) => to.value = h);
  }
}

/// لسان الأيقونة: ملتصق بالصفحة (حافة اليسار) بانحناءتين ناعمتين، ومستدير من الخارج.
class _Tab extends CustomPainter {
  _Tab(this.top, this.item, this.color, this.flush);
  final double top, item;
  final Color color;
  final bool flush;
  @override
  void paint(Canvas canvas, Size size) {
    const r = 24.0, out = 24.0;
    final bottom = top + item, right = size.width - 8;
    final path = Path()
      ..moveTo(-1, flush ? top : top - r)
      ..lineTo(0, flush ? top : top - r)
      ..arcToPoint(Offset(flush ? 0 : r, top), radius: const Radius.circular(r), clockwise: false)
      ..lineTo(right - out, top)
      ..quadraticBezierTo(right, top, right, top + out)
      ..lineTo(right, bottom - out)
      ..quadraticBezierTo(right, bottom, right - out, bottom)
      ..lineTo(r, bottom)
      ..arcToPoint(Offset(0, bottom + r), radius: const Radius.circular(r), clockwise: false)
      ..lineTo(-1, bottom + r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Tab old) => old.top != top || old.item != item || old.color != color || old.flush != flush;
}

/// رقم الإصدار في آخر الشريط، مقروءاً من البرنامج نفسه.
class _Version extends StatefulWidget {
  const _Version();
  @override
  State<_Version> createState() => _VersionState();
}

class _VersionState extends State<_Version> {
  String? _v;

  @override
  void initState() {
    super.initState();
    UpdateService.current().then((c) {
      if (mounted) setState(() => _v = c.version.replaceFirst(RegExp(r'\.0$'), ''));
    });
  }

  @override
  Widget build(BuildContext context) => _v == null
      ? const SizedBox.shrink()
      : Text('الإصدار $_v', textAlign: TextAlign.center, maxLines: 1, textScaler: TextScaler.noScaling, style: txt(11, kRailBeigeDim));
}
