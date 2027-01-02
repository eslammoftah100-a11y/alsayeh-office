import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/palette.dart';
import '../core/platform.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';

/// النسخة التجريبية وحدها: صاحبها يضع كلمة مرور خاصة به لكل حسابات التجربة، مرة واحدة.
class TrialPasswordScreen extends StatefulWidget {
  const TrialPasswordScreen({super.key});
  @override
  State<TrialPasswordScreen> createState() => _TrialPasswordScreenState();
}

class _TrialPasswordScreenState extends State<TrialPasswordScreen> {
  final old = TextEditingController(), nw = TextEditingController(), again = TextEditingController();
  String? err;
  bool verified = false, busy = false;

  @override
  void dispose() {
    for (final c in [old, nw, again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bio() async {
    try {
      final ok = await LocalAuthentication().authenticate(localizedReason: 'تأكيد أنك صاحب النسخة التجريبية', biometricOnly: true);
      if (mounted && ok) setState(() {
        verified = true;
        err = null;
      });
    } catch (_) {
      if (mounted) setState(() => err = 'البصمة غير متاحة الآن، اكتب كلمة المرور الحالية');
    }
  }

  Future<void> _save(AppState s) async {
    if (busy) return;
    final proof = s.trialPwFresh || verified;
    if (!proof && old.text.isEmpty) return setState(() => err = 'اكتب كلمة مرور المالك الحالية أولاً');
    if (nw.text != again.text) return setState(() => err = 'كلمتا المرور غير متطابقتين، اكتبهما مرة أخرى');
    setState(() => busy = true);
    final e = await s.setTrialPassword(old.text, nw.text, verified: verified);
    if (e == null) doneToast('تم وضع كلمة المرور على كل الحسابات');
    if (mounted) setState(() {
      busy = false;
      err = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final match = again.text.isNotEmpty && nw.text == again.text;
    // الكمبيوتر: النموذج في المنتصف بعرض مناسب بدل عرض الشاشة كله.
    final side = isDesktop ? ((MediaQuery.sizeOf(context).width - 620) / 2).clamp(16.0, double.infinity) : 16.0;
    void changed(String _) => setState(() => err = null);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(title: 'كلمة مرور خاصة بك', showBack: false, sub: 'للنسخة التجريبية وحدها، ولا علاقة لها بالنسخة الأساسية'),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: side, vertical: 16),
              children: [
                Text(
                  'اختر كلمة مرور واحدة لكل حسابات التجربة. بعد الحفظ تتوقف كل الكلمات السابقة، وبياناتك تبقى كما هي.',
                  style: txt(FS.body, p.ink, height: 1.7),
                ),
                const Gap(16),
                if (verified)
                  Text('تم التأكد بالبصمة ✓', key: const Key('trial-verified'), style: txt(FS.body, p.ink, w: FontWeight.w600))
                else if (!s.trialPwFresh) ...[
                  AppField(key: const Key('trial-old'), label: 'كلمة مرور المالك الحالية', controller: old, icon: 'lock', obscure: true, mic: false, required: true, onChanged: changed),
                  if (s.trialPwByBiometric) ...[
                    const Gap(10),
                    OBtn('التأكيد بالبصمة بدلاً منها', key: const Key('trial-bio'), icon: 'finger', onTap: _bio),
                  ],
                ],
                if (verified || !s.trialPwFresh) const Gap(12),
                AppField(
                  key: const Key('trial-new'),
                  label: 'كلمة المرور الجديدة',
                  controller: nw,
                  icon: 'lock',
                  obscure: true,
                  mic: false,
                  required: true,
                  hint: '8 خانات على الأقل، فيها حروف وأرقام',
                  onChanged: changed,
                ),
                const Gap(12),
                AppField(
                  key: const Key('trial-again'),
                  label: 'تأكيد كلمة المرور الجديدة',
                  controller: again,
                  icon: 'lock',
                  obscure: true,
                  mic: false,
                  required: true,
                  matchOk: match,
                  hint: again.text.isEmpty ? null : (match ? 'متطابقتان ✓' : 'غير متطابقتين بعد'),
                  onChanged: changed,
                ),
                if (err != null) ...[
                  const Gap(10),
                  Text(err!, key: const Key('trial-error'), style: txt(FS.meta, p.red, w: FontWeight.w600, height: 1.6)),
                ],
                const Gap(18),
                Text('أرقام الدخول', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
                const Gap(6),
                for (final m in s.members.where((m) => m.active))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text('${m.name} · ${m.job}', style: txt(FS.meta, p.ink))),
                        Text(m.phone, textDirection: TextDirection.ltr, style: txt(FS.meta, p.ink, w: FontWeight.w600)),
                      ],
                    ),
                  ),
                const Gap(8),
                Text('تجدها بعد ذلك في «أعضاء المكتب».', style: txt(FS.cap, p.mut)),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side - 16),
            child: BottomActions(
            children: [
              if (!s.trialPwFresh) OBtn('لاحقاً', key: const Key('trial-later'), onTap: s.trialPwLater),
              PBtn('حفظ', key: const Key('trial-save'), icon: 'check', onTap: () => _save(s)),
            ],
          )),
        ],
      ),
    );
  }
}
