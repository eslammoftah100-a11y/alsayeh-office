/// نموذج رقم (4) تسجيل: طلب استخراج بدل فاقد / تالف من البطاقة الضريبية / شهادة التسجيل.
library;

import '../form_dsl.dart';
import 'common.dart';

const _g = 'بيانات الممول';
const _r = 'الطلب';

final formReplacement = FormDef(
  id: 'eta-4-registration-replacement',
  title: 'طلب استخراج بدل فاقد / تالف من البطاقة الضريبية / شهادة التسجيل',
  formNo: 'نموذج رقم (4) تسجيل',
  category: 'التسجيل',
  sources: ['form4-replacement-card.jpg'],
  crop: [262, 368, 1012, 1428],
  extraInputs: [
    FInput(key: 'replaceType', label: 'نوع البدل', kind: FKind.choice, options: ['بدل فاقد', 'بدل تالف من'], group: _r),
    FInput(key: 'docType', label: 'المستند', kind: FKind.choice, options: ['البطاقة الضريبية', 'شهادة التسجيل'], group: _r),
    FInput(key: 'branchType', label: 'مركز رئيسي أو فرع', kind: FKind.choice, options: ['مركز رئيسي', 'فرع'], group: _r),
  ],
  pages: [
    [
      ...letterhead(933, 404, gap: 32, size: 13.5, xs: [933, 910, 936]),
      ...emblemAndNo(382, 391, 68, 'نموذج رقم ( ٤ ) تسجيل', 466, size: 12.5),
      const FRect(313, 506, 147, 59, width: 1.3),
      const FLabeled(452, 509, 'طلب رقم:', '', 335, size: 12, input: false),
      const FText(452, 540, 'تاريخ الطلب :   /   /   ٢٠م', size: 12),
      const FText(638, 498, 'طلـــب', size: 28, bold: true, align: FAlign.center),
      const FText(638, 538, 'استخراج بدل فاقد / تالف', size: 17, bold: true, align: FAlign.center),
      const FText(638, 570, 'من البطاقة الضريبية / شهادة التسجيل', size: 17, bold: true, align: FAlign.center),
      const FLabeled(953, 600, 'السيد الأستاذ/ رئيس مأمورية :', 'office', 425, size: 16.5, bold: true, vsize: 14, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(699, 640, 'تحية طيبة وبعد ،،،', size: 15.5, bold: true),
      const FLabeled(954, 690, 'اسم الممول :', 'taxpayer', 662, size: 17, bold: true, vsize: 13, src: FSrc.taxpayer, group: _g),
      const FText(654, 694, 'رقم تسجيل ضريبي :', size: 13),
      const FSlots(321, 695, 213, 24, key: 'regNo', sep: '—', src: FSrc.regNo, sepAt: [0.26, 0.69], size: 12.5),
      const FText(955, 720, 'برجاء التكرم بالموافقة على استخراج:', size: 13, bold: true),
      // الاختيارات
      const FMark(934, 773, 20, h: 11, key: 'replaceType', option: 'بدل فاقد', square: true, width: 1),
      const FText(922, 765, 'بدل فاقد', size: 13.5, bold: true),
      const FMark(838, 773, 22, h: 11, key: 'replaceType', option: 'بدل تالف من', square: true, width: 1),
      const FText(827, 765, 'بدل تالف من', size: 13.5, bold: true),
      const FMark(720, 772, 13, key: 'docType', option: 'البطاقة الضريبية', width: 1),
      const FText(712, 765, 'البطاقة الضريبية', size: 13.5, bold: true),
      const FMark(589, 772, 13, key: 'docType', option: 'شهادة التسجيل', width: 1),
      const FText(582, 765, 'شهادة التسجيل', size: 13.5, bold: true),
      const FMark(459, 774, 10, key: 'branchType', option: 'مركز رئيسي', square: true, width: 1),
      const FText(450, 765, 'مركز رئيسي', size: 13.5, bold: true),
      const FMark(459, 807, 10, key: 'branchType', option: 'فرع', square: true, width: 1),
      const FText(452, 799, 'فرع', size: 14, bold: true),
      const FRect(330, 796, 90, 33, width: 1.1),
      const FText(418, 799, 'كود الفرع', size: 7.5, showIf: 'branchCode'),
      const FField('branchCode', 'كود الفرع', 395, 808, 62, size: 12, group: _r, align: FAlign.center),
      const FText(957, 832, 'وذلك للأسباب التالية:', size: 13.5, bold: true),
      const FDots(957, 327, 869, step: 3.2, r: 0.6),
      const FDots(957, 327, 885, step: 3.2, r: 0.6),
      const FDots(957, 327, 901, step: 3.2, r: 0.6),
      const FField('reasons', 'الأسباب', 957, 853, 628, size: 12, kind: FKind.long, lines: 3, lineGap: 16, group: _r),
      const FText(741, 917, 'وتفضلوا بقبول فائق الاحترام ،،،', size: 16, bold: true),
      ...signerBlock(
        headX: 475,
        headY: 964,
        head: 'مقدمـــه :',
        headSize: 15,
        x: 552,
        y: 996,
        step: 25.6,
        xEnd: 357,
        rows: [...kSignerRows, ('التاريــــخ :', 'signDate')],
        size: 12,
      ),
      // الإيصال (تملؤه المأمورية)
      const FLineE(958, 1161, 343, 1161, width: 2.6, style: FLine.dashed),
      const FText(645, 1166, 'إيصال', size: 12, bold: true, align: FAlign.center),
      const FText(963, 1191, 'استلمت أنا / .................................... الموظف بمأمورية ضرائب ......................................', size: 10.5, bold: true),
      const FText(963, 1209, 'الطلب المقدم من السيد / ....................................بشــأن استخــراج بــدل فــاقد / تالـــف مـــن شـهـــادة التســجيل /', size: 10.5, bold: true),
      const FText(963, 1222, 'البطاقة الضريبية مستوفياً المستندات والأوراق المطلوبة.', size: 10.5, bold: true),
      const FText(963, 1240, 'وقيد الطلب برقم ....................................... بتاريخ  :      /      /      ٢٠م', size: 10.5, bold: true),
      const FText(963, 1257, 'التاريخ المحدد لإنجاز الخدمة      /      /      ٢٠م', size: 10.5, bold: true),
      const FText(560, 1294, 'توقيع الموظف المختص', size: 11, bold: true),
      const FText(562, 1322, '(.......................)', size: 11),
      const FText(470, 1322, 'ختم المأمورية', size: 12),
      const FText(963, 1363, 'المستندات المرفقة : ١- في حالة بدل الفاقد : إرفاق محضر شرطة.', size: 11.5),
      const FText(864, 1393, '٢- في حالة التالف : إرفاق صورة البطاقة الضريبية أو شهادة التسجيل.', size: 11.5),
    ],
  ],
);
