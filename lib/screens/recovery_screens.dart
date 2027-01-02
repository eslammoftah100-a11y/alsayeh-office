import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../logic/dates.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/desktop.dart';
import '../widgets/gate.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'devices_screen.dart';

/// 1.59: استعادة كلمة السر بكود على البريد، وتسجيل البريد وتغييره، وكود الطوارئ للمالك.

Widget _page(BuildContext context, {required String title, String? sub, required List<Widget> children, List<Widget> actions = const [], bool gate = false}) {
  final p = AppPalette.of(context);
  // 1.62 الكمبيوتر: قبل الدخول نفس بطاقة شاشة الدخول وخلفيتها.
  if (isDesktop && gate) {
    return GateForm(title: title, sub: sub, actions: actions, onBack: () => backSelf(context), children: children);
  }
  final list = ListView(padding: const EdgeInsets.all(16), children: children);
  final bar = actions.isEmpty ? const SizedBox() : BottomActions(children: actions);
  return Scaffold(
    backgroundColor: p.bg,
    body: Column(
      children: [
        TopHeader(title: title, sub: sub),
        Expanded(child: isDesktop ? desktopCenter(list, width: 560) : list),
        isDesktop ? desktopCenter(bar, width: 560) : bar,
      ],
    ),
  );
}

Widget _err(BuildContext context, String? e) => e == null
    ? const SizedBox()
    : Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(e, key: const Key('recover-error'), style: txt(FS.meta, AppPalette.of(context).red, w: FontWeight.w600, height: 1.6)),
      );

AppField _code(TextEditingController c, VoidCallback changed) => AppField(
  key: const Key('code-field'),
  label: 'الكود (6 أرقام)',
  controller: c,
  icon: 'lock',
  keyboard: TextInputType.number,
  maxLength: 6,
  ltr: true,
  mic: false,
  required: true,
  hint: 'صالح 10 دقائق. إن لم تجد الرسالة فابحث في «الرسائل غير المرغوب فيها»',
  onChanged: (_) => changed(),
);

/// كلمة السر الجديدة مرتين.
List<Widget> _newPw(TextEditingController a, TextEditingController b, VoidCallback changed) {
  final match = b.text.isNotEmpty && a.text == b.text;
  return [
    AppField(
      key: const Key('new-pw'),
      label: 'كلمة السر الجديدة',
      controller: a,
      icon: 'lock',
      obscure: true,
      mic: false,
      required: true,
      hint: '6 خانات على الأقل، وللمالك 8 فيها حروف وأرقام',
      onChanged: (_) => changed(),
    ),
    const Gap(12),
    AppField(
      key: const Key('new-pw2'),
      label: 'تأكيد كلمة السر الجديدة',
      controller: b,
      icon: 'lock',
      obscure: true,
      mic: false,
      required: true,
      matchOk: match,
      hint: b.text.isEmpty ? null : (match ? 'متطابقتان ✓' : 'غير متطابقتين بعد'),
      onChanged: (_) => changed(),
    ),
  ];
}

/// «نسيت كلمة السر؟»: رقم التليفون، ثم الكود، ثم كلمة السر الجديدة، ثم يفتح التطبيق.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.phone = '', this.emergency = false});
  final String phone;

  /// بكود الطوارئ (للمالك) بدل البريد.
  final bool emergency;
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final phone = TextEditingController(text: widget.phone);
  final code = TextEditingController(), pw = TextEditingController(), pw2 = TextEditingController();
  int step = 0; // 0 الرقم، 1 الكود، 2 كلمة السر
  String token = '';
  String? err;
  bool busy = false;

  @override
  void dispose() {
    for (final c in [phone, code, pw, pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() f) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    final e = await f();
    if (!mounted) return;
    setState(() {
      busy = false;
      err = e;
    });
  }

  Future<void> _next() => _run(() async {
    final s = context.read<AppState>();
    if (step < 2 && !validPhone(phone.text)) return 'اكتب رقم التليفون الذي تدخل به التطبيق';
    if (widget.emergency && step == 0) {
      if (code.text.trim().isEmpty) return 'اكتب كود الطوارئ كما هو مطبوع';
      final (e, t) = await s.emergencyUse(phone.text, code.text);
      if (e != null) return e == 'الكود غير صحيح' ? 'كود الطوارئ أو رقم التليفون غير صحيح' : e;
      token = t;
      step = 2;
      return null;
    }
    if (step == 0) {
      final e = await s.recoverStart(phone.text);
      if (e == null) step = 1;
      return e;
    }
    if (step == 1) {
      if (code.text.trim().length != 6) return 'اكتب الكود كاملاً: 6 أرقام';
      final (e, t) = await s.recoverCheck(phone.text, code.text);
      if (e != null) return e;
      token = t;
      step = 2;
      return null;
    }
    if (pw.text != pw2.text) return 'كلمتا السر غير متطابقتين';
    final e = await s.recoverSet(phone.text, token, pw.text, owner: widget.emergency);
    if (e != null) return e;
    // كلمة السر تغيّرت: يدخل بها مباشرة.
    final r = await s.checkLogin(phone.text, pw.text);
    if (!mounted) return null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    doneToast('تم تغيير كلمة السر');
    if (r.$2 != null) {
      s.askDevices = true; // 1.64: تسأل الرئيسية عن الأجهزة الأخرى
      s.startSessionFor(r.$2!);
      if (widget.emergency) s.emergencyPw = pw.text;
    }
    return null;
  });

  Future<void> _resend() => _run(() async {
    final e = await context.read<AppState>().recoverStart(phone.text);
    if (e == null) doneToast('إن كان الرقم مسجلاً ببريد مؤكد فسيصله كود جديد');
    return e;
  });

  @override
  Widget build(BuildContext context) {
    final p = isDesktop ? gatePalette : AppPalette.of(context);
    void ch() => setState(() => err = null);
    return GateTheme(
      child: Builder(
        builder: (context) => _page(
          context,
          gate: true,
          title: widget.emergency ? 'الدخول بكود الطوارئ' : 'نسيت كلمة السر؟',
          sub: widget.emergency ? 'للمالك فقط' : ['الخطوة 1 من 3', 'الخطوة 2 من 3', 'الخطوة 3 من 3'][step],
          actions: [
            PBtn(
              busy ? 'لحظة…' : (step == 2 ? 'حفظ والدخول' : (step == 0 && !widget.emergency ? 'إرسال الكود' : 'متابعة')),
              key: const Key('recover-next'),
              icon: step == 0 && !widget.emergency ? 'mail' : 'check',
              onTap: _next,
            ),
          ],
          children: [
            if (step == 0) ...[
              AppField(
                key: const Key('recover-phone'),
                label: 'رقم التليفون (رقم الدخول)',
                controller: phone,
                icon: 'phone',
                keyboard: TextInputType.phone,
                ltr: true,
                mic: false,
                required: true,
                onChanged: (_) => ch(),
              ),
              const Gap(12),
              if (widget.emergency) ...[
                AppField(
                  key: const Key('emergency-field'),
                  label: 'كود الطوارئ',
                  controller: code,
                  icon: 'lock',
                  ltr: true,
                  mic: false,
                  required: true,
                  placeholder: 'XXXX-XXXX-XXXX-XXXX-XXXX',
                  hint: 'المطبوع عندك، 20 حرفاً ورقماً. يُستخدم مرة واحدة ثم يُلغى',
                  onChanged: (_) => ch(),
                ),
              ] else ...[
                NoteBox(icon: 'info', text: 'يصل كود من 6 أرقام إلى بريدك الإلكتروني المسجل والمؤكد، ثم تختار كلمة سر جديدة.', bg: p.chip),
                const Gap(12),
                Text('لا يوجد لك بريد مسجل؟ يضع لك مالك المكتب أو مدير المكتب كلمة سر جديدة من «أعضاء المكتب».', style: txt(FS.meta, p.mut, height: 1.7)),
                const Gap(16),
                Center(
                  child: LinkText(
                    'المالك: الدخول بكود الطوارئ',
                    key: const Key('use-emergency'),
                    onTap: () => push(context, ForgotPasswordScreen(phone: phone.text, emergency: true)),
                  ),
                ),
              ],
            ],
            if (step == 1) ...[
              NoteBox(icon: 'mail', text: 'إن كان الرقم ${phone.text.trim()} مسجلاً وله بريد مؤكد، فقد أُرسل إليه كود الآن.', bg: p.chip),
              const Gap(14),
              _code(code, ch),
              const Gap(14),
              Center(child: LinkText('لم يصل؟ إرسال كود جديد', key: const Key('resend'), onTap: _resend)),
            ],
            if (step == 2) ..._newPw(pw, pw2, ch),
            _err(context, err),
          ],
        ),
      ),
    );
  }
}

/// تسجيل البريد الإلكتروني وتأكيده، أو تغييره.
class EmailScreen extends StatefulWidget {
  const EmailScreen({super.key, this.current = ''});

  /// كلمة السر الحالية إن كان صاحب الحساب كتبها للتو (بعد كود الطوارئ).
  final String current;
  @override
  State<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends State<EmailScreen> {
  late final String old = context.read<AppState>().me?.email ?? '';
  late final bool wasOk = context.read<AppState>().me?.emailOk ?? false;
  late final email = TextEditingController(text: wasOk ? '' : old);
  late final cur = TextEditingController(text: widget.current);
  final code = TextEditingController();
  bool sent = false, busy = false;
  String? err;

  /// تأكيد البريد المسجل نفسه لا يحتاج كلمة السر.
  bool get _same => old.isNotEmpty && email.text.trim().toLowerCase() == old.toLowerCase();

  @override
  void dispose() {
    for (final c in [email, cur, code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _send() async {
    if (!validEmail(email.text)) return 'البريد الإلكتروني غير صحيح، مثل name@example.com';
    if (wasOk && _same) return 'هذا هو بريدك المسجل حالياً';
    if (!_same && cur.text.isEmpty) return 'اكتب كلمة السر الحالية، للتأكد أنك صاحب الحساب';
    return context.read<AppState>().emailStart(email.text, current: _same ? '' : cur.text);
  }

  Future<void> _next({bool again = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    final s = context.read<AppState>();
    String? e;
    if (!sent || again) {
      e = await _send();
      if (e == null) {
        sent = true;
        if (again) doneToast('تم إرسال كود جديد');
      }
    } else if (code.text.trim().length != 6) {
      e = 'اكتب الكود كاملاً: 6 أرقام';
    } else {
      e = await s.emailConfirm(code.text);
      if (e == null) {
        doneToast('تم تأكيد البريد الإلكتروني');
        if (mounted) popSelf(context, true);
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      err = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    void ch() => setState(() => err = null);
    return _page(
      context,
      title: wasOk ? 'تغيير البريد الإلكتروني' : (old.isEmpty ? 'إضافة البريد الإلكتروني' : 'تأكيد البريد الإلكتروني'),
      sub: 'البريد المخصص لاستعادة كلمة السر',
      actions: [
        if (sent) OBtn('تعديل البريد', icon: 'back', onTap: () => setState(() { sent = false; err = null; code.clear(); })),
        PBtn(busy ? 'لحظة…' : (sent ? 'تأكيد' : 'إرسال الكود'), key: const Key('email-next'), icon: sent ? 'check' : 'mail', onTap: _next),
      ],
      children: [
        if (!sent) ...[
          if (wasOk) ...[
            NoteBox(icon: 'info', text: 'بريدك الحالي $old يبقى سارياً حتى تؤكد الجديد بالكود، ثم تصله رسالة بأن البريد تغيّر.', bg: p.chip),
            const Gap(14),
          ] else ...[
            NoteBox(icon: 'info', text: 'إذا نسيت كلمة السر يصل كود إلى هذا البريد لتختار كلمة جديدة بنفسك.', bg: p.chip),
            const Gap(14),
          ],
          AppField(
            key: const Key('email-field'),
            label: wasOk ? 'البريد الإلكتروني الجديد' : 'البريد الإلكتروني',
            controller: email,
            icon: 'mail',
            keyboard: TextInputType.emailAddress,
            ltr: true,
            mic: false,
            required: true,
            onChanged: (_) => ch(),
          ),
          if (!_same) ...[
            const Gap(12),
            AppField(
              key: const Key('current-pw'),
              label: 'كلمة السر الحالية',
              controller: cur,
              icon: 'lock',
              obscure: true,
              mic: false,
              required: true,
              hint: 'كلمة دخولك للتطبيق، للتأكد أنك صاحب الحساب',
              onChanged: (_) => ch(),
            ),
          ],
        ] else ...[
          NoteBox(icon: 'mail', text: 'أُرسل الكود إلى ${email.text.trim()}', bg: p.chip),
          const Gap(14),
          _code(code, ch),
          const Gap(14),
          Center(child: LinkText('لم يصل؟ إرسال كود جديد', key: const Key('resend'), onTap: () => _next(again: true))),
        ],
        _err(context, err),
      ],
    );
  }
}

Report emergencyReport(String code) => Report(
  title: 'كود طوارئ مالك المكتب',
  subtitle: 'تاريخ الإصدار ${dmy(DateTime.now())}',
  fileName: 'كود طوارئ المالك',
  headers: const ['البيان', 'القيمة'],
  widths: const [1, 2.4],
  rows: [
    ['كود الطوارئ', code],
    ['متى يُستخدم', 'إذا فقد المالك كلمة السر والبريد الإلكتروني معاً'],
    ['طريقة الاستخدام', 'شاشة الدخول، ثم «نسيت كلمة السر؟»، ثم «المالك: الدخول بكود الطوارئ»'],
    ['تنبيه', 'يُستخدم مرة واحدة ثم يُلغى، وإصدار كود جديد يلغيه. يُحفظ في مكان آمن ولا يُرسل لأحد'],
  ],
);

/// كود الطوارئ: للمالك وحده. يظهر مرة واحدة، والمحفوظ على الخادم بصمته فقط.
class EmergencyCodeScreen extends StatefulWidget {
  const EmergencyCodeScreen({super.key, this.current = ''});
  final String current;
  @override
  State<EmergencyCodeScreen> createState() => _EmergencyCodeScreenState();
}

class _EmergencyCodeScreenState extends State<EmergencyCodeScreen> {
  late final cur = TextEditingController(text: widget.current);
  String code = '';
  String? err;
  bool busy = false, saved = false;

  @override
  void initState() {
    super.initState();
    if (widget.current.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _make());
  }

  @override
  void dispose() {
    cur.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    if (busy || !mounted) return;
    if (cur.text.isEmpty) return setState(() => err = 'اكتب كلمة السر الحالية');
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      err = null;
    });
    final (e, c) = await context.read<AppState>().createEmergency(cur.text);
    if (!mounted) return;
    cur.clear();
    setState(() {
      busy = false;
      err = e;
      code = c;
    });
  }

  Future<void> _done() async {
    if (!saved &&
        !await confirm(context, 'هل حفظت الكود؟', 'لن يظهر هذا الكود مرة أخرى بعد إغلاق الصفحة. اطبعه أو احفظه أو اكتبه على ورقة أولاً.', yes: 'حفظته، إغلاق'))
      return;
    if (mounted) popSelf(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final has = context.watch<AppState>().repo.hasEmergency == true;
    if (code.isEmpty) {
      return _page(
        context,
        title: 'كود الطوارئ',
        sub: 'للمالك فقط',
        actions: [PBtn(busy ? 'لحظة…' : (has ? 'إصدار كود جديد' : 'إصدار الكود'), key: const Key('emergency-make'), icon: 'lock', onTap: _make)],
        children: [
          NoteBox(
            icon: 'info',
            text: 'كود واحد طويل يفتح حساب المالك إذا فقد كلمة السر والبريد الإلكتروني معاً. يظهر مرة واحدة، فاطبعه واحفظه في مكان آمن خارج الجهاز.',
            bg: p.chip,
          ),
          if (has) ...[
            const Gap(10),
            Text('يوجد كود ساري الآن. إصدار كود جديد يلغيه.', style: txt(FS.meta, p.red, w: FontWeight.w600)),
          ],
          const Gap(14),
          AppField(
            key: const Key('current-pw'),
            label: 'كلمة السر الحالية',
            controller: cur,
            icon: 'lock',
            obscure: true,
            mic: false,
            required: true,
            onChanged: (_) => setState(() => err = null),
          ),
          _err(context, err),
        ],
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _done();
      },
      child: _page(
        context,
        title: 'كود الطوارئ',
        sub: 'يظهر مرة واحدة فقط',
        actions: [PBtn('تم، إغلاق', key: const Key('emergency-done'), icon: 'check', onTap: _done)],
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 22),
            decoration: BoxDecoration(
              color: p.surf,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.gold, width: 1.5),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                code,
                key: const Key('emergency-code'),
                textDirection: TextDirection.ltr,
                style: txt(24, p.ink, w: FontWeight.w700).copyWith(letterSpacing: 1.5),
              ),
            ),
          ),
          const Gap(14),
          Text(
            'اطبع الكود أو احفظه في مكان آمن. من يملكه يستطيع فتح حساب المالك، فلا ترسله لأحد. الكود السابق لم يعد يعمل.',
            style: txt(FS.body, p.mut, height: 1.7),
          ),
          const Gap(16),
          Row(
            children: [
              Expanded(
                child: OBtn('طباعة', icon: 'print', onTap: () async {
                  if (await printReport(emergencyReport(code))) saved = true;
                }),
              ),
              const Gap(8),
              Expanded(
                child: OBtn('حفظ PDF', icon: 'export', onTap: () async {
                  if (await savePdf(emergencyReport(code))) saved = true;
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// نافذة تذكير عند فتح التطبيق. ترجع true لو ضغط الزر.
Future<bool> _reminder(BuildContext context, {required String icon, required String title, required String body, required String yes}) async {
  // رسالة الترحيب أو «تم» لا تغطي أزرار التنبيه.
  (appMessenger.currentState ?? ScaffoldMessenger.maybeOf(context))?.removeCurrentSnackBar();
  final p = AppPalette.of(context);
  return await showAppSheet<bool>(
        context,
        title: title,
        children: (c) => [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.15), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: AppIcon(icon, color: p.goldt, size: 22),
              ),
              const Gap(12),
              Expanded(child: Text(body, style: txt(FS.body, p.ink, height: 1.7))),
            ],
          ),
          PBtn(yes, key: const Key('reminder-yes'), icon: icon, onTap: () => popSelf(c, true)),
          OBtn('لاحقاً', key: const Key('reminder-later'), onTap: () => popSelf(c, false)),
        ],
      ) ??
      false;
}

/// عند كل فتح: من ليس له بريد مؤكد، ثم المالك بلا كود طوارئ. وبعد الدخول بكود الطوارئ يسجَّل
/// البريد من جديد ويصدر كود بديل.
Future<void> accountReminders(BuildContext context) async {
  final s = context.read<AppState>();
  if (s.askDevices) {
    s.askDevices = false;
    await askOtherDevices(context);
    if (!context.mounted) return;
  }
  final pw = s.emergencyPw;
  if (pw != null) {
    s.emergencyPw = null;
    s.emailPrompted = s.emergencyPrompted = true;
    await pushFull(context, EmailScreen(current: pw));
    if (context.mounted) await pushFull(context, EmergencyCodeScreen(current: pw));
    return;
  }
  if (s.needsEmail && !s.emailPrompted) {
    s.emailPrompted = true;
    final has = s.me!.email.isNotEmpty;
    final go = await _reminder(
      context,
      icon: 'mail',
      title: has ? 'تأكيد البريد الإلكتروني' : 'تسجيل البريد الإلكتروني',
      body: has
          ? 'بريدك المسجل ${s.me!.email} لم يتأكد بعد. برجاء تأكيده، فهو المخصص لاستعادة كلمة السر إذا نسيتها.'
          : 'برجاء تسجيل البريد الإلكتروني الخاص بك، فهو المخصص لاستعادة كلمة السر إذا نسيتها.',
      yes: has ? 'تأكيد البريد الإلكتروني' : 'اضغط هنا لإضافة البريد الإلكتروني',
    );
    if (go && context.mounted) await pushFull(context, const EmailScreen());
  }
  if (context.mounted && s.needsEmergency && !s.needsEmail && !s.emergencyPrompted) {
    s.emergencyPrompted = true;
    final go = await _reminder(
      context,
      icon: 'lock',
      title: 'كود الطوارئ',
      body: 'لا يوجد كود طوارئ لحساب المالك. الكود يفتح الحساب إذا فُقدت كلمة السر والبريد الإلكتروني معاً، ويظهر مرة واحدة لتطبعه وتحفظه.',
      yes: 'إصدار كود الطوارئ',
    );
    if (go && context.mounted) await pushFull(context, const EmergencyCodeScreen());
  }
}
