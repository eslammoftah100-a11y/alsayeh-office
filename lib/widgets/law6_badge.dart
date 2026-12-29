/// شارة «قانون 6 لسنة 2025» الملازمة للملف أينما ظهر (لا تُطبع على النماذج الرسمية).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../data/models.dart';
import '../data/requests.dart';
import '../logic/law6.dart';
import '../state/app_state.dart';
import 'ui.dart';

/// لا تظهر لملف ق91 ولا للطلب المرفوض. خضراء بعد «مقبول»، وباهتة «ق6 · مقدَّم» قبله.
class Law6Badge extends StatelessWidget {
  const Law6Badge(this.fileId, {super.key, this.twoLines = false, this.padding = EdgeInsets.zero, this.left = false, this.onTap});

  /// داخل الملف: الضغط يفتح ملاحظات القانون.
  final VoidCallback? onTap;

  final String? fileId;

  /// في القوائم: سطران حتى لا تأكل الشارة مساحة اسم الملف.
  final bool twoLines;
  final EdgeInsetsGeometry padding;

  /// على اليسار داخل عمود (نهاية السطر).
  final bool left;

  static const accepted = 'قانون 6 لسنة 2025';
  static const pending = 'ق6 · مقدَّم';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final OfficeFile? f = s.file(fileId);
    if (f == null || !f.isTax || !f.law6) return const SizedBox.shrink();
    final status = law6StatusOf(f, s.requests);
    if (status == ReqStatus.rejected) return const SizedBox.shrink();
    final ok = status == ReqStatus.accepted;
    final text = ok ? accepted : pending;
    final badge = Padding(
      padding: padding,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFE3F3E8) : const Color(0xFFF1F4F2),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: ok ? const Color(0xFF2E7D4F) : const Color(0xFFC3CFC7)),
        ),
        child: Text(
          twoLines ? (ok ? 'قانون 6\nلسنة 2025' : 'ق6\nمقدَّم') : text,
          textAlign: TextAlign.center,
          softWrap: twoLines,
          semanticsLabel: text,
          style: txt(FS.cap, ok ? const Color(0xFF1F6B3A) : const Color(0xFF7C8A81), w: FontWeight.w700, height: 1.25),
        ),
      ),
      ),
    );
    return left ? Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: badge) : badge;
  }
}
