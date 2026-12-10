// One match only. Every app input goes through the documented Sky API.
// Read-only console polling and the final known key stay in this live call.
import {open,stat,readFile,writeFile} from 'node:fs/promises';
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const stoppedByUser=error=>String(error).includes('Computer Use was stopped by the user');
const rx=/\[OHA side15 clock\]\s+(-?\d+\.\d+)\s+p=\d+\s+lane=\d+/g;
async function snapshot(path){
  const size=(await stat(path)).size;
  const f=await open(path,'r');
  try{
    let end=size,ended=false,sourceTVComplete=false;
    while(end>0){
      const start=Math.max(0,end-131072),len=Math.min(size,start+131328)-start;
      const bytes=Buffer.alloc(len);const r=await f.read(bytes,0,len,start);
      const text=bytes.subarray(0,r.bytesRead).toString('utf8');
      ended=ended||text.includes('NETWORK_DISCONNECT_DISCONNECT_BY_USER');
      sourceTVComplete=sourceTVComplete||text.includes('Completed SourceTV demo');
      const all=[...text.matchAll(rx)];
      if(all.length)return {size,gameSeconds:Number(all.at(-1)[1]),ended:ended||sourceTVComplete,sourceTVComplete};
      end=start;
    }
    return {size,gameSeconds:null,ended:ended||sourceTVComplete,sourceTVComplete};
  }finally{await f.close();}
}
async function suffix(path,start){
  const f=await open(path,'r');
  try{
    const size=(await f.stat()).size;if(size<start)throw new Error('Console truncated');
    const bytes=Buffer.alloc(Math.min(1048576,size-start));
    const r=await f.read(bytes,0,bytes.length,start);
    return bytes.subarray(0,r.bytesRead).toString('utf8');
  }finally{await f.close();}
}
export async function run({sky,window,log,statusPath,target=600,maxWallMs=330000,
  maxWatchMs=45000,resume=false,now=Date.now,delay=wait}){
  if(!Number.isFinite(maxWatchMs)||maxWatchMs<=0||maxWatchMs>55000)throw new Error('Watch segment must be at most55 seconds');
  const segmentBegan=now();let began=segmentBegan,lastClock=null,changed=began,last;
  let prior,preflight=null;
  // Inspect the connection a game minute before cutoff, outside its final
  // half minute. A late watcher should go directly to final preparation.
  const preflightAt=Math.max(0,target-60),preflightUntil=target-30;
  try{prior=JSON.parse(await readFile(statusPath,'utf8'));}catch(error){if(error.code!=='ENOENT')throw error;}
  if(prior){
    if(!resume||prior.controllerVersion!==2||prior.log!==log||prior.target!==target||prior.maxWallMs!==maxWallMs
      ||!Number.isFinite(prior.beganAt)||!Number.isFinite(prior.changedAt)
      ||prior.state==='user-stopped'||(!prior.ended&&prior.state!=='checkpointed'))throw new Error('No matching completed watch segment to resume');
    began=prior.beganAt;changed=prior.changedAt;lastClock=prior.gameSeconds;preflight=prior.preflight??null;
  }
  const publish=async extra=>{
    const value={controllerVersion:2,log,target,maxWallMs,beganAt:began,changedAt:changed,...last,
      elapsedWallSeconds:(now()-began)/1000,unchangedSeconds:(now()-changed)/1000,
      readAt:new Date(now()).toISOString(),preflight,...extra};
    await writeFile(statusPath,JSON.stringify(value,null,2));return value;
  };
  // A stop permits reading the game log but ends all app input and capture
  // even if selection or the final key was already in progress.
  const reportStop=async (error,reason)=>{
    last=await snapshot(log);
    return publish({state:'user-stopped',reason,error:String(error)});
  };
  for(;;){
    last=await snapshot(log);
    if(last.ended)return publish({state:'already-ended',ended:true});
    if(last.gameSeconds!==lastClock){lastClock=last.gameSeconds;changed=now();}
    const reason=lastClock!==null&&lastClock>=target?'game-cutoff'
      :now()-began>=maxWallMs?'wall-failsafe'
      :now()-changed>15000?'clock-failsafe':null;
    if(reason){
      const offset=last.size;
      await publish({state:'dispatching-disconnect',reason});
      let preparationError=null,inputError=null,refreshError=null;
      for(let attempt=0;attempt<2;attempt++){
        try{
          // get_window alone does not acknowledge input since the last view.
          // R236 activation was rejected before its later state could run.
          window=await sky.get_window({id:window.id,app:window.app});
          let observed,restored=false;
          try{
            observed=await sky.get_window_state({window,include_screenshot:false,include_text:true});
          }catch(error){
            // A minimized window cannot be captured. Follow that specific
            // recovery response, rather than repeating the impossible view
            // or borrowing an old observation for input.
            if(!String(error).includes('window is minimized'))throw error;
            await sky.activate_window({window});
            window=await sky.get_window({id:window.id,app:window.app});
            observed=await sky.get_window_state({window,include_screenshot:false,include_text:true});
            restored=true;
          }
          window=observed.window;
          if(!restored){
            await sky.activate_window({window});
            window=await sky.get_window({id:window.id,app:window.app});
            const current=await sky.get_window_state({window,include_screenshot:false,include_text:true});
            window=current.window;
          }
          preparationError=null;break;
        }catch(error){
          if(stoppedByUser(error))return reportStop(error,reason);
          preparationError=String(error);
        }
      }
      if(preparationError)return publish({state:'input-preparation-failed',reason,ended:false,error:preparationError});
      try{await sky.press_key({window,key:'F11'});}catch(error){
        if(stoppedByUser(error))return reportStop(error,reason);
        inputError=String(error);
      }
      try{await sky.get_window_state({window,include_screenshot:false,include_text:true});}catch(error){
        if(stoppedByUser(error))return reportStop(error,reason);
        refreshError=String(error);
      }
      for(let i=0;i<12;i++){
        await delay(250);
        const text=await suffix(log,offset);
        if(text.includes('NETWORK_DISCONNECT_DISCONNECT_BY_USER'))
          return publish({state:'user-disconnected',reason,ended:true,sourceTVComplete:text.includes('Completed SourceTV demo'),inputError,refreshError});
      }
      // Do not guess focus, type into an unseen field or close the client.
      return publish({state:'disconnect-unconfirmed',reason,ended:false,inputError,refreshError});
    }
    if(preflight===null&&lastClock!==null&&lastClock>=preflightAt&&lastClock<preflightUntil){
      const gameSeconds=lastClock;
      try{
        const current=await sky.get_window({id:window.id,app:window.app});
        await sky.get_window_state({window:current,include_screenshot:false,include_text:true});
        preflight={state:'ready',gameSeconds};
      }catch(error){
        if(stoppedByUser(error)){
          preflight={state:'user-stopped',gameSeconds};
          return reportStop(error,'cutoff-preflight');
        }
        // Surface the failed read now so the caller has time to arrange a
        // manual cutoff. A regular capture error permits normal later recovery.
        preflight={state:'unavailable',gameSeconds,error:String(error)};
        return publish({state:'checkpointed',ended:false});
      }
      // Re-read the game clock and any shutdown receipt after the inspection.
      continue;
    }
    if(now()-segmentBegan>=maxWatchMs)return publish({state:'checkpointed',ended:false});
    await publish({state:'watching',ended:false});
    await delay(250);
  }
}
