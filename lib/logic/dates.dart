// تنسيق التواريخ بالعربية وقاعدة المواعيد الموحدة (قرار 19:08).

const List<String> kMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const List<String> kWeekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime today() => dayOnly(DateTime.now());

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
  if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} ${diff.inMinutes <= 10 ? 'دقائق' : 'دقيقة'}';
  if (dayOnly(t) == today()) return 'اليوم ${hm(t)}';
  if (dayOnly(t) == today().subtract(const Duration(days: 1))) return 'أمس';
  return dm(t);
}

int daysLeft(DateTime due) => dayOnly(due).difference(today()).inDays;

String daysWord(int n) => n == 1 ? 'يوم' : (n == 2 ? 'يومان' : (n >= 3 && n <= 10 ? '$n أيام' : '$n يوماً'));

/// نتيجة حساب ميعاد بعد تطبيق العطلات.
class Due {
  Due({required this.original, required this.effective, required this.alert});
  final DateTime original;
  final DateTime effective;
  final bool alert; // آخر يوم أو اليوم السابق عطلة
  bool get extended => effective != original;
}

class HolidayCalendar {
  HolidayCalendar(Iterable<DateTime> holidays) : _set = holidays.map(dayOnly).toSet();
  final Set<DateTime> _set;

  /// العطلة الأسبوعية لمصلحة الضرائب: الجمعة والسبت.
  bool isOff(DateTime d) => d.weekday == DateTime.friday || d.weekday == DateTime.saturday || _set.contains(dayOnly(d));

  /// مد تلقائي لأول يوم عمل، وتنبيه لو آخر يوم أو اليوم السابق عطلة.
  Due adjust(DateTime last) {
    final o = dayOnly(last);
    var e = o;
    var guard = 0;
    while (isOff(e) && guard++ < 30) {
      e = e.add(const Duration(days: 1));
    }
    final alert = isOff(o) || isOff(o.subtract(const Duration(days: 1)));
    return Due(original: o, effective: e, alert: alert);
  }

  Due fromNotice(DateTime notice, int days) => adjust(dayOnly(notice).add(Duration(days: days)));
}

DateTime lastDayOfMonth(int year, int month) => DateTime(year, month + 1, 0);
