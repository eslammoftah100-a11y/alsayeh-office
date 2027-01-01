// تشغيل: node server/test/v159_test.js server/Code.gs
// اختبارات 1.59 على منطق server/Code.gs بشيت وهمي: استعادة كلمة السر، البريد، الطوارئ، الدمج، قانون 6، الإشعارات، السلة.
const crypto = require('crypto');
const { boot } = require('./mock.js');
let fails = 0; const ok = (c, m) => { if (!c) { fails++; console.log('FAIL', m); } else console.log('ok  ', m); };
const H = (x) => crypto.createHash('sha256').update(x).digest('hex');
const OWNER = '01111058099';
const fresh = () => {
  const S = boot(process.argv[2]);
  const M = {
    owner: { id: 'm1', role: 'owner', name: 'المالك', phone: OWNER, passwordHash: H('o'), email: 'owner@x.com', emailOk: true },
    mgr: { id: 'm2', role: 'manager', name: 'مدير', phone: '01000000002', passwordHash: H('m') },
    a: { id: 's1', role: 'staff', name: 'عضو', phone: '01000000011', passwordHash: H('a'), email: 'a@x.com', emailOk: true, perms: ['taxFiles.view', 'taxFiles.edit', 'clients.view'] },
    b: { id: 's2', role: 'staff', name: 'بلا بريد', phone: '01000000012', passwordHash: H('b'), perms: [] },
    c: { id: 's3', role: 'staff', name: 'غير مؤكد', phone: '01000000013', passwordHash: H('c'), email: 'c@x.com', perms: [] },
    off: { id: 's4', role: 'staff', name: 'موقوف', phone: '01000000014', passwordHash: H('d'), email: 'd@x.com', emailOk: true, active: false },
  };
  Object.values(M).forEach((m) => S.put('members', m));
  S.row = (c, id) => { const r = S.sheets[c].find((x) => x[0] === id); return r && { u: r[1], d: r[2], m: JSON.parse(r[3] || 'null'), s: r[4] }; };
  S.as = (m, body, v) => S.post({ phone: m.phone, ph: m.passwordHash, dev: m.id, v: v === undefined ? 159 : v, ...body });
  S.code = () => S.mails[S.mails.length - 1].body.match(/\d{6}/)[0];
  return { S, M };
};
const codeOf = (S) => S.code();

// ---- استعادة كلمة السر ----
{
  const { S, M } = fresh();
  const known = S.post({ action: 'recoverStart', phone: M.a.phone });
  const others = [M.b.phone, M.c.phone, M.off.phone, '01234567890', ''].map((p) => S.post({ action: 'recoverStart', phone: p }));
  ok(others.every((r) => JSON.stringify(r) === JSON.stringify(known)), 'الرد واحد: مسجل، بلا بريد، غير مؤكد، موقوف، غير موجود، فارغ');
  ok(S.mails.length === 1 && S.mails[0].to === 'a@x.com', 'الكود يصل للبريد المؤكد فقط');
  const code = codeOf(S);
  ok(!JSON.stringify(S.cache).includes(code) && !JSON.stringify(S.props).includes(code), 'الكود لا يُحفظ كما هو');
  ok(S.post({ action: 'recoverStart', phone: M.a.phone }).ok && S.mails.length === 1, 'لا كود ثان قبل دقيقة');
  const bad = code === '000000' ? '111111' : '000000';
  ok(S.post({ action: 'recoverCheck', phone: M.a.phone, code: bad }).error === 'codeWrong', 'كود غلط');
  ok(S.post({ action: 'recoverCheck', phone: M.b.phone, code }).error === 'codeExpired', 'الكود لا يصلح لرقم آخر');
  const t = S.post({ action: 'recoverCheck', phone: M.a.phone, code });
  ok(t.ok && t.token, 'كود صحيح يعطي إذن كلمة سر جديدة');
  ok(S.post({ action: 'recoverCheck', phone: M.a.phone, code }).error === 'codeExpired', 'الكود يُستخدم مرة واحدة');
  ok(S.post({ action: 'recoverSet', phone: M.a.phone, token: 'x', nph: H('n') }).error === 'codeExpired', 'إذن خاطئ مرفوض');
  ok(S.post({ action: 'recoverSet', phone: M.a.phone, token: t.token, nph: 'plain' }).error === 'bad request', 'كلمة السر لا تُقبل إلا بصمة');
  ok(S.post({ action: 'recoverSet', phone: M.a.phone, token: t.token, nph: H('n') }).ok, 'كلمة السر الجديدة حُفظت');
  ok(S.post({ action: 'recoverSet', phone: M.a.phone, token: t.token, nph: H('z') }).error === 'codeExpired', 'الإذن مرة واحدة');
  ok(S.as(M.a, { action: 'pull', since: 0 }).error === 'auth', 'القديمة لا تدخل');
  ok(S.as({ ...M.a, passwordHash: H('n') }, { action: 'pull', since: 0 }).ok, 'الجديدة تدخل');
  ok(S.sheets.log.some((r) => String(r[3]).includes('استعادة كلمة السر بكود البريد')), 'تُسجَّل في سجل النظام');
  // رفع قديم من جهاز لم يعرف كلمة السر الجديدة
  ok(S.row('members', 's1').m.passwordHash === H('n') && S.row('members', 's1').m.email === 'a@x.com', 'باقي بيانات العضو كما هي');
}
{
  const { S, M } = fresh();
  S.post({ action: 'recoverStart', phone: M.a.phone });
  const code = codeOf(S), bad = code === '000000' ? '111111' : '000000';
  const errs = [1, 2, 3, 4, 5].map(() => S.post({ action: 'recoverCheck', phone: M.a.phone, code: bad }).error);
  ok(errs.slice(0, 4).every((e) => e === 'codeWrong') && errs[4] === 'codeLocked', 'يُقفل بعد 5 محاولات');
  ok(S.post({ action: 'recoverCheck', phone: M.a.phone, code }).error === 'codeExpired', 'والصحيح بعدها لا يعمل');
}
{
  const { S, M } = fresh();
  S.clockBack(11 * 60 * 1000);
  S.post({ action: 'recoverStart', phone: M.a.phone });
  const code = codeOf(S);
  S.clockBack(0);
  ok(S.post({ action: 'recoverCheck', phone: M.a.phone, code }).error === 'codeExpired', 'ينتهي بعد 10 دقائق');
  for (let i = 9; i >= 1; i--) { S.clockBack(i * 120000); S.post({ action: 'recoverStart', phone: M.a.phone }); }
  ok(S.mails.length === 5, 'لا أكثر من 5 أكواد للرقم كل 6 ساعات');
  for (let i = 0; i < 80; i++) { S.put('members', { id: 'x' + i, role: 'staff', name: 'x', phone: '0109000' + (1000 + i), passwordHash: H('x'), email: 'x' + i + '@x.com', emailOk: true }); S.post({ action: 'recoverStart', phone: '0109000' + (1000 + i) }); }
  ok(S.mails.length === 60, 'حد يومي لكل رسائل المكتب');
}
{
  const { S, M } = fresh();
  S.mailFail = true;
  ok(S.post({ action: 'recoverStart', phone: M.a.phone }).ok && S.props.MAIL_ERR, 'فشل الإرسال لا يكشف شيئاً ويُحفظ سببه للتشخيص');
}

// ---- البريد ----
{
  const { S, M } = fresh();
  ok(S.as(M.b, { action: 'emailStart', email: 'b@x.com' }).error === 'wrongCurrent', 'إضافة البريد تلزمها كلمة السر الحالية');
  ok(S.as(M.b, { action: 'emailStart', email: 'bad', cur: H('b') }).error === 'badEmail', 'بريد غير صحيح');
  ok(S.as(M.b, { action: 'emailStart', email: 'b@x.com', cur: H('b') }).ok && S.mails[0].to === 'b@x.com', 'كود إلى البريد الجديد');
  ok(!S.row('members', 's2').m.email, 'لا يُسجَّل قبل التأكيد');
  ok(S.as(M.b, { action: 'emailConfirm', code: 'x' }).error === 'codeWrong', 'كود تأكيد غلط');
  ok(S.as(M.b, { action: 'emailConfirm', code: codeOf(S) }).email === 'b@x.com', 'التأكيد');
  ok(S.row('members', 's2').m.emailOk === true, 'البريد مؤكد');
  ok(S.as(M.c, { action: 'emailStart', email: 'c@x.com' }).ok, 'تأكيد المسجل بلا كلمة سر');
  // تغيير المؤكد
  ok(S.as(M.a, { action: 'emailStart', email: 'new@x.com', cur: H('a') }).ok, 'تغيير البريد');
  ok(S.row('members', 's1').m.email === 'a@x.com', 'القديم سارٍ حتى تأكيد الجديد');
  const n = S.mails.length;
  ok(S.as(M.a, { action: 'emailConfirm', code: codeOf(S) }).ok && S.row('members', 's1').m.email === 'new@x.com', 'الجديد بعد الكود');
  ok(S.mails.length === n + 1 && S.mails[n].to === 'a@x.com' && !/\d{6}/.test(S.mails[n].body), 'إشعار للبريد القديم بلا كود');
  for (let i = 0; i < 5; i++) S.as(M.owner, { action: 'emailStart', email: 'z@x.com', cur: H('wrong') });
  ok(S.as(M.owner, { action: 'emailStart', email: 'z@x.com', cur: H('o') }).error === 'tooMany', 'تخمين كلمة السر الحالية محدود');
}
// رفع سجل عضو لا يغيّر البريد المؤكد
{
  const { S, M } = fresh();
  const push = (by, d, x = {}, v) => S.as(by, { action: 'push', ops: [{ c: 'members', id: d.id, u: Date.now() + 1000, d: false, data: JSON.stringify(d), ...x }] }, v);
  let r = push(M.a, { ...M.a, name: 'اسم', email: 'hack@x.com' });
  ok(S.row('members', 's1').m.email === 'a@x.com' && S.row('members', 's1').m.name === 'اسم' && S.row('members', 's1').m.emailOk === true, 'العضو لا يغيّر بريده بالرفع، وباقي تعديله يُحفظ');
  ok(r.denied.length === 1 && r.denied[0].reason === 'stale', 'وجهازه يسحب النسخة الصحيحة بلا رسالة رفض');
  const old = { ...M.a, name: 'قديم' }; delete old.emailOk;
  r = push(M.a, old, {}, 158);
  ok(S.row('members', 's1').m.emailOk === true && S.row('members', 's1').m.name === 'قديم', 'جهاز 1.58 لا يلغي التأكيد');
  push(M.c, { ...M.c, email: 'c2@x.com' }, {}, 158);
  ok(S.row('members', 's3').m.email === 'c2@x.com' && !S.row('members', 's3').m.emailOk, 'وجهاز 1.58 يغيّر غير المؤكد كما كان');
  push(M.c, { ...M.c, email: 'c3@x.com', emailOk: true }, {}, 158);
  ok(!S.row('members', 's3').m.emailOk, 'لا أحد يكتب «مؤكد» من جهازه');
  push(M.owner, { ...M.a, email: 'byowner@x.com' });
  ok(S.row('members', 's1').m.email === 'a@x.com', 'سجل قديم عند المالك لا يرجع البريد');
  push(M.owner, { ...M.a, email: 'byowner@x.com' }, { em: 1 });
  ok(S.row('members', 's1').m.email === 'byowner@x.com' && !S.row('members', 's1').m.emailOk, 'المالك يغيّره بطلب صريح، ويلزم تأكيد العضو');
  push(M.owner, { id: 'nn', role: 'staff', name: 'جديد', phone: '01000000099', passwordHash: H('q'), email: 'q@x.com', emailOk: true });
  ok(S.row('members', 'nn').m.email === 'q@x.com' && !S.row('members', 'nn').m.emailOk, 'عضو جديد بريده غير مؤكد');
}

// ---- كود الطوارئ ----
{
  const { S, M } = fresh();
  const h = H('emg|ABCD');
  ok(S.as(M.owner, { action: 'pull', since: 0 }).emg === false, 'المالك يعرف أنه بلا كود طوارئ');
  ok(S.as(M.mgr, { action: 'pull', since: 0 }).emg === undefined, 'وغيره لا');
  ok(S.as(M.mgr, { action: 'emergencySet', cur: H('m'), h }).error === 'forbidden', 'لغير المالك مرفوض');
  ok(S.as(M.owner, { action: 'emergencySet', cur: H('x'), h }).error === 'wrongCurrent', 'يلزم كلمة السر الحالية');
  ok(S.as(M.owner, { action: 'emergencySet', cur: H('o'), h }).ok, 'كود جديد');
  ok(!JSON.stringify(S.props).includes(h), 'البصمة نفسها لا تُحفظ كما وصلت');
  ok(S.post({ action: 'emergencyUse', phone: M.a.phone, h }).error === 'codeWrong', 'لا يفتح حساب عضو');
  const t = S.post({ action: 'emergencyUse', phone: OWNER, h });
  ok(t.ok, 'يفتح للمالك');
  ok(S.post({ action: 'emergencyUse', phone: OWNER, h }).ok, 'يبقى صالحاً حتى تُحفظ كلمة السر الجديدة');
  const t2 = S.post({ action: 'emergencyUse', phone: OWNER, h });
  ok(S.post({ action: 'recoverSet', phone: OWNER, token: t2.token, nph: H('new') }).ok, 'كلمة سر جديدة');
  const m = S.row('members', 'm1').m;
  ok(m.passwordHash === H('new') && m.email === '' && !m.emailOk, 'والبريد القديم أُلغي');
  ok(S.post({ action: 'emergencyUse', phone: OWNER, h }).error === 'codeWrong', 'والكود المستخدم أُلغي');
  ok(S.as({ ...M.owner, passwordHash: H('new') }, { action: 'pull', since: 0 }).emg === false, 'ويظهر أنه بلا كود');
  for (let i = 0; i < 5; i++) S.post({ action: 'emergencyUse', phone: OWNER, h: H('guess' + i) });
  ok(S.post({ action: 'emergencyUse', phone: OWNER, h: H('guess') }).error === 'codeLocked', 'محاولات محدودة');
  S.fn('resetOwnerPassword')();
  const tmp = S.logged.split(': ')[1];
  ok(S.row('members', 'm1').m.passwordHash === H('alsayeh-office:' + tmp) && S.row('members', 'm1').m.mustChangePassword, 'آخر حل من حساب المكتب: كلمة مؤقتة يلزم تغييرها');
}

// ---- دمج تعديلين ----
{
  const { S, M } = fresh();
  const f = { id: 'f1', kind: 'tax', title: 'شركة', address: 'أ', activity: 'ن' };
  const push = (by, d, x = {}, v) => S.as(by, { action: 'push', ops: [{ c: 'files', id: d.id, u: Date.now(), d: false, data: JSON.stringify(d), ...x }] }, v);
  push(M.owner, f, { u: 100 });
  let r = push(M.a, { ...f, address: 'ب' }, { u: 200, b: 100 });
  ok(r.applied === 1 && r.conflicts.length === 0, 'تعديل على آخر نسخة يُحفظ');
  r = push(M.owner, { ...f, activity: 'ج' }, { u: 300, b: 100 });
  ok(r.applied === 0 && r.conflicts.length === 1 && JSON.parse(r.conflicts[0].data).address === 'ب' && r.conflicts[0].u === 200, 'تعديل على نسخة قديمة يُعاد بالنسخة الحالية ولا يمحوها');
  ok(push(M.owner, { ...f, activity: 'ج' }, { u: 300 }).applied === 1, 'جهاز 1.58 (بلا أساس) يعمل كما كان');
  r = push(M.b, { ...f, title: 'x' }, { u: 400, b: 1 });
  ok(r.conflicts.length === 0 && r.denied.length === 1, 'من لا يملك التعديل لا يصله السجل');
}
// ---- قانون 6 ----
{
  const { S, M } = fresh();
  const f = { id: 'f1', kind: 'tax', title: 'ش', law6: true, law6Status: 'accepted', law6Checks: ['1'] };
  S.put('files', f);
  const bare = { id: 'f1', kind: 'tax', title: 'اسم جديد' };
  const push = (v) => S.as(M.owner, { action: 'push', ops: [{ c: 'files', id: 'f1', u: Date.now() + 5000, d: false, data: JSON.stringify(bare) }] }, v);
  const body = { phone: OWNER, ph: M.owner.passwordHash, dev: 'x', action: 'push', ops: [{ c: 'files', id: 'f1', u: Date.now(), d: false, data: JSON.stringify(bare) }] };
  const r = S.post(body);
  const x = S.row('files', 'f1').m;
  ok(x.title === 'اسم جديد' && x.law6 && x.law6Status === 'accepted' && x.law6Checks.length === 1, 'جهاز 1.45 يعدّل الملف وتبقى خانات قانون 6');
  ok(r.denied[0].reason === 'stale', 'ويسحب النسخة الكاملة');
  push(159);
  ok(S.row('files', 'f1').m.law6 === undefined, 'وإلغاؤه من نسخة حديثة يُحفظ');
}
// ---- الإشعارات ----
{
  const { S, M } = fresh();
  const at = (d) => new Date(Date.now() - d * 86400000).toISOString();
  S.put('notices', { id: 'n1', userId: 'm1', at: at(61), read: true });
  S.put('notices', { id: 'n2', userId: 'm1', at: at(61), read: false });
  S.put('notices', { id: 'n3', userId: 'm1', at: at(121), read: false });
  S.put('notices', { id: 'n4', userId: 'm1', at: at(3), read: true });
  S.as(M.owner, { action: 'pull', since: 0 });
  ok(S.sheets.notices.slice(1).map((r) => r[0]).join() === 'n2,n4', 'المقروء بعد 60 يوماً وغيره بعد 120 يُنظَّف');
  S.as(M.owner, { action: 'push', ops: [{ c: 'notices', id: 'n4', u: Date.now(), d: false, data: JSON.stringify({ id: 'n4', userId: 'm1', at: at(3), read: false }) }] });
  ok(S.row('notices', 'n4').m.read === true, 'إشعار قُرئ على جهاز لا يرجع غير مقروء من آخر');
}
// ---- ملف كبير سري في السلة ----
{
  const { S, M } = fresh();
  S.put('trash', { id: 't1', kind: 'filez', data: { file: { id: 'fz', kind: 'tax', confidential: true, viewers: [] }, z: 'AA' } });
  S.put('trash', { id: 't1~1', kind: 'filez-part', data: { id: 'fz', z: 'BB' } });
  const staff = { id: 's9', role: 'staff', name: 'ع', phone: '01000000019', passwordHash: H('k'), perms: ['taxFiles.view', 'trash.view'] };
  S.put('members', staff);
  const seen = S.as(staff, { action: 'pull', since: 0 }).recs.filter((r) => r.c === 'trash');
  ok(seen.length === 0, 'الملف السري الكبير وأجزاؤه لا تصل لمن لا يراه');
  ok(S.as(M.owner, { action: 'pull', since: 0 }).recs.filter((r) => r.c === 'trash').length === 2, 'وتصل للمالك');
}
console.log(fails ? fails + ' FAILED' : 'ALL OK'); process.exit(fails ? 1 : 0);
