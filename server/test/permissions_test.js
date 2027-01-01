// تشغيل: node server/test/permissions_test.js server/Code.gs
// اختبار منطق الصلاحيات في server/Code.gs بشيت وهمي (Node، بلا جوجل).
const fs = require('fs'), vm = require('vm');
const src = fs.readFileSync(process.argv[2], 'utf8');
const sheets = {};
function mkSheet(name){ return sheets[name] = sheets[name] || {rows:[['id','u','d','data','s']]}; }
const ctxObj = {
  SHEET_ID:'x', FOLDER_ID:'x',
  SpreadsheetApp:{ flush:()=>{}, openById:()=>({ getSheetByName:(n)=>sheetApi(n), insertSheet:(n)=>sheetApi(n) }) },
  CacheService:{ getScriptCache:()=>({get:()=>null, put:()=>{}, remove:()=>{}}) },
  LockService:{}, ContentService:{}, DriveApp:{ getFileById:()=>({getBlob:()=>({getBytes:()=>[]}), setTrashed:()=>{}}) },
  Utilities:{ base64Encode:()=>'', getUuid:()=>'uuid' }, Session:{}, GmailApp:{},
  PropertiesService:{ getScriptProperties:()=>({ _p:{}, getProperty(k){return this._p[k]||null;}, setProperty(k,v){this._p[k]=v;} }) },
  console,
};
function sheetApi(n){ const sh=mkSheet(n); return {
  getDataRange:()=>({getValues:()=>sh.rows.map(r=>r.slice())}),
  getLastRow:()=>sh.rows.length,
  getRange:(r,c,nr,nc)=>({ getValues:()=>sh.rows.slice(r-1,r-1+nr).map(x=>x.slice(0,nc)), setValues:(vals)=>{ vals.forEach((v,i)=>{ sh.rows[r-1+i]=v; }); }, clearContent:()=>{} }),
  appendRow:(r)=>sh.rows.push(r), setFrozenRows:()=>{},
};}
vm.createContext(ctxObj);
vm.runInContext(src, ctxObj);
const G = ctxObj;
G.sheet = (c)=>sheetApi(c);
function put(c, d, deleted){ const sh=mkSheet(c); sh.rows.push([d.id, 1, deleted?1:0, deleted?'':JSON.stringify(d), 100]); }
let fails=0; function ok(cond,msg){ if(!cond){fails++; console.log('FAIL', msg);} else console.log('ok  ', msg); }
const owner={id:'m1',role:'owner',phone:'1',passwordHash:'h'};
const mgr={id:'m2',role:'manager',phone:'2',passwordHash:'h'};
const lawyer={id:'m3',role:'staff',job:'محامٍ',phone:'3',passwordHash:'h'}; // قديم بلا perms
const acc={id:'m4',role:'staff',phone:'4',passwordHash:'h',perms:['clients.view','taxFiles.view','forms.add','docs.view']};
[owner,mgr,lawyer,acc].forEach(m=>put('members',m));
put('files',{id:'f1',kind:'tax',confidential:false,title:'عادي',taxTypes:[{name:'دمغة'}]});
put('files',{id:'f2',kind:'tax',confidential:true,viewers:['m4'],title:'سري'});
put('files',{id:'f3',kind:'legal',confidential:true,title:'سري قديم'});
put('tasks',{id:'t1',fileId:'f3',assigneeId:'m3',status:'newTask'});
put('forms',{id:'x1',fileId:'f2',category:'form',name:'19'});
put('forms',{id:'x2',fileId:'f1',category:'form',name:'19'});
put('attachments',{id:'a1',fileId:'f2',remoteId:'R2',isPoa:false});
put('notices',{id:'n1',userId:'m3',ref:'form:x1'});
const C = (m)=>G.makeCtx(m);
// pull
let r = G.pull({since:0}, C(lawyer));
const ids = r.recs.map(x=>x.id);
ok(!ids.includes('f2') && !ids.includes('x1') && !ids.includes('a1') && !ids.includes('n1'), 'المحامي لا يستلم الملف السري ولا نماذجه ولا مرفقاته ولا إشعاراته');
ok(ids.includes('f3') && ids.includes('t1'), 'الملف السري القديم يصل لمن عنده مهمة عليه');
ok(r.hid.includes('f2') && r.vis.includes('f3'), 'hid وvis صحيحان للمحامي');
r = G.pull({since:0}, C(acc));
ok(r.recs.some(x=>x.id==='f2') && r.recs.some(x=>x.id==='x1') && !r.recs.some(x=>x.id==='f3'), 'المحاسب يرى السري المختار له فقط');
r = G.pull({since:0}, C(mgr));
ok(r.recs.some(x=>x.id==='f2') && r.recs.some(x=>x.id==='f3') && r.hid.length===0, 'المدير يرى كل الملفات السرية');
// push
function push(m, ops){ return G.push({ops}, C(m)); }
const op=(c,d,u=5)=>({c,id:d.id,u,d:false,data:JSON.stringify(d)});
const del=(c,id,u=5)=>({c,id,u,d:true,data:''});
r = push(acc,[op('clients',{id:'c9',name:'x'})]); ok(r.denied.length===1 && r.denied[0].exists===false,'المحاسب بلا clients.add: رفض إضافة عميل');
r = push(lawyer,[op('clients',{id:'c8',name:'x'})]); ok(r.denied.length===0 && r.applied===1,'المحامي القديم يضيف عميلاً كما كان');
r = push(lawyer,[del('files','f1')]); ok(r.denied.length===1 && r.denied[0].exists===true,'المحامي القديم لا يحذف ملفاً');
r = push(lawyer,[op('forms',{id:'x1',fileId:'f2',category:'form',name:'تعديل'})]); ok(r.denied.length===1,'لا تعديل على نموذج ملف سري لا يراه');
r = push(acc,[op('files',{id:'f2',kind:'tax',confidential:false,viewers:['m4'],title:'سري'})]); ok(r.denied.length===1,'عضو لا يغيّر سرية ملف');
r = push(mgr,[op('files',{id:'f1',kind:'tax',confidential:true,viewers:[],title:'عادي',taxTypes:[{name:'دمغة'}]})]); ok(r.denied.length===0,'المدير يجعل الملف سرياً');
r = push(acc,[op('members',{...acc,perms:['clients.view','clients.delete','taxFiles.view','forms.add']})]); ok(r.denied.length===1,'العضو لا يغيّر صلاحياته');
r = push(acc,[op('members',{...acc,name:'اسم جديد'})]); ok(r.denied.length===0,'العضو يغيّر اسمه');
r = push(mgr,[op('members',{...lawyer,perms:['clients.view']})]); ok(r.denied.length===0,'المدير يعدّل صلاحيات عضو');
r = push(mgr,[op('members',{...mgr,perms:[]})]); ok(r.denied.length===1,'المدير لا يعدّل صلاحياته هو');
r = push(mgr,[op('members',{...owner,name:'x'})]); ok(r.denied.length===1,'المدير لا يعدّل حساب المالك');
r = push(acc,[op('settings',{id:'mailSender',value:'a@b.c'})]); ok(r.denied.length===1,'إعدادات البريد ممنوعة بلا صلاحية');
r = push(acc,[op('settings',{id:'lastFileCode',value:9})]); ok(r.denied.length===0,'رقم الملف الأخير مسموح للجميع');
r = push(acc,[op('notices',{id:'n2',userId:'m1',ref:'task:x'})]); ok(r.denied.length===0,'إنشاء إشعار مسموح');
// mail
let threw=false; try { G.handle && 0; } catch(e){}
ok(!G.can(C({id:'z',role:'staff',perms:['clients.view']}),'mail.view'),'عضو بلا بريد لا يقرأ البريد');
ok(G.can(C(lawyer),'mail.view'),'العضو القديم يرى البريد افتراضياً');
ok(!G.canDownload(C(lawyer),'R2') && G.canDownload(C(acc),'R2'),'تنزيل مرفق ملف سري لمن يراه فقط');
// 1.21: سجل التواصل والحجز والتحصيل
put('files',{id:'f9',kind:'tax',confidential:false,title:'عادي 2'});
r = push(lawyer,[op('contacts',{id:'k1',clientId:'c1',memberId:'m3',kind:'call'})]); ok(r.denied.length===0,'من يرى العملاء يسجّل تواصله');
r = push(lawyer,[op('contacts',{id:'k2',clientId:'c1',memberId:'m4',kind:'call'})]); ok(r.denied.length===1,'لا يسجّل تواصلاً باسم عضو آخر');
r = push(acc,[op('contacts',{id:'k1',clientId:'c1',memberId:'m3',kind:'call',note:'x'})]); ok(r.denied.length===1,'لا يعدّل ملاحظة تواصل غيره');
r = push(acc,[del('contacts','k1',20)]); ok(r.denied.length===1,'1.22: لا يحذف تواصل غيره');
r = push(lawyer,[del('contacts','k1',21)]); ok(r.denied.length===0,'1.22: صاحب السجل يحذف تواصله');
put('contacts',{id:'k5',clientId:'c1',memberId:'m4',kind:'whatsapp'});
r = push(owner,[del('contacts','k5',22)]); ok(r.denied.length===0,'1.22: المالك يحذف أي تواصل');
r = push(lawyer,[op('collections',{id:'d1',fileId:'f9',amount:'1000'})]); ok(r.denied.length===1,'العضو القديم بلا صلاحية التحصيل لا يضيف مديونية');
r = push(mgr,[op('collections',{id:'d1',fileId:'f9',amount:'1000'})]); ok(r.denied.length===0,'المدير يضيف مديونية');
const col={id:'m6',role:'staff',phone:'6',passwordHash:'h',perms:['taxFiles.view','collection.view','collection.edit']};
r = push(col,[op('collections',{id:'d1',fileId:'f9',amount:'900'},9)]); ok(r.denied.length===0,'من أُعطي تعديل التحصيل يعدّل');
r = push(col,[del('collections','d1',10)]); ok(r.denied.length===1,'ولا يحذف بلا صلاحية الحذف');
r = push(mgr,[op('collections',{id:'d2',fileId:'f2',amount:'1'})]); put('collections',{id:'d3',fileId:'f2',amount:'1'});
r = G.pull({since:0}, C(lawyer)); ok(!r.recs.some(x=>x.c==='collections'&&x.id==='d3'),'مديونية الملف السري لا تصل لمن لا يراه');
ok(G.COLS.indexOf('contacts')>=0 && G.COLS.indexOf('collections')>=0,'الورقتان الجديدتان ضمن المزامنة');
// 1.23: قوالب الطلبات والطلبات المقدمة
r = push(lawyer,[op('requests',{id:'q1',fileId:'f1',templateId:'dispute-termination'})]); ok(r.denied.length===1,'1.23: العضو القديم بلا صلاحية الطلبات لا يضيف طلباً');
r = push(mgr,[op('requests',{id:'q1',fileId:'f1',templateId:'dispute-termination'})]); ok(r.denied.length===0,'1.23: المدير يضيف طلباً');
const rq={id:'m7',role:'staff',phone:'7',passwordHash:'h',perms:['taxFiles.view','requests.view','requests.add']};
r = push(rq,[op('requests',{id:'q2',fileId:'f9',templateId:'eta-1-accounts'})]); ok(r.denied.length===0,'1.23: من أُعطي إضافة الطلبات يضيف');
r = push(rq,[op('requests',{id:'q2',fileId:'f9',templateId:'eta-1-accounts',status:'accepted'},9)]); ok(r.denied.length===1,'1.23: ولا يعدّل بلا صلاحية التعديل');
r = push(rq,[del('requests','q2',10)]); ok(r.denied.length===1,'1.23: ولا يحذف بلا صلاحية الحذف');
r = push(rq,[op('reqTemplates',{id:'dispute',lawNo:'200',lawYear:'2030'})]); ok(r.denied.length===1,'1.23: رقم قانون إنهاء المنازعات لا يغيّره إلا من يملك إدارة القوالب');
r = push(rq,[op('reqTemplates',{id:'appealTypes',list:['19 ض','7 جديد']})]); ok(r.denied.length===0,'1.23: «إضافة جديد» في قائمة النماذج لمن يملأ الطلبات');
r = push(mgr,[op('reqTemplates',{id:'dispute',lawNo:'200',lawYear:'2030'})]); ok(r.denied.length===0,'1.23: المدير يغيّر رقم القانون');
put('requests',{id:'q3',fileId:'f2',templateId:'x'});
r = G.pull({since:0}, C(lawyer)); ok(!r.recs.some(x=>x.c==='requests'&&x.id==='q3'),'1.23: طلبات الملف السري لا تصل لمن لا يراه');
ok(G.COLS.indexOf('requests')>=0 && G.COLS.indexOf('reqTemplates')>=0,'1.23: الورقتان الجديدتان ضمن المزامنة');
// 1.34: حسابات منظومات الضرائب
put('vault',{id:'vault-meta',kind:'meta',salt:'s',check:'c'});
put('vault',{id:'va1',kind:'acct',fileId:'f9',system:'eta-new',enc:'xx'});
put('vault',{id:'va2',kind:'acct',fileId:'f2',system:'eta-new',enc:'yy'});
r = G.pull({since:0}, C(lawyer)); ok(!r.recs.some(x=>x.c==='vault'),'1.34: العضو بلا صلاحية لا يستلم أي حساب ولا رابط');
r = G.pull({since:0}, C(mgr)); ok(r.recs.filter(x=>x.c==='vault').length===3,'1.34: المدير يستلم الحسابات افتراضياً');
const mgr2={id:'m8',role:'manager',phone:'8',passwordHash:'h',perms:['clients.view','taxFiles.view']};
ok(G.can(C(mgr2),'vault.view') && G.can(C(mgr2),'vault.delete'),'1.34: مدير محفوظة صلاحياته قبل 1.34 يأخذ الحسابات افتراضياً');
const mgr3={id:'m9',role:'manager',phone:'9',passwordHash:'h',perms:['clients.view','vault.off']};
ok(!G.can(C(mgr3),'vault.view'),'1.34: مدير سُحبت منه الحسابات لا يراها');
const vv={id:'m10',role:'staff',phone:'10',passwordHash:'h',perms:['taxFiles.view','vault.view']};
r = G.pull({since:0}, C(vv)); const vids=r.recs.filter(x=>x.c==='vault').map(x=>x.id);
ok(vids.includes('va1') && !vids.includes('va2'),'1.34: من أُعطي الاطلاع يرى حسابات الملفات غير السرية فقط');
r = push(vv,[op('vault',{id:'va3',kind:'acct',fileId:'f9',enc:'z'})]); ok(r.denied.length===1,'1.34: الاطلاع وحده لا يضيف حساباً');
r = push(mgr,[op('vault',{id:'va3',kind:'acct',fileId:'f9',enc:'z'})]); ok(r.denied.length===0,'1.34: المدير يضيف حساباً');
r = push(mgr,[op('vault',{id:'vault-meta',kind:'meta',salt:'s2',check:'c2'})]); ok(r.denied.length===1,'1.34: كلمة سر الخزنة لا يغيّرها إلا المالك');
r = push(owner,[op('vault',{id:'vault-meta',kind:'meta',salt:'s2',check:'c2'})]); ok(r.denied.length===0,'1.34: المالك يغيّر كلمة سر الخزنة');
r = push(mgr,[op('vault',{id:'va2',kind:'acct',fileId:'f2',enc:'q'})]); ok(r.denied.length===0,'1.34: المدير يعدّل حساب الملف السري');
r = push(vv,[op('vault',{id:'va2',kind:'acct',fileId:'f2',enc:'q'})]); ok(r.denied.length===1,'1.34: لا تعديل على حساب ملف سري لا يراه');
let vt=false; try { G.vaultKey(C(lawyer)); } catch(e){ vt = String(e.message)==='forbidden'; }
ok(vt,'1.34: سر التشفير لا يُعطى لمن لا يملك الاطلاع');
ok(G.vaultKey(C(vv)).secret==='uuiduuid' && G.vaultKey(C(mgr)).secret==='uuiduuid','1.34: سر التشفير واحد ثابت لمن له الاطلاع');
ok(G.COLS.indexOf('vault')>=0,'1.34: ورقة الحسابات ضمن المزامنة');
// 1.34: دليل مصلحة الضرائب
put('taxLinks',{id:'link-x',group:'الدخول',title:'رابط',url:'https://eta.gov.eg/'});
r = G.pull({since:0}, C(lawyer)); ok(r.recs.some(x=>x.c==='taxLinks'),'1.34: روابط دليل المصلحة تصل لكل الأعضاء');
r = push(lawyer,[op('taxLinks',{id:'link-y',group:'الدخول',title:'ر',url:'https://a.b/'})]); ok(r.denied.length===1,'1.34: العضو لا يضيف رابطاً في دليل المصلحة');
r = push(mgr,[op('taxLinks',{id:'link-y',group:'الدخول',title:'ر',url:'https://a.b/'})]); ok(r.denied.length===0,'1.34: المدير يضيف رابطاً في دليل المصلحة');
ok(G.COLS.indexOf('taxLinks')>=0,'1.34: ورقة روابط دليل المصلحة ضمن المزامنة');
const sysm={id:'m11',role:'staff',phone:'11',passwordHash:'h',perms:['taxFiles.view','vault.view','vault.add','vault.systems']};
r = push(sysm,[op('taxLinks',{id:'sys-new',group:'الدخول',system:true,title:'منظومة',url:'https://a.b/'})]); ok(r.denied.length===0,'1.34: من مُنح إضافة المنظومات يضيف منظومة جديدة للدليل');
r = push(sysm,[op('taxLinks',{id:'sys-new',group:'الدخول',system:true,title:'تعديل',url:'https://a.b/'})]); ok(r.denied.length===1,'1.34: ولا يعدّل منظومة موجودة');
r = push(sysm,[op('taxLinks',{id:'lnk-z',group:'المراجع',title:'رابط',url:'https://a.b/'})]); ok(r.denied.length===1,'1.34: ولا يضيف رابطاً عادياً');
r = push(vv,[op('taxLinks',{id:'sys-2',group:'الدخول',system:true,title:'م',url:'https://a.b/'})]); ok(r.denied.length===1,'1.34: من لا يملك إضافة المنظومات لا يضيفها');
ok(G.can(C(mgr),'vault.systems'),'1.34: إضافة المنظومات للمدير افتراضياً');
// 1.34: الأساسي في الدليل ثابت: لا حذف ولا إخفاء، والمالك وحده يصحّح الرابط.
r = push(mgr,[op('taxLinks',{id:'app-taxapp',group:'التطبيقات',title:'x',url:'https://a.b/'})]); ok(r.denied.length===1,'1.34: المدير لا يعدّل تطبيقاً أساسياً');
r = push(mgr,[del('taxLinks','link-mof-laws',30)]); ok(r.denied.length===1,'1.34: المدير لا يحذف رابطاً أساسياً');
r = push(owner,[op('taxLinks',{id:'link-mof-laws',group:'المراجع',title:'x',url:'https://a.b/',hidden:true})]); ok(r.denied.length===1,'1.34: ولا المالك يخفي رابطاً أساسياً');
r = push(owner,[del('taxLinks','c-hotline',31)]); ok(r.denied.length===1,'1.34: ولا المالك يحذف رقماً أساسياً');
r = push(owner,[op('taxLinks',{id:'link-mof-laws',group:'المراجع',title:'x',url:'https://a.b/'})]); ok(r.denied.length===0,'1.34: المالك يصحّح رابط الأساسي');
console.log(fails? fails+' FAILED':'ALL OK');
process.exit(fails?1:0);
