import '../logic/dates.dart';
import 'models.dart';

/// 1.59: الأعياد التي تُعلن تواريخها قبلها بأيام، بتقدير الحساب الفلكي لسنة 2027.
///
/// تظهر في «الإجازات الرسمية» بعلامة «متوقع» ولا تُحفظ في بيانات المكتب. تنبّه على الميعاد الذي يوافقها،
/// ولا تمدّ أي ميعاد قانوني حتى يؤكد المكتب تاريخها المعلن؛ فلو اختلفت الرؤية لا يفوت ميعاد.
/// المصدر: اليوم السابع 2026/12/29 وofficeholidays.com (متطابقان).
class ExpectedHoliday {
  const ExpectedHoliday(this.key, this.name, this.year, this.month, this.day, this.days);

  /// كلمة في الاسم: لو سجّل المكتب إجازة فيها هذه الكلمة في السنة نفسها اختفى المتوقع.
  final String key;
  final String name;
  final int year, month, day, days;
  DateTime get first => DateTime(year, month, day);
  List<DateTime> get dates => [for (var i = 0; i < days; i++) addDays(first, i)];
}

const kExpectedHolidays = [
  ExpectedHoliday('الفطر', 'عيد الفطر', 2027, 3, 9, 3),
  ExpectedHoliday('النسيم', 'شم النسيم', 2027, 5, 3, 1),
  ExpectedHoliday('الأضحى', 'وقفة عرفات وعيد الأضحى', 2027, 5, 15, 4),
  ExpectedHoliday('الهجرية', 'رأس السنة الهجرية', 2027, 6, 6, 1),
  ExpectedHoliday('المولد', 'المولد النبوي', 2027, 8, 14, 1),
];

String _plain(String s) => s.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');

/// المتوقع الذي لم يسجله المكتب بعد.
List<ExpectedHoliday> pendingExpected(List<Holiday> saved) => [
  for (final e in kExpectedHolidays)
    if (!saved.any((h) => h.date.year == e.year && _plain(h.name).contains(_plain(e.key)))) e,
];
