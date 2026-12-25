// 1.31 (قراره 2026-12-25): تسعة نماذج من الموسوعة في قوالب الطلبات، وExcel لبيانات رد الضريبة الثلاثة،
// وصحيفة الطعن كما في الموسوعة مع نقل الطلبات المحفوظة بأقسامها القديمة بلا فقد حرف.
import 'dart:convert';
import 'dart:io';

import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/form_docx.dart' show formDocx;
import 'package:alsayeh_office/forms/forms.dart';
import 'package:alsayeh_office/services/refund_excel.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

const _new = {
  'eta-refund-1-declaration': 'رد الضريبة',
  'eta-refund-2-accountant': 'رد الضريبة',
  'eta-refund-3-purchases': 'رد الضريبة',
  'eta-refund-4-customs': 'رد الضريبة',
  'eta-refund-5-income': 'رد الضريبة',
  'eta-advance-1-request': 'الدفعات المقدمة',
  'eta-advance-4-withdrawal': 'الدفعات المقدمة',
  'eta-ereceipt-2-voluntary': 'الإيصال الإلكتروني',
  'eta-ereceipt-1-authorization': 'الإيصال الإلكتروني',
};

String _xml(List<int> zip, String name) => utf8.decode(ZipDecoder().decodeBytes(zip).files.firstWhere((f) => f.name == name).content as List<int>);

void main() {
  test('1.31: النماذج التسعة المعتمدة فقط، كل منها في فئته، وخاناتها مسماة', () {
    final all = {for (final d in builtInForms()) d.id: d};
    for (final e in _new.entries) {
      final d = all[e.key];
      expect(d, isNotNull, reason: e.key);
      expect(d!.category, e.value, reason: e.key);
      expect(d.dense, isTrue, reason: e.key);
      for (final i in d.inputs) {
        expect(i.label.trim(), isNotEmpty, reason: '${d.id}/${i.key}');
      }
    }
    // خارج النطاق: نماذج 42/44/48 والإعفاءات والدمغة وباقي نماذج الدفعات
    for (final id in all.keys) {
      expect(RegExp(r'advance-[2357]|-42|-44|-48|exempt|stamp').hasMatch(id), isFalse, reason: id);
    }
  });

  test('1.31: بيانات رد الضريبة: الصفحات تزيد بالسطور المكتوبة حتى أقصى النموذج، والإجمالي يُحسب', () {
    final sh = refundSheetOf(kRefundPurchasesId)!;
    final d = builtInForms().firstWhere((x) => x.id == kRefundPurchasesId);
    expect(sh.maxRows, 50);
    expect(d.expand!({}).pages.length, 1);
    expect(d.expand!({sh.key(11, 'value'): '1'}).pages.length, 2);
    expect(d.expand!({sh.key(50, 'no'): 'x'}).pages.length, 5);
    expect(sh.sumOf({sh.key(1, 'value'): '1000', sh.key(2, 'value'): '٢٥٠٫٥'}, 'value'), '1250.50');
    expect(refundSheetOf(kRefundCustomsId)!.landscape, isTrue);
    expect(refundSheetOf(kRefundIncomeId)!.sums, isEmpty);
    expect(refundSheetOf('eta-refund-1-declaration'), isNull);
  });

  test('1.31: Excel لكل جدول بنفس عنوانه وأعمدته، يمين لليسار، والاتجاه حسب الجدول، والإجمالي معادلة', () {
    for (final id in [kRefundPurchasesId, kRefundCustomsId, kRefundIncomeId]) {
      final sh = refundSheetOf(id)!;
      final v = <String, dynamic>{'periodFrom': '1/1/2026', 'periodTo': '31/3/2026', 'taxpayer': 'ممول المثال'};
      for (var r = 1; r <= 12; r++) {
        for (final (c, _, _, k) in sh.inputCols) {
          v[sh.key(r, c)] = k == FKind.amount ? '${r * 100}' : 'قيمة $r';
        }
      }
      final x = refundSheetXlsx(sh, v);
      final sheet = _xml(x, 'xl/worksheets/sheet1.xml');
      final strings = _xml(x, 'xl/sharedStrings.xml');
      expect(strings, contains(sh.heading), reason: id);
      for (final (_, head, _, _) in sh.cols) {
        expect(strings, contains(head.join(' ')), reason: id);
      }
      expect(sheet, contains('rightToLeft="1"'), reason: id);
      expect(sheet, contains('orientation="${sh.landscape ? 'landscape' : 'portrait'}"'), reason: id);
      expect(sheet, contains('fitToPage="1"'), reason: id);
      expect(_xml(x, 'xl/workbook.xml'), contains('_xlnm.Print_Titles'), reason: id);
      expect(RegExp('<definedNames').allMatches(_xml(x, 'xl/workbook.xml')).length, 1, reason: id);
      // الشعار ليس في هذه الجداول الأصلية: لا صورة في الملف
      expect(ZipDecoder().decodeBytes(x).files.any((f) => f.name.startsWith('xl/media/')), isFalse, reason: id);
      for (final c in sh.sums) {
        final col = String.fromCharCode(65 + sh.cols.indexWhere((e) => e.$1 == c));
        expect(sheet, contains('SUM(${col}5:${col}16)'), reason: '$id/$c');
        // ناتج المعادلة محفوظ بجانبها (معاينة الهاتف لا تحسب): مجموع 100 + 200 + … + 1200
        expect(sheet, contains('<f>SUM(${col}5:${col}16)</f><v>7800</v>'), reason: '$id/$c');
      }
      if (sh.prefix == 'i') expect(strings, contains('ممول المثال'));
    }
    // الفارغ صفحة واحدة من النموذج (10 سطور) ليُكتب عليه في Excel مباشرة
    expect(refundExcelRows(refundSheetOf(kRefundPurchasesId)!, const {}), 10);
    Directory('build/v131').createSync(recursive: true);
  });

  test('1.31: صحيفة الطعن كما في الموسوعة: خانة أسباب واحدة و«توكيل رقم»، ومربعات نوع الضريبة الأربعة', () {
    final a = builtInForms().firstWhere((d) => d.id == kAppealPetitionId);
    final keys = a.inputs.map((i) => i.key).toSet();
    expect(keys, containsAll(['reasons', 'poaNo', 'taxType', 'formType', 'yearFrom', 'yearTo', 'regNo', 'taxpayer']));
    expect(keys.intersection({'subject', 'formal', 'grounds', 'requests'}), isEmpty);
    final tax = a.inputs.firstWhere((i) => i.key == 'taxType');
    expect(tax.kind, FKind.choice);
    expect(tax.options, kAppealTaxTypes);
    expect(a.pages.first.whereType<FMark>().where((m) => m.key == 'taxType').map((m) => m.option), kAppealTaxTypes);
    // Word بلا جدولين متلاصقين (يدمجهما Word)
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    final doc = _xml(formDocx(a, {'reasons': 'سبب'}, emblem), 'word/document.xml');
    expect(doc, isNot(contains('</w:tbl><w:tbl>')));
  });

  test('1.31: نوع الضريبة في الطعن: يُعلَّم من النموذج المطعون عليه، ويبقى قابلاً للتغيير باليد', () {
    final v = <String, dynamic>{};
    appealTaxFromForm(v, '', '15 قيمة مضافة');
    expect(v['taxType'], 'ضريبة القيمة المضافة');
    appealTaxFromForm(v, '15 قيمة مضافة', '19 دمغة');
    expect(v['taxType'], 'ضريبة الدمغة');
    // نموذج لا يُعرف نوعه يزيل ما عُلّم تلقائياً للسابق وحده
    appealTaxFromForm(v, '19 دمغة', '5 تحصيل جبري');
    expect(v.containsKey('taxType'), isFalse);
    // ما اختاره المستخدم بيده (أو نزل من الملف) لا يمسه نموذج غير معروف النوع
    v['taxType'] = 'رسم التنمية';
    appealTaxFromForm(v, '19 دمغة', '8 عقاري');
    expect(v['taxType'], 'رسم التنمية');
  });

  group('1.31: نقل صحف الطعن المحفوظة إلى الخانة الواحدة', () {
    const parts = {'subject': 'موضوع أ\nسطر ثانٍ', 'formal': 'دفع شكلي ب', 'grounds': '1. سبب ج\n\n2. سبب د  ', 'requests': 'طلب هـ'};
    OfficeRequest old(Map<String, dynamic> v, [String tpl = kAppealPetitionId]) =>
        OfficeRequest.fromMap({'id': 'r1', 'fileId': 'f1', 'templateId': tpl, 'title': 'طعن قديم', 'values': v});

    test('الأقسام الأربعة بترتيبها وعناوينها، والمفاتيح القديمة لا تبقى، وباقي البيانات كما هي', () {
      final v = old({...parts, 'taxpayer': 'ممول المثال', 'yearFrom': '2020', 'yearTo': '2023'}).values;
      final r = v['reasons'] as String;
      var at = -1;
      for (final t in parts.values) {
        final i = r.indexOf(t.trim());
        expect(i, greaterThan(at), reason: t);
        at = i;
      }
      expect(r, contains('ثالثاً: الطلبات'));
      expect(v.keys.toSet().intersection(parts.keys.toSet()), isEmpty);
      expect(v['taxpayer'], 'ممول المثال');
      expect(v['yearFrom'], '2020');
    });

    test('كل تركيبة من الأقسام: لا يضيع نص، والنقل مرة ثانية لا يغير شيئاً، وأسباب الطعن وحدها كما هي', () {
      final ks = parts.keys.toList();
      for (var m = 0; m < 16; m++) {
        final p = {for (var i = 0; i < 4; i++) if (m >> i & 1 == 1) ks[i]: parts[ks[i]]!};
        final v = migrateAppeal({...p});
        for (final t in p.values) {
          expect(v['reasons'], contains(t.trim()));
        }
        expect(migrateAppeal({...v}), v);
        if (m == 0) expect(v.containsKey('reasons'), isFalse);
      }
      expect(migrateAppeal({'grounds': 'سبب وحيد'})['reasons'], 'سبب وحيد');
    });

    test('طلبات القوالب الأخرى لا تُمس', () {
      expect(old({'subject': 'نص'}, kDisputeId).values['subject'], 'نص');
    });
  });
}
