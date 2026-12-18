import '../data/models.dart';
import 'dates.dart';

/// إقرار مستحق مولَّد من أنواع الضريبة في الملف (قرارات 19:00–19:04).
class ReturnDue {
  ReturnDue({required this.file, required this.taxType, required this.key, required this.title, required this.periodLabel, required this.due});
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

/// يولّد الإقرارات التي آخر ميعادها بين [from] و[to].
List<ReturnDue> generateReturns(OfficeFile f, HolidayCalendar cal, DateTime from, DateTime to) {
  final out = <ReturnDue>[];
  if (!f.isTax || f.closed) return out;
  bool inRange(DateTime d) => !d.isBefore(dayOnly(from)) && !d.isAfter(dayOnly(to));
  final names = f.typeNames;

  // القيمة المضافة: شهري، آخر يوم في الشهر التالي (ق 206/2020).
  if (names.contains('قيمة مضافة')) {
    for (var m = DateTime(from.year, from.month - 2); !m.isAfter(DateTime(to.year, to.month + 1)); m = DateTime(m.year, m.month + 1)) {
      final last = lastDayOfMonth(m.year, m.month + 1);
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(ReturnDue(file: f, taxType: 'قيمة مضافة', key: 'vat-${m.year}-${m.month}', title: 'قيمة مضافة · إقرار ${monthYear(m)}', periodLabel: monthYear(m), due: d));
      }
    }
  }

  // كسب العمل: ربع سنوي في أبريل ويوليو وأكتوبر ويناير + تسوية سنوية في يناير.
  if (names.contains('كسب عمل')) {
    for (var y = from.year - 1; y <= to.year; y++) {
      const qNames = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
      for (var q = 1; q <= 4; q++) {
        final dueMonth = q == 4 ? DateTime(y + 1, 1) : DateTime(y, q * 3 + 1);
        final last = lastDayOfMonth(dueMonth.year, dueMonth.month);
        final d = cal.adjust(last);
        if (inRange(d.effective) || inRange(last)) {
          out.add(ReturnDue(file: f, taxType: 'كسب عمل', key: 'pay-$y-q$q', title: 'كسب عمل · الربع ${qNames[q - 1]} $y', periodLabel: 'الربع ${qNames[q - 1]} $y', due: d));
        }
      }
      final last = lastDayOfMonth(y + 1, 1);
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(ReturnDue(file: f, taxType: 'كسب عمل', key: 'pay-$y-annual', title: 'كسب عمل · التسوية السنوية $y', periodLabel: 'تسوية $y', due: d));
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
        final fyEnd = DateTime(fyStart.year + 1, fyStart.month, fyStart.day).subtract(const Duration(days: 1));
        last = DateTime(fyEnd.year, fyEnd.month + 4, fyEnd.day);
        if (fyEnd.day == lastDayOfMonth(fyEnd.year, fyEnd.month).day) last = lastDayOfMonth(fyEnd.year, fyEnd.month + 4);
      }
      final d = cal.adjust(last);
      if (inRange(d.effective) || inRange(last)) {
        out.add(ReturnDue(file: f, taxType: 'أرباح تجارية', key: 'cit-$y', title: 'أرباح تجارية · إقرار $y', periodLabel: 'سنة $y', due: d));
      }
    }
  }
  out.sort((a, b) => a.due.effective.compareTo(b.due.effective));
  return out;
}

/// أنواع النماذج والقرارات (قرار 19:57 والتصحيح 20:02).
class FormKind {
  const FormKind(this.name, this.days, {this.decision = false, this.taxType = ''});
  final String name;
  final int days;
  final bool decision;
  final String taxType;
  String get subtitle => days == 60
      ? (decision ? 'الطعن أمام محكمة القضاء الإداري خلال 60 يوماً' : 'الإعلان بقرار لجنة الطعن · أمام محكمة القضاء الإداري')
      : (decision ? 'ميعاد 30 يوماً من تاريخ الإعلان' : 'الطعن خلال 30 يوماً من تاريخ العلم');
}

const List<FormKind> kFormKinds = [
  FormKind('نموذج 19 ضرائب', 30, taxType: 'أرباح تجارية'),
  FormKind('نموذج 38 مرتبات', 30, taxType: 'كسب عمل'),
  FormKind('نموذج 19 ضرائب دمغة', 30, taxType: 'دمغة'),
  FormKind('نموذج 15 قيمة مضافة', 30, taxType: 'قيمة مضافة'),
  FormKind('نموذج 8 عقاري', 30, taxType: 'الضريبة العقارية'),
  FormKind('نموذج 3 سداد', 30),
  FormKind('نموذج 3/1 سداد', 30),
  FormKind('نموذج 1/8 طعن', 60),
];

const List<FormKind> kDecisionKinds = [
  FormKind('قرار لجنة داخلية', 30, decision: true),
  FormKind('قرار لجنة طعن', 60, decision: true),
  FormKind('قرار لجنة إنهاء المنازعات', 30, decision: true),
  FormKind('قرار لجنة إعادة نظر', 30, decision: true),
];
