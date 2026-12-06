import assert from 'node:assert/strict';
import {mkdtemp,writeFile,appendFile,readFile,rm} from 'node:fs/promises';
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
  console.log('PASS cutoff controller: bounded segments, persistent deadlines, exact cutoff, native input and no duplicate disconnect');
}finally{
  assert.equal(resolve(root),root);assert.ok(root.startsWith(join(tmpdir(),'oha-cutoff-')));
  await rm(root,{recursive:true,force:true});
}
