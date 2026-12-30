const modelSource = r'''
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
''';
