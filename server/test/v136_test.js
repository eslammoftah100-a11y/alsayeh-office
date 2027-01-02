// تشغيل: node server/test/v136_test.js server/Code.gs
// اختبارات 1.36 (مراجعة ما قبل التسليم) على منطق server/Code.gs بشيت وهمي (Node، بلا جوجل).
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
  Utilities:{ base64EncodeWebSafe:(b)=>Buffer.from(b).toString('base64url'), computeDigest:(a,t)=>require('crypto').createHash('sha256').update(t).digest(), DigestAlgorithm:{SHA_256:1}, base64Encode:()=>'', getUuid:()=>'uuid'+(++uuid), base64Decode:()=>[], newBlob:()=>({}) },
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
const owner={id:'m1',role:'owner',phone:'01111058099',passwordHash:'H1'};
const mgr={id:'m2',role:'manager',phone:'01000000002',passwordHash:'H2'};
const lawyer={id:'m3',role:'staff',job:'محامٍ',phone:'01000000003',passwordHash:'H3'}; // صلاحيات قديمة
const acc={id:'m4',role:'staff',phone:'01000000004',passwordHash:'H4',perms:['clients.view','taxFiles.view','forms.view','docs.view','trash.view']};
[owner,mgr,lawyer,acc].forEach(m=>put('members',m));
put('files',{id:'f1',kind:'tax',confidential:false,title:'عادي'});
put('files',{id:'f2',kind:'tax',confidential:true,viewers:['m4'],title:'سري'});
put('log',{id:'l1',userId:'m1',action:'فتح ملف 0002: سري'});
put('trash',{id:'tr1',kind:'file',title:'سري محذوف',data:{file:{id:'f7',kind:'tax',confidential:true,viewers:[],title:'سري محذوف'},forms:[{id:'x7',fileId:'f7'}]}});
put('tasks',{id:'t7',trashedFileId:'f7',assigneeId:'m2',title:'مهمة الملف المحذوف'});
put('collections',{id:'d1',fileId:'f1'});
put('clients',{id:'c1',name:'عميل'});
put('attachments',{id:'a1',fileId:'f1',remoteId:'R1',addedBy:'m2',isPoa:false});
put('attachments',{id:'a2',fileId:'__library__',remoteId:'RL',addedBy:'m1'});
put('vault',{id:'vm',kind:'meta'});
put('vault',{id:'v1',fileId:'f1',kind:'acct'});
put('settings',{id:'lastFileCode',value:7});
put('holidays',{id:'h1',name:'عيد'});

// (1) البصمة لصاحبها فقط
let r = G.pull({since:0}, C(lawyer));
let mem = r.recs.filter(x=>x.c==='members').map(x=>JSON.parse(x.data));
ok(mem.find(m=>m.id==='m1').passwordHash==='' && mem.find(m=>m.id==='m2').passwordHash==='', 'بصمة المالك والمدير لا تصل للعضو');
ok(mem.find(m=>m.id==='m3').passwordHash==='H3', 'العضو يستلم بصمته هو');
r = G.pull({since:0}, C(owner));
ok(r.recs.filter(x=>x.c==='members').map(x=>JSON.parse(x.data)).find(m=>m.id==='m3').passwordHash==='', 'ولا المالك يستلم بصمات الأعضاء');
r = G.push({ops:[{c:'members',id:'m3',u:5,d:false,data:JSON.stringify({...lawyer,name:'اسم جديد',passwordHash:''})}]}, C(mgr));
ok(r.denied.length===0 && data('members','m3').passwordHash==='H3' && data('members','m3').name==='اسم جديد', 'تعديل المدير لعضو بلا بصمة يُبقي بصمته');
r = G.push({ops:[{c:'members',id:'m3',u:6,d:false,data:JSON.stringify({...lawyer,name:'اسم جديد',passwordHash:'NEW'})}]}, C(mgr));
ok(data('members','m3').passwordHash==='NEW', 'المدير يضع كلمة مرور جديدة');

// (2) سجل النظام والسلة ومهام الملف المحذوف
r = G.pull({since:0}, C(mgr));
ok(!r.recs.some(x=>x.c==='log'), 'سجل النظام لا يصل للمدير');
ok(G.pull({since:0}, C(owner)).recs.some(x=>x.c==='log'), 'سجل النظام يصل للمالك');
r = G.pull({since:0}, C(acc));
ok(!r.recs.some(x=>x.id==='tr1'), 'الملف السري المحذوف لا يصل في السلة لمن لا يراه');
ok(r.hid.includes('f7'), 'الملف السري المحذوف ضمن المخفي');
ok(!r.recs.some(x=>x.id==='t7'), 'مهمة الملف السري المحذوف لا تصل');
ok(G.pull({since:0}, C(mgr)).recs.some(x=>x.id==='tr1'), 'المدير يرى الملف السري المحذوف في السلة');

// (8) صلاحيات العرض على الخادم
r = G.pull({since:0}, C(acc));
ok(!r.recs.some(x=>x.c==='collections'), 'بلا «عرض» الحجز لا تصل بياناته');
ok(r.recs.some(x=>x.c==='clients') && r.recs.some(x=>x.id==='a1'), 'العملاء والمستندات تصل لمن له عرضها');
ok(!r.recs.some(x=>x.id==='v1'), 'حسابات الخزنة لا تصل بلا صلاحية');
ok(r.recs.some(x=>x.id==='a2')===false, 'المكتبة لا تصل بلا عرض المكتبة');
ok(typeof r.pv==='string' && r.pv.indexOf('clients.view')>=0, 'توقيع صلاحيات العرض يُرسل');

// (9) السجل الكبير يُرفض وحده
r = G.push({ops:[
  {c:'clients',id:'big',u:5,d:false,data:JSON.stringify({id:'big',name:'x'.repeat(50000)})},
  {c:'clients',id:'c2',u:5,d:false,data:JSON.stringify({id:'c2',name:'ب'})}]}, C(owner));
ok(r.denied.length===1 && r.denied[0].reason==='tooLarge' && data('clients','c2'), 'السجل الكبير يُرفض وحده والباقي يُحفظ');

// (10) الساعة المتقدمة
const fut = Date.now() + 365*86400000;
G.push({ops:[{c:'clients',id:'c3',u:fut,d:false,data:JSON.stringify({id:'c3',name:'ج'})}]}, C(owner));
ok(rows('clients').find(x=>x[0]==='c3')[1] < fut, 'توقيت بعد سنة يُصحَّح لوقت الخادم');

// (17) حذف ملفات Drive
let threw=null; try { G.deleteFile({id:'R1'}, C({...acc, id:'m4', perms:['library.delete','library.view']})); } catch(e){ threw=e.message; }
ok(threw==='forbidden', 'صلاحية حذف المكتبة لا تحذف مرفق ملف');
threw=null; try { G.deleteFile({id:'R1'}, C({...acc, id:'m2x', perms:['docs.view','docs.delete']})); } catch(e){ threw=e.message; }
ok(threw===null, 'صلاحية حذف المستندات تحذف مرفق الملف');
threw=null; try { G.upload({b64:'x'.repeat(29*1024*1024)}, C(owner)); } catch(e){ threw=e.message; }
ok(threw==='tooLarge', 'مرفق أكبر من الحد يُرفض');

// (11) القفل لكل جهاز، والجهاز المعروف لا يُقفل
const login=(phone,ph,dev)=>{ try { G.auth({phone,ph,dev}); return 'ok'; } catch(e){ return e.message; } };
ok(login('01111058099','H1','phoneA')==='ok', 'المالك يدخل من موبايله');
for (let i=0;i<40;i++) login('01111058099','bad','x'+i);
ok(login('01111058099','H1','phoneA')==='ok', 'موبايل المالك المعروف لا يُقفل بعد 40 محاولة من أجهزة أخرى');
ok(login('01111058099','H1','newPhone')==='locked', 'جهاز جديد يُقفل بعد 30 محاولة خاطئة على الرقم');
for (let i=0;i<10;i++) login('01000000002','bad','phoneM');
ok(login('01000000002','H2','phoneM')==='locked', 'نفس الجهاز يُقفل بعد 10 محاولات');

// (3) بداية جديدة للمكتب
threw=null; try { G.freshStart({}, C(mgr)); } catch(e){ threw=e.message; }
ok(threw==='forbidden', 'بداية جديدة للمالك وحده');
const until = G.FRESH_START_UNTIL; G.FRESH_START_UNTIL = Date.now()-1;
threw=null; try { G.freshStart({}, C(owner)); } catch(e){ threw=e.message; }
ok(threw==='freshExpired', 'بعد انتهاء المدة تُرفض');
G.FRESH_START_UNTIL = until;
r = G.freshStart({}, C(owner));
ok(r.ok && r.epoch && G.epoch()===r.epoch, 'رقم دورة جديد');
ok(rows('clients').length===0 && rows('files').length===0 && rows('tasks').length===0 && rows('trash').length===0 && rows('collections').length===0, 'العملاء والملفات والمهام والسلة والحجز مُسحت');
ok(rows('attachments').length===1 && rows('attachments')[0][0]==='a2', 'المكتبة باقية ومرفقات الملفات مُسحت');
ok(rows('vault').length===1 && rows('vault')[0][0]==='vm', 'كلمة سر الخزنة باقية والحسابات مُسحت');
ok(rows('members').length===4 && rows('holidays').length===1, 'الأعضاء والعطلات باقية');
ok(data('settings','lastFileCode').value===0, 'رقم الملف يرجع للبداية');
ok(driveTrashed.includes('R1') && !driveTrashed.includes('RL'), 'ملف المرفق الممسوح في سلة Drive وملف المكتبة لا');
ok(rows('log').length===1 && /بداية جديدة/.test(rows('log')[0][3]), 'سجل النظام فيه سطر البداية الجديدة');
r = G.push({ops:[{c:'clients',id:'old',u:Date.now(),d:false,data:JSON.stringify({id:'old',name:'تجربة'})},{c:'holidays',id:'h2',u:Date.now(),d:false,data:JSON.stringify({id:'h2'})}]}, C(owner));
ok(r.denied.length===1 && r.denied[0].reason==='stale' && !data('clients','old') && data('holidays','h2'), 'جهاز من الدورة القديمة لا يعيد بياناتها، والإعدادات تُقبل');
r = G.push({epoch:G.epoch(), ops:[{c:'clients',id:'new',u:Date.now(),d:false,data:JSON.stringify({id:'new',name:'جديد'})}]}, C(owner));
ok(r.denied.length===0 && data('clients','new'), 'جهاز بالدورة الجديدة يضيف عادي');

// الإعداد الأول من رقم المالك فقط
sheets.members.rows=[sheets.members.rows[0]];
ok(login('01200000000','x','d')==='auth', 'لا أعضاء: رقم غير المالك لا يصير مالكاً');
ok((()=>{ try { return G.auth({phone:'01111058099',ph:'x'}).bootstrap===true; } catch(e){ return false; } })(), 'لا أعضاء: رقم المالك يبدأ الإعداد الأول');

console.log(fails ? fails+' FAILED' : 'ALL OK');
process.exit(fails?1:0);
