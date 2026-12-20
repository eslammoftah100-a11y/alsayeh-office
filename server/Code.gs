/**
 * وسيط مزامنة تطبيق السايح: يُنشر كتطبيق ويب من حساب المكتب (Execute as: me).
 * من النسخة 1.11: يقرأ أيضاً «بريد الضرائب» من جيميل المكتب (قراءة فقط، لا يرسل ولا يحذف ولا يعدّل أي رسالة).
 * كل ورقة في الشيت = مجموعة بيانات: id | updated_at | deleted | data(JSON) | synced_at
 * كل طلب (عدا probe) يتحقق من رقم العضو وبصمة كلمة مروره، ويُقفل الرقم 15 دقيقة بعد 10 محاولات خاطئة.
 */
var SHEET_ID = '1XXwlRVgt5MKKdHu7bDUhliyrUwfPAJLYgzBew9wg7RE';
var FOLDER_ID = '1rEjax-e_1Yo3HI0V5_ZhfQTt7F-FgLQZ';
var COLS = ['members', 'clients', 'files', 'forms', 'returns', 'attachments', 'tasks', 'notices', 'holidays', 'log', 'settings', 'trash'];
var MAX_CELL = 49000;

function doGet() { return out({ ok: true, service: 'alsayeh-sync' }); }

function doPost(e) {
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try {
    var req = JSON.parse(e.postData.contents);
    return out(handle(req));
  } catch (err) {
    return out({ ok: false, error: String(err && err.message ? err.message : err) });
  } finally {
    lock.releaseLock();
  }
}

function out(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }

function ss() { return SpreadsheetApp.openById(SHEET_ID); }
function sheet(c) {
  var sh = ss().getSheetByName(c);
  if (!sh) throw new Error('missing sheet ' + c);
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
  if (membersEmpty()) return { bootstrap: true };
  var phone = normPhone(req.phone);
  var ph = String(req.ph || '');
  var cache = CacheService.getScriptCache();
  var key = 'fail_' + phone;
  var fails = Number(cache.get(key) || 0);
  if (fails >= 10) throw new Error('locked');
  var rows = sheet('members').getDataRange().getValues();
  for (var i = 1; i < rows.length; i++) {
    if (Number(rows[i][2]) === 1) continue;
    var d;
    try { d = JSON.parse(rows[i][3]); } catch (x) { continue; }
    if (d.active === false) continue;
    if (normPhone(d.phone) === phone && String(d.passwordHash) === ph && ph) {
      cache.remove(key);
      return { member: d };
    }
  }
  cache.put(key, String(fails + 1), 900);
  throw new Error('auth');
}

function handle(req) {
  var action = req.action;
  if (action === 'probe') return { ok: true, empty: membersEmpty() };
  auth(req);
  if (action === 'pull') return pull(req);
  if (action === 'push') return push(req);
  if (action === 'upload') return upload(req);
  if (action === 'download') return download(req);
  if (action === 'deleteFile') return deleteFile(req);
  if (action === 'mail') return mail(req);
  throw new Error('unknown action');
}

function pull(req) {
  var since = Number(req.since || 0);
  var recs = [];
  COLS.forEach(function (c) {
    var v = sheet(c).getDataRange().getValues();
    for (var i = 1; i < v.length; i++) {
      var s = Number(v[i][4]);
      if (s > since) recs.push({ c: c, id: String(v[i][0]), u: Number(v[i][1]), d: Number(v[i][2]) === 1, data: String(v[i][3]), s: s });
    }
  });
  return { ok: true, recs: recs };
}

function push(req) {
  var ops = req.ops || [];
  var by = {};
  ops.forEach(function (o) { (by[o.c] = by[o.c] || []).push(o); });
  var applied = 0, skipped = 0;
  var stamp = Date.now();
  Object.keys(by).forEach(function (c) {
    if (COLS.indexOf(c) < 0) throw new Error('bad collection ' + c);
    var sh = sheet(c);
    var last = sh.getLastRow();
    var rows = last > 1 ? sh.getRange(2, 1, last - 1, 5).getValues() : [];
    var index = {};
    rows.forEach(function (r, i) { index[String(r[0])] = i; });
    by[c].forEach(function (o) {
      var data = o.d ? '' : String(o.data || '');
      if (data.length > MAX_CELL) throw new Error('record too large ' + c + '/' + o.id);
      var row = [String(o.id), Number(o.u), o.d ? 1 : 0, data, stamp];
      var i = index[String(o.id)];
      if (i === undefined) {
        index[String(o.id)] = rows.length;
        rows.push(row);
        applied++;
      } else if (Number(rows[i][1]) <= Number(o.u)) {
        rows[i] = row;
        applied++;
      } else {
        skipped++;
      }
    });
    if (rows.length) sh.getRange(2, 1, rows.length, 5).setValues(rows);
  });
  return { ok: true, applied: applied, skipped: skipped };
}

function upload(req) {
  var blob = Utilities.newBlob(Utilities.base64Decode(req.b64), req.mime || 'application/octet-stream', req.name || 'file');
  var f = DriveApp.getFolderById(FOLDER_ID).createFile(blob);
  return { ok: true, id: f.getId() };
}

function download(req) {
  var f = DriveApp.getFileById(String(req.id));
  return { ok: true, b64: Utilities.base64Encode(f.getBlob().getBytes()) };
}

function deleteFile(req) {
  DriveApp.getFileById(String(req.id)).setTrashed(true);
  return { ok: true };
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
