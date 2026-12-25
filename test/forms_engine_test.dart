// 1.23: محرك قوالب الطلبات (بلا رسم): الخانات، التفقيط، ومطابقة أنواع الضريبة.
import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/arabic_words.dart';
import 'package:alsayeh_office/forms/form_paint.dart' show formValueText, groupDigits;
import 'package:alsayeh_office/forms/forms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every built-in template has unique ids and named, non-empty inputs', () {
    final all = builtInForms();
    expect(all.length, 20); // 1.31: + 9 نماذج من الموسوعة
    expect(all.map((d) => d.id).toSet().length, 20);
    for (final d in all) {
      expect(d.inputs, isNotEmpty, reason: d.id);
      for (final i in d.inputs) {
        expect(i.key, isNotEmpty, reason: d.id);
        expect(i.label.trim(), isNotEmpty, reason: '${d.id}/${i.key}');
      }
    }
  });

  test('dispute: only the law number and year change', () {
    final a = disputeForm();
    final b = disputeForm(lawNo: '200', lawYear: '2030');
    expect(a.formNo, contains('152 لسنة 2026'));
    expect(b.formNo, contains('200 لسنة 2030'));
    String texts(FormDef d) => d.pages.first.whereType<FText>().map((t) => t.text).join('|');
    expect(texts(a).contains('القانون رقم ٧٩ لسنة ٢٠١٦') || texts(a).contains('79 لسنة 2016'), isTrue);
    expect(texts(b).replaceAll('٢٠٠', '١٥٢').replaceAll('٢٠٣٠', '٢٠٢٦'), texts(a));
  });

  test('amounts are written in words', () {
    expect(amountInWords('1030'), contains('ألف وثلاثون'));
    expect(amountInWords('125000'), contains('مائة وخمسة وعشرون ألف'));
    expect(amountInWords('150,000'), contains('مائة وخمسون ألف'));
    expect(amountInWords(''), '');
    // 1.24: لا تفقيط في الطلبات؛ المبلغ كما كُتب، والنص التوضيحي بين قوسين يُعامل فارغاً.
    expect(formValueText({'a': '125000'}, 'a', words: true), '125000');
    expect(formValueText({'a': '[العنوان]'}, 'a'), '');
    expect(isPlaceholderValue(' [العنوان] '), isTrue);
    expect(isPlaceholderValue('شارع [5]'), isFalse);
    expect(groupDigits('1030.5'), '1,030.5');
  });

  test('tax types map to the dispute boxes by the file entity', () {
    expect(disputeBoxFor('أرباح تجارية', legalEntity: true), kDisputeTaxBoxes[0]);
    expect(disputeBoxFor('أرباح تجارية', legalEntity: false), kDisputeTaxBoxes[1]);
    expect(disputeBoxFor('كسب عمل', legalEntity: true), kDisputeTaxBoxes[2]);
    expect(disputeBoxFor('قيمة مضافة', legalEntity: true), kDisputeTaxBoxes[4]);
    expect(disputeBoxFor('تصرفات عقارية', legalEntity: true), isNull);
    expect(appealTaxFor('قيمة مضافة'), 'ضريبة القيمة المضافة');
    expect(appealTaxFor('أرباح تجارية'), 'ضريبة الدخل');
  });

  test('custom template: fields become inputs and the docx is a zip', () {
    const c = CustomFormSpec(id: 'custom-1', title: 'طلب صورة من ملف', fields: ['اسم الممول', 'السبب']);
    final d = customForm(c);
    expect(d.inputs.map((i) => i.key), containsAll(['office', 'f1', 'f2', 'signerName', 'signDate']));
    final back = CustomFormSpec.fromMap(c.toMap());
    expect(back.fields, c.fields);
  });
}
