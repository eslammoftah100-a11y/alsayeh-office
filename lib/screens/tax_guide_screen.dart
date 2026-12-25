/// 1.34: «دليل مصلحة الضرائب»: روابط المصلحة الرسمية بأقسامها مع البحث، والاتصال.
/// البطاقة تعرض اسم الموقع ووصفه وصورته فقط؛ عنوان الرابط في الخلفية ولا يظهر إلا في شاشة التعديل.
/// يراه كل الأعضاء، والإضافة والتعديل والحذف للمالك ومدير المكتب (الحذف بتأكيد ثم البصمة أو كلمة المرور).
library;

import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/tax_links.dart';
import '../logic/search.dart';
import '../state/app_state.dart';
import '../widgets/nav.dart';
import '../widgets/secure_delete.dart';
import '../widgets/ui.dart';

const kTaxGuideTitle = 'دليل مصلحة الضرائب';
const kTaxGuideSub = 'روابط المصلحة الرسمية والاتصال';

/// أكبر حجم لصورة الرابط بعد تصغيرها (تتزامن داخل السجل نفسه).
const kTaxLinkImgMax = 24000;

Future<void> openTaxLink(BuildContext context, String url) async {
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
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: kTaxGuideTitle,
            sub: kTaxGuideSub,
            extra: FilterChips(
              options: const ['الروابط', 'التطبيقات', 'الاتصال'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
            ),
            right: [
              if (s.canEditTaxLinks)
                HBtn(
                  icon: 'plus',
                  label: tab == 'الروابط' ? 'رابط جديد' : tab == 'التطبيقات' ? 'تطبيق جديد' : 'وسيلة اتصال',
                  onTap: () => editTaxLink(context, contact: tab == 'الاتصال', app: tab == 'التطبيقات'),
                ),
            ],
          ),
          Expanded(
            child: SwipeSections(
              tabs: const ['الروابط', 'التطبيقات', 'الاتصال'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
              builder: (c, t) => t == 'الروابط'
                  ? _links(c, s, p)
                  : _Group(group: t == 'التطبيقات' ? kTaxAppsGroup : kTaxContactGroup),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        BodySearch(
          controller: q,
          hint: 'ابحث باسم الموقع أو وصفه',
          onChanged: (_) => setState(() {}),
        ),
        const Gap(6),
        if (list.isEmpty)
          EmptyState(text: text.isEmpty ? 'لا توجد روابط' : 'لا توجد روابط مطابقة', icon: 'link'),
        for (final g in kTaxLinkGroups) ...[
          if (list.any((l) => l.group == g)) ...[
            const Gap(10),
            SectionTitle(g, size: FS.data),
            const Gap(8),
            for (final l in list.where((l) => l.group == g)) ...[TaxLinkTile(link: l), const Gap(8)],
          ],
        ],
      ],
    );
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
          decoration: BoxDecoration(borderRadius: r, border: Border.all(color: p.line), color: Colors.white),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(base64Decode(img), fit: BoxFit.cover, gaplessPlayback: true),
        );
      } catch (_) {}
    }
    final d = kTaxLinkIcons[icon] ?? kTaxLinkIcons['link']!;
    final c = Color(d.$2);
    if (icon == 'eta') {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.06),
        decoration: BoxDecoration(borderRadius: r, color: Colors.white, border: Border.all(color: c.withValues(alpha: 0.25))),
        child: Image.asset('assets/images/eta_portal_logo.png', fit: BoxFit.contain),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.withValues(alpha: 0.20), c.withValues(alpha: 0.08)],
        ),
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
                    child: Text(caption, maxLines: 1, style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: size * 0.19, height: 1.1, fontWeight: FontWeight.w700, color: c)),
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
    return AppCard(
      onTap: () => openTaxLink(context, link.url),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(link.title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                if (link.desc.isNotEmpty) ...[
                  const Gap(3),
                  Text(link.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: txt(FS.cap, p.mut, height: 1.5)),
                ],
                if (link.group == kTaxAppsGroup) ...[
                  if (link.appType.isNotEmpty) ...[
                    const Gap(2),
                    Text('(تطبيق ${link.appType})', style: txt(FS.cap, link.appType == kAppOfficial ? p.gold : p.mut, w: FontWeight.w600)),
                  ],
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
          TaxLinkBadge(icon: link.icon, img: link.img, caption: caption ?? link.caption, size: badgeSize),
          if (s.canEditTaxLinks) ...[
            const Gap(8),
            CardOptionsBtn(
              title: link.title,
              actions: () => [
                MenuAction('edit', 'تعديل الرابط', '', () => editTaxLink(context, link: link, contact: link.group == kTaxContactGroup, app: link.group == kTaxAppsGroup)),
                MenuAction('trash', 'حذف الرابط', '', () => deleteTaxLinkFlow(context, link), danger: true),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> deleteTaxLinkFlow(BuildContext context, TaxLink link) async {
  final s = context.read<AppState>();
  final used = link.system ? s.vaultAccountsUsing(link.id) : 0;
  final ok = await confirmSecureDelete(
    context,
    title: 'حذف الرابط؟',
    body: '«${link.title}» يُحذف من دليل مصلحة الضرائب عند كل أعضاء المكتب.'
        '${used > 0 ? '\n\nهذه المنظومة مربوطة بـ$used ${used == 1 ? 'حساب' : used == 2 ? 'حسابين' : used <= 10 ? 'حسابات' : 'حساباً'} في مدير الحسابات. تبقى الحسابات كما هي باسم المنظومة، لكن بلا رابط للوصول إليها.' : ''}',
    yes: 'حذف',
    note: 'يُحذف من دليل مصلحة الضرائب عند كل الأعضاء',
  );
  if (ok) await s.deleteTaxLink(link);
}

/// إضافة رابط أو تعديله: الاسم، والرابط (يظهر هنا فقط)، والوصف، والقسم، والصورة أو الرمز.
/// [system]: منظومة جديدة من شاشة الحساب، تُضاف في قسم «الدخول» وتظهر في اختيار المنظومات. يرجع معرّفها.
Future<String?> editTaxLink(BuildContext context, {TaxLink? link, bool contact = false, bool system = false, bool app = false}) async {
  final s = context.read<AppState>();
  if (!(s.canEditTaxLinks || (system && link == null && s.canAddVaultSystem))) return null;
  var isSystem = system || (link?.system ?? false);
  String plain(String u) => u.replaceFirst(RegExp('^(tel|mailto):'), '');
  final t = TextEditingController(text: link?.title);
  final u = TextEditingController(text: link == null ? (contact ? '' : 'https://') : plain(link.url));
  final d = TextEditingController(text: link?.desc);
  final cap = TextEditingController(text: link?.caption);
  var group = contact ? kTaxContactGroup : app ? kTaxAppsGroup : (link?.group ?? kTaxLinkGroups.first);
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
                label: contact ? 'الاسم' : system ? 'اسم المنظومة' : app ? 'اسم التطبيق' : 'اسم الموقع',
                controller: t,
                error: e1,
                required: true,
                placeholder: contact ? 'مثلاً: الخط الساخن 16395' : app ? 'مثلاً: الفاتورة الإلكترونية' : 'مثلاً: بوابة الممول',
              ),
              const Gap(10),
              AppField(
                label: contact ? 'الرقم أو البريد أو الرابط' : app ? 'رابط التحميل (Google Play)' : 'الرابط',
                controller: u,
                error: e2,
                mic: false,
                ltr: true,
                required: true,
                keyboard: contact ? TextInputType.text : TextInputType.url,
              ),
              const Gap(4),
              Text(
                contact ? 'الضغط على البطاقة يتصل بالرقم أو يفتح البريد أو الرابط.' : app ? 'الرابط لا يظهر؛ يظهر «اضغط لتحميل التطبيق» تحت اسمه.' : 'الرابط لا يظهر في القائمة؛ يظهر اسم الموقع فقط.',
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
                  TaxLinkBadge(icon: icon, img: img, size: 56, caption: icon == 'eta' ? '' : cap.text.trim()),
                  const Gap(12),
                  Expanded(
                    child: OBtn('صورة من الهاتف', icon: 'image', onTap: () async {
                      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 160, maxHeight: 160, imageQuality: 80);
                      if (x == null) return;
                      final b = await x.readAsBytes();
                      if (b.length > kTaxLinkImgMax) {
                        if (c.mounted) toast(c, 'الصورة كبيرة؛ اختر صورة أصغر');
                        return;
                      }
                      set(() => img = base64Encode(b));
                    }),
                  ),
                ],
              ),
              if (img.isNotEmpty) ...[
                const Gap(6),
                LinkText('إزالة الصورة واستخدام رمز', icon: 'x', onTap: () => set(() => img = '')),
              ],
              const Gap(10),
              AppField(
                label: 'كلمة تحت الرمز (اختيارية)',
                controller: cap,
                maxLength: 12,
                placeholder: 'مثلاً: فاتورة',
                onChanged: (_) => set(() {}),
              ),
              const Gap(10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in kTaxLinkIcons.keys)
                    GestureDetector(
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
                    ),
                ],
              ),
              const Gap(14),
              PBtn('حفظ', icon: 'check', onTap: () {
                set(() {
                  e1 = t.text.trim().isEmpty ? (contact ? 'اكتب الاسم' : 'اكتب اسم الموقع') : null;
                  e2 = target(u.text) == null ? (contact ? 'اكتب رقماً أو بريداً أو رابطاً يبدأ بـ https://' : 'اكتب رابطاً يبدأ بـ https://') : null;
                });
                if (e1 == null && e2 == null) popSelf(c, true);
              }),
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
