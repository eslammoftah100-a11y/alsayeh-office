/// نموذج رقم (1/4) فحص: طلب إلغاء / مد تاريخ الزيارة الميدانية.
library;

import '../form_dsl.dart';
import 'common.dart';

const _t = 'requestType';
const _opts = ['إلغاء', 'مد تاريخ الزيارة الميدانية'];
const _g = 'بيانات الممول';
const _v = 'الزيارة الميدانية';

final formFieldVisit = FormDef(
  id: 'eta-1-4-field-visit',
  title: 'طلب إلغاء / مد تاريخ الزيارة الميدانية',
  formNo: 'نموذج رقم (1/4) فحص',
  category: 'الفحص',
  sources: ['form1-4-field-visit.jpg'],
  crop: [262, 368, 1012, 1428],
  extraInputs: [
    FInput(key: _t, label: 'نوع الطلب', kind: FKind.choice, options: _opts, group: _v),
  ],
  pages: [
    [
      ...letterhead(931, 402, gap: 29.5, size: 13.5, xs: [931, 906, 932]),
      ...emblemAndNo(366, 399, 68, 'نموذج رقم ( ١/٤ ) فحص', 473, size: 12.5),
      const FRect(313, 499, 122, 53, width: 1.3),
      const FLabeled(427, 502, 'رقم الوارد:', '', 330, size: 12.5, input: false),
      const FText(427, 523, 'التاريخ:   /   / ٢٠م.', size: 12.5),
      const FText(628, 502, 'طلـــب', size: 28, bold: true, align: FAlign.center),
      const FMark(765, 559, 8.5, key: _t, option: 'إلغاء', square: true, width: 0.9),
      const FText(753, 551, 'إلغاء', size: 18, bold: true),
      const FMark(694, 559, 8.5, key: _t, option: 'مد تاريخ الزيارة الميدانية', square: true, width: 0.9),
      const FText(692, 551, 'مد تاريخ الزيارة الميدانية', size: 18, bold: true),
      const FLabeled(950, 629, 'السيد الأستاذ / رئيس مأمورية :', 'office', 412, size: 16, bold: true, vsize: 14, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(691, 679, 'تحية طيبة وبعد ،،،', size: 15.5, bold: true),
      const FLabeled(951, 719, 'الاسم:', 'taxpayer', 652, size: 12.5, bold: true, src: FSrc.taxpayer, inputLabel: 'اسم الممول', group: _g),
      const FText(650, 719, 'رقم التسجيل الضريبي :', size: 12.5),
      const FSlots(334, 719, 176, 28, key: 'regNo', sep: '–', src: FSrc.regNo, sepAt: [0.27, 0.70], size: 12.5),
      const FText(951, 770, 'بالإشارة إلى إخطاركم الخاص بتحديد موعد إجراء الفحص الميداني يوم', size: 12, bold: true),
      const FField('visitDay', 'يوم الفحص الميداني المحدد', 630, 770, 80, size: 12, group: _v, empty: '...................', align: FAlign.center),
      const FText(500, 770, 'بتاريخ', size: 12, bold: true),
      const FField('visitDate', 'تاريخ الفحص الميداني المحدد', 465, 770, 135, size: 12, kind: FKind.date, group: _v, empty: '/       /      ٢٠م', align: FAlign.center),
      const FText(951, 800, 'وذلك عن الفترة من', size: 12, bold: true),
      const FField('periodFrom', 'الفترة من', 826, 800, 84, size: 12, kind: FKind.date, group: _v, empty: '/      /    ٢٠', align: FAlign.center),
      const FText(738, 800, 'إلى', size: 12, bold: true),
      const FField('periodTo', 'الفترة إلى', 716, 800, 92, size: 12, kind: FKind.date, group: _v, empty: '/      /    ٢٠.', align: FAlign.center),
      const FText(951, 839, 'أرجو من سيادتكم التكرم بالموافقة على مد تاريخ الزيارة الميدانية:', size: 12, bold: true),
      const FText(951, 877, 'ليصبح موعد الزيارة الميدانية يوم', size: 12, bold: true),
      const FField('newDay', 'اليوم المطلوب للزيارة', 762, 877, 104, size: 12, group: _v, empty: '........................', align: FAlign.center),
      const FText(651, 877, 'الموافق', size: 12, bold: true),
      const FField('newDate', 'التاريخ المطلوب للزيارة', 607, 877, 75, size: 12, kind: FKind.date, group: _v, empty: '/    /    ٢٠م.', align: FAlign.center),
      const FText(951, 913, 'وذلك للأسباب الآتية:', size: 12, bold: true),
      for (final (i, y) in [(1, 964.0), (2, 997.0), (3, 1035.0)]) ...[
        FText(942, y, ['١.', '٢.', '٣.'][i - 1], size: 11.5),
        FLabeled(921, y, '', 'reason$i', 547, size: 12, gap: 0, inputLabel: 'السبب $i', group: 'الأسباب'),
      ],
      const FText(735, 1080, 'وتفضلوا بقبول فائق الاحترام ،،،', size: 15.5, bold: true),
      ...signerBlock(
        headX: 467,
        headY: 1129,
        x: 546,
        y: 1162,
        step: 24.4,
        xEnd: 355,
        rows: kSignerRows,
        size: 12,
      ),
      const FText(950, 1381, '*  في حالة تغيير موعد الزيارة الميدانية يتم تحديد الموعد الجديد خلال مدة أقصاها ( ....... يوم ) من التاريخ المحدد من قبل المأمورية.', size: 11.5),
    ],
  ],
);
