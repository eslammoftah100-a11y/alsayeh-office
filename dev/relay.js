// خادم الاختبار يبقى حياً بين تشغيلين لنسختين مختلفتين من التطبيق.
const {spawn}=require('child_process'),net=require('net'),rl=require('readline');
const p=spawn('node',['server/test/bridge.js','server/Code.gs'],{stdio:['pipe','pipe','inherit']});
const q=[];rl.createInterface({input:p.stdout}).on('line',l=>{const s=q.shift();if(s&&!s.destroyed)s.write(l+'\n');});
net.createServer(s=>{s.on('error',()=>{});rl.createInterface({input:s}).on('line',l=>{q.push(s);p.stdin.write(l+'\n');});}).listen(7164,'127.0.0.1');
