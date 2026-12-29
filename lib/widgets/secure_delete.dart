import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../core/platform.dart';
import '../data/demo_data.dart' show hashPassword;
import '../state/app_state.dart';
import 'ui.dart';
import 'nav.dart';

/// 1.36: نصوص «من يتأثر» المتكررة في تنبيهات الحذف والتعديلات الكبيرة.
const kWhoAll = 'كل أعضاء المكتب على كل الهواتف، مع المزامنة التالية';
const kWhoDevice = 'هذا الهاتف فقط';
const kUndoNever = 'لا، الحذف نهائي ولا يدخل سلة المهملات';

/// حذف حساس (عميل، ملف، مرفق، مادة مكتبة): تحذير وتأكيد، ثم البصمة، أو كلمة المرور إن لم تكن مفعّلة.
Future<bool> confirmSecureDelete(
  BuildContext context, {
  required String title,
  required String body,
  String yes = 'متابعة الحذف',
  String note = 'يُنقل إلى سلة المهملات، ويمكن استرجاعه خلال 30 يوماً',
  String who = kWhoAll,
  String? undo,
}) async {
  if (!await confirm(
    context,
    title,
    body,
    yes: yes,
    danger: true,
    who: who,
    undo: undo ?? 'نعم: $note',
  ))
    return false;
  if (!context.mounted) return false;
  return verifyIdentity(context, reason: title, note: note, destructive: true);
}

/// يتحقق من شخصية العضو الحالي: البصمة إن كانت مفعّلة، وإلا كلمة المرور.
/// لو أُلغيت البصمة أو تعذّرت يُطلب إدخال كلمة المرور.
Future<bool> verifyIdentity(
  BuildContext context, {
  required String reason,
  String note = '',
  bool destructive = false,
}) async {
  final s = context.read<AppState>();
  if (s.me == null) return false;
  if (s.biometricEnabled) {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'تأكيد بالبصمة: $reason',
        biometricOnly: true,
      );
      if (ok) return true;
    } catch (_) {}
    if (!context.mounted) return false;
  }
  return _askPassword(context, note, !isDesktop || destructive);
}

Future<bool> _askPassword(BuildContext context, String note, bool destructive) async {
  final s = context.read<AppState>();
  final pw = TextEditingController();
  String? err;
  final r = await showAppSheet<bool>(
    context,
    title: 'أدخل كلمة المرور',
    sub: 'للتأكيد، اكتب كلمة مرور حسابك',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          void go() {
            if (pw.text.isEmpty) {
              set(() => err = 'اكتب كلمة المرور');
              return;
            }
            if (hashPassword(pw.text) != s.me!.passwordHash) {
              set(() => err = destructive ? 'كلمة المرور غير صحيحة، ولم يُحذف شيء' : 'كلمة المرور غير صحيحة');
              return;
            }
            popSelf(c, true);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(
                label: 'كلمة المرور',
                controller: pw,
                icon: 'lock',
                obscure: true,
                mic: false,
                ltr: true,
                required: true,
                error: err,
              ),
              if (note.isNotEmpty) ...[
                const Gap(4),
                Text(note, style: txt(FS.cap, p.red, w: FontWeight.w600)),
              ],
              const Gap(10),
              Row(
                children: [
                  Expanded(
                    child: PBtn(destructive ? 'تأكيد الحذف' : 'تأكيد', icon: destructive ? 'trash' : 'check', onTap: go),
                  ),
                  const Gap(8),
                  Expanded(
                    child: OBtn('إلغاء', onTap: () => popSelf(c, false)),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
  return r ?? false;
}
