import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/logic/dates.dart';
import 'package:alsayeh_office/logic/returns.dart';
import 'package:alsayeh_office/screens/clients_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cal = HolidayCalendar([DateTime(2027, 1, 7), DateTime(2027, 4, 25)]);

  test('الجمعة والسبت عطلة ويُمد الميعاد لأول يوم عمل', () {
    // 15 يناير 2027 جمعة
    final d = cal.adjust(DateTime(2027, 1, 15));
    expect(d.effective, DateTime(2027, 1, 17));
    expect(d.extended, true);
    expect(d.alert, true);
  });

  test('ميعاد الطعن 30 يوماً من تاريخ العلم', () {
    final d = cal.fromNotice(DateTime(2026, 12, 16), 30);
    expect(d.original, DateTime(2027, 1, 15));
    expect(
      d.effective,
      DateTime(2027, 1, 17),
    ); // مطابق للتصور: اتمد من الجمعة 15 إلى الأحد 17
  });

  test('إجازة رسمية تُمد الميعاد وتنبّه لو اليوم السابق عطلة', () {
    final d = cal.adjust(DateTime(2027, 1, 7)); // خميس + عيد الميلاد
    expect(d.effective, DateTime(2027, 1, 10));
    final e = cal.adjust(DateTime(2027, 1, 10)); // الأحد، واليوم السابق سبت
    expect(e.extended, false);
    expect(e.alert, true);
  });

  test('القيمة المضافة: آخر يوم في الشهر التالي', () {
    final f = OfficeFile(
      id: 'x',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 't',
      taxTypes: [TaxTypeEntry(name: 'قيمة مضافة')],
    );
    final list = generateReturns(
      f,
      cal,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
    );
    expect(list.length, 1);
    expect(list.first.title, 'قيمة مضافة · إقرار نوفمبر 2026');
    expect(list.first.due.original, DateTime(2026, 12, 31));
  });

  test('الأرباح التجارية: اعتباري خلال 4 شهور من نهاية السنة المالية، وفردي 31 مارس', () {
    final legal = OfficeFile(
      id: 'a',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 't',
      taxTypes: [TaxTypeEntry(name: 'أرباح تجارية')],
    );
    final r = generateReturns(
      legal,
      cal,
      DateTime(2027, 4, 1),
      DateTime(2027, 5, 31),
    );
    expect(r.single.due.original, DateTime(2027, 4, 30));
    expect(
      r.single.due.effective,
      DateTime(2027, 5, 2),
    ); // 30 أبريل جمعة → الأحد 2 مايو
    final person = OfficeFile(
      id: 'b',
      code: 2,
      kind: FileKind.tax,
      clientIds: const [],
      title: 't',
      isLegalEntity: false,
      taxTypes: [TaxTypeEntry(name: 'أرباح تجارية')],
    );
    final r2 = generateReturns(
      person,
      cal,
      DateTime(2027, 3, 1),
      DateTime(2027, 4, 5),
    );
    expect(r2.single.due.original, DateTime(2027, 3, 31));
    final fy = OfficeFile(
      id: 'c',
      code: 3,
      kind: FileKind.tax,
      clientIds: const [],
      title: 't',
      fyStartDay: 1,
      fyStartMonth: 7,
      taxTypes: [TaxTypeEntry(name: 'أرباح تجارية')],
    );
    final r3 = generateReturns(
      fy,
      cal,
      DateTime(2027, 10, 1),
      DateTime(2027, 11, 30),
    );
    expect(
      r3.single.due.original,
      DateTime(2027, 10, 31),
    ); // سنة تنتهي 30 يونيو
  });

  test('كسب العمل: ربع سنوي + تسوية سنوية في يناير', () {
    final f = OfficeFile(
      id: 'x',
      code: 1,
      kind: FileKind.tax,
      clientIds: const [],
      title: 't',
      taxTypes: [TaxTypeEntry(name: 'كسب عمل')],
    );
    final jan = generateReturns(
      f,
      cal,
      DateTime(2027, 1, 1),
      DateTime(2027, 2, 5),
    );
    expect(jan.map((r) => r.key).toSet(), {'pay-2026-q4', 'pay-2026-annual'});
    final apr = generateReturns(
      f,
      cal,
      DateTime(2027, 4, 1),
      DateTime(2027, 5, 5),
    );
    expect(apr.single.key, 'pay-2027-q1');
  });

  test('الأستاذ + الاسم الأول والثاني فقط', () {
    final m = Member(
      id: '1',
      name: 'محمد علي حسن',
      phone: '',
      passwordHash: '',
      role: Role.staff,
      job: 'محامٍ',
    );
    expect(m.firstTwo, 'محمد علي');
  });

  test('رقم الملف يُعرض 4 خانات بأصفار بادئة', () {
    expect(codeStr(1), '0001');
    expect(codeStr(10), '0010');
    expect(codeStr(100), '0100');
    expect(codeStr(1000), '1000');
    expect(codeStr(10000), '10000');
  });

  test('مدة الطعن: صفر غير قابل للطعن، وفارغ بلا ميعاد', () {
    expect(daysText(0), 'غير قابل للطعن');
    expect(daysText(-1), 'بلا ميعاد طعن');
    expect(daysText(60), '60 يوماً');
    final f = TaxForm(
      id: 'a',
      fileId: 'f',
      category: kCatRuling,
      name: 'حكم ثاني درجة',
      days: 0,
      noticeDate: DateTime(2027, 1, 1),
    );
    expect(f.appealable, isFalse);
    expect(f.isRuling, isTrue);
    expect(f.baseDateLabel, 'تاريخ جلسة الحكم');
    final old = TaxForm.fromMap({
      'id': 'b',
      'fileId': 'f',
      'isDecision': true,
      'name': 'قرار لجنة طعن',
      'days': 60,
      'noticeDate': '2027-01-01',
    });
    expect(old.isDecision, isTrue);
    final k = defaultFormKinds();
    expect(k.firstWhere((x) => x.name == 'حكم أول درجة').days, 60);
    expect(k.firstWhere((x) => x.name == 'حكم ثاني درجة').days, 0);
  });
  test('form kinds fixed tax types', () {
    final k = {for (final x in defaultFormKinds()) x.name: x.taxType};
    expect(k['نموذج 19 ضرائب'], 'أرباح تجارية');
    expect(k['نموذج 38 مرتبات'], 'كسب عمل');
    expect(k['نموذج 19 ضرائب دمغة'], 'دمغة');
    expect(k['نموذج 15 قيمة مضافة'], 'قيمة مضافة');
    expect(k['نموذج 8 عقاري'], 'تصرفات عقارية');
    expect(k['نموذج 3 سداد'], '');
    expect(k.containsKey('نموذج 1/8 طعن'), isFalse);
    expect(k.containsKey('قرار لجنة طعن'), isTrue);
  });
  test('files count text', () {
    expect(filesCountText(0), 'لا يوجد ملفات');
    expect(filesCountText(1), 'ملف واحد');
    expect(filesCountText(2), 'ملفان');
    expect(filesCountText(3), '3 ملفات');
    expect(filesCountText(12), '12 ملفاً');
  });
}
