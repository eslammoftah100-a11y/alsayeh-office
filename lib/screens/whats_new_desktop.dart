/// 1.63 الكمبيوتر: «ما الجديد» بشكل شاشة الدخول: خلفيتها ورسوماتها، وشعار المكتب أعلى اليسار، وبطاقة فيها
/// كل التعديلات بلا تمرير. الأماكن كلها تُحسب من مقاس النافذة في كل إطار، فتتبعها عند التصغير والتكبير.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/releases.dart';
import '../widgets/gate.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';

/// أقل مقاس للبطاقة في النافذة العادية، وعرضها بعمودين.
const double kNewsCard = 520, kNewsCardWide = 1032, kNewsCardMin = 390;
const double _padX = 28, _padTop = 24, _padBottom = 22, _colGap = 36, _mark = 26, _itemGap = 7, _btn = 44;

class WhatsNewDesktop extends StatelessWidget {
  const WhatsNewDesktop({super.key, required this.release, required this.onDone});
  final ReleaseNote release;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => GateFrame(
    art: false,
    child: LayoutBuilder(
      builder: (context, box) {
        final g = GateColors.of(context);
        final n = NewsLayout.of(context, box.biggest, release);
        final scaler = TextScaler.linear(n.scale);
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: Stack(
            children: [
              Positioned.fill(child: GateBackdrop(avoid: [n.logo, n.title, n.card])),
              Positioned.fromRect(
                rect: n.title,
                child: Column(
                  children: [
                    Text(NewsLayout.heading, key: const Key('news-title'), maxLines: 1, style: NewsLayout.titleStyle(g.title)),
                    const Gap(3),
                    Text('الإصدار ${release.version}', maxLines: 1, style: txt(FS.body, g.sub)),
                  ],
                ),
              ),
              Positioned.fromRect(
                rect: n.card,
                child: Container(
                  key: const Key('gate-card'),
                  padding: const EdgeInsets.fromLTRB(_padX, _padTop, _padX, _padBottom),
                  decoration: gateCardBox(g.navy),
                  child: Column(
                    children: [
                      Expanded(child: Center(child: _items(n))),
                      const Gap(_padBottom),
                      SizedBox(width: 200, child: GoldBtn('متابعة', height: _btn, onTap: onDone)),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: n.logo.left,
                top: n.logo.top,
                // في النافذة الصغيرة يقف الشعار فوق البطاقة: ظله لا ينزل عليها.
                child: ClipPath(
                  clipper: _ShadowClip(n.card.shift(-n.logo.topLeft)),
                  child: LogoPanel(key: const Key('news-logo'), width: n.logoWidth),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _items(NewsLayout n) {
    Widget col(List<String> items) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in items.indexed) ...[
          if (i > 0) const Gap(_itemGap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: math.max(0, (n.line - 16) / 2)),
                child: AppIcon('check', color: gatePalette.gold, size: 16, weight: 2.2),
              ),
              const Gap(_mark - 16),
              Expanded(child: Text(t, style: NewsLayout.itemStyle)),
            ],
          ),
        ],
      ],
    );
    if (n.split == 0) return col(release.shown);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: Align(alignment: Alignment.topCenter, child: col(release.shown.sublist(0, n.split)))),
          const SizedBox(width: _colGap, child: Center(child: SizedBox(width: 1, height: double.infinity, child: ColoredBox(color: Color(0xFFE7E6E1))))),
          Expanded(child: Align(alignment: Alignment.topCenter, child: col(release.shown.sublist(n.split)))),
        ],
      ),
    );
  }
}

class _ShadowClip extends CustomClipper<Path> {
  const _ShadowClip(this.card);
  final Rect card;
  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect((Offset.zero & size).inflate(60).expandToInclude(card))
    ..addRRect(RRect.fromRectAndRadius(card, const Radius.circular(22)));
  @override
  bool shouldReclip(_ShadowClip old) => old.card != card;
}

/// حساب الأماكن: البطاقة تطول أولاً، ثم تعرض وتصير عمودين، ثم يصغر الكلام قليلاً إن لم يكفِ.
class NewsLayout {
  const NewsLayout({required this.card, required this.title, required this.logo, required this.logoWidth, required this.scale, required this.split, required this.line});
  final Rect card, title, logo;
  final double logoWidth;

  /// تكبير الخط الفعلي.
  final double scale;

  /// عدد بنود العمود الأول؛ صفر = عمود واحد.
  final int split;

  /// ارتفاع السطر الواحد.
  final double line;

  static const heading = 'ما الجديد في التطبيق';
  static TextStyle titleStyle(Color c) => head(21.5, c, w: FontWeight.w700);
  static final TextStyle itemStyle = txt(FS.body, const Color(0xFF1D2024), height: 1.65);

  static NewsLayout of(BuildContext context, Size size, ReleaseNote r) {
    final base = DefaultTextStyle.of(context).style;
    final locale = Localizations.maybeLocaleOf(context);
    final own = MediaQuery.textScalerOf(context).scale(1);
    Size measure(String t, TextStyle s, double k, [double width = double.infinity]) {
      final p = TextPainter(text: TextSpan(text: t, style: base.merge(s)), textDirection: TextDirection.rtl, textScaler: TextScaler.linear(k), locale: locale)
        ..layout(maxWidth: width);
      final out = p.size;
      p.dispose();
      return out;
    }

    final items = r.shown;
    final margin = size.height < 760 ? 16.0 : 20.0;
    const chrome = _padTop + _padBottom + _btn + _padBottom + 2; // والإطار نفسه
    late double headH, headW, line;
    // أعلى مكان للبطاقة يترك للشعار ما يكفيه فوقها.
    NewsLayout place(double width, double body, double k, int split) {
      final room = size.height - 2 * margin - headH;
      final h = math.min(room, math.max(kNewsCardMin, body + chrome)).ceilToDouble();
      final top = ((size.height - headH - h) / 2).floorToDouble();
      final title = Rect.fromLTWH((size.width - headW) / 2, top, headW, headH - 18);
      final card = Rect.fromLTWH((size.width - width) / 2, top + headH, width, h);
      // أكبر شعار لا يلامس العنوان ولا البطاقة.
      for (var w = 110.0; ; w -= 2) {
        final m = w > 80 ? const Offset(26, 22) : const Offset(16, 12);
        final logo = m & Size(w * 1.22, w * (719 / 800 + 0.22));
        final free = !logo.overlaps(card.inflate(10)) && !logo.overlaps(title.inflate(14));
        if (free || w <= 40) return NewsLayout(card: card, title: title, logo: logo, logoWidth: w, scale: k, split: split, line: line);
      }
    }

    for (var shrink = 1.0; ; shrink -= 0.03) {
      final k = own * shrink;
      final a = measure(heading, titleStyle(Colors.black), k), b = measure('الإصدار ${r.version}', txt(FS.body, Colors.black), k);
      headH = (a.height + 3 + b.height).ceilToDouble() + 18;
      headW = math.max(a.width, b.width).ceilToDouble() + 4;
      line = measure('م', itemStyle, k).height;
      final room = size.height - 2 * margin - headH - chrome;
      double tall(Iterable<double> h) => h.fold(0.0, (s, x) => s + x + _itemGap) - _itemGap;
      List<double> heights(double w) => [for (final t in items) measure(t, itemStyle, k, w - _mark).height];

      final one = math.min(kNewsCard, size.width - 48);
      final h1 = tall(heights(one - 2 * _padX - 2));
      if (h1 <= room || items.length < 2) return place(one, math.min(h1, math.max(0, room)), k, 0);
      for (final full in {math.min(kNewsCardWide, size.width - 48), math.min(1280.0, size.width - 48)}) {
        final h = heights((full - 2 * _padX - 2 - _colGap) / 2);
        double body(int s) => math.max(tall(h.take(s)), tall(h.skip(s)));
        final half = (items.length + 1) ~/ 2;
        if (body(half) <= room) return place(full, body(half), k, half);
        final best = [for (var i = 1; i < items.length; i++) i].reduce((x, y) => body(y) < body(x) ? y : x);
        if (body(best) <= room || shrink < 0.5) return place(full, body(best), k, best);
      }
    }
  }
}
