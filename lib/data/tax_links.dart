/// 1.34: «دليل مصلحة الضرائب»: روابط المصلحة الرسمية العامة بأقسامها، والاتصال.
/// روابط عامة غير مشفرة، يراها كل الأعضاء، ويعدّلها المالك ومدير المكتب.
/// الجاهز منها في الكود (كل رابط تحقّقتُ من صفحته)، والسجلات تحمل الإضافات وتعديل الجاهز أو إخفاءه.
library;

const kTaxLinkGroups = ['الدخول', 'الفاتورة والإيصال', 'المراجع', 'الدعم'];

/// قسم تبويب «الاتصال»: الأرقام (tel:) والبريد (mailto:) والصفحات.
const kTaxContactGroup = 'الاتصال';

/// قسم تبويب «التطبيقات»: تطبيقات الموبايل بروابط تحميلها، ولكل منها تصنيف.
const kTaxAppsGroup = 'التطبيقات';
const kAppOfficial = 'رسمي';
const kAppHelper = 'مساعد';
const kAppTypes = [kAppOfficial, kAppHelper];

const kTaxHotline = '16395';

class TaxLink {
  TaxLink({
    required this.id,
    this.group = 'الدخول',
    this.title = '',
    this.url = '',
    this.desc = '',
    this.icon = 'portal',
    this.img = '',
    this.caption = '',
    this.system = false,
    this.appType = '',
    this.hidden = false,
    this.builtIn = false,
    this.createdBy = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  String id;
  String group;
  String title;
  String url;
  String desc;

  /// رمز من مجموعة الرموز الجاهزة ([kTaxLinkIcons]).
  String icon;

  /// صورة من الهاتف (صغيرة، base64)؛ تغلب الرمز إن وُجدت.
  String img;

  /// كلمة صغيرة تحت الرمز تميّز الموقع (اختيارية).
  String caption;

  /// منظومة تظهر في اختيار المنظومة عند إضافة حساب في «مدير الحسابات».
  bool system;

  /// للتطبيقات: «رسمي» أو «مساعد»، ويظهر تحت التطبيق بين قوسين.
  String appType;

  /// رابط جاهز حذفه المالك أو المدير: يبقى سجله مخفياً حتى لا يعود.
  bool hidden;

  /// من الروابط الجاهزة في الكود (لا يُحفظ).
  bool builtIn;
  String createdBy;
  DateTime createdAt;
  DateTime updatedAt;

  TaxLink copy() => TaxLink(
    id: id,
    group: group,
    title: title,
    url: url,
    desc: desc,
    icon: icon,
    img: img,
    caption: caption,
    system: system,
    appType: appType,
    hidden: hidden,
    builtIn: builtIn,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'group': group,
    'title': title,
    'url': url,
    'desc': desc,
    'icon': icon,
    'img': img,
    'caption': caption,
    'system': system,
    'appType': appType,
    'hidden': hidden,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory TaxLink.fromMap(Map<String, dynamic> m) => TaxLink(
    id: '${m['id'] ?? ''}',
    group: kTaxLinkGroups.contains(m['group']) || m['group'] == kTaxContactGroup || m['group'] == kTaxAppsGroup ? '${m['group']}' : kTaxLinkGroups.first,
    title: '${m['title'] ?? ''}',
    url: '${m['url'] ?? ''}',
    desc: '${m['desc'] ?? ''}',
    icon: kTaxLinkIcons.containsKey(m['icon']) ? '${m['icon']}' : 'portal',
    img: '${m['img'] ?? ''}',
    caption: '${m['caption'] ?? ''}',
    system: m['system'] == true || m['system'] == 'true',
    appType: kAppTypes.contains(m['appType']) ? '${m['appType']}' : '',
    hidden: m['hidden'] == true || m['hidden'] == 'true',
    createdBy: '${m['createdBy'] ?? ''}',
    createdAt: DateTime.tryParse('${m['createdAt'] ?? ''}'),
    updatedAt: DateTime.tryParse('${m['updatedAt'] ?? ''}'),
  );
}

/// أيقونات التطبيقات الأصلية المضمنة (assets/images/apps)، تُكتب في icon بصيغة «asset:الاسم».
const kTaxAssetPrefix = 'asset:';

/// الرموز الجاهزة: (رمز الأيقونة، اللون، الوصف). «eta» شعار المصلحة (الدائرة فقط).
const kTaxLinkIcons = <String, (String, int, String)>{
  'eta': ('', 0xFF1B3F8F, 'شعار المصلحة'),
  'portal': ('globe', 0xFF1F5FBF, 'بوابة'),
  'old': ('doc', 0xFF5B6B82, 'منظومة قديمة'),
  'user': ('useradd', 0xFF138A7E, 'تسجيل'),
  'key': ('lock', 0xFFC27C0E, 'كلمة المرور'),
  'invoice': ('reqform', 0xFF2E8B3E, 'فاتورة'),
  'receipt': ('money', 0xFFD9661F, 'إيصال'),
  'code': ('grid', 0xFF7A4FBF, 'تكويد'),
  'sign': ('edit', 0xFF3F51B5, 'توقيع'),
  'brief': ('brief', 0xFF8D5A3B, 'شركات'),
  'law': ('law', 0xFFB23A48, 'قرارات'),
  'search': ('search', 0xFF0E8FA8, 'استعلام'),
  'info': ('info', 0xFF2A6FB0, 'دليل'),
  'book': ('folder', 0xFF2B8C8C, 'كتب'),
  'list': ('list', 0xFF4E5D6C, 'تعليمات'),
  'scale': ('scale', 0xFF6D4C41, 'قوانين'),
  'home': ('home', 0xFF7B8B2E, 'عقارات'),
  'map': ('map', 0xFF2F8F4E, 'مأموريات'),
  'phone': ('phone', 0xFFC0392B, 'اتصال'),
  'mail': ('mail', 0xFF2D6A9F, 'بريد'),
  'calc': ('chart', 0xFF00897B, 'حاسبة'),
  'link': ('link', 0xFF8A6D1E, 'رابط'),
};

TaxLink _l(String id, String group, String icon, String title, String url, String desc, [String caption = '']) =>
    TaxLink(id: id, group: group, icon: icon, caption: caption, title: title, url: url, desc: desc, builtIn: true, createdAt: DateTime(2026, 12, 25));

/// الروابط الجاهزة التي هي منظومات تُختار عند إضافة الحسابات.
const _systems = {'link-eta-portal', 'link-etax-login', 'link-einvoice-portal', 'link-ret-tax'};

/// الكلمة الصغيرة تحت رمز كل رابط جاهز (شعار المصلحة بلا كلمة).
const _captions = {
  'link-etax-login': 'الإقرارات',
  'link-etax-taxpayer-reg': 'ممول',
  'link-etax-accountant-reg': 'محاسب',
  'link-etax-reset': 'استعادة',
  'link-einvoice-portal': 'فاتورة',
  'link-ret-tax': 'عقارات',
  'link-einvoice-guide': 'فاتورة',
  'link-ereceipt-guide': 'إيصال',
  'link-coding': 'تكويد',
  'link-esign': 'توقيع',
  'link-einvoice-providers': 'مقدمو الخدمة',
  'link-einvoice-decisions': 'قرارات',
  'link-ereceipt-decisions': 'قرارات',
  'link-einvoice-inquiry': 'استعلام',
  'link-ereceipt-inquiry': 'استعلام',
  'link-eta-guide': 'دليل',
  'link-periodic-books': 'كتب دورية',
  'link-instructions': 'تعليمات',
  'link-mof-laws': 'قوانين',
  'link-refund-forms': 'رد الضريبة',
  'link-tax-districts': 'مأموريات',
};

/// الروابط الجاهزة بترتيب العرض داخل كل قسم، ثم أرقام «الاتصال».
final List<TaxLink> kDefaultTaxLinks = [
  for (final l in _links)
    l
      ..caption = _captions[l.id] ?? ''
      ..system = _systems.contains(l.id),
  ..._contacts,
  ..._apps,
];

final List<TaxLink> _links = [
  // الدخول
  _l('link-eta-portal', 'الدخول', 'eta', 'بوابة الممول (المنظومة الجديدة)', 'https://workspace.eta.gov.eg/',
      'الدخول للمنظومة الضريبية الجديدة: الإقرارات والطعون والمدفوعات وطلبات الممول.'),
  _l('link-etax-login', 'الدخول', 'old', 'منظومة الإقرارات القديمة', 'https://eservice.incometax.gov.eg/ETax/Account/Login',
      'البوابة الإلكترونية للخدمات الضريبية: الدخول باسم المستخدم وكلمة المرور ورمز التحقق بالصورة.'),
  _l('link-etax-taxpayer-reg', 'الدخول', 'user', 'التسجيل كممول على المنظومة القديمة', 'https://eservice.incometax.gov.eg/ETax/TaxpayerRegistration/AddTaxpayer',
      'إنشاء حساب ممول جديد على البوابة الإلكترونية للخدمات الضريبية.'),
  _l('link-etax-accountant-reg', 'الدخول', 'user', 'التسجيل كمحاسب على المنظومة القديمة', 'https://eservice.incometax.gov.eg/ETax/AddAccountant/AccountantRegister',
      'إنشاء حساب محاسب يقدّم الإقرارات عن عملائه.'),
  _l('link-etax-reset', 'الدخول', 'key', 'استعادة كلمة المرور للمنظومة القديمة', 'https://eservice.incometax.gov.eg/ETax/ResetPasswordViaMail/ResetPasswordViaMail',
      'إعادة تعيين كلمة المرور برسالة على البريد المسجل.'),
  _l('link-einvoice-portal', 'الدخول', 'invoice', 'بوابة الفاتورة الإلكترونية', 'https://invoicing.eta.gov.eg/index',
      'الدخول لمنظومة الفاتورة الإلكترونية على موقع المصلحة.'),
  _l('link-ret-tax', 'الدخول', 'home', 'منظومة ضريبة التصرفات العقارية', 'https://ret-tax.eta.gov.eg/',
      'المنظومة الإلكترونية لضريبة التصرفات العقارية.'),
  // الفاتورة والإيصال
  _l('link-einvoice-guide', 'الفاتورة والإيصال', 'invoice', 'دليل منظومة الفاتورة الإلكترونية', 'https://eta.gov.eg/ar/content/e-invoice-services',
      'دليل المصلحة للتعامل مع الفاتورة الإلكترونية: التسجيل والربط والتوقيع الإلكتروني.'),
  _l('link-ereceipt-guide', 'الفاتورة والإيصال', 'receipt', 'دليل منظومة الإيصال الإلكتروني', 'https://eta.gov.eg/ar/content/e-receipt-services',
      'دليل الإيصال الإلكتروني: تسجيل أجهزة نقاط البيع والربط والنماذج وأرقام الدعم.'),
  _l('link-coding', 'الفاتورة والإيصال', 'code', 'التكويد', 'https://www.eta.gov.eg/ar/content/altkwyd',
      'إجراءات تكويد السلع والخدمات في الفاتورة الإلكترونية وأدلة التحديث وورش العمل.'),
  _l('link-esign', 'الفاتورة والإيصال', 'sign', 'التوقيع الإلكتروني', 'https://www.eta.gov.eg/ar/content/altwqy-alalktrwny',
      'أدلة وروابط التوقيع الإلكتروني المطلوب لمنظومة الفاتورة الإلكترونية.'),
  _l('link-einvoice-providers', 'الفاتورة والإيصال', 'brief', 'مقدمو الخدمة لمنظومة الفاتورة الإلكترونية', 'https://eta.gov.eg/ar/einvoice-servicepro',
      'الشركات المعتمدة من المصلحة لتقديم خدمة الفاتورة الإلكترونية.'),
  _l('link-einvoice-decisions', 'الفاتورة والإيصال', 'law', 'قرارات الإلزام بالفاتورة الإلكترونية', 'https://www.eta.gov.eg/ar/content/qrarat-alalzam-bmnzwmt-alfatwrt-alalktrwnyt',
      'قرارات إلزام الممولين بمنظومة الفاتورة الإلكترونية بمراحلها.'),
  _l('link-ereceipt-decisions', 'الفاتورة والإيصال', 'law', 'قرارات الإلزام بالإيصال الإلكتروني', 'https://www.eta.gov.eg/ar/content/qrarat-alalzam-baltaml-balaysal-alalktrwny',
      'قرارات إلزام الممولين بإصدار الإيصال الإلكتروني.'),
  _l('link-einvoice-inquiry', 'الفاتورة والإيصال', 'search', 'الاستعلام عن الإلزام بالفاتورة الإلكترونية', 'https://eta.gov.eg/ar/einvoice-inquiry',
      'الممولون الصادر لهم قرارات الإلزام بمنظومة الفاتورة الإلكترونية.'),
  _l('link-ereceipt-inquiry', 'الفاتورة والإيصال', 'search', 'الاستعلام عن الإلزام بالإيصال الإلكتروني', 'https://eta.gov.eg/ar/ereceipt-inquiry',
      'الممولون الصادر لهم قرارات الإلزام بمنظومة الإيصال الإلكتروني.'),
  // المراجع
  _l('link-eta-guide', 'المراجع', 'info', 'دليل التعامل مع المنظومة الجديدة', 'https://eta.gov.eg/ar/your_guide_for_ETA_portal',
      'أدلة المصلحة وفيديوهات التسجيل وتقديم النماذج على بوابة الممول.'),
  _l('link-periodic-books', 'المراجع', 'book', 'الكتب الدورية', 'https://www.eta.gov.eg/ar/periodic-books-instruction/periodical-books',
      'الكتب الدورية للمصلحة بأرقامها وسنواتها وموضوعاتها للتنزيل.'),
  _l('link-instructions', 'المراجع', 'list', 'التعليمات التنفيذية', 'https://eta.gov.eg/ar/periodic-books-instruction/procedural-instructions',
      'التعليمات التنفيذية للمصلحة للتنزيل.'),
  _l('link-mof-laws', 'المراجع', 'scale', 'القوانين على موقع وزارة المالية', 'https://mof.gov.eg/ar/legislation/laws',
      'القوانين المنشورة على موقع وزارة المالية.'),
  _l('link-refund-forms', 'المراجع', 'receipt', 'نماذج رد الضريبة', 'https://eta.gov.eg/ar/content/nmadhj-rd-aldrybt',
      'نماذج رد ضريبة القيمة المضافة ومستنداتها وفق الإجراءات الموحدة.'),
  // الدعم
  _l('link-tax-districts', 'الدعم', 'map', 'عناوين المأموريات الضريبية', 'https://eta.gov.eg/ar/taxation-districts',
      'دليل المصلحة لمأموريات الجمهورية بالمنطقة والعنوان والخريطة، مع البحث بالمحافظة.'),
  _l('link-contact', 'الدعم', 'eta', 'اتصل بنا (الخط الساخن 16395)', 'https://eta.gov.eg/ar/content/atsl-bna',
      'مركز الاتصالات المتكامل للمصلحة وروابط الشكاوى.'),
];

/// أرقام وبريد الاتصال (من صفحات المصلحة ومجلس الوزراء الرسمية؛ تحقّقتُ منها 25 ديسمبر 2026).
final List<TaxLink> _contacts = [
  _l('c-hotline', kTaxContactGroup, 'phone', 'الخط الساخن $kTaxHotline', 'tel:$kTaxHotline',
      'مركز الاتصالات المتكامل لمصلحة الضرائب، ومنه دعم منظومة الفاتورة الإلكترونية.', 'الساخن'),
  _l('c-evasion', kTaxContactGroup, 'law', 'الإبلاغ عن التهرب الضريبي 16189', 'tel:16189',
      'خط المصلحة للإبلاغ عن التهرب الضريبي، أيام العمل من 9 صباحاً حتى 4 عصراً عدا الجمعة والسبت.', 'إبلاغ'),
  _l('c-gov-complaints', kTaxContactGroup, 'phone', 'منظومة الشكاوى الحكومية 16528', 'tel:16528',
      'منظومة الشكاوى الحكومية الموحدة بمجلس الوزراء، لأي جهة حكومية.', 'شكاوى'),
  _l('c-einvoice-mail', kTaxContactGroup, 'mail', 'بريد دعم الفاتورة الإلكترونية', 'mailto:einvoice_support@efinance.com.eg',
      'للاستفسارات والدعم الفني: einvoice_support@efinance.com.eg', 'بريد'),
  _l('c-incentive-complaint', kTaxContactGroup, 'law', 'تسجيل شكوى على منظومة التحفيز', 'https://portal-complaint.eta.gov.eg/',
      'بوابة شكاوى المصلحة الخاصة بمنظومة التحفيز.', 'شكوى'),
  _l('c-contact-page', kTaxContactGroup, 'eta', 'صفحة «اتصل بنا»', 'https://eta.gov.eg/ar/content/atsl-bna',
      'كل وسائل التواصل مع المصلحة وروابط الشكاوى على موقعها.'),
];

TaxLink _app(String id, String type, String icon, String caption, String title, String pkg, String desc) => TaxLink(
  id: id,
  group: kTaxAppsGroup,
  appType: type,
  icon: icon,
  caption: caption,
  title: title,
  url: 'https://play.google.com/store/apps/details?id=$pkg',
  desc: desc,
  builtIn: true,
  createdAt: DateTime(2026, 12, 25),
);

/// تطبيقات الموبايل (من صفحاتها على Google Play، 25 ديسمبر 2026). «مساعد»: صفحته تقول إنه غير حكومي.
final List<TaxLink> _apps = [
  _app('app-einvoicing', kAppOfficial, 'asset:einvoice', '', 'الفاتورة الإلكترونية المصرية', 'eg.gov.eta.einvoicing',
      'عرض الفواتير والإشعارات الدائنة والمدينة والبحث فيها وإلغاؤها، والاستعلام عن الأكواد.'),
  _app('app-real-estate-taxes', kAppOfficial, 'asset:real_estate_taxes', '', 'الضرائب العقارية المصرية', 'com.etax.realestatetaxes',
      'الاستعلام عن الضريبة العقارية المستحقة، وتقديم الإقرارات والسداد ومتابعة الطلبات.'),
  _app('app-real-estate-transactions', kAppOfficial, 'asset:real_estate_transactions', '', 'منصة التصرفات العقارية', 'com.etax.egyptianrealestatetransactionstax',
      'تقديم عقود البيع ونقل الملكية إلكترونياً، وحساب ضريبة التصرفات العقارية وسدادها.'),
  _app('app-taxapp', kAppHelper, 'asset:taxapp', '', 'TaXapp', 'com.asb.taxapp',
      'حاسبة ضرائب للمعلومات فقط، وصفحته تقول إنه غير تابع لأي جهة حكومية.'),
  _app('app-my-tax', kAppHelper, 'asset:my_tax', '', 'ضريبتي - الضرائب المصرية', 'com.egypttax.guide',
      'مرجع وحاسبات للضرائب المصرية بلا إنترنت، وصفحته تقول إنه ليس تطبيقاً حكومياً.'),
];
