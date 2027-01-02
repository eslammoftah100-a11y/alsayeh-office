import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/build_flags.dart';
import '../core/palette.dart';
import '../services/window.dart';
import 'ui.dart';

/// اسم المكتب في شريط عنوان النافذة واسمها في شريط مهام ويندوز.
const kWindowTitle = 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية';
/// اسم نافذة التجريبية في شريط مهام ويندوز، فلا تُخلط بالأساسية.
const kOsTitle = kTrialBuild ? 'السايح تجريبية' : kWindowTitle;
const double kTitleBarHeight = 36;

/// الكمبيوتر: شريط عنوان يرسمه البرنامج بلون رأس المظهر، بنفس الشكل على ويندوز 10 و11.
/// خارج تنقل لوحة المفاتيح: لا يأخذ التركيز.
class TitleFrame extends StatefulWidget {
  const TitleFrame({super.key, required this.palette, required this.child});
  final AppPalette palette;
  final Widget child;
  @override
  State<TitleFrame> createState() => _TitleFrameState();
}

class _TitleFrameState extends State<TitleFrame> with WindowListener {
  bool _max = true;

  @override
  void initState() {
    super.initState();
    if (!customTitleBar.value) return;
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted) setState(() => _max = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    if (customTitleBar.value) windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _max = true);
  @override
  void onWindowUnmaximize() => setState(() => _max = false);
  @override
  void onWindowEnterFullScreen() => windowFullScreen.value = true;
  @override
  void onWindowLeaveFullScreen() => windowFullScreen.value = false;

  @override
  Widget build(BuildContext context) {
    if (!customTitleBar.value) return widget.child;
    final p = widget.palette;
    final mq = MediaQuery.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: windowFullScreen,
      builder: (context, full, _) {
        // ملء الشاشة (F11) بلا شريط؛ ويبقى الشكل نفسه حتى لا تُبنى الشاشات من جديد.
        final h = full ? 0.0 : snapPx(kTitleBarHeight, mq.devicePixelRatio);
        return DragToResizeArea(
          resizeEdgeSize: 4,
          // الجوانب والأسفل يغيّر مقاسها ويندوز نفسه؛ الحافة العليا من البرنامج.
          enableResizeEdges: full || _max ? const [] : const [ResizeEdge.topLeft, ResizeEdge.top, ResizeEdge.topRight],
          child: Column(
            textDirection: TextDirection.ltr,
            children: [
              SizedBox(
                height: h,
                child: full ? null : _Bar(palette: p, maximized: _max),
              ),
              Expanded(
                child: MediaQuery(
                  data: mq.copyWith(size: Size(mq.size.width, mq.size.height - h)),
                  child: widget.child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.palette, required this.maximized});
  final AppPalette palette;
  final bool maximized;

  @override
  Widget build(BuildContext context) {
    final ink = palette.onch;
    return Material(
      key: const Key('title-bar'),
      color: palette.ch,
      child: Row(
        textDirection: TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DragToMoveArea(
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset('assets/images/app_icon.png', width: 18, height: 18, filterQuality: FilterQuality.medium),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      kWindowTitle,
                      textDirection: TextDirection.rtl,
                      textScaler: TextScaler.noScaling,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: txt(13.5, ink),
                    ),
                  ),
                  if (kTrialBuild)
                    Container(
                      key: const Key('trial-tag'),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(4)),
                      child: Text('تجريبية', textScaler: TextScaler.noScaling, style: txt(12.5, const Color(0xFF1F1300), w: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          ),
          _WinButton(key: const Key('win-min'), glyph: _Glyph.minimize, ink: ink, onTap: () => windowManager.minimize()),
          _WinButton(
            key: const Key('win-max'),
            glyph: maximized ? _Glyph.restore : _Glyph.maximize,
            ink: ink,
            onTap: () => maximized ? windowManager.unmaximize() : windowManager.maximize(),
          ),
          // نفس مسار زر X وAlt+F4: التأكيد ثم الحفظ.
          _WinButton(key: const Key('win-close'), glyph: _Glyph.close, ink: ink, danger: true, onTap: () => windowManager.close()),
        ],
      ),
    );
  }
}

enum _Glyph { minimize, maximize, restore, close }

class _WinButton extends StatefulWidget {
  const _WinButton({super.key, required this.glyph, required this.ink, required this.onTap, this.danger = false});
  final _Glyph glyph;
  final Color ink;
  final VoidCallback onTap;
  final bool danger;
  @override
  State<_WinButton> createState() => _WinButtonState();
}

class _WinButtonState extends State<_WinButton> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final red = _over && widget.danger;
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          width: 46,
          color: red
              ? const Color(0xFFE81123)
              : _over
                  ? widget.ink.withValues(alpha: 0.12)
                  : Colors.transparent,
          child: CustomPaint(painter: _GlyphPainter(widget.glyph, red ? Colors.white : widget.ink)),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final x = (size.width / 2).floorToDouble() - 5;
    final y = (size.height / 2).floorToDouble() - 5;
    switch (glyph) {
      case _Glyph.minimize:
        canvas.drawLine(Offset(x, y + 5.5), Offset(x + 10, y + 5.5), pen);
      case _Glyph.maximize:
        canvas.drawRect(Rect.fromLTWH(x + 0.5, y + 0.5, 9, 9), pen);
      case _Glyph.restore:
        canvas.drawRect(Rect.fromLTWH(x + 0.5, y + 2.5, 7, 7), pen);
        canvas.drawPath(
          Path()
            ..moveTo(x + 2.5, y + 2.5)
            ..lineTo(x + 2.5, y + 0.5)
            ..lineTo(x + 9.5, y + 0.5)
            ..lineTo(x + 9.5, y + 7.5)
            ..lineTo(x + 7.5, y + 7.5),
          pen,
        );
      case _Glyph.close:
        canvas.drawLine(Offset(x, y), Offset(x + 10, y + 10), pen);
        canvas.drawLine(Offset(x + 10, y), Offset(x, y + 10), pen);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}
