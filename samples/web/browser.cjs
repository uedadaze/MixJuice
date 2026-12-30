const {chromium,firefox}=require('playwright');
const assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
const fs=require('node:fs');
const os=require('node:os');
const fixtures=path.resolve(__dirname,'../../test/fixtures/phase7');
async function run(engine,opts) {
  const browser=await engine.launch(opts);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mj-play-'));
  try {
    const context=await browser.newContext({offline:true,hasTouch:true});
    const page=await context.newPage();
    page.setDefaultTimeout(4000);
    const errors=[],requests=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('request',r=>{if(!r.url().startsWith('file:'))requests.push(r.url());});
    const click=q=>page.locator(q).click();
    const load=async (name,base=fixtures)=>{
      const file=name+'.html';
      fs.copyFileSync(path.join(base,file),path.join(dir,file));
      await page.goto(pathToFileURL(path.join(dir,file)).href);
      assert.deepEqual(errors,[]);
      assert.match(await page.textContent('#result'),/^一致/);
    };
    for(const [width,height] of [[320,568],[390,844],[1200,820]]) {
      await page.setViewportSize({width,height});
      await load('MJDelayButton');
      const hit=page.locator('#manual button');
      const rect=await hit.boundingBox();
      const x=rect.x+rect.width/2,y=rect.y+rect.height/2;
      const count=async n=>assert.match(await page.textContent('#status'),new RegExp('決定 '+n+' 回'));
      await hit.evaluate(b=>b.addEventListener('pointerdown',e=>window.lastId=e.pointerId));
      const down=async()=>{await page.mouse.move(x,y);await page.mouse.down();};
      await down();await page.mouse.move(4,y);await page.mouse.up();await count(0);
      await down();await page.mouse.move(4,y);await page.mouse.move(x,y);await page.mouse.up();await count(1);
      await hit.focus();
      await page.mouse.click(x,y,{button:'right'});await count(1);
      await hit.focus();
      await page.keyboard.press('Enter');await page.keyboard.press('Space');await count(3);
      await page.keyboard.press('Tab');
      await hit.tap();await count(4);
      for(const type of ['pointercancel','lostpointercapture','blur','pagehide']) {
        await down();
        await hit.evaluate((b,type)=>{
          if(type==='blur'||type==='pagehide') {
            window.dispatchEvent(new Event(type));
            window.dispatchEvent(new Event('pageshow'));
          } else b.dispatchEvent(new PointerEvent(type,{pointerId:window.lastId}));
        },type);
        await page.mouse.up();await count(4);
      }
      await down();
      await hit.evaluate(b=>{
        for(const type of ['pointerdown','pointerup']) b.dispatchEvent(new PointerEvent(type,{pointerId:88,isPrimary:false}));
      });
      await page.mouse.up();await count(5);
      for(const [ms,flash] of [[80,60],[79,0],[140,30]]) {
        await page.fill('#time',String(ms));await page.press('#time','Enter');
        assert.ok((await page.textContent('#current')).endsWith('/ '+flash+' / 1'));
      }
      await page.selectOption('#rate','.25');
      await click('#play');await click('#pause');await click('#first');
      await page.selectOption('#scenario',{index:1});
      assert.match(await page.textContent('#result'),/^一致/);
      await click('#manualMode');await count(5);
      await load('MJAfterglowHud');
      for(const [idx,n] of [[0,3],[1,3],[2,10]])
        for(let i=0;i<n;i++) await page.locator('#actions button').nth(idx).click();
      assert.match(await page.textContent('#status'),/70 .*1,000/);
      for(const index of [1,2,0]) {
        await page.selectOption('#scenario',{index});
        assert.match(await page.textContent('#result'),/^一致/);
      }
      await click('#manualMode');
      assert.match(await page.textContent('#status'),/70 .*1,000/);
      await click('#reset');assert.match(await page.textContent('#status'),/100 .* 0$/);
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
    }
    if(process.argv[2]) {
      await page.setViewportSize({width:320,height:568});
      await load('MJWide',process.argv[2]);
      const root=page.locator('#manual [data-mixjuice]');
      await root.getByText('999,999,999').waitFor();
      assert.ok(await root.evaluate(e=>e.shadowRoot.textContent.includes('</script>🍹"日本語')));
      await load('MJHidden',process.argv[2]);
      assert.equal(await root.evaluate(e=>e.shadowRoot.textContent),'');
      await load('MJEdge',process.argv[2]);
      const button=page.locator('#manual button');
      await button.click();await button.click();
      assert.match(await page.textContent('#status'),/決定 1 回/);
      await page.uncheck('#effects');
      await button.click();
      assert.match(await page.textContent('#status'),/決定 2 回/);
    }
    await page.goto(pathToFileURL(path.join(__dirname,'index.html')).href);
    await click('#action button');
    assert.equal(await page.evaluate(()=>hud.getState().score),100);
    await click('#remove');await click('#plus');
    assert.equal(await page.evaluate(()=>hud.getState().score),200);
    await page.evaluate(()=>{
      const check=v=>{if(!v)throw Error('API check failed');};
      const throws=f=>{try{f();}catch{return;}throw Error('expected exception');};
      const originalRAF=window.requestAnimationFrame,originalCancel=window.cancelAnimationFrame;
      const frames=new Set();
      window.requestAnimationFrame=cb=>{const id=originalRAF(cb);frames.add(id);return id;};
      window.cancelAnimationFrame=id=>{frames.delete(id);originalCancel(id);};
      const host=document.querySelector('#action');
      host.append('kept');
      const f=MixJuice.MJDelayButton;
      throws(()=>f.mount(null));
      const opts={onConfirmed:()=>first.destroy()};
      const first=f.mount(host,opts);
      throws(()=>f.mount(host));
      opts.onConfirmed=null;
      first.confirm();first.destroy();first.confirm();
      check(host.textContent==='kept' && frames.size===0);
      const second=f.mount(host);
      second.confirm();second.confirm();check(frames.size===1);
      second.resetVisual();check(frames.size===0);
      second.setEffectsEnabled(false);second.confirm();
      check(second.getState().confirmed===1);
      second.destroy();
      const other=MixJuice.MJAfterglowHud.mount(host);
      for(const n of [NaN,1.3,Infinity,2**53,'100']) throws(()=>other.addScore(n));
      check(other.getState().score===0);
      other.setVisible(false);other.changeHp(-80);other.setScore(1e9);
      other.setVisible(true);
      const s=other.getState();
      check(s.low && s.back===20 && s.text==='999,999,999');
      s.last.push('changed');s.frames.gauge.fill='bad';
      check(!other.getState().last.length && other.getState().frames.gauge.fill!=='bad');
      check(hud.getState().score===200);
      other.resetHud();other.destroy();
      check(frames.size===0);
      window.requestAnimationFrame=originalRAF;
      window.cancelAnimationFrame=originalCancel;
    });
    assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
    console.log(engine.name(),browser.version(),'OK', {requests,errors});
  } finally {
    await browser.close();
    fs.rmSync(dir,{recursive:true,force:true});
  }
}
(async()=>{
  for(const [engine,options] of [[chromium,{executablePath:process.env.CHROMIUM}],[firefox,{}]]) {
    try {await run(engine,options);} catch(e){console.error(engine.name(),e);process.exitCode=1;}
  }
})();
