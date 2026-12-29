/// قانون 6 لسنة 2025 (المشروعات التي لا يتجاوز حجم أعمالها 20 مليون جنيه): ما يتغير في الملف الخاضع له.
library;

import '../data/models.dart';
import '../data/requests.dart';
import '../forms/forms.dart' show kLaw6RequestId, kLaw6WithdrawalId;
import 'dates.dart';

/// تاريخ العمل بالقانون (م16).
final DateTime kLaw6Start = DateTime(2025, 3, 1);

/// أقدم طلب محفوظ في الملف من قالب [templateId] ولم يُرفض.
DateTime? _requestDate(Iterable<OfficeRequest> requests, String fileId, String templateId) {
  DateTime? out;
  for (final r in requests) {
    if (r.fileId != fileId || r.templateId != templateId || r.status == ReqStatus.rejected) continue;
    if (out == null || r.submittedAt.isBefore(out)) out = r.submittedAt;
  }
  return out == null ? null : dayOnly(out);
}

/// تاريخ طلب الاستفادة: المكتوب في بيانات الملف، وإلا تاريخ نموذج 10/1 المحفوظ فيه.
DateTime? law6AppliedOn(OfficeFile f, Iterable<OfficeRequest> requests) =>
    f.law6Date != null ? dayOnly(f.law6Date!) : _requestDate(requests, f.id, kLaw6RequestId);

DateTime? law6WithdrawalOn(OfficeFile f, Iterable<OfficeRequest> requests) =>
    _requestDate(requests, f.id, kLaw6WithdrawalId);

/// أول ربع تقويمي يبدأ بعد تاريخ الطلب (أو بعد بدء العمل بالقانون لو لم يُسجَّل): منه تسري مواعيد القانون 6.
DateTime law6FirstQuarter(DateTime? applied) {
  final from = applied == null || applied.isBefore(kLaw6Start) ? kLaw6Start : applied;
  return DateTime(from.year, ((from.month - 1) ~/ 3) * 3 + 4);
}

const _ordinals = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
String quarterLabel(DateTime start) => 'الربع ${_ordinals[(start.month - 1) ~/ 3]} ${start.year}';

/// بعد مضي 5 سنوات من تاريخ الطلب.
DateTime law6FiveYears(DateTime applied) => DateTime(applied.year + 5, applied.month, applied.day);

/// ملاحظات أسفل الملف وفي تقريره: العنوان ونص كل بند.
List<(String, String)> law6Notes(OfficeFile f, Iterable<OfficeRequest> requests) {
  if (!f.law6) return const [];
  final applied = law6AppliedOn(f, requests);
  final withdrawal = law6WithdrawalOn(f, requests);
  final q = quarterLabel(law6FirstQuarter(applied));
  return [
    (
      'طلب الاستفادة',
      applied == null
          ? 'لم يُسجَّل تاريخه، فلا يُحسب موعد أول فحص ولا مدة عدم العدول.'
          : 'بتاريخ ${dmy(applied)}.',
    ),
    (
      'الإقرارات',
      'القيمة المضافة كل 3 أشهر خلال الشهر التالي، والمرتبات التسوية السنوية فقط، والدخل إقرار مبسط (نموذج 20 إقرارات) في مواعيد قانون 206 لسنة 2020. تبدأ المواعيد ربع السنوية من $q، وما قبله على النظام السابق (م12).',
    ),
    (
      'الإعفاءات',
      'رسم تنمية الموارد المالية وضريبة الدمغة (إعفاء عام)، ورسوم التوثيق والشهر لعقود التأسيس والتسهيلات والرهن وتسجيل الأراضي (م7)، والأرباح الرأسمالية من التصرف في الأصول والآلات (م8)، وتوزيعات الأرباح (م9)، ولا خصم تحت حساب الضريبة ولا دفعات مقدمة (م11)، ودفاتر مبسطة (م13).',
    ),
    if (applied != null) ...[
      ('أول فحص', 'بعد ${dmy(law6FiveYears(applied))} (دخل وقيمة مضافة، م12).'),
      ('العدول', 'لا يجوز قبل مضي 5 سنوات تبدأ من اليوم التالي للطلب، أي حتى ${dmy(law6FiveYears(applied))} (م5).'),
    ],
    (
      'شرط الاستمرار',
      'تقديم الإقرارات في مواعيدها والانضمام للفاتورة أو الإيصال الإلكتروني (م3).',
    ),
    if (withdrawal != null)
      ('طلب العودة (11/1)', 'قُدِّم بتاريخ ${dmy(withdrawal)}. بعد قبوله غيّر القانون من «تعديل» بيانات الملف.'),
  ];
}
