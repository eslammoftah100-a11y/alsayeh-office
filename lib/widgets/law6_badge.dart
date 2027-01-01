/// شارة «قانون 6 لسنة 2025» الملازمة للملف أينما ظهر (لا تُطبع على النماذج الرسمية).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../core/platform.dart';
import '../data/models.dart';
import '../data/requests.dart';
import '../logic/law6.dart';
import '../state/app_state.dart';
import 'ui.dart';

/// لا تظهر لملف ق91 ولا للطلب المرفوض ولا بعد قبول العدول. خضراء بعد «مقبول»، وباهتة «ق6 · مقدَّم» قبله.
class Law6Badge extends StatelessWidget {
  const Law6Badge(this.fileId, {super.key, this.padding = EdgeInsets.zero, this.left = false, this.small = false, this.onTap});

  /// داخل الملف: الضغط يفتح ملاحظات القانون.
  final VoidCallback? onTap;

  final String? fileId;

  final EdgeInsetsGeometry padding;

  /// 1.62: خط أصغر قليلاً في الكروت ذات السطور القصيرة على الموبايل.
  final bool small;

  /// على اليسار داخل عمود (نهاية السطر).
  final bool left;

  static const accepted = 'قانون 6 لسنة 2025';
  static const pending = 'ق6 · مقدَّم';

  /// هل للملف شارة؟ (نفس شرط الظهور)
  static bool shows(AppState s, String? fileId) {
    final f = s.file(fileId);
    return f != null && f.isTax && law6Subject(f, s.requests);
  }

  static TextStyle _style(bool small, Color c) => txt(small ? 9.5 : FS.cap, c, w: FontWeight.w700, height: 1.25);
  static EdgeInsets _pad(bool small) => small ? const EdgeInsets.symmetric(horizontal: 7, vertical: 2) : const EdgeInsets.symmetric(horizontal: 8, vertical: 3);

  /// مقاس الشارة الكاملة «قانون 6 لسنة 2025» بحجم الخط الحالي: عرض الخانة الثابتة وارتفاع سطرها.
  static Size sizeOf(BuildContext context, {bool small = false}) {
    final t = TextPainter(
      text: TextSpan(text: accepted, style: DefaultTextStyle.of(context).style.merge(_style(small, const Color(0xFF000000)))),
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final pad = _pad(small);
    final size = Size(t.width.ceilToDouble() + pad.horizontal + 2, t.height + pad.vertical + 2);
    t.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final OfficeFile? f = s.file(fileId);
    if (f == null || !shows(s, fileId)) return const SizedBox.shrink();
    final status = law6StatusOf(f, s.requests);
    final ok = status == ReqStatus.accepted;
    final text = ok ? accepted : pending;
    final badge = Padding(
      padding: padding,
      child: MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
        padding: _pad(small),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFE3F3E8) : const Color(0xFFF1F4F2),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: ok ? const Color(0xFF2E7D4F) : const Color(0xFFC3CFC7)),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          softWrap: false,
          semanticsLabel: text,
          style: _style(small, ok ? const Color(0xFF1F6B3A) : const Color(0xFF7C8A81)),
        ),
      ),
      )),
    );
    return left ? Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: badge) : badge;
  }
}

/// 1.62: سطر اسم الممول في كروت القوائم، والشارة معه على السطر نفسه دائماً (لا تنزل لسطر وحدها).
/// الموبايل: أقصى اليسار. الكمبيوتر: خانة ثابتة في منتصف عرض الكارت، فكل الشارات تحت بعضها،
/// وتنزلق معاً يساراً كلما ضاقت القائمة حتى يبقى للاسم مكان كافٍ.
class Law6Line extends StatelessWidget {
  const Law6Line({super.key, required this.fileId, required this.name, this.small = true, this.slot = true, this.start = 72, this.end = 12});
  final String? fileId;

  /// الاسم في سطر واحد، ويُختصر بنقط لو لم يتسع.
  final Widget name;
  final bool small;

  /// الكمبيوتر: خانة المنتصف. false = أقصى اليسار كالموبايل (كارت ضيق بلا قائمة).
  final bool slot;

  /// ما قبل الاسم وما بعده داخل الكارت، لحساب منتصف الكارت نفسه.
  final double start, end;

  /// أقل مساحة للاسم قبل الشارة على الكمبيوتر.
  static const double nameMin = 308;

  /// عرض ما قبل الخانة من أول السطر.
  static double before(double width, double slotW, double start, double end) {
    final last = width - slotW < 0 ? 0.0 : width - slotW;
    final mid = (width + start + end) / 2 - start - slotW / 2;
    return (mid < nameMin ? nameMin : mid).clamp(0.0, last);
  }

  @override
  Widget build(BuildContext context) {
    final has = context.select<AppState, bool>((s) => Law6Badge.shows(s, fileId));
    final tiny = small && !isDesktop;
    final size = Law6Badge.sizeOf(context, small: tiny);
    // ارتفاع السطر واحد بالشارة وبدونها، فتبقى الكروت بارتفاع واحد.
    Widget line(Widget child) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: size.height),
      child: Align(alignment: AlignmentDirectional.centerStart, heightFactor: 1, child: child),
    );
    if (!has) return line(name);
    final badge = Law6Badge(fileId, small: tiny);
    if (!isDesktop || !slot) {
      return line(Row(children: [Expanded(child: name), const Gap(8), badge]));
    }
    return line(LayoutBuilder(
      builder: (context, c) {
        final b = before(c.maxWidth, size.width, start, end);
        return Row(
          children: [
            SizedBox(width: b, child: Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: name)),
            SizedBox(width: size.width.clamp(0, c.maxWidth - b), child: Center(child: badge)),
          ],
        );
      },
    ));
  }
}
