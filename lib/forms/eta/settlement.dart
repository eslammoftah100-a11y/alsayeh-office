/// نموذج رقم (6) طعن: طلب تسوية أوجه الخلاف وفقاً لأحكام قانون الإجراءات الضريبية الموحد.
library;

import '../form_dsl.dart';
import 'common.dart';

const _tax = 'taxKind';
const _taxOpts = ['ضريبة الدخل', 'ضريبة القيمة المضافة', 'ضريبة الدمغة', 'رسم التنمية'];
const _g = 'بيانات الممول';
const _n = 'الطعن';

final formSettlement = FormDef(
  id: 'eta-6-appeal-settlement',
  title: 'طلب تسوية أوجه الخلاف',
  formNo: 'نموذج رقم (6) طعن',
  category: 'الطعون',
  sources: ['form6-dispute-settlement.jpg'],
  crop: [262, 372, 1012, 1432],
  extraInputs: [
    FInput(key: _tax, label: 'نوع الضريبة', kind: FKind.multi, options: _taxOpts, group: _n),
  ],
  pages: [
    [
      ...letterhead(945, 422, gap: 33, size: 14, xs: [945, 920, 947]),
      ...emblemAndNo(382, 405, 76, 'نموذج رقم ( ٦ ) طعن', 498, size: 12),
      const FRect(320, 521, 145, 89, width: 1.3),
      const FLabeled(457, 526, 'رقم مرجعي:', '', 330, size: 12.5, input: false),
      const FLabeled(457, 551, 'رقم طلب التسوية:', '', 400, size: 12.5, input: false),
      const FText(457, 576, 'تاريخ طلب التسوية :  /  /', size: 12.5, bold: true),
      const FRect(320, 615, 145, 31, width: 1.3),
      const FLabeled(457, 620, 'رقم الطعن :', 'appealNo', 330, size: 12.5, group: _n),
      const FRect(322, 650, 146, 98, width: 1.3),
      for (var i = 0; i < 4; i++) ...[
        FMark(450, 659 + i * 24.5, 10, key: _tax, option: _taxOpts[i], width: 1),
        FText(449, 653 + i * 24.5, _taxOpts[i], size: 12),
      ],
      const FText(656, 606, 'طلب تسوية أوجه الخلاف', size: 27, bold: true, align: FAlign.center),
      const FText(657, 655, 'وفقاً لأحكام قانون الإجراءات الضريبية الموحد', size: 17, bold: true, align: FAlign.center),
      // 1.26: الاسم بخط العنوان وحجمه، ويمتد حتى مربع أنواع الضريبة قبل أن يصغر
      const FLabeled(940, 721, 'السيد الأستاذ / رئيس مأمورية ضرائب :', 'office', 476, size: 16, bold: true, vsize: 16, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(695, 771, 'تحية طيبة وبعد ،،،', size: 16, bold: true),
      const FText(945, 806, 'مقدمه لسيادتكم:', size: 13, bold: true),
      const FLabeled(945, 838, 'اسم الممول / المكلف:', 'taxpayer', 611, size: 12.3, src: FSrc.taxpayer, group: _g),
      const FText(606, 838, 'رقم التسجيل الضريبي :', size: 12.3),
      const FSlots(327, 842, 140, 34, key: 'regNo', src: FSrc.regNo, placeholder: '......./......./.......', size: 12),
      const FLabeled(945, 878, 'النشــاط :', 'activity', 677, size: 12.3, src: FSrc.activity, group: _g),
      const FLabeled(672, 878, 'العنوان :', 'address', 327, size: 12.3, src: FSrc.address, group: _g),
      const FLabeled(945, 915, 'رقم التليفون :', 'phone', 677, size: 12.3, src: FSrc.phone, group: _g),
      const FLabeled(675, 915, 'البريد الإلكتروني :', 'email', 327, size: 12.3, src: FSrc.email, group: _g),
      const FText(945, 952, 'طبقاً للإفادة المرفقة والصادرة من لجنة الطعن المختصة بتاريخ', size: 12.3),
      const FField('committeeDate', 'تاريخ إفادة لجنة الطعن', 690, 952, 92, size: 13, kind: FKind.date, group: _n, empty: '/    /    ٢٠م.', align: FAlign.center),
      const FText(592, 952, 'والمشار بها إلى أن الطعن ليس', size: 12.3),
      const FText(945, 992, 'محجوزاً للقرار.', size: 12.3),
      const FText(945, 1028, 'برجاء اتخاذ اللازم قانوناً نحو تسوية أوجه الخلاف محل الطعن المشار إليه بعاليه.', size: 12.3),
      const FLabeled(945, 1060, 'المنظور أمام لجنة الطعن', 'committee', 607, size: 12.3, gap: 8, inputLabel: 'لجنة الطعن المنظور أمامها', group: _n),
      const FText(945, 1097, 'وذلك عن الفترة : من', size: 12.3),
      const FField('periodFrom', 'الفترة من', 838, 1097, 96, size: 13, kind: FKind.date, group: _n, empty: '/    /    ٢٠م', align: FAlign.center),
      const FText(738, 1097, 'إلى', size: 12.3),
      const FField('periodTo', 'الفترة إلى', 716, 1097, 96, size: 13, kind: FKind.date, group: _n, empty: '/    /    ٢٠م.', align: FAlign.center),
      const FText(740, 1146, 'وتفضلوا بقبول فائق الاحترام ،،،', size: 16, bold: true),
      ...signerBlock(
        headX: 486,
        headY: 1176,
        head: 'مقدمــــه :',
        headSize: 14,
        x: 555,
        y: 1199,
        step: 24.5,
        xEnd: 359,
        rows: const [
          ('الاســــــم :', 'signerName'),
          ('الصفـــــــة :', 'signerRole'),
          ('الرقم القومي :', 'nationalId'),
          ('توكيـل رقم :', 'poaNo'),
          ('التوقيــــع :', 'sign'),
        ],
        size: 12,
      ),
      const FDots(855, 357, 1332, step: 3, r: 0.6),
      const FText(961, 1350, '• على المأمورية إخطار لجنة الطعن المختصة بطلب التسوية لوقف نظر الطعن.', size: 12),
      const FText(961, 1370, '• على المأمورية البت في الطلب خلال ثلاثين يوماً من تاريخ تقديمه.', size: 12),
      const FText(961, 1390, '• على المأمورية إخطار لجنة الطعن خلال خمسة أيام عمل من تاريخ انتهاء الثلاثين يوماً بما تم في الطلب.', size: 12),
    ],
  ],
);
