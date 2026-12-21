import 'package:flutter_test/flutter_test.dart';
import 'package:alsayeh_office/data/models.dart';
import 'package:alsayeh_office/logic/search.dart';

void main() {
  test('بحث: تطبيع عربي وأرقام', () {
    expect(textMatches('شركة الأمل', 'اله'), isFalse);
    expect(textMatches('شركة الأمل', 'الامل'), isTrue);
    expect(textMatches('مؤسسة النور', 'مؤسسه'), isTrue);
    expect(digitsMatch('123456789', '123-456'), isTrue);
    expect(digitsMatch('123456789', '١٢٣ ٤٥٦'), isTrue);
    expect(digitsMatch('123456789', '999'), isFalse);
    expect(isNumericQuery('123 456'), isTrue);
    expect(isNumericQuery('نور'), isFalse);
  });

  test('إبراز: أرقام بتجاهل الفواصل ونص', () {
    expect(highlightRanges('123-456-789', '456'), [(4, 7)]);
    expect(highlightRanges('123-456-789', '34'), [(2, 5)]);
    expect(highlightRanges('شركة الأمل', 'الامل'), [(5, 10)]);
    expect(highlightRanges('abc', ''), isEmpty);
  });

  test('نماذج: الحقول الجديدة تُحفظ وتُقرأ، والبيانات القديمة بدونها', () {
    final m = Member(
      id: 'x',
      name: 'أ',
      phone: '01',
      passwordHash: 'h',
      role: Role.staff,
      job: 'محاسب',
      email: 'a@b.com',
      photoRemoteId: 'r1',
    );
    final r = Member.fromMap(m.toMap());
    expect(r.email, 'a@b.com');
    expect(r.photoRemoteId, 'r1');
    final old = Member.fromMap({
      'id': 'y',
      'name': 'ب',
      'phone': '02',
      'passwordHash': 'h',
      'role': 'staff',
      'job': '',
    });
    expect(old.email, '');
    expect(old.photoRemoteId, '');
    final t = TaxTypeEntry.fromMap({
      ...TaxTypeEntry(name: 'دمغة', tax: '500').toMap(),
    });
    expect(t.tax, '500');
    expect(TaxTypeEntry.fromMap({'name': 'دمغة'}).tax, '');
    final a = Attachment.fromMap({'id': '1', 'fileId': 'f', 'name': 'n'});
    expect(a.formId, '');
    expect(a.category, '');
    expect(
      Attachment.fromMap({
        ...a.toMap(),
        'fileId': kLibraryId,
        'category': 'قوانين ولوائح',
      }).isLibrary,
      isTrue,
    );
    final fm = TaxForm(
      id: 'f',
      fileId: 'x',
      name: 'n',
      days: 1,
      noticeDate: DateTime(2026, 1, 1),
      notes: 'ملاحظة',
    );
    expect(TaxForm.fromMap(fm.toMap()).notes, 'ملاحظة');
  });

  test('ترتيب أنواع العملاء', () {
    expect(kClientTypeOrder, [
      ClientType.company,
      ClientType.individual,
      ClientType.accountingOffice,
    ]);
  });
}
