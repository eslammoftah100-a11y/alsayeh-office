import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';

const kAppVersion = '0.1.1';
const kWhatsNew = ['ملف جديد بكل بيانات الملف الضريبي وأنواع الضريبة', 'قسم أحكام المحاكم بعد قرارات اللجان، ومدد طعن قابلة للتعديل', 'صفحة العميل لبياناته وملفاته فقط، ورقم الملف بأربع خانات', 'إجراءات سريعة أعلى الرئيسية مع شريط مصغّر عند النزول'];
const kOfficeBrief = 'مكتب متخصص في المنازعات والطعون الضريبية، والتحصيل والحجز، والاستشارات الضريبية والقانونية، بخبرة 26 سنة في الدخل والقيمة المضافة.';

/// أول فتح: نبذة وأهم التحديثات وأعضاء المكتب.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final team = s.activeMembers.take(4).toList();
    Widget section(String title, Widget child, {Widget? trailing}) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.ch, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(title, style: head(FS.sub, p.gold))), if (trailing != null) trailing]),
            const Gap(8),
            child,
          ]),
        );
    return Scaffold(
      backgroundColor: p.deep,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 10), children: [
          const Center(child: LogoPanel(width: 124)),
          const Gap(10),
          Center(child: Text('أهلاً بك في تطبيق السايح', style: head(FS.title + 2, p.onch, w: FontWeight.w700))),
          const Gap(16),
          section('نبذة عن المكتب', Text(kOfficeBrief, style: txt(FS.body, p.onch, height: 1.7))),
          const Gap(16),
          section(
            'أهم التحديثات',
            Column(children: [
              for (final t in kWhatsNew)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.only(top: 3), child: AppIcon('check', color: p.gold, size: 16, weight: 2.2)), const Gap(8), Expanded(child: Text(t, style: txt(FS.body, p.onch, height: 1.6)))]),
                ),
            ]),
            trailing: Text('الإصدار $kAppVersion', style: txt(FS.cap, p.onch2)),
          ),
          const Gap(16),
          Text('أعضاء المكتب', style: head(FS.sub, p.gold)),
          const Gap(10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final m in team)
              SizedBox(
                width: 72,
                child: Column(children: [
                  Avatar(text: m.initial, photo: m.photoPath, size: 48, borderColor: m.role == Role.owner ? p.gold : p.chl),
                  const Gap(4),
                  Text(m.name, textAlign: TextAlign.center, maxLines: 2, style: txt(FS.cap, p.onch)),
                  Text(m.job, style: txt(10, p.onch2)),
                ]),
              ),
          ]),
          const Gap(20),
          GoldBtn('ابدأ', onTap: () => context.read<AppState>().markFirstOpenDone()),
          const FooterCredit(),
        ]),
      ),
    );
  }
}
