/// نسخة تجريبية ببيانات وحسابات توضيحية: تُبنى بـ `--dart-define=DEMO=true`.
/// النسخة النهائية (بدون هذا الخيار) تبدأ فارغة بشاشة إعداد المالك عند أول تشغيل.
const bool kDemoBuild = bool.fromEnvironment('DEMO');

/// رقم تليفون المالك الأساسي للنسخة النهائية (قرار 2026-12-19).
const String kOwnerPhone = '01111058099';

/// رابط وسيط المزامنة (Google Apps Script المنشور من حساب المكتب). الرابط مفتوح لكن كل طلب يُتحقق فيه من رقم العضو وكلمة المرور. فارغ = بلا مزامنة (الجهاز فقط).
/// هذا الفرع للتجريبية وحدها (لا يُدمج في الأساسية): TRIAL مفعّل دائماً.
/// TRIAL=true للنسخة التجريبية وحدها: بلا خادم المكتب، وتُحدَّث من قناتها. الأساسية بدونه.
const bool kTrialBuild = bool.fromEnvironment('TRIAL', defaultValue: true);

const String kSyncUrl = kTrialBuild ? '' : String.fromEnvironment(
  'SYNC_URL',
  defaultValue: 'https://script.google.com/macros/s/AKfycby77eawbqi6PcTG1bZgsvzpXX2rJYCRi7ERoDTSplIp7LItowMV7e9oYctVftol6mbdYQ/exec',
);

/// 1.36: «بداية جديدة للمكتب» متاحة للمالك 90 يوماً من التسليم (26 ديسمبر 2026)، حتى نهاية
/// 26 مارس 2027 بتوقيت القاهرة، ثم تُقفل. الخادم يفرض نفس الموعد (FRESH_START_UNTIL في server/Code.gs).
final DateTime kFreshStartUntil = DateTime.utc(2027, 3, 26, 22);
