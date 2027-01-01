// تشغيل: node server/test/v143_test.js server/Code.gs
// اختبارات 1.43 (مدة سجل النظام وحذفه، و«إدارة الأعضاء» لمدير المكتب) على منطق server/Code.gs بشيت وهمي.
const fs = require('fs'), vm = require('vm');
const src = fs.readFileSync(process.argv[2], 'utf8');
const sheets = {};
function mkSheet(name){ return sheets[name] = sheets[name] || {rows:[['id','u','d','data','s']]}; }
const props = {};
const cache = {};
const driveTrashed = [];
let uuid = 0;
const ctxObj = {
  SpreadsheetApp:{ flush:()=>{}, openById:()=>({ getSheetByName:(n)=>sheetApi(n), insertSheet:(n)=>sheetApi(n) }) },
  CacheService:{ getScriptCache:()=>({get:(k)=>cache[k]||null, put:(k,v)=>{cache[k]=v;}, remove:(k)=>{delete cache[k];}}) },
  LockService:{}, ContentService:{},
  DriveApp:{ getFileById:(id)=>({getBlob:()=>({getBytes:()=>[]}), setTrashed:()=>{driveTrashed.push(id);}}) },
  Utilities:{ base64Encode:()=>'', getUuid:()=>'uuid'+(++uuid), base64Decode:()=>[], newBlob:()=>({}) },
  Session:{}, GmailApp:{},
  PropertiesService:{ getScriptProperties:()=>({ getProperty:(k)=>props[k]||null, setProperty:(k,v)=>{props[k]=v;} }) },
  console, Date, JSON, Object, Array, String, Number, Math,
};
function sheetApi(n){ const sh=mkSheet(n); return {
  getDataRange:()=>({getValues:()=>sh.rows.map(r=>r.slice())}),
  getLastRow:()=>sh.rows.length,
  getRange:(r,c,nr,nc)=>({
    getValues:()=>sh.rows.slice(r-1,r-1+nr).map(x=>x.slice(0,nc)),
    setValues:(vals)=>{ vals.forEach((v,i)=>{ sh.rows[r-1+i]=v; }); },
    clearContent:()=>{ sh.rows.splice(r-1, nr); },
  }),
  appendRow:(r)=>sh.rows.push(r), setFrozenRows:()=>{},
};}
vm.createContext(ctxObj);
vm.runInContext(src, ctxObj);
const G = ctxObj;
function put(c, d, deleted){ const sh=mkSheet(c); sh.rows.push([d.id, 1, deleted?1:0, deleted?'':JSON.stringify(d), 100]); }
function rows(c){ return (sheets[c]||{rows:[[]]}).rows.slice(1); }
function data(c,id){ const r=rows(c).find(x=>x[0]===id); return r && r[3] ? JSON.parse(r[3]) : null; }
let fails=0; function ok(cond,msg){ if(!cond){fails++; console.log('FAIL', msg);} else console.log('ok  ', msg); }
const C = (m)=>G.makeCtx(m);
const DAY = 24*60*60*1000;
const now = Date.now();
const owner={id:'m1',role:'owner',phone:'01111058099',passwordHash:'H1'};
const mgr={id:'m2',role:'manager',phone:'01000000002',passwordHash:'H2'}; // بلا صلاحيات محفوظة: كل شيء
const mgrOld={id:'m5',role:'manager',phone:'01000000005',passwordHash:'H5',perms:['clients.view','clients.add','vault.off']}; // محفوظة قبل 1.43
const mgrNoTeam={id:'m6',role:'manager',phone:'01000000006',passwordHash:'H6',perms:['clients.view','clients.add','team.off']};
const mgrStop={id:'m7',role:'manager',phone:'01000000007',passwordHash:'H7',perms:['clients.view','team.stop']};
const staff={id:'m3',role:'staff',job:'محاسب',phone:'01000000003',passwordHash:'H3',perms:['clients.view']};
const staff2={id:'m4',role:'staff',job:'موظف',phone:'01000000004',passwordHash:'H4',perms:['clients.view','team.perms']};
[owner,mgr,mgrOld,mgrNoTeam,mgrStop,staff,staff2].forEach(m=>put('members',m));
const op=(c,d,del)=>({c,id:d.id,u:now,d:!!del,data:del?'':JSON.stringify(d)});
const push=(m,ops)=>G.push({ops},C(m));

// (1) «إدارة الأعضاء» الافتراضية
ok(C(mgr).perms['team.add'] && C(mgr).perms['team.stop'] && C(mgr).perms['team.perms'], 'المدير بلا صلاحيات محفوظة له «إدارة الأعضاء» كلها');
ok(C(mgrOld).perms['team.add'] && C(mgrOld).perms['team.perms'], 'المدير بصلاحيات محفوظة قبل 1.43 يأخذها افتراضياً');
ok(!C(mgrNoTeam).perms['team.add'] && !C(mgrNoTeam).perms['team.perms'], 'سحبها المالك (team.off) فلا ترجع');
ok(!C(staff2).perms['team.perms'], 'العضو العادي لا يملكها ولو حُفظت له');

// (2) الإضافة والتعديل والإيقاف والصلاحيات
let r = push(mgr,[op('members',{id:'n1',role:'staff',job:'موظف',phone:'01000000010',passwordHash:'X',perms:['clients.view']})]);
ok(r.denied.length===0, 'المدير يضيف عضواً');
r = push(mgr,[op('members',{id:'n2',role:'manager',job:'مدير المكتب',phone:'01000000011',passwordHash:'X'})]);
ok(r.denied.length===1, 'المدير لا يضيف مديراً');
r = push(mgrNoTeam,[op('members',{id:'n3',role:'staff',job:'موظف',phone:'01000000012',passwordHash:'X',perms:[]})]);
ok(r.denied.length===1, 'المدير بلا «إضافة عضو» لا يضيف');
r = push(mgrStop,[op('members',{...staff,active:false,photoPath:'/data/phone7/photo.jpg'})]);
ok(r.denied.length===0 && data('members','m3').active===false, 'المدير بـ«الإيقاف» وحدها يوقف عضواً (ومسار الصورة على هاتفه لا يُحسب تعديلاً)');
r = push(mgrStop,[op('members',{...staff,active:false,name:'اسم آخر'})]);
ok(r.denied.length===1, 'ولا يعدّل بياناته');
r = push(mgrNoTeam,[op('members',{...staff,active:true})]);
ok(r.denied.length===1, 'المدير بلا «الإيقاف» لا يفعّل ولا يوقف');
r = push(mgrStop,[op('members',{...staff,active:false,perms:['clients.view','clients.add']})]);
ok(r.denied.length===1, 'المدير بلا «إدارة الصلاحيات» لا يعدّلها');
const mgrPerms={id:'m9',role:'manager',phone:'01000000009',passwordHash:'H9',perms:['clients.view','clients.add','team.perms']};
put('members',mgrPerms);
r = push(mgrPerms,[op('members',{...staff,active:true,perms:['clients.view','clients.add']})]);
ok(r.denied.length===1 && data('members','m3').active===false, 'المدير بـ«الصلاحيات» وحدها لا يمر تعديله لو فيه تغيير الحالة');
put('members',{...staff,id:'m8',phone:'01000000008'});
r = push(mgrOld,[op('members',{...staff,id:'m8',phone:'01000000008',perms:['clients.view','clients.add']})]);
ok(r.denied.length===0, 'المدير بـ«إدارة الصلاحيات» يمنح صلاحية يملكها');
r = push(mgrOld,[op('members',{...staff,id:'m8',phone:'01000000008',perms:['clients.view','clients.add','clients.delete']})]);
ok(r.denied.length===1, 'ولا يمنح صلاحية لا يملكها');
r = push(mgrOld,[op('members',{...staff,id:'m8',phone:'01000000008',perms:['clients.view']})]);
ok(r.denied.length===0, 'ويسحب صلاحية');
r = push(mgr,[op('members',{...mgrOld,perms:['clients.view']})]);
ok(r.denied.length===1, 'المدير لا يعدّل مديراً آخر');
r = push(mgr,[op('members',{...mgr,perms:['clients.view']})]);
ok(r.denied.length===1, 'المدير لا يعدّل صلاحياته هو');
r = push(mgr,[op('members',{...staff,id:'m8',phone:'01000000008',role:'manager',job:'مدير المكتب'})]);
ok(r.denied.length===1, 'المدير لا يجعل عضواً مديراً');
r = push(owner,[op('members',{...mgr,perms:['clients.view','team.off']})]);
ok(r.denied.length===0 && !C(data('members','m2')).perms['team.add'], 'المالك يسحب «إدارة الأعضاء» من المدير');
r = push(mgrNoTeam,[op('settings',{id:'permTemplates',value:{'موظف':['clients.view']}})]);
ok(r.denied.length===1, 'المدير بلا «إدارة الصلاحيات» لا يعدّل قوالب الوظائف');
r = push(mgrOld,[op('settings',{id:'permTemplates',value:{'موظف':['clients.view']}})]);
ok(r.denied.length===0, 'والمدير بها يعدّلها');

// (3) مدة الاحتفاظ بسجل النظام
const L=(id,age)=>mkSheet('log').rows.push([id, now-age, 0, JSON.stringify({id,userId:'m3',action:'x'}), now-age]);
L('old35',35*DAY); L('old25',25*DAY); L('old15',15*DAY); L('new5',5*DAY); L('new0',0);
const logIds=()=>rows('log').map(x=>x[0]);
ok(G.logKeepDays()===10, 'المدة الافتراضية 10 أيام');
ok(G.pruneLog(true)===3 && logIds().join()==='new5,new0', 'الحذف التلقائي يُبقي آخر 10 أيام فقط');
let info=data('settings','logPurge').value;
ok(info.autoCount===3 && info.autoAt>0 && !info.manualAt, '«سجل الحذف» فيه آخر حذف تلقائي وعدده');
ok(G.pruneLog(false)===0, 'لا يتكرر قبل ساعة');
r = push(mgr,[op('settings',{id:'logKeep',value:30})]);
ok(r.denied.length===1, 'المدير لا يغيّر مدة الاحتفاظ');
L('old25b',25*DAY);
r = push(owner,[op('settings',{id:'logKeep',value:30})]);
ok(r.denied.length===0 && G.logKeepDays()===30 && logIds().includes('old25b'), 'المالك يختار 30 يوماً فيبقى سجل عمره 25 يوماً');
r = push(owner,[op('settings',{id:'logKeep',value:20})]);
ok(G.logKeepDays()===20 && !logIds().includes('old25b'), 'وتغيير المدة إلى 20 يحذف الأقدم فوراً');
push(owner,[op('settings',{id:'logKeep',value:7})]);
ok(G.logKeepDays()===10, 'مدة غير 10 أو 20 أو 30 تُعامل كالافتراضي');
r = push(owner,[op('settings',{id:'logPurge',value:{manualAt:1}})]);
ok(r.skipped===1 && data('settings','logPurge').value.autoCount===1, '«سجل الحذف» لا يكتبه أي هاتف، ولا المالك');

// (4) الحذف اليدوي
let threw=false; try { G.clearLog({}, C(mgr)); } catch(e){ threw=true; }
ok(threw && logIds().length>0, 'المدير لا يحذف سجل النظام');
const cl = G.clearLog({}, C(owner));
ok(cl.ok && cl.n===2 && logIds().length===0, 'المالك يحذف سجل النظام كله');
info=data('settings','logPurge').value;
ok(info.manualBy==='m1' && info.manualCount===2 && info.manualAt>0 && info.autoCount===1, '«سجل الحذف» فيه آخر حذف يدوي ومن قام به، ويبقى سطر التلقائي');
ok(G.pull({since:0}, C(owner)).recs.some(x=>x.c==='settings'&&x.id==='logPurge'), '«سجل الحذف» يصل لهاتف المالك');

console.log(fails ? fails+' FAILED' : 'ALL OK'); process.exit(fails?1:0);
