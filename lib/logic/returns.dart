import '../data/models.dart';
import 'dates.dart';
import 'law6.dart';

/// إقرار مستحق مولَّد من أنواع الضريبة في الملف (قرارات 19:00–19:04).
class ReturnDue {
  ReturnDue({
    required this.file,
    required this.taxType,
    required this.key,
    required this.title,
    required this.periodLabel,
    required this.due,
  });
  final OfficeFile file;
  final String taxType;
  final String key;
  final String title; // «قيمة مضافة · إقرار نوفمبر 2026»
  final String periodLabel;
  final Due due;
  ReturnRecord? record;

  bool get submitted => record?.submittedAt != null;
  DateTime get effectiveDue => record?.extendedTo ?? due.effective;
  bool get manuallyExtended => record?.extendedTo != null;
}

/// اسم الإقرار كما في شاشة الإقرارات، من مفتاحه الداخلي (vat-2026-9 ← «قيمة مضافة · إقرار سبتمبر 2026»).
/// 1.30: البحث الشامل يعرض هذا الاسم بدل المفتاح.
String returnTitle(String key) {
  final p = key.split('-');
  const qNames = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
  if (p.length >= 3 && p[0] == 'vat') {
    final y = int.tryParse(p[1]) ?? 0, m = int.tryParse(p[2]) ?? 1;
    return 'قيمة مضافة · إقرار ${monthYear(DateTime(y, m.clamp(1, 12)))}';
  }
  if (p.length >= 3 && p[0] == 'vatq') {
    final q = (int.tryParse(p[2]) ?? 1).clamp(1, 4);
    return 'قيمة مضافة · إقرار الربع ${qNames[q - 1]} ${p[1]}';
  }
  if (p.length >= 3 && p[0] == 'pay') {
    if (p[2] == 'annual') return 'كسب عمل · التسوية السنوية ${p[1]}';
    final q = (int.tryParse(p[2].replaceAll('q', '')) ?? 1).clamp(1, 4);
    return 'كسب عمل · الربع ${qNames[q - 1]} ${p[1]}';
  }
  if (p.length >= 2 && p[0] == 'cit') return 'أرباح تجارية · إقرار ${p[1]}';
  return 'إقرار';
}

/// يولّد الإقرارات التي آخر ميعادها بين [from] و[to].
List<ReturnDue> generateReturns(
  OfficeFile f,
  HolidayCalendar cal,
  DateTime from,
  DateTime to, {
  DateTime? law6Applied,
  bool? law6Accepted,
}) {
  final out = <ReturnDue>[];
  if (!f.isTax || f.closed) return out;
  bool inRange(DateTime d) =>
      !d.isBefore(dayOnly(from)) && !d.isAfter(dayOnly(to));
  final names = f.typeNames;
  // ق6/2025: من أول ربع بعد طلب الاستفادة القيمة المضافة ربع سنوية، وتسقط إقرارات المرتبات الربع سنوية.
  // لا تتغير المواعيد قبل قبول الطلب.
  final on6 = f.law6 && (law6Accepted ?? f.law6Status == 'accepted');
  final DateTime? q6 = on6 ? law6FirstQuarter(law6Applied ?? f.law6Date, f.law6Start) : null;
  final int? cit6 = on6 ? (law6Applied ?? f.law6Date ?? kLaw6Start).year : null;

  // بعد قبول العدول: من هذا التاريخ تعود مواعيد ق91.
  final DateTime? e6 = on6 ? f.law6End : null;

  // القيمة المضافة: شهري، آخر يوم في الشهر التالي (ق 206/2020).
  if (names.contains('قيمة مضافة')) {
    for (
      var m = DateTime(from.year, from.month - 2);
      !m.isAfter(DateTime(to.year, to.month + 1));
      m = DateTime(m.year, m.month + 1)
    ) {
      if (q6 != null && !m.isBefore(q6) && (e6 == null || m.isBefore(e6))) continue;
      final last = lastDayOfMonth(m.year, m.month + 1);
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(
          ReturnDue(
            file: f,
            taxType: 'قيمة مضافة',
            key: 'vat-${m.year}-${m.month}',
            title: returnTitle('vat-${m.year}-${m.month}'),
            periodLabel: monthYear(m),
            due: d,
          ),
        );
      }
    }
  }

  if (names.contains('قيمة مضافة') && q6 != null) {
    for (var q = q6; !q.isAfter(to) && (e6 == null || q.isBefore(e6)); q = DateTime(q.year, q.month + 3)) {
      final last = lastDayOfMonth(q.year, q.month + 3);
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        final key = 'vatq-${q.year}-${(q.month - 1) ~/ 3 + 1}';
        out.add(
          ReturnDue(file: f, taxType: 'قيمة مضافة', key: key, title: returnTitle(key), periodLabel: quarterLabel(q), due: d),
        );
      }
    }
  }

  // كسب العمل: ربع سنوي في أبريل ويوليو وأكتوبر ويناير + تسوية سنوية في يناير.
  if (names.contains('كسب عمل')) {
    for (var y = from.year - 1; y <= to.year; y++) {
      const qNames = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
      for (var q = 1; q <= 4; q++) {
        final start = DateTime(y, q * 3 - 2);
        if (q6 != null && !start.isBefore(q6) && (e6 == null || start.isBefore(e6))) continue;
        final dueMonth = q == 4 ? DateTime(y + 1, 1) : DateTime(y, q * 3 + 1);
        final last = lastDayOfMonth(dueMonth.year, dueMonth.month);
        final d = cal.adjust(last);
        if (inRange(d.effective) || inRange(last)) {
          out.add(
            ReturnDue(
              file: f,
              taxType: 'كسب عمل',
              key: 'pay-$y-q$q',
              title: returnTitle('pay-$y-q$q'),
              periodLabel: 'الربع ${qNames[q - 1]} $y',
              due: d,
            ),
          );
        }
      }
      final last = lastDayOfMonth(y + 1, 1);
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(
          ReturnDue(
            file: f,
            taxType: 'كسب عمل',
            key: 'pay-$y-annual',
            title: returnTitle('pay-$y-annual'),
            periodLabel: 'تسوية $y',
            due: d,
          ),
        );
      }
    }
  }

  // الأرباح التجارية: فردي 31 مارس، اعتباري خلال 4 شهور من نهاية سنته المالية.
  if (names.contains('أرباح تجارية')) {
    for (var y = from.year - 1; y <= to.year; y++) {
      DateTime last;
      if (!f.isLegalEntity) {
        last = DateTime(y + 1, 3, 31);
      } else {
        final fyStart = DateTime(y, f.fyStartMonth, f.fyStartDay);
        final fyEnd = DateTime(
          fyStart.year + 1,
          fyStart.month,
          fyStart.day,
        ).subtract(const Duration(days: 1));
        last = DateTime(fyEnd.year, fyEnd.month + 4, fyEnd.day);
        if (fyEnd.day == lastDayOfMonth(fyEnd.year, fyEnd.month).day)
          last = lastDayOfMonth(fyEnd.year, fyEnd.month + 4);
      }
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(
          ReturnDue(
            file: f,
            taxType: 'أرباح تجارية',
            key: 'cit-$y',
            title: cit6 != null && y >= cit6 && (e6 == null || y < e6.year) ? 'أرباح تجارية · إقرار مبسط (ق6) $y' : returnTitle('cit-$y'),
            periodLabel: 'سنة $y',
            due: d,
          ),
        );
      }
    }
  }
  out.sort((a, b) => a.due.effective.compareTo(b.due.effective));
  return out;
}

/// أنواع النماذج والقرارات والأحكام. مدة الطعن غير ثابتة: يعدّلها المالك ومدير المكتب،
/// وعند إضافة نوع جديد يكتب المُدخل مدته، أو صفر (غير قابل للطعن)، أو يتركها فارغة (-1).
class FormKind {
  FormKind(
    this.name,
    this.days, {
    this.category = kCatForm,
    this.taxType = '',
    this.court = '',
    this.custom = false,
    this.examNotice = false,
    this.createdAt = 0,
  });
  String name;
  int days;
  String category;
  String taxType;
  String court; // المحكمة الافتراضية للحكم
  bool custom;
  bool examNotice; // نموذج فحص له موعد فحص (نموذج 4)

  /// 1.44: وقت إضافة النوع بساعة الخادم (مللي ثانية)، 0 = غير معروف بعد. الاسم يُعدَّل أو يُحذف
  /// خلال [kKindEditWindow] من هذا الوقت فقط، ثم يصير نهائياً. الأنواع الأساسية مقفلة دائماً.
  int createdAt;

  /// مفتاح النوع في «formKindsMeta»: الفئة والاسم.
  String get metaKey => kindMetaKey(category, name);

  bool get exam => category == kCatExam;
  bool get decision => category == kCatDecision;
  bool get ruling => category == kCatRuling;

  String get subtitle {
    if (exam)
      return examNotice
          ? 'إخطار بموعد الفحص المكتبي أو الميداني، ومهلة طلب موعد آخر'
          : 'إخطار بتجهيز البيانات والمستندات في مهلة تحددها المأمورية';
    if (days <= 0) return daysText(days);
    if (ruling) return 'الطعن خلال ${daysCount(days)} من تاريخ جلسة الحكم';
    if (decision)
      return days == 60
          ? 'الطعن أمام محكمة القضاء الإداري خلال 60 يوماً'
          : 'ميعاد ${daysCount(days)} من تاريخ الإعلان';
    return name.contains('1/8')
        ? 'الإعلان بقرار لجنة الطعن · أمام محكمة القضاء الإداري'
        : 'الطعن خلال ${daysCount(days)} من تاريخ العلم';
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'days': days,
    'category': category,
    'taxType': taxType,
    'court': court,
    'custom': custom,
    'examNotice': examNotice,
    if (createdAt > 0) 'createdAt': createdAt,
  };
  factory FormKind.fromMap(Map<String, dynamic> m) => FormKind(
    m['name'] ?? '',
    (m['days'] as num?)?.toInt() ?? -1,
    category: m['category'] ?? kCatForm,
    taxType: m['taxType'] ?? '',
    court: m['court'] ?? '',
    custom: m['custom'] ?? false,
    examNotice: m['examNotice'] ?? false,
    createdAt: (m['createdAt'] as num?)?.toInt() ?? 0,
  );
}

/// 1.44: مهلة تعديل اسم النوع المضاف أو حذفه (قراره: 24 ساعة من إنشائه، ثم يصير الاسم نهائياً).
const Duration kKindEditWindow = Duration(hours: 24);

String kindMetaKey(String category, String name) => '$category|$name';

/// 1.44: تنبيه عند إضافة نوع أو رقم نموذج جديد (قراره).
const kKindWindowNote =
    'تعديل الاسم متاح لمدة 24 ساعة فقط من الإضافة، وبعدها يصبح الاسم نهائياً ولا يمكن تعديله أو حذفه. التعديل والحذف للمالك ومدير المكتب.';

/// سطر المهلة تحت النوع المضاف: «يمكن تعديل الاسم أو حذفه خلال 5 ساعات».
String kindLeftLine(Duration left) =>
    'يمكن تعديل الاسم أو حذفه ${kindEditLeftText(left)}';

/// ما بقي من مهلة التعديل (أو null إذا انتهت أو لا مهلة له).
Duration? kindEditLeft(int createdAt, int nowMs) {
  if (createdAt <= 0) return null;
  final left = createdAt + kKindEditWindow.inMilliseconds - nowMs;
  return left > 0 ? Duration(milliseconds: left) : null;
}

/// «يمكن تعديل الاسم أو حذفه خلال 5 ساعات» (أو دقائق قرب النهاية).
String kindEditLeftText(Duration left) {
  final h = left.inHours;
  if (h >= 1) {
    final n = left.inMinutes % 60 >= 30 ? h + 1 : h;
    if (n >= 24) return 'خلال 24 ساعة';
    if (n == 1) return 'خلال ساعة';
    if (n == 2) return 'خلال ساعتين';
    return n <= 10 ? 'خلال $n ساعات' : 'خلال $n ساعة';
  }
  final m = left.inMinutes < 1 ? 1 : left.inMinutes;
  if (m == 1) return 'خلال دقيقة';
  if (m == 2) return 'خلال دقيقتين';
  return m <= 10 ? 'خلال $m دقائق' : 'خلال $m دقيقة';
}

/// نموذج أُزيل من قائمة الأنواع في 1.15، وتبقى سجلاته القديمة كما هي.
const String kRemovedForm18 = 'نموذج 1/8 طعن';

const String kCourtAdmin = 'محكمة القضاء الإداري';
const String kCourtSupreme = 'المحكمة الإدارية العليا';

List<FormKind> defaultFormKinds() => [
  FormKind('نموذج 19 ضرائب', 30, taxType: 'أرباح تجارية'),
  FormKind('نموذج 38 مرتبات', 30, taxType: 'كسب عمل'),
  FormKind('نموذج 19 ضرائب دمغة', 30, taxType: 'دمغة'),
  FormKind('نموذج 15 قيمة مضافة', 30, taxType: 'قيمة مضافة'),
  FormKind('نموذج 8 عقاري', 30, taxType: 'تصرفات عقارية'),
  FormKind('نموذج 3 سداد', 30),
  FormKind('نموذج 3/1 سداد', 30),
  // نموذج 1/8 أُزيل في 1.15 (قراره): يُكتفى بتسجيل «قرار لجنة طعن» منعاً للازدواج.
  FormKind('نموذج 4 فحص', -1, category: kCatExam, examNotice: true),
  FormKind('نموذج 4/3 فحص', -1, category: kCatExam),
  FormKind('قرار لجنة داخلية', 0, category: kCatDecision),
  FormKind('قرار لجنة داخلية متخصصة', 0, category: kCatDecision),
  FormKind('قرار لجنة طعن', 60, category: kCatDecision),
  FormKind('قرار لجنة إنهاء المنازعات', 30, category: kCatDecision),
  FormKind('قرار لجنة إعادة نظر', 30, category: kCatDecision),
  FormKind('حكم أول درجة', 60, category: kCatRuling, court: kCourtAdmin),
  FormKind('حكم ثاني درجة', 0, category: kCatRuling, court: kCourtSupreme),
];
