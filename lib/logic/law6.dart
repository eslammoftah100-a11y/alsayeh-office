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

/// حالة طلب الاستفادة: المختارة في الملف، وإلا من حالة نموذج 10/1 المحفوظ، وإلا «مقدَّم».
/// مواعيد القانون 6 وإعفاءاته لا تسري إلا بعد «مقبول».
String law6StatusOf(OfficeFile f, Iterable<OfficeRequest> requests) {
  if (f.law6Status.isNotEmpty) return f.law6Status;
  final forms = requests.where((r) => r.fileId == f.id && r.templateId == kLaw6RequestId).toList();
  if (forms.any((r) => r.status == ReqStatus.accepted)) return ReqStatus.accepted;
  if (forms.isNotEmpty && forms.every((r) => r.status == ReqStatus.rejected)) return ReqStatus.rejected;
  return ReqStatus.submitted;
}

/// سريان إعفاءات القانون الآن: طلب مقبول، ولم يحِن تاريخ العودة للقانون 91.
bool law6Accepted(OfficeFile f, Iterable<OfficeRequest> requests, [DateTime? now]) =>
    f.law6 &&
    law6StatusOf(f, requests) == ReqStatus.accepted &&
    (f.law6End == null || dayOnly(now ?? DateTime.now()).isBefore(f.law6End!));

/// خاضع (أو طلبه مقدَّم): تظهر شارته. تختفي بالرفض أو بقبول العدول.
bool law6Subject(OfficeFile f, Iterable<OfficeRequest> requests) =>
    f.law6 && f.law6End == null && law6StatusOf(f, requests) != ReqStatus.rejected;

/// تاريخ العودة الافتراضي بعد قبول العدول: أول السنة التالية للقبول (ويُعدَّل لكل ملف).
DateTime law6DefaultEnd(DateTime accepted) => DateTime(accepted.year + 1);

/// أول ربع تقويمي يبدأ بعد تاريخ الطلب (أو بعد بدء العمل بالقانون لو لم يُسجَّل)، أو الذي حدده المستخدم.
DateTime law6FirstQuarter(DateTime? applied, [DateTime? chosen]) {
  if (chosen != null) return DateTime(chosen.year, ((chosen.month - 1) ~/ 3) * 3 + 1);
  final from = applied == null || applied.isBefore(kLaw6Start) ? kLaw6Start : applied;
  return DateTime(from.year, ((from.month - 1) ~/ 3) * 3 + 4);
}

const _ordinals = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
String quarterLabel(DateTime start) => 'الربع ${_ordinals[(start.month - 1) ~/ 3]} ${start.year}';

/// بعد مضي 5 سنوات من تاريخ الطلب.
DateTime law6FiveYears(DateTime applied) => DateTime(applied.year + 5, applied.month, applied.day);

/// آخر نموذج 10/1 محفوظ في الملف فيه قيمة للخانة [key].
String _fromForm(OfficeFile f, Iterable<OfficeRequest> requests, String key) {
  OfficeRequest? last;
  for (final r in requests) {
    if (r.fileId != f.id || r.templateId != kLaw6RequestId || r.status == ReqStatus.rejected) continue;
    if ('${r.values[key] ?? ''}'.trim().isEmpty) continue;
    if (last == null || r.submittedAt.isAfter(last.submittedAt)) last = r;
  }
  return '${last?.values[key] ?? ''}'.trim();
}

String law6TurnoverText(OfficeFile f, Iterable<OfficeRequest> requests) =>
    f.law6Turnover.trim().isNotEmpty ? f.law6Turnover.trim() : _fromForm(f, requests, 'turnover');

String law6BasisText(OfficeFile f, Iterable<OfficeRequest> requests) =>
    f.law6Basis.isNotEmpty ? f.law6Basis : _fromForm(f, requests, 'basis');

/// المبلغ المكتوب رقماً (أرقام عربية أو لاتينية، مع فواصل)، أو null.
double? law6Amount(String v) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var t = v.trim();
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(ar[i], '$i');
  }
  t = t.replaceAll('٫', '.').replaceAll(RegExp(r'[,،٬\s]|جنيه|ج'), '');
  return t.isEmpty ? null : double.tryParse(t);
}

const double kLaw6Cap = 20000000;

/// سعر ضريبة الدخل من حجم الأعمال (م10).
String law6RateNote(double t) {
  if (t < 500000) return 'السعر 0.4% من حجم الأعمال (أقل من 500 ألف جنيه).';
  if (t < 2000000) return 'السعر 0.5% من حجم الأعمال (من 500 ألف إلى أقل من مليوني جنيه).';
  if (t < 3000000) return 'السعر 0.75% من حجم الأعمال (من مليونين إلى أقل من 3 ملايين جنيه).';
  if (t < 10000000) return 'السعر 1% من حجم الأعمال (من 3 ملايين إلى أقل من 10 ملايين جنيه).';
  if (t <= kLaw6Cap) return 'السعر 1.5% من حجم الأعمال (من 10 ملايين ولا يجاوز 20 مليون جنيه).';
  if (t <= kLaw6Cap * 1.2) {
    return 'تجاوز 20 مليون بنسبة لا تجاوز 20%: يستمر بسعر 1.5% لمرة واحدة خلال 5 سنوات من طلب الاستفادة، فإن تكرر انتهت الاستفادة من السنة التالية.';
  }
  return 'تجاوز 20 مليون بأكثر من 20%: تنتهي الاستفادة من السنة التالية.';
}

/// قائمة التحقق: (المفتاح، البند).
const List<(String, String)> kLaw6ApprovalChecks = [
  ('returns', 'الالتزام بتقديم إقرارات المادة 12 في مواعيدها (م3)'),
  ('systems', 'الانضمام للمنظومات الإلكترونية وإصدار الفواتير أو الإيصالات المقررة (م3)'),
  ('turnover', 'حجم الأعمال لا يتجاوز 20 مليون جنيه وفق معايير المادة 2'),
];
const List<(String, String)> kLaw6CertificateChecks = [
  ('join', 'تأكدت مأمورية الدخل التابع لها الممول من انضمامه للقانون'),
  ('accepted', 'طلب الانضمام مقبول من المصلحة'),
  ('receipts', 'يصدر إيصالات إلكترونية قبل طباعة الشهادة (إن كان ملزماً)'),
  ('invoices', 'يصدر فواتير إلكترونية قبل طباعة الشهادة (إن كانت له تعاملات مع شركات)'),
  ('noTx', 'قُدِّم إقرار بعدم وجود تعاملات مع شركات'),
];

/// بندان بديلان في شهادة الخضوع: الممول إما يصدر فواتير لشركات أو يقر بعدم وجود تعاملات معها.
const kLaw6EitherKeys = ('invoices', 'noTx');

/// عدد المستوفى وإجمالي البنود، مع عدّ البديلين بنداً واحداً.
(int, int) law6Progress(List<(String, String)> items, OfficeFile f, Iterable<OfficeRequest> requests) {
  final (a, b) = kLaw6EitherKeys;
  final either = items.any((i) => i.$1 == a) && items.any((i) => i.$1 == b);
  var done = 0, total = 0;
  for (final (key, _) in items) {
    if (either && key == b) continue;
    total++;
    if (law6Checked(key, f, requests) || (either && key == a && law6Checked(b, f, requests))) done++;
  }
  return (done, total);
}

/// يعلّم البند أو يلغيه، واختيار أحد البديلين يلغي الآخر.
void law6Toggle(OfficeFile f, String key) {
  if (f.law6Checks.remove(key)) return;
  final (a, b) = kLaw6EitherKeys;
  if (key == a) f.law6Checks.remove(b);
  if (key == b) f.law6Checks.remove(a);
  f.law6Checks.add(key);
}

/// تنبيه فقط (لا يمنع التعليم) لو حجم الأعمال المسجَّل يجاوز 20 مليون.
String? law6TurnoverWarning(OfficeFile f, Iterable<OfficeRequest> requests) {
  final t = law6Amount(law6TurnoverText(f, requests));
  return t == null || t <= kLaw6Cap ? null : 'تنبيه: حجم الأعمال المسجَّل في الملف يجاوز 20 مليون جنيه.';
}

/// البنود المحسوبة من بيانات الملف (لا تُعلَّم باليد)، أو null لو البند يدوي.
bool? law6AutoCheck(String key, OfficeFile f, Iterable<OfficeRequest> requests) {
  if (key == 'accepted') return law6Accepted(f, requests);
  return null;
}

bool law6Checked(String key, OfficeFile f, Iterable<OfficeRequest> requests) =>
    law6AutoCheck(key, f, requests) ?? f.law6Checks.contains(key);

/// ملاحظات أسفل الملف وفي تقريره: العنوان ونص كل بند.
List<(String, String)> law6Notes(OfficeFile f, Iterable<OfficeRequest> requests) {
  if (!f.law6) return const [];
  final applied = law6AppliedOn(f, requests);
  final withdrawal = law6WithdrawalOn(f, requests);
  final status = law6StatusOf(f, requests);
  final accepted = status == ReqStatus.accepted;
  final q = quarterLabel(law6FirstQuarter(applied, f.law6Start));
  final turnover = law6Amount(law6TurnoverText(f, requests));
  final basis = law6BasisText(f, requests);
  final head = <(String, String)>[
    (
      'طلب الاستفادة (نموذج 10/1، إلكترونياً)',
      '${applied == null ? 'لم يُسجَّل تاريخه، فلا يُحسب موعد أول فحص ولا مدة عدم العدول.' : 'بتاريخ ${dmy(applied)}.'} الحالة: ${ReqStatus.label(status)}.',
    ),
  ];
  final end = f.law6End;
  if (end != null) {
    final warn = withdrawal == null ? null : law6EarlyWithdrawalNote(f, requests, withdrawal);
    return [
      (
        'العدول',
        '${withdrawal == null ? '' : 'طلب العدول (11/1) بتاريخ ${dmy(withdrawal)}. '}يُحاسب الملف على القانون 91 لسنة 2005 اعتباراً من ${dmy(end)}، وما قبله على القانون 6.',
      ),
      if (warn != null) ('تنبيه', warn),
    ];
  }
  if (status == ReqStatus.rejected) {
    return [...head, ('أثر الرفض', 'الملف يُعامل على النظام السابق (ق91) ومواعيده، ولا تسري إعفاءات القانون 6.')];
  }
  return [
    ...head,
    if (!accepted)
      (
        'قبل القبول',
        'المواعيد على النظام السابق، والمزايا أدناه تسري بعد القبول. ولا تصدر الموافقة إلا بعد التحقق من شرطي المادة 3 وأن حجم الأعمال لا يتجاوز 20 مليون جنيه.',
      ),
    (
      'الإقرارات',
      'القيمة المضافة كل 3 أشهر خلال الشهر التالي مقترنة بالسداد، والمرتبات إقرار التسوية السنوية فقط مقترناً بالسداد، والدخل نموذج 20 إقرارات في مواعيد قانون 206 لسنة 2020. ${accepted ? 'تبدأ المواعيد ربع السنوية من $q' : 'وبعد القبول تبدأ المواعيد ربع السنوية من $q'}، وما قبله على النظام السابق (م12).',
    ),
    ('أثر إقرار الدخل', 'يُعتبر ربطاً للضريبة ما لم يثبت بالمستندات عدم صحة أي من بياناته، ويُقدَّم بالوسائل الإلكترونية (نموذج 20).'),
    (
      'السعر (م10)',
      turnover == null
          ? 'أدخل حجم الأعمال من «تعديل» بيانات الملف ليُحسب السعر.'
          : '${law6RateNote(turnover)}${basis.isEmpty ? '' : ' المصدر: $basis.'}',
    ),
    (
      'الإعفاءات',
      'رسم تنمية الموارد المالية وضريبة الدمغة (إعفاء عام)، ورسوم التوثيق والشهر لعقود التأسيس والتسهيلات والرهن وتسجيل الأراضي (م7)، والأرباح الرأسمالية من التصرف في الأصول والآلات (م8)، وتوزيعات الأرباح (م9).',
    ),
    (
      'الخصم والدفعات المقدمة',
      'لا يخضع المشروع للخصم أو الدفعات المقدمة تحت حساب الضريبة، فلا تخصم جهات التعامل مما تدفعه له، ولا يلتزم هو بالخصم على ما يدفعه لها (م11، وتعليمات 25 لسنة 2025 بند 13).',
    ),
    (
      'النظم المبسطة (م13 وقرار 420 م3)',
      'السجلات: سجل الأصول الثابتة، وسجل مخزون الخامات. الدفاتر: يومية المبيعات، ويومية المشتريات، وملخص الضريبة. المستندات: الفاتورة أو الإيصال الإلكتروني بحسب الأحوال. ورقياً أو إلكترونياً.',
    ),
    if (applied != null) ...[
      ('أول فحص', 'بعد ${dmy(law6FiveYears(applied))} (دخل وقيمة مضافة، م12).'),
      ('العدول', 'لا يجوز قبل مضي 5 سنوات تبدأ من اليوم التالي للطلب، أي حتى ${dmy(law6FiveYears(applied))}، ويكون بنموذج 11/1 (م5).'),
    ],
    (
      'لا يسري القانون على (م4)',
      'الاستشارات المهنية التي يتحقق 90% على الأقل من حجم أعمالها السنوي من شخص أو شخصين (ويجوز لوزير المالية استثناء أنشطة). ومن يسعى للدخول بغير حق، ومنه تقسيم النشاط أو تجزئته دون مبرر اقتصادي، وعبء الإثبات على المصلحة.',
    ),
    (
      'سقوط المزايا والتحول جبراً للنظام الأصلي',
      'تجاوز 20 مليون جنيه بأكثر من 20%، أو تكرار التجاوز خلال 5 سنوات، أو عدم تقديم إقرارات المادة 12 في مواعيدها، أو عدم الانضمام للفاتورة أو الإيصال الإلكتروني، أو حالة الاستشارات المهنية (90%) (م3 وم4 وم10، ونموذج 11/1).',
    ),
    ('ما لم يرد فيه نص', 'يُطبَّق فيه القانون الضريبي أو قانون الإجراءات الضريبية الموحد 206 لسنة 2020 (م6).'),
    if (withdrawal != null)
      ('طلب العدول (11/1)', 'قُدِّم بتاريخ ${dmy(withdrawal)}. عند قبوله يعود الملف للقانون 91 تلقائياً.'),
  ];
}

const kLaw6NotSubject = 'هذا الملف غير خاضع للقانون 6 لسنة 2025';
const kLaw6NotAccepted = 'طلب الخضوع لم يُقبل بعد';

/// طلب العدول (11/1) لا يُسجَّل إلا لملف خاضع قُبل طلبه؛ يعيد سبب المنع أو null.
String? law6WithdrawalBlock(OfficeFile? f, Iterable<OfficeRequest> requests) {
  if (f == null || !f.law6 || f.law6End != null) return kLaw6NotSubject;
  return switch (law6StatusOf(f, requests)) {
    ReqStatus.accepted => null,
    ReqStatus.rejected => kLaw6NotSubject,
    _ => kLaw6NotAccepted,
  };
}

/// قبل مضي 5 سنوات تبدأ من اليوم التالي لطلب الاستفادة (م5)، أو لو لم يُسجَّل تاريخه: تنبيه بلا منع
/// (النموذج يُستخدم أيضاً للتحول الجبري).
String? law6EarlyWithdrawalNote(OfficeFile f, Iterable<OfficeRequest> requests, [DateTime? on]) {
  final applied = law6AppliedOn(f, requests);
  if (applied == null) return 'تاريخ طلب الاستفادة غير مسجَّل، فلا يمكن التحقق من مضي 5 سنوات عليه (م5).';
  final end = law6FiveYears(applied);
  if (dayOnly(on ?? DateTime.now()).isAfter(end)) return null;
  return 'لم تمضِ 5 سنوات على طلب الاستفادة (تنتهي في ${end.day}/${end.month}/${end.year})، والعدول الاختياري لا يكون قبلها (م5). يبقى النموذج متاحاً لحالات التحول الجبري.';
}
