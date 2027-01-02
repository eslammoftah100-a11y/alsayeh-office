// تشغيل: node server/test/v164_test.js server/Code.gs
// 1.64: تغيير كلمة المرور بلا توقف للمزامنة، والخروج من الأجهزة، وقوائمها وصلاحياتها، على منطق server/Code.gs بشيت وهمي.
const crypto = require('crypto');
const { boot } = require('./mock.js');
let fails = 0; const ok = (c, m) => { if (!c) { fails++; console.log('FAIL', m); } else console.log('ok  ', m); };
const H = (x) => crypto.createHash('sha256').update(x).digest('hex');
const OWNER = '01111058099', X = '01000000011';
const fresh = () => {
  const S = boot(process.argv[2]);
  S.put('members', { id: 'm1', role: 'owner', name: 'المالك', phone: OWNER, passwordHash: H('o'), email: 'owner@x.com', emailOk: true });
  S.put('members', { id: 'm2', role: 'manager', name: 'مدير', phone: '01000000002', passwordHash: H('m') });
  S.put('members', { id: 's1', role: 'staff', name: 'عضو', phone: X, passwordHash: H('a'), email: 'a@x.com', emailOk: true, perms: ['clients.view', 'clients.edit'] });
  S.put('members', { id: 's2', role: 'staff', name: 'آخر', phone: '01000000012', passwordHash: H('b'), perms: [] });
  S.mem = (id) => JSON.parse(S.sheets.members.find((r) => r[0] === id)[3]);
  S.q = (phone, pw, dev, body, v = 164) => S.post({ phone, ph: H(pw), dev, v, ...(v >= 164 ? { dn: 'جهاز ' + dev, dt: 'p' } : {}), ...body });
  S.pull = (phone, pw, dev, v) => S.q(phone, pw, dev, { action: 'pull', since: 0 }, v);
  S.login = (phone, pw, dev, v = 164) => S.q(phone, pw, dev, { action: 'push', ops: [], ...(v >= 164 ? { login: 1 } : {}) }, v);
  let u = Date.now();
  S.setPw = (phone, pw, dev, id, next, v = 164, extra = {}) => S.q(phone, pw, dev, { action: 'push', ops: [{ c: 'members', id, u: ++u, d: false, data: JSON.stringify({ ...S.mem(id), passwordHash: H(next), ...extra }), ...(v >= 164 ? { pw: 1 } : {}) }] }, v);
  S.edit = (phone, pw, dev, n, v) => S.q(phone, pw, dev, { action: 'push', ops: [{ c: 'clients', id: 'c' + n, u: ++u, d: false, data: JSON.stringify({ id: 'c' + n, name: n }) }] }, v);
  S.names = (phone, pw, dev, id) => { const r = S.q(phone, pw, dev, { action: 'devices' }); return ((r.devices || {})[id] || []).map((d) => d.n); };
  [1, 2, 3].forEach((n) => S.put('clients', { id: 'c' + n, name: 'عميل' }));
  return S;
};

// ---- «لا»: الأجهزة تكمل وحدها بالجديدة ----
for (const v of [164, 159]) {
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(X, 'a', 'B', v);
  const since = Date.now() + 1000;
  ok(S.setPw(X, 'a', 'A', 's1', 'a2').ok && S.mem('s1').passwordHash === H('a2'), v + ': تغيّرت الكلمة');
  ok(S.edit(X, 'a', 'B', 1, v).applied === 1, v + ': جهاز مفتوح بالقديمة يرفع شغله بلا توقف');
  const r = S.q(X, 'a', 'B', { action: 'pull', since }, v);
  ok(r.ok && r.recs.some((x) => x.id === 's1' && JSON.parse(x.data).passwordHash === H('a2')), v + ': وتصله الجديدة ولو سبق له سحب السجل');
  ok(S.login(X, 'a', 'B', v).error === 'auth', v + ': القديمة في شاشة الدخول مرفوضة على الجهاز نفسه');
  ok(S.pull(X, 'a', 'C', v).error === 'auth' && S.login(X, 'a', 'C', v).error === 'auth', v + ': القديمة من جهاز آخر مرفوضة');
  ok(S.pull(X, 'a2', 'B', v).ok && S.pull(X, 'a', 'B', v).error === 'auth', v + ': بعد استلام الجديدة لا تعمل القديمة منه');
}
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(X, 'a', 'B');
  S.setPw(X, 'a', 'A', 's1', 'a2'); S.pull(X, 'a2', 'A'); S.setPw(X, 'a2', 'A', 's1', 'a3');
  ok(S.pull(X, 'a', 'B').ok, 'جهاز غاب عن تغييرين متتاليين يكمل بآخر كلمة عنده');
  ok(S.pull(X, 'a2', 'B').error === 'auth', 'كلمة لم يعمل بها هذا الجهاز لا تُقبل منه');
  const stale = S.q(X, 'a', 'B', { action: 'push', ops: [{ c: 'members', id: 's1', u: Date.now() + 9000, d: false, data: JSON.stringify({ ...S.mem('s1'), name: 'اسم جديد', passwordHash: H('a') }) }] });
  ok(stale.ok && S.mem('s1').name === 'اسم جديد' && S.mem('s1').passwordHash === H('a3'), 'تعديل الاسم من جهاز متأخر لا يعيد الكلمة القديمة');
  const old = S.q(X, 'a', 'B', { action: 'push', ops: [{ c: 'members', id: 's1', u: Date.now() + 19000, d: false, data: JSON.stringify({ ...S.mem('s1'), passwordHash: H('a') }) }] }, 159);
  ok(old.ok && S.mem('s1').passwordHash === H('a3'), 'ولا من نسخة أقدم');
}
// ---- جهاز عرفه الخادم القديم ولم يتصل بعد النشر ----
{
  const S = fresh();
  S.props['devs_' + X] = 'OLD1,OLD2';
  S.setPw(X, 'a', 'A', 's1', 'a2');
  ok(S.pull(X, 'a', 'OLD1', 159).ok, 'جهاز معروف قبل التحديث يكمل بعد التغيير');
  S.q(X, 'a2', 'A', { action: 'deviceOut', id: 's1', all: 1 });
  ok(S.pull(X, 'a', 'OLD2').error === 'out', 'ويخرج مع «نعم»');
}
// ---- «نعم» ----
{
  const S = fresh();
  ['A', 'B', 'C'].forEach((d) => S.pull(X, 'a', d));
  S.pull(X, 'a', 'D', 159);
  S.setPw(X, 'a', 'A', 's1', 'a2'); S.pull(X, 'a2', 'A');
  const chg = S.q(X, 'a2', 'A', { action: 'ping' }).chg;
  const r = S.q(X, 'a2', 'A', { action: 'deviceOut', id: 's1', all: 1 });
  ok(r.ok && r.devices.s1.length === 1 && r.devices.s1[0].me === true, '«نعم»: يبقى هذا الجهاز وحده في القائمة فوراً');
  ok(S.q(X, 'a', 'B', { action: 'ping' }).chg > chg, 'الأجهزة تعرف في أول سؤال');
  ok(S.pull(X, 'a', 'B').error === 'out' && S.edit(X, 'a', 'B', 2).error === 'out', 'الجهاز الآخر يخرج');
  ok(S.pull(X, 'a', 'D', 159).error === 'auth', 'النسخة الأقدم تقف مزامنتها');
  for (let i = 0; i < 40; i++) S.pull(X, 'a', 'B');
  ok(S.login(X, 'a', 'B').error === 'out', 'القديمة لا تفتحه، والمحاولات التلقائية لا تقفل الحساب');
  ok(S.login(X, 'a2', 'B').ok && S.edit(X, 'a2', 'B', 2).applied === 1, 'الجديدة تفتحه ويرفع ما كان ينتظر');
  ok(S.login(X, 'a2', 'D', 159).ok && S.pull(X, 'a2', 'D', 159).ok, 'والنسخة الأقدم تعود بالجديدة');
  ok(S.pull(X, 'a2', 'A').ok, 'الجهاز الذي غيّر لا يخرج');
}
// ---- خروج من جهاز واحد بلا تغيير كلمة ----
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(X, 'a', 'B'); S.pull(X, 'a', 'D', 159);
  let l = S.q(X, 'a', 'A', { action: 'devices' }).devices;
  ok(Object.keys(l).join() === 's1' && l.s1.length === 3, 'العضو يرى أجهزته وحده');
  ok(!JSON.stringify(l).includes('"d"') && !JSON.stringify(S.props.DEV_s1).includes(H('a')) && !/"(A|B|D)"/.test(S.props.DEV_s1), 'لا معرّف جهاز ولا بصمة في القائمة أو الخادم');
  const b = l.s1.find((d) => d.n === 'جهاز B');
  ok(b.t === 'p' && b.at > 0 && !b.me, 'الاسم والنوع وآخر اتصال');
  l = S.q(X, 'a', 'A', { action: 'deviceOut', id: 's1', k: b.k }).devices.s1;
  ok(l.length === 2 && !l.some((d) => d.k === b.k), 'يختفي فوراً');
  ok(S.pull(X, 'a', 'B').error === 'out', 'ولا يفتح بالكلمة المحفوظة عليه ولو لم تتغير');
  ok(S.login(X, 'a', 'B').ok && S.pull(X, 'a', 'B').ok, 'وكتابة الكلمة تفتحه');
  ok(S.sheets.log.some((r) => String(r[3]).includes('تسجيل الخروج من جهاز «جهاز B»')), 'في سجل النظام');
  const d = S.q(X, 'a', 'A', { action: 'devices' }).devices.s1.find((x) => !x.n);
  S.q(X, 'a', 'A', { action: 'deviceOut', id: 's1', k: d.k });
  const line = (at) => S.q(X, 'a', 'D', { action: 'push', ops: [{ c: 'log', id: 'l' + at, u: at, d: false, data: JSON.stringify({ id: 'l' + at, userId: 's1', action: 'تسجيل دخول' }) }] }, 159);
  ok(line(Date.now() - 60000).error === 'auth' && line(Date.now() + 1000).ok, 'نسخة أقدم أُخرجت تعود بدخول جديد بعد الإخراج فقط');
}
// ---- خرج بنفسه ثم البصمة ----
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(X, 'a', 'B');
  S.q(X, 'a', 'B', { action: 'deviceBye', bg: 1 });
  ok(S.names(X, 'a', 'A', 's1').join() === 'جهاز A', 'من خرج بنفسه يختفي');
  ok(S.edit(X, 'a', 'B', 3).applied === 1, 'تجهيز'); S.q(X, 'a', 'B', { action: 'deviceBye', bg: 1 });
  S.q(X, 'a', 'B', { action: 'push', bg: 1, ops: [{ c: 'clients', id: 'c9', u: 5, d: false, data: '{"id":"c9"}' }] });
  ok(S.names(X, 'a', 'A', 's1').join() === 'جهاز A', 'رفع ما كان ينتظر بعد الخروج لا يعيده للقائمة');
  S.setPw(X, 'a', 'A', 's1', 'a2');
  ok(S.login(X, 'a', 'B').error === 'auth' && S.pull(X, 'a', 'B').ok, 'بعد «لا»: البصمة تفتحه، والقديمة المكتوبة لا');
  S.q(X, 'a', 'B', { action: 'deviceBye', bg: 1 }); S.q(X, 'a2', 'A', { action: 'deviceOut', id: 's1', all: 1 });
  ok(S.pull(X, 'a', 'B').error === 'out', 'بعد «نعم»: يطلب الجديدة ولو كان خارجاً');
}
// ---- المالك أو المدير غيّرها، والإيقاف، والحذف ----
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(OWNER, 'o', 'O');
  S.setPw(OWNER, 'o', 'O', 's1', 'tmp', 164, { mustChangePassword: true });
  ok(S.pull(X, 'a', 'A').error === 'out' && S.login(X, 'tmp', 'A').ok, 'كلمة وضعها المالك: الجهاز يطلب الجديدة');
  S.setPw('01000000002', 'm', 'M', 's1', 'tmp2', 159);
  ok(S.pull(X, 'tmp', 'A').error === 'out', 'وكذلك المدير من نسخة أقدم');
  S.login(X, 'tmp2', 'A');
  const save = (x) => S.q(OWNER, 'o', 'O', { action: 'push', ops: [{ c: 'members', id: 's1', u: Date.now() + 5000, d: false, data: JSON.stringify({ ...S.mem('s1'), passwordHash: '', ...x }) }] });
  save({ name: 'عضو' });
  ok(S.pull(X, 'tmp2', 'A').ok, 'تعديل آخر من المالك لا يُخرج أحداً');
  save({ active: false });
  ok(S.pull(X, 'tmp2', 'A').error === 'stopped' && S.pull(X, 'tmp2', 'A', 159).error === 'auth' && S.login(X, 'tmp2', 'A').error === 'stopped', 'الموقوف يخرج');
  ok(S.pull(X, 'bad', 'A').error === 'auth', 'ولا يُكشف إيقافه لمن لا يعرف الكلمة');
  save({ active: true });
  ok(S.pull(X, 'tmp2', 'A').error === 'out' && S.login(X, 'tmp2', 'A').ok, 'وبعد تفعيله يدخل بكلمة مروره');
  save({ deleted: true });
  ok(S.pull(X, 'tmp2', 'A').error === 'gone' && !S.props.DEV_s1, 'والمحذوف كما كان، وتُمسح أجهزته');
}
// ---- صلاحية «أجهزة الأعضاء» بطلبات مباشرة ----
{
  const S = fresh(), M = '01000000002';
  S.pull(X, 'a', 'A'); S.pull(OWNER, 'o', 'O'); S.pull(M, 'm', 'M'); S.pull('01000000012', 'b', 'B');
  const all = S.q(OWNER, 'o', 'O', { action: 'devices' }).devices;
  ok(Object.keys(all).sort().join() === 'm1,m2,s1,s2', 'المالك يرى أجهزة الكل');
  ok(Object.keys(S.q(M, 'm', 'M', { action: 'devices' }).devices).join() === 'm2', 'المدير افتراضياً يرى أجهزته وحده');
  const out = (p, pw, d, id, x) => S.q(p, pw, d, { action: 'deviceOut', id, ...x });
  ok(out(M, 'm', 'M', 's1', { all: 1 }).error === 'forbidden', 'ولا يُخرج غيره');
  ok(out('01000000012', 'b', 'B', 's1', { k: all.s1[0].k }).error === 'forbidden' && out('01000000012', 'b', 'B', 'm1', { all: 1 }).error === 'forbidden', 'عضو بلا صلاحية يُرفض من الخادم');
  const grant = (p, pw, d, id, perms) => S.q(p, pw, d, { action: 'push', ops: [{ c: 'members', id, u: Date.now() + 5000, d: false, data: JSON.stringify({ ...S.mem(id), passwordHash: '', perms }) }] });
  ok(grant(M, 'm', 'M', 'm2', ['devices.view', 'devices.out']).denied.length === 1, 'المدير لا يمنحها لنفسه');
  grant(OWNER, 'o', 'O', 'm2', ['devices.view']);
  ok(Object.keys(S.q(M, 'm', 'M', { action: 'devices' }).devices).sort().join() === 'm2,s1,s2', '«عرض»: يرى الكل عدا المالك');
  ok(out(M, 'm', 'M', 's1', { all: 1 }).error === 'forbidden', '«عرض» وحدها لا تُخرج');
  grant(OWNER, 'o', 'O', 'm2', ['devices.out']);
  ok(out(M, 'm', 'M', 'm1', { all: 1 }).error === 'forbidden' && out(M, 'm', 'M', 'm1', { k: all.m1[0].k }).error === 'forbidden' && S.pull(OWNER, 'o', 'O').ok, 'أجهزة المالك لا تُمس');
  ok(out(M, 'm', 'M', 's1', { k: all.s1[0].k }).ok && S.pull(X, 'a', 'A').error === 'out', '«خروج من جهاز» يعمل');
  grant(OWNER, 'o', 'O', 's2', ['devices.view', 'devices.out']);
  ok(Object.keys(S.q('01000000012', 'b', 'B', { action: 'devices' }).devices).join() === 's2', 'لا تكون لعضو غير مدير ولو حُفظت له');
  ok(out(M, 'm', 'M', 's1', {}).error === 'forbidden' && out(M, 'm', 'M', 'zz', { all: 1 }).error === 'forbidden', 'طلب ناقص أو عضو غير موجود');
}
// ---- الاستعادة بالكود ----
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.pull(X, 'a', 'B');
  S.post({ action: 'recoverStart', phone: X });
  const code = S.mails[0].body.match(/\d{6}/)[0];
  const t = S.post({ action: 'recoverCheck', phone: X, code }).token;
  ok(S.post({ action: 'recoverSet', phone: X, token: t, nph: H('r'), dev: 'A', v: 164 }).ok, 'كلمة جديدة بالكود');
  ok(S.login(X, 'r', 'A').ok && S.pull(X, 'a', 'B').ok, 'الجهاز الآخر يكمل حتى يُجاب السؤال');
  S.q(X, 'r', 'A', { action: 'deviceOut', id: 's1', all: 1 });
  ok(S.pull(X, 'a', 'B').error === 'out', '«نعم» بعد الاستعادة');
  S.pull(OWNER, 'o', 'O'); S.fn('resetOwnerPassword')();
  ok(S.pull(OWNER, 'o', 'O').error === 'out', 'كلمة مؤقتة من حساب المكتب تُخرج أجهزة المالك');
}
// ---- القفل والحجم ----
{
  const S = fresh();
  S.pull(X, 'a', 'A'); S.setPw(X, 'a', 'A', 's1', 'a2');
  let e; for (let i = 0; i < 31; i++) e = S.pull(X, 'a', 'guess' + i).error;
  ok(e === 'locked', 'تخمين معرّف جهاز بالكلمة القديمة يُقفل بعد 30');
  const T = fresh();
  for (let i = 0; i < 90; i++) { T.q(X, 'a', 'dev' + i, { action: 'pull', since: 0, dn: 'اسم جهاز طويل جداً جداً جداً جداً جداً جداً ' + i }); if (i % 3 === 0) T.q(X, 'a', 'dev' + i, { action: 'deviceBye', bg: 1 }); if (i === 60) T.q(X, 'a', 'dev60', { action: 'deviceOut', id: 's1', all: 1 }); }
  ok(Buffer.byteLength(T.props.DEV_s1) < 9000, 'سجل الأجهزة داخل حد جوجل للخاصية (' + Buffer.byteLength(T.props.DEV_s1) + ')');
  ok(T.q(X, 'a', 'z', { action: 'pull', since: 0, dn: 'a\u202eb\nc' }).ok && T.q(X, 'a', 'y', { action: 'devices' }).devices.s1.some((d) => d.n === 'a b c'), 'اسم الجهاز يُنظَّف');
}
console.log(fails ? fails + ' FAILED' : 'ALL OK');
process.exit(fails ? 1 : 0);
