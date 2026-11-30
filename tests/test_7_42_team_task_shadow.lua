local task = assert(loadfile('bots/FunLib/team_tasks.lua'))()
local now = 1040
local function job(kind, key, eta) return {kind=kind, key=key, eta=eta} end
local function hero(id, mid, wave, watcher, locked)
    return {id=id, locked=locked, samples={
        mid={at=now, job=mid}, wave={at=now, job=wave}, watcher={at=now, job=watcher},
    }}
end
local clear = 'mid@100,200'
local sniper = hero(3, job('mid-clear', clear, 1), nil, nil)
local dk = hero(2, job('mid-cover', clear, 2), job('side-wave','top',1), nil)
local king = hero(0, nil, job('side-wave','bottom',3), nil)
king.samples.watcher.detail = 'watcher-route-unavailable' -- R99-like blocked recovery, not a dispatch.
local shaman = hero(4, nil, job('side-wave','bottom',3), nil)
local warlock = hero(1, job('mid-cover',clear,1), nil, nil, 'teleport')
local plan = task.Solve(now, {sniper, dk, king, shaman, warlock})
local signature = task.Signature(plan)
assert(signature == '0:side-wave:bottom,1:locked:teleport,2:mid-cover:'..clear..',3:mid-clear:'..clear)
assert(signature == task.Signature(task.Solve(now, {warlock, shaman, king, dk, sniper})))
assert(plan.inputSignature == task.Solve(now, {warlock, shaman, king, dk, sniper}).inputSignature)
local oldInput = plan.inputSignature
sniper.samples.mid.job.eta = 1.00000000001
assert(task.Solve(now, {sniper, dk, king, shaman, warlock}).inputSignature ~= oldInput)
sniper.samples.mid.job.eta = 1
assert(#plan.rejected == 2, 'show both the competing task and the second wave collector')
assert(king.samples.watcher.job == nil, 'no route is never upgraded into a move')
local noClear = task.Solve(now, {dk})
assert(noClear.jobs[2].kind == 'side-wave' and noClear.rejected[1] == '2:mid-cover:no-clearer')
king.samples.watcher.job = job('watcher-exit','0',1)
assert(task.Solve(now, {king}).jobs[0].kind == 'watcher-exit', 'preserve a vetted retreat before collecting a wave')
for _, failure in ipairs({now-2, now+1}) do
    king.samples.mid.at = failure
    plan = task.Solve(now, {king, sniper})
    assert(#plan.missing == 1 and not next(plan.jobs), 'stale or reversed clocks cannot produce a team assignment')
end
king.samples.mid.at = now
king.samples.mid.detail = 'adapter-error'
assert(not next(task.Solve(now, {king}).jobs))

-- An existing clear is not a new proposal; only release frees that lane.
local legacy = {lane=3, clearUntil=now+8, expires=now+15}
local claimant = hero(3,nil,job('side-wave','3',0.1),nil)
local incumbent = hero(1,job('mid-clear',clear,0.1),task.SideWaveOccupancy(now,legacy,true),nil)
plan = task.Solve(now,{claimant,incumbent})
assert(plan.holders[1] == '3' and not next(plan.jobs))
assert(task.Signature(plan) == '1:side-wave-held:3')
assert(plan.rejected[1] == '1:mid-clear:held-side-wave' and plan.rejected[2] == '3:side-wave:already-assigned')
incumbent.locked = 'cast'
assert(task.Solve(now,{claimant,incumbent}).holders[1] == '3')
incumbent.locked = 'teleport'
assert(task.Solve(now,{claimant,incumbent}).jobs[3].key == '3')
incumbent.locked = 'retreat'
assert(task.Solve(now,{claimant,incumbent}).jobs[3].key == '3')
incumbent.locked = nil
local duplicate = hero(2,nil,task.SideWaveOccupancy(now,legacy,true),nil)
plan = task.Solve(now,{claimant,duplicate,incumbent})
assert(plan.rejected[1] == '2:side-wave-held:duplicate-holder' and not next(plan.jobs))
assert(task.Signature(plan) == task.Signature(task.Solve(now,{incumbent,duplicate,claimant})))
legacy.returning = true
incumbent.samples.wave.job, incumbent.samples.wave.detail = task.SideWaveOccupancy(now,legacy,true)
assert(incumbent.samples.wave.detail == 'side-wave-returning' and task.Solve(now,{claimant,incumbent}).jobs[3])
legacy.returning = false
assert(task.SideWaveOccupancy(now+8,legacy,true) == nil and task.SideWaveOccupancy(now,legacy,false) == nil)
assert(task.SideWaveOccupancy(now,legacy,true).kind == 'side-wave-held')

-- Exercise the live shadow collector with two different observers. It must
-- make no calls to action APIs, and must never turn a missing sample into free capacity.
local shadowLog = {}
local self, ally
local env = setmetatable({
    DotaTime=function() return now end, GetScriptDirectory=function() return 'bots' end,
    GetTeamPlayers=function() return {0,3} end, GetTeamMember=function(i) return i == 1 and self or ally end,
    BOT_MODE_RETREAT=4,
    require=function(path)
        if path == 'bots/FunLib/team_tasks' then return task end
        if path == 'bots/FunLib/engine_probe' then
            return {Emit=function(_,bot,_,_,...) shadowLog[#shadowLog+1]={id=bot:GetPlayerID(),...} end}
        end
        error(path)
    end,
}, {__index=_G})
local function handle(id)
    return {
        GetTeam=function() return 2 end, IsNull=function() return false end,
        IsAlive=function() return true end, IsIllusion=function() return false end, IsBot=function() return true end,
        HasModifier=function() return false end, IsCastingAbility=function() return false end,
        IsChanneling=function() return false end, GetActiveMode=function() return -1 end,
        GetPlayerID=function() return id end,
    }
end
self, ally = handle(0), handle(3)
local shadow = setfenv(assert(loadfile('bots/FunLib/team_task_shadow.lua')), env)()
local cfg = {TraceEngineDispatch=true, TraceTeamTaskShadow=true}
local function noop() return nil end
local function payload(item) return function() return item end end
shadow.Capture({TraceEngineDispatch=true}, nil, 'wave', function() error('disabled path') end)
shadow.Capture(cfg,self,'mid',noop)
assert(shadowLog[1][3] == 'incomplete')
now = now + 2
shadow.Capture(cfg,self,'watcher',noop)
shadow.Capture(cfg,self,'wave',payload(job('side-wave','bottom',3)))
shadow.Capture(cfg,ally,'watcher',noop)
shadow.Capture(cfg,ally,'wave',noop)
shadow.Publish(ally,'mid',job('mid-clear',clear,1))
shadow.Capture(cfg,self,'mid',noop)
now = now + 0.3
shadow.Capture(cfg,ally,'mid',payload(job('mid-clear',clear,1)))
assert(shadowLog[2][3] == 'complete' and shadowLog[3][3] == 'complete')
assert(shadowLog[2][4] == shadowLog[3][4], 'observers with the same input agree')
assert(shadowLog[2].id ~= shadowLog[3].id)
assert(shadowLog[2][9] == shadowLog[3][9] and string.find(shadowLog[2][9], 'inputs=', 1, true) == 1)
assert(shadowLog[2][4] == '0:side-wave:bottom,3:mid-clear:'..clear)
print('PASS: shadow team tasks deconflict three sources, preserve commitments, and expose incomplete callback data')
