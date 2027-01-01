/// 1.34: «دليل مصلحة الضرائب»: روابط المصلحة الرسمية بأقسامها مع البحث، والاتصال.
/// البطاقة تعرض اسم الموقع ووصفه وصورته فقط؛ عنوان الرابط في الخلفية ولا يظهر إلا في شاشة التعديل.
/// يراه كل الأعضاء، والإضافة والتعديل والحذف للمالك ومدير المكتب (الحذف بتأكيد ثم البصمة أو كلمة المرور).
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../data/tax_links.dart';
import '../logic/search.dart';
import '../services/contact.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';

const kTaxGuideTitle = 'دليل مصلحة الضرائب';
const kTaxGuideSub = 'روابط المصلحة الرسمية والاتصال';

/// أكبر حجم لصورة الرابط بعد تصغيرها (تتزامن داخل السجل نفسه).
const kTaxLinkImgMax = 24000;

/// رقم موبايل مصري (يصلح للواتساب)، لا الأرقام المختصرة مثل 16395 ولا الأرضية.
bool isMobileNumber(String n) {
  final d = n.replaceAll(RegExp(r'[^0-9]'), '');
  return RegExp(r'^(20|0)?1[0125][0-9]{8}$').hasMatch(d);
}

/// نافذة الاتصال: الرقم و«سيتم الاتصال»، ثم الاختيار: مكالمة من الهاتف (تفتح شاشة الاتصال والرقم مكتوب)،
/// أو واتساب لأرقام الموبايل فقط، أو نسخ الرقم.
Future<void> callNumberSheet(BuildContext context, String number, {String title = ''}) async {
  final n = number.replaceFirst(RegExp('^tel:'), '').trim();
  final mobile = isMobileNumber(n);
  await showAppSheet<void>(
    context,
    title: 'سيتم الاتصال',
    sub: title.isEmpty ? null : '«$title»',
    children: (c) {
      final p = AppPalette.of(c);
      return [
        Text(
          n,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: txt(FS.num, p.ink, w: FontWeight.w700),
        ),
        const Gap(4),
        Text('اختر طريقة الاتصال', textAlign: TextAlign.center, style: txt(FS.cap, p.mut)),
        const Gap(14),
        PBtn(
          'مكالمة من الهاتف',
          icon: 'phone',
          onTap: () async {
            popSelf(c);
            final ok = await callPhone(n);
            if (!ok && context.mounted) toast(context, 'تعذّر فتح شاشة الاتصال');
          },
        ),
        if (mobile) ...[
          const Gap(8),
          OBtn(
            'واتساب',
            icon: 'wa',
            onTap: () async {
              popSelf(c);
              final ok = await openWhatsApp(n);
              if (!ok && context.mounted) toast(context, 'تعذّر فتح واتساب');
            },
          ),
        ],
        const Gap(8),
        OBtn(
          'نسخ الرقم',
          icon: 'copy',
          onTap: () async {
            popSelf(c);
            await Clipboard.setData(ClipboardData(text: n));
            if (context.mounted) toast(context, 'تم نسخ الرقم');
          },
        ),
        if (!mobile) ...[const Gap(10), Text('واتساب لا يعمل مع الأرقام المختصرة أو الأرضية.', textAlign: TextAlign.center, style: txt(FS.cap, p.mut))],
      ];
    },
  );
}

Future<void> openTaxLink(BuildContext context, String url, {String title = ''}) async {
  if (url.trim().startsWith('tel:')) return callNumberSheet(context, url, title: title);
  final u = Uri.tryParse(url.trim());
  if (u == null || !u.hasScheme) {
    toast(context, 'الرابط غير صحيح');
    return;
  }
  final ok = await launchUrl(u, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'تعذّر فتح الرابط');
}

class TaxGuideScreen extends StatefulWidget {
  const TaxGuideScreen({super.key});
  @override
  State<TaxGuideScreen> createState() => _TaxGuideScreenState();
}

class _TaxGuideScreenState extends State<TaxGuideScreen> {
  String tab = 'الروابط';
  final q = TextEditingController();

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final addLabel = tab == 'الروابط'
        ? 'رابط جديد'
        : tab == 'التطبيقات'
        ? 'تطبيق جديد'
        : 'وسيلة اتصال';
    void add() => editTaxLink(context, contact: tab == 'الاتصال', app: tab == 'التطبيقات');
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: kTaxGuideTitle,
            sub: kTaxGuideSub,
            extra: FilterChips(options: const ['الروابط', 'التطبيقات', 'الاتصال'], selected: tab, onChanged: (t) => setState(() => tab = t)),
            right: [
              if (s.canEditTaxLinks)
                isDesktop ? AddWord(addLabel, key: const Key('add-link'), onTap: add) : HBtn(icon: 'plus', label: addLabel, onTap: add),
            ],
          ),
          Expanded(
            child: SwipeSections(
              tabs: const ['الروابط', 'التطبيقات', 'الاتصال'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
              builder: (c, t) => t == 'الروابط' ? _links(c, s, p) : _Group(group: t == 'التطبيقات' ? kTaxAppsGroup : kTaxContactGroup),
            ),
          ),
        ],
      ),
    );
  }

  Widget _links(BuildContext c, AppState s, AppPalette p) {
    final text = q.text.trim();
    // البحث بالاسم والوصف والقسم فقط، لا بعنوان الرابط.
    final list = s.taxLinks
        .where((l) => kTaxLinkGroups.contains(l.group))
        .where((l) => text.isEmpty || textMatches(l.title, text) || textMatches(l.desc, text) || textMatches(l.group, text) || textMatches(l.caption, text))
        .toList();
    return SearchScope(query: text, section: 'taxguide', child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        BodySearch(section: 'taxguide', controller: q, hint: 'ابحث باسم الموقع أو وصفه', onChanged: (_) => setState(() {})),
        const Gap(6),
        if (list.isEmpty) EmptyState(text: text.isEmpty ? 'لا توجد روابط' : 'لا توجد روابط مطابقة', icon: 'link'),
        for (final g in kTaxLinkGroups) ...[
          if (list.any((l) => l.group == g)) ...[
            const Gap(10),
            SectionTitle(g, size: FS.data),
            const Gap(8),
            for (final l in list.where((l) => l.group == g)) ...[TaxLinkTile(link: l), const Gap(8)],
          ],
        ],
      ],
    ));
  }
}

/// صورة الرابط: صورة من الهاتف، أو شعار المصلحة، أو رمز ملون.
class TaxLinkBadge extends StatelessWidget {
  const TaxLinkBadge({super.key, required this.icon, this.img = '', this.size = 46, this.caption = ''});
  final String icon;
  final String img;
  final double size;

  /// كلمة صغيرة تحت الرمز تميّز المنظومة («فاتورة»، «إيصال»، «القديمة»).
  final String caption;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final r = BorderRadius.circular(size * 0.28);
    if (img.isNotEmpty) {
      try {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: r,
            border: Border.all(color: p.line),
            color: Colors.white,
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(base64Decode(img), fit: BoxFit.cover, gaplessPlayback: true),
        );
      } catch (_) {}
    }
    if (icon.startsWith(kTaxAssetPrefix)) {
      // أيقونة التطبيق الأصلية، بلا كلمة تحتها.
      // خلفية بيضاء موحدة بإطار رفيع يُظهرها في كل المظاهر.
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: r,
          color: Colors.white,
          border: Border.all(color: const Color(0xFFD9DEE6)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/images/apps/${icon.substring(kTaxAssetPrefix.length)}.png',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => TaxLinkBadge(icon: 'link', size: size),
        ),
      );
    }
    final d = kTaxLinkIcons[icon] ?? kTaxLinkIcons['link']!;
    final c = Color(d.$2);
    if (icon == 'eta') {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.06),
        decoration: BoxDecoration(
          borderRadius: r,
          color: Colors.white,
          border: Border.all(color: c.withValues(alpha: 0.25)),
        ),
        child: Image.asset('assets/images/eta_portal_logo.png', fit: BoxFit.contain),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [c.withValues(alpha: 0.20), c.withValues(alpha: 0.08)]),
        border: Border.all(color: c.withValues(alpha: 0.30)),
      ),
      alignment: Alignment.center,
      child: caption.isEmpty
          ? AppIcon(d.$1, color: c, size: size * 0.46)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(d.$1, color: c, size: size * 0.40),
                SizedBox(height: size * 0.04),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: size * 0.06),
                  // الكلمة تصغر لتسع المربع ولا تُقص.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      caption,
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: size * 0.19, height: 1.1, fontWeight: FontWeight.w700, color: c),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// بطاقة الرابط: الاسم والوصف يميناً والصورة يساراً، والضغط يفتح الموقع.
class TaxLinkTile extends StatelessWidget {
  const TaxLinkTile({super.key, required this.link, this.caption, this.badgeSize = 56});
  final TaxLink link;

  /// للعينات فقط: كلمة غير كلمة الرابط.
  final String? caption;
  final double badgeSize;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final tel = link.url.startsWith('tel:');
    final fix = !s.canChangeTaxLink(link) && s.canFixTaxLinkUrl(link);
    return AppCard(
      // الأرقام: زر «اتصال» وحده يتصل، والبطاقة نفسها للعرض فقط.
      onTap: tel ? null : () => openTaxLink(context, link.url, title: link.title),
      // الأرقام: الأزرار بارتفاع الاسم والوصف، فيبدأ العنوان مع أعلاها وينتهي الوصف مع أسفلها.
      child: _maybeIntrinsic(
        tel,
        Row(
          crossAxisAlignment: tel ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HiText(link.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                  if (link.desc.isNotEmpty) ...[const Gap(3), HiText(link.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(FS.cap, p.mut, height: 1.5))],
                  if (link.group == kTaxAppsGroup) ...[
                    if (link.appType.isNotEmpty) ...[const Gap(2), Text('(تطبيق ${link.appType})', style: txt(FS.cap, link.appType == kAppOfficial ? p.gold : p.mut, w: FontWeight.w600))],
                    const Gap(4),
                    Row(
                      children: [
                        AppIcon('download', color: p.gold, size: 15),
                        const Gap(4),
                        Text('اضغط لتحميل التطبيق', style: txt(FS.cap, p.gold, w: FontWeight.w600)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Gap(10),
            if (tel)
              _CallBtn(
                key: Key('call-${link.id}'),
                onTap: () => callNumberSheet(context, link.url, title: link.title),
              )
            else
              TaxLinkBadge(icon: link.icon, img: link.img, caption: caption ?? link.caption, size: badgeSize),
            // ما أضافه المكتب يتعدّل ويتحذف؛ والأساسي ثابت، والمالك وحده يصحّح رابطه.
            if (s.canChangeTaxLink(link)) ...[
              const Gap(4),
              CardOptionsBtn(
                title: link.title,
                actions: () => [
                  MenuAction('edit', 'تعديل الرابط', '', () => editTaxLink(context, link: link, contact: link.group == kTaxContactGroup, app: link.group == kTaxAppsGroup)),
                  MenuAction('trash', 'حذف الرابط', '', () => deleteTaxLinkFlow(context, link), danger: true),
                ],
              ),
            ] else if (fix) ...[
              const Gap(4),
              CardOptionsBtn(
                title: link.title,
                actions: () => [
                  MenuAction('edit', link.group == kTaxContactGroup ? 'تصحيح الرقم أو العنوان' : 'تصحيح الرابط', '', () => fixTaxLinkUrlFlow(context, link)),
                  if (link.url != s.originalTaxLinkUrl(link.id)) MenuAction('refresh', 'استعادة الأصلي', '', () => restoreTaxLinkUrlFlow(context, link)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget _maybeIntrinsic(bool on, Widget child) => on ? IntrinsicHeight(child: child) : child;

/// زر الاتصال في بطاقة الرقم مكان الرمز: السماعة وتحتها «اتصال»، بلون التفاعل في المظهر
/// (البيج، أو الأخضر في «أزرق وأخضر»)، وبارتفاع «خيارات».
class _CallBtn extends StatelessWidget {
  const _CallBtn({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      label: 'اتصال',
      child: Material(
        color: p.golds,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.gold.withValues(alpha: 0.55)),
        ),
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: SizedBox(
              width: 56,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon('phone', color: p.goldt, size: 20),
                  const Gap(3),
                  Text('اتصال', style: txt(FS.meta, p.goldt, w: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _plainTarget(String u) => u.replaceFirst(RegExp('^(tel|mailto):'), '');

/// رقم ← tel:، وبريد ← mailto: (لوسائل الاتصال)، وإلا رابط https.
String? taxLinkTarget(String v, {bool contact = false}) {
  v = v.trim();
  if (contact && RegExp(r'^[0-9+ ]{3,15}$').hasMatch(v)) return 'tel:${v.replaceAll(' ', '')}';
  if (contact && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'mailto:$v';
  final uri = Uri.tryParse(v);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) return null;
  return v;
}

/// الأساسي: المالك وحده يصحّح رابطه (أو رقمه) لو تغيّر عند المصلحة، بتأكيد البصمة أو كلمة المرور.
/// الاسم والوصف والأيقونة والتصنيف ثابتة لأنها من أساسيات التطبيق.
Future<void> fixTaxLinkUrlFlow(BuildContext context, TaxLink link) async {
  final s = context.read<AppState>();
  if (!s.canFixTaxLinkUrl(link)) return;
  final contact = link.group == kTaxContactGroup;
  final orig = s.originalTaxLinkUrl(link.id);
  final u = TextEditingController(text: _plainTarget(link.url));
  String? e;
  final ok = await showAppSheet<bool>(
    context,
    title: contact ? 'تصحيح الرقم أو العنوان' : 'تصحيح الرابط',
    sub: '«${link.title}»',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AppIcon('lock', color: p.mut, size: 15),
                  const Gap(6),
                  Expanded(
                    child: Text(
                      'هذا من أساسيات التطبيق: لا يُحذف، والاسم والوصف والأيقونة ثابتة. يُصحَّح ${contact ? 'الرقم أو العنوان' : 'الرابط'} فقط لو تغيّر عند المصلحة، ويظهر التصحيح لكل الأعضاء.',
                      style: txt(FS.cap, p.mut, height: 1.6),
                    ),
                  ),
                ],
              ),
              const Gap(12),
              AppField(label: contact ? 'الرقم أو البريد أو الرابط' : 'الرابط', controller: u, error: e, required: true, ltr: true, keyboard: TextInputType.url),
              const Gap(6),
              Row(
                children: [
                  Text('الأصلي: ', style: txt(FS.cap, p.mut)),
                  Flexible(
                    child: Text(_plainTarget(orig), textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: txt(FS.cap, p.mut)),
                  ),
                ],
              ),
              const Gap(14),
              PBtn(
                'حفظ',
                icon: 'check',
                onTap: () {
                  set(() => e = taxLinkTarget(u.text, contact: contact) == null ? (contact ? 'اكتب رقماً أو بريداً أو رابطاً يبدأ بـ https://' : 'اكتب رابطاً يبدأ بـ https://') : null);
                  if (e == null) popSelf(c, true);
                },
              ),
            ],
          );
        },
      ),
    ],
  );
  if (ok != true || !context.mounted) return;
  final target = taxLinkTarget(u.text, contact: contact)!;
  if (target == link.url) return;
  if (!await verifyIdentity(context, reason: 'تصحيح «${link.title}»', note: 'يظهر التصحيح لكل أعضاء المكتب')) return;
  await s.fixTaxLinkUrl(link.id, target);
}

/// استعادة الرابط الأصلي للأساسي بعد تصحيحه.
Future<void> restoreTaxLinkUrlFlow(BuildContext context, TaxLink link) async {
  final s = context.read<AppState>();
  if (!s.canFixTaxLinkUrl(link)) return;
  if (!await confirm(context, 'استعادة الأصلي؟', '«${link.title}» يرجع لرابطه الأصلي عند كل أعضاء المكتب.', yes: 'استعادة')) return;
  if (!context.mounted) return;
  if (!await verifyIdentity(context, reason: 'استعادة «${link.title}»', note: 'يرجع للأصلي عند كل الأعضاء')) return;
  await s.fixTaxLinkUrl(link.id, '');
}

Future<void> deleteTaxLinkFlow(BuildContext context, TaxLink link) async {
  final s = context.read<AppState>();
  final used = link.system ? s.vaultAccountsUsing(link.id) : 0;
  final ok = await confirmSecureDelete(
    context,
    title: 'حذف الرابط؟',
    body:
        '«${link.title}» يُحذف من دليل مصلحة الضرائب عند كل أعضاء المكتب.'
        '${used > 0 ? '\n\nهذه المنظومة مربوطة بـ$used ${used == 1
                  ? 'حساب'
                  : used == 2
                  ? 'حسابين'
                  : used <= 10
                  ? 'حسابات'
                  : 'حساباً'} في مدير الحسابات. تبقى الحسابات كما هي باسم المنظومة، لكن بلا رابط للوصول إليها.' : ''}',
    yes: 'حذف',
    note: 'يُحذف من دليل مصلحة الضرائب عند كل الأعضاء',
    undo: 'لا: يُضاف من جديد فقط',
  );
  if (ok) await s.deleteTaxLink(link);
}

/// إضافة رابط أو تعديله: الاسم، والرابط (يظهر هنا فقط)، والوصف، والقسم، والصورة أو الرمز.
/// [system]: منظومة جديدة من شاشة الحساب، تُضاف في قسم «الدخول» وتظهر في اختيار المنظومات. يرجع معرّفها.
Future<String?> editTaxLink(BuildContext context, {TaxLink? link, bool contact = false, bool system = false, bool app = false}) async {
  final s = context.read<AppState>();
  if (link != null && s.isBuiltInTaxLink(link.id)) {
    await fixTaxLinkUrlFlow(context, link);
    return null;
  }
  if (!(s.canEditTaxLinks || (system && link == null && s.canAddVaultSystem))) return null;
  var isSystem = system || (link?.system ?? false);
  String plain(String u) => u.replaceFirst(RegExp('^(tel|mailto):'), '');
  final t = TextEditingController(text: link?.title);
  final u = TextEditingController(text: link == null ? (contact ? '' : 'https://') : plain(link.url));
  final d = TextEditingController(text: link?.desc);
  final cap = TextEditingController(text: link?.caption);
  var group = contact
      ? kTaxContactGroup
      : app
      ? kTaxAppsGroup
      : (link?.group ?? kTaxLinkGroups.first);
  var icon = link?.icon ?? (contact ? 'phone' : 'link');
  var appType = link?.appType.isNotEmpty == true ? link!.appType : kAppOfficial;
  var img = link?.img ?? '';

  /// للاتصال: رقم ← tel:، وبريد ← mailto:، وإلا رابط https.
  String? target(String v) {
    v = v.trim();
    if (contact && RegExp(r'^[0-9+ ]{3,15}$').hasMatch(v)) return 'tel:${v.replaceAll(' ', '')}';
    if (contact && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'mailto:$v';
    final uri = Uri.tryParse(v);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) return null;
    return v;
  }

  String? e1, e2;
  final ok = await showAppSheet<bool>(
    context,
    title: system
        ? 'منظومة جديدة'
        : app
        ? (link == null ? 'تطبيق جديد' : 'تعديل التطبيق')
        : link == null
        ? (contact ? 'وسيلة اتصال جديدة' : 'رابط جديد')
        : (contact ? 'تعديل وسيلة الاتصال' : 'تعديل الرابط'),
    sub: system ? 'تُضاف لدليل مصلحة الضرائب في قسم «الدخول»، وتظهر لكل الحسابات' : null,
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(
                label: contact
                    ? 'الاسم'
                    : system
                    ? 'اسم المنظومة'
                    : app
                    ? 'اسم التطبيق'
                    : 'اسم الموقع',
                controller: t,
                error: e1,
                required: true,
                placeholder: contact
                    ? 'مثلاً: الخط الساخن 16395'
                    : app
                    ? 'مثلاً: الفاتورة الإلكترونية'
                    : 'مثلاً: بوابة الممول',
              ),
              const Gap(10),
              AppField(
                label: contact
                    ? 'الرقم أو البريد أو الرابط'
                    : app
                    ? 'رابط التحميل (Google Play)'
                    : 'الرابط',
                controller: u,
                error: e2,
                mic: false,
                ltr: true,
                required: true,
                keyboard: contact ? TextInputType.text : TextInputType.url,
              ),
              const Gap(4),
              Text(
                contact
                    ? 'الضغط على البطاقة يتصل بالرقم أو يفتح البريد أو الرابط.'
                    : app
                    ? 'الرابط لا يظهر؛ يظهر «اضغط لتحميل التطبيق» تحت اسمه.'
                    : 'الرابط لا يظهر في القائمة؛ يظهر اسم الموقع فقط.',
                style: txt(FS.cap, p.mut),
              ),
              const Gap(10),
              AppField(label: 'الوصف', controller: d, multiline: true, minLines: 2),
              if (app) ...[
                const Gap(12),
                Text('التصنيف', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
                const Gap(6),
                FilterChips(
                  key: const Key('app-type'),
                  options: const ['تطبيق رسمي', 'تطبيق مساعد'],
                  selected: 'تطبيق $appType',
                  onHeader: false,
                  onChanged: (v) => set(() => appType = v.replaceFirst('تطبيق ', '')),
                ),
              ],
              if (!contact && !system && !app) ...[
                const Gap(12),
                Text('القسم', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
                const Gap(6),
                FilterChips(
                  options: kTaxLinkGroups,
                  selected: group,
                  onHeader: false,
                  onChanged: (g) => set(() {
                    group = g;
                    if (g != kTaxLinkGroups.first) isSystem = false;
                  }),
                ),
                if (group == kTaxLinkGroups.first) ...[
                  const Gap(8),
                  Row(
                    children: [
                      Expanded(child: Text('منظومة تُختار عند إضافة حسابات الممولين', style: txt(FS.meta, p.ink))),
                      Switch(key: const Key('tax-system-switch'), value: isSystem, onChanged: (v) => set(() => isSystem = v)),
                    ],
                  ),
                ],
              ],
              const Gap(12),
              Text('الصورة أو الرمز', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
              const Gap(8),
              Row(
                children: [
                  TaxLinkBadge(icon: icon, img: img, size: 56, caption: icon == 'eta' || icon.startsWith(kTaxAssetPrefix) ? '' : cap.text.trim()),
                  const Gap(12),
                  Expanded(
                    child: OBtn(
                      'صورة من الهاتف',
                      icon: 'image',
                      onTap: () async {
                        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 160, maxHeight: 160, imageQuality: 80);
                        if (x == null) return;
                        final b = await x.readAsBytes();
                        if (b.length > kTaxLinkImgMax) {
                          if (c.mounted) toast(c, 'الصورة كبيرة؛ اختر صورة أصغر');
                          return;
                        }
                        set(() => img = base64Encode(b));
                      },
                    ),
                  ),
                ],
              ),
              if (img.isNotEmpty) ...[const Gap(6), LinkText('إزالة الصورة واستخدام رمز', icon: 'x', onTap: () => set(() => img = ''))],
              const Gap(10),
              AppField(label: 'كلمة تحت الرمز (اختيارية)', controller: cap, maxLength: 12, placeholder: 'مثلاً: فاتورة', onChanged: (_) => set(() {})),
              const Gap(10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in kTaxLinkIcons.keys)
                    MouseRegion(cursor: SystemMouseCursors.click, child: Tap(
                      key: Key('taxicon-$k'),
                      onTap: () => set(() {
                        icon = k;
                        img = '';
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: img.isEmpty && icon == k ? p.gold : Colors.transparent, width: 2),
                        ),
                        child: TaxLinkBadge(icon: k, size: 40),
                      ),
                    )),
                ],
              ),
              const Gap(14),
              PBtn(
                'حفظ',
                icon: 'check',
                onTap: () {
                  set(() {
                    e1 = t.text.trim().isEmpty ? (contact ? 'اكتب الاسم' : 'اكتب اسم الموقع') : null;
                    e2 = target(u.text) == null ? (contact ? 'اكتب رقماً أو بريداً أو رابطاً يبدأ بـ https://' : 'اكتب رابطاً يبدأ بـ https://') : null;
                  });
                  if (e1 == null && e2 == null) popSelf(c, true);
                },
              ),
            ],
          );
        },
      ),
    ],
  );
  if (ok != true) return null;
  final l = (link?.copy() ?? TaxLink(id: newId()))
    ..title = t.text.trim()
    ..url = target(u.text)!
    ..desc = d.text.trim()
    ..caption = cap.text.trim()
    ..group = system ? kTaxLinkGroups.first : group
    ..system = !contact && !app && (system || (isSystem && group == kTaxLinkGroups.first))
    ..appType = app ? appType : ''
    ..icon = icon
    ..img = img;
  return await s.saveTaxLink(l) ? l.id : null;
}

/// «التطبيقات» و«الاتصال»: بنفس أسلوب الروابط (يضيفها ويعدّلها المالك ومدير المكتب).
class _Group extends StatelessWidget {
  const _Group({required this.group});
  final String group;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.taxLinks.where((l) => l.group == group).toList();
    final apps = group == kTaxAppsGroup;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (list.isEmpty) EmptyState(text: apps ? 'لا توجد تطبيقات' : 'لا توجد وسائل اتصال', icon: apps ? 'download' : 'phone'),
        for (final l in list) ...[TaxLinkTile(key: Key('tax-${l.id}'), link: l), const Gap(8)],
      ],
    );
  }
}
