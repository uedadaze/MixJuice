(function(){
'use strict';
const name="MJDelayButton";
const design={"appearance":{"width":176,"height":64,"radius":16,"fill":"#FFD166","text":"#182035","background":"#172036","borderWidth":0,"borderColor":"#FFFFFF","gloss":false,"glossOpacity":25,"glossHeight":35,"shadow":false,"shadowColor":"#000000","shadowOpacity":15,"shadowX":0,"shadowY":8,"shadowBlur":8,"shadowRestPercent":25},"ignore":false,"rows":[{"source":"","element":"button","event":"press","keys":["scaleX"],"startMs":0,"durationMs":60,"from":"current","to":108,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"press","keys":["scaleY"],"startMs":0,"durationMs":60,"from":"current","to":82,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"press","keys":["depth"],"startMs":0,"durationMs":60,"from":"current","to":100,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"release","keys":["scaleX","scaleY"],"startMs":0,"durationMs":90,"from":"current","to":110,"curve":"easeOutCubic","color":"#FFFFFF"},{"source":"","element":"button","event":"release","keys":["scaleX","scaleY"],"startMs":90,"durationMs":150,"from":"current","to":100,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"release","keys":["depth"],"startMs":0,"durationMs":90,"from":"current","to":0,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"cancel","keys":["scaleX","scaleY"],"startMs":0,"durationMs":90,"from":"current","to":100,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"cancel","keys":["depth"],"startMs":0,"durationMs":90,"from":"current","to":0,"curve":"easeOutQuad","color":"#FFFFFF"},{"source":"","element":"button","event":"click","keys":["flash"],"startMs":80,"durationMs":120,"from":60,"to":0,"curve":"linear","color":"#FFFFFF"}]};
const {appearance:a, hp:H, score:S, rows} = design;
const keys = ['scaleX','scaleY','x','y','rotation','opacity','fill','flash','depth'];
const elements = H ? ['panel','hpLabel','hpValue','gauge','scoreLabel','scoreValue'] : ['button'];
const clamp = (v,max) => Math.min(max,Math.max(0,v));
function ease(curve,u) {
  const x=u-1;
  switch(curve) {
    case 'linear': return u;
    case 'easeOutQuad': return 1-x*x;
    case 'easeOutCubic': return 1+x*x*x;
    case 'easeOutBack': return 1+2.70158*x*x*x+1.70158*x*x;
    default: throw Error(curve);
  }
}
function tween(from,to,start=0,duration=0,curve='linear',key='',color='#FFFFFF') {
  const end=start+duration;
  return {start,end,to,color,at(t) {
    if(t>=end) return to;
    if(t<start) return from;
    const f=ease(curve,(t-start)/duration);
    const mix=(x,y)=>x+(y-x)*f;
    if(key==='fill') return '#'+[1,3,5].map(i=>{
      const channel=s=>parseInt(s.slice(i,i+2),16);
      return clamp(Math.round(mix(channel(from),channel(to))),255).toString(16).padStart(2,'0');
    }).join('').toUpperCase();
    const n=mix(from,to);
    if(key.startsWith('scale')) return Math.max(0,n);
    return ['flash','depth','opacity'].includes(key)?clamp(n,100):n;
  }};
}
function model() {
  let hp,score,back,count,rise,settle,last,pressed,effects=true,confirmed=0;
  const tracks=new Map();
  const low=()=>H && hp*100<=H.maxHp*H.lowPercent;
  const fixed=n=>tween(n,n);
  const peak=t=>t<settle.start?rise.at(t):settle.at(t);
  const rear=t=>Math.max(hp,Math.min(H.maxHp,back.at(t)));
  function stop() {
    tracks.clear();
    pressed=false;
    last=[];
    if(H) {
      back=fixed(hp);
      count=fixed(score);
      rise=settle=fixed(100);
    }
  }
  function reset() {
    hp=H?.initialHp;
    score=S?.initialScore;
    confirmed=0;
    stop();
  }
  reset();
  function idle(id) {
    const fill=!H?a.fill:id==='gauge'?a.gauge[low()?'danger':'front']:a[id].color;
    return {scaleX:100,scaleY:100,x:0,y:0,rotation:0,opacity:100,fill,flash:0,depth:0,color:'#FFFFFF'};
  }
  function frame(id,t) {
    const out=idle(id);
    for(const key of keys) {
      const parts=tracks.get(id+'.'+key);
      if(!parts || (H && t>=parts.at(-1).end)) continue;
      for(let i=parts.length-1;i>=0;i--) {
        const p=parts[i];
        if(t<p.start) continue;
        out[key]=p.at(t);
        if(key==='flash') out.color=p.color;
        break;
      }
    }
    return out;
  }
  function frames(t) {
    return Object.fromEntries(elements.map(id=>[id,frame(id,t)]));
  }
  function start(t,source,events,before) {
    if(!effects) return;
    for(const id of elements) {
      const base=idle(id), initial=before[id];
      for(const key of keys) {
        // Later rows win ties. Click and threshold crossings are processed last.
        const winners=new Map();
        for(const e of events) for(const row of rows) {
          if(row.source===source && row.event===e && row.element===id && row.keys.includes(key))
            winners.set(row.startMs,row);
        }
        if(H && !winners.size) continue;
        const parts=[tween(initial[key],initial[key],t,0,'linear',key,initial.color)];
        for(const ms of [...winners.keys()].sort((x,y)=>x-y)) {
          const c=winners.get(ms);
          const from=c.from==='current'?parts.at(-1).at(t+ms):c.from;
          parts.push(tween(from,c.to==='base'?base[key]:c.to,t+ms,c.durationMs,c.curve,key,c.color));
        }
        const tail=parts.at(-1);
        if((events[0]!=='press'||!winners.size) && tail.to!==base[key])
          parts.push(tween(tail.to,base[key],tail.end,90,'easeOutQuad',key,tail.color));
        tracks.set(id+'.'+key,parts);
      }
    }
  }
  function end() {
    let n=H?Math.max(back.end,count.end,settle.end):0;
    for(const parts of tracks.values()) n=Math.max(n,parts.at(-1).end);
    return n;
  }
  function down(t) {
    if(pressed || (design.ignore && tracks.size && t<end())) return false;
    if(t>=end()) tracks.clear();
    pressed=true;
    start(t,'',['press'],frames(t));
    return true;
  }
  function up(t,inside) {
    if(!pressed) return false;
    pressed=false;
    start(t,'',inside?['release','click']:['cancel'],frames(t));
    if(inside) confirmed++;
    return inside;
  }
  function change(t,source,n,absolute=false,active=true) {
    if(!Number.isSafeInteger(n)) throw TypeError('安全な整数を指定してください');
    const health=source==='hp', old=health?hp:score;
    const next=clamp(absolute?n:old+n,health?H.maxHp:999999999);
    if(next===old) return;
    const high=()=>health?!low():score>=S.threshold;
    const prior=high(), before=frames(t), increase=next>old;
    if(health) {
      const from=Math.max(rear(t),next);
      hp=next;
      back=increase && (H.recovery==='snap'||from===hp)?fixed(hp):
        tween(from,hp,t+(increase?0:H.delayMs),H.followMs,H.followCurve);
    } else {
      const current=peak(t);
      score=next;
      count=tween(count.at(t),score,t,S.countMs,S.countCurve);
      rise=tween(current,increase?S.peakPercent:current,t,increase?S.riseMs:0,'easeOutCubic');
      settle=tween(rise.to,100,rise.end,S.settleMs,'easeOutQuad');
    }
    const events=[increase?'increase':'decrease'];
    if(prior!==high()) events.push(high()?'crossUp':'crossDown');
    if(!active || !effects) stop();
    if(!active) return;
    last=events.map(e=>source+'.'+e);
    start(t,source,events,before);
  }
  function state(t) {
    if(!H) return {...frame('button',t),confirmed};
    const displayed=count.at(t);
    let text=String(Math[S.rounding==='nearest'?'round':S.rounding](displayed));
    if(S.grouping) text=text.replace(/\d(?=(\d{3})+$)/g,'$&,');
    return {hp,maxHp:H.maxHp,low:low(),back:rear(t),score,displayed,text,peak:peak(t),last:[...last],frames:frames(t)};
  }
  return {down,up,change,reset,stop,state,end,enable(v){
    effects=v;
    if(!v) {
      const held=pressed;
      stop();
      pressed=held;
    }
  }};
}
function replay(inputs,t) {
  const m=model();
  for(const [ms,event,n] of inputs) {
    if(ms>t) break;
    if(H) m.change(ms,event,n);
    else if(event==='press') m.down(ms);
    else m.up(ms,event==='release');
  }
  return m;
}

function node(parent,tag,css='',text='') {
  const el=document.createElement(tag);
  el.style.cssText=css;
  el.textContent=text;
  parent.append(el);
  return el;
}
function view(host) {
  if(!(host instanceof HTMLElement)) throw TypeError('ホスト要素が必要です');
  if(host.querySelector(':scope > [data-mixjuice]')) throw Error('このホストは設置済みです');
  const root=node(host,'div','display:block;max-width:100%;');
  root.dataset.mixjuice=name;
  const shadow=root.attachShadow({mode:'open'});
  const stage=node(shadow,'div','all:initial;display:grid;grid-template-columns:minmax(0,1fr);justify-items:center;align-items:center;overflow:visible;font:14px/1.2 system-ui,sans-serif;background:'+a.background);
  const width=H?a.panel.width:a.width;
  const hit=node(stage,H?'div':'button','box-sizing:border-box;position:relative;display:block;border:0;padding:0;background:none;width:'+width+'px;transform-origin:center;');
  const layers={};
  function layer(id,parent,css,text) {
    const el=node(parent,'div','position:relative;box-sizing:border-box;pointer-events:none;'+css,text);
    const flash=node(el,'div','position:absolute;inset:0;border-radius:inherit;pointer-events:none;z-index:2');
    layers[id]={el,flash};
    return el;
  }
  const full='position:absolute;inset:0;';
  const border=p=>'border-radius:'+p.radius+'px;box-shadow:inset 0 0 0 '+p.borderWidth+'px '+p.borderColor+';';
  let front,back,low;
  if(!H) {
    hit.type='button';
    hit.style.cssText+='height:'+a.height+'px;min-width:48px;min-height:48px;touch-action:manipulation;cursor:pointer;';
    const el=layer('button',hit,full+'border-radius:'+a.radius+'px;overflow:hidden;display:grid;place-items:center;');
    if(a.gloss) node(el,'div',full+'margin:'+a.borderWidth+'px;height:'+a.glossHeight+'%;background:linear-gradient(#fff,transparent);opacity:'+a.glossOpacity/100);
    if(a.borderWidth) node(el,'div',full+border(a));
    node(el,'span','position:relative;font:bold 20px system-ui;color:'+a.text,'決定');
  } else {
    const p=a.panel,g=a.gauge;
    hit.style.padding=p.padding+'px';
    if(p.visible) layer('panel',hit,full+border(p));
    function line(prefix) {
      const row=node(hit,'div','display:flex;align-items:center;justify-content:space-between;gap:4px;');
      for(const part of ['Label','Value']) {
        const id=prefix+part, item=a[id];
        if(!item.visible) continue;
        const box=layer(id,row,'min-width:0;overflow-wrap:anywhere;white-space:pre-wrap;font-variant-numeric:tabular-nums;font-size:'+item.size+'px;font-weight:'+(item.bold?700:400));
        layers[id].text=node(box,'span','',item.text);
        if(part==='Value') box.style.marginLeft='auto';
        if(id==='scoreValue') {
          box.style.paddingBlock=(S.peakPercent/100-1)*item.size*.6+'px';
          box.style.marginInlineEnd=(S.peakPercent-100)/2+'%';
        }
      }
    }
    line('hp');
    if(g.visible||a.hpLabel.visible||a.hpValue.visible)
      low=node(hit,'strong','position:relative;background:#111;color:white','低HP');
    if(g.visible) {
      const bar=layer('gauge',hit,'margin:8px 0;height:'+g.height+'px;border-radius:'+g.radius+'px;overflow:hidden;background:'+g.empty);
      back=node(bar,'div',full+'background:'+g.back);
      front=node(bar,'div',full);
    }
    line('score');
  }
  function resize() {
    const scale=Math.min(1,stage.clientWidth/width);
    hit.style.transform='scale('+scale+')';
  }
  const observer=new ResizeObserver(resize);
  observer.observe(stage);
  resize();
  function draw(s) {
    for(const [id,l] of Object.entries(layers)) {
      const f=H?s.frames[id]:s;
      const k=id==='scoreValue'?s.peak/100:1;
      const style=l.el.style;
      style.transform='translate('+f.x+'px,'+f.y+'px) rotate('+f.rotation+'deg) scale('+f.scaleX*k/100+','+f.scaleY*k/100+')';
      style.opacity=f.opacity/100;
      l.flash.style.background=f.color;
      l.flash.style.opacity=f.flash/100;
      if(!H) {
        style.background=f.fill;
        if(a.shadow) {
          const d=1-f.depth/100*(1-a.shadowRestPercent/100);
          style.boxShadow=a.shadowX*d+'px '+a.shadowY*d+'px '+a.shadowBlur*d+'px '+a.shadowColor+Math.round(a.shadowOpacity*255/100).toString(16).padStart(2,'0');
        }
      } else if(id==='panel') style.background=f.fill;
      else if(id==='gauge') {
        front.style.background=f.fill;
        front.style.width=s.hp*100/s.maxHp+'%';
        back.style.width=s.back*100/s.maxHp+'%';
      } else {
        style.color=f.fill;
        if(id==='hpValue') l.text.textContent=s.hp+' / '+s.maxHp;
        if(id==='scoreValue') l.text.textContent=s.text;
      }
    }
    if(low) low.hidden=!s.low;
  }
  return {root,hit,draw,destroy(){observer.disconnect(); root.remove();}};
}

function mount(host,options={}) {
  const {onConfirmed}=options;
  if(onConfirmed!==undefined && typeof onConfirmed!=='function') throw TypeError('onConfirmed は関数です');
  const v=view(host), b=v.hit, m=model();
  const controller=new AbortController();
  const listen=(el,key,fn)=>el.addEventListener(key,fn,{signal:controller.signal});
  let pointer=null, raf=null, visible=true, dead=false, suspended=document.hidden;
  const active=()=>visible&&!dead&&!suspended;
  const now=()=>performance.now();
  function cancelFrame() {
    if(raf!==null) cancelAnimationFrame(raf);
    raf=null;
  }
  function draw(t) {
    if(dead) return;
    v.draw(m.state(t));
    if(active() && t<m.end()) {
      if(raf===null) raf=requestAnimationFrame(()=>{raf=null; draw(now());});
    } else cancelFrame();
  }
  function release() {
    const id=pointer;
    pointer=null;
    if(id!==null && b.hasPointerCapture(id)) b.releasePointerCapture(id);
  }
  function stop() {
    release();
    m.stop();
    draw(now());
  }
  function suspend() { suspended=true; stop(); }
  function resume() { suspended=document.hidden; }
  listen(window,'blur',stop);
  listen(window,'pagehide',suspend);
  listen(window,'pageshow',resume);
  listen(document,'visibilitychange',()=>document.hidden?suspend():resume());
  const guarded=fn=>(...args)=>{ if(!dead) return fn(...args); };
  function flag(x) { if(typeof x!=='boolean') throw TypeError('true または false を指定してください'); }
  const api={
    getState:guarded(()=>m.state(now())),
    setVisible:guarded(value=>{
      flag(value);
      visible=value;
      v.root.style.display=value?'block':'none';
      if(!value) stop(); else draw(now());
    }),
    setEffectsEnabled:guarded(value=>{ flag(value); m.enable(value); draw(now()); }),
    destroy:guarded(()=>{
      dead=true;
      controller.abort();
      release();
      cancelFrame();
      v.destroy();
    })
  };
  if(H) {
    const update=(source,absolute)=>guarded(n=>{
      const t=now();
      m.change(t,source,n,absolute,active());
      draw(t);
    });
    Object.assign(api,{
      changeHp:update('hp',false),setHp:update('hp',true),
      addScore:update('score',false),setScore:update('score',true),
      resetHud:guarded(()=>{m.reset(); draw(now());})
    });
  } else {
    const inside=e=>{
      const r=b.getBoundingClientRect();
      return e.clientX>=r.left && e.clientX<r.right && e.clientY>=r.top && e.clientY<r.bottom;
    };
    function finish(t,ok) {
      release();
      const confirmed=m.up(t,ok);
      draw(t);
      if(confirmed) onConfirmed?.();
    }
    api.confirm=guarded(()=>{
      const t=now();
      if(active() && pointer===null && m.down(t)) finish(t,true);
    });
    api.cancelPress=guarded(()=>finish(now(),false));
    api.resetVisual=guarded(()=>{release(); m.reset(); draw(now());});
    listen(b,'pointerdown',e=>{
      if(!active() || e.button!==0 || e.isPrimary===false || pointer!==null || !inside(e)) return;
      const t=now();
      if(!m.down(t)) return;
      pointer=e.pointerId;
      try { b.setPointerCapture(pointer); } catch { stop(); return; }
      draw(t);
    });
    listen(b,'pointerup',e=>{ if(e.pointerId===pointer) finish(now(),inside(e)); });
    for(const type of ['pointercancel','lostpointercapture'])
      listen(b,type,e=>{ if(e.pointerId===pointer) api.cancelPress(); });
    listen(b,'click',e=>{ if(e.detail===0 && !e.pointerType) api.confirm(); });
  }
  draw(now());
  return api;
}
const registry=window.MixJuice??(window.MixJuice=Object.create(null));
const signature=JSON.stringify(design);
if(Object.hasOwn(registry,name)) {
  if(registry[name]?.signature!==signature) throw Error(name+' は別の定義で登録済みです');
  return;
}
registry[name]=Object.freeze({
  signature,mount,
  evaluate(inputs,t){return replay(inputs,t).state(t);},
  preview(host) {
    const v=view(host);
    v.hit.inert=true;
    return {draw:v.draw,destroy:v.destroy};
  }
});

})();
