const viewSource = r'''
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
''';
