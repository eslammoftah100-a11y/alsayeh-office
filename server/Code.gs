/**
 * وسيط مزامنة تطبيق السايح: يُنشر كتطبيق ويب من حساب المكتب (Execute as: me).
 * من النسخة 1.11: يقرأ أيضاً «بريد الضرائب» من جيميل المكتب (لا يحذف ولا يعدّل أي رسالة).
 * كل ورقة في الشيت = مجموعة بيانات: id | updated_at | deleted | data(JSON) | synced_at
 * كل طلب (عدا probe) يتحقق من رقم العضو وبصمة كلمة مروره، ويُقفل الرقم 15 دقيقة بعد 10 محاولات خاطئة.
 * من النسخة 1.19: صلاحيات لكل عضو (نفس جدول lib/data/permissions.dart). الخادم يرفض أي عملية خارج صلاحيات العضو،
 * ولا يرسل الملفات السرية وما يتبعها إلا للمالك ومدير المكتب ومن اختاره المالك أو المدير.
 * من النسخة 1.34: ورقة vault لحسابات منظومات الضرائب (مشفرة على الموبايل قبل الرفع) وسر التشفير في Script Properties.
 * من النسخة 1.36 (مراجعة ما قبل التسليم):
 *  - بصمة كلمة مرور العضو لا تُرسل إلا له، ولا تُمسح لو وصل سجله من جهاز آخر بلا بصمة.
 *  - سجل النظام للمالك وحده، والملف السري المحذوف يبقى سرياً في السلة، ومهامه تبقى مخفية.
 *  - كل قسم يُرسل لمن له «عرض» فيه فقط (العملاء، الملفات، النماذج، الإقرارات، المستندات، الحجز، الطلبات، السلة).
 *  - «الإعداد الأول» من رقم المالك فقط، و«بداية جديدة للمكتب» (freshStart) للمالك حتى FRESH_START_UNTIL.
 *  - السجل الأكبر من الحد يُرفض وحده، والتوقيت البعيد في المستقبل يُصحَّح، وحد لحجم المرفق.
 *  - قفل المحاولات الخاطئة لكل جهاز، والجهاز المعروف للعضو لا يُقفل بمحاولات من أجهزة أخرى.
 * من النسخة 1.43 (الإصدار 13 من الخادم):
 *  - سجل النظام يحتفظ بآخر 10 أو 20 أو 30 يوماً (logKeep، يختارها المالك، الافتراضي 10)، والأقدم يُحذف تلقائياً.
 *  - المالك يحذف السجل كله (clearLog)، و«سجل الحذف» (logPurge) يكتبه الخادم وحده: آخر حذف يدوي وآخر حذف تلقائي.
 *  - «إدارة الأعضاء» لمدير المكتب: team.add (إضافة عضو وتعديل بياناته)، team.stop (الإيقاف والتفعيل)،
 *    team.perms (الصلاحيات وقوالب الوظائف)، مفعّلة له افتراضياً والمالك يسحبها (team.off)، ولا يمنح صلاحية لا يملكها.
 * من النسخة 1.58 (الإصدار 14 من الخادم): مزامنة أسرع.
 *  - ping: سؤال خفيف «هل من جديد؟» يرد بختم آخر تغيير من الذاكرة المؤقتة، بلا قفل وبلا قراءة أي ورقة.
 *  - ختم التغيير (CHG14 في Script Properties) يتحرك مع كل كتابة من الخادم، ومعه ختم كل ورقة فلا تُقرأ ورقة لم تتغير.
 *  - الرفع والتنزيل من Drive وقراءة البريد خارج القفل العام بعد التحقق من العضو.
 *  - حذف عضو نهائياً (team.delete): للمالك، ولمدير المكتب إن منحه المالك. يبقى اسم العضو فقط بجانب أعماله.
 * من النسخة 1.59 (الإصدار 15 من الخادم):
 *  - استعادة كلمة السر: كود من 6 أرقام على البريد المؤكد للعضو (recoverStart، recoverCheck، recoverSet)، وكود طوارئ للمالك
 *    (emergencySet، emergencyUse). الكود لا يُحفظ إلا مجزّأ، صالح 10 دقائق و5 محاولات، والرد واحد سواء كان الرقم مسجلاً أم لا.
 *  - البريد لا يُسجَّل ولا يتغيّر إلا بكود يصل إليه (emailStart، emailConfirm)، والمؤكد (emailOk) يكتبه الخادم وحده.
 *  - الإرسال من بريد المكتب بنفس إذن جيميل المستخدم لبريد الضرائب (GmailApp).
 *  - تعديل السجل نفسه من جهازين: الخادم يعيد النسخة الأحدث (conflicts) ليدمجها الجهاز بالخانة بدل أن تُمحى.
 *  - جهاز أقدم من قانون 6 لا يمحو خاناته، والإشعارات القديمة تُنظَّف، والملف الكبير في السلة (filez) بسريته.
 * من النسخة 1.64 (الإصدار 16 من الخادم): أجهزة كل عضو، وتغيير كلمة المرور بلا توقف للمزامنة (انظر «الأجهزة» أسفل auth).
 */
var SHEET_ID = '1XXwlRVgt5MKKdHu7bDUhliyrUwfPAJLYgzBew9wg7RE';
var FOLDER_ID = '1rEjax-e_1Yo3HI0V5_ZhfQTt7F-FgLQZ';
var SERVER_V = 16; // رقم إصدار الخادم كما يراه التطبيق
var COLS = ['members', 'clients', 'files', 'forms', 'returns', 'attachments', 'tasks', 'notices', 'holidays', 'log', 'settings', 'trash', 'contacts', 'collections', 'requests', 'reqTemplates', 'vault', 'taxLinks'];
var MAX_CELL = 49000;
var OWNER_PHONE = '01111058099'; // نفس kOwnerPhone في lib/core/build_flags.dart
// 1.36: «بداية جديدة للمكتب» متاحة للمالك 90 يوماً من التسليم (26 ديسمبر 2026) ثم تُقفل.
// آخر يوم 26 مارس 2027، حتى منتصف الليل بتوقيت القاهرة. نفس kFreshStartUntil في التطبيق.
var FRESH_START_UNTIL = Date.UTC(2027, 2, 26, 22, 0, 0);
var MAX_UPLOAD_B64 = 28 * 1024 * 1024; // نحو 20 ميجا قبل base64 (نفس kMaxAttachmentBytes في التطبيق)
var MAX_FUTURE_MS = 5 * 60 * 1000; // توقيت تعديل بعد وقت الخادم بأكثر من 5 دقائق يُصحَّح لوقت الخادم
// الأوراق التي تمسحها «بداية جديدة للمكتب» (وتمسحها الهواتف عند تغيّر رقم الدورة).
var FRESH_COLS = ['clients', 'files', 'forms', 'returns', 'attachments', 'tasks', 'notices', 'log', 'trash', 'contacts', 'collections', 'requests', 'vault'];

function doGet() { return out({ ok: true, service: 'alsayeh-sync' }); }

function doPost(e) {
  var req;
  try { req = JSON.parse(e.postData.contents); } catch (x) { return out({ ok: false, error: 'bad request' }); }
  if (req.action === 'ping') {
    var quick = pingFast(req);
    if (quick) return out(quick);
  }
  var lock = LockService.getScriptLock();
  // الانتظار داخل الحماية: القفل المشغول يرد JSON (busy) بدل صفحة خطأ HTML.
  if (!lock.tryLock(30000)) return out({ ok: false, error: 'busy' });
  var held = true;
  var release = function () { if (held) { held = false; lock.releaseLock(); } };
  resetRun();
  try {
    return out(handle(req, release));
  } catch (err) {
    return out({ ok: false, error: String(err && err.message ? err.message : err) });
  } finally {
    // كتابة تمت ثم وقع خطأ بعدها: الختم يتحرك أيضاً، فلا يفوت جهازاً تغيير.
    if (held) { try { commitChanges(); } catch (x) {} }
    release();
  }
}

// ---------------- 1.58: ختم التغيير ----------------
// {t: ختم آخر تغيير، c: {الورقة: ختم آخر تغيير فيها}}. الأصل في Script Properties، ونسخة t في الذاكرة المؤقتة.
// لو رجع الخادم لإصدار قديم ثم عاد لهذا، يُحذف CHG14 أولاً (القديم يكتب بلا تحريك الختم).
var CHG_KEY = 'CHG14';
var PING_SESSION_SEC = 600;
var META = null, DIRTY = null, BOOK = null;

function resetRun() { META = null; DIRTY = null; BOOK = null; }

function meta() {
  if (META) return META;
  var m = parse(PropertiesService.getScriptProperties().getProperty(CHG_KEY));
  META = m && m.t && m.c ? m : { t: 0, c: {} };
  return META;
}

function saveMeta() {
  PropertiesService.getScriptProperties().setProperty(CHG_KEY, JSON.stringify(META));
  CacheService.getScriptCache().put(CHG_KEY, String(META.t), 21600);
}

/** ختم جديد أكبر دائماً من كل ما قبله، ولو اختلفت ساعات خوادم جوجل بأجزاء من الثانية. */
function nextStamp() { return Math.max(Date.now(), meta().t + 1); }

/** يُستدعى قبل الكتابة في ورقة. */
function mark(c, stamp) {
  DIRTY = Math.max(DIRTY || 0, stamp);
  meta().c[c] = Math.max(Number(meta().c[c] || 0), stamp);
}

/** يثبّت الكتابة في الشيت أولاً ثم يحرّك الختم، فلا يسحب جهاز قبل أن تظهر البيانات. */
function commitChanges() {
  if (!DIRTY) return;
  SpreadsheetApp.flush();
  meta().t = Math.max(meta().t, DIRTY);
  DIRTY = null;
  saveMeta();
}

function sessionKey(req) {
  var raw = normPhone(req.phone) + '|' + String(req.ph || '') + '|' + String(req.dev || '').substring(0, 64);
  return 'ses_' + Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, raw));
}

/** رد فوري لجهاز تحقق الخادم منه خلال آخر 10 دقائق؛ null = يمر بالتحقق الكامل. لا يرد إلا بختم، بلا أي بيانات. */
function pingFast(req) {
  try {
    var cache = CacheService.getScriptCache();
    var key = sessionKey(req);
    var got = cache.getAll([key, CHG_KEY]);
    if (!got[key]) return null;
    var t = Number(got[CHG_KEY] || 0);
    if (!t) {
      var m = parse(PropertiesService.getScriptProperties().getProperty(CHG_KEY));
      t = Number((m && m.t) || 0);
    }
    return t ? { ok: true, chg: t } : null;
  } catch (x) {
    return null;
  }
}

/** أول تشغيل بعد النشر: ختم بداية. */
function currentChg() {
  commitChanges();
  if (!meta().t) { meta().t = Date.now(); saveMeta(); }
  return meta().t;
}

function out(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }

function ss() { return BOOK || (BOOK = SpreadsheetApp.openById(SHEET_ID)); }
function sheet(c) {
  var sh = ss().getSheetByName(c);
  if (!sh) {
    // 1.21: ورقة جديدة (سجل التواصل، الحجز والتحصيل) تُنشأ تلقائياً عند أول استخدام.
    if (COLS.indexOf(c) < 0) throw new Error('missing sheet ' + c);
    sh = ss().insertSheet(c);
    sh.getRange('A:A').setNumberFormat('@');
    sh.getRange('D:D').setNumberFormat('@');
    sh.getRange(1, 1, 1, 5).setValues([['id', 'updated_at', 'deleted', 'data', 'synced_at']]);
  }
  return sh;
}

/** يجهّز الأوراق: العناوين ونص عادي للأعمدة (حتى لا تتحول المعرّفات لأرقام). شغّلها مرة واحدة. */
function init() {
  COLS.forEach(function (c) {
    var sh = ss().getSheetByName(c) || ss().insertSheet(c);
    sh.getRange('A:A').setNumberFormat('@');
    sh.getRange('D:D').setNumberFormat('@');
    sh.getRange(1, 1, 1, 5).setValues([['id', 'updated_at', 'deleted', 'data', 'synced_at']]);
  });
}

function normPhone(p) {
  var d = String(p || '').replace(/[^0-9٠-٩]/g, '');
  var ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) d = d.split(ar.charAt(i)).join(String(i));
  if (d.indexOf('20') === 0 && d.length === 12) d = '0' + d.substring(2);
  return d;
}

function membersEmpty() { return sheet('members').getLastRow() < 2; }

function auth(req) {
  var phone = normPhone(req.phone);
  if (membersEmpty()) {
    // 1.36: الإعداد الأول (لا أعضاء) من رقم المالك وحده، حتى لا يصبح أي طلب «مالكاً».
    if (phone !== OWNER_PHONE) throw new Error('auth');
    return { bootstrap: true };
  }
  var ph = String(req.ph || '');
  var dev = String(req.dev || '').substring(0, 64);
  var cache = CacheService.getScriptCache();
  var props = PropertiesService.getScriptProperties();
  // 1.36: القفل لكل جهاز (10 محاولات)، وللرقم كله (30) على الأجهزة غير المعروفة لصاحبه فقط،
  // فلا يُقفل المالك على موبايله لأن أحداً يجرب كلمات مرور خاطئة برقمه من جهاز آخر.
  var devKey = 'fail_' + phone + '_' + dev;
  var allKey = 'fail_' + phone;
  var known = (props.getProperty('devs_' + phone) || '').split(',').filter(String);
  var isKnown = dev && known.indexOf(dev) >= 0;
  var devFails = Number(cache.get(devKey) || 0);
  var allFails = Number(cache.get(allKey) || 0);
  if (devFails >= 10 || (!isKnown && allFails >= 30)) throw new Error('locked');
  var rows = sheet('members').getDataRange().getValues();
  var gone = false, refused = '';
  for (var i = 1; i < rows.length; i++) {
    if (Number(rows[i][2]) === 1) continue;
    var d;
    try { d = JSON.parse(rows[i][3]); } catch (x) { continue; }
    // 1.58: جهاز عضو حُذف نهائياً يُبلَّغ بذلك ليخرج من الحساب (النسخ الأقدم لا تعرف هذا الرد).
    if (d.deleted === true && d.key && ph && Number(req.v) >= 158 && d.key === goneKey(phone, ph)) gone = true;
    if (!ph || normPhone(d.phone) !== phone) continue;
    var ok = admit(req, d, ph, dev);
    if (ok === 'out' || ok === 'stopped') { refused = ok; continue; }
    if (ok) {
      cache.remove(devKey);
      if (dev && !isKnown) {
        known.push(dev);
        props.setProperty('devs_' + phone, known.slice(-10).join(','));
      }
      return { member: d, grace: ok === 'grace' };
    }
  }
  if (gone) throw new Error('gone');
  // جهاز خرج أو عضو موقوف: رد واضح لا يُحسب محاولة خاطئة. النسخ الأقدم من 1.64 تعرف auth وحدها.
  if (refused) throw new Error(Number(req.v) >= V_DEV ? refused : 'auth');
  cache.put(devKey, String(devFails + 1), 900);
  cache.put(allKey, String(allFails + 1), 900);
  throw new Error('auth');
}

// ---------------- 1.64: الأجهزة ----------------
// خاصية لكل عضو DEV_<معرّفه>: [{k: رقم العرض، d: ختم معرّف الجهاز، h: ختم آخر كلمة مرور عمل بها، o: الحالة، n، t، at}].
// معرّف الجهاز (64 بتاً عشوائية) وبصمة كلمة المرور لا يُحفظان هنا ولا يُرسلان: أختام بسر الخادم فقط.
// الجهاز المفتوح يكمل بعد تغيير الكلمة بآخر كلمة عمل بها هو نفسه، فيصله سجل صاحبه بالجديدة. الكلمة القديمة
// لا تصلح للكتابة في شاشة الدخول (login)، ولا من جهاز آخر، ولا بعد إخراج الجهاز.
var V_DEV = 164;
var D_OPEN = 0, D_OUT = 1, D_CLOSED = 2; // مفتوح، أُخرج (يلزمه كلمة المرور)، خرج صاحبه بنفسه (تفتحه بصمته)
var DEV_TOUCH_MS = 4 * 60 * 1000;
var SEC = null;
function devSeal(kind, id, v) {
  SEC = SEC || recSecret();
  return Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, SEC + '|' + kind + '|' + id + '|' + v)).substring(0, 27);
}
function devList(id) { return parse(PropertiesService.getScriptProperties().getProperty('DEV_' + id)) || []; }
function devSave(id, list) {
  var by = function (o, n) { return list.filter(function (x) { return x.o === o; }).sort(function (a, b) { return b.at - a.at; }).slice(0, n); };
  PropertiesService.getScriptProperties().setProperty('DEV_' + id, JSON.stringify(by(D_OPEN, 20).concat(by(D_CLOSED, 10), by(D_OUT, 25))));
}
function devFind(list, seal) { for (var i = 0; i < list.length; i++) if (list[i].d === seal) return list[i]; return null; }
function newDev(d, h, o) { return { k: Utilities.getUuid().replace(/-/g, '').substring(0, 12), d: d, h: h, o: o, at: 0 }; }

/** هل يُقبل الطلب؟ true، أو 'grace' بآخر كلمة عمل بها هذا الجهاز، أو 'out' أو 'stopped'، أو false. */
function admit(req, m, ph, dev) {
  var id = String(m.id), v = Number(req.v) || 0;
  var cur = String(m.passwordHash) === ph;
  var list = dev ? devList(id) : [];
  var rec = dev ? devFind(list, devSeal('dev', id, dev)) : null;
  var mine = !!rec && rec.h === devSeal('ph', id, ph);
  if (m.active === false) return cur || mine ? 'stopped' : false;
  // كلمة مكتوبة في شاشة الدخول. النسخ الأقدم تتحقق منها برفع فارغ، ولا ترسله في غير ذلك.
  var typed = req.login === 1 || (v < V_DEV && req.action === 'push' && !(req.ops || []).length);
  // نسخة أقدم تدخل بالكلمة نفسها بلا سؤال الخادم: يُعرف ذلك من سطر «تسجيل دخول» بعد إخراجها.
  if (rec && rec.o === D_OUT && cur && v < V_DEV && (req.ops || []).some(function (o) {
    return o.c === 'log' && Number(o.u) > rec.at && (parse(String(o.data)) || {}).action === 'تسجيل دخول';
  })) typed = true;
  if (rec && rec.o === D_OUT && !(cur && typed)) return cur || mine ? 'out' : false;
  if (!cur && (typed || !mine)) return false;
  if (dev && req.bg !== 1) { try { touchDev(id, list, rec, dev, ph, req); } catch (x) {} } // القائمة لا توقف المزامنة
  return cur ? true : 'grace';
}

function devText(v, n) { return String(v || '').replace(/[\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, ' ').trim().substring(0, n); }

function touchDev(id, list, rec, dev, ph, req) {
  var now = Date.now(), h = devSeal('ph', id, ph);
  var n = devText(req.dn, 40), t = /^[mtp]$/.test(String(req.dt || '')) ? req.dt : '';
  var fresh = !rec;
  if (fresh) { rec = newDev(devSeal('dev', id, dev), h, D_OPEN); list.push(rec); }
  if (!fresh && rec.o === D_OPEN && rec.h === h && now - rec.at < DEV_TOUCH_MS && (!n || (rec.n === n && rec.t === t))) return;
  rec.o = D_OPEN; rec.h = h; rec.at = now;
  if (n) { rec.n = n; rec.t = t; }
  devSave(id, list);
}

/** أجهزة عرفها الخادم قبل 1.64 بلا سجل: تُضاف بكلمة المرور السارية قبل تغييرها أو قبل الإخراج. */
function adoptOld(m, list) {
  var id = String(m.id), old = (PropertiesService.getScriptProperties().getProperty('devs_' + normPhone(m.phone)) || '').split(',').filter(String);
  old.forEach(function (dev) {
    var d = devSeal('dev', id, dev);
    if (!devFind(list, d)) list.push(newDev(d, devSeal('ph', id, String(m.passwordHash)), D_CLOSED));
  });
  return list;
}

/** قبل تغيير العضو لكلمة مروره: كل أجهزته المعروفة تكمل. */
function keepDevs(m) { devSave(String(m.id), adoptOld(m, devList(String(m.id)))); }

/** إخراج أجهزة العضو: واحد برقم عرضه (k)، أو الكل عدا [but]. يرجع أسماء ما أُخرج من المفتوح. */
function kickDevs(m, k, but) {
  var id = String(m.id), list = devList(id), names = [];
  if (!k) adoptOld(m, list);
  var keep = but ? devSeal('dev', id, but) : '';
  list.forEach(function (x) {
    if (x.o === D_OUT || (k ? x.k !== k : x.d === keep)) return;
    if (x.o === D_OPEN) names.push(x.n || 'جهاز بإصدار سابق');
    x.o = D_OUT; x.at = Date.now();
    delete x.n; delete x.t;
  });
  devSave(id, list);
  return names;
}

function memberById(id) {
  return activeMember(function (d) { return String(d.id) === String(id); });
}
/** أجهزة عضو: صاحبها، والمالك، ومن منحه المالك «أجهزة الأعضاء» عدا أجهزة المالك. */
function seesDevs(ctx, m, act) { return String(m.id) === ctx.id || ctx.owner || (can(ctx, 'devices.' + act) && m.role !== 'owner'); }
function openDevs(req, ctx, m) {
  var me = String(m.id) === ctx.id ? devSeal('dev', ctx.id, String(req.dev || '').substring(0, 64)) : '';
  return devList(String(m.id)).filter(function (x) { return x.o === D_OPEN; })
    .sort(function (a, b) { return (b.d === me) - (a.d === me) || b.at - a.at; })
    .map(function (x) { return { k: x.k, n: x.n || '', t: x.t || '', at: x.at, me: x.d === me }; });
}

/** {id: أجهزته المفتوحة} لكل عضو مفعّل يحق للطالب رؤية أجهزته (هو نفسه دائماً). */
function devices(req, ctx) {
  var all = {};
  memberRows().forEach(function (r) {
    var d = Number(r[2]) === 1 ? null : parse(String(r[3]));
    if (d && d.active !== false && d.deleted !== true && seesDevs(ctx, d, 'view')) all[String(d.id)] = openDevs(req, ctx, d);
  });
  return { ok: true, devices: all, now: Date.now() };
}

/** خروج من جهاز (k) أو من كل أجهزة العضو؛ ولصاحب الحساب نفسه: كلها عدا الجهاز الذي يطلب. */
function deviceOut(req, ctx) {
  var m = memberById(req.id);
  if (!m || !ctx.id || !seesDevs(ctx, m.d, 'out') || (!req.k && req.all !== 1)) throw new Error('forbidden');
  var self = String(m.d.id) === ctx.id;
  var names = kickDevs(m.d, req.k ? String(req.k) : '', self ? String(req.dev || '').substring(0, 64) : '');
  if (names.length) {
    srvLog(ctx.id, (names.length === 1 ? 'تسجيل الخروج من جهاز «' + names[0] + '»' : 'تسجيل الخروج من ' + names.length + ' أجهزة') + (self ? '' : ' من حساب ' + m.d.name));
    commitChanges();
  } else { mark('log', nextStamp()); commitChanges(); } // الختم يتحرك فتسأل الأجهزة الخادم فوراً
  return devices(req, ctx);
}

/** خرج صاحبه بنفسه: يختفي من القائمة، وبصمته تفتحه كما هي. */
function deviceBye(req, ctx) {
  var list = devList(ctx.id), rec = devFind(list, devSeal('dev', ctx.id, String(req.dev || '').substring(0, 64)));
  if (rec && rec.o === D_OPEN) { rec.o = D_CLOSED; devSave(ctx.id, list); }
  return { ok: true };
}

function srvLog(userId, action) {
  var stamp = nextStamp(), id = 'srv-' + Utilities.getUuid().substring(0, 12);
  mark('log', stamp);
  sheet('log').appendRow([id, stamp, 0, JSON.stringify({ id: id, userId: userId, action: action, at: new Date(stamp).toISOString() }), stamp]);
}

/** رقم دورة البيانات: يتغير مع كل «بداية جديدة للمكتب»، فتمسح الهواتف بياناتها القديمة. */
function epoch() { return PropertiesService.getScriptProperties().getProperty('EPOCH') || ''; }

function handle(req, release) {
  var action = req.action;
  if (action === 'probe') return { ok: true, empty: membersEmpty() };
  // 1.59: استعادة كلمة السر قبل الدخول (لا كلمة سر معها). كل منها بحدوده داخل دالته.
  if (action === 'recoverStart') return recoverStart(req, release);
  if (action === 'recoverCheck') return recoverCheck(req);
  if (action === 'recoverSet') return recoverSet(req);
  if (action === 'emergencyUse') return emergencyUse(req);
  var a = auth(req);
  // الإعداد الأول (لا أعضاء بعد): أول من يدخل يُنشئ حساب المالك.
  var ctx = makeCtx(a.bootstrap ? { role: 'owner' } : a.member);
  if (a.member) CacheService.getScriptCache().put(sessionKey(req), '1', PING_SESSION_SEC);
  ctx.grace = a.grace === true;
  if (action === 'ping') return { ok: true, chg: currentChg() };
  if (action === 'devices') return devices(req, ctx);
  if (action === 'deviceOut') return deviceOut(req, ctx);
  if (action === 'deviceBye') return deviceBye(req, ctx);
  // 1.58: Drive والبريد بطيئان ولا يكتبان في الشيت، فلا تنتظرهما باقي الأجهزة.
  if (release && (action === 'upload' || action === 'download' || action === 'mail')) release();
  var before = action === 'push' ? currentChg() : 0;
  // 1.43: حذف سجل النظام الأقدم من مدة الاحتفاظ (مرة كل ساعة على الأكثر، قبل السحب حتى لا يُرسل).
  if (action === 'pull' || action === 'push') { try { pruneLog(false); } catch (x) {} try { pruneNotices(); } catch (x) {} }
  if (action === 'emailStart') return emailStart(req, ctx, release);
  if (action === 'emailConfirm') return emailConfirm(req, ctx, release);
  if (action === 'emergencySet') return emergencySet(req, ctx);
  if (action === 'pull') return pull(req, ctx);
  if (action === 'push') return push(req, ctx, before);
  if (action === 'upload') return upload(req, ctx);
  if (action === 'download') return download(req, ctx);
  if (action === 'deleteFile') return deleteFile(req, ctx);
  if (action === 'freshStart') return freshStart(req, ctx);
  if (action === 'clearLog') return clearLog(req, ctx);
  if (action === 'vaultKey') return vaultKey(ctx);
  if (action === 'mail') {
    if (!can(ctx, 'mail.view')) throw new Error('forbidden');
    return mail(req);
  }
  throw new Error('unknown action');
}

// ---------------- الصلاحيات (1.19) ----------------
// نفس البنود والقيم في lib/data/permissions.dart. أي تعديل هنا يُعدَّل هناك أيضاً.
// 1.34: معرّفات الروابط والتطبيقات ووسائل الاتصال الأساسية في «دليل مصلحة الضرائب» (kDefaultTaxLinks في التطبيق).
// لا تُحذف ولا تُخفى من أي جهاز، والمالك وحده يصحّح رابطها.
var BUILTIN_TAX_LINKS = ['link-eta-portal', 'link-etax-login', 'link-etax-taxpayer-reg', 'link-etax-accountant-reg', 'link-etax-reset', 'link-einvoice-portal', 'link-ret-tax', 'link-einvoice-guide', 'link-ereceipt-guide', 'link-coding', 'link-esign', 'link-einvoice-providers', 'link-einvoice-decisions', 'link-ereceipt-decisions', 'link-einvoice-inquiry', 'link-ereceipt-inquiry', 'link-eta-guide', 'link-periodic-books', 'link-instructions', 'link-mof-laws', 'link-refund-forms', 'link-tax-districts', 'link-contact', 'c-hotline', 'c-evasion', 'c-gov-complaints', 'c-einvoice-mail', 'c-incentive-complaint', 'c-contact-page', 'app-einvoicing', 'app-real-estate-taxes', 'app-real-estate-transactions', 'app-taxapp', 'app-my-tax'];

var PERM_SECTIONS = {
  clients: ['view', 'add', 'edit', 'delete'],
  taxFiles: ['view', 'add', 'edit', 'delete', 'archive'],
  legalFiles: ['view', 'add', 'edit', 'delete', 'archive'],
  collection: ['view', 'add', 'edit', 'delete'],
  requests: ['view', 'add', 'edit', 'delete', 'templates'],
  vault: ['view', 'add', 'edit', 'delete', 'systems'],
  returns: ['view', 'submit', 'extend'],
  forms: ['view', 'add', 'edit', 'delete', 'appeal'],
  exams: ['view', 'add', 'edit', 'delete', 'done'],
  decisions: ['view', 'add', 'edit', 'delete', 'suit'],
  rulings: ['view', 'add', 'edit', 'delete', 'appeal'],
  docs: ['view', 'upload', 'delete'],
  poa: ['view', 'upload', 'delete'],
  tasks: ['assign', 'reassign', 'deadline', 'urge', 'delete'],
  library: ['view', 'add', 'edit', 'delete'],
  offices: ['view', 'add', 'edit', 'delete'],
  mail: ['view', 'link', 'settings'],
  'export': ['lists', 'fileReport', 'clientReport'],
  reports: ['view'],
  holidays: ['add', 'edit', 'delete'],
  deadlines: ['edit'],
  trash: ['view', 'restore', 'empty'],
  notices: ['deleteAll'],
  // 1.43: لمدير المكتب وحده (إضافة عضو وتعديل بياناته، إيقافه وتفعيله، إدارة الصلاحيات)، مفعّلة له افتراضياً.
  // 1.58: delete (حذف عضو نهائياً) مقفولة للمدير حتى يمنحها المالك.
  team: ['add', 'stop', 'perms', 'delete'],
  // 1.64: أجهزة الأعضاء، لمدير المكتب وحده ومقفولة حتى يمنحها المالك.
  devices: ['view', 'out']
};
/** ما يمنحه المالك وحده لمدير المكتب بالاسم، فلا يأتي افتراضياً. */
function ownerGrant(k) { return k === 'team.delete' || k.indexOf('devices.') === 0; }

function allPerms() {
  var out = [];
  Object.keys(PERM_SECTIONS).forEach(function (s) {
    PERM_SECTIONS[s].forEach(function (a) { out.push(s + '.' + a); });
  });
  return out;
}

/** 1.58: ما يأخذه مدير المكتب افتراضياً: كل شيء عدا «حذف عضو نهائياً» و«أجهزة الأعضاء». */
function managerPerms() { return allPerms().filter(function (k) { return !ownerGrant(k); }); }
function hasCoreTeam(perms) { return Object.keys(perms).some(function (k) { return k.indexOf('team.') === 0 && k !== 'team.delete'; }); }

/** أي إضافة أو تعديل أو حذف في بند تشغّل «عرض» فيه. */
function normPerms(list) {
  var all = allPerms();
  var set = {};
  (list || []).forEach(function (k) { if (all.indexOf(k) >= 0) set[k] = true; });
  Object.keys(PERM_SECTIONS).forEach(function (s) {
    var acts = PERM_SECTIONS[s];
    if (acts.indexOf('view') < 0) return;
    for (var i = 0; i < acts.length; i++) {
      if (acts[i] !== 'view' && set[s + '.' + acts[i]]) { set[s + '.view'] = true; break; }
    }
  });
  return set;
}

function secs(s, acts) { return acts.map(function (a) { return s + '.' + a; }); }

/** ما كان العضو يقدر عليه قبل 1.19 بالضبط، + عرض بريد الضرائب. */
var LEGACY_STAFF = [].concat(
  secs('clients', ['view', 'add', 'edit']),
  secs('taxFiles', ['view', 'add', 'edit']),
  secs('legalFiles', ['view', 'add', 'edit']),
  secs('returns', ['view', 'submit', 'extend']),
  secs('forms', ['view', 'add', 'edit', 'appeal']),
  secs('exams', ['view', 'add', 'edit', 'done']),
  secs('decisions', ['view', 'add', 'edit', 'suit']),
  secs('rulings', ['view', 'add', 'edit', 'appeal']),
  secs('docs', ['view', 'upload']),
  secs('poa', ['view', 'upload']),
  secs('library', ['view', 'add']),
  secs('offices', ['view']),
  secs('mail', ['view']),
  secs('export', ['lists', 'fileReport'])
);

function makeCtx(m) {
  m = m || {};
  var owner = m.role === 'owner';
  var manager = owner || m.role === 'manager';
  var perms;
  if (owner) perms = normPerms(allPerms());
  else if (Array.isArray(m.perms)) {
    perms = normPerms(m.perms);
    // 1.34: حسابات المنظومات لمدير المكتب افتراضياً ولو حُفظت صلاحياته قبلها، إلا إذا سُحبت منه (vault.off).
    if (m.role === 'manager' && m.perms.indexOf('vault.off') < 0 && !Object.keys(perms).some(function (k) { return k.indexOf('vault.') === 0; }))
      PERM_SECTIONS.vault.forEach(function (a) { perms['vault.' + a] = true; });
    // 1.43: «إدارة الأعضاء» لمدير المكتب افتراضياً بنفس الطريقة، إلا إذا سحبها المالك (team.off).
    if (m.role === 'manager' && m.perms.indexOf('team.off') < 0 && !hasCoreTeam(perms))
      ['add', 'stop', 'perms'].forEach(function (a) { perms['team.' + a] = true; });
  }
  else perms = normPerms(m.role === 'manager' ? managerPerms() : LEGACY_STAFF);
  // 1.43: «إدارة الأعضاء» لا تكون إلا لمدير المكتب.
  if (!manager) Object.keys(perms).forEach(function (k) { if (k.indexOf('team.') === 0 || k.indexOf('devices.') === 0) delete perms[k]; });
  return { me: m, id: String(m.id || ''), owner: owner, manager: manager, perms: perms };
}

function can(ctx, key) { return ctx.owner || !!ctx.perms[key]; }
function canAny(ctx, keys) { for (var i = 0; i < keys.length; i++) if (can(ctx, keys[i])) return true; return false; }

function parse(s) { try { return s ? JSON.parse(s) : null; } catch (x) { return null; } }

function formSec(cat) { return cat === 'exam' ? 'exams' : cat === 'decision' ? 'decisions' : cat === 'ruling' ? 'rulings' : 'forms'; }
function formSpecial(cat) { return cat === 'exam' ? 'exams.done' : cat === 'decision' ? 'decisions.suit' : cat === 'ruling' ? 'rulings.appeal' : 'forms.appeal'; }
function fileSec(kind) { return kind === 'legal' ? 'legalFiles' : 'taxFiles'; }

/** 1.59: ملف في السلة: عادي، أو كبير مضغوط (filez) وأجزاؤه (filez-part). */
function isTrashFile(t) { return t.kind === 'file' || t.kind === 'filez' || t.kind === 'filez-part'; }

/** الملفات، ومن يرى كل ملف سري. */
function fileIndex() {
  var files = {};
  var v = sheet('files').getDataRange().getValues();
  for (var i = 1; i < v.length; i++) {
    if (Number(v[i][2]) === 1) continue;
    var d = parse(String(v[i][3]));
    if (d) files[String(v[i][0])] = d;
  }
  // 1.36: الملف المحذوف في السلة يبقى بسريته ومن يراه، فلا يصل هو ولا ما يتبعه لمن لا يراه.
  var tr = sheet('trash').getDataRange().getValues();
  for (var q = 1; q < tr.length; q++) {
    if (Number(tr[q][2]) === 1) continue;
    var ti = parse(String(tr[q][3]));
    var tf = ti && isTrashFile(ti) && ti.data ? (ti.data.file || ti.data) : null;
    if (tf && tf.id && ti.kind !== 'filez-part' && !files[String(tf.id)]) files[String(tf.id)] = tf;
  }
  var taskFile = {};
  var assignees = {}; // ملف ← {عضو: true} (للملفات السرية من قبل 1.19 بلا قائمة)
  var t = sheet('tasks').getDataRange().getValues();
  for (var j = 1; j < t.length; j++) {
    if (Number(t[j][2]) === 1) continue;
    var x = parse(String(t[j][3]));
    var xf = x ? String(x.fileId || x.trashedFileId || '') : '';
    if (!xf) continue;
    taskFile[String(t[j][0])] = xf;
    (assignees[xf] = assignees[xf] || {})[String(x.assigneeId)] = true;
  }
  var formFile = {};
  var f = sheet('forms').getDataRange().getValues();
  for (var k = 1; k < f.length; k++) {
    var y = parse(String(f[k][3]));
    if (y && y.fileId) formFile[String(f[k][0])] = String(y.fileId);
  }
  return { files: files, taskFile: taskFile, formFile: formFile, assignees: assignees };
}

function seesFile(ctx, d, idx, id) {
  if (!d || !d.confidential || ctx.manager) return true;
  if (Array.isArray(d.viewers) || Object.prototype.hasOwnProperty.call(d, 'viewers'))
    return (d.viewers || []).indexOf(ctx.id) >= 0;
  return !!(idx.assignees[id] && idx.assignees[id][ctx.id]);
}

/** الملفات السرية المخفية عن العضو (hid) والظاهرة له (vis). */
function visibility(ctx, idx) {
  var hid = {}, vis = [];
  Object.keys(idx.files).forEach(function (id) {
    var d = idx.files[id];
    if (!d.confidential) return;
    if (seesFile(ctx, d, idx, id)) vis.push(id); else hid[id] = true;
  });
  return { hid: hid, vis: vis.sort() };
}

/** ملف السجل (إن وُجد) لمعرفة هل هو سري ومخفي. */
function recFile(c, d, idx) {
  if (!d) return '';
  if (c === 'files') return String(d.id || '');
  if (c === 'notices') {
    var r = String(d.ref || '');
    if (r.indexOf('form:') === 0) return idx.formFile[r.substring(5)] || '';
    if (r.indexOf('task:') === 0) return idx.taskFile[r.substring(5)] || '';
    if (r.indexOf('file:') === 0) return r.substring(5);
    return '';
  }
  // 1.36: التطبيق يحفظ الملف المحذوف في data.file (وdata.id احتياطاً لسجلات قديمة).
  if (c === 'trash') return isTrashFile(d) && d.data ? String((d.data.file && d.data.file.id) || d.data.id || '') : '';
  return d.fileId ? String(d.fileId) : d.trashedFileId ? String(d.trashedFileId) : '';
}

/** 1.36: هل يُرسل السجل لهذا العضو حسب صلاحية «عرض» قسمه؟ (السري يُفحص قبلها بقائمة من يراه) */
function seesRec(ctx, c, d, idx) {
  if (ctx.owner) return true;
  if (!d) return true;
  switch (c) {
    case 'log': return false; // سجل النظام للمالك وحده (شاشته في الإعدادات للمالك)
    case 'trash': return ctx.manager || canAny(ctx, ['trash.view', 'trash.restore', 'trash.empty']);
    case 'clients': case 'contacts': return can(ctx, 'clients.view');
    case 'files': return can(ctx, fileSec(d.kind) + '.view');
    case 'forms': return can(ctx, formSec(d.category) + '.view');
    case 'returns': return can(ctx, 'returns.view');
    case 'attachments':
      if (d.fileId === '__task__') return true;
      if (d.fileId === '__library__') return can(ctx, 'library.view');
      return can(ctx, d.isPoa ? 'poa.view' : 'docs.view');
    case 'collections': return can(ctx, 'collection.view');
    case 'requests': return can(ctx, 'requests.view');
    case 'vault': return can(ctx, 'vault.view');
    case 'tasks':
      // مهمة ملف حُذف نهائياً من السلة: لا يُعرف هل كان سرياً، فتبقى للمدير وصاحب المهمة فقط.
      if (d.trashedFileId && idx && !idx.files[String(d.trashedFileId)])
        return ctx.manager || String(d.assigneeId) === ctx.id || String(d.assignedById || '') === ctx.id;
      return true;
  }
  return true;
}

/** توقيع صلاحيات العرض: لو تغيّر يعيد الهاتف تحميل كل شيء ويمسح ما لم يعد له. */
function permSig(ctx) {
  if (ctx.owner) return 'owner';
  return (ctx.manager ? 'm|' : 's|') + Object.keys(ctx.perms).filter(function (k) { return /\.view$/.test(k); }).sort().join(',');
}

/** بصمة كلمة المرور لا تُرسل إلا لصاحبها. */
function stripHash(ctx, data) {
  var d = parse(data);
  if (d && d.key !== undefined) { delete d.key; return JSON.stringify(d); } // 1.58: عضو محذوف
  if (!d || String(d.id) === ctx.id || !d.passwordHash) return data;
  d.passwordHash = '';
  return JSON.stringify(d);
}

function changedKeys(a, b) {
  var keys = {};
  Object.keys(a || {}).forEach(function (k) { keys[k] = true; });
  Object.keys(b || {}).forEach(function (k) { keys[k] = true; });
  return Object.keys(keys).filter(function (k) {
    return JSON.stringify((a || {})[k]) !== JSON.stringify((b || {})[k]);
  });
}

function onlyIn(keys, allowed) {
  for (var i = 0; i < keys.length; i++) if (allowed.indexOf(keys[i]) < 0) return false;
  return true;
}

function typesGrew(a, b) {
  var names = function (x) { return ((x && x.taxTypes) || []).map(function (t) { return t.name; }); };
  var o = names(a), n = names(b);
  for (var i = 0; i < o.length; i++) if (n.indexOf(o[i]) < 0) return false;
  return n.length > o.length;
}

var FREE_SETTINGS = ['lastFileCode', 'clientRoles', 'bindingBases', 'courts', 'jobs'];
var SELF_MEMBER_KEYS = ['name', 'photoPath', 'photoRemoteId', 'email', 'passwordHash', 'mustChangePassword'];
var CONTENT_ADD = ['forms.add', 'exams.add', 'decisions.add', 'rulings.add'];
var CONTENT_EDIT = ['forms.edit', 'exams.edit', 'decisions.edit', 'rulings.edit'];

/** هل يحق للعضو هذه العملية؟ old/nw = البيانات قبل وبعد (null للجديد أو المحذوف). */
function allowed(ctx, c, id, isDel, old, nw, idx, hid) {
  // 1.34: الأساسي في «دليل مصلحة الضرائب» ثابت لكل الأعضاء، المالك نفسه لا يحذفه ولا يخفيه.
  if (c === 'taxLinks' && BUILTIN_TAX_LINKS.indexOf(String(id)) >= 0) {
    var tl = nw || {};
    return ctx.owner && !isDel && tl.hidden !== true && tl.hidden !== 'true';
  }
  if (ctx.owner) return true;
  var rec = nw || old || {};
  var fid = recFile(c, rec, idx);
  if (fid && hid[fid]) return false; // ملف سري لا يراه
  var isNew = !old;
  var parentDel = function () {
    var pf = idx.files[String(rec.fileId || '')];
    return can(ctx, 'trash.empty') || (pf ? can(ctx, fileSec(pf.kind) + '.delete') : canAny(ctx, ['taxFiles.delete', 'legalFiles.delete']));
  };
  switch (c) {
    case 'log':
      return true;
    case 'notices':
      if (isDel) return String(rec.userId) === ctx.id || can(ctx, 'notices.deleteAll');
      return true;
    case 'settings':
      if (FREE_SETTINGS.indexOf(id) >= 0) return true;
      if (id === 'formKinds') return can(ctx, 'deadlines.edit') || canAny(ctx, CONTENT_ADD);
      if (id === 'taxOffices') return canAny(ctx, ['offices.add', 'offices.edit', 'offices.delete', 'taxFiles.add', 'taxFiles.edit']);
      if (id === 'mailSender' || id === 'mailViewers') return can(ctx, 'mail.settings');
      if (id === 'deletedNotices') return can(ctx, 'notices.deleteAll');
      if (id === 'permTemplates') return ctx.manager && can(ctx, 'team.perms'); // 1.43
      if (id === 'logKeep') return false; // 1.43: مدة الاحتفاظ بسجل النظام للمالك وحده
      return ctx.manager;
    case 'members':
      return memberAllowed(ctx, id, isDel, old, nw);
    case 'clients':
      if (isDel) return can(ctx, 'clients.delete');
      if (isNew) return can(ctx, 'clients.add') || can(ctx, 'trash.restore');
      return can(ctx, 'clients.edit') || can(ctx, 'clients.delete');
    case 'files': {
      var sec = fileSec(rec.kind);
      if (isDel) return can(ctx, sec + '.delete');
      if (isNew) return can(ctx, sec + '.add') || can(ctx, 'trash.restore');
      var ch = changedKeys(old, nw);
      if (ch.indexOf('confidential') >= 0 || ch.indexOf('viewers') >= 0) {
        if (!ctx.manager) return false;
        ch = ch.filter(function (k) { return k !== 'confidential' && k !== 'viewers'; });
        if (!ch.length) return true;
      }
      if (onlyIn(ch, ['closed', 'archivedAt', 'archivedBy'])) return can(ctx, sec + '.archive');
      if (onlyIn(ch, ['taxTypes']) && typesGrew(old, nw)) return can(ctx, sec + '.edit') || canAny(ctx, CONTENT_ADD) || canAny(ctx, CONTENT_EDIT);
      if (onlyIn(ch, ['clientIds'])) return can(ctx, sec + '.edit') || can(ctx, 'clients.delete');
      return can(ctx, sec + '.edit');
    }
    case 'forms': {
      var fs = formSec(rec.category);
      if (isDel) return can(ctx, fs + '.delete') || parentDel();
      if (isNew) return can(ctx, fs + '.add') || can(ctx, 'trash.restore');
      return can(ctx, fs + '.edit') || can(ctx, formSpecial(rec.category));
    }
    case 'returns':
      if (isDel) return parentDel();
      return canAny(ctx, ['returns.submit', 'returns.extend', 'trash.restore']);
    case 'attachments': {
      if (rec.fileId === '__task__') return true;
      var own = String(rec.addedBy) === ctx.id;
      if (rec.fileId === '__library__') {
        if (isDel) return can(ctx, 'library.delete') || own;
        if (isNew) return can(ctx, 'library.add');
        return can(ctx, 'library.edit') || own;
      }
      var as = rec.isPoa ? 'poa' : 'docs';
      if (isDel) return can(ctx, as + '.delete') || parentDel();
      if (isNew) return can(ctx, as + '.upload') || can(ctx, 'trash.restore');
      return can(ctx, as + '.upload') || own;
    }
    case 'tasks':
      if (isDel) return can(ctx, 'tasks.delete') || parentDel();
      if (isNew) return can(ctx, 'tasks.assign') || can(ctx, 'trash.restore');
      if (String(old.assigneeId) === ctx.id && String(nw.assigneeId) === ctx.id &&
          onlyIn(changedKeys(old, nw), ['status', 'updatedAt', 'lastUpdate', 'doneNote']))
        return true; // العضو يحدّث حالة مهمته
      return canAny(ctx, ['tasks.assign', 'tasks.reassign', 'tasks.deadline', 'tasks.urge']);
    case 'holidays':
      return can(ctx, isDel ? 'holidays.delete' : isNew ? 'holidays.add' : 'holidays.edit');
    case 'contacts':
      // 1.21: من يرى العملاء يسجّل تواصله؛ والحذف لصاحب السجل أو المالك والمدير.
      if (isDel) return ctx.manager || String(rec.memberId) === ctx.id;
      if (isNew) return can(ctx, 'clients.view') && String(rec.memberId) === ctx.id;
      return ctx.manager || String(rec.memberId) === ctx.id;
    case 'collections':
      if (isDel) return can(ctx, 'collection.delete') || parentDel();
      if (isNew) return can(ctx, 'collection.add') || can(ctx, 'trash.restore');
      return can(ctx, 'collection.edit');
    case 'vault':
      // 1.34: بيانات الخزنة (كلمة السر) للمالك فقط، والحسابات بصلاحياتها.
      if (rec.kind === 'meta') return false;
      if (isDel) return can(ctx, 'vault.delete');
      if (isNew) return can(ctx, 'vault.add');
      return can(ctx, 'vault.edit');
    case 'taxLinks':
      // 1.34: روابط «دليل مصلحة الضرائب» عامة يراها الجميع، ويعدّلها المالك ومدير المكتب فقط.
      // ومن مُنح «إضافة المنظومات» يضيف منظومة جديدة (رابطاً جديداً في قسم «الدخول») ولا يعدّل غيرها.
      if (ctx.manager) return true;
      return isNew && !isDel && can(ctx, 'vault.systems') && (rec.system === true || rec.system === 'true') && rec.group === 'الدخول' && rec.hidden !== true;
    case 'requests':
      // 1.23: الطلبات المقدمة من قوالب الطلبات.
      if (isDel) return can(ctx, 'requests.delete') || parentDel();
      if (isNew) return can(ctx, 'requests.add') || can(ctx, 'trash.restore');
      return can(ctx, 'requests.edit');
    case 'reqTemplates':
      // إعدادات القوالب والقوالب المضافة للمالك والمدير ومن يُمنح «إدارة القوالب»؛
      // قائمة «علي النموذج رقم» يضيف لها من يملأ الطلبات («إضافة جديد»).
      if (id === 'appealTypes' && !isDel) return can(ctx, 'requests.templates') || can(ctx, 'requests.add');
      return can(ctx, 'requests.templates');
    case 'trash':
      if (isDel) return canAny(ctx, ['trash.restore', 'trash.empty']);
      return canAny(ctx, ['clients.delete', 'taxFiles.delete', 'legalFiles.delete']);
  }
  return ctx.manager;
}

/** 1.43: صلاحيات العضو المحفوظة كمجموعة (عضو بلا صلاحيات محفوظة له ما كان قبل 1.19). */
function permSet(m) {
  if (!m) return {};
  if (Array.isArray(m.perms)) return normPerms(m.perms);
  return normPerms(m.role === 'manager' ? managerPerms() : LEGACY_STAFF);
}

/** 1.43: مدير المكتب لا يمنح صلاحية لا يملكها هو. */
function grantsWithin(ctx, oldM, newM) {
  var before = permSet(oldM), after = permSet(newM);
  var keys = Object.keys(after);
  for (var i = 0; i < keys.length; i++) {
    var k = keys[i];
    if (ownerGrant(k) && !before[k]) return false; // 1.58: المالك وحده يمنحها
    if (k.indexOf('team.') === 0) continue; // لا تكون لغير المدير أصلاً
    if (!before[k] && !can(ctx, k)) return false;
  }
  return true;
}

/** 1.58: الحذف النهائي لعضو: المالك، أو مدير منحه المالك «حذف عضو نهائياً» للأعضاء العاديين. لا أحد يحذف المالك ولا نفسه. */
function canDeleteMember(ctx, id, old) {
  if (!old || old.role === 'owner' || id === ctx.id) return false;
  return ctx.owner || (ctx.manager && can(ctx, 'team.delete') && old.role === 'staff');
}

/** ما يبقى من عضو محذوف: اسمه بجانب أعماله، وحساب مقفول. */
function deletedMember(old) {
  return { id: old.id, name: old.name, phone: '', passwordHash: '', role: 'staff', job: '', photoPath: null, photoRemoteId: '', email: '', active: false, mustChangePassword: false, perms: [], deleted: true,
    // بصمة لا يُستخرج منها الرقم ولا كلمة المرور، ليعرف جهازه أنه حُذف. لا تُرسل لأي جهاز.
    key: old.passwordHash ? goneKey(normPhone(old.phone), String(old.passwordHash)) : '' };
}
function goneKey(phone, ph) {
  return Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, 'gone|' + phone + '|' + ph));
}

function memberAllowed(ctx, id, isDel, old, nw) {
  // المالك يمر قبل ذلك. 1.43: مدير المكتب حسب بنود «إدارة الأعضاء» الثلاثة.
  if (isDel) return false; // السجل لا يُمحى، وإلا ضاع الاسم من الأعمال (انظر deletedMember)
  if (!old) {
    if (!ctx.manager || !can(ctx, 'team.add')) return false;
    if (!nw || nw.role !== 'staff') return false; // المالك وحده يضيف مديراً
    return grantsWithin(ctx, null, nw);
  }
  if (old.role === 'owner') return false; // المالك يعدّل نفسه فقط (يمر قبل ذلك)
  if (nw && nw.role === 'owner') return false;
  var ch = changedKeys(old, nw);
  if (id === ctx.id && !ctx.manager) return onlyIn(ch, SELF_MEMBER_KEYS);
  if (id === ctx.id) return ch.indexOf('role') < 0 && ch.indexOf('perms') < 0 && ch.indexOf('active') < 0;
  if (!ctx.manager) return false;
  // تعديل مدير آخر أو جعل عضو مديراً للمالك وحده.
  if (old.role !== 'staff' || (nw && nw.role !== 'staff')) return false;
  for (var i = 0; i < ch.length; i++) {
    var k = ch[i];
    if (k === 'photoPath') continue; // مسار الصورة على كل هاتف مختلف، وليس تعديلاً
    if (k === 'perms') {
      if (!can(ctx, 'team.perms') || !grantsWithin(ctx, old, nw)) return false;
    } else if (k === 'active') {
      if (!can(ctx, 'team.stop')) return false;
    } else if (!can(ctx, 'team.add')) {
      return false;
    }
  }
  return true;
}

function pull(req, ctx) {
  var since = Number(req.since || 0);
  var recs = [];
  // 1.58: المالك يرى كل شيء، فلا تلزمه قراءة الملفات والسلة والمهام والنماذج لمعرفة السري.
  var idx = ctx.owner ? null : fileIndex();
  var vz = ctx.owner ? { hid: {}, vis: undefined } : visibility(ctx, idx);
  var filter = Object.keys(vz.hid).length > 0;
  commitChanges();
  var known = meta().c, learned = false;
  COLS.forEach(function (c) {
    if (c === 'vault' && !can(ctx, 'vault.view')) return; // 1.34: الحسابات لا تُرسل إلا لمن له الاطلاع
    if (c === 'log' && !ctx.owner) return; // 1.36: سجل النظام للمالك وحده
    // 1.58: ورقة لم تتغير بعد آخر سحب للجهاز لا تُقرأ.
    var mine = c === 'members' && ctx.grace; // 1.64: جهاز بكلمته السابقة يصله سجل صاحبه بالجديدة دائماً
    if (since > 0 && !mine && known[c] !== undefined && known[c] <= since) return;
    var v = sheet(c).getDataRange().getValues();
    if (known[c] === undefined) {
      known[c] = v.slice(1).reduce(function (m, r) { return Math.max(m, Number(r[4]) || 0); }, 0);
      learned = true;
    }
    for (var i = 1; i < v.length; i++) {
      var s = Number(v[i][4]);
      if (s <= since && !(mine && String(v[i][0]) === ctx.id)) continue;
      var data = String(v[i][3]);
      if (data) {
        var rd = parse(data);
        if (filter) {
          var fid = recFile(c, rd, idx);
          if (fid && vz.hid[fid]) continue; // الملف السري وما يتبعه لا يُرسل لمن لا يراه
        }
        if (!seesRec(ctx, c, rd, idx)) continue; // 1.36: القسم بلا «عرض» لا يُرسل
        if (c === 'members') data = stripHash(ctx, data);
      }
      recs.push({ c: c, id: String(v[i][0]), u: Number(v[i][1]), d: Number(v[i][2]) === 1, data: data, s: s });
    }
  });
  var chg = currentChg();
  if (learned) saveMeta();
  else CacheService.getScriptCache().put(CHG_KEY, String(chg), 21600);
  return { ok: true, recs: recs, hid: Object.keys(vz.hid), vis: vz.vis, pv: permSig(ctx), epoch: epoch(), chg: chg, sv: SERVER_V, emg: ctx.owner ? !!emergencyRec() : undefined, now: Date.now() };
}

function push(req, ctx, before) {
  var ops = req.ops || [];
  var by = {};
  ops.forEach(function (o) { (by[o.c] = by[o.c] || []).push(o); });
  var applied = 0, skipped = 0;
  var denied = [];
  var conflicts = [];
  var ver = Number(req.v) || 0;
  var stamp = nextStamp();
  var idx = ctx.owner ? null : fileIndex();
  var hid = ctx.owner ? {} : visibility(ctx, idx).hid;
  var ep = epoch();
  var staleEpoch = ep && String(req.epoch || '') !== ep;
  var keepChanged = false;
  var pwBefore = [], kick = []; // 1.64
  Object.keys(by).forEach(function (c) {
    if (COLS.indexOf(c) < 0) throw new Error('bad collection ' + c);
    var sh = sheet(c);
    var last = sh.getLastRow();
    var rows = last > 1 ? sh.getRange(2, 1, last - 1, 5).getValues() : [];
    var index = {};
    var was = applied;
    rows.forEach(function (r, i) { index[String(r[0])] = i; });
    by[c].forEach(function (o) {
      // 1.43: «سجل الحذف» يكتبه الخادم وحده، فما يرسله أي هاتف (ولو من نسخة احتياطية قديمة) يُتجاهل.
      if (c === 'settings' && SERVER_SETTINGS.indexOf(String(o.id)) >= 0) { skipped++; return; }
      var data = o.d ? '' : String(o.data || '');
      var i = index[String(o.id)];
      var oldRow = i === undefined || Number(rows[i][2]) === 1 ? null : parse(String(rows[i][3]));
      // 1.36: بعد «بداية جديدة للمكتب» لا يعيد جهاز قديم بيانات الدورة السابقة.
      if (staleEpoch && FRESH_COLS.indexOf(c) >= 0) {
        denied.push({ c: c, id: String(o.id), exists: !!oldRow, reason: 'stale' });
        return;
      }
      // 1.36: السجل الأكبر من الحد يُرفض وحده بدل أن يوقف الدفعة كلها.
      if (data.length > MAX_CELL) {
        denied.push({ c: c, id: String(o.id), exists: !!oldRow, reason: 'tooLarge' });
        return;
      }
      // 1.58: حذف عضو نهائياً. القاعدة على الكل حتى المالك، والمحذوف لا يرجع ولا يتغير من أي جهاز.
      var gone = false;
      if (c === 'members') {
        var dm = o.d ? null : parse(data);
        if (oldRow && oldRow.deleted && dm && dm.deleted) { skipped++; return; }
        gone = !!(dm && dm.deleted);
        if (o.d || (oldRow && oldRow.deleted) || (gone && !canDeleteMember(ctx, String(o.id), oldRow))) {
          denied.push({ c: c, id: String(o.id), exists: !!oldRow });
          return;
        }
        if (gone) {
          data = JSON.stringify(deletedMember(oldRow));
          try {
            PropertiesService.getScriptProperties().deleteProperty('devs_' + normPhone(oldRow.phone));
            PropertiesService.getScriptProperties().deleteProperty('DEV_' + o.id);
          } catch (x) {}
        }
      }
      // 1.36: عضو وصل سجله بلا بصمة (لأن البصمة لا تُرسل لغير صاحبها) تبقى بصمته كما هي.
      if (c === 'members' && !gone && oldRow && oldRow.passwordHash) {
        var nm = parse(data);
        if (nm && !nm.passwordHash) { nm.passwordHash = oldRow.passwordHash; data = JSON.stringify(nm); }
      }
      // 1.59: ما يحفظه الخادم كما هو رغم ما أرسله الجهاز (البريد المؤكد، خانات قانون 6، الإشعار المقروء).
      var kept = false;
      // 1.64: كلمة المرور لا تتغير إلا بطلب صريح (pw)؛ ومن نسخة أقدم: ليس من جهاز ما زال على كلمته السابقة.
      if (c === 'members' && !o.d && !gone && oldRow && oldRow.passwordHash) {
        var pm = parse(data);
        if (pm && pm.passwordHash !== oldRow.passwordHash && !(ver >= V_DEV ? o.pw === 1 : !(ctx.grace && String(o.id) === ctx.id))) {
          pm.passwordHash = oldRow.passwordHash;
          pm.mustChangePassword = oldRow.mustChangePassword;
          data = JSON.stringify(pm);
          kept = true;
        }
      }
      if (!o.d && !gone) {
        var fixed = c === 'members' ? keepEmail(ctx, ver, o, oldRow, parse(data))
          : c === 'files' ? keepLaw6(ver, oldRow, parse(data))
          : c === 'notices' && oldRow && oldRow.read ? keepRead(parse(data)) : null;
        if (fixed) { data = JSON.stringify(fixed.d); kept = kept || fixed.changed; }
      }
      // 1.36: ساعة هاتف متقدمة لا تجعل تعديله يغلب كل تعديل بعده.
      var u = Number(o.u);
      if (u > stamp + MAX_FUTURE_MS) u = stamp;
      if (kept) u = Math.max(u, stamp, Number(rows[i] ? rows[i][1] : 0) + 1);
      if (gone) u = Math.max(u, Number(rows[i][1]) || 0);
      var row = [String(o.id), u, o.d ? 1 : 0, data, stamp];
      // 1.34: الأساسي في «دليل مصلحة الضرائب» يُفحص للمالك أيضاً (لا حذف ولا إخفاء).
      if (!gone && (!ctx.owner || (c === 'taxLinks' && BUILTIN_TAX_LINKS.indexOf(String(o.id)) >= 0))) {
        if (!allowed(ctx, c, String(o.id), !!o.d, oldRow, o.d ? null : parse(data), idx, hid)) {
          denied.push({ c: c, id: String(o.id), exists: !!oldRow });
          return;
        }
      }
      // 1.59: السجل تغيّر على الخادم بعد النسخة التي عدّلها هذا الجهاز: تُعاد له ليدمج التعديلين بالخانة.
      if (!o.d && !gone && o.b !== undefined && o.b !== null && oldRow && Number(rows[i][1]) !== Number(o.b) &&
          String(rows[i][3]) !== data && MERGE_COLS.indexOf(c) >= 0 && (ctx.owner || seesRec(ctx, c, oldRow, idx))) {
        conflicts.push({ c: c, id: String(o.id), u: Number(rows[i][1]), data: String(rows[i][3]) });
        return;
      }
      if (i === undefined) {
        index[String(o.id)] = rows.length;
        rows.push(row);
        applied++;
      } else if (Number(rows[i][1]) <= u) {
        rows[i] = row;
        applied++;
        if (c === 'members' && !gone && oldRow) {
          var am = parse(data) || {};
          if (am.active === false && oldRow.active !== false) kick.push(oldRow);
          else if (am.passwordHash !== oldRow.passwordHash) (String(o.id) === ctx.id ? pwBefore : kick).push(oldRow);
        }
        // الجهاز يسحب النسخة التي ثبّتها الخادم (رد تفهمه كل النسخ منذ 1.36، بلا رسالة).
        if (kept) denied.push({ c: c, id: String(o.id), exists: true, reason: 'stale' });
      } else {
        skipped++;
      }
    });
    if (applied > was) {
      mark(c, stamp);
      sh.getRange(2, 1, rows.length, 5).setValues(rows);
    }
    if (c === 'settings' && by[c].some(function (o) { return String(o.id) === 'logKeep'; })) keepChanged = true;
  });
  if (keepChanged) { try { pruneLog(true); } catch (x) {} } // 1.43: المدة الجديدة تُطبَّق فوراً
  // 1.64: من غيّر كلمته بنفسه تكمل أجهزته؛ ومن غيّرها له غيره أو أوقفه تخرج أجهزته كلها.
  pwBefore.forEach(keepDevs);
  kick.forEach(function (m) { kickDevs(m, '', ''); });
  commitChanges();
  // prev = الختم قبل هذا الرفع: لو كان هو ما عند الجهاز فلا جديد من غيره ولا يلزمه سحب.
  return { ok: true, applied: applied, skipped: skipped, denied: denied, conflicts: conflicts, epoch: ep, prev: before || 0, chg: meta().t, s: stamp, now: Date.now() };
}

// ---------------- 1.59: ما لا يمحوه جهاز آخر ----------------
// الأقسام التي يدمج التطبيق تعديلاتها بالخانة (نفس SyncRepository.mergeCols).
var MERGE_COLS = ['clients', 'files', 'forms', 'returns', 'attachments', 'tasks', 'collections', 'requests', 'contacts', 'taxLinks'];
var LAW6_KEYS = ['law6', 'law6Date', 'law6Status', 'law6Turnover', 'law6Basis', 'law6Start', 'law6End', 'law6Checks'];

/** جهاز قبل 1.58 (لا يرسل رقم نسخته) قد لا يعرف خانات قانون 6: غيابها من عنده ليس إلغاءً لها. */
function keepLaw6(ver, old, nw) {
  if (ver >= 158 || !old || !nw || !old.law6 || nw.law6 !== undefined) return null;
  LAW6_KEYS.forEach(function (k) { if (old[k] !== undefined) nw[k] = old[k]; });
  return { d: nw, changed: true };
}

function keepRead(nw) {
  if (!nw || nw.read) return null;
  nw.read = true;
  return { d: nw, changed: false };
}

/**
 * البريد المؤكد يكتبه الخادم وحده بعد الكود. يُقبل تغيير البريد في سجل العضو (غير مؤكد) فقط:
 * ممن يدير بيانات العضو وبطلب صريح (em)، أو من نسخة أقدم من 1.59 ما دام البريد القديم غير مؤكد.
 */
function keepEmail(ctx, ver, o, old, nw) {
  if (!nw) return null;
  var was = JSON.stringify([nw.email || '', nw.emailOk === true]);
  if (!old) {
    delete nw.emailOk;
  } else {
    var a = String(old.email || ''), b = String(nw.email || '');
    var byManager = o.em === 1 && String(o.id) !== ctx.id;
    var byOld = ver < 159 && old.emailOk !== true;
    if (a !== b && !byManager && !byOld) nw.email = a;
    if (old.emailOk === true && String(nw.email || '') === a && a) nw.emailOk = true; else delete nw.emailOk;
  }
  return { d: nw, changed: !!old && was !== JSON.stringify([nw.email || '', nw.emailOk === true]) };
}

// ---------------- 1.59: البريد واستعادة كلمة السر ----------------
var CODE_SEC = 600;          // صلاحية الكود 10 دقائق
var CODE_TRIES = 5;          // محاولات الكود الواحد
var CODE_GAP_SEC = 60;       // بين كود والذي بعده
var CODES_PER_6H = 5;        // أكواد لكل رقم أو عضو كل 6 ساعات
var MAIL_DAY_CAP = 60;       // كل رسائل الأكواد في اليوم (حد جيميل المجاني 100)
var EMAIL_RE = /^[^@\s<>",;]+@[^@\s<>",;]+\.[^@\s<>",;]{2,}$/;

function cacheGet(k) { return parse(CacheService.getScriptCache().get(k)); }
function cachePut(k, v, sec) { CacheService.getScriptCache().put(k, JSON.stringify(v), sec); }
function cacheDel(k) { CacheService.getScriptCache().remove(k); }

function recSecret() {
  var p = PropertiesService.getScriptProperties();
  var s = p.getProperty('REC_SECRET');
  if (!s) { s = Utilities.getUuid() + Utilities.getUuid(); p.setProperty('REC_SECRET', s); }
  return s;
}
function seal(kind, who, v) {
  return Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, recSecret() + '|' + kind + '|' + who + '|' + v));
}
/** كود من 6 أرقام من معرّفات جوجل العشوائية (لا Math.random). */
function newCode() {
  var d = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, Utilities.getUuid() + Utilities.getUuid() + recSecret());
  var n = 0;
  for (var i = 0; i < 6; i++) n = (n * 256 + ((Number(d[i]) + 256) % 256)) % 1000000007;
  return ('000000' + (n % 1000000)).slice(-6);
}
function isHash(h) { return /^[0-9a-f]{64}$/.test(String(h || '')); }

/** هل يُسمح بكود جديد الآن؟ الحد على الرقم نفسه سواء كان مسجلاً أم لا، فلا يكشف الرد شيئاً. */
function codeAllowed(kind, who) {
  var k = 'cq_' + kind + '_' + who;
  var q = cacheGet(k) || { n: 0, at: 0 };
  var now = Date.now();
  if (q.n >= CODES_PER_6H || now - q.at < CODE_GAP_SEC * 1000) return false;
  cachePut(k, { n: q.n + 1, at: now }, 21600);
  return true;
}
/** حد الرسائل اليومي للمكتب كله. */
function mailAllowed() {
  var p = PropertiesService.getScriptProperties();
  var day = new Date().toISOString().substring(0, 10);
  var m = parse(p.getProperty('MAIL_DAY')) || {};
  var n = m.d === day ? Number(m.n) || 0 : 0;
  if (n >= MAIL_DAY_CAP) return false;
  p.setProperty('MAIL_DAY', JSON.stringify({ d: day, n: n + 1 }));
  return true;
}
function sendMail(to, subject, lines, code) {
  var esc = function (t) { return String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
  var html = '<div dir="rtl" style="font-family:Tahoma,Arial,sans-serif;font-size:15px;color:#1e2547;line-height:1.9">' +
    lines.map(function (l) { return '<p style="margin:0 0 10px">' + esc(l) + '</p>'; }).join('') +
    (code ? '<p dir="ltr" style="font-size:30px;letter-spacing:8px;font-weight:bold;text-align:center;margin:18px 0">' + esc(code) + '</p>' : '') +
    '<p style="margin:14px 0 0;color:#6b7280;font-size:13px">مكتب السايح للاستشارات والمنازعات الضريبية والقانونية</p></div>';
  GmailApp.sendEmail(to, subject, lines.concat(code ? [code] : []).join('\n'), { htmlBody: html, name: 'مكتب السايح' });
}

function memberRows() {
  var sh = sheet('members');
  var last = sh.getLastRow();
  return last > 1 ? sh.getRange(2, 1, last - 1, 5).getValues() : [];
}
/** العضو المفعّل صاحب الرقم (أو المعرّف): {i، d}. */
function activeMember(test) {
  var rows = memberRows();
  for (var i = 0; i < rows.length; i++) {
    if (Number(rows[i][2]) === 1) continue;
    var d = parse(String(rows[i][3]));
    if (d && d.active !== false && d.deleted !== true && test(d)) return { i: i, d: d, u: Number(rows[i][1]) || 0 };
  }
  return null;
}
/** يعدّل سجل عضو من الخادم نفسه، ويسجّل سطراً في سجل النظام. */
function writeMember(m, patch, action) {
  Object.keys(patch).forEach(function (k) { m.d[k] = patch[k]; });
  var stamp = nextStamp();
  var u = Math.max(stamp, m.u + 1);
  mark('members', stamp);
  sheet('members').getRange(m.i + 2, 1, 1, 5).setValues([[String(m.d.id), u, 0, JSON.stringify(m.d), stamp]]);
  srvLog(m.d.id, action);
  commitChanges();
}

/** محاولة كود: يعيد السجل عند الصحة ويلغي الكود، وإلا خطأ code، وبعد 5 محاولات يُقفل الكود. */
function takeCode(key, kind, who, code) {
  var r = cacheGet(key);
  if (!r || Date.now() > r.exp) throw new Error('codeExpired');
  if (r.h !== seal(kind, who, String(code || '').replace(/[^0-9]/g, ''))) {
    r.n = (Number(r.n) || 0) + 1;
    if (r.n >= CODE_TRIES) { cacheDel(key); throw new Error('codeLocked'); }
    cachePut(key, r, Math.max(1, Math.ceil((r.exp - Date.now()) / 1000)));
    throw new Error('codeWrong');
  }
  cacheDel(key);
  return r;
}

/** «نسيت كلمة السر؟»: كود على البريد المؤكد. الرد واحد دائماً، والمدة متقاربة. */
function recoverStart(req, release) {
  var phone = normPhone(req.phone);
  var same = { ok: true, sec: CODE_SEC, gap: CODE_GAP_SEC };
  if (phone.length < 8 || phone.length > 15) return same;
  if (!codeAllowed('rec', phone)) return same;
  var m = activeMember(function (d) { return normPhone(d.phone) === phone; });
  var to = m && m.d.emailOk === true && EMAIL_RE.test(String(m.d.email || '')) ? String(m.d.email) : '';
  if (to && mailAllowed()) {
    var code = newCode();
    cachePut('rc_' + phone, { h: seal('rec', phone, code), n: 0, exp: Date.now() + CODE_SEC * 1000 }, CODE_SEC);
    if (release) release();
    try {
      sendMail(to, 'كود استعادة كلمة السر', ['كود استعادة كلمة السر في تطبيق السايح، صالح 10 دقائق.', 'لا تعطِ الكود لأحد. لو لم تطلبه فتجاهل الرسالة، وكلمة السر تبقى كما هي.'], code);
    } catch (x) { noteMailError(x); }
  } else {
    if (release) release();
    Utilities.sleep(600 + Math.floor(Math.random() * 900));
  }
  return same;
}

/** آخر خطأ إرسال، للتشخيص من محرر السكربت فقط (لا يُرسل لأي جهاز). */
function noteMailError(x) {
  try { PropertiesService.getScriptProperties().setProperty('MAIL_ERR', new Date().toISOString() + ' ' + String(x && x.message ? x.message : x).substring(0, 300)); } catch (e) {}
}

function recoverCheck(req) {
  var phone = normPhone(req.phone);
  takeCode('rc_' + phone, 'rec', phone, req.code);
  return recoverToken(phone, false);
}
function recoverToken(phone, emg) {
  var t = Utilities.getUuid() + Utilities.getUuid();
  cachePut('rt_' + phone, { h: seal('tok', phone, t), emg: emg, exp: Date.now() + CODE_SEC * 1000 }, CODE_SEC);
  return { ok: true, token: t };
}

/** كلمة سر جديدة بعد كود صحيح. بعد كود الطوارئ يُلغى الكود والبريد القديم معاً. */
function recoverSet(req) {
  var phone = normPhone(req.phone);
  var key = 'rt_' + phone;
  var r = cacheGet(key);
  if (!r || Date.now() > r.exp || r.h !== seal('tok', phone, String(req.token || ''))) throw new Error('codeExpired');
  if (!isHash(req.nph)) throw new Error('bad request');
  var m = activeMember(function (d) { return normPhone(d.phone) === phone && (!r.emg || d.role === 'owner'); });
  if (!m) throw new Error('codeExpired');
  cacheDel(key);
  keepDevs(m.d); // 1.64: أجهزته الأخرى تكمل، والتطبيق يسأله بعدها عن الخروج منها
  var patch = { passwordHash: String(req.nph), mustChangePassword: false };
  if (r.emg) { patch.email = ''; patch.emailOk = false; }
  writeMember(m, patch, r.emg ? 'استعادة كلمة السر بكود الطوارئ' : 'استعادة كلمة السر بكود البريد');
  if (r.emg) PropertiesService.getScriptProperties().deleteProperty('EMG');
  ['fail_' + phone, 'fail_' + phone + '_' + String(req.dev || '').substring(0, 64), 'ef_' + phone].forEach(cacheDel);
  return { ok: true };
}

/** إثبات كلمة السر الحالية (5 محاولات كل 15 دقيقة). */
function proveCurrent(req, ctx) {
  var k = 'pf_' + ctx.id;
  var n = Number(cacheGet(k) || 0);
  if (n >= 5) throw new Error('tooMany');
  if (!isHash(req.cur) || String(req.cur) !== String(ctx.me.passwordHash)) { cachePut(k, n + 1, 900); throw new Error('wrongCurrent'); }
  cacheDel(k);
}

/** بريد جديد أو تأكيد المسجل: كود إلى البريد نفسه. القديم يبقى سارياً حتى يُؤكَّد الجديد. */
function emailStart(req, ctx, release) {
  if (!ctx.id) throw new Error('forbidden');
  var email = String(req.email || '').trim();
  if (!EMAIL_RE.test(email) || email.length > 120) throw new Error('badEmail');
  // تأكيد البريد المسجل كما هو لا يلزمه كلمة السر؛ والجديد يلزمه.
  if (email !== String(ctx.me.email || '') || ctx.me.emailOk === true) proveCurrent(req, ctx);
  if (!codeAllowed('em', ctx.id)) throw new Error('tooSoon');
  if (!mailAllowed()) throw new Error('mailCap');
  var code = newCode();
  cachePut('ec_' + ctx.id, { h: seal('em', ctx.id, code), email: email, n: 0, exp: Date.now() + CODE_SEC * 1000 }, CODE_SEC);
  if (release) release();
  try {
    sendMail(email, 'كود تأكيد البريد', ['كود تأكيد هذا البريد في تطبيق السايح، صالح 10 دقائق.', 'بعد التأكيد يُستخدم البريد لاستعادة كلمة السر. لو لم تطلبه فتجاهل الرسالة.'], code);
  } catch (x) { noteMailError(x); cacheDel('ec_' + ctx.id); throw new Error('mailFailed'); }
  return { ok: true, sec: CODE_SEC, gap: CODE_GAP_SEC };
}

function emailConfirm(req, ctx, release) {
  if (!ctx.id) throw new Error('forbidden');
  var r = takeCode('ec_' + ctx.id, 'em', ctx.id, req.code);
  var m = activeMember(function (d) { return String(d.id) === ctx.id; });
  if (!m) throw new Error('forbidden');
  var was = m.d.emailOk === true ? String(m.d.email || '') : '';
  var changed = was && was.toLowerCase() !== r.email.toLowerCase();
  writeMember(m, { email: r.email, emailOk: true }, changed ? 'تغيير البريد الإلكتروني وتأكيده' : 'تأكيد البريد الإلكتروني');
  if (changed && mailAllowed()) {
    if (release) release();
    try {
      sendMail(was, 'تغيّر البريد المسجل', ['تغيّر البريد المسجل لحسابك في تطبيق السايح، ولم يعد هذا البريد يُستخدم لاستعادة كلمة السر.', 'لو لم تغيّره بنفسك فكلّم مالك المكتب فوراً.'], '');
    } catch (x) { noteMailError(x); }
  }
  return { ok: true, email: r.email };
}

// كود الطوارئ للمالك وحده: يُنشئه التطبيق ويعرضه مرة واحدة، ولا يصل الخادم منه إلا بصمة تُختم بسر الخادم.
function emergencyRec() { return parse(PropertiesService.getScriptProperties().getProperty('EMG')); }

function emergencySet(req, ctx) {
  if (!ctx.owner || !ctx.id) throw new Error('forbidden');
  proveCurrent(req, ctx);
  if (!isHash(req.h)) throw new Error('bad request');
  PropertiesService.getScriptProperties().setProperty('EMG', JSON.stringify({ h: seal('emg', ctx.id, req.h), at: Date.now() }));
  var m = activeMember(function (d) { return String(d.id) === ctx.id; });
  if (m) writeMember(m, {}, 'إنشاء كود طوارئ جديد');
  return { ok: true };
}

function emergencyUse(req) {
  var phone = normPhone(req.phone);
  var k = 'ef_' + phone;
  var n = Number(cacheGet(k) || 0);
  if (n >= CODE_TRIES) throw new Error('codeLocked');
  var m = activeMember(function (d) { return d.role === 'owner' && normPhone(d.phone) === phone; });
  var e = emergencyRec();
  if (!m || !e || !isHash(req.h) || e.h !== seal('emg', String(m.d.id), req.h)) {
    cachePut(k, n + 1, 900);
    throw new Error('codeWrong');
  }
  return recoverToken(phone, true);
}

/**
 * آخر حل لو فقد المالك كلمة السر والبريد وكود الطوارئ معاً: يُشغَّل يدوياً من محرر السكربت بحساب جوجل المكتب فقط.
 * يضع كلمة سر مؤقتة عشوائية للمالك ويكتبها في سجل التنفيذ (Logger) وحده، وعليه تغييرها عند أول دخول.
 */
function resetOwnerPassword() {
  var m = activeMember(function (d) { return d.role === 'owner'; });
  if (!m) throw new Error('no owner');
  var tmp = 'S' + newCode() + 'x' + newCode();
  var bytes = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, 'alsayeh-office:' + tmp, Utilities.Charset.UTF_8);
  var hex = '';
  for (var i = 0; i < bytes.length; i++) hex += ('0' + ((Number(bytes[i]) + 256) % 256).toString(16)).slice(-2);
  kickDevs(m.d, '', '');
  writeMember(m, { passwordHash: hex, mustChangePassword: true }, 'كلمة سر مؤقتة للمالك من حساب المكتب');
  CacheService.getScriptCache().remove('fail_' + normPhone(m.d.phone));
  Logger.log('كلمة السر المؤقتة للمالك: ' + tmp);
}

// ---------------- 1.59: تنظيف الإشعارات القديمة ----------------
// نفس القاعدة في التطبيق (noticeExpired): المقروء بعد 60 يوماً، وغيره بعد 120، والمحذوف بعد 120.
var DAY_MS = 24 * 60 * 60 * 1000;
function pruneNotices() {
  var props = PropertiesService.getScriptProperties();
  var now = Date.now();
  if (now - Number(props.getProperty('NOTICES_PRUNED_AT') || 0) < 12 * 60 * 60 * 1000) return 0;
  props.setProperty('NOTICES_PRUNED_AT', String(now));
  var sh = sheet('notices');
  var last = sh.getLastRow();
  if (last < 2) return 0;
  var rows = sh.getRange(2, 1, last - 1, 5).getValues();
  var keep = rows.filter(function (r) {
    if (String(r[0]) === '') return false;
    if (Number(r[2]) === 1) return now - Number(r[1]) < 120 * DAY_MS;
    var d = parse(String(r[3]));
    var at = d ? Date.parse(d.at) : 0;
    if (!at) return now - Number(r[1]) < 120 * DAY_MS;
    return now - at < (d.read ? 60 : 120) * DAY_MS;
  });
  if (keep.length === rows.length) return 0;
  mark('notices', nextStamp());
  sh.getRange(2, 1, last - 1, 5).clearContent();
  if (keep.length) sh.getRange(2, 1, keep.length, 5).setValues(keep);
  return rows.length - keep.length;
}

/**
 * 1.34: سر الخادم لحسابات منظومات الضرائب. يُشتق مفتاح التشفير على الموبايل منه ومن كلمة سر الخزنة
 * (4 أرقام)، فالشيت وحده أو الأرقام وحدها لا تكفي لفك كلمات المرور. محفوظ في Script Properties لا في الشيت.
 */
function vaultKey(ctx) {
  if (!can(ctx, 'vault.view')) throw new Error('forbidden');
  var p = PropertiesService.getScriptProperties();
  var s = p.getProperty('VAULT_SECRET');
  if (!s) {
    s = Utilities.getUuid() + Utilities.getUuid();
    p.setProperty('VAULT_SECRET', s);
  }
  return { ok: true, secret: s };
}

function upload(req, ctx) {
  if (String(req.b64 || '').length > MAX_UPLOAD_B64) throw new Error('tooLarge');
  var blob = Utilities.newBlob(Utilities.base64Decode(req.b64), req.mime || 'application/octet-stream', req.name || 'file');
  var f = DriveApp.getFolderById(FOLDER_ID).createFile(blob);
  return { ok: true, id: f.getId() };
}

function download(req, ctx) {
  if (!ctx.owner && !canDownload(ctx, String(req.id))) throw new Error('forbidden');
  var f = DriveApp.getFileById(String(req.id));
  return { ok: true, b64: Utilities.base64Encode(f.getBlob().getBytes()) };
}

/** مرفق ملف سري لا يراه العضو، أو قسم لا يملك عرضه: لا يُنزَّل. صور الأعضاء وغيرها مسموحة. */
function canDownload(ctx, remoteId) {
  var v = sheet('attachments').getDataRange().getValues();
  for (var i = 1; i < v.length; i++) {
    var d = parse(String(v[i][3]));
    if (!d || String(d.remoteId) !== remoteId) continue;
    if (d.fileId === '__library__') return can(ctx, 'library.view');
    if (d.fileId === '__task__') return true;
    if (!can(ctx, d.isPoa ? 'poa.view' : 'docs.view')) return false;
    var idx = fileIndex();
    return !visibility(ctx, idx).hid[String(d.fileId)];
  }
  return true;
}

function deleteFile(req, ctx) {
  if (!ctx.manager && !canDeleteRemote(ctx, String(req.id))) throw new Error('forbidden');
  DriveApp.getFileById(String(req.id)).setTrashed(true);
  return { ok: true };
}

/** 1.36: حذف ملف من Drive يتبع صلاحية حذف المرفق نفسه، لا أي صلاحية حذف. */
function canDeleteRemote(ctx, remoteId) {
  var v = sheet('attachments').getDataRange().getValues();
  for (var i = 1; i < v.length; i++) {
    var d = parse(String(v[i][3]));
    if (!d || String(d.remoteId) !== remoteId) continue;
    var own = String(d.addedBy) === ctx.id;
    if (d.fileId === '__task__') return own || canAny(ctx, ['tasks.delete', 'tasks.assign']);
    if (d.fileId === '__library__') return own || can(ctx, 'library.delete');
    var idx = fileIndex();
    if (visibility(ctx, idx).hid[String(d.fileId)]) return false;
    var pf = idx.files[String(d.fileId)];
    return own || can(ctx, d.isPoa ? 'poa.delete' : 'docs.delete') || can(ctx, 'trash.empty') ||
      (pf ? can(ctx, fileSec(pf.kind) + '.delete') : false);
  }
  // مرفق ملف محذوف في السلة: من يفرّغ السلة.
  return can(ctx, 'trash.empty');
}

// ---------------- 1.43: مدة الاحتفاظ بسجل النظام وحذفه ----------------
var SERVER_SETTINGS = ['logPurge'];
var LOG_KEEP_OPTIONS = [10, 20, 30];
var LOG_KEEP_DEFAULT = 10;
var LOG_PRUNE_EVERY_MS = 60 * 60 * 1000;

/** قيمة إعداد محفوظ في ورقة الإعدادات (أو null). */
function settingValue(id) {
  var v = sheet('settings').getDataRange().getValues();
  for (var i = 1; i < v.length; i++) {
    if (String(v[i][0]) !== id || Number(v[i][2]) === 1) continue;
    var d = parse(String(v[i][3]));
    return d ? d.value : null;
  }
  return null;
}

/** يكتب إعداداً من الخادم نفسه، فيصل لكل الهواتف مع السحب التالي. */
function setSettingValue(id, value, stamp) {
  stamp = Math.max(stamp, nextStamp());
  mark('settings', stamp);
  var st = sheet('settings');
  var last = st.getLastRow();
  var rows = last > 1 ? st.getRange(2, 1, last - 1, 5).getValues() : [];
  var row = [id, stamp, 0, JSON.stringify({ id: id, value: value }), stamp];
  for (var i = 0; i < rows.length; i++) {
    if (String(rows[i][0]) === id) { st.getRange(i + 2, 1, 1, 5).setValues([row]); return; }
  }
  st.getRange(last + 1, 1, 1, 5).setValues([row]);
}

function logKeepDays() {
  var n = Number(settingValue('logKeep'));
  return LOG_KEEP_OPTIONS.indexOf(n) >= 0 ? n : LOG_KEEP_DEFAULT;
}

/** «سجل الحذف»: آخر حذف يدوي وآخر حذف تلقائي. */
function logPurgeInfo() {
  var v = settingValue('logPurge');
  return v && typeof v === 'object' ? v : {};
}

/**
 * يحذف من ورقة السجل ما مضى عليه أكثر من مدة الاحتفاظ (10 أو 20 أو 30 يوماً، الافتراضي 10)،
 * ويسجّل الحذف التلقائي في «سجل الحذف». [force] يتجاهل المهلة بين مرتين (عند تغيير المدة).
 */
function pruneLog(force) {
  var props = PropertiesService.getScriptProperties();
  var now = Date.now();
  var lastAt = Number(props.getProperty('LOG_PRUNED_AT') || 0);
  if (!force && now - lastAt < LOG_PRUNE_EVERY_MS) return 0;
  props.setProperty('LOG_PRUNED_AT', String(now));
  var cut = now - logKeepDays() * 24 * 60 * 60 * 1000;
  var sh = sheet('log');
  var last = sh.getLastRow();
  if (last < 2) return 0;
  var rows = sh.getRange(2, 1, last - 1, 5).getValues();
  var keep = rows.filter(function (r) { return String(r[0]) !== '' && Number(r[1]) >= cut; });
  var gone = rows.filter(function (r) { return String(r[0]) !== ''; }).length - keep.length;
  if (gone <= 0) return 0;
  mark('log', nextStamp());
  sh.getRange(2, 1, last - 1, 5).clearContent();
  if (keep.length) sh.getRange(2, 1, keep.length, 5).setValues(keep);
  var info = logPurgeInfo();
  info.autoAt = now;
  info.autoCount = gone;
  setSettingValue('logPurge', info, now);
  return gone;
}

/** حذف سجل النظام كله، للمالك وحده (التطبيق يطلب البصمة أو كلمة المرور قبله). */
function clearLog(req, ctx) {
  if (!ctx.owner) throw new Error('forbidden');
  var now = Date.now();
  var sh = sheet('log');
  var last = sh.getLastRow();
  var n = 0;
  if (last >= 2) {
    var rows = sh.getRange(2, 1, last - 1, 5).getValues();
    n = rows.filter(function (r) { return String(r[0]) !== ''; }).length;
    mark('log', nextStamp());
    sh.getRange(2, 1, last - 1, 5).clearContent();
  }
  var info = logPurgeInfo();
  info.manualAt = now;
  info.manualBy = ctx.id;
  info.manualCount = n;
  setSettingValue('logPurge', info, now);
  commitChanges();
  return { ok: true, n: n, logPurge: info, now: now };
}

/**
 * 1.36: «بداية جديدة للمكتب» للمالك وحده حتى FRESH_START_UNTIL. تمسح بيانات العملاء والملفات وكل ما يتبعها،
 * وتُبقي الأعضاء والمكتبة والأدلة وقوالب الطلبات والعطلات والإعدادات، ويرجع رقم الملف إلى 0001.
 * رقم الدورة الجديد يجعل كل هاتف يمسح بياناته القديمة ويرفض الخادم ما يرسله جهاز من الدورة السابقة.
 */
function freshStart(req, ctx) {
  if (!ctx.owner) throw new Error('forbidden');
  if (Date.now() > FRESH_START_UNTIL) throw new Error('freshExpired');
  var stamp = nextStamp();
  var started = Date.now();
  FRESH_COLS.concat(['settings', 'log']).forEach(function (c) { mark(c, stamp); });
  var wiped = {};
  var remote = [];
  FRESH_COLS.forEach(function (c) {
    var sh = sheet(c);
    var last = sh.getLastRow();
    if (last < 2) { wiped[c] = 0; return; }
    var rows = sh.getRange(2, 1, last - 1, 5).getValues();
    var keep = [];
    rows.forEach(function (r) {
      var d = Number(r[2]) === 1 ? null : parse(String(r[3]));
      if (c === 'attachments' && d && d.fileId === '__library__') { keep.push(r); return; } // المكتبة تبقى
      if (c === 'vault' && d && d.kind !== 'acct') { keep.push(r); return; } // كلمة سر الخزنة والمنظومات تبقى، والحسابات تُمسح
      if (c === 'attachments' && d && d.remoteId) remote.push(String(d.remoteId));
    });
    wiped[c] = rows.length - keep.length;
    sh.getRange(2, 1, last - 1, 5).clearContent();
    if (keep.length) {
      keep.forEach(function (r) { r[4] = stamp; });
      sh.getRange(2, 1, keep.length, 5).setValues(keep);
    }
  });
  // رقم الملف يرجع للبداية.
  var st = sheet('settings');
  var sl = st.getLastRow();
  var srows = sl > 1 ? st.getRange(2, 1, sl - 1, 5).getValues() : [];
  var sRow = ['lastFileCode', stamp, 0, JSON.stringify({ id: 'lastFileCode', value: 0 }), stamp];
  var at = -1;
  srows.forEach(function (r, i) { if (String(r[0]) === 'lastFileCode') at = i; });
  if (at >= 0) srows[at] = sRow; else srows.push(sRow);
  if (srows.length) st.getRange(2, 1, srows.length, 5).setValues(srows);
  var ep = Utilities.getUuid();
  var props = PropertiesService.getScriptProperties();
  props.setProperty('EPOCH', ep);
  props.setProperty('FRESH_AT', String(stamp));
  sheet('log').appendRow(['fresh-' + stamp, stamp, 0, JSON.stringify({ id: 'fresh-' + stamp, userId: ctx.id, action: 'بداية جديدة للمكتب: مُسحت بيانات العملاء والملفات وما يتبعها', at: new Date(stamp).toISOString() }), stamp]);
  // ملفات المرفقات الممسوحة إلى سلة Drive (تبقى فيها 30 يوماً)، في حدود وقت التشغيل.
  commitChanges();
  var trashed = 0;
  for (var k = 0; k < remote.length; k++) {
    if (Date.now() - started > 240000) break;
    try { DriveApp.getFileById(remote[k]).setTrashed(true); trashed++; } catch (x) {}
  }
  return { ok: true, epoch: ep, wiped: wiped, driveTrashed: trashed, driveLeft: remote.length - trashed, now: Date.now() };
}

/** يمسح كل البيانات ويُبقي العناوين (يُشغَّل يدوياً بأمر المالك فقط). */
function wipeAll() {
  COLS.forEach(function (c) {
    var sh = sheet(c);
    var last = sh.getLastRow();
    if (last > 1) sh.getRange(2, 1, last - 1, 5).clearContent();
  });
}

// ---------------- بريد الضرائب (1.11) ----------------
var FWD_SENDER = 'forwarding-noreply@google.com';
var MAX_BODY = 1500;

/** شغّلها مرة واحدة من المحرر للموافقة على صلاحية Gmail من حساب المكتب. لا تغيّر شيئاً في البريد. */
function authorizeMail() {
  var n = GmailApp.getInboxUnreadCount();
  Logger.log('تمت الموافقة. بريد المكتب: ' + Session.getEffectiveUser().getEmail() + ' · غير المقروء: ' + n);
}

function firstEmail(text, skip) {
  var m = String(text || '').match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g) || [];
  for (var i = 0; i < m.length; i++) {
    var e = m[i].toLowerCase();
    if (skip.indexOf(e) < 0) return e;
  }
  return '';
}

/**
 * رسائل منظومة الضرائب المحوّلة من بريد العملاء + أكواد تأكيد التحويل.
 * req.sender: عنوان مرسل المنظومة كما يحدده المالك في التطبيق (فارغ = أكواد التحويل فقط).
 * لكل رسالة نرجع المرسل إليه الأصلي (to): التحويل التلقائي يحتفظ به، ومنه يعرف التطبيق العميل.
 */
function mail(req) {
  var office = Session.getEffectiveUser().getEmail().toLowerCase();
  var days = Math.min(Number(req.days || 120), 365);
  var sender = String(req.sender || '').trim();
  var msgs = [];
  if (sender) {
    var threads = GmailApp.search('from:(' + sender + ') newer_than:' + days + 'd', 0, 100);
    threads.forEach(function (t) {
      t.getMessages().forEach(function (m) {
        if (String(m.getFrom()).toLowerCase().indexOf(sender.toLowerCase()) < 0) return;
        var body = String(m.getPlainBody() || '').replace(/\s+/g, ' ').trim();
        msgs.push({ id: m.getId(), at: m.getDate().toISOString(), from: m.getFrom(), to: [m.getTo(), m.getCc()].join(' '), subject: m.getSubject(), body: body.substring(0, MAX_BODY) });
      });
    });
  }
  var codes = [];
  GmailApp.search('from:' + FWD_SENDER + ' newer_than:30d', 0, 50).forEach(function (t) {
    t.getMessages().forEach(function (m) {
      var subj = String(m.getSubject() || '');
      var body = String(m.getPlainBody() || '');
      var code = (subj.match(/#\s*(\d{6,12})/) || body.match(/(\d{9})/) || [])[1] || '';
      var email = firstEmail(subj, [office, FWD_SENDER]) || firstEmail(body, [office, FWD_SENDER]);
      if (code && email) codes.push({ email: email, code: code, at: m.getDate().toISOString() });
    });
  });
  return { ok: true, office: office, msgs: msgs, codes: codes, needSender: !sender };
}
