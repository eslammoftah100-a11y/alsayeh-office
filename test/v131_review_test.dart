// 1.31: صور المراجعة: كل نموذج جديد فارغاً ومملوءاً ببيانات وهمية، وصحيفة الطعن، وعينات Excel.
// البيانات كلها وهمية (شركة المثال)، لا من ملفات المكتب.
import 'dart:io';

import 'package:alsayeh_office/data/requests.dart';
import 'package:alsayeh_office/forms/form_docx.dart';
import 'package:alsayeh_office/forms/form_paint.dart';
import 'package:alsayeh_office/forms/forms.dart';
import 'package:alsayeh_office/services/refund_excel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'forms_render_test.dart' show testStyle;

Future<void> _fonts() async {
  final l = FontLoader('IBMPlexSansArabic');
  for (final f in ['IBMPlexSansArabic-Regular.ttf', 'IBMPlexSansArabic-Bold.ttf']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await l.load();
}

const _co = {
  'taxpayer': 'شركة المثال للتجارة والتوريدات (بيانات وهمية)',
  'regNo': '100200300',
  'office': 'مركز كبار ومتوسطي الممولين وجه بحري',
  'activity': 'تجارة جملة الأدوات الكهربائية',
  'address': '12 شارع المثال، سموحة، الإسكندرية',
  'phone': '01000000000',
  'email': 'info@example.com',
  'signerName': 'إسلام السايح',
  'signerRole': 'وكيلاً عن الشركة',
  'poaNo': '1234 لسنة 2026',
  'fileNo': '5/123/456/7/8',
};

Map<String, dynamic> _fake(String id) {
  final v = <String, dynamic>{..._co};
  switch (id) {
    case 'eta-refund-1-declaration':
      v.addAll({'amount': '125750.50', 'periodFrom': '1/1/2026', 'periodTo': '31/3/2026'});
    case 'eta-refund-2-accountant':
      v.addAll({'accountant': 'محاسب المثال', 'accountantNo': '4567', 'accountantRegNo': '300400500', 'amount': '125750.50', 'periodFrom': '1/1/2026', 'periodTo': '31/3/2026', 'taxKind': 'القيمة المضافة'});
    case 'eta-refund-3-purchases':
      final sh = refundSheetOf(id)!;
      v.addAll({'periodFrom': '1/1/2026', 'periodTo': '31/3/2026'});
      for (var r = 1; r <= 12; r++) {
        v[sh.key(r, 'no')] = 'INV-${2600 + r}';
        v[sh.key(r, 'date')] = '${r + 3}/${(r % 3) + 1}/2026';
        v[sh.key(r, 'supplier')] = 'مورد المثال رقم $r';
        v[sh.key(r, 'reg')] = '${200300400 + r * 11}';
        v[sh.key(r, 'value')] = '${r * 1500}';
        v[sh.key(r, 'vat')] = '${r * 210}';
        if (r.isEven) v[sh.key(r, 'table')] = '${r * 15}';
      }
    case 'eta-refund-4-customs':
      final sh = refundSheetOf(id)!;
      v.addAll({'periodFrom': '1/1/2026', 'periodTo': '31/3/2026'});
      for (var r = 1; r <= 4; r++) {
        v[sh.key(r, 'date')] = '${r * 5}/2/2026';
        v[sh.key(r, 'no')] = '${7800 + r}';
        v[sh.key(r, 'port')] = 'ميناء الإسكندرية';
        v[sh.key(r, 'system')] = 'إفراج نهائي';
        v[sh.key(r, 'receipt')] = '${45600 + r}';
        v[sh.key(r, 'paid')] = '${r * 5 + 1}/2/2026';
        v[sh.key(r, 'vat')] = '${r * 3200}';
        v[sh.key(r, 'table')] = '${r * 150}';
        v[sh.key(r, 'kind')] = r == 3 ? 'أمانة' : 'قطعي';
      }
    case 'eta-refund-5-income':
      final sh = refundSheetOf(id)!;
      for (var r = 1; r <= 6; r++) {
        v[sh.key(r, 'year')] = '2025';
        v[sh.key(r, 'reg')] = '${400500600 + r}';
        v[sh.key(r, 'name')] = 'جهة المثال $r';
        v[sh.key(r, 'doc')] = '${9100 + r}';
        v[sh.key(r, 'type')] = 'نموذج 41';
        v[sh.key(r, 'total')] = '${r * 10000}';
        v[sh.key(r, 'date')] = '${r * 2}/6/2025';
        v[sh.key(r, 'collected')] = '${r * 100}';
      }
    case 'eta-advance-1-request':
      v.addAll({'fax': '034000000', 'refNo': '321', 'docDate': '20/12/2026', 'periodFrom': '1/1/2027', 'periodTo': '31/12/2027', 'taxLast': '400000', 'taxEstimated': '450000', 'sixty': '270000', 'pay1Date': '30/6/2027', 'pay1': '90000', 'pay2Date': '30/9/2027', 'pay2': '90000', 'pay3Date': '31/12/2027', 'pay3': '90000'});
    case 'eta-advance-4-withdrawal':
      v.addAll({'fileNoExt': '123', 'fax': '034000000', 'refNo': '322', 'docDate': '20/12/2026', 'taxPeriod': '2027', 'approvalNo': '77', 'approvalDate': '1/3/2025', 'appliedFrom': '1/1/2025', 'appliedTo': '31/12/2026', 'signDate': '20/12/2026'});
    case 'eta-ereceipt-2-voluntary':
      v.addAll({'branches': '3', 'receipts': '1500', 'delegate': 'مسئول المثال', 'delegatePhone': '01111111111', 'delegateEmail': 'manager@example.com', 'docDate': '20/12/2026'});
    case 'eta-ereceipt-1-authorization':
      v.addAll({'system': 'الإيصال الإلكتروني', 'joinKind': 'تسجيل جديد', 'delegate': 'مفوض المثال', 'delegateEn': 'Example Delegate', 'delegateId': '28001010000000', 'delegatePhone': '01111111111', 'delegateEmail': 'delegate@example.com', 'signerId': '28001010000001', 'signerPhone': '01222222222'});
    case kAppealPetitionId:
      v.addAll({
        'formType': '19 ض',
        'taxType': 'ضريبة الدخل',
        'noticeDate': '1/12/2026',
        'receiptDate': '5/12/2026',
        'diff': '350000',
        'yearFrom': '2020',
        'yearTo': '2023',
        'entity': 'شركة مساهمة مصرية',
        'nationalId': '28001010000000',
        'signDate': '20/12/2026',
      });
      // طعن محفوظ بأقسام السايح القديمة: يُنقل إلى الخانة الواحدة كما تفعل النسخة الجديدة
      v.addAll(migrateAppeal({
        'subject': 'الطعن على نموذج 19 ض عن السنوات من 2020 إلى 2023 (نص وهمي للمراجعة).',
        'formal': 'الطعن مقدم في الميعاد القانوني خلال ثلاثين يوماً من تاريخ الإخطار.',
        'grounds': '1. عدم الاعتداد بالدفاتر دون سند (نص وهمي).\n2. المغالاة في تقدير هامش الربح (نص وهمي).',
        'requests': 'قبول الطعن شكلاً، وفي الموضوع إلغاء التقدير والمحاسبة من واقع الدفاتر.',
      }));
  }
  return v;
}

void main() {
  test('1.31 review renders', () async {
    await _fonts();
    final style = await testStyle();
    final emblem = File('assets/images/eta_emblem.png').readAsBytesSync();
    final reg = File('assets/fonts/IBMPlexSansArabic-Regular.ttf').readAsBytesSync();
    final dir = Directory('build/v131')..createSync(recursive: true);
    final ids = [
      'eta-refund-1-declaration', 'eta-refund-2-accountant', kRefundPurchasesId, kRefundCustomsId, kRefundIncomeId,
      'eta-advance-1-request', 'eta-advance-4-withdrawal', 'eta-ereceipt-2-voluntary', 'eta-ereceipt-1-authorization', kAppealPetitionId,
    ];
    final all = {for (final d in builtInForms()) d.id: d};
    for (final (n, id) in ids.indexed) {
      final d = all[id]!;
      for (final (tag, v) in [('blank', <String, dynamic>{}), ('filled', _fake(id))]) {
        final imgs = await renderForm(d, v, style, k: 2);
        for (final (i, im) in imgs.indexed) {
          File('${dir.path}/${(n + 1).toString().padLeft(2, '0')}-$id-$tag-p${i + 1}.png').writeAsBytesSync(await pngOf(im));
        }
        File('${dir.path}/${(n + 1).toString().padLeft(2, '0')}-$id-$tag.docx').writeAsBytesSync(formDocx(d, v, emblem, fontRegular: reg));
      }
    }
    for (final id in [kRefundPurchasesId, kRefundCustomsId, kRefundIncomeId]) {
      final sh = refundSheetOf(id)!;
      File('${dir.path}/excel-$id-filled.xlsx').writeAsBytesSync(refundSheetXlsx(sh, _fake(id)));
      File('${dir.path}/excel-$id-blank.xlsx').writeAsBytesSync(refundSheetXlsx(sh, const {}));
    }
  });
}
