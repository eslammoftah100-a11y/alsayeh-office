import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/icons.dart';
import '../core/palette.dart';
import '../data/releases.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';

/// «ما الجديد»: تظهر لكل عضو مرة واحدة عند أول فتح بعد التحديث.
class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) =>
      DayLight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final p = AppPalette.of(context);
    final r = kCurrentRelease;
    return Scaffold(
      backgroundColor: p.deep,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 10),
                children: [
                  Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: p.ch,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.gold, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: AppIcon('refresh', color: p.gold, size: 34),
                    ),
                  ),
                  const Gap(14),
                  Center(
                    child: Text(
                      'ما الجديد في التطبيق',
                      style: head(FS.title + 1, p.onch, w: FontWeight.w700),
                    ),
                  ),
                  const Gap(4),
                  Center(
                    child: Text(
                      'الإصدار ${r.version}',
                      style: txt(FS.meta, p.onch2),
                    ),
                  ),
                  const Gap(18),
                  _ReleaseCard(r: r),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
              child: GoldBtn('تمام', onTap: onDone),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({
    required this.r,
    this.light = false,
    this.current = false,
  });
  final ReleaseNote r;
  final bool light;
  final bool current;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final bg = light ? p.surf : p.ch;
    final fg = light ? p.ink : p.onch;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: light ? p.line : p.chl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (light) ...[
            Row(
              children: [
                Text('الإصدار ${r.version}', style: head(FS.sub, fg)),
                if (current) ...[
                  const Gap(8),
                  Pill('الحالي', bg: p.ch, fg: p.gold),
                ],
              ],
            ),
            const Gap(8),
          ],
          for (final t in r.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: AppIcon(
                      'check',
                      color: p.gold,
                      size: 16,
                      weight: 2.2,
                    ),
                  ),
                  const Gap(8),
                  Expanded(
                    child: Text(t, style: txt(FS.body, fg, height: 1.6)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// سجل كل الإصدارات من الأحدث (في الخيارات).
class ReleasesScreen extends StatelessWidget {
  const ReleasesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          const TopHeader(title: 'ما الجديد', sub: 'كل الإصدارات من الأحدث'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var i = 0; i < kReleases.length; i++) ...[
                  _ReleaseCard(r: kReleases[i], light: true, current: i == 0),
                  const Gap(10),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// قسم من دليل المستخدم، ولمن يظهر.
class GuideSection {
  const GuideSection(
    this.icon,
    this.title,
    this.steps, {
    this.managers = false,
    this.owner = false,
  });
  final String icon;
  final String title;
  final List<String> steps;
  final bool managers; // للمالك ومدير المكتب
  final bool owner; // للمالك فقط
}

const List<GuideSection> kGuide = [
  GuideSection('home', 'الصفحة الرئيسية', [
    'أعلى الصفحة: الإشعارات، وزر النهاري والليلي، والبحث باسم العميل أو رقم الملف.',
    'الإجراءات السريعة: عميل جديد، ملف جديد، إضافة مستند (كاميرا أو معرض أو PDF)، تسجيل نموذج.',
    'تحتها أقرب المواعيد، ومهامك، وإقرارات هذا الشهر.',
  ]),
  GuideSection('users', 'العملاء', [
    'من «العملاء» اضغط «عميل جديد»، أو «من جهات الاتصال».',
    'اكتب الاسم (إلزامي) والتليفون والنوع والملاحظات، ثم «حفظ العميل».',
    'الضغط على العميل يعرض بياناته وقائمة ملفاته، والضغط على الملف يفتحه.',
  ]),
  GuideSection('folder', 'الملفات', [
    'من «ملف جديد» اختر «أعمال ضريبية» أو «أعمال قانونية» ثم العميل.',
    'في الملف الضريبي: رقم الملف (5 مربعات)، والتسجيل (9 أرقام)، والمأمورية، وأنواع الضريبة.',
    'المأمورية من قائمة: المدمجة «مركز كبار ومتوسطي الممولين وجه بحري»، وغير المدمجة خانتان للدخل وللقيمة المضافة، ولكل منهما «لا يوجد» و«إضافة جديد».',
    'أي خانة فيها خطأ يظهر تحتها السبب والمطلوب قبل الحفظ.',
    'أسفل الملف: الإقرارات، والنماذج، والمستندات.',
    'اسم الملف يظهر كاملاً أعلى الصفحة ولو على سطرين، وزر «تعديل» ثابت في أقصى يسار سطر أنواع الضريبة.',
    'زر «خيارات» (⋮) أعلى اليسار يجمع: الإسناد والمهلة، وتصدير الملف، والأرشيف، والحذف.',
  ]),
  GuideSection('map', 'دليل المأموريات', [
    'من «الخيارات» ثم «دليل المأموريات»: كل مأموريات الإسكندرية من دليل مصلحة الضرائب، بالمنطقة والعنوان.',
    'ابحث بالاسم أو العنوان، وصفِّ بالنوع: دخل، قيمة مضافة، مدمجة.',
    '«فتح الخريطة» يفتح العنوان في خرائط جوجل، و«غير متوفر» إن لم يذكر الدليل عنواناً.',
    'التصدير Excel أو PDF من زر التصدير أعلى الشاشة.',
    'المالك ومدير المكتب يضيفان مأمورية أو يعدلان عنوانها بالضغط عليها.',
  ]),
  GuideSection('cal', 'النماذج وقرارات اللجان وأحكام المحاكم', [
    'من الملف اضغط «النماذج» ثم «تسجيل نموذج أو قرار أو حكم».',
    'اختر النوع، ثم اكتب تاريخ العلم أو الإعلان أو جلسة الحكم (إلزامي)، فيُحسب آخر ميعاد تلقائياً.',
    'لو آخر يوم عطلة يُمد الميعاد لأول يوم عمل. وبعد الطعن اضغط «تم الطعن».',
    'مدة الطعن صفر تعني «غير قابل للطعن»، ولا يُحسب لها ميعاد.',
    'الضغط على السجل يفتح صفحته كاملة، وزر «خيارات» أعلى اليسار فيه الإسناد والمهلة والتصدير والحذف.',
  ]),
  GuideSection('search', 'نماذج الفحص', [
    'من «تسجيل نموذج» اختر «نموذج 4 فحص» (إخطار بموعد الفحص) أو «نموذج 4/3 فحص» (إخطار بتجهيز المستندات).',
    'نموذج 4: موعد الفحص ونوعه مكتبي أو ميداني، والفترة، ومهلة طلب موعد آخر إن ذكرها الخطاب.',
    'نموذج 4/3: الفترة، ومهلة توفير البيانات والمستندات كما في الخطاب (إلزامية).',
    'الساب: المهلة من تاريخ الصادر لأنه يظهر على حساب الممول في نفس اليوم. الورقي: من تاريخ استلام الخطاب.',
    'آخر يوم في المهلة يُمد لأول يوم عمل لو وافق عطلة، وتنبيه قبله بأسبوع وبـ3 أيام وفي آخر يوم، وتنبيه بموعد الفحص قبله بيوم وفي يومه.',
    'بعد الانتهاء اضغط «تم الفحص» أو «تم تقديم المستندات».',
  ]),
  GuideSection('list', 'الإقرارات', [
    'تتولّد الإقرارات من أنواع الضريبة في الملف.',
    'بعد تقديم الإقرار اضغط «تم تقديم الإقرار».',
    '«التزامات الإقرارات» في الخيارات تعرض كل الملفات معاً.',
  ]),
  GuideSection('doc', 'المستندات', [
    'من الملف اضغط «المستندات» ثم أضف من الكاميرا أو المعرض أو ملف PDF أو Word.',
    'الاسم يمتلئ تلقائياً باسم الملف الحقيقي، وتعدّله قبل الحفظ. صورة الكاميرا تأخذ اسماً تلقائياً.',
    'التوكيلات أول مستند في الملف ومتاحة للجميع.',
    'الصور وPDF تُعرض داخل التطبيق، وملفات Word تُفتح بتطبيق على الهاتف مثل Word أو تُشارك.',
    'الحذف للمالك ومدير المكتب: صفحة تحذير ثم البصمة أو الوجه أو كلمة المرور، والحذف نهائي.',
  ]),
  GuideSection('check', 'مهامي', [
    'من الخيارات افتح «مهامي» لترى المهام المسندة إليك بمهلة كل منها.',
    'المهمة المسندة من نموذج أو قرار أو حكم فيها زر ببياناته للاطلاع فقط، ومرفقاتها تظهر تحتها.',
    'اضغط «بدأ التنفيذ» ثم «تم التنفيذ» عند الانتهاء، فيصل إشعار للمالك ومدير المكتب.',
    'لا يمكن تحويل مهمة إلى زميل، ويُعاد إسنادها من المالك أو مدير المكتب.',
  ]),
  GuideSection('bell', 'الإشعارات', [
    'الجرس أعلى الرئيسية يعرض إشعاراتك، و«تعليم الكل كمقروء» لكل الأعضاء.',
    'المالك ومدير المكتب يحذفان الإشعار بالسحب أو بالسلة، فيُحذف عند الجميع.',
  ]),
  GuideSection('assign', 'إسناد المهام ومتابعتها', [
    'من زر «خيارات» (⋮) في الملف أو النموذج أو القرار أو الحكم اختر «إسناد»، أو من «المهام المسندة».',
    'الإسناد من نموذج أو قرار أو حكم ينقل بياناته للمهمة تلقائياً، والعضو يراها للاطلاع فقط. النص الافتراضي «اتخاذ اللازم نحو الطعن» أو «تقديم المستندات» لنماذج الفحص.',
    'اختر العضو والمطلوب والمهلة، وأضف ملاحظات ومرفقات. الاختيارات السريعة تحت الخانات تكتب العبارة بضغطة.',
    'من «خيارات» أو «المهام المسندة»: إعادة الإسناد، وزيادة المهلة، وتعديل المهلة، ويصل العضو إشعار.',
    'تابع حالة كل مهمة، واستعجل بإشعار أو برسالة واتساب جاهزة، أو «تنفيذ بنفسه».',
  ], managers: true),
  GuideSection('mail', 'بريد الضرائب', [
    'من الخيارات ← «بريد الضرائب» (بالحواف الخضراء): كل رسائل منظومة الضرائب باسم العميل ورقم الملف، مع بحث.',
    'الرسالة تصل لبريد المكتب لأن العميل أضاف تحويلاً بفلتر في جيميل الخاص به، والمكتب لا يطلب كلمة مروره.',
    '«ربط بريد عميل»: بريد المكتب بزر نسخ، وحالة كل عميل مربوط أو غير مربوط، وإرشادات خطوة بخطوة تُرسل للعميل واتساب أو PDF.',
    'كود تأكيد التحويل يظهر تلقائياً عند اسم العميل، ويُنسخ أو يُرسل له واتساب.',
    '«إعدادات البريد»: عنوان مرسل المنظومة، ومن يرى البريد من الأعضاء.',
    'التفعيل مرة واحدة من حساب المكتب: نشر السكريبت الجديد والموافقة على صلاحية جيميل، وخطواته في شاشة البريد.',
  ], managers: true),
  GuideSection('archive', 'الحذف والأرشيف وسلة المهملات', [
    'حذف العميل من زر السلة أعلى صفحته، والملف من زر «خيارات» أعلاه، بعد التأكيد والبصمة أو الوجه أو كلمة المرور.',
    'المحذوف يبقى في «سلة المهملات» بالخيارات 30 يوماً، وتقدر تسترجعه برقمه وروابطه أو تحذفه نهائياً.',
    'الملف المنتهي يُنقل إلى الأرشيف من «خيارات» أعلى الملف، بشرط ألا تبقى عليه مهام مفتوحة أو مواعيد طعن جارية أو إقرارات متأخرة.',
    'المؤرشف للعرض فقط ويظهر في قسم «الأرشيف» وفي البحث، ورقمه لا يُعطى لملف آخر.',
  ], managers: true),
  GuideSection('useradd', 'أعضاء المكتب', [
    'من «أعضاء المكتب» اضغط «إضافة عضو»: الاسم ورقم التليفون وكلمة المرور والوظيفة.',
    'العضو يدخل برقم تليفونه ويغيّر كلمة المرور بعد أول دخول.',
  ], managers: true),
  GuideSection('edit', 'مدد الطعن', [
    'في شاشة اختيار النوع اضغط على مدة الطعن لتعديلها لذلك النوع.',
    'وتقدر تعديل المدة على أي بند محفوظ، فيُعاد حساب الميعاد.',
  ], managers: true),
  GuideSection('chart', 'التقارير والنسخ الاحتياطي', [
    'التقارير: ملخص المكتب والمواعيد والمهام، مع التصدير إلى Excel أو PDF.',
    'النسخ الاحتياطي تلقائي كل يوم الساعة 11 مساءً، ولو كان التطبيق مقفولاً وقتها يُعمل عند أول فتح بعده. وزر للنسخ اليدوي، ويُحفظ آخر 15 نسخة.',
  ], managers: true),
  GuideSection('gear', 'الإعدادات وسجل النظام', [
    'الإعدادات للمالك فقط، ومنها سجل النظام الذي يعرض كل عملية ومن قام بها.',
  ], owner: true),
  GuideSection('palette', 'المظهر', [
    'من «المظهر» اختر اللون: فحمي أو أزرق ملكي أو أخضر زمردي.',
    'والنهاري والليلي من الزر أعلى الرئيسية.',
  ]),
  GuideSection('finger', 'الدخول بالبصمة أو الوجه', [
    'من الخيارات ← «الحساب والمظهر» فعّل «الدخول بالبصمة أو الوجه».',
    'نافذة الهاتف تعرض المتاح فيه: البصمة دائماً، والوجه في الهواتف التي تدعمه فقط.',
    'نفس الطريقة تؤكد الحذف، ولو تعذّرت تُطلب كلمة المرور.',
  ]),
  GuideSection('folder', 'المكتبة الضريبية والقانونية', [
    'من الخيارات ← «المكتبة الضريبية والقانونية» ← «إضافة إلى المكتبة»: صور أو PDF أو Word.',
    'الاسم اختياري ويمتلئ باسم الملف الحقيقي وتعدّله قبل الحفظ، ومع عدة ملفات يظهر اسم كل ملف.',
    'البحث بالاسم المحفوظ، في المكتبة وفي البحث الشامل.',
  ]),
];

/// دليل المستخدم: كل عضو يرى أقسام الأعمال التي يقوم بها حسب صلاحيته.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final s = context.watch<AppState>();
    final list = kGuide
        .where((g) => (!g.owner || s.isOwner) && (!g.managers || s.canManage))
        .toList();
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TopHeader(
            title: 'دليل المستخدم',
            sub: s.isOwner
                ? 'كل أقسام التطبيق'
                : (s.canManage ? 'أقسام مدير المكتب' : 'الأعمال الخاصة بك'),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final g in list) ...[
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          14,
                          0,
                          14,
                          12,
                        ),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: p.ch,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: AppIcon(g.icon, color: p.gold, size: 18),
                        ),
                        title: Text(
                          g.title,
                          style: txt(FS.data, p.ink, w: FontWeight.w600),
                        ),
                        trailing: AppIcon('down', color: p.mut, size: 16),
                        children: [
                          for (var i = 0; i < g.steps.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    margin: const EdgeInsets.only(top: 1),
                                    decoration: BoxDecoration(
                                      color: p.golds,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${i + 1}',
                                      style: txt(
                                        FS.cap,
                                        p.goldt,
                                        w: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const Gap(8),
                                  Expanded(
                                    child: Text(
                                      g.steps[i],
                                      style: txt(FS.body, p.ink, height: 1.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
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
