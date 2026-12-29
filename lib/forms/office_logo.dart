/// 1.45: شعار المكتب أعلى الصفحة الأولى من قوالب الطلبات (قراره 2026-12-29).
/// شعار المصلحة وكل ما في النموذج يبقى كما هو؛ لكل قالب موضع في المساحة الفارغة أعلاه
/// لا يلمس أي نص أو خط أو خانة حتى مع ملء الخانات لأقصى عدد حروف (test/v145_test.dart).
/// الطباعة والإخراج «بشعار المكتب» أو «بدون شعار المكتب» حسب اختيار العضو.
library;

/// موضع الشعار بنقاط صفحة A4 من أعلى يسار الصفحة: [x] و[y] الركن الأعلى الأيسر، و[h] الارتفاع.
class LogoBox {
  const LogoBox(this.x, this.y, this.h);
  final double x, y, h;
  double get w => h * kOfficeLogoAspect;
}

/// عرض الشعار على ارتفاعه (assets/images/office_logo.png بلا حواف شفافة).
const double kOfficeLogoAspect = 794 / 708;

/// الرأس المعتاد (الترويسة يميناً وشعار المصلحة يساراً): أعلى المنتصف على مستوى شعار المصلحة.
const LogoBox kOfficeLogoTopCenter = LogoBox(262.1, 13, 65);

/// المواضع المعتمدة (logo-on-templates، بعد تعديلاته على 4 دفعات و1 و2 تسجيل وقوالب رد الضريبة).
const Map<String, LogoBox> kOfficeLogoBoxes = {
  'dispute-termination': kOfficeLogoTopCenter,
  'eta-1-4-field-visit': kOfficeLogoTopCenter,
  'eta-1-accounts': kOfficeLogoTopCenter,
  'eta-1-appeal-petition': kOfficeLogoTopCenter,
  'eta-4-registration-replacement': kOfficeLogoTopCenter,
  'eta-5-registration-renew': kOfficeLogoTopCenter,
  'eta-6-appeal-settlement': kOfficeLogoTopCenter,
  'eta-6-registration-data-change': kOfficeLogoTopCenter,
  'eta-advance-1-request': LogoBox(256.1, 13, 65),
  // أعلى منتصف الصفحة داخل الإطار.
  'eta-advance-4-withdrawal': LogoBox(264.1, 20, 60),
  // العنوان في أعلى المنتصف: بجانب شعار المصلحة وعلى مستواه.
  'eta-1-registration-natural-persons': LogoBox(140.1, 18, 56),
  'eta-2-registration-legal-entities': LogoBox(131.1, 16.5, 56),
  'eta-25-cessation': LogoBox(142.1, 13, 65),
  // بلا ترويسة ولا شعار مصلحة: أعلى اليسار.
  'eta-ereceipt-1-authorization': LogoBox(28.1, 22, 60),
  'eta-ereceipt-2-voluntary': LogoBox(39.9, 73, 55),
  'eta-refund-1-declaration': LogoBox(40.1, 31, 60),
  'eta-refund-2-accountant': LogoBox(40.1, 42.5, 60),
  'eta-refund-3-purchases': LogoBox(40.1, 20, 60),
  'eta-refund-4-customs': LogoBox(28.1, 15, 60),
  'eta-refund-5-income': LogoBox(28.1, 15, 60),
  // 1.47: أعلى المنتصف بين الترويسة وشعار المصلحة.
  'law6-no-invoice-declaration': LogoBox(40.1, 20, 60),
  'eta-10-1-simplified-request': LogoBox(272.8, 40, 44),
  'eta-11-1-simplified-withdrawal': LogoBox(275.2, 70, 40),
};

/// موضع الشعار في قالب. القالب المضاف من التطبيق (الترويسة وشعار المصلحة كالرأس المعتاد) أعلى المنتصف.
LogoBox officeLogoBox(String formId) => kOfficeLogoBoxes[formId] ?? kOfficeLogoTopCenter;
