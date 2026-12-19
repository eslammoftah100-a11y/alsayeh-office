/// نسخة تجريبية ببيانات وحسابات توضيحية: تُبنى بـ `--dart-define=DEMO=true`.
/// النسخة النهائية (بدون هذا الخيار) تبدأ فارغة بشاشة إعداد المالك عند أول تشغيل.
const bool kDemoBuild = bool.fromEnvironment('DEMO');

/// رقم تليفون المالك الأساسي للنسخة النهائية (قرار 2026-12-19).
const String kOwnerPhone = '01111058099';

/// رابط وسيط المزامنة (Google Apps Script المنشور من حساب المكتب). فارغ = بلا مزامنة (الجهاز فقط).
const String kSyncUrl = String.fromEnvironment('SYNC_URL', defaultValue: '');
