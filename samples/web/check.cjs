// node samples/web/check.cjs [directory containing additional Dart exports]
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
const fixtures=path.join(__dirname,'../../test/fixtures/phase7');
let maximum=0, rows=0;
function compare(expected,actual,key='') {
  if(typeof expected==='number' && !['hp','maxHp','score','confirmed'].includes(key)) {
    const delta=Math.abs(expected-actual);
    assert.ok(delta<=.0001,key+' '+actual+' vs '+expected);
    maximum=Math.max(maximum,delta);
  } else if(typeof expected==='object') {
    assert.deepEqual(Object.keys(actual).sort(),Object.keys(expected).sort());
    for(const k in expected) compare(expected[k],actual[k],k);
  } else assert.equal(actual,expected,key);
}
function verify(dir,name) {
  const read=ext=>fs.readFileSync(path.join(dir,name+'.'+ext),'utf8');
  const html=read('html'), js=read('js');
  const embedded=html.split('<script>\n')[1].split('</script>')[0];
  assert.equal(embedded,js);
  const tests=JSON.parse(html.split('const checks=')[1].split(';\n')[0]);
  const context=vm.createContext({window:{}});
  vm.runInContext(js,context);
  const factory=context.window.MixJuice[name];
  vm.runInContext(embedded,context);
  assert.equal(factory,context.window.MixJuice[name]);
  assert.throws(()=>vm.runInContext(js.replace('const design={','const design={"different":true,'),context),/登録済み/);
  for(const test of tests) {
    for(const [t,n,op,expected] of test.rows) {
      const actual=factory.evaluate(test.inputs.slice(0,n),t);
      try {compare(expected,actual);} catch(e) {console.error(name,test.title,t,op);throw e;}
      rows++;
    }
  }
  return factory;
}
const b=verify(fixtures,'MJDelayButton');
const h=verify(fixtures,'MJAfterglowHud');
const input=[[-300,'press'],[0,'release']];
for(const [ms,flash] of [[79,0],[80,60],[140,30],[200,0]]) {
  assert.equal(b.evaluate(input,ms).flash,flash);
  assert.equal(b.evaluate([input[0],[0,'cancel']],ms).flash,0);
}
// Compare the rounded Phase 5 reference independently of the embedded table.
console.log('Dart fixtures', {rows, maximum});
let inputs=[], referenceRows=0;
for(const line of fs.readFileSync(path.join(fixtures,'../phase5_expected.md'),'utf8').split('\n')) {
  if(line.startsWith('### ')) inputs=[];
  if(!/^\| \d/.test(line)) continue;
  const [ms,operation,hp,back,score,display,text,peak,events]=line.split('|').slice(1).map(x=>x.trim());
  if(operation!=='観測') {
    const [source,n]=operation.split(' ');
    inputs.push([Number(ms),source,Number(n)]);
  }
  const state=h.evaluate(inputs,Number(ms));
  assert.equal(state.hp,Number(hp));
  assert.equal(state.score,Number(score));
  assert.equal(state.text,text);
  compare(Number(back),state.back);
  compare(Number(display),state.displayed);
  compare(Number(peak),state.peak);
  assert.equal(operation==='観測'?'—':state.last.join('、'),events);
  referenceRows++;
}
assert.equal(referenceRows,41);
const score=Array.from({length:10},(_,i)=>[i*50,'score',100]);
compare(496.90335,h.evaluate(score,450).displayed);
assert.equal(h.evaluate(score,750).text,'1,000');
assert.equal(h.evaluate([[0,'score',Number.MAX_SAFE_INTEGER]],300).text,'999,999,999');
if(process.argv[2]) {
  const dir=process.argv[2];
  for(const file of fs.readdirSync(dir).filter(f=>/^MJ\w+\.html$/.test(f))) verify(dir,file.slice(0,-5));
}
console.log({rows,referenceRows,maximum});
