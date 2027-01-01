// تنسيق التواريخ بالعربية وقاعدة المواعيد الموحدة (قرار 19:08).

const List<String> kMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
const List<String> kWeekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime today() => dayOnly(DateTime.now());

/// 1.36: ساعة سجل التواصل والتواصل المعلّق؛ الاختبارات تثبّتها حتى لا تختلف صورها بالساعة.
DateTime Function() appClock = DateTime.now;

String weekday(DateTime d) => kWeekdays[d.weekday - 1];
String dm(DateTime d) => '${d.day} ${kMonths[d.month - 1]}';
String dmy(DateTime d) => '${d.day} ${kMonths[d.month - 1]} ${d.year}';
String wdm(DateTime d) => '${weekday(d)} ${dm(d)}';
String wdmy(DateTime d) => '${weekday(d)} ${dmy(d)}';
String monthYear(DateTime d) => '${kMonths[d.month - 1]} ${d.year}';

String hm(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
}

/// «اليوم 7:15 م» / «أمس» / «منذ 10 دقائق» / تاريخ
String relative(DateTime t) {
  final now = DateTime.now();
  final diff = now.difference(t);
  if (diff.inMinutes < 1) return 'الآن';
  if (diff.inMinutes < 60)
    return 'منذ ${diff.inMinutes} ${diff.inMinutes <= 10 ? 'دقائق' : 'دقيقة'}';
  if (dayOnly(t) == today()) return 'اليوم ${hm(t)}';
  if (dayOnly(t) == addDays(today(), -1)) return 'أمس';
  return dm(t);
}

/// 1.59: حساب الأيام بالتقويم لا بالساعات، فلا يتحرك ميعاد مع تغيير الساعة (يوم من 23 أو 25 ساعة).
DateTime addDays(DateTime d, int n) {
  // يوم تقديم الساعة يبدأ من الواحدة (30 أبريل 2027): أول اليوم يبقى أول اليوم بعد الجمع.
  final first = DateTime(d.year, d.month, d.day) == d;
  return first
      ? DateTime(d.year, d.month, d.day + n)
      : DateTime(d.year, d.month, d.day + n, d.hour, d.minute, d.second, d.millisecond);
}
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

int daysLeft(DateTime due) => daysBetween(today(), due);

/// قواعد العدد: 1 مفرد، 2 مثنى، 3–10 جمع، 11 فأكثر مفرد منصوب.
String countAr(
  int n, {
  required String one,
  required String two,
  required String few,
  required String many,
  String zero = '',
}) {
  if (n == 0 && zero.isNotEmpty) return zero;
  if (n == 1) return one;
  if (n == 2) return two;
  final m = n % 100;
  if (m >= 3 && m <= 10) return '$n $few';
  return '$n $many';
}

String clientsCount(int n) => countAr(
  n,
  one: 'عميل واحد',
  two: 'عميلان',
  few: 'عملاء',
  many: 'عميلاً',
  zero: 'لا يوجد عملاء',
);
String tasksCount(int n) => countAr(
  n,
  one: 'مهمة واحدة',
  two: 'مهمتان',
  few: 'مهام',
  many: 'مهمة',
  zero: 'لا توجد مهام',
);
String returnsCount(int n) => countAr(
  n,
  one: 'إقرار واحد',
  two: 'إقراران',
  few: 'إقرارات',
  many: 'إقراراً',
  zero: 'لا توجد إقرارات',
);
String itemsCount(int n) => countAr(
  n,
  one: 'بند واحد',
  two: 'بندان',
  few: 'بنود',
  many: 'بنداً',
  zero: 'لا توجد بنود',
);
String opsCount(int n) => countAr(
  n,
  one: 'عملية واحدة',
  two: 'عمليتان',
  few: 'عمليات',
  many: 'عملية',
  zero: 'لا توجد عمليات',
);
String filesCount(int n) => countAr(
  n,
  one: 'ملف واحد',
  two: 'ملفان',
  few: 'ملفات',
  many: 'ملفاً',
  zero: 'لا يوجد ملفات',
);

String membersCount(int n) =>
    countAr(n, one: 'عضو واحد', two: 'عضوان', few: 'أعضاء', many: 'عضواً');
String docsCount(int n) => countAr(
  n,
  one: 'مستند واحد',
  two: 'مستندان',
  few: 'مستندات',
  many: 'مستنداً',
  zero: 'لا توجد مستندات',
);
String elementsCount(int n) =>
    countAr(n, one: 'عنصر واحد', two: 'عنصران', few: 'عناصر', many: 'عنصراً');

/// مدة بالأيام بقواعد العدد: يوم واحد، يومان، 3 أيام، 11 يوماً.
String daysCount(int n) =>
    countAr(n, one: 'يوم واحد', two: 'يومان', few: 'أيام', many: 'يوماً');

/// تاريخ لا ينكسر على سطرين.
String nb(String v) => v.replaceAll(' ', '\u00A0');

String daysWord(int n) => n == 1
    ? 'يوم'
    : (n == 2 ? 'يومان' : (n >= 3 && n <= 10 ? '$n أيام' : '$n يوماً'));

/// نتيجة حساب ميعاد بعد تطبيق العطلات.
class Due {
  Due({required this.original, required this.effective, required this.alert, this.expected = false});
  final DateTime original;
  final DateTime effective;
  final bool alert; // آخر يوم أو اليوم السابق عطلة

  /// التنبيه بسبب عيد متوقع لم يُؤكَّد تاريخه: الميعاد لا يُمد به.
  final bool expected;
  bool get extended => effective != original;
}

class HolidayCalendar {
  HolidayCalendar(Iterable<DateTime> holidays, {Iterable<DateTime> expected = const []})
    : _set = holidays.map(dayOnly).toSet(),
      _expected = expected.map(dayOnly).toSet();
  final Set<DateTime> _set;
  final Set<DateTime> _expected;

  /// العطلة الأسبوعية لمصلحة الضرائب: الجمعة والسبت.
  bool isOff(DateTime d) =>
      d.weekday == DateTime.friday ||
      d.weekday == DateTime.saturday ||
      _set.contains(dayOnly(d));

  /// مد تلقائي لأول يوم عمل، وتنبيه لو آخر يوم أو اليوم السابق عطلة.
  Due adjust(DateTime last) {
    final o = dayOnly(last);
    var e = o;
    var guard = 0;
    while (isOff(e) && guard++ < 30) {
      e = addDays(e, 1);
    }
    final alert = isOff(o) || isOff(addDays(o, -1));
    final maybe = [o, addDays(o, -1), e].any(_expected.contains);
    return Due(original: o, effective: e, alert: alert || maybe, expected: maybe && !alert);
  }

  Due fromNotice(DateTime notice, int days) =>
      adjust(addDays(dayOnly(notice), days));
}

DateTime lastDayOfMonth(int year, int month) => DateTime(year, month + 1, 0);
String officesCount(int n) => countAr(
  n,
  one: 'مأمورية واحدة',
  two: 'مأموريتان',
  few: 'مأموريات',
  many: 'مأمورية',
  zero: 'لا توجد مأموريات',
);
String requestsCount(int n) => countAr(
  n,
  one: 'طلب واحد',
  two: 'طلبان',
  few: 'طلبات',
  many: 'طلباً',
  zero: 'لا توجد طلبات',
);
