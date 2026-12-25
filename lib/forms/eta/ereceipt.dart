/// نموذجا منظومة الإيصال الإلكتروني: تفويض التسجيل، وطلب الانضمام التطوعي (أصلاهما أرسلهما أستاذ إسلام 2026-12-25).
/// النص كالأصل مع تصحيح الأخطاء الإملائية والمادية، وسطر «التوقيع» في التفويض، وبلا العلامة المائية (قراره 2026-12-25).
/// المواضع ببكسل الأصل عند 130 نقطة في البوصة.
library;

import '../form_dsl.dart';
import 'notice_kit.dart';

const kReceiptAuthId = 'eta-ereceipt-1-authorization';
const kReceiptJoinId = 'eta-ereceipt-2-voluntary';

const _cat = 'الإيصال الإلكتروني';
const _gCo = 'بيانات الشركة', _gDel = 'بيانات المفوض', _gSign = 'مقدّم الطلب', _gReq = 'بيانات الطلب';

const kSystemKinds = ['الفاتورة', 'الإيصال'];
const kJoinKinds = ['إلزامي', 'تطوعي'];

/// كلمة من اختيارين: مسطّرة إن اختيرت.
List<FE> _opt(double x, double c, String t, String key, double size) => [
  FText(x, nTop(c, size), t, size: size, bold: true, underline: true, showIf: '$key=$t'),
  FText(x, nTop(c, size), t, size: size, bold: true, showIf: '!$key=$t'),
];

FField _v(double x, double xl, double c, String key, String label, double size, {String group = '', FSrc src = FSrc.none, FKind kind = FKind.text, bool center = false, int? limit}) =>
    FField(key, label, x, nTop(c, size), x - xl, size: size, group: group, src: src, kind: kind, centerValue: center, limit: limit, own: true);

// ---------------- تفويض التسجيل ----------------

List<FE> _authRows() {
  const ys = [342.0, 407.0, 474.0, 541.0, 582.0, 683.0, 759.0, 834.0, 909.0, 961.0];
  const l = 170.0, r = 981.0, mid = 654.0, num = 916.0;
  return [
    FRect(l, ys.first, r - l, ys.last - ys.first, width: 1.2),
    for (var i = 1; i < ys.length - 1; i++) FLineE(l, ys[i], r, ys[i], width: 1),
    for (final (a, b) in const [(0, 3), (4, 8)]) ...[
      FLineE(mid, ys[a], mid, ys[b], width: 1),
      FLineE(num, ys[a], num, ys[b], width: 1),
    ],
    for (final (n, c) in const [('1', 376.0), ('2', 443.0), ('3', 510.0), ('4', 621.0), ('5', 721.0), ('6', 796.0), ('7', 868.0)]) nc(948, c, n, 19),
    nt(907, 378, 'رقم تسجيل الشركة', 18, b: true),
    nt(907, 443, 'البريد الإلكتروني للشركة', 18, b: true),
    nt(907, 510, 'رقم موبايل الشركة', 18, b: true),
    nt(975, 553, 'بيانات المفوض:', 18, b: true),
    nt(907, 594, 'اسم مفوض الشركة (باللغة', 18, b: true),
    nt(907, 619, 'العربية)', 18, b: true),
    nt(907, 644, 'اسم مفوض الشركة (باللغة', 18, b: true),
    nt(907, 669, 'الإنجليزية)', 18, b: true),
    nt(907, 720, 'الرقم القومي للمفوض', 18, b: true),
    nt(907, 796, 'رقم موبايل المفوض', 18, b: true),
    nt(907, 871, 'البريد الإلكتروني للمفوض', 18, b: true),
    _v(640, 184, 374.5, 'regNo', 'رقم تسجيل الشركة', 19, group: _gCo, src: FSrc.regNo, kind: FKind.regNo, center: true),
    _v(640, 184, 440.5, 'email', 'البريد الإلكتروني للشركة', 19, group: _gCo, src: FSrc.email, center: true),
    _v(640, 184, 507.5, 'phone', 'رقم موبايل الشركة', 19, group: _gCo, src: FSrc.phone, kind: FKind.number, center: true),
    _v(640, 184, 607, 'delegate', 'اسم المفوض (باللغة العربية)', 19, group: _gDel, center: true),
    _v(640, 184, 657, 'delegateEn', 'اسم المفوض (باللغة الإنجليزية)', 19, group: _gDel, center: true),
    _v(640, 184, 721, 'delegateId', 'الرقم القومي للمفوض', 19, group: _gDel, kind: FKind.number, center: true, limit: 14),
    _v(640, 184, 796, 'delegatePhone', 'رقم موبايل المفوض', 19, group: _gDel, kind: FKind.number, center: true),
    _v(640, 184, 871, 'delegateEmail', 'البريد الإلكتروني للمفوض', 19, group: _gDel, center: true),
    nt(973, 922, 'وذلك في التعامل مع مصلحة الضرائب المصرية فيما يخص تسجيل الشركة وإدارة التعامل مع منظومة (الفاتورة /', 17, b: true),
    nt(973, 947, 'الإيصال) الإلكترونية', 17, b: true),
  ];
}

final formReceiptAuth = FormDef(
  id: kReceiptAuthId,
  title: 'تفويض بالتسجيل في منظومة (الفاتورة / الإيصال) الإلكترونية',
  formNo: 'تفويض تسجيل',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  crop: const [0, 0, 1075, 1521],
  extraInputs: const [
    FInput(key: 'system', label: 'المنظومة', kind: FKind.choice, options: kSystemKinds, group: _gReq),
    FInput(key: 'joinKind', label: 'نوع التسجيل', kind: FKind.choice, options: kJoinKinds, group: _gReq),
  ],
  pages: [
    [
      nr(39, 18, 'Facebook@Tax.Egypt', 14),
      nc(537, 18, 'Youtube@Tax_Egypt', 14, b: false),
      nt(1036, 18, 'Instagram@Tax_Egypt', 14),
      // العنوان قطعاً متتابعة من اليمين، لتسطير المختار
      nt(814, 77, 'تفويض بالتسجيل في منظومة (', 21, b: true),
      ..._opt(558, 77, 'الفاتورة', 'system', 21),
      nt(489, 77, '/', 21, b: true),
      ..._opt(474, 77, 'الإيصال', 'system', 21),
      nt(405, 77, ') الإلكترونية', 21, b: true),
      nt(624, 128, '(', 21, b: true),
      ..._opt(612, 128, 'إلزامي', 'joinKind', 21),
      nt(552, 128, '/', 21, b: true),
      ..._opt(537, 128, 'تطوعي', 'joinKind', 21),
      nt(470, 128, ')', 21, b: true),
      nl(981, 172, 'السيد الأستاذ رئيس مأمورية /', 'office', 427, 20, b: true, name: 'المأمورية', src: FSrc.office, group: _gReq),
      nt(981, 217, 'بعد التحية', 20, b: true),
      nl(981, 262, 'فوضنا نحن شركة /', 'taxpayer', 541, 20, b: true, name: 'اسم الشركة', src: FSrc.taxpayer, group: _gCo),
      nl(527, 262, 'وعنوانها:', 'address', 165, 20, b: true, name: 'عنوان الشركة', src: FSrc.address, group: _gCo),
      nt(981, 308, 'وبيانات الشركة هي :', 20, b: true),
      ..._authRows(),
      nt(981, 975, 'المرفقات (صورة شهادة التسجيل (ق.م) أو صورة البطاقة الضريبية أو وثيقة بيانات حديثة - صورة بطاقة الرقم القومي للمفوض)', 16, b: true),
      nc(283, 1017, 'مقدمه لسيادتكم', 19),
      for (final (i, (label, key, name, kind)) in const [
        ('الاســـــــــم/', 'signerName', 'اسم مقدم التفويض', FKind.text),
        ('الصفــــــــة/', 'signerRole', 'الصفة', FKind.text),
        ('رقم التوكيل (إن وجد)', 'poaNo', 'رقم التوكيل', FKind.text),
        ('الرقم القومي/', 'signerId', 'الرقم القومي', FKind.number),
        ('رقم التليفون/', 'signerPhone', 'رقم التليفون', FKind.number),
      ].indexed)
        nl(449, 1061 + 41.5 * i, label, key, 90, 17, b: true, name: name, kind: kind, group: _gSign),
      nt(449, 1061 + 41.5 * 5, 'التوقيع/', 17, b: true),
      const FDots(373, 90, 1061 + 41.5 * 5 + 6, step: 5, r: 0.8),
      const FRect(626, 1035, 300, 48, width: 1.2),
      nc(776, 1059, 'ختم الشركة', 22, b: false),
      nr(39, 1488, 'Twitter@Tax_Egypt', 14),
      nt(1036, 1488, 'مصلحة الضرائب المصرية', 14),
    ],
  ],
);

// ---------------- طلب الانضمام التطوعي ----------------

List<FE> _table(double l, double r, double split, double top, double h, List<(String, String, String, FSrc, FKind, String)> rows) => [
  FRect(l, top, r - l, h * rows.length, width: 1.2),
  FLineE(split, top, split, top + h * rows.length, width: 1),
  for (var i = 1; i < rows.length; i++) FLineE(l, top + h * i, r, top + h * i, width: 1),
  for (final (i, (label, key, name, src, kind, group)) in rows.indexed) ...[
    nt(r - 10, top + h * (i + .5), label, 17, b: true),
    _v(split - 12, l + 12, top + h * (i + .5), key, name, 18, group: group, src: src, kind: kind, center: true),
  ],
];

final formReceiptJoin = FormDef(
  id: kReceiptJoinId,
  title: 'طلب تطوعي للانضمام لمنظومة الإيصال الإلكتروني',
  formNo: 'طلب انضمام تطوعي',
  category: _cat,
  dense: true,
  dotScale: 1.6,
  crop: const [0, 0, 1105, 1430],
  pages: [
    [
      nr(78, 28, 'www.eta.gov.eg', 15, b: true),
      nt(1023, 28, 'مصلحة الضرائب المصرية', 15, b: true),
      const FRect(46, 46, 1014, 1339, width: 5),
      const FRect(53, 53, 1000, 1325, width: 1.4),
      nc(553, 104, 'طلب تطوعي للانضمام لمنظومة الإيصال الإلكتروني', 24, u: true),
      nt(1003, 160, 'السادة/ مصلحة الضرائب المصرية', 18, b: true),
      nl(485, 160, 'مأمورية', 'office', 197, 18, b: true, name: 'المأمورية', src: FSrc.office, group: _gReq),
      nc(553, 190, 'تحية طيبة وبعد،،،', 18),
      nl(1003, 232, 'مقدمه لسيادتكم شركة /', 'taxpayer', 406, 17, b: true, name: 'اسم الشركة', src: FSrc.taxpayer, group: _gCo),
      nt(997, 275, 'يرجى التكرم بقبول انضمام شركتنا لمنظومة الإيصال الإلكتروني حيث إننا نتعامل مع المستهلك النهائي وبيانات الشركة كالتالي: -', 15.5, b: true),
      nt(1003, 319, 'أولاً بيانات الملف الضريبي:', 20, b: true, u: true),
      ..._table(98, 937, 586, 348, 40, const [
        ('رقم التسجيل الضريبي:', 'regNo', 'رقم التسجيل الضريبي', FSrc.regNo, FKind.regNo, _gCo),
        ('البريد الإلكتروني للشركة:', 'email', 'البريد الإلكتروني للشركة', FSrc.email, FKind.text, _gCo),
        ('رقم هاتف الشركة / محمول الشركة:', 'phone', 'هاتف / محمول الشركة', FSrc.phone, FKind.number, _gCo),
        ('النشاط الرئيسي:', 'activity', 'النشاط الرئيسي', FSrc.activity, FKind.text, _gCo),
        ('عنوان الشركة:', 'address', 'عنوان الشركة', FSrc.address, FKind.text, _gCo),
        ('عدد الفروع:', 'branches', 'عدد الفروع', FSrc.none, FKind.number, _gCo),
        ('عدد الإيصالات الشهرية:', 'receipts', 'عدد الإيصالات الشهرية', FSrc.none, FKind.number, _gCo),
      ]),
      nt(1003, 649, 'ثانياً بيانات المفوض:', 20, b: true, u: true),
      ..._table(102, 936, 596, 671, 40, const [
        ('اسم المسئول:', 'delegate', 'اسم المسئول', FSrc.none, FKind.text, _gDel),
        ('رقم محمول المسئول:', 'delegatePhone', 'رقم محمول المسئول', FSrc.none, FKind.number, _gDel),
        ('إيميل المسئول:', 'delegateEmail', 'إيميل المسئول', FSrc.none, FKind.text, _gDel),
      ]),
      nt(1003, 810, 'ومرفق لسيادتكم طيه صورة المستندات التالية:', 19, b: true, u: true),
      for (final (i, t) in const [
        '- صورة البطاقة الضريبية.',
        '- صورة شهادة تسجيل القيمة المضافة.',
        '- صورة البطاقة الشخصية لصاحب الشأن.',
        '- صورة البطاقة الشخصية للمفوض مرفق بها التوكيل وصورته.',
        '- صورة من المستند البيعي حديثة.',
      ].indexed)
        nt(1003, 850 + 29.5 * i, t, 19, b: true),
      nc(553, 1000, 'وتفضلوا بقبول فائق الاحترام،،،', 23),
      nt(1003, 1043, 'تحريراً في', 17, b: true),
      nd(915, 1043, 780, 'docDate', 'تحريراً في', 17, empty: '      /        /', group: _gReq),
      nc(321, 1083, 'مقدمه لسيادتكم', 17),
      for (final (i, (label, key, name)) in const [
        ('الاسم:', 'signerName', 'اسم مقدم الطلب'),
        ('الصفة:', 'signerRole', 'الصفة'),
      ].indexed)
        nl(497, 1116.0 + 41 * i, label, key, 190, 17, b: true, name: name, group: _gSign),
      nt(497, 1198, 'التوقيع:', 17, b: true),
      const FDots(430, 190, 1204, step: 5, r: 0.8),
      nl(497, 1239, 'رقم التوكيل إن وجد:', 'poaNo', 180, 17, b: true, name: 'رقم التوكيل', group: _gSign),
      const FPill(744, 1133, 189, 102, 'ختم الشركة', size: 16, width: 1.4),
      nr(78, 1402, 'www.eta.gov.eg', 15, b: true),
      nr(534, 1405, 'Facebook@Tax.Egypt', 15, b: true),
      nr(729, 1405, 'Youtube/twitter/instagram@Tax_Egypt', 14, b: true),
    ],
  ],
);
