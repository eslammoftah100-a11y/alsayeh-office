// تشغيل: node server/test/v158_delete_test.js server/Code.gs
// اختبارات 1.58 (حذف عضو نهائياً) على منطق server/Code.gs بشيت وهمي.
const { boot } = require('./mock.js');
const S = boot(process.argv[2]);
let fails = 0; const ok = (c, m) => { if (!c) { fails++; console.log('FAIL', m); } else console.log('ok  ', m); };
const M = {
  owner: { id: 'm1', role: 'owner', name: 'المالك', phone: '01111058099', passwordHash: 'H1' },
  mgr: { id: 'm2', role: 'manager', name: 'مدير', phone: '01000000002', passwordHash: 'H2' }, // بلا صلاحيات محفوظة
  mgrSaved: { id: 'm5', role: 'manager', name: 'مدير محفوظ', phone: '01000000005', passwordHash: 'H5', perms: ['clients.view', 'vault.off'] },
  mgrDel: { id: 'm6', role: 'manager', name: 'مدير ممنوح', phone: '01000000006', passwordHash: 'H6', perms: ['clients.view', 'team.delete', 'team.off'] },
  a: { id: 's1', role: 'staff', job: 'محاسب', name: 'عضو أول', phone: '01000000011', passwordHash: 'P1', email: 'x@y.z', photoRemoteId: 'D1', perms: ['clients.view', 'team.delete'] },
  b: { id: 's2', role: 'staff', job: 'محامٍ', name: 'عضو ثان', phone: '01000000012', passwordHash: 'P2', perms: ['clients.view'] },
};
Object.values(M).forEach((m) => S.put('members', m));
S.put('tasks', { id: 't1', title: 'مهمة', assigneeId: 's1', status: 'newTask' });
S.put('contacts', { id: 'k1', memberId: 's1', note: 'اتصال' });
const C = (m, dev) => ({ phone: m.phone, ph: m.passwordHash, dev: dev || m.id, v: 158 });
const row = (id) => { const r = S.sheets.members.find((x) => x[0] === id); return r && { u: r[1], d: r[2], m: JSON.parse(r[3] || 'null') }; };
let t = Date.now();
const push = (by, d, o = {}) => S.post({ ...C(by), action: 'push', ops: [{ c: 'members', id: d.id, u: o.u || ++t, d: !!o.del, data: o.del ? '' : JSON.stringify(d) }] });
const gone = (m) => ({ id: m.id, name: m.name, phone: '', passwordHash: '', role: 'staff', job: '', photoPath: null, photoRemoteId: '', email: '', active: false, mustChangePassword: false, perms: [], deleted: true });
const denied = (r) => r.ok && r.denied.length === 1 && r.applied === 0;

ok(denied(push(M.mgr, gone(M.a))), 'مدير بلا الصلاحية (افتراضي) يرفضه الخادم');
ok(denied(push(M.mgrSaved, gone(M.a))), 'مدير بصلاحيات محفوظة قبل 1.58 يرفضه الخادم');
ok(denied(push(M.mgr, M.a, { del: true })), 'مدير له «الإيقاف» لا يمحو سجل عضو');
ok(denied(push(M.owner, M.a, { del: true })), 'ولا المالك يمحو السجل نفسه، حتى لا يضيع الاسم');
ok(denied(push(M.b, gone(M.a))), 'عضو عادي لا يحذف عضواً');
ok(denied(push(M.a, gone(M.b))), 'عضو حُفظت له الصلاحية خطأً لا يحذف');
ok(denied(push(M.mgrDel, gone(M.mgr))), 'المدير الممنوح لا يحذف مديراً');
ok(denied(push(M.mgrDel, gone(M.owner))), 'ولا المالك');
ok(denied(push(M.mgrDel, gone(M.mgrDel))), 'ولا نفسه');
ok(denied(push(M.owner, gone(M.owner))), 'المالك لا يحذف نفسه');
ok(denied(push(M.owner, gone({ id: 'zz', name: 'غير موجود' }))), 'لا يُضاف عضو محذوف من الأصل');
ok(denied(push(M.mgr, { ...M.b, perms: ['clients.view', 'team.delete'] })), 'المدير لا يمنح الصلاحية لغيره');
ok(denied(push(M.mgr, { ...M.mgr, perms: ['team.delete'] })), 'ولا لنفسه');
ok(row('s1').m.passwordHash === 'P1' && row('s1').m.active !== false, 'كل ما رُفض لم يغيّر شيئاً');

// مدير ممنوح يحذف عضواً، ومعه محاولة تغيير الاسم وإبقاء الدور
S.post({ ...C(M.a), action: 'pull', since: 0 });
ok(S.props['devs_' + M.a.phone] === 's1', 'جهاز العضو معروف قبل الحذف');
let r = push(M.mgrDel, { ...gone(M.a), name: 'اسم آخر', role: 'manager', active: true, phone: '01999999999' });
const g = row('s1');
ok(r.denied.length === 0 && r.applied === 1, 'المدير الممنوح يحذف عضواً');
ok(g.d === 0 && g.m.deleted && g.m.active === false && g.m.name === 'عضو أول' && g.m.role === 'staff', 'يبقى الاسم كما كان وحساب مقفول، مهما أرسل الجهاز');
ok(!g.m.phone && !g.m.passwordHash && !g.m.email && !g.m.photoRemoteId && !JSON.stringify(g.m).includes('01000000011'), 'الرقم وكلمة المرور والبريد والصورة مُسحت');
ok(S.props['devs_' + M.a.phone] === undefined, 'أجهزته المعروفة مُسحت');
ok(JSON.parse(S.sheets.tasks[1][3]).assigneeId === 's1' && JSON.parse(S.sheets.contacts[1][3]).memberId === 's1', 'مهامه وما قام به كما هي');
const seen = S.post({ ...C(M.b), action: 'pull', since: 0 }).recs.find((x) => x.c === 'members' && x.id === 's1');
ok(JSON.parse(seen.data).name === 'عضو أول' && JSON.parse(seen.data).deleted && !('key' in JSON.parse(seen.data)), 'باقي الأجهزة يصلها الاسم والحذف، بلا البصمة');

// الدخول بعد الحذف
ok(S.post({ ...C(M.a), action: 'pull', since: 0 }).error === 'gone', 'جهاز المحذوف يُبلَّغ بالحذف');
ok(S.post({ ...C(M.a), v: undefined, action: 'pull', since: 0 }).error === 'auth', 'النسخ الأقدم يرفضها الخادم كما تعرف');
ok(S.post({ ...C(M.a, 'new'), ph: 'خطأ', action: 'pull', since: 0 }).error === 'auth', 'وكلمة مرور خاطئة لا تكشف أنه محذوف');
ok(S.post({ phone: '', ph: '', dev: 'x', v: 158, action: 'pull', since: 0 }).error === 'auth', 'رقم فارغ لا يدخل');

// لا رجوع بعد الحذف
ok(denied(push(M.owner, { ...M.a, active: true }, { u: t + 9999999 })), 'جهاز قديم لا يعيد تفعيله، ولو بحساب المالك');
ok(denied(push(M.mgr, { ...M.a, name: 'تعديل' })), 'ولا تعديل معلّق من مدير');
r = push(M.owner, gone(M.a));
ok(r.denied.length === 0 && row('s1').m.key, 'إعادة إرسال نفس الحذف (أو نسخة احتياطية) بلا رفض ولا تغيير');
r = push(M.owner, { id: 's9', role: 'staff', name: 'جديد', job: 'موظف', phone: M.a.phone, passwordHash: 'N9', perms: ['clients.view'] });
ok(r.applied === 1 && S.post({ phone: M.a.phone, ph: 'N9', dev: 'n', v: 158, action: 'pull', since: 0 }).ok, 'عضو جديد بنفس الرقم يُضاف ويدخل');

// المالك: يمنح ويحذف أي عضو عدا نفسه، وحذفه يغلب تعديلاً أحدث ساعةً
r = push(M.owner, { ...M.mgr, perms: ['clients.view', 'team.add', 'team.delete'] });
ok(r.applied === 1 && push(M.mgr, gone(M.b)).applied === 1 && row('s2').m.deleted, 'المالك يمنح الصلاحية للمدير فيحذف بها');
S.sheets.members.find((x) => x[0] === 'm5')[1] = Date.now() + 200000;
r = push(M.owner, gone(M.mgrSaved), { u: Date.now() });
ok(r.applied === 1 && row('m5').m.deleted && row('m5').m.role === 'staff', 'المالك يحذف مديراً، ولو كان تعديله الأخير بساعة متقدمة');
r = push(M.owner, { ...M.mgrDel, active: false });
ok(r.applied === 1 && row('m6').m.active === false && !row('m6').m.deleted && push(M.owner, { ...M.mgrDel, active: true }).applied === 1, 'الإيقاف والتفعيل كما هما');
console.log(fails ? `FAILED ${fails}` : 'ALL OK'); process.exit(fails ? 1 : 0);
