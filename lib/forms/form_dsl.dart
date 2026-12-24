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
  year, // سنة من 4 أرقام (1.25: الفترة من/إلى)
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
  /// 1.27: أو «مفتاح=قيمة» / «!مفتاح=قيمة» (عنوان يتبع اختياراً، مثل «التوقف الجزئى/الكلى عن»).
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
    this.centerValue = false,
  });
  /// القيمة المكتوبة في منتصف مساحتها بدل اليمين (1.27: «كلياً/جزئياً» في نموذج 25).
  final bool centerValue;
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
    this.when = '',
    this.strip = '',
  });
  /// تظهر في شاشة الملء وتُطبع فقط لو «مفتاح=قيمة» محقق (1.25: لجنة الطعن أو المحكمة).
  final String when;
  /// كلمة تُحذف من أول القيمة عند الطباعة لأنها في العنوان (1.25: «مركز» بعد «/مركز»).
  final String strip;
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
    this.pdfOnly = false,
  });
  final double x1, y1, x2, y2, width;
  final FLine style;
  /// يُرسم في PDF فقط (1.26: جوانب خانات نموذج 25 المفتوحة من أعلى؛ Word يكتفي بالخط السفلي).
  final bool pdfOnly;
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
    this.dots = true,
  });
  final String label, key;
  final FKind kind;
  final FSrc src;
  /// 1.29: نقط مكان القيمة وهي فارغة (false لعنوان بلا قيمة مثل «مقدمه لسيادتكم»).
  final bool dots;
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
    this.when = '',
  });
  final String key;
  final String label;
  final FKind kind;
  final FSrc src;
  final List<String> options;
  final String group;
  final String hint;
  final bool words;
  final String when; // «مفتاح=قيمة»: الخانة تظهر وتُطبع فقط عند تحققه
}

/// خانة مطبوعة تُحسب من سنتين (1.25): «من» و«إلى» → «2020 / 2023»، أو السنة وحدها.
class FYears {
  const FYears(this.key, this.fromKey, this.toKey);
  final String key, fromKey, toKey;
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
    this.years = const [],
  });
  /// خانات مطبوعة محسوبة من سنتين «من/إلى» (1.25).
  final List<FYears> years;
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
              when: e.when,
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


/// هل الخانة ظاهرة حسب شرطها «مفتاح=قيمة»؟
bool fwhen(String when, FValues v) {
  if (when.isEmpty) return true;
  final i = when.indexOf('=');
  if (i < 0) return fv(v, when).isNotEmpty;
  return fv(v, when.substring(0, i)) == when.substring(i + 1);
}

/// شرط ظهور نص ثابت [FText.showIf] (1.27): «مفتاح» = مملوءة، «مفتاح=قيمة»، أو «!مفتاح=قيمة» للنفي.
bool fshow(String showIf, FValues v, String Function(FValues, String) text) {
  if (showIf.isEmpty) return true;
  if (showIf.startsWith('!')) return !fshow(showIf.substring(1), v, text);
  if (showIf.contains('=')) return fwhen(showIf, v);
  return text(v, showIf).isNotEmpty;
}

/// القيم كما تُطبع (1.25): السنوات «من / إلى»، وحذف خانات الجهة غير المختارة، وحذف الكلمة المكررة من العنوان.
FValues formPrepared(FormDef def, FValues values) {
  final v = Map<String, dynamic>.from(values);
  for (final y in def.years) {
    final a = fv(v, y.fromKey), b = fv(v, y.toKey);
    if (a.isEmpty && b.isEmpty) continue; // طلب قديم بخانة الفترة النصية: يبقى كما هو
    v[y.key] = a.isEmpty ? b : (b.isEmpty || b == a ? a : '$a / $b');
  }
  for (final i in def.inputs) {
    // طلب قديم بلا اختيار (قبل 1.25) يبقى كما حُفظ
    final ck = i.when.split('=').first;
    if (i.when.isNotEmpty && fv(v, ck).isNotEmpty && !fwhen(i.when, v)) v.remove(i.key);
  }
  for (final p in def.pages) {
    for (final e in p) {
      if (e is FLabeled && e.strip.isNotEmpty) {
        final t = fv(v, e.key);
        if (t.startsWith(e.strip)) v[e.key] = t.substring(e.strip.length).trim();
      }
    }
  }
  return v;
}

/// 1.25 (قاعدة ثابتة لكل القوالب، قراره 2026-12-23): ترتيب موحد لشاشة الإدخال مستقل عن ترتيب الرسم
/// (المطبوع لا يتغير): (1) الممول: رقم التسجيل ثم الاسم ثم باقي بياناته؛ (2) النزاع: النموذج المطعون عليه،
/// نوع الضريبة، السنوات، المبالغ؛ (3) التواريخ؛ (4) الموضوع وباقي خانات القالب بأقسامها؛ (5) مقدّم الطلب.
const kInputOrderTaxpayer = ['regNo', 'taxpayer', 'fileNo', 'entity', 'activity', 'activityAddress', 'address', 'mailAddress', 'phone', 'email', 'office'];
const kInputOrderDispute = ['formType', 'taxTypes', 'taxType', 'taxKind', 'yearFrom', 'yearTo', 'periodFrom', 'periodTo', 'base', 'tax', 'diff'];
const kInputOrderDates = ['noticeDate', 'receiptDate', 'committeeDate'];
const kSignerGroups = ['مقدّم الطلب', 'بيانات الوكيل'];

List<(String, List<FInput>)> formInputSections(FormDef def) {
  final all = def.inputs;
  FInput? byKey(String k) => all.where((i) => i.key == k).firstOrNull;
  final used = <String>{};
  final out = <(String, List<FInput>)>[];
  List<FInput> take(List<String> keys) => [
    for (final k in keys)
      if (byKey(k) case final i? when !used.contains(k) && !kSignerGroups.contains(i.group)) i,
  ]..forEach((i) => used.add(i.key));

  final s1 = take(kInputOrderTaxpayer);
  if (s1.isNotEmpty) out.add(('بيانات الممول', s1));
  final s2 = take(kInputOrderDispute);
  if (s2.isNotEmpty) {
    final title = s2.any((i) => i.key == 'formType')
        ? 'النموذج المطعون عليه'
        : (s2.any((i) => const ['taxTypes', 'taxKind', 'base', 'tax', 'diff'].contains(i.key)) ? 'النزاع' : 'الفترة');
    out.add((title, s2));
  }
  final s3 = take(kInputOrderDates);
  if (s3.isNotEmpty) out.add(('التواريخ', s3));
  void addTo(List<(String, List<FInput>)> list, String g, FInput i) {
    final ix = list.indexWhere((e) => e.$1 == g);
    if (ix < 0) {
      list.add((g, [i]));
    } else {
      list[ix].$2.add(i);
    }
  }

  final rest = <(String, List<FInput>)>[];
  final signer = <(String, List<FInput>)>[];
  for (final i in all) {
    if (used.contains(i.key)) continue;
    final isSigner = kSignerGroups.contains(i.group) || i.src == FSrc.signerName || i.src == FSrc.signerRole;
    final g = i.group.isEmpty || (!isSigner && const ['بيانات الممول', 'بيانات الممول الشخصية'].contains(i.group) && s1.isNotEmpty)
        ? (i.group.isEmpty ? 'بيانات الطلب' : 'بيانات الممول')
        : i.group;
    if (isSigner) {
      addTo(signer, kSignerGroups.contains(g) ? g : 'مقدّم الطلب', i);
    } else if (g == 'بيانات الممول' && s1.isNotEmpty) {
      s1.add(i); // بقية بيانات الممول تلحق بقسمه
    } else {
      addTo(rest, g, i);
    }
  }
  return [...out, ...rest, ...signer];
}
