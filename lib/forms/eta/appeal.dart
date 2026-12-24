/// نموذج رقم (1) طعن: صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد.
/// قالب واحد لكل النماذج المطعون عليها؛ يتغير «على النموذج رقم ( … )» فقط.
/// الشكل مأخوذ من عيّنتين مملوءتين أرسلهما المالك (بلا أي من بياناتهما).
library;

import '../form_dsl.dart';

/// النماذج المطعون عليها (قائمة افتراضية؛ «إضافة جديد» يضيف لها من التطبيق).
const kAppealFormTypes = ['19 ض', '38 مرتبات', '19 دمغة', '15 قيمة مضافة', '8 عقاري', '5 تحصيل جبري'];
const kAppealTaxTypes = ['ضريبة الدخل', 'ضريبة القيمة المضافة', 'ضريبة الدمغة', 'رسم التنمية'];

const _g = 'بيانات الممول';
const _f = 'النموذج المطعون عليه';
const _b = 'متن الطعن';
const _sg = 'مقدّم الطلب';
const _body = 28.0;

FBlock _head(String t, String key) => FBlock(text: t, key: key, onlyIfFilled: true, size: 27, bold: true, underline: true, before: 26, group: _b, label: '');
FBlock _para(String key, String label) => FBlock(key: key, label: label, onlyIfFilled: true, size: _body, justify: true, before: 8, group: _b);

final formAppeal = FormDef(
  id: 'eta-1-appeal-petition',
  title: 'صحيفة طعن وفقاً لأحكام قانون الإجراءات الضريبية الموحد',
  formNo: 'نموذج رقم (1) طعن',
  category: 'الطعون',
  sources: ['form1-appeal-petition-filled-sample.png', 'form1-appeal-on-form5-collection-sample-p1.jpg'],
  crop: [0, 0, 1485, 2100],
  extraInputs: const [
    FInput(key: 'formType', label: 'على النموذج رقم', kind: FKind.choice, options: kAppealFormTypes, group: _f),
    FInput(key: 'taxType', label: 'نوع الضريبة', kind: FKind.choice, options: kAppealTaxTypes, group: _f),
    FInput(key: 'noticeDate', label: 'تاريخ الإخطار بالنموذج', kind: FKind.date, group: _f),
    FInput(key: 'receiptDate', label: 'تاريخ استلام النموذج', kind: FKind.date, group: _f),
    FInput(key: 'diff', label: 'الفروق الضريبية', kind: FKind.amount, group: _f, words: true),
    // 1.25: الفترة سنتان فقط «من / إلى»
    FInput(key: 'yearFrom', label: 'عن الفترة من سنة', kind: FKind.year, group: _f),
    FInput(key: 'yearTo', label: 'إلى سنة', kind: FKind.year, group: _f),
  ],
  years: const [FYears('period', 'yearFrom', 'yearTo')],
  pages: [
    [
      // الترويسة أعلى اليمين
      const FText(1225, 84, 'جمهورية مصر العربية', size: 30, bold: true, align: FAlign.center),
      const FText(1225, 128, 'وزارة المالية', size: 30, bold: true, align: FAlign.center),
      const FText(1225, 167, 'مصلحة الضرائب المصرية', size: 30, bold: true, align: FAlign.center),
      // الشعار ورقم النموذج أعلى اليسار
      const FEmblem(158, 26, 160),
      const FText(238, 190, 'نموذج رقم (1) طعن', size: 28, bold: true, align: FAlign.center),
      // مربع البيانات الإدارية
      const FRect(23, 249, 340, 151, width: 2),
      const FText(348, 262, 'رقم مرجعي : ..................', size: 25, bold: true),
      const FText(348, 293, 'صحيفة طعن رقم: ............', size: 25, bold: true),
      const FText(348, 324, 'تاريخ الإيداع :    /    /    20م', size: 25, bold: true),
      // مربع نوع الضريبة
      const FRect(23, 420, 340, 202, width: 2),
      for (final (i, t) in kAppealTaxTypes.indexed) ...[
        FMark(326, 438 + i * 42.3, 14, key: 'taxType', option: t, width: 1.6),
        FText(300, 426 + i * 42.3, t, size: 25),
      ],
      // العنوان
      const FText(714, 326, 'صحيفـة طعـن', size: 48, bold: true, align: FAlign.center),
      const FText(717, 389, 'وفقاً لأحكام قانون الإجراءات الضريبية الموحد', size: 37, bold: true, align: FAlign.center),
      const FText(940, 440, 'على النموذج رقم', size: 34, bold: true),
      const FText(688, 440, '(', size: 34, bold: true),
      const FField('formType', 'على النموذج رقم', 672, 444, 128, size: 30, kind: FKind.choice, options: kAppealFormTypes, group: _f, align: FAlign.center, empty: '……'),
      const FText(540, 440, ')', size: 34, bold: true),
      const FLineE(526, 488, 692, 488, width: 2.2),
      // المرسل إليه
      // 1.26: الاسم بخط العنوان وحجمه، ويمتد حتى مربع أنواع الضريبة قبل أن يصغر
      const FLabeled(1382, 540, 'السيد الأستاذ / رئيس مأمورية', 'office', 378, size: 40, bold: true, vsize: 40, gap: 12, src: FSrc.office, inputLabel: 'المأمورية', group: _g),
      const FText(845, 662, 'تحية طيبة وبعد ،،،', size: 30, bold: true),
      // المتن المتدفق
      FFlow(
        712,
        x1: 1382,
        x2: 130,
        [
          const FBlock(text: 'أتقدم بطعني هذا برجاء إحالته إلى اللجنة الداخلية .', size: _body, bold: true, before: 0),
          const FBlock(
            size: _body,
            bold: false,
            before: 20,
            group: _g,
            pairs: [
              FPair('اسم الممول / المكلف :', 'taxpayer', src: FSrc.taxpayer, inputLabel: 'اسم الممول / المكلف', big: true),
              FPair('رقم التسجيل الضريبي :', 'regNo', src: FSrc.regNo, at: 0.46, inputLabel: 'رقم التسجيل الضريبي', big: true),
            ],
          ),
          const FBlock(size: _body, bold: false, before: 14, group: _g, pairs: [FPair('رقم الملف الضريبي :', 'fileNo', src: FSrc.fileNo, inputLabel: 'رقم الملف الضريبي', big: true)]),
          const FBlock(
            size: _body,
            bold: false,
            before: 14,
            group: _g,
            pairs: [
              FPair('النشاط :', 'activity', src: FSrc.activity, inputLabel: 'النشاط', big: true),
              FPair('الكيان القانوني :', 'entity', src: FSrc.entity, at: 0.46, inputLabel: 'الكيان القانوني', big: true),
            ],
          ),
          const FBlock(size: _body, bold: false, before: 14, group: _g, pairs: [FPair('المقيم في :', 'address', src: FSrc.address, inputLabel: 'العنوان (المقيم في)', big: true)]),
          const FBlock(
            size: _body,
            bold: false,
            before: 14,
            group: _g,
            pairs: [
              FPair('رقم التليفون :', 'phone', src: FSrc.phone, inputLabel: 'رقم التليفون', big: true),
              FPair('البريد الإلكتروني :', 'email', src: FSrc.email, at: 0.46, inputLabel: 'البريد الإلكتروني', big: true),
            ],
          ),
          // بيانات النموذج المطعون عليه (تظهر عند ملئها فقط)
          const FBlock(text: 'تاريخ الإخطار بالنموذج ( {formType} ) : {noticeDate} م', onlyIfFilled: true, size: 28, bold: true, before: 26),
          const FBlock(text: 'وتم استلام النموذج بتاريخ {receiptDate}', onlyIfFilled: true, size: 28, bold: true, before: 8),
          const FBlock(text: 'بفروق ضريبية قدرها : {diff!w} .', onlyIfFilled: true, size: 28, bold: true, before: 8),
          const FBlock(text: 'عن الفترة : {period}', onlyIfFilled: true, size: 28, bold: true, before: 8),
          // الأقسام الحرة (لا تظهر فارغة)
          FBlock(text: 'الموضوع', key: 'subject', onlyIfFilled: true, size: 28, bold: true, underline: true, align: FAlign.center, before: 26, group: _b),
          _para('subject', 'الموضوع'),
          _head('أولاً : الناحية الشكلية', 'formal'),
          _para('formal', 'أولاً: الناحية الشكلية'),
          _head('ثانياً : الناحية الموضوعية : أوجه الخلاف / أسباب الطعن :', 'grounds'),
          _para('grounds', 'ثانياً: الناحية الموضوعية (أوجه الخلاف / أسباب الطعن)'),
          _head('ثالثاً : الطلبات :-', 'requests'),
          _para('requests', 'ثالثاً: الطلبات'),
          // الختام
          const FBlock(text: 'وتفضلوا بقبول فائق الاحترام ،،،', size: 30, bold: true, align: FAlign.center, before: 34),
          const FBlock(pairs: [FPair('مقدمه لسيادتكم', '', at: 0.67, dots: false)], size: 27, bold: true, before: 26),
          const FBlock(size: 25, bold: true, before: 6, group: _sg, pairs: [FPair('الاســــــم :', 'signerName', src: FSrc.signerName, at: 0.6, inputLabel: 'اسم مقدّم الطلب', big: true)]),
          const FBlock(size: 25, bold: true, before: 2, group: _sg, pairs: [FPair('الصفــــة :', 'signerRole', src: FSrc.signerRole, at: 0.6, inputLabel: 'صفة مقدّم الطلب')]),
          const FBlock(size: 25, bold: true, before: 2, group: _sg, pairs: [FPair('الرقم القومي :', 'nationalId', at: 0.6, inputLabel: 'الرقم القومي لمقدّم الطلب')]),
          const FBlock(size: 25, bold: true, before: 2, pairs: [FPair('التوقيـــــع :', '', at: 0.6)]),
          const FBlock(size: 25, bold: true, before: 2, group: _sg, pairs: [FPair('تحـــريراً في :', 'signDate', kind: FKind.date, at: 0.6, inputLabel: 'تحريراً في')]),
          // الحواشي الأربع (في آخر كل طعن)، بإملاء مصحَّح بقراره 2026-12-23
          const FBlock(rule: true, before: 26),
          const FBlock(text: 'يتم الطعن من أصل وثلاث صور يودعها الممول / المكلف المأمورية المختصة، وتسلم إحداها للممول / المكلف.', size: 21, bold: true, bullet: true, before: 6),
          const FBlock(text: 'حال عدم كفاية المساحة المخصصة بالصحيفة لإثبات أوجه الخلاف / أسباب الطعن يسمح للطاعن بتقديم مذكرة بأسباب الطعن.', size: 21, bold: true, bullet: true, before: 6),
          const FBlock(text: 'لا يعتد بالطعن الذي لا يتضمن أوجه الخلاف على وجه الدقة عند نظر الطعن أمام اللجنة الداخلية.', size: 21, bold: true, bullet: true, before: 6),
          const FBlock(text: 'على المأمورية المختصة موافاة اللجنة الداخلية خلال 15 يوماً على الأكثر من تاريخ إيداع صحيفة الطعن بملف الممول / المكلف والأوراق والمستندات مشفوعة بمذكرة الرد على أسباب الطعن.', size: 21, bold: true, bullet: true, before: 6),
        ],
      ),
    ],
  ],
);
