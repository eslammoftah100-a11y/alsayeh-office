import 'package:alsayeh_office/core/build_flags.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/forms.dart';
import 'package:alsayeh_office/logic/dates.dart';
import 'package:alsayeh_office/logic/law6.dart';
import 'package:alsayeh_office/logic/returns.dart';
import 'package:flutter_test/flutter_test.dart';

OfficeFile _file({bool law6 = true, DateTime? date}) => OfficeFile(
  id: 'f1', code: 1, kind: FileKind.tax, clientIds: [], title: 'ممول', law6: law6, law6Date: date,
  taxTypes: [TaxTypeEntry(name: 'قيمة مضافة'), TaxTypeEntry(name: 'كسب عمل'), TaxTypeEntry(name: 'أرباح تجارية')],
);

List<String> _keys(OfficeFile f, {DateTime? applied}) => [
  for (final r in generateReturns(f, HolidayCalendar(const []), DateTime(2026, 1, 1), DateTime(2027, 1, 31), law6Applied: applied)) r.key,
];

void main() {
  test('trial build never talks to the office server', () {
    expect(kTrialBuild, isTrue);
    expect(kSyncUrl, isEmpty);
  });

  test('a law 91 file is unchanged', () {
    final k = _keys(_file(law6: false));
    expect(k.where((x) => x.startsWith('vatq')), isEmpty);
    expect(k, contains('vat-2026-5'));
    expect(k, contains('pay-2026-q1'));
    expect(_file(law6: false).toMap().containsKey('law6'), isFalse);
  });

  test('law 6 switches VAT to quarters and payroll to the annual settlement, from the next quarter', () {
    final k = _keys(_file(date: DateTime(2026, 2, 10)));
    expect(k, containsAll(['vat-2026-1', 'vat-2026-2', 'vat-2026-3', 'vatq-2026-2', 'vatq-2026-3', 'vatq-2026-4']));
    expect(k, isNot(contains('vat-2026-4')));
    expect(k, isNot(contains('vatq-2026-1')));
    expect(k, contains('pay-2026-q1'));
    expect(k, isNot(contains('pay-2026-q2')));
    expect(k, contains('pay-2025-annual'));
    final q2 = generateReturns(_file(date: DateTime(2026, 2, 10)), HolidayCalendar(const []), DateTime(2026, 7, 1), DateTime(2026, 8, 5))
        .firstWhere((r) => r.key == 'vatq-2026-2');
    expect(q2.due.original, DateTime(2026, 7, 31));
    expect(q2.title, 'قيمة مضافة · إقرار الربع الثاني 2026');
  });

  test('without a date no exam date is computed; the 10/1 request supplies it', () {
    final f = _file();
    expect(law6AppliedOn(f, const []), isNull);
    expect(law6Notes(f, const []).map((e) => e.$1), isNot(contains('أول فحص')));
    final req = OfficeRequest(id: 'r', fileId: 'f1', templateId: kLaw6RequestId, title: 't', submittedAt: DateTime(2026, 3, 5, 10));
    expect(law6AppliedOn(f, [req]), DateTime(2026, 3, 5));
    final notes = {for (final (a, b) in law6Notes(f, [req])) a: b};
    expect(notes['أول فحص'], contains('2031'));
    expect(law6Notes(_file(law6: false), [req]), isEmpty);
  });

  test('the file keeps the choice', () {
    final back = OfficeFile.fromMap(_file(date: DateTime(2026, 2, 10)).toMap());
    expect(back.law6, isTrue);
    expect(back.law6Date, DateTime(2026, 2, 10));
  });
}
