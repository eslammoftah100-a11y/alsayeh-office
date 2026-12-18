import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/palette.dart';
import '../data/demo_data.dart' show hashPassword;
import '../state/app_state.dart';
import 'ui.dart';

/// حذف حساس (عميل أو ملف): تحذير وتأكيد، ثم البصمة، أو كلمة المرور إن لم تكن البصمة مفعّلة.
Future<bool> confirmSecureDelete(BuildContext context, {required String title, required String body, String yes = 'متابعة الحذف'}) async {
  if (!await confirm(context, title, body, yes: yes, danger: true)) return false;
  if (!context.mounted) return false;
  return verifyIdentity(context, reason: title);
}

/// يتحقق من شخصية العضو الحالي: البصمة إن كانت مفعّلة، وإلا كلمة المرور.
/// لو أُلغيت البصمة أو تعذّرت يُطلب إدخال كلمة المرور.
Future<bool> verifyIdentity(BuildContext context, {required String reason}) async {
  final s = context.read<AppState>();
  if (s.me == null) return false;
  if (s.biometricEnabled) {
    try {
      final ok = await LocalAuthentication().authenticate(localizedReason: 'تأكيد بالبصمة: $reason', biometricOnly: true);
      if (ok) return true;
    } catch (_) {}
    if (!context.mounted) return false;
  }
  return _askPassword(context);
}

Future<bool> _askPassword(BuildContext context) async {
  final s = context.read<AppState>();
  final pw = TextEditingController();
  String? err;
  final r = await showAppSheet<bool>(
    context,
    title: 'أدخل كلمة المرور',
    sub: 'لتأكيد الحذف، اكتب كلمة مرور حسابك',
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
              set(() => err = 'كلمة المرور غير صحيحة، ولم يُحذف شيء');
              return;
            }
            Navigator.pop(c, true);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(label: 'كلمة المرور', controller: pw, icon: 'lock', obscure: true, mic: false, ltr: true, required: true, error: err),
              const Gap(4),
              Text('الحذف لا يمكن التراجع عنه بعد التأكيد', style: txt(FS.cap, p.red, w: FontWeight.w600)),
              const Gap(10),
              Row(
                children: [
                  Expanded(child: PBtn('تأكيد الحذف', icon: 'trash', onTap: go)),
                  const Gap(8),
                  Expanded(child: OBtn('إلغاء', onTap: () => Navigator.pop(c, false))),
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
