// بيئة Apps Script وهمية كاملة حول doPost: شيت وقفل وذاكرة مؤقتة وخصائص وDrive، بعدّاد وزمن اختياري.
const fs = require('fs'), vm = require('vm'), crypto = require('crypto');
exports.boot = (file, sleep) => {
  const wait = sleep || (() => {});
  const sheets = {}, props = {}, cache = {}; let uuid = 0, back = 0, unflushed = false, failOn = null, held = false;
  const S = { sheets, props, cache, busy: false, flushedBeforeStamp: true, driveUnlocked: false, n: {}, mails: [], mailFail: false };
  S.reset = () => { S.n = { reads: 0, writes: 0, locks: 0, props: 0 }; }; S.reset();
  const sh = (n) => (sheets[n] = sheets[n] || [['id', 'updated_at', 'deleted', 'data', 'synced_at']]);
  class D extends Date { constructor(...a) { a.length ? super(...a) : super(Date.now() - back); } static now() { return Date.now() - back; } }
  const range = (n, r, c, nr, nc) => ({
    getValues: () => { S.n.reads++; wait('read'); return sh(n).slice(r - 1, r - 1 + nr).map((x) => x.slice(0, nc)); },
    setValues: (v) => { S.n.writes++; wait('write'); if (failOn === n) { failOn = null; throw new Error('Service Spreadsheets failed'); } unflushed = true; v.forEach((x, i) => { sh(n)[r - 1 + i] = x; }); },
    clearContent: () => { unflushed = true; sh(n).splice(r - 1, nr); }, setNumberFormat: () => {},
  });
  const api = (n) => ({
    getDataRange: () => range(n, 1, 1, sh(n).length, 5), getLastRow: () => sh(n).length,
    getRange: (r, c, nr, nc) => range(n, r, c, nr, nc), appendRow: (r) => { unflushed = true; sh(n).push(r); },
  });
  const G = {
    SpreadsheetApp: { flush: () => { wait('flush'); unflushed = false; }, openById: () => { wait('open'); return { getSheetByName: api, insertSheet: api }; } },
    CacheService: { getScriptCache: () => ({
      get: (k) => { wait('cache'); return cache[k] || null; }, put: (k, v) => { wait('cache'); cache[k] = v; }, remove: (k) => { delete cache[k]; },
      getAll: (ks) => { wait('cache'); const o = {}; ks.forEach((k) => { if (cache[k] !== undefined) o[k] = cache[k]; }); return o; } }) },
    LockService: { getScriptLock: () => ({
      tryLock: () => { S.n.locks++; if (S.busy) return false; held = true; return true; },
      waitLock: () => { S.n.locks++; held = true; }, releaseLock: () => { held = false; } }) },
    ContentService: { MimeType: {}, createTextOutput: (t) => ({ t, setMimeType() { return this; } }) },
    DriveApp: { getFolderById: () => ({ createFile: () => { wait('drive'); S.driveUnlocked = !held; return { getId: () => 'd' + (++uuid) }; } }), getFileById: () => ({ getBlob: () => ({ getBytes: () => [] }), setTrashed: () => {} }) },
    Utilities: { sleep: () => {}, Charset: { UTF_8: 1 }, base64Encode: () => '', base64EncodeWebSafe: (b) => Buffer.from(b).toString('base64url'), computeDigest: (a, t) => crypto.createHash('sha256').update(t).digest(), DigestAlgorithm: { SHA_256: 1 }, getUuid: () => 'uuid' + (++uuid), base64Decode: () => [], newBlob: () => ({}) },
    PropertiesService: { getScriptProperties: () => ({
      getProperty: (k) => { S.n.props++; wait('prop'); return props[k] || null; },
      setProperty: (k, v) => { S.n.props++; wait('prop'); if (k === 'CHG14' && unflushed) S.flushedBeforeStamp = false; props[k] = v; }, deleteProperty: (k) => { delete props[k]; } }) },
    Session: {}, GmailApp: { sendEmail: (to, subject, body, o) => { if (S.mailFail) throw new Error('Gmail failed'); S.mails.push({ to, subject, body, html: o && o.htmlBody }); } }, Logger: { log: (t) => { S.logged = t; } }, console, Date: D, JSON, Object, Array, String, Number, Math,
  };
  vm.createContext(G); vm.runInContext(fs.readFileSync(file, 'utf8'), G);
  S.fn = (name) => G[name];
  S.put = (c, d) => sh(c).push([d.id, 1, 0, JSON.stringify(d), 100]);
  S.raw = (text) => G.doPost({ postData: { contents: text } }).t;
  S.post = (b) => JSON.parse(S.raw(JSON.stringify(b)));
  S.clockBack = (ms) => { back = ms; };
  S.failNextWriteAfter = (n) => { failOn = n; };
  return S;
};
