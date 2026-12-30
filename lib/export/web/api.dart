const apiSource = r'''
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
''';
