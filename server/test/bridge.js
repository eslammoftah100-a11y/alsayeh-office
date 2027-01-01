// خادم حقيقي المنطق لاختبارات التطبيق: يشغّل Code.gs على شيت وهمي، سطر JSON لكل طلب وردّه.
// {"ctl":"mails"} يعيد رسائل الأكواد، {"ctl":"back","ms":n} يرجع الساعة، {"ctl":"rows","c":"files"} يعيد سجلات ورقة.
const { boot } = require('./mock.js');
const S = boot(process.argv[2]);
require('readline').createInterface({ input: process.stdin }).on('line', (line) => {
  const q = JSON.parse(line);
  let r;
  if (q.ctl === 'mails') r = S.mails;
  else if (q.ctl === 'mailFail') { S.mailFail = q.on; r = true; }
  else if (q.ctl === 'back') { S.clockBack(q.ms); r = true; }
  else if (q.ctl === 'cacheClear') { Object.keys(S.cache).forEach((k) => { if (!q.p || k.indexOf(q.p) === 0) delete S.cache[k]; }); r = true; }
  else if (q.ctl === 'rows') r = (S.sheets[q.c] || []).slice(1);
  else if (q.ctl === 'put') { S.put(q.c, q.d); r = true; }
  else r = S.post(q);
  process.stdout.write(JSON.stringify(r) + '\n');
});
