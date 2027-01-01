import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/build_flags.dart';
import '../core/icons.dart';
import '../core/palette.dart';
import '../logic/password.dart';
import '../state/app_state.dart';
import '../core/platform.dart';
import '../widgets/gate.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';

/// أول تشغيل للنسخة النهائية: إعداد حساب المالك (الرقم معتمد، وكلمة المرور يضعها المالك بنفسه).
class OwnerSetupScreen extends StatefulWidget {
  const OwnerSetupScreen({super.key});
  @override
  State<OwnerSetupScreen> createState() => _OwnerSetupScreenState();
}

class _OwnerSetupScreenState extends State<OwnerSetupScreen> {
  final _name = TextEditingController(text: 'إسلام السايح');
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _show = false;

  Future<void> _save() async {
    if (_busy) return;
    if (_pw.text != _pw2.text) {
      setState(() => _error = 'كلمتا المرور غير متطابقتين');
      return;
    }
    final weak = weakPassword(_pw.text, phone: kOwnerPhone, owner: true);
    if (weak != null) {
      setState(() => _error = weak);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final err = await context.read<AppState>().createOwner(
      name: _name.text,
      phone: kOwnerPhone,
      password: _pw.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
  }

  Widget _field(
    BuildContext context,
    String label,
    TextEditingController c, {
    bool obscure = false,
    bool ltr = false,
  }) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: txt(FS.meta, p.onch2, w: FontWeight.w600)),
        const Gap(6),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: p.ch,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.chl),
          ),
          alignment: Alignment.center,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: c,
                  obscureText: obscure && !_show,
                  obscuringCharacter: '*',
                  onChanged: obscure ? (_) => setState(() {}) : null,
                  textDirection: ltr ? TextDirection.ltr : null,
                  textAlign: ltr ? TextAlign.right : TextAlign.start,
                  style: txt(FS.sub, p.onch),
                  cursorColor: p.gold,
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
              if (obscure)
                Tap(
                  onTap: () => setState(() => _show = !_show),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: AppIcon(
                      _show ? 'eye' : 'eyeoff',
                      color: p.onch2,
                      size: 18,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (obscure && c == _pw2 && _pw2.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                AppIcon(
                  _pw.text == _pw2.text ? 'check' : 'info',
                  color: _pw.text == _pw2.text ? p.grn : p.red,
                  size: 15,
                  weight: 2.4,
                ),
                const Gap(6),
                Text(
                  _pw.text == _pw2.text ? 'متطابقتان' : 'غير متطابقتين بعد',
                  style: txt(
                    FS.cap,
                    _pw.text == _pw2.text ? p.grn : p.red,
                    w: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _fields(BuildContext context, AppPalette p) => [
                _field(context, 'الاسم', _name),
                const Gap(14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'رقم الدخول (رقم التليفون)',
                      style: txt(FS.meta, p.onch2, w: FontWeight.w600),
                    ),
                    const Gap(6),
                    Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: p.ch.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.chl),
                      ),
                      alignment: Alignment.centerRight,
                      child: Text(
                        kOwnerPhone,
                        textDirection: TextDirection.ltr,
                        style: txt(FS.sub, p.onch2),
                      ),
                    ),
                  ],
                ),
                const Gap(14),
                _field(
                  context,
                  'كلمة المرور (8 خانات على الأقل، حروف وأرقام)',
                  _pw,
                  obscure: true,
                ),
                const Gap(14),
                _field(context, 'أعد كتابة كلمة المرور', _pw2, obscure: true),
                if (_error != null) ...[
                  const Gap(10),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: txt(
                      FS.meta,
                      isDesktop ? p.red : const Color(0xFFF08A7E),
                      w: FontWeight.w600,
                    ),
                  ),
                ],
                const Gap(18),
                EnterTarget(label: 'حفظ والدخول', onEnter: _save, child: GoldBtn('حفظ والدخول', onTap: _save)),
  ];

  static const _note = 'كلمة المرور تُحفظ مشفّرة على هذا الجهاز، ولا يعرفها أحد غيرك';

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) return DayLight(child: Builder(builder: _build));
    final g = GateColors.of(context);
    return GateFrame(
      child: GateCard(
        title: 'إعداد حساب المالك',
        sub: 'خطوة واحدة عند أول تشغيل',
        footer: [Text(_note, textAlign: TextAlign.center, style: txt(FS.cap, g.faint))],
        child: Theme(
          data: Theme.of(context).copyWith(extensions: [gatePalette.lightPanel()]),
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _fields(context, AppPalette.of(context)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.deep,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LogoPanel(width: 176)),
                const Gap(18),
                Center(
                  child: Text(
                    'إعداد حساب المالك',
                    style: head(FS.title + 2, p.onch),
                  ),
                ),
                Center(
                  child: Text(
                    'خطوة واحدة عند أول تشغيل',
                    style: txt(FS.body, p.onch2),
                  ),
                ),
                const Gap(24),
                ..._fields(context, p),
                const Gap(16),
                Center(
                  child: Text(
                    _note,
                    textAlign: TextAlign.center,
                    style: txt(FS.cap, const Color(0xFF8F949C)),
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
