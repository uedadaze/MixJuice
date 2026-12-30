const playPage = r'''<!doctype html>
<html lang="ja">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>MixJuice ｜ オフライン試遊</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#111828;color:#edf3ff;font:15px/1.55 system-ui,sans-serif}
main{max-width:800px;margin:auto;padding:clamp(12px,4vw,32px)}
header,.controls{display:flex;gap:8px;flex-wrap:wrap;align-items:center}
header{color:#77e3c6;letter-spacing:.12em;font-size:12px;font-weight:700}
h1{margin:4px 0 18px;font-size:26px;overflow-wrap:anywhere}
h2{margin:0 0 10px;font-size:18px}
section{background:#1c263c;border:1px solid #354160;padding:14px;border-radius:18px;margin:14px 0}
#stage{border-radius:18px;overflow:hidden;padding:44px 0;display:grid;align-items:center;min-height:196px}
button,select,input{font:inherit;color:inherit;background:#2d3b58;border:1px solid #516382;border-radius:10px;min-height:44px;padding:8px 12px;max-width:100%}
button{cursor:pointer}button:hover{background:#3e5276}
#play,#manualMode{background:#94efd2;color:#102739;border:0;font-weight:700}
input{accent-color:#84f1cc;vertical-align:middle}input[type=range]{width:100%;padding:0;margin:0}
input[type=number]{width:108px}label{display:inline-flex;gap:6px;align-items:center}
output{display:block;color:#94efd2;margin-top:10px;overflow-wrap:anywhere;font-variant-numeric:tabular-nums}
p,summary{color:#bed0eb;font-size:14px}summary{cursor:pointer}table{width:100%;border-collapse:collapse;font:13px/1.55 ui-monospace,monospace}
th,td{padding:7px;text-align:left;white-space:nowrap;border-bottom:1px solid #354160}tr.active{background:#354160}
[hidden]{display:none!important}
</style>
<main>
<header>MIXJUICE　/　オフライン試遊</header>
<h1 id="title"></h1>
<div id="stage"><div id="manual"></div><div id="review" hidden></div></div>
<output id="status"></output>
<section><h2>手動操作</h2>
<div class="controls"><button id="manualMode">手動に戻る</button><label><input id="effects" type="checkbox" checked>演出</label>
<button id="reset">リセット</button></div>
<div id="actions" class="controls"></div></section>
<section><h2>確認再生</h2>
<p id="note"></p>
<div class="controls"><select id="scenario" aria-label="入力例"></select><select id="rate" aria-label="速度"><option value="1">等速</option><option value=".25">0.25倍速</option></select></div>
<input id="seek" type="range" step="1" aria-label="再生位置">
<div class="controls"><button id="play">再生</button><button id="pause">一時停止</button><button id="first">先頭へ</button>
<label><input id="time" type="number" step="1" value="0">ms</label></div>
<output id="current"></output>
</section>
<section><h2>3環境の確認表</h2>
<p>Flutter の計算値と JS の実測値を比較します。Unity未測定。差は全属性の最大絶対誤差です。</p>
<output id="result"></output>
<div style="overflow:auto;max-height:420px"><table><thead><tr><th>ms</th><th>操作順</th><th>期待値</th><th>実測値</th><th>差</th></tr></thead><tbody id="rows"></tbody></table></div>
<p id="legend"></p></section>
</main>
''';

const trial = r'''
const by=id=>document.getElementById(id);
const factory=window.MixJuice[name], hud=!!design.hp;
by('title').textContent=title;
document.title=title+' ｜ MixJuice';
by('stage').style.background=design.appearance.background;
const manual=factory.mount(by('manual'),{onConfirmed:status});
const preview=factory.preview(by('review'));
const fmt=x=>Number(x.toFixed(6));
function values(s) {
  return hud?[s.hp,fmt(s.back),s.score,fmt(s.displayed),s.text,fmt(s.peak),s.last.join(' → ')||'—'].join(' / '):
    [fmt(s.scaleX),fmt(s.scaleY),fmt(s.flash),s.confirmed].join(' / ');
}
function status() {
  const s=manual.getState();
  by('status').textContent=hud?'手動　HP '+s.hp+' / '+s.maxHp+'　目標得点 '+s.score.toLocaleString('en-US'):'手動　決定 '+s.confirmed+' 回';
}
by('note').textContent=hud?'各シナリオの開始が 0 ms です。':'300 ms 保持し、解除を 0 ms とします。';
by('legend').textContent=hud?'HP / 背面 / 目標 / 補間 / 表示 / 倍率 % / 直近イベント':'横倍率 % / 縦倍率 % / 発光 % / 決定回数';
const scenario=by('scenario'), seek=by('seek'), field=by('time');
let raf=null, pos=0, last=0, test;
function pause() {
  if(raf!==null) cancelAnimationFrame(raf);
  raf=null;
}
function hand() {
  pause();
  by('manual').hidden=false;
  by('review').hidden=true;
  manual.setVisible(true);
  status();
}
by('manualMode').onclick=hand;
by('effects').onchange=e=>{hand();manual.setEffectsEnabled(e.target.checked);};
by('reset').onclick=()=>{if(hud) manual.resetHud(); else manual.resetVisual(); hand();};
if(hud) for(const [label,method,n] of [
  ['被弾 −20','changeHp',-20],['回復 ＋10','changeHp',10],
  ['加点 ＋100','addScore',100],['減点 −100','addScore',-100]]) {
  const button=document.createElement('button');
  button.textContent=label;
  button.onclick=()=>{hand();manual[method](n);status();};
  by('actions').append(button);
}
function difference(a,b,key) {
  if(['hp','maxHp','confirmed','score'].includes(key)) return a===b?0:Infinity;
  if(typeof a==='number') return Math.abs(a-b);
  if(typeof a!=='object') return a===b?0:Infinity;
  if(Array.isArray(a)&&a.length!==b.length) return Infinity;
  return Math.max(0,...Object.keys(a).map(k=>difference(a[k],b[k],k)));
}
function show(t,activate=true) {
  if(activate && by('review').hidden) {
    manual.setVisible(false);
    by('manual').hidden=true;
    by('review').hidden=false;
  }
  pos=Math.min(test.end,Math.max(test.min,t));
  const ms=Math.floor(pos);
  field.value=seek.value=ms;
  const s=factory.evaluate(test.inputs,ms);
  preview.draw(s);
  by('current').textContent=ms+' ms　'+values(s);
  for(const row of by('rows').rows) row.classList.toggle('active',Number(row.cells[0].textContent)===ms);
}
function select(activate) {
  pause();
  test=checks[scenario.selectedIndex];
  field.min=seek.min=test.min;
  field.max=seek.max=test.end;
  const tbody=by('rows');
  tbody.replaceChildren();
  let max=0;
  for(const [t,n,op,expected] of test.rows) {
    const actual=factory.evaluate(test.inputs.slice(0,n),t);
    const delta=difference(expected,actual);
    max=Math.max(max,delta);
    const tr=tbody.insertRow();
    for(const v of [t,n+' · '+op,values(expected),values(actual),delta])
      tr.insertCell().textContent=v;
  }
  by('result').textContent=(max<=0.0001?'一致':'要確認')+'　最大差 '+max;
  show(test.min,activate);
}
checks.forEach(c=>scenario.add(new Option(c.title)));
scenario.onchange=()=>select(true);
by('first').onclick=()=>{pause();show(test.min);};
by('pause').onclick=pause;
seek.oninput=()=>{pause();show(+seek.value);};
field.onchange=()=>{pause();show(Math.round(+field.value));};
function tick() {
  raf=null;
  const now=performance.now();
  show(pos+(now-last)*Number(by('rate').value));
  last=now;
  if(pos<test.end) raf=requestAnimationFrame(tick);
}
by('play').onclick=()=>{
  pause();
  if(pos>=test.end) pos=test.min;
  last=performance.now();
  tick();
};
window.addEventListener('blur',pause);
window.addEventListener('pagehide',pause);
document.addEventListener('visibilitychange',()=>{if(document.hidden) pause();});
select(false);
status();
''';
