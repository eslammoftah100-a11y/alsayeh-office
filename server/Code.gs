/**
 * وسيط مزامنة تطبيق السايح: يُنشر كتطبيق ويب من حساب المكتب (Execute as: me).
 * من النسخة 1.11: يقرأ أيضاً «بريد الضرائب» من جيميل المكتب (قراءة فقط، لا يرسل ولا يحذف ولا يعدّل أي رسالة).
 * كل ورقة في الشيت = مجموعة بيانات: id | updated_at | deleted | data(JSON) | synced_at
 * كل طلب (عدا probe) يتحقق من رقم العضو وبصمة كلمة مروره، ويُقفل الرقم 15 دقيقة بعد 10 محاولات خاطئة.
 * من النسخة 1.19: صلاحيات لكل عضو (نفس جدول lib/data/permissions.dart). الخادم يرفض أي عملية خارج صلاحيات العضو،
 * ولا يرسل الملفات السرية وما يتبعها إلا للمالك ومدير المكتب ومن اختاره المالك أو المدير.
 * من النسخة 1.34: ورقة vault لحسابات منظومات الضرائب (مشفرة على الموبايل قبل الرفع) وسر التشفير في Script Properties.
 */
var SHEET_ID = '1XXwlRVgt5MKKdHu7bDUhliyrUwfPAJLYgzBew9wg7RE';
var FOLDER_ID = '1rEjax-e_1Yo3HI0V5_ZhfQTt7F-FgLQZ';
var COLS = ['members', 'clients', 'files', 'forms', 'returns', 'attachments', 'tasks', 'notices', 'holidays', 'log', 'settings', 'trash', 'contacts', 'collections', 'requests', 'reqTemplates', 'vault', 'taxLinks'];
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
  var a = auth(req);
  // الإعداد الأول (لا أعضاء بعد): أول من يدخل يُنشئ حساب المالك.
  var ctx = makeCtx(a.bootstrap ? { role: 'owner' } : a.member);
  if (action === 'pull') return pull(req, ctx);
  if (action === 'push') return push(req, ctx);
  if (action === 'upload') return upload(req);
  if (action === 'download') return download(req, ctx);
  if (action === 'deleteFile') return deleteFile(req, ctx);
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
  notices: ['deleteAll']
};

function allPerms() {
  var out = [];
  Object.keys(PERM_SECTIONS).forEach(function (s) {
    PERM_SECTIONS[s].forEach(function (a) { out.push(s + '.' + a); });
  });
  return out;
}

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
  }
  else perms = normPerms(m.role === 'manager' ? allPerms() : LEGACY_STAFF);
  return { me: m, id: String(m.id || ''), owner: owner, manager: manager, perms: perms };
}

function can(ctx, key) { return ctx.owner || !!ctx.perms[key]; }
function canAny(ctx, keys) { for (var i = 0; i < keys.length; i++) if (can(ctx, keys[i])) return true; return false; }

function parse(s) { try { return s ? JSON.parse(s) : null; } catch (x) { return null; } }

function formSec(cat) { return cat === 'exam' ? 'exams' : cat === 'decision' ? 'decisions' : cat === 'ruling' ? 'rulings' : 'forms'; }
function formSpecial(cat) { return cat === 'exam' ? 'exams.done' : cat === 'decision' ? 'decisions.suit' : cat === 'ruling' ? 'rulings.appeal' : 'forms.appeal'; }
function fileSec(kind) { return kind === 'legal' ? 'legalFiles' : 'taxFiles'; }

/** الملفات، ومن يرى كل ملف سري. */
function fileIndex() {
  var files = {};
  var v = sheet('files').getDataRange().getValues();
  for (var i = 1; i < v.length; i++) {
    if (Number(v[i][2]) === 1) continue;
    var d = parse(String(v[i][3]));
    if (d) files[String(v[i][0])] = d;
  }
  var taskFile = {};
  var assignees = {}; // ملف ← {عضو: true} (للملفات السرية من قبل 1.19 بلا قائمة)
  var t = sheet('tasks').getDataRange().getValues();
  for (var j = 1; j < t.length; j++) {
    if (Number(t[j][2]) === 1) continue;
    var x = parse(String(t[j][3]));
    if (!x || !x.fileId) continue;
    taskFile[String(t[j][0])] = String(x.fileId);
    (assignees[x.fileId] = assignees[x.fileId] || {})[String(x.assigneeId)] = true;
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
  if (c === 'trash') return d.kind === 'file' && d.data ? String(d.data.id || '') : '';
  return d.fileId ? String(d.fileId) : '';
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

function memberAllowed(ctx, id, isDel, old, nw) {
  if (isDel || !old) return ctx.manager; // إضافة عضو أو حذفه
  var target = old;
  if (target.role === 'owner') return false; // المالك يعدّل نفسه فقط (يمر قبل ذلك)
  var ch = changedKeys(old, nw);
  if (nw && nw.role === 'owner') return false;
  if (id === ctx.id && !ctx.manager) return onlyIn(ch, SELF_MEMBER_KEYS);
  if (id === ctx.id) return ch.indexOf('role') < 0 && ch.indexOf('perms') < 0 && ch.indexOf('active') < 0;
  if (!ctx.manager) return false;
  // مدير المكتب يعدّل الأعضاء، وتعديل مدير آخر للمالك وحده.
  return target.role === 'staff' && (!nw || nw.role !== 'manager');
}

function pull(req, ctx) {
  var since = Number(req.since || 0);
  var recs = [];
  var idx = fileIndex();
  var vz = visibility(ctx, idx);
  var filter = Object.keys(vz.hid).length > 0;
  COLS.forEach(function (c) {
    if (c === 'vault' && !can(ctx, 'vault.view')) return; // 1.34: الحسابات لا تُرسل إلا لمن له الاطلاع
    var v = sheet(c).getDataRange().getValues();
    for (var i = 1; i < v.length; i++) {
      var s = Number(v[i][4]);
      if (s <= since) continue;
      var data = String(v[i][3]);
      if (filter && data) {
        var fid = recFile(c, parse(data), idx);
        if (fid && vz.hid[fid]) continue; // الملف السري وما يتبعه لا يُرسل لمن لا يراه
      }
      recs.push({ c: c, id: String(v[i][0]), u: Number(v[i][1]), d: Number(v[i][2]) === 1, data: data, s: s });
    }
  });
  return { ok: true, recs: recs, hid: Object.keys(vz.hid), vis: vz.vis };
}

function push(req, ctx) {
  var ops = req.ops || [];
  var by = {};
  ops.forEach(function (o) { (by[o.c] = by[o.c] || []).push(o); });
  var applied = 0, skipped = 0;
  var denied = [];
  var stamp = Date.now();
  var idx = ctx.owner ? null : fileIndex();
  var hid = ctx.owner ? {} : visibility(ctx, idx).hid;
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
      // 1.34: الأساسي في «دليل مصلحة الضرائب» يُفحص للمالك أيضاً (لا حذف ولا إخفاء).
      if (!ctx.owner || (c === 'taxLinks' && BUILTIN_TAX_LINKS.indexOf(String(o.id)) >= 0)) {
        var oldData = i === undefined || Number(rows[i][2]) === 1 ? null : parse(String(rows[i][3]));
        if (!allowed(ctx, c, String(o.id), !!o.d, oldData, o.d ? null : parse(data), idx, hid)) {
          denied.push({ c: c, id: String(o.id), exists: !!oldData });
          return;
        }
      }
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
  return { ok: true, applied: applied, skipped: skipped, denied: denied };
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

function upload(req) {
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
  if (!ctx.manager && !canAny(ctx, ['docs.delete', 'poa.delete', 'library.delete', 'library.add', 'trash.empty', 'taxFiles.delete', 'legalFiles.delete', 'clients.delete']))
    throw new Error('forbidden');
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
