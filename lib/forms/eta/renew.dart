/// نموذج رقم (5) تسجيل: طلب تجديد البطاقة الضريبية / شهادة التسجيل.
library;

import '../form_dsl.dart';
import 'common.dart';

const _g = 'بيانات الممول';
const _r = 'الطلب';

final formRenew = FormDef(
  id: 'eta-5-registration-renew',
  title: 'طلب تجديد البطاقة الضريبية / شهادة التسجيل',
  formNo: 'نموذج رقم (5) تسجيل',
  category: 'التسجيل',
  sources: ['form5-renew-card.jpg'],
  crop: [262, 368, 1012, 1428],
  extraInputs: [
    FInput(key: 'docType', label: 'المستند', kind: FKind.choice, options: ['البطاقة الضريبية', 'شهادة التسجيل'], group: _r),
    FInput(key: 'branchType', label: 'مركز رئيسي أو فرع', kind: FKind.choice, options: ['مركز رئيسي', 'فرع'], group: _r),
  ],
  pages: [
    [
      ...letterhead(933, 420, gap: 32.5, size: 13.5, xs: [933, 910, 936]),
      ...emblemAndNo(400, 391, 68, 'نموذج رقم ( ٥ ) تسجيل', 467, size: 12.5),
      const FRect(326, 491, 147, 59, width: 1.3),
      const FLabeled(463, 496, 'طلب رقم :', '', 333, size: 12, input: false),
      const FText(463, 526, 'تاريخ الطلب :   /   /   ٢٠م', size: 12),
      const FText(637, 559, 'طلـــب', size: 28, bold: true, align: FAlign.center),
      const FText(637, 605, 'تجديد البطاقة الضريبية / شهادة التسجيل', size: 17, bold: true, align: FAlign.center),
      const FLabeled(954, 674, 'السيد الأستاذ/ رئيس مأمورية :', 'office', 425, size: 16.5, bold: true, vsize: 14, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(699, 733, 'تحية طيبة وبعد ،،،', size: 15.5, bold: true),
      const FLabeled(954, 784, 'اسم الممول :', 'taxpayer', 557, size: 13.5, src: FSrc.taxpayer, group: _g),
      const FText(956, 820, 'رقم التسجيل الضريبي :', size: 13.5),
      const FSlots(610, 819, 211, 27, key: 'regNo', sep: '—', src: FSrc.regNo, sepAt: [0.27, 0.69], size: 12.5),
      const FText(956, 866, 'برجاء التكرم بالموافقة على تجديد', size: 13.5),
      const FMark(738, 869, 14, key: 'docType', option: 'البطاقة الضريبية', width: 1),
      const FText(730, 865, 'البطاقة الضريبية', size: 13.5, bold: true),
      const FMark(606, 869, 14, key: 'docType', option: 'شهادة التسجيل', width: 1),
      const FText(603, 865, 'شهادة التسجيل', size: 13.5, bold: true),
      const FMark(478, 873, 10, key: 'branchType', option: 'مركز رئيسي', square: true, width: 1),
      const FText(470, 865, 'مركز رئيسي', size: 13.5),
      const FMark(478, 914, 10, key: 'branchType', option: 'فرع', square: true, width: 1),
      const FText(466, 906, 'فرع', size: 14),
      const FRect(346, 907, 90, 32, width: 1.1),
      const FText(435, 910, 'كود الفرع', size: 7.5, showIf: 'branchCode'),
      const FField('branchCode', 'كود الفرع', 410, 919, 62, size: 12, group: _r, align: FAlign.center),
      const FText(642, 951, 'مع خالص التحية ،،،', size: 16, bold: true, align: FAlign.center),
      // الإقرار
      const FRect(320, 1053, 640, 188, width: 2.4, shadow: 6),
      const FPill(607, 1031, 109, 48, 'إقرار', size: 13.5),
      const FText(860, 1084, 'أقر أن البيانات الواردة بالبطاقة الضريبية / شهادة التسجيل المراد تجديدها صحيحة وتحت مسئوليتي', size: 11, bold: true),
      ...signerField(919, 1117, 'اسم مقدم الطلب :', 'signerName', 625),
      ...signerField(605, 1117, 'الصفة :', 'signerRole', 360),
      ...signerField(930, 1148, 'الرقم القومي / جواز السفر :', 'nationalId', 627),
      ...signerField(604, 1148, 'رقم التوكيل :', 'poaNo', 352),
      ...signerField(930, 1180, 'التوقيع :', 'sign', 630),
      ...signerField(602, 1180, 'التاريخ :', 'signDate', 450, dateGap: 60),
    ],
  ],
);
