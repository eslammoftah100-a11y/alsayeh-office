/// نسخة تجريبية ببيانات وحسابات توضيحية: تُبنى بـ `--dart-define=DEMO=true`.
/// النسخة النهائية (بدون هذا الخيار) تبدأ فارغة بشاشة إعداد المالك عند أول تشغيل.
const bool kDemoBuild = bool.fromEnvironment('DEMO');

/// رقم تليفون المالك الأساسي للنسخة النهائية (قرار 2026-12-19).
const String kOwnerPhone = '01111058099';

/// رابط وسيط المزامنة (Google Apps Script المنشور من حساب المكتب). الرابط مفتوح لكن كل طلب يُتحقق فيه من رقم العضو وكلمة المرور. فارغ = بلا مزامنة (الجهاز فقط).
const String kSyncUrl = String.fromEnvironment(
  'SYNC_URL',
  defaultValue: 'https://script.google.com/macros/s/AKfycby77eawbqi6PcTG1bZgsvzpXX2rJYCRi7ERoDTSplIp7LItowMV7e9oYctVftol6mbdYQ/exec',
);
