import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../logic/dates.dart';
import '../logic/search.dart';
import '../services/contact.dart';
import '../services/export_service.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/ui.dart';
import 'clients_screen.dart';
import 'file_screen.dart';

/// بريد الضرائب: رسائل منظومة الضرائب (SAP) لكل العملاء في مكان واحد، تصل لبريد المكتب بتحويل تلقائي
/// من جيميل كل عميل. للمالك ومدير المكتب ومن يحددانه. لا تُحفظ كلمات مرور العملاء أبداً.
class TaxMailScreen extends StatefulWidget {
  const TaxMailScreen({super.key});
  @override
  State<TaxMailScreen> createState() => _TaxMailScreenState();
}

class _TaxMailScreenState extends State<TaxMailScreen> {
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().fetchMail();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final q = _q.text.trim();
    final list = s.mailMsgs.where((m) {
      if (q.isEmpty) return true;
      final c = s.mailClientOf(m);
      final f = s.mailFileOf(m);
      return textMatches(m.subject, q) ||
          textMatches(m.body, q) ||
          textMatches(c?.name ?? '', q) ||
          digitsMatch(f?.regNo ?? '', q) ||
          textMatches(f?.codeLabel ?? '', q);
    }).toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'بريد الضرائب',
            sub: s.mailCheckedAt == null
                ? 'رسائل المنظومة لكل العملاء'
                : 'آخر تحديث ${relative(s.mailCheckedAt!)} · ${list.length} رسالة',
            right: [
              s.mailBusy
                  ? SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.gold,
                          ),
                        ),
                      ),
                    )
                  : HBtn(
                      icon: 'refresh',
                      label: 'تحديث',
                      onTap: () => s.fetchMail(),
                    ),
            ],
            extra: HeaderSearch(
              controller: _q,
              hint: 'ابحث باسم العميل أو رقم الملف أو الموضوع',
              active: q.isNotEmpty,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ..._status(context, s, p),
                Row(
                  children: [
                    Expanded(
                      child: OBtn(
                        'ربط بريد عميل',
                        icon: 'link',
                        onTap: () => push(context, const MailLinkScreen()),
                      ),
                    ),
                    if (s.canManage) ...[
                      const Gap(8),
                      Expanded(
                        child: OBtn(
                          'إعدادات البريد',
                          icon: 'gear',
                          onTap: () => showMailSettings(context),
                        ),
                      ),
                    ],
                  ],
                ),
                const Gap(14),
                if (list.isEmpty)
                  EmptyState(
                    text: s.mailMsgs.isEmpty
                        ? 'لا توجد رسائل من المنظومة بعد'
                        : 'لا توجد رسائل مطابقة',
                    icon: 'mail',
                  )
                else
                  for (final m in list) ...[
                    _tile(context, s, p, m, q),
                    const Gap(10),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _status(BuildContext context, AppState s, AppPalette p) {
    final out = <Widget>[];
    switch (s.mailStatus) {
      case 'local':
        out.add(
          NoteBox(
            icon: 'info',
            text: 'بريد الضرائب يعمل في نسخة المكتب المرتبطة بحساب المكتب فقط.',
            bg: p.chip,
          ),
        );
      case 'off':
        out.add(
          NoteBox(
            icon: 'lock',
            text: 'لم يُفعَّل بعد: يحتاج نشر نسخة السكريبت الجديدة من حساب المكتب والموافقة على قراءة جيميل مرة واحدة.',
            bg: p.golds,
            fg: p.goldt,
          ),
        );
        if (s.isOwner)
          out.addAll([
            const Gap(8),
            OBtn(
              'خطوات التفعيل من حساب المكتب',
              icon: 'list',
              onTap: () => push(context, const MailScriptGuideScreen()),
            ),
          ]);
      case 'offline':
        out.add(
          NoteBox(
            icon: 'wifioff',
            text: 'تعذّر الاتصال بحساب المكتب. المعروض آخر ما وصل، وسيُحدَّث عند عودة الإنترنت.',
            bg: p.chip,
          ),
        );
      case 'error':
        out.add(
          NoteBox(
            icon: 'info',
            text: 'تعذّرت قراءة بريد المكتب. لو نُشر السكريبت الجديد حديثاً، تأكد من خطوة الموافقة على صلاحية جيميل.',
            bg: p.redSoft,
            fg: p.red,
          ),
        );
        if (s.isOwner)
          out.addAll([
            const Gap(8),
            OBtn(
              'خطوات التفعيل من حساب المكتب',
              icon: 'list',
              onTap: () => push(context, const MailScriptGuideScreen()),
            ),
          ]);
    }
    if (s.mailStatus == 'ok' && s.mailSender.isEmpty) {
      out.add(
        NoteBox(
          icon: 'mail',
          text: s.canManage
              ? 'حدّد «عنوان مرسل المنظومة» من «إعدادات البريد» حتى تظهر رسائلها هنا. أكواد تأكيد التحويل تظهر من الآن.'
              : 'لم يحدد المالك أو مدير المكتب عنوان مرسل المنظومة بعد.',
          bg: p.golds,
          fg: p.goldt,
        ),
      );
    }
    if (out.isNotEmpty) out.add(const Gap(10));
    return out;
  }

  Widget _tile(
    BuildContext context,
    AppState s,
    AppPalette p,
    MailMsg m,
    String q,
  ) {
    final c = s.mailClientOf(m);
    final f = s.mailFileOf(m);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => _open(context, s, m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.grn.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: AppIcon('mail', color: p.grn, size: 17),
              ),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HText(
                      c?.name ?? 'غير مرتبط بعميل',
                      q,
                      style: txt(
                        FS.body,
                        c == null ? p.red : p.ink,
                        w: FontWeight.w700,
                      ),
                      maxLines: 1,
                    ),
                    Text(
                      [
                        if (f != null) 'ملف ${f.codeLabel}',
                        '${wdm(m.at)} · ${hm(m.at)}',
                      ].join(' · '),
                      style: txt(FS.cap, p.mut),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(8),
          HText(
            m.subject.isEmpty ? '(بدون موضوع)' : m.subject,
            q,
            style: txt(FS.body, p.ink, w: FontWeight.w600),
            maxLines: 2,
          ),
          if (m.body.isNotEmpty) ...[
            const Gap(4),
            Text(
              m.body,
              style: txt(FS.meta, p.mut, height: 1.5),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, AppState s, MailMsg m) async {
    final c = s.mailClientOf(m);
    final f = s.mailFileOf(m);
    await showAppSheet<void>(
      context,
      title: m.subject.isEmpty ? '(بدون موضوع)' : m.subject,
      sub: '${wdmy(m.at)} · ${hm(m.at)}',
      children: (sc) {
        final p = AppPalette.of(sc);
        return [
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Kv(
                  'العميل',
                  c?.name ?? 'غير مرتبط: أضف بريد العميل في بياناته',
                ),
                const Gap(8),
                Kv('أُرسلت إلى', m.to),
                const Gap(8),
                Kv('من', m.from),
              ],
            ),
          ),
          AppCard(
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              m.body.isEmpty ? '—' : m.body,
              style: txt(FS.body, p.ink, height: 1.7),
            ),
          ),
          Text(
            'النص المعروض مقتطف من الرسالة. الرسالة كاملة ومرفقاتها في بريد المكتب.',
            style: txt(FS.cap, p.mut),
          ),
          Row(
            children: [
              if (c != null)
                Expanded(
                  child: OBtn(
                    'فتح العميل',
                    icon: 'users',
                    onTap: () {
                      popSelf(sc);
                      push(context, ClientDetailScreen(clientId: c.id));
                    },
                  ),
                ),
              if (c != null && f != null) const Gap(8),
              if (f != null)
                Expanded(
                  child: OBtn(
                    'فتح الملف ${f.codeLabel}',
                    icon: 'folder',
                    onTap: () {
                      popSelf(sc);
                      push(context, FileScreen(fileId: f.id));
                    },
                  ),
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// إعدادات البريد (المالك ومدير المكتب): عنوان مرسل المنظومة، ومن يرى بريد الضرائب.
Future<void> showMailSettings(BuildContext context) async {
  final s = context.read<AppState>();
  final ctl = TextEditingController(text: s.mailSender);
  String? err;
  await showAppSheet<void>(
    context,
    title: 'إعدادات بريد الضرائب',
    sub: 'للمالك ومدير المكتب',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          final s2 = c.watch<AppState>();
          final staff = s2.activeMembers.where((m) => !m.canManage).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(
                label: 'عنوان مرسل المنظومة',
                controller: ctl,
                icon: 'mail',
                ltr: true,
                mic: false,
                keyboard: TextInputType.emailAddress,
                error: err,
                placeholder: 'مثل name@domain.gov.eg',
              ),
              const Gap(4),
              Text(
                'انسخه من أي رسالة حقيقية وصلت من منظومة الضرائب لبريد عميل. هو نفس العنوان الذي يُكتب في فلتر جيميل عند كل عميل.',
                style: txt(FS.cap, p.mut, height: 1.6),
              ),
              const Gap(10),
              PBtn(
                'حفظ العنوان',
                icon: 'check',
                onTap: () async {
                  final v = ctl.text.trim();
                  if (v.isNotEmpty &&
                      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v))
                    return set(
                      () => err = 'العنوان غير صحيح، مثل name@domain.gov.eg',
                    );
                  popSelf(c);
                  await s.setMailSender(v);
                },
              ),
              const Gap(16),
              Text(
                'من يرى بريد الضرائب',
                style: txt(FS.meta, p.ink, w: FontWeight.w600),
              ),
              Text(
                'المالك ومدير المكتب يرونه دائماً، ويمكن السماح لأعضاء آخرين',
                style: txt(FS.cap, p.mut),
              ),
              const Gap(6),
              if (staff.isEmpty)
                Text('لا يوجد أعضاء آخرون', style: txt(FS.meta, p.mut)),
              for (final m in staff)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${m.name} · ${m.job}',
                        style: txt(FS.body, p.ink),
                      ),
                    ),
                    Switch(
                      value: s2.mailViewers.contains(m.id),
                      onChanged: (v) => s2.setMailViewer(m.id, v),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    ],
  );
}

/// ربط بريد عميل: إيميل المكتب بزر نسخ، وحالة كل عميل (مربوط / غير مربوط)، وإرشادات كل عميل.
class MailLinkScreen extends StatelessWidget {
  const MailLinkScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final withMail = s.clients.where((c) => c.email.trim().isNotEmpty).toList()
      ..sort(
        (a, b) =>
            (s.isMailLinked(a) ? 1 : 0).compareTo(s.isMailLinked(b) ? 1 : 0),
      );
    final without = s.clients.where((c) => c.email.trim().isEmpty).length;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'ربط بريد عميل',
            sub:
                '${withMail.where(s.isMailLinked).length} مربوط من ${withMail.length} لهم بريد',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                OfficeEmailCard(email: s.officeEmail),
                const Gap(10),
                NoteBox(
                  icon: 'lock',
                  text: 'العميل يضيف بريد المكتب للتحويل في جيميل الخاص به مرة واحدة من الكمبيوتر. المكتب لا يطلب كلمة مرور العميل ولا يحفظها.',
                  bg: p.chip,
                ),
                const Gap(10),
                OBtn(
                  'الإرشادات العامة خطوة بخطوة',
                  icon: 'list',
                  onTap: () => push(context, const ClientMailGuideScreen()),
                ),
                const Gap(14),
                SectionTitle(
                  'العملاء',
                  size: FS.sub,
                  trailing: Text(
                    'اضغط العميل لإرشاداته وكود التأكيد',
                    style: txt(FS.cap, p.mut),
                  ),
                ),
                const Gap(6),
                if (withMail.isEmpty)
                  const EmptyState(
                    text: 'لا يوجد عميل مسجل له بريد إلكتروني',
                    icon: 'mail',
                  ),
                for (final c in withMail) ...[
                  _ClientMailTile(client: c),
                  const Gap(8),
                ],
                if (without > 0)
                  Text(
                    '$without من العملاء بلا بريد إلكتروني: أضفه من بيانات العميل أولاً حتى تُربط رسائله باسمه.',
                    style: txt(FS.cap, p.mut, height: 1.6),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientMailTile extends StatelessWidget {
  const _ClientMailTile({required this.client});
  final Client client;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final linked = s.isMailLinked(client);
    final last = s.lastMailOf(client);
    final quiet =
        linked &&
        last != null &&
        DateTime.now().difference(last.at).inDays > 60;
    final code = s.fwdCodeOf(client.email);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      onTap: () => push(context, ClientMailGuideScreen(clientId: client.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  client.name,
                  style: txt(FS.body, p.ink, w: FontWeight.w600),
                ),
                Text(
                  client.email,
                  textDirection: TextDirection.ltr,
                  style: txt(FS.cap, p.mut),
                ),
                if (quiet)
                  Text(
                    'لم تصل رسائل منذ ${daysCount(DateTime.now().difference(last.at).inDays)}: راجع الفلتر عند العميل',
                    style: txt(FS.cap, p.red, w: FontWeight.w600),
                  ),
                if (!linked && code != null)
                  Text(
                    'وصل كود التأكيد: ${code.code}',
                    style: txt(FS.cap, p.goldt, w: FontWeight.w600),
                  ),
              ],
            ),
          ),
          Pill(
            linked ? 'مربوط' : 'غير مربوط',
            bg: linked ? p.wab : p.redSoft,
            fg: linked ? p.grn : p.red,
            icon: linked ? 'check' : null,
          ),
          const Gap(6),
          AppIcon('chev', color: p.mut, size: 16),
        ],
      ),
    );
  }
}

/// بطاقة بريد المكتب بزر نسخ.
class OfficeEmailCard extends StatelessWidget {
  const OfficeEmailCard({super.key, required this.email});
  final String email;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(
        children: [
          AppIcon('mail', color: p.grn, size: 20),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بريد المكتب (يُكتب عند العميل للتحويل)',
                  style: txt(FS.cap, p.mut),
                ),
                Text(
                  email.isEmpty ? 'يظهر هنا بعد تفعيل السكريبت الجديد' : email,
                  textDirection: email.isEmpty ? null : TextDirection.ltr,
                  style: txt(
                    FS.body,
                    email.isEmpty ? p.mut : p.ink,
                    w: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (email.isNotEmpty) CopyBtn(text: email, label: 'نسخ بريد المكتب'),
        ],
      ),
    );
  }
}

class CopyBtn extends StatelessWidget {
  const CopyBtn({super.key, required this.text, required this.label});
  final String text;
  final String label;
  @override
  Widget build(BuildContext context) => IBtn(
    icon: 'copy',
    label: label,
    onTap: () async {
      await Clipboard.setData(ClipboardData(text: text));
      doneToast('تم النسخ');
    },
  );
}

/// خطوة في الإرشادات: ما تفعله، وما تتوقعه بعدها.
class GuideStep {
  const GuideStep(this.title, this.body, {this.expect = ''});
  final String title;
  final String body;
  final String expect;
}

/// يعزل النص الإنجليزي والعناوين داخل الجملة العربية حتى لا يختلط ترتيب الكلمات في السطر.
String bidiIso(String s) => s
    .replaceAllMapped(
      RegExp(r'\(([A-Za-z][^()]*)\)'),
      (m) => '(\u2066${m[1]}\u2069)',
    )
    .replaceAllMapped(
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      (m) => '\u2066${m[0]}\u2069',
    )
    .replaceAll('وPOP/IMAP', 'و\u2066POP/IMAP\u2069');

GuideStep _iso(GuideStep g) =>
    GuideStep(bidiIso(g.title), bidiIso(g.body), expect: bidiIso(g.expect));

/// إرشادات ربط جيميل العميل خطوة بخطوة (عربي ومعه الإنجليزي بين قوسين).
List<GuideStep> clientMailSteps({
  required String office,
  required String sender,
}) => _clientMailSteps(office: office, sender: sender).map(_iso).toList();

List<GuideStep> _clientMailSteps({
  required String office,
  required String sender,
}) {
  final o = office.isEmpty ? '(بريد المكتب كما يرسله المكتب)' : office;
  final snd = sender.isEmpty
      ? '(عنوان مرسل المنظومة كما يرسله المكتب)'
      : sender;
  return [
    const GuideStep(
      'افتح جيميل من الكمبيوتر',
      'من متصفح كمبيوتر ادخل gmail.com بحساب جيميل المسجّل في منظومة الضرائب. تطبيق جيميل على الموبايل لا يعرض إعدادات التحويل.',
      expect: 'يظهر صندوق الوارد الخاص بالعميل.',
    ),
    const GuideStep(
      'افتح الإعدادات',
      'اضغط رمز الترس أعلى الصفحة «الإعدادات» (Settings)، ثم اضغط «عرض جميع الإعدادات» (See all settings).',
      expect: 'تفتح صفحة الإعدادات وأعلاها عدة تبويبات.',
    ),
    const GuideStep(
      'تبويب إعادة التوجيه',
      'اضغط تبويب «إعادة التوجيه وPOP/IMAP» (Forwarding and POP/IMAP).',
      expect: 'يظهر زر «إضافة عنوان لإعادة التوجيه».',
    ),
    GuideStep(
      'أضف بريد المكتب',
      'اضغط «إضافة عنوان لإعادة التوجيه» (Add a forwarding address)، واكتب بريد المكتب: $o ثم «التالي» (Next) ثم «متابعة» (Proceed) ثم «موافق» (OK). قد يطلب جوجل كلمة مرور العميل للتأكيد، وهي تُكتب عند جوجل فقط.',
      expect: 'رسالة بأن كود تأكيد أُرسل إلى بريد المكتب.',
    ),
    const GuideStep(
      'كود التأكيد',
      'الكود يصل لبريد المكتب ويظهر تلقائياً في تطبيق السايح عند اسم العميل في «ربط بريد عميل» خلال دقائق، ويرسله المكتب للعميل.',
      expect: 'رقم من عدة أرقام.',
    ),
    const GuideStep(
      'أدخل الكود واحفظ',
      'في نفس تبويب «إعادة التوجيه وPOP/IMAP» اكتب الكود في خانة «رمز التأكيد» (confirmation code) واضغط «تحقق» (Verify). اترك الاختيار على «إيقاف إعادة التوجيه» (Disable forwarding) ولا تختر تحويل كل البريد، ثم اضغط «حفظ التغييرات» (Save Changes) أسفل الصفحة.',
      expect: 'يصبح بريد المكتب ضمن العناوين المسموح التحويل إليها، ولا يُحوَّل شيء بعد.',
    ),
    GuideStep(
      'افتح خيارات البحث',
      'في شريط البحث أعلى جيميل اضغط رمز «إظهار خيارات البحث» (Show search options) في طرف الشريط، واكتب في خانة «من» (From): $snd',
      expect: 'نافذة صغيرة بخانات البحث.',
    ),
    const GuideStep(
      'أنشئ الفلتر',
      'اضغط «إنشاء فلتر» (Create filter) أسفل النافذة.',
      expect: 'قائمة بإجراءات يمكن تطبيقها على هذه الرسائل.',
    ),
    GuideStep(
      'التحويل لبريد المكتب',
      'علّم «إعادة توجيهها إلى» (Forward it to) واختر بريد المكتب $o من القائمة، ثم اضغط «إنشاء فلتر» (Create filter).',
      expect: 'رسالة «تم إنشاء الفلتر». انتهى الربط.',
    ),
    const GuideStep(
      'بعد الربط',
      'رسائل المنظومة الجديدة تبقى في بريد العميل كما هي، وتصل نسخة منها لبريد المكتب وتظهر في «بريد الضرائب» باسم العميل. الرسائل القديمة لا تُحوَّل.',
    ),
  ];
}

const kClientMailProblems = [
  (
    'لم يظهر كود التأكيد',
    'انتظر خمس دقائق ثم اضغط «تحديث» في بريد الضرائب. تأكد أن بريد المكتب مكتوب صحيحاً، أو اضغط «إعادة إرسال الرسالة» (Re-send email) من تبويب إعادة التوجيه.',
  ),
  (
    'لا يظهر تبويب إعادة التوجيه',
    'أنت على تطبيق الموبايل. استخدم متصفح كمبيوتر، أو متصفح الموبايل مع اختيار «إصدار سطح المكتب».',
  ),
  (
    '«إعادة توجيهها إلى» غير متاح في الفلتر',
    'لم يكتمل التحقق بالكود بعد: ارجع للخطوة 6.',
  ),
  (
    'بريد شركة وليس gmail.com',
    'قد يكون التحويل مقفولاً من مسؤول البريد في الشركة، ويلزم موافقته.',
  ),
  (
    'تنبيه من جوجل في بريد العميل',
    'بعد إضافة التحويل يظهر في بريد العميل تنبيه لمدة أسبوع تقريباً بأن بريده يحوّل رسائل لعنوان آخر. هذا طبيعي.',
  ),
  (
    'إلغاء الربط في أي وقت',
    'الإعدادات ← «الفلاتر والعناوين المحظورة» (Filters and Blocked Addresses) ← حذف الفلتر، ثم من «إعادة التوجيه» إزالة بريد المكتب.',
  ),
];

String clientMailGuideText({
  required String office,
  required String sender,
  Client? client,
}) {
  final b = StringBuffer()
    ..writeln(
      'ربط بريد منظومة الضرائب بمكتب السايح${client != null ? ' · ${client.name}' : ''}',
    )
    ..writeln(
      'الهدف: تصل رسائل منظومة الضرائب الخاصة بك لمكتبنا أيضاً، دون أي كلمة مرور ودون تغيير في بريدك.',
    )
    ..writeln(
      'قد تختلف أسماء الأزرار العربية قليلاً حسب لغة جيميل، والاسم الإنجليزي بين القوسين.',
    )
    ..writeln();
  final steps = clientMailSteps(office: office, sender: sender);
  for (var i = 0; i < steps.length; i++) {
    b.writeln('${i + 1}. ${steps[i].title}: ${steps[i].body}');
    if (steps[i].expect.isNotEmpty) b.writeln('   المتوقع: ${steps[i].expect}');
  }
  b
    ..writeln()
    ..writeln('مشاكل شائعة:');
  for (final x in kClientMailProblems) {
    b.writeln('- ${bidiIso(x.$1)}: ${bidiIso(x.$2)}');
  }
  b
    ..writeln()
    ..writeln(
      'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية · 01111058099',
    );
  return b.toString();
}

/// إرشادات عميل محدد (أو عامة): بريد المكتب وكود التأكيد بزر نسخ، والخطوات، والمشاكل الشائعة، ومشاركتها واتساب أو PDF.
class ClientMailGuideScreen extends StatelessWidget {
  const ClientMailGuideScreen({super.key, this.clientId});
  final String? clientId;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final c = s.client(clientId);
    final code = c == null ? null : s.fwdCodeOf(c.email);
    final steps = clientMailSteps(office: s.officeEmail, sender: s.mailSender);
    final text = clientMailGuideText(
      office: s.officeEmail,
      sender: s.mailSender,
      client: c,
    );
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: c == null ? 'إرشادات ربط البريد' : 'ربط بريد ${c.name}',
            sub: c?.email ?? 'خطوة بخطوة من جيميل على الكمبيوتر',
            titleLines: 2,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (c != null) ...[
                  Row(
                    children: [
                      Text('الحالة', style: txt(FS.meta, p.mut)),
                      const Gap(8),
                      Pill(
                        s.isMailLinked(c) ? 'مربوط' : 'غير مربوط',
                        bg: s.isMailLinked(c) ? p.wab : p.redSoft,
                        fg: s.isMailLinked(c) ? p.grn : p.red,
                      ),
                      const Spacer(),
                      if (s.lastMailOf(c) != null)
                        Text(
                          'آخر رسالة ${relative(s.lastMailOf(c)!.at)}',
                          style: txt(FS.cap, p.mut),
                        ),
                    ],
                  ),
                  const Gap(10),
                ],
                OfficeEmailCard(email: s.officeEmail),
                if (c != null) ...[
                  const Gap(8),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    border: code != null
                        ? Border.all(color: p.gold, width: 1.5)
                        : null,
                    child: Row(
                      children: [
                        AppIcon('lock', color: p.gold, size: 20),
                        const Gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'كود تأكيد التحويل (الخطوة 6)',
                                style: txt(FS.cap, p.mut),
                              ),
                              Text(
                                code == null
                                    ? 'يظهر هنا تلقائياً بعد الخطوة 4'
                                    : code.code,
                                textDirection: TextDirection.ltr,
                                style: code == null
                                    ? txt(FS.body, p.mut)
                                    : head(FS.title, p.ink),
                              ),
                              if (code != null)
                                Text(
                                  'وصل ${relative(code.at)}',
                                  style: txt(FS.cap, p.mut),
                                ),
                            ],
                          ),
                        ),
                        if (code != null) ...[
                          CopyBtn(text: code.code, label: 'نسخ الكود'),
                          if (c.phone.isNotEmpty) ...[
                            const Gap(6),
                            IBtn(
                              icon: 'wa',
                              label: 'إرسال الكود واتساب',
                              onTap: () => openWhatsApp(
                                c.phone,
                                'كود تأكيد تحويل البريد لمكتب السايح: ${code.code}\nاكتبه في جيميل: الإعدادات ← إعادة التوجيه وPOP/IMAP ← رمز التأكيد ← تحقق.',
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  if (s.mailSender.isNotEmpty) ...[
                    const Gap(8),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      child: Row(
                        children: [
                          AppIcon('search', color: p.gold, size: 20),
                          const Gap(10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'عنوان مرسل المنظومة (خانة «من» في الفلتر)',
                                  style: txt(FS.cap, p.mut),
                                ),
                                Text(
                                  s.mailSender,
                                  textDirection: TextDirection.ltr,
                                  style: txt(
                                    FS.body,
                                    p.ink,
                                    w: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CopyBtn(
                            text: s.mailSender,
                            label: 'نسخ عنوان المرسل',
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const Gap(10),
                NoteBox(
                  icon: 'info',
                  text: 'قد تختلف أسماء الأزرار العربية قليلاً حسب لغة جيميل، والاسم الإنجليزي بين القوسين كما يظهر في جيميل بالإنجليزية.',
                  bg: p.chip,
                ),
                const Gap(14),
                for (var i = 0; i < steps.length; i++) ...[
                  _StepCard(n: i + 1, step: steps[i]),
                  const Gap(8),
                ],
                const Gap(6),
                const SectionTitle('مشاكل شائعة', size: FS.sub),
                const Gap(6),
                for (final x in kClientMailProblems) ...[
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Kv(bidiIso(x.$1), bidiIso(x.$2)),
                  ),
                  const Gap(8),
                ],
              ],
            ),
          ),
          BottomActions(
            children: [
              PBtn(
                'إرسال للعميل واتساب',
                icon: 'wa',
                onTap: () async {
                  final ok = await openWhatsApp(c?.phone ?? '', text);
                  if (!ok && context.mounted) {
                    await Clipboard.setData(ClipboardData(text: text));
                    doneToast('تم نسخ الإرشادات');
                  }
                },
              ),
              OBtn(
                'PDF',
                icon: 'doc',
                onTap: () => showExportSheet(context, mailGuideReport(s, c)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.n, required this.step});
  final int n;
  final GuideStep step;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: p.ch, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text('$n', style: txt(FS.meta, p.gold, w: FontWeight.w700)),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: txt(FS.body, p.ink, w: FontWeight.w700),
                ),
                const Gap(2),
                Text(step.body, style: txt(FS.body, p.ink, height: 1.65)),
                if (step.expect.isNotEmpty) ...[
                  const Gap(4),
                  Text(
                    'المتوقع: ${step.expect}',
                    style: txt(FS.meta, p.grn, w: FontWeight.w600, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الإرشادات كتقرير PDF/Excel بلوجو المكتب.
Report mailGuideReport(AppState s, Client? c) {
  final steps = clientMailSteps(office: s.officeEmail, sender: s.mailSender);
  return Report(
    title: 'ربط بريد منظومة الضرائب',
    subtitle: c == null
        ? 'إرشادات العميل خطوة بخطوة من جيميل على الكمبيوتر'
        : 'إرشادات ${c.name} · ${c.email}',
    headers: const ['#', 'الخطوة', 'ما تفعله', 'المتوقع'],
    widths: const [0.5, 1.6, 5, 2.4],
    rows: [
      for (var i = 0; i < steps.length; i++)
        ['${i + 1}', steps[i].title, steps[i].body, steps[i].expect],
      for (final x in kClientMailProblems)
        ['؟', bidiIso(x.$1), bidiIso(x.$2), ''],
    ],
    summary: 'لا يطلب المكتب كلمة مرور جيميل الخاصة بك ولا يحفظها. قد تختلف أسماء الأزرار العربية قليلاً حسب لغة جيميل.',
    fileName: c == null ? 'إرشادات ربط البريد' : 'إرشادات ربط البريد ${c.name}',
  );
}

/// خطوات تفعيل بريد الضرائب من حساب المكتب (للمالك): نشر السكريبت الجديد والموافقة على صلاحية جيميل.
List<GuideStep> scriptSteps() => _scriptSteps.map(_iso).toList();

const _scriptSteps = [
  GuideStep(
    'افتح السكريبت من حساب المكتب',
    'من كمبيوتر ادخل script.google.com بحساب جيميل المكتب نفسه الذي نُشر منه سكريبت المزامنة الحالي، وافتح مشروع السكريبت.',
    expect: 'يظهر ملف Code.gs في المحرر.',
  ),
  GuideStep(
    'الصق الكود الجديد',
    'افتح الملف server/Code.gs من مستودع التطبيق على GitHub (زر Raw)، وانسخه كله. في المحرر حدّد كل محتوى Code.gs واحذفه، والصق الجديد، ثم احفظ (Ctrl+S). الكود الجديد يُبقي المزامنة كما هي ويضيف قراءة البريد فقط.',
    expect: 'يظهر أعلى المحرر حفظ المشروع بلا أخطاء.',
  ),
  GuideStep(
    'الموافقة على صلاحية جيميل',
    'من القائمة أعلى المحرر بجوار «تشغيل» (Run) اختر الدالة authorizeMail ثم اضغط «تشغيل». تظهر «يلزم التفويض» (Authorization required) فاضغط «مراجعة الأذونات» (Review permissions) واختر حساب المكتب.',
    expect: 'نافذة جوجل لطلب الإذن.',
  ),
  GuideStep(
    'لو ظهر تحذير جوجل',
    'قد تظهر «لم تتحقق Google من هذا التطبيق» (Google hasn’t verified this app). هذا طبيعي لأن السكريبت خاص بالمكتب وغير منشور للعامة: اضغط «متقدم» (Advanced) ثم «الانتقال إلى …» (Go to …) ثم «سماح» (Allow).',
    expect: 'في سجل التنفيذ أسفل المحرر سطر «تمت الموافقة» وبريد المكتب.',
  ),
  GuideStep(
    'حدّث النشر الحالي',
    'اضغط «نشر» (Deploy) ← «إدارة عمليات النشر» (Manage deployments) ← رمز القلم بجوار النشر الحالي ← من «الإصدار» (Version) اختر «إصدار جديد» (New version) ← «نشر» (Deploy). مهم: عدّل النشر الحالي ولا تنشئ نشراً جديداً، حتى يبقى الرابط الذي يعرفه التطبيق.',
    expect: 'رسالة نجاح النشر، والرابط كما هو.',
  ),
  GuideStep(
    'تأكد من التطبيق',
    'في التطبيق: الخيارات ← بريد الضرائب ← «تحديث».',
    expect:
        'يظهر بريد المكتب في «ربط بريد عميل» وتختفي رسالة «لم يُفعَّل بعد».',
  ),
  GuideStep(
    'عنوان مرسل المنظومة',
    'من «إعدادات البريد» اكتب عنوان مرسل منظومة الضرائب منسوخاً من رسالة حقيقية وصلت لأي عميل، ثم ابدأ ربط العملاء من «ربط بريد عميل».',
  ),
];

class MailScriptGuideScreen extends StatelessWidget {
  const MailScriptGuideScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final steps = scriptSteps();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(
            title: 'تفعيل بريد الضرائب',
            sub: 'مرة واحدة من حساب المكتب على الكمبيوتر',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                NoteBox(
                  icon: 'lock',
                  text: 'الصلاحية الجديدة لقراءة بريد المكتب فقط داخل السكريبت الخاص بالمكتب. التطبيق لا يرسل ولا يحذف أي رسالة، ولا يطلب كلمة مرور أي عميل.',
                  bg: p.chip,
                ),
                const Gap(12),
                for (var i = 0; i < steps.length; i++) ...[
                  _StepCard(n: i + 1, step: steps[i]),
                  const Gap(8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
