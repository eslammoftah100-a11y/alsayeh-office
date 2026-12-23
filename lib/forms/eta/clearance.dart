/// نموذج رقم (1) حسابات ممولين: طلب إصدار شهادة الموقف الضريبي / براءة الذمة.
library;

import '../form_dsl.dart';
import 'common.dart';

const _cert = 'certType';
const _certOpts = ['الموقف الضريبي', 'براءة الذمة'];

final formClearance = FormDef(
  id: 'eta-1-accounts',
  title: 'طلب إصدار شهادة الموقف الضريبي / براءة الذمة',
  formNo: 'نموذج رقم (1) حسابات ممولين',
  category: 'حسابات الممولين',
  sources: ['form1-tax-status-clearance.jpg'],
  crop: [262, 372, 1012, 1432],
  extraInputs: [
    FInput(
      key: _cert,
      label: 'نوع الشهادة',
      kind: FKind.choice,
      options: _certOpts,
    ),
  ],
  pages: [
    [
      ...letterhead(931, 450, gap: 31, size: 13.5),
      ...emblemAndNo(394, 411, 72, 'نموذج رقم ( ١ ) حسابات ممولين', 503),
      const FRect(326, 527, 143, 61, width: 1.3),
      const FLabeled(462, 535, 'طلب رقم :', '', 355, size: 12.5, input: false),
      const FText(462, 563, 'التاريخ :   /   /   ٢٠م.', size: 12.5),
      // العنوان
      const FText(646, 590, 'طلـــب', size: 27, bold: true, align: FAlign.center),
      const FText(852, 634, 'إصدار شهادة', size: 22, bold: true),
      const FMark(722, 642, 14, key: _cert, option: 'الموقف الضريبي'),
      const FText(721, 634, 'الموقــف الضريبي', size: 22, bold: true),
      const FMark(537, 642, 14, key: _cert, option: 'براءة الذمة'),
      const FText(536, 634, 'براءة الذمة', size: 22, bold: true),
      // المخاطَب
      const FLabeled(
        946,
        716,
        'السيد الأستاذ رئيس مأمورية :',
        'office',
        441,
        size: 16.5,
        bold: true,
        vsize: 15,
        src: FSrc.office,
        inputLabel: 'المأمورية',
      ),
      const FText(700, 759, 'تحية طيبة وبعد ،،،', size: 15, bold: true),
      const FLabeled(944, 801, 'اسم الممول :', 'taxpayer', 452, size: 14, src: FSrc.taxpayer),
      const FText(944, 840, 'رقم التسجيل :', size: 14, bold: true),
      const FSlots(665, 834, 199, 26, key: 'regNo', sep: '/', src: FSrc.regNo, sepAt: [0.34, 0.67]),
      // نص الطلب
      const FText(944, 899, 'برجاء التكرم بالموافقة على إصدار شهادة', size: 14),
      const FMark(692, 905, 14, key: _cert, option: 'الموقف الضريبي'),
      const FText(690, 899, 'الموقف الضريبي', size: 14),
      const FMark(567, 905, 14, key: _cert, option: 'براءة الذمة'),
      const FText(564, 899, 'براءة الذمة الخاصة بي ، وذلك', size: 14),
      const FLabeled(
        944,
        930,
        'لتقديمها إلى',
        'presentTo',
        590,
        size: 14,
        inputLabel: 'لتقديمها إلى',
        tail: '.',
      ),
      const FText(735, 970, 'وتفضلوا بقبول فائق الاحترام ،،،', size: 15, bold: true),
      ...signerBlock(
        headX: 476,
        headY: 1045,
        x: 552,
        y: 1076,
        step: 24.5,
        xEnd: 366,
        rows: [...kSignerRows, ('التاريـــــخ :', 'signDate')],
      ),
    ],
  ],
);
