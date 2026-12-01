-- The real optional probe must not change any original farm/deny getter call.
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'));local source=f:read('*a');f:close()
local a=assert(source:find('function J.TraceLaneTradeTime(',1,true))
local z=assert(source:find('-- Use visible, usable inventory only.',a,true))
local code=source:sub(a,z-1)
local checks=0
local function check(value,why) checks=checks+1;assert(value,why) end
local function target(tag)
    local u=newproxy(true)
    getmetatable(u).__tostring=function() return 'table: '..tag end
    getmetatable(u).__index=function(_,key) error('probe must not query target '..key) end
    return u
end
local shot,other=target('0xA'),target('0xB')
local function fixture(case)
    local s={calls={},prints={},case=case or {},now=100}
    local function call(name) s.calls[#s.calls+1]=name end
    local bot={ohaLaneTradeGateTrace={}}
    function bot:GetAttackRange() call('range');return 400 end
    function bot:GetNearbyLaneCreeps(_,enemy)
        call(enemy and 'enemy-creeps' or 'ally-creeps')
        return enemy and {} or s.case.valuable and {{name='npc_dota_creep_goodguys_ranged'}} or {}
    end
    setmetatable(bot,{__index=function(_,key) error('unexpected actor getter '..key) end})
    local j={Customize={TraceEngineDispatch=true,TraceSideLaneExit=true}}
    j.HasPendingLaningLastHit=function() call('pending');return s.case.pending or false end
    j.IsCore=function() call('core');return false end
    j.GetLaningAttackDamage=function() call('damage');return 63 end
    j.GetLaningLastHitTarget=function(_,creeps,_,damage,_,approaching,window)
        call('picker');assert(damage==63 and approaching==false and window==.62)
        return s.case.hit,s.case.approach,s.case.reserve,s.case.urgent
    end
    j.IsValid=function() call('valid');return true end
    j.IsKeyWordUnit=function(word,u) call(word);return u.name:find(word,1,true)~=nil end
    j.GetLaningDenyTarget=function() call('deny');return s.case.deny,s.case.soon end
    local env=setmetatable({J=j,LANE_TOP=1,LANE_BOT=3,print=function(line) s.prints[#s.prints+1]=line end},{__index=_G})
    setfenv(assert(loadstring(code)),env)()
    s.bot,s.j=bot,j
    function s:run(withProbe)
        self.calls={}
        local observation=withProbe and {clock=self.now,actor='npc_dota_hero_fixture',lane=1,caller='lane-think-generic'} or nil
        local values={j.CanSpendLaneTradeTime(bot,nil,{},.5,observation)}
        return values,table.concat(self.calls,','),observation
    end
    return s
end
for _,case in ipairs({
    {pending=true,reason='pending-last-hit',allow=false},
    {reserve=true,hit=shot,approach=true,reason='picker-reserve',allow=false},
    {hit=shot,approach=false,reason='picker-shot',allow=false},
    {hit=shot,approach=true,urgent=true,reason='picker-shot',allow=false},
    {hit=shot,approach=true,urgent=false,reason='no-valuable-deny',allow=true},
    {reason='no-valuable-deny',allow=true},
    {valuable=true,deny=shot,reason='valuable-deny',allow=false},
    {valuable=true,soon=true,reason='valuable-deny-reserve',allow=false},
    {valuable=true,reason='trade-time-free',allow=true},
}) do
    local s=fixture(case)
    local off,offCalls=s:run(false)
    local on,onCalls,obs=s:run(true)
    check(#off==1 and #on==1 and off[1]==on[1] and on[1]==case.allow,'probe retains exactly one original boolean')
    check(offCalls==onCalls,'original getter sequence/count is unchanged for '..case.reason)
    check(obs.reason==case.reason and obs.allow==case.allow,'first actual return gate is recorded')
    check(#s.prints==1 and s.prints[1]:find('caller=lane%-think%-generic'),'only the actual supplied caller is printed')
    if case.pending then
        check(not obs.pickerEvaluated and not obs.denyEvaluated and obs.farmTarget==nil and obs.core==nil,
            'pending short circuit does not invent picker/core facts')
    elseif case.reason=='picker-reserve' or case.reason=='picker-shot' then
        check(obs.pickerEvaluated and obs.attackDamage==63 and obs.valuableCount==nil and not obs.denyEvaluated,
            'farm short circuit keeps valuable deny unqueried')
    elseif not case.valuable then
        check(obs.valuableCount==0 and not obs.denyEvaluated and obs.denySoon==nil,
            'no valuable creeps is distinct from an evaluated deny')
    else
        check(obs.denyEvaluated and obs.valuableCount==1,'actual valuable-deny query is recorded')
    end
end
do
    local s=fixture({reserve=true,hit=shot});s:run(true)
    s.now=100.2;s:run(true)
    check(#s.prints==1,'same caller stable result is throttled without altering the decision')
    s.case.hit=other;s:run(true)
    check(#s.prints==2,'actual target change is immediately logged within the stable interval')
    s.case={pending=true};local _,_,obs=s:run(true)
    check(#s.prints==3 and obs.farmTarget==nil,'first-reason changes print immediately with no stale target')
    s.now=90;s:run(true)
    check(#s.prints==4,'clock rollback does not suppress a fresh caller result')
    check(s.bot.ohaLaneTradeGateTrace['lane-think-generic'] and not s.bot.ohaLaneTradeGateTrace['lane-think-pressure'],
        'only a fixed caller bucket is retained, never one lease/bucket per target')
    s.j.Customize.TraceEngineDispatch=false;local values=s:run(true)
    check(values[1]==false and #s.prints==4,'trace switch off preserves qualification and emits nothing')
end

print('PASS lane trade time observation '..checks..' checks')
