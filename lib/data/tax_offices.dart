// دليل المأموريات الضريبية بالإسكندرية (قرار 2026-12-19 00:44).
// المصدر: دليل «المأموريات الضريبية» بموقع مصلحة الضرائب المصرية، محافظة الإسكندرية،
// مطابق لصور الدليل التي أرسلها أستاذ إسلام 2026-12-18 (35 مأمورية: دخل 23، قيمة مضافة 11، مدمجة 1).
// الأسماء والعناوين بتصحيح إملائي خفيف. قابل للتعديل والإضافة من المالك ومدير المكتب.

import 'models.dart';

const String kOfficesSource = 'دليل المأموريات الضريبية بموقع مصلحة الضرائب المصرية، محافظة الإسكندرية، مطابقة 18 ديسمبر 2026';

List<TaxOffice> seedTaxOffices() => [
  TaxOffice(id: 'eta01', name: 'التحصيل تحت حساب الضريبة لمنطقة ضرائب الإسكندرية', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ج - الدور الخامس - شارع النصر - المنشية - الإسكندرية'),
  TaxOffice(id: 'eta02', name: 'التفتيش على المصالح الحكومية بالإسكندرية', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ج - الدور الثاني - شارع النصر - المنشية - الإسكندرية'),
  TaxOffice(id: 'eta03', name: 'الجمرك والميناء', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ب عمارات الشركة المتحدة - شارع النصر - المنشية'),
  TaxOffice(id: 'eta04', name: 'الدخيلة', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب غرب الإسكندرية', address: '13 شارع الغرفة التجارية - محطة الرمل'),
  TaxOffice(id: 'eta05', name: 'الدخيلة', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'شارع المكس - الورديان'),
  TaxOffice(id: 'eta06', name: 'الرمل', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب شرق الإسكندرية', address: '19 شارع المشير أحمد إسماعيل - سيدي جابر'),
  TaxOffice(id: 'eta07', name: 'العامرية', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب غرب الإسكندرية', address: 'العامرية'),
  TaxOffice(id: 'eta08', name: 'العامرية', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ب عمارات الشركة المتحدة - شارع النصر - المنشية'),
  TaxOffice(id: 'eta09', name: 'العطارين', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب وسط الإسكندرية', address: 'رقم 19 شارع المشير أحمد إسماعيل - سيدي جابر'),
  TaxOffice(id: 'eta10', name: 'العلمين', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: ''),
  TaxOffice(id: 'eta11', name: 'اللبان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ب - دور الميزان والدور الأول - شارع النصر - المنشية - الإسكندرية'),
  TaxOffice(id: 'eta12', name: 'المنتزه أول', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: 'عمارة نهاوند - السيوف شماعة - الإسكندرية'),
  TaxOffice(id: 'eta13', name: 'المنتزه ثالث', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '21 شارع المشير إسماعيل - سيدي جابر - الإسكندرية'),
  TaxOffice(id: 'eta14', name: 'المنتزه ثان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: 'مبنى المعمورة السياحي بجوار الملاهي - الإسكندرية'),
  TaxOffice(id: 'eta15', name: 'المنتزه', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب شرق الإسكندرية', address: '19 شارع المشير أحمد إسماعيل - سيدي جابر'),
  TaxOffice(id: 'eta16', name: 'المنشية', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'بلوك ج - شارع النصر - المنشية - الإسكندرية'),
  TaxOffice(id: 'eta17', name: 'المنشية', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب منطقة الجمرك', address: '19 شارع المشير أحمد إسماعيل - سيدي جابر - الإسكندرية'),
  TaxOffice(id: 'eta18', name: 'برج العرب', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج العرب الجديدة - المنطقة الأولى - بجوار بنك التنمية'),
  TaxOffice(id: 'eta19', name: 'برج العرب', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب غرب الإسكندرية', address: 'برج العرب الجديدة - المجاورة الثالثة - بجوار بنك التنمية الصناعي'),
  TaxOffice(id: 'eta20', name: 'رمل أول', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'قطعة رقم (؟) المجموعة الأولى - أرض منطقة السيوف - شارع الضرائب الرمل أول مع تقاطع شارع عادل مصطفى - المنتزه - محافظة الإسكندرية (بصفة مؤقتة)'),
  TaxOffice(id: 'eta21', name: 'رمل ثان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'المقر الكائن بالسوق التجاري - شارع أديب معقد - السيوف شماعة - المنتزه - محافظة الإسكندرية (بصفة مؤقتة)'),
  TaxOffice(id: 'eta22', name: 'سيدي جابر', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: 'شارع محمد صبري - جانكليس - الإسكندرية'),
  TaxOffice(id: 'eta23', name: 'سيدي جابر', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب وسط الإسكندرية', address: '21 شارع المشير أحمد إسماعيل'),
  TaxOffice(id: 'eta24', name: 'شرق أول', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '2 شارع سنان - المنشية - الإسكندرية'),
  TaxOffice(id: 'eta25', name: 'شرق ثان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '21 شارع طلعت حرب - العطارين - محطة الرمل - الإسكندرية'),
  TaxOffice(id: 'eta26', name: 'عطارين أول', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '7 شارع أديب - العطارين - الإسكندرية'),
  TaxOffice(id: 'eta27', name: 'عطارين ثان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '5 شارع الفراعنة - العطارين - الإسكندرية'),
  TaxOffice(id: 'eta28', name: 'كرموز', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'برج ج عمارات الشركة المتحدة - شارع النصر - المنشية'),
  TaxOffice(id: 'eta29', name: 'كرموز', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب منطقة الجمرك', address: '19 شارع المشير أحمد إسماعيل - سيدي جابر - الإسكندرية'),
  TaxOffice(id: 'eta30', name: 'الجمرك', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب منطقة الجمرك', address: '41 شارع البحرية - الجمرك'),
  TaxOffice(id: 'eta31', name: 'محرم بك أول', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: 'برج (ب) شارع النصر بالمنشية'),
  TaxOffice(id: 'eta32', name: 'محرم بك ثان', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية ثان', address: '7 شارع عبد الحميد بدوي - الأزاريطة - الإسكندرية'),
  TaxOffice(id: 'eta33', name: 'محرم بك', kind: TaxOfficeKind.vat, region: 'منطقة ضرائب وسط الإسكندرية', address: '36 شارع أمير البحر - محرم بك'),
  TaxOffice(id: 'eta34', name: 'مركز كبار ومتوسطي الممولين وجه بحري', kind: TaxOfficeKind.combined, region: 'منطقة ضرائب الإسكندرية أول', address: '15 شارع زكي رجب - سموحة - الإسكندرية'),
  TaxOffice(id: 'eta35', name: 'مينا البصل', kind: TaxOfficeKind.income, region: 'منطقة ضرائب الإسكندرية أول', address: 'شارع المكس بجوار نقطة الورديان'),
];
