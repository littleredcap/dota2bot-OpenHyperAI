import assert from 'node:assert/strict';
import {mkdir,writeFile,readFile} from 'node:fs/promises';
import {run} from '../scripts/control-side-cutoff.mjs';
const folder=new URL('../temp_build/cutoff-controller-tests/',import.meta.url);
await mkdir(folder,{recursive:true});
for(const kind of ['minimized','minimized-activation-retry','activation-retry','preparation-failed','post-refresh-failed','keypress-unknown','already-ended']){
  const log=new URL(kind+'.log',folder),statusPath=new URL(kind+'.json',folder);
  const began='12/04 22:00:00 [OHA side15 clock] 600.133 p=0 lane=1\n';
  await writeFile(log,began+(kind==='already-ended'?'NETWORK_DISCONNECT_DISCONNECT_BY_USER\n':''));
  let latest=0,activations=0,presses=0,captured=0,attempted=0;
  let minimized=kind.startsWith('minimized');const sequence=[];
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
      if(presses&&kind==='post-refresh-failed')throw Error('state disappeared after input');
      return {window,accessibility:{tree:'0 window Dota 2'}};
    },
    async press_key({window,key}){
      sequence.push('key');assert.equal(captured,window.generation);assert.equal(key,'F11');presses++;
      await writeFile(log,began+'NETWORK_DISCONNECT_DISCONNECT_BY_USER\nCompleted SourceTV demo\n');
      if(kind==='keypress-unknown')throw Error('outcome unknown');
    }
  };
  const result=await run({sky,window:{id:1,app:'test'},log,statusPath,maxWallMs:1000});
  if(kind==='already-ended'){assert.equal(presses,0);assert.equal(result.state,'already-ended');}
  else if(kind==='preparation-failed'){assert.equal(presses,0);assert.equal(result.state,'input-preparation-failed');assert.equal(activations,2);}
  else{assert.equal(presses,1);assert.equal(result.state,'user-disconnected');assert.equal(result.ended,true);}
  assert.deepEqual(JSON.parse(await readFile(statusPath,'utf8')),result);
  console.log('PASS',kind,sequence.join('>'));
}
