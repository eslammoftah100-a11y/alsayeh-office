/// 1.23 «قوالب الطلبات»: وصف كل نموذج رسمي عناصرَ مرسومة في مواضعها (نص، خانة، خط، إطار، مربع…).
///
/// - المواضع بوحدات «بكسل الأصل»: نفس إحداثيات صورة النموذج الرسمي الممسوحة، داخل [FormDef.crop]،
///   ثم تُحوَّل إلى صفحة A4 بنسبة واحدة، فيخرج الرسم بنفس النسب والمواضع.
/// - النص العربي: [x] هو الحافة اليمنى للنص (الافتراضي)، أو منتصفه مع [FAlign.center]، أو حافته اليسرى مع [FAlign.left].
/// - الخانات ([FField] و[FLabeled]…) هي ما يملؤه العضو؛ قائمة الإدخال في التطبيق تُستخرج منها بترتيبها.
/// - نفس الوصف يُرسم إلى صورة ثم PDF، ويُكتب إلى Word بأشكال في نفس المواضع (نص قابل للتعديل).
library;

enum FAlign { right, center, left }

enum FLine { solid, dotted, dashed }

/// نوع الخانة في شاشة الملء.
enum FKind {
  text, // سطر نص
  long, // نص طويل (أكثر من سطر)
  date, // تاريخ
  dayMonth, // يوم/شهر بلا سنة (بداية السنة المالية ونهايتها)
  amount, // مبلغ بالأرقام ويُكتب بالحروف تلقائياً
  number, // رقم (بلا حروف)
  regNo, // رقم التسجيل الضريبي (9 أرقام)
  choice, // اختيار واحد من خيارات
  multi, // أكثر من اختيار
}

/// مصدر الملء التلقائي من الملف والعميل والمكتب.
enum FSrc {
  none,
  office, // المأمورية (اختيار لو اثنتان)
  taxpayer, // اسم الممول (عنوان الملف)
  regNo,
  fileNo, // رقم الملف الضريبي
  activity,
  entity, // الكيان القانوني (فردي / اعتباري)
  address, // عنوان النشاط
  phone,
  email,
  commercialRegister,
  signerName, // مقدّم الطلب: إسلام السايح
  signerRole, // بصفته: وكيلاً عن الممول
  today,
  fyStart, // بداية السنة المالية من الملف (يوم/شهر)
  fyEnd, // نهايتها: اليوم السابق لبدايتها
}

/// عنصر مرسوم.
abstract class FE {
  const FE();
}

class FText extends FE {
  const FText(
    this.x,
    this.y,
    this.text, {
    this.size = 16,
    this.bold = false,
    this.underline = false,
    this.align = FAlign.right,
    this.w,
    this.lineH = 1.35,
    this.gray = false,
    this.showIf = '',
  });
  /// يُطبع فقط لو الخانة [showIf] مملوءة (عنوان صغير داخل مربع مثل «كود الفرع»؛ المربع الفارغ يبقى فارغاً).
  final String showIf;
  final double x, y;
  final String text;
  final double size; // حجم الخط ببكسل الأصل
  final bool bold, underline, gray;
  final FAlign align;
  final double? w; // عرض للالتفاف (نص طويل)؛ بدونه سطر واحد
  final double lineH;
}

/// خانة يملؤها العضو: تُرسم القيمة من الحافة [x] نحو اليسار بعرض [w].
class FField extends FE {
  const FField(
    this.key,
    this.label,
    this.x,
    this.y,
    this.w, {
    this.size = 15,
    this.kind = FKind.text,
    this.src = FSrc.none,
    this.align = FAlign.right,
    this.lines = 1,
    this.lineGap = 0,
    this.options = const [],
    this.group = '',
    this.hint = '',
    this.words = false,
    this.input = true,
    this.empty = '',
    this.emptySize,
  });
  final String key;
  final String label; // اسم الخانة في شاشة الملء (= عنوانها في النموذج)
  final String empty; // ما يُطبع في مكان الخانة وهي فارغة (مثل «/ / ٢٠م.»)
  final double? emptySize;
  final double x, y, w;
  final double size;
  final FKind kind;
  final FSrc src;
  final FAlign align;
  final int lines; // أقصى عدد سطور (يلتف النص ويصغر الخط إن لزم)
  final double lineGap; // المسافة بين السطور ببكسل الأصل (0 = حسب الخط)
  final List<String> options;
  final String group;
  final String hint;
  final bool words; // يكتب المبلغ بالحروف بعد الأرقام
  final bool input; // false: تُرسم القيمة فقط (خانة معرّفة في مكان آخر)
}

/// «عنوان: ......» عنوان ثابت ثم خط نقط حتى [xEnd]، والقيمة تُكتب فوق النقط بعد العنوان.
class FLabeled extends FE {
  const FLabeled(
    this.x,
    this.y,
    this.label,
    this.key,
    this.xEnd, {
    this.size = 16,
    this.bold = false,
    this.vsize,
    this.kind = FKind.text,
    this.src = FSrc.none,
    this.inputLabel,
    this.group = '',
    this.hint = '',
    this.words = false,
    this.dots = true,
    this.gap = 4,
    this.input = true,
    this.tail = '',
  });
  final double x, y;
  final String label;
  final String key;
  final double xEnd; // نهاية خط النقط (يسار)
  final double size;
  final bool bold;
  final double? vsize; // حجم خط القيمة
  final FKind kind;
  final FSrc src;
  final String? inputLabel; // اسم الخانة في الشاشة لو يختلف عن العنوان المطبوع
  final String group, hint;
  final bool words;
  final bool dots;
  final double gap;
  final bool input;
  final String tail; // نص بعد النقط (مثل نقطة نهاية الجملة)
}

class FDots extends FE {
  const FDots(this.x1, this.x2, this.y, {this.step = 4.2, this.r = 0.75});
  final double x1, x2, y; // y = خط الأساس تقريباً
  final double step, r;
}

class FLineE extends FE {
  const FLineE(
    this.x1,
    this.y1,
    this.x2,
    this.y2, {
    this.width = 1.2,
    this.style = FLine.solid,
  });
  final double x1, y1, x2, y2, width;
  final FLine style;
}

class FRect extends FE {
  const FRect(
    this.x,
    this.y,
    this.w,
    this.h, {
    this.width = 1.2,
    this.radius = 0,
    this.shadow = 0,
    this.style = FLine.solid,
  });
  final double x, y, w, h, width, radius;
  final double shadow; // عرض الظل المظلل يمين وأسفل الإطار (إطارات أقسام نماذج التسجيل)
  final FLine style;
}

/// شكل بيضاوي بنص في وسطه (مثل «إقرار» على حافة الإطار).
class FPill extends FE {
  const FPill(
    this.x,
    this.y,
    this.w,
    this.h,
    this.text, {
    this.size = 16,
    this.width = 1.4,
  });
  final double x, y, w, h, size, width;
  final String text;
}

/// دائرة اختيار أو مربع اختيار؛ يُعلَّم لو قيمة [key] تساوي [option] أو تحويه.
class FMark extends FE {
  const FMark(
    this.x,
    this.y,
    this.d, {
    this.key = '',
    this.option = '',
    this.square = false,
    this.width = 1.1,
    this.rounded = false,
    this.h,
  });
  final double x, y, d; // الركن الأيسر الأعلى والقطر (أو العرض)
  final double? h; // ارتفاع مختلف عن العرض (مربعات مستطيلة)
  final String key, option;
  final bool square, rounded;
  final double width;
}

/// مربع رقم التسجيل أو التاريخ بخانات مفصولة (مثل [  /  /  ] أو [ - - ]).
class FSlots extends FE {
  const FSlots(
    this.x,
    this.y,
    this.w,
    this.h, {
    this.key = '',
    this.sep = '/',
    this.parts = 3,
    this.box = true,
    this.size = 15,
    this.sepSize,
    this.label = '',
    this.kind = FKind.regNo,
    this.src = FSrc.none,
    this.group = '',
    this.sepAt,
    this.placeholder = '',
  });
  final String placeholder; // يُطبع وسط الإطار بدل الفواصل وهو فارغ (مثل «......./......./.......»)
  final double x, y, w, h;
  final String key, sep, label, group;
  final int parts;
  final bool box;
  final double size;
  final double? sepSize;
  final FKind kind;
  final FSrc src;
  final List<double>? sepAt; // مواضع الفواصل (نسبة من العرض من اليمين)
}

/// شعار مصلحة الضرائب الجديد (الدائرة فقط).
class FEmblem extends FE {
  const FEmblem(this.x, this.y, this.d);
  final double x, y, d;
}

/// منطقة نص متدفق (صحيفة الطعن): فقرات تبدأ من [y] وتتابع على صفحات تالية إن طالت.
class FFlow extends FE {
  const FFlow(this.y, this.blocks, {this.x1 = 0, this.x2 = 0});
  final double y;
  final double x1, x2; // حدود العرض ببكسل الأصل
  final List<FBlock> blocks;
}

/// فقرة في المنطقة المتدفقة.
class FBlock {
  const FBlock({
    this.text = '',
    this.key = '',
    this.label = '',
    this.size = 17,
    this.bold = false,
    this.underline = false,
    this.align = FAlign.right,
    this.before = 8,
    this.onlyIfFilled = false,
    this.kind = FKind.long,
    this.bullet = false,
    this.justify = false,
    this.indent = 0,
    this.pairs = const [],
    this.group = '',
    this.signer = false,
    this.rule = false,
  });
  final bool rule; // خط أفقي بعرض المنطقة (فاصل الحواشي)
  final String text; // نص ثابت (قد يحوي {key} يُستبدل بقيمة الخانة)
  final String key; // خانة نص حر (تظهر فقرة كاملة)
  final String label; // اسم الخانة في الشاشة
  final double size;
  final bool bold, underline, bullet, justify;
  final FAlign align;
  final double before;
  final bool onlyIfFilled; // لا تظهر الفقرة لو خانتها فارغة
  final FKind kind;
  final double indent; // إزاحة من اليمين
  final List<FPair> pairs; // سطر بأكثر من «عنوان : قيمة»
  final String group;
  final bool signer;
}

/// «عنوان : قيمة» داخل سطر في المنطقة المتدفقة.
class FPair {
  const FPair(
    this.label,
    this.key, {
    this.kind = FKind.text,
    this.src = FSrc.none,
    this.at = 0,
    this.inputLabel,
    this.words = false,
    this.big = false,
  });
  final String label, key;
  final FKind kind;
  final FSrc src;
  final double at; // بداية العنوان: نسبة من العرض من اليمين
  final String? inputLabel;
  final bool words;
  final bool big;
}

/// خانة إدخال مستخرجة من العناصر.
class FInput {
  const FInput({
    required this.key,
    required this.label,
    this.kind = FKind.text,
    this.src = FSrc.none,
    this.options = const [],
    this.group = '',
    this.hint = '',
    this.words = false,
  });
  final String key;
  final String label;
  final FKind kind;
  final FSrc src;
  final List<String> options;
  final String group;
  final String hint;
  final bool words;
}

/// تعريف نموذج.
class FormDef {
  const FormDef({
    required this.id,
    required this.title,
    required this.formNo,
    required this.crop,
    required this.pages,
    this.sources = const [],
    this.extraInputs = const [],
    this.note = '',
    this.category = '',
    this.dotScale = 1,
    this.pageCrops = const {},
  });
  /// قص مختلف لصفحة بعينها (صفحة ممسوحة بمقاس أو إزاحة أخرى)، بالفهرس من 0.
  final Map<int, List<double>> pageCrops;
  List<double> cropOf(int page) => pageCrops[page] ?? crop;
  final double dotScale; // حجم نقط السطور (يكبر مع دقة صورة الأصل)
  final String id;
  final String title; // اسم القالب في القوائم
  final String formNo; // مثل «نموذج رقم (1) حسابات ممولين»
  final List<double> crop; // x0, y0, x1, y1 من صورة الأصل
  final List<List<FE>> pages;
  final List<String> sources; // أسماء صور الأصل (للمقارنة)
  final List<FInput> extraInputs; // خانات بلا عنصر مرسوم مباشر (اختيارات)
  final String note; // ملاحظة للعضو في شاشة الملء
  final String category;

  double get srcW => crop[2] - crop[0];
  double get srcH => crop[3] - crop[1];

  /// خانات الإدخال بترتيب ظهورها، بلا تكرار.
  List<FInput> get inputs {
    final out = <FInput>[];
    final seen = <String>{};
    void add(FInput i) {
      if (i.key.isEmpty || seen.contains(i.key)) return;
      seen.add(i.key);
      out.add(i);
    }

    for (final x in extraInputs) {
      add(x);
    }
    for (final p in pages) {
      for (final e in p) {
        if (e is FField && e.input) {
          add(
            FInput(
              key: e.key,
              label: e.label,
              kind: e.kind,
              src: e.src,
              options: e.options,
              group: e.group,
              hint: e.hint,
              words: e.words,
            ),
          );
        } else if (e is FLabeled && e.input) {
          add(
            FInput(
              key: e.key,
              label: e.inputLabel ?? cleanLabel(e.label),
              kind: e.kind,
              src: e.src,
              group: e.group,
              hint: e.hint,
              words: e.words,
            ),
          );
        } else if (e is FSlots && e.key.isNotEmpty) {
          add(
            FInput(
              key: e.key,
              label: e.label.isEmpty ? 'رقم التسجيل الضريبي' : e.label,
              kind: e.kind,
              src: e.src,
              group: e.group,
            ),
          );
        } else if (e is FFlow) {
          for (final b in e.blocks) {
            for (final pr in b.pairs) {
              add(
                FInput(
                  key: pr.key,
                  label: pr.inputLabel ?? cleanLabel(pr.label),
                  kind: pr.kind,
                  src: pr.src,
                  group: b.group,
                  words: pr.words,
                ),
              );
            }
            // كتلة لها نص ثابت (عنوان قسم) تتبع خانتها فقط ولا تكون خانة.
            if (b.key.isNotEmpty && b.text.isEmpty)
              add(
                FInput(
                  key: b.key,
                  label: b.label,
                  kind: b.kind,
                  group: b.group,
                ),
              );
          }
        }
      }
    }
    return out;
  }
}

/// عنوان الخانة للشاشة: بلا التطويل والنقطتين والشرطة الأخيرة.
String cleanLabel(String s) {
  var t = s.replaceAll('ـ', '').trim();
  while (t.endsWith(':') || t.endsWith('/') || t.endsWith(' ')) {
    t = t.substring(0, t.length - 1).trim();
  }
  return t.replaceAll(RegExp(r'^[\-–]?\s*[٠-٩0-9]+\s*[\-–.]\s*'), '').trim();
}

/// قيم الطلب: نص لكل خانة، وقائمة للاختيارات المتعددة.
typedef FValues = Map<String, dynamic>;

String fv(FValues v, String k) {
  final x = v[k];
  if (x == null) return '';
  if (x is List) return x.join('، ');
  return '$x'.trim();
}

bool fmarked(FValues v, String k, String option) {
  final x = v[k];
  if (x == null) return false;
  if (x is List) return x.map((e) => '$e').contains(option);
  return '$x' == option;
}
