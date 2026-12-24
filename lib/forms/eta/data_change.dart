/// نموذج رقم (6) تسجيل: طلب تعديل بيانات تسجيل.
library;

import '../form_dsl.dart';
import 'common.dart';

const _g = 'بيانات الممول';

// أعمدة الجدول (من اليمين): م | البيان | إضافة | حذف | تعديل | تاريخه | نوع الفرع | قبل التعديل | بعد التعديل
const _cx = [957.5, 926.5, 823.5, 780.0, 735.0, 684.5, 633.5, 565.0, 443.5, 320.0];
const _rowY = [921.0, 955.0, 986.0, 1016.5, 1047.0, 1090.0];
const _kinds = ['إضافة', 'حذف', 'تعديل'];

List<FE> _row(int i) {
  final n = i + 1;
  final top = _rowY[i];
  final y = top + 5;
  final grp = 'التعديل $n';
  return [
    FText(940, top + 3, ['١', '٢', '٣', '٤', '٥'][i], size: 11, align: FAlign.center),
    FField('item$n', 'البيان', _cx[1] - 3, y, _cx[1] - _cx[2] - 6, size: 10.5, group: grp),
    for (var k = 0; k < 3; k++)
      FMark(
        (_cx[2 + k] + _cx[3 + k]) / 2 - 8,
        top + 6,
        16,
        key: 'kind$n',
        option: _kinds[k],
        square: true,
        width: 0,
      ),
    FField('date$n', 'تاريخه', _cx[5] - 2, y, _cx[5] - _cx[6] - 4, size: 9.5, kind: FKind.date, group: grp, align: FAlign.center),
    FField('branch$n', 'نوع الفرع', _cx[6] - 3, y, _cx[6] - _cx[7] - 6, size: 10, group: grp, align: FAlign.center),
    FField('before$n', 'قبل التعديل', _cx[7] - 3, y, _cx[7] - _cx[8] - 6, size: 10.5, group: grp),
    FField('after$n', 'بعد التعديل', _cx[8] - 3, y, _cx[8] - _cx[9] - 6, size: 10.5, group: grp),
  ];
}

final formDataChange = FormDef(
  id: 'eta-6-registration-data-change',
  title: 'طلب تعديل بيانات تسجيل',
  formNo: 'نموذج رقم (6) تسجيل',
  category: 'التسجيل',
  sources: ['form6-registration-data-change.jpg'],
  crop: [262, 405, 1012, 1465],
  extraInputs: [
    for (var n = 1; n <= 5; n++)
      FInput(key: 'kind$n', label: 'نوع التعديل', kind: FKind.choice, options: _kinds, group: 'التعديل $n'),
  ],
  pages: [
    [
      ...letterhead(939, 452, gap: 28.5, size: 12, bold: false, xs: [939, 925, 939]),
      ...emblemAndNo(399, 439, 64, 'نموذج رقم ( ٦ ) تسجيل', 512, size: 12),
      const FRect(327, 535, 143, 57, width: 1.2),
      const FLabeled(466, 540, 'طلب رقم :', '', 340, size: 11.5, input: false),
      const FText(466, 569, 'تاريخ الطلب :   /   /   ٢٠م', size: 11.5),
      const FText(653, 543, 'طلـــب', size: 26, bold: true, align: FAlign.center),
      const FText(647, 597, 'تعديل بيانات تسجيل', size: 21, bold: true, align: FAlign.center),
      const FLabeled(946, 640, 'السيد الأستاذ / رئيس مأمورية :', 'office', 462, size: 13, bold: true, vsize: 12.5, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(704, 677, 'تحية طيبة وبعد،،،', size: 14, bold: true),
      const FLabeled(946, 719, 'اسم الممول :', 'taxpayer', 655, size: 13, bold: true, vsize: 12.5, src: FSrc.taxpayer, group: _g),
      const FText(653, 720, 'رقم التسجيل الضريبي :', size: 13, bold: true),
      const FSlots(339, 718, 172, 28, key: 'regNo', sep: '—', src: FSrc.regNo, sepAt: [0.25, 0.68], size: 12),
      const FText(947, 755, 'رجاء التفضل بالموافقة على تعديل بيانات تسجيلي طبقاً لما يلي:', size: 12.5, bold: true),
      const FText(649, 786, 'التعديلات المطلوب إثباتها', size: 17, bold: true, align: FAlign.center),
      // الجدول
      const FRect(320, 831, 637.5, 260, width: 2.6),
      const FRect(324.5, 835.5, 628.5, 251, width: 0.8),
      const FLineE(320, 921, 957.5, 921, width: 2.2),
      // 1.29: الخط الثاني من الخط المزدوج في PDF فقط؛ في Word كان يصنع صفاً رفيعاً يقسم الصف الأول
      const FLineE(320, 924.5, 957.5, 924.5, width: 0.8, pdfOnly: true),
      for (final y in [955.0, 986.0, 1016.5, 1047.0]) FLineE(320, y, 957.5, y, width: 0.8),
      const FLineE(633.5, 876.5, 823.5, 876.5, width: 0.8),
      for (var c = 1; c < 9; c++)
        FLineE(_cx[c], c >= 3 && c <= 5 ? 876.5 : 831, _cx[c], 1091, width: 0.8),
      const FText(940, 861, 'م', size: 11, bold: true, align: FAlign.center),
      const FText(875, 861, 'البيان', size: 11, bold: true, align: FAlign.center),
      const FText(728.5, 838, 'نوع التعديل', size: 11.5, bold: true, align: FAlign.center),
      const FText(801.5, 882, 'إضافة', size: 11, bold: true, align: FAlign.center),
      const FText(757.5, 882, 'حذف', size: 11, bold: true, align: FAlign.center),
      const FText(710, 882, 'تعديل', size: 11, bold: true, align: FAlign.center),
      const FText(659, 882, 'تاريخه', size: 11, bold: true, align: FAlign.center),
      const FText(599, 836, 'نوع الفرع', size: 11, bold: true, align: FAlign.center),
      const FText(599, 861, 'في حالة', size: 11, bold: true, align: FAlign.center),
      const FText(599, 884, 'إضافة فرع', size: 11, bold: true, align: FAlign.center),
      const FText(504, 861, 'قبل التعديل', size: 11, bold: true, align: FAlign.center),
      const FText(382, 861, 'بعد التعديل', size: 11, bold: true, align: FAlign.center),
      for (var i = 0; i < 5; i++) ..._row(i),
      // الإقرار
      const FRect(330, 1123, 622, 140, width: 2.2, shadow: 6),
      const FPill(612, 1101, 103, 43, 'إقرار', size: 13),
      const FText(749, 1149, 'أقر أن البيانات عاليه صحيحة وتحت مسئوليتي', size: 11, bold: true),
      ...signerField(918, 1176, 'اسم مقدم الطلب :', 'signerName', 637, size: 10.5),
      ...signerField(622, 1176, 'الصفة :', 'signerRole', 385, size: 10.5),
      ...signerField(935, 1205, 'الرقم القومي / جواز السفر :', 'nationalId', 640, size: 10.5),
      ...signerField(620, 1205, 'رقم التوكيل :', 'poaNo', 368, size: 10.5),
      ...signerField(935, 1236, 'التوقيع :', 'sign', 643, size: 10.5),
      ...signerField(620, 1236, 'التاريخ :', 'signDate', 480, size: 10.5, dateGap: 55),
      const FText(957, 1281, '*   البيان يشمل جميع البنود الواردة بطلب التسجيل بما فيها إضافة فرع أو حذف فرع أو تعديل اختيار المؤشر الموسمي، عدا تعديل الكيان القانوني', size: 10.5),
      const FText(940, 1301, 'فيتم التقدم بطلب تسجيل جديد.', size: 10.5),
      const FText(957, 1318, '** في حالة إضافة سيارات أجرة / نقل يتم استيفاء طلب التسجيل الخاص بها نموذج رقم ( ١/ ١ ).', size: 10.5),
      const FText(957, 1348, '*** في حالة الرغبة للمحاسبة وفقاً لقانون تنمية المشروعات المتوسطة والصغيرة ومتناهية الصغر يتم إرفاق الشهادة المؤيدة له.', size: 10.5),
    ],
  ],
);
