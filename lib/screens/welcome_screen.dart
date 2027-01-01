import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../core/platform.dart';
import '../data/models.dart';
import '../data/releases.dart';
import '../state/app_state.dart';
import '../widgets/gate.dart';
import '../widgets/logo.dart';
import '../widgets/ui.dart';

String get kAppVersion => kCurrentRelease.version;
const kOfficeBrief =
    'مكتب متخصص في المنازعات والطعون الضريبية، والتحصيل والحجز، والاستشارات الضريبية والقانونية، بخبرة 26 سنة في الدخل والقيمة المضافة.';

/// شاشات الترحيب والتعريف عند أول استخدام: تُقلَّب بالسحب يميناً ويساراً، مع «تخطي» و«ابدأ».
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _pc = PageController();
  int page = 0;
  static const _count = 5;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _finish() => context.read<AppState>().markFirstOpenDone();

  Widget _feature(
    BuildContext context,
    String icon,
    String title,
    String sub,
    List<(String, String)> points,
  ) {
    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(26, 30, 26, 10),
      children: [
        Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: p.ch,
              shape: BoxShape.circle,
              border: Border.all(color: p.gold, width: 1.5),
            ),
            alignment: Alignment.center,
            child: AppIcon(icon, color: p.gold, size: 40),
          ),
        ),
        const Gap(18),
        Center(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: head(FS.title + 1, p.onch, w: FontWeight.w700),
          ),
        ),
        const Gap(6),
        Center(
          child: Text(
            sub,
            textAlign: TextAlign.center,
            style: txt(FS.body, p.onch2, height: 1.6),
          ),
        ),
        const Gap(20),
        for (final pt in points)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.ch,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.chl),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AppIcon(pt.$1, color: p.gold, size: 18),
                ),
                const Gap(10),
                Expanded(
                  child: Text(pt.$2, style: txt(FS.body, p.onch, height: 1.6)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktop) return DayLight(child: Builder(builder: _build));
    final navy = GateColors.of(context).navy;
    return GateFrame(
      child: Center(
        child: SizedBox(
          width: 560,
          child: Theme(
            data: Theme.of(context).copyWith(extensions: [navy ? gatePalette : gatePalette.lightPanel()]),
            child: Builder(builder: _build),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final team = s.activeMembers.take(4).toList();
    final pages = <Widget>[
      ListView(
        padding: const EdgeInsets.fromLTRB(26, 34, 26, 10),
        children: [
          const Center(child: LogoPanel(width: 140)),
          const Gap(18),
          Center(
            child: Text(
              'أهلاً بك في تطبيق السايح',
              style: head(FS.title + 2, p.onch, w: FontWeight.w700),
            ),
          ),
          const Gap(14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.ch,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('نبذة عن المكتب', style: head(FS.sub, p.gold)),
                const Gap(8),
                Text(kOfficeBrief, style: txt(FS.body, p.onch, height: 1.7)),
              ],
            ),
          ),
          const Gap(12),
          Center(
            child: Text(
              'اسحب لتتعرف على التطبيق',
              style: txt(FS.meta, p.onch2),
            ),
          ),
        ],
      ),
      _feature(
        context,
        'folder',
        'العملاء والملفات',
        'كل ممول له ملف برقم موحّد، والعميل يربط أكثر من ملف',
        [
          (
            'users',
            'سجل العملاء بالاتصال والواتساب، والاستيراد من جهات الاتصال',
          ),
          (
            'doc',
            'الملف الضريبي بأنواع الضريبة وآخر فحص وآخر ربط وأساس الربط لكل نوع',
          ),
          ('scale', 'الأعمال القانونية: القضايا والتوكيلات والشركات وغيرها'),
        ],
      ),
      _feature(
        context,
        'cal',
        'المواعيد والتنبيهات',
        'لا يفوتك ميعاد طعن أو إقرار',
        [
          (
            'cal',
            'النماذج وقرارات اللجان وأحكام المحاكم، وميعاد الطعن يُحسب تلقائياً',
          ),
          ('list', 'الإقرارات تتولّد من أنواع الضريبة، مع تنبيه قبل كل ميعاد'),
          ('info', 'لو آخر يوم عطلة يُمد الميعاد لأول يوم عمل، ويصلك تنبيه'),
        ],
      ),
      _feature(
        context,
        'assign',
        'المهام والمستندات',
        'فريق المكتب يعمل على نفس الملفات',
        [
          (
            'assign',
            'إسناد المهام بميعاد وتذكيرات، ومتابعة التنفيذ والاستعجال',
          ),
          (
            'cam',
            'تصوير المستندات والتوكيلات وحفظها على الملف، ثم مشاركتها أو طباعتها',
          ),
          ('export', 'تصدير أي قائمة إلى Excel أو PDF بشعار المكتب'),
        ],
      ),
      ListView(
        padding: const EdgeInsets.fromLTRB(26, 34, 26, 10),
        children: [
          Center(
            child: Text(
              'أعضاء المكتب',
              style: head(FS.title + 1, p.onch, w: FontWeight.w700),
            ),
          ),
          const Gap(6),
          Center(
            child: Text(
              'كل عضو يرى ما يخصه حسب صلاحيته، ودليل المستخدم في الخيارات',
              textAlign: TextAlign.center,
              style: txt(FS.body, p.onch2, height: 1.6),
            ),
          ),
          const Gap(20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 14,
            children: [
              for (final m in team)
                SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      Avatar(
                        text: m.initial,
                        photo: m.photoPath,
                        size: 52,
                        borderColor: m.role == Role.owner ? p.gold : p.chl,
                      ),
                      const Gap(4),
                      Text(
                        m.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: txt(FS.cap, p.onch),
                      ),
                      Text(m.job, style: txt(10, p.onch2)),
                    ],
                  ),
                ),
            ],
          ),
          const Gap(22),
          const FooterCredit(),
        ],
      ),
    ];
    final last = page == _count - 1;
    return Scaffold(
      backgroundColor: isDesktop ? Colors.transparent : p.deep,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: last
                    ? const SizedBox(height: 44)
                    : TextButton(
                        onPressed: _finish,
                        child: Text(
                          'تخطي',
                          style: txt(FS.data, p.onch2, w: FontWeight.w600),
                        ),
                      ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pc,
                onPageChanged: (i) => setState(() => page = i),
                children: pages,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == page ? p.gold : p.chl,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
              child: GoldBtn(
                last ? 'ابدأ' : 'التالي',
                onTap: () => last
                    ? _finish()
                    : _pc.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
