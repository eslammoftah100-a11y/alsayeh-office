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
              options: const ['الروابط', 'الاتصال'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
            ),
            right: [
              if (s.canEditTaxLinks && tab == 'الروابط')
                HBtn(icon: 'plus', label: 'رابط جديد', onTap: () => editTaxLink(context)),
            ],
          ),
          Expanded(
            child: SwipeSections(
              tabs: const ['الروابط', 'الاتصال'],
              selected: tab,
              onChanged: (t) => setState(() => tab = t),
              builder: (c, t) => t == 'الروابط' ? _links(c, s, p) : const _Contact(),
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
        .where((l) => text.isEmpty || textMatches(l.title, text) || textMatches(l.desc, text) || textMatches(l.group, text))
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
  const TaxLinkTile({super.key, required this.link, this.caption = '', this.badgeSize = 46});
  final TaxLink link;
  final String caption;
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
              ],
            ),
          ),
          const Gap(10),
          TaxLinkBadge(icon: link.icon, img: link.img, caption: caption, size: badgeSize),
          if (s.canEditTaxLinks) ...[
            const Gap(8),
            CardOptionsBtn(
              title: link.title,
              actions: () => [
                MenuAction('edit', 'تعديل الرابط', '', () => editTaxLink(context, link: link)),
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
  final ok = await confirmSecureDelete(
    context,
    title: 'حذف الرابط؟',
    body: '«${link.title}» يُحذف من دليل مصلحة الضرائب عند كل أعضاء المكتب.',
    yes: 'حذف',
    note: 'يُحذف من دليل مصلحة الضرائب عند كل الأعضاء',
  );
  if (ok) await s.deleteTaxLink(link);
}

/// إضافة رابط أو تعديله: الاسم، والرابط (يظهر هنا فقط)، والوصف، والقسم، والصورة أو الرمز.
Future<void> editTaxLink(BuildContext context, {TaxLink? link}) async {
  final s = context.read<AppState>();
  if (!s.canEditTaxLinks) return;
  final t = TextEditingController(text: link?.title);
  final u = TextEditingController(text: link?.url ?? 'https://');
  final d = TextEditingController(text: link?.desc);
  var group = link?.group ?? kTaxLinkGroups.first;
  var icon = link?.icon ?? 'link';
  var img = link?.img ?? '';
  String? e1, e2;
  final ok = await showAppSheet<bool>(
    context,
    title: link == null ? 'رابط جديد' : 'تعديل الرابط',
    children: (c) => [
      StatefulBuilder(
        builder: (c, set) {
          final p = AppPalette.of(c);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppField(label: 'اسم الموقع', controller: t, error: e1, required: true, placeholder: 'مثلاً: بوابة الممول'),
              const Gap(10),
              AppField(label: 'الرابط', controller: u, error: e2, mic: false, ltr: true, required: true, keyboard: TextInputType.url),
              const Gap(4),
              Text('الرابط لا يظهر في القائمة؛ يظهر اسم الموقع فقط.', style: txt(FS.cap, p.mut)),
              const Gap(10),
              AppField(label: 'الوصف', controller: d, multiline: true, minLines: 2),
              const Gap(12),
              Text('القسم', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
              const Gap(6),
              FilterChips(options: kTaxLinkGroups, selected: group, onHeader: false, onChanged: (g) => set(() => group = g)),
              const Gap(12),
              Text('الصورة أو الرمز', style: txt(FS.meta, p.mut, w: FontWeight.w600)),
              const Gap(8),
              Row(
                children: [
                  TaxLinkBadge(icon: icon, img: img, size: 54),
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
                final uri = Uri.tryParse(u.text.trim());
                set(() {
                  e1 = t.text.trim().isEmpty ? 'اكتب اسم الموقع' : null;
                  e2 = uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty ? 'اكتب رابطاً يبدأ بـ https://' : null;
                });
                if (e1 == null && e2 == null) popSelf(c, true);
              }),
            ],
          );
        },
      ),
    ],
  );
  if (ok != true) return;
  final l = (link?.copy() ?? TaxLink(id: newId()))
    ..title = t.text.trim()
    ..url = u.text.trim()
    ..desc = d.text.trim()
    ..group = group
    ..icon = icon
    ..img = img;
  await s.saveTaxLink(l);
}

/// الاتصال بالمصلحة: الخط الساخن والشكاوى وصفحة «اتصل بنا» (من صفحة المصلحة الرسمية).
class _Contact extends StatelessWidget {
  const _Contact();
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget item(String icon, String title, String desc, VoidCallback onTap, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        key: key,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: txt(FS.data, p.ink, w: FontWeight.w600)),
                  const Gap(3),
                  Text(desc, style: txt(FS.cap, p.mut, height: 1.5)),
                ],
              ),
            ),
            const Gap(8),
            TaxLinkBadge(icon: icon),
          ],
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        item('phone', 'الخط الساخن $kTaxHotline', 'مركز الاتصالات المتكامل لمصلحة الضرائب. اضغط للاتصال.',
            () => launchUrl(Uri(scheme: 'tel', path: kTaxHotline)), key: const Key('tax-hotline')),
        item('law', 'تسجيل شكوى على منظومة التحفيز', 'بوابة شكاوى المصلحة الخاصة بمنظومة التحفيز.',
            () => openTaxLink(context, kTaxComplaintUrl)),
        item('eta', 'صفحة «اتصل بنا»', 'كل وسائل التواصل مع المصلحة وروابط الشكاوى على موقعها.',
            () => openTaxLink(context, kTaxContactUrl)),
      ],
    );
  }
}
