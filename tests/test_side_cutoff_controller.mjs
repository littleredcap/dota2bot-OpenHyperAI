import assert from 'node:assert/strict';
import {mkdtemp,mkdir,writeFile,appendFile,readFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {run} from '../scripts/control-side-cutoff.mjs';

const root=await mkdtemp(join(tmpdir(),'oha-cutoff-'));
let calls=0,clock=1000000;
const window={id:1,app:'test'};
const sky={get_window:async()=>window,get_window_state:async()=>({window}),activate_window:async()=>{},
  press_key:async({key})=>{assert.equal(key,'F11');calls++;await appendFile(log,'\nNETWORK_DISCONNECT_DISCONNECT_BY_USER\nCompleted SourceTV demo\n');}};
const log=join(root,'console.match.log'),statusPath=join(root,'status.json');
const opts={sky,window,log,statusPath,target:600,maxWallMs:50000,maxWatchMs:10000,now:()=>clock,
  delay:async ms=>{clock+=ms;}};
try{
  await writeFile(log,'[OHA side15 clock] 10.000 p=1 lane=2\n');
  const first=await run(opts);
  assert.equal(first.state,'checkpointed');assert.equal(calls,0);assert.equal(first.elapsedWallSeconds,10);
  await assert.rejects(run(opts),/resume/);
  await appendFile(log,'[OHA side15 clock] 20.000 p=1 lane=2\n');
  const second=await run({...opts,resume:true});
  assert.equal(second.state,'checkpointed');assert.equal(second.beganAt,first.beganAt);
  assert.equal(second.elapsedWallSeconds,20);assert.equal(calls,0);
  await assert.rejects(run({...opts,resume:true,target:900}),/matching/);
  await assert.rejects(run({...opts,resume:true,maxWatchMs:60000}),/at most55/);
  await appendFile(log,'[OHA side15 clock] 600.200 p=1 lane=2\n');
  const ended=await run({...opts,resume:true});
  assert.equal(ended.state,'user-disconnected');assert.equal(ended.reason,'game-cutoff');
  assert.equal(ended.sourceTVComplete,true);assert.equal(calls,1);
  const again=await run({...opts,resume:true});
  assert.equal(again.state,'already-ended');assert.equal(calls,1);

  // Wall/clock safety ages persist over completed segments; a resume is not
  // a fresh timer, even though each remote invocation is short.
  await writeFile(log,'[OHA side15 clock] 30.000 p=1 lane=2\n');
  const other={...opts,statusPath:join(root,'other.json'),maxWallMs:15000};
  const a=await run(other);assert.equal(a.state,'checkpointed');
  await appendFile(log,'[OHA side15 clock] 31.000 p=1 lane=2\n');
  const b=await run({...other,resume:true});
  assert.equal(b.reason,'wall-failsafe');assert.ok(b.elapsedWallSeconds>=15&&b.elapsedWallSeconds<=15.5);assert.equal(calls,2);
  assert.equal(JSON.parse(await readFile(other.statusPath,'utf8')).ended,true);
  const folder=join(root,'recovery');await mkdir(folder);
for(const kind of ['minimized','minimized-activation-retry','activation-retry','preparation-failed','post-refresh-failed','keypress-unknown','already-ended','physical-stop-before-input','physical-stop-on-key','physical-stop-after-key']){
  const log=join(folder,kind+'.log'),statusPath=join(folder,kind+'.json');
  const began='12/04 22:00:00 [OHA side15 clock] 600.133 p=0 lane=1\n';
  await writeFile(log,began+(kind==='already-ended'?'NETWORK_DISCONNECT_DISCONNECT_BY_USER\n':''));
  let latest=0,activations=0,presses=0,captured=0,attempted=0;
  let minimized=kind.startsWith('minimized');const sequence=[];
  const userStop = 'Computer Use was stopped by the user with the physical Escape key.';
  const sky={
    async get_window(w){sequence.push('get');return {...w,generation:++latest};},
    async activate_window({window}){
      sequence.push('activate');activations++;
      assert.equal(window.generation,latest,'cached minimized window cannot activate');
      assert.equal(minimized?attempted:captured,latest,'activation must follow a fresh state attempt, not just a fresh handle');
      if(kind==='preparation-failed'||kind.endsWith('activation-retry')&&activations===1)throw Error('user input was detected');
      minimized=false;
    },
    async get_window_state({window}){
      sequence.push('state');
      assert.equal(window.generation,latest);attempted=latest;
      if(minimized)throw Error('window is minimized; call activate_window, refresh with get_window, then retry get_window_state');
      captured=latest;
      if((!presses&&kind==='physical-stop-before-input') || (presses&&kind==='physical-stop-after-key'))throw Error(userStop);
      if(presses&&kind==='post-refresh-failed')throw Error('state disappeared after input');
      return {window,accessibility:{tree:'0 window Dota 2'}};
    },
    async press_key({window,key}){
      sequence.push('key');assert.equal(captured,window.generation);assert.equal(key,'F11');presses++;
      if(kind==='physical-stop-on-key')throw Error(userStop);
      await writeFile(log,began+'NETWORK_DISCONNECT_DISCONNECT_BY_USER\nCompleted SourceTV demo\n');
      if(kind==='keypress-unknown')throw Error('outcome unknown');
    }
  };
  const result=await run({sky,window:{id:1,app:'test'},log,statusPath,maxWallMs:1000,now:()=>clock,delay:async ms=>{clock+=ms;}});
  if(kind==='already-ended'){assert.equal(presses,0);assert.equal(result.state,'already-ended');}
  else if(kind.startsWith('physical-stop-')){
    assert.equal(result.state,'user-stopped');
    assert.equal(result.ended,kind==='physical-stop-after-key');
    const endpoints={
      'physical-stop-before-input':['get','state'],
      'physical-stop-on-key':['get','state','activate','get','state','key'],
      'physical-stop-after-key':['get','state','activate','get','state','key','state'],
    };
    assert.deepEqual(sequence,endpoints[kind]);
    await assert.rejects(run({sky,window,log,statusPath,maxWallMs:1000,resume:true}),/matching/);
  }
  else if(kind==='preparation-failed'){assert.equal(presses,0);assert.equal(result.state,'input-preparation-failed');assert.equal(activations,2);}
  else{assert.equal(presses,1);assert.equal(result.state,'user-disconnected');assert.equal(result.ended,true);}
  assert.deepEqual(JSON.parse(await readFile(statusPath,'utf8')),result);
  console.log('PASS',kind,sequence.join('>'));
}

  for(const kind of ['preflight-ready','preflight-stop','preflight-unavailable','late-watch']){
    const log=join(folder,kind+'.log'),statusPath=join(folder,kind+'.json');
    const stopError='Computer Use was stopped by the user with the physical Escape key.';
    const startingClock=kind==='late-watch'?597.200:542.200;
    const line=time=>`[OHA side15 clock] ${time.toFixed(3)} p=1 lane=2\n`;
    await writeFile(log,line(startingClock));
    let views=0,activations=0,presses=0;
    const probe={
      get_window:async()=>window,
      async get_window_state({include_screenshot,include_text}){
        assert.equal(include_screenshot,false);
        assert.equal(include_text,true);
        views++;
        if(views===1&&kind==='preflight-stop')throw Error(stopError);
        if(views===1&&kind==='preflight-unavailable')throw Error('window is minimized');
        return {window};
      },
      activate_window:async()=>{activations++;},
      async press_key({key}){
        assert.equal(key,'F11');
        presses++;
        await appendFile(log,'NETWORK_DISCONNECT_DISCONNECT_BY_USER\nCompleted SourceTV demo\n');
      },
    };
    const live={...opts,sky:probe,log,statusPath,target:602,maxWatchMs:500};
    const before=await run(live);
    assert.equal(presses,0);
    assert.equal(activations,0);
    if(kind==='preflight-stop'){
      assert.equal(before.state,'user-stopped');
      assert.equal(before.reason,'cutoff-preflight');
      assert.equal(before.preflight.gameSeconds,542.2);
      assert.equal(views,1);
      assert.equal(before.ended,false);
      await assert.rejects(run({...live,resume:true}),/matching/);
      console.log('PASS preflight gives manual lead time for a physical stop');
      continue;
    }
    assert.equal(before.state,'checkpointed');
    const expected=kind==='preflight-ready'?'ready':kind==='preflight-unavailable'?'unavailable':undefined;
    assert.equal(before.preflight?.state,expected);
    assert.equal(views,kind==='late-watch'?0:1);
    if(kind!=='late-watch'){
      await appendFile(log,line(550.200));
      const middle=await run({...live,resume:true});
      assert.equal(middle.state,'checkpointed');
      assert.deepEqual(middle.preflight,before.preflight);
      assert.equal(views,1);
    }
    await appendFile(log,line(602.200));
    const after=await run({...live,resume:true});
    assert.deepEqual(after.preflight,before.preflight);
    assert.equal(after.state,'user-disconnected');
    assert.equal(after.reason,'game-cutoff');
    assert.equal(presses,1);
    assert.equal(activations,1);
    assert.equal(views,kind==='late-watch'?3:4);
    console.log('PASS',kind,'no early input, fresh state at cutoff');
  }

  console.log('PASS cutoff controller: bounded segments, persistent deadlines, exact cutoff, native input and no duplicate disconnect');
}finally{
  assert.equal(resolve(root),root);assert.ok(root.startsWith(join(tmpdir(),'oha-cutoff-')));
  await rm(root,{recursive:true,force:true});
}
