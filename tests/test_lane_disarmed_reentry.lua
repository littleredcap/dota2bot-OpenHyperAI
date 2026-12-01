-- Reuse the existing lane fixture, which loads the real production helpers
-- and the complete mode, without executing that file's separate scenarios.
local f=assert(io.open('tests/test_7_42_laning_decisions.lua','rb'))
local fixtureSource=f:read('*a');f:close()
local stop=assert(fixtureSource:find('local function expect(',1,true))
local fixture=assert(loadstring(fixtureSource:sub(1,stop-1)..'\nreturn fixture'))()
f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local utilitySource=f:read('*a');f:close()
local first=assert(utilitySource:find('function J.CanNotUseAction(',1,true))
local last=assert(utilitySource:find('function J.CanNotUseAbility(',first,true))
local actionGate=utilitySource:sub(first,last-1)

local function setup(overridden)
    local s,env,_,_,bot,tower=fixture(false,overridden)
    s.time,s.hp,s.noCreeps=398.87,1,true
    s.disarmed,s.invulnerable,s.fountain=true,true,true
    s.events,s.orders={},{}
    local point=1200
    local function event(value) s.events[#s.events+1]=value end
    bot.GetUnitName=function() return 'npc_dota_hero_warlock' end
    bot.GetHealth,bot.GetMaxHealth=function() return 890 end,function() return 890 end
    bot.GetMana,bot.GetMaxMana=function() return 519 end,function() return 519 end
    bot.DistanceFromFountain=function() return 200 end
    bot.IsAlive=function() return not s.dead end
    bot.IsDisarmed=function() return s.disarmed end
    bot.IsInvulnerable=function() return s.invulnerable end
    bot.IsStunned=function() return s.stunned==true end
    bot.IsNightmared=function() return s.nightmared==true end
    bot.IsUsingAbility=function() return s.using==true end
    bot.IsCastingAbility=function() return s.casting==true end
    bot.IsChanneling=function() return s.channeling==true end
    bot.HasModifier=function(_,name)
        return name=='modifier_fountain_invulnerability' and s.fountain
            or name=='modifier_teleporting' and s.teleporting==true
    end
    bot.Action_MoveToLocation=function(_,at)
        event('move');s.orders[#s.orders+1]={'move',at}
    end
    bot.Action_AttackUnit=function() error('a disarmed reentry must never issue an attack') end
    bot.Action_UseAbility=function() error('reentry must not introduce a cast or teleport') end
    bot.Action_UseAbilityOnEntity=bot.Action_UseAbility
    bot.Action_UseAbilityOnLocation=bot.Action_UseAbility
    env.J.HasQueuedAction=function() return s.queued==true end
    setfenv(assert(loadstring(actionGate)),env)()
    env.J.GetDefenseTeleportDuty=function() return s.defenseTask end
    env.J.RunRecoveredMidReturn=function() event('mid-return');return false end
    env.J.GetSideLaneRejoinAfterYield=function() event('rejoin');return nil end
    env.J.GetLaningHoldTower=function() event('hold');return s.holdTower and tower or nil,s.coveredRecovery end
    env.J.HasPendingLaningLastHit=function() event('pending');return s.pending==true end
    -- R178 never reached the planner below its disarm return. This injected
    -- legal result isolates that execution gate; it does NOT reconstruct a
    -- historical, uncalled planner result. Real planner safety/low-mana/fog/
    -- threats remain covered in test_side_lane_reentry.lua and the lane suite.
    env.J.GetSideLaneReturnPoint=function()
        event('safe-return');if not s.unsafe then return point,true end
    end
    return s,env,bot,point
end
local function contains(s,wanted)
    for _,value in ipairs(s.events) do if value==wanted then return true end end
    return false
end

do
    local s,env,bot,point=setup(false)
    assert(bot:GetHealth()==890 and bot:GetMana()==519 and bot:IsDisarmed()
        and not env.J.CanNotUseAction(bot,false), 'the R178 fountain state can move but cannot attack')
    env.Think()
    assert(#s.orders==1 and s.orders[1][1]=='move' and s.orders[1][2]==point,
        'R178: fountain disarm must not discard an otherwise legal safe lane return')
    assert(table.concat(s.events,',')=='hold,pending,safe-return,move')
    assert(bot.ohaSideLaneReturnUntil==s.time+50, 'the existing recovered-return receipt is retained')
end

-- The task/action owner gates remain ahead of this narrow movement exception.
for _,blocked in ipairs({'dead','stunned','nightmared','using','casting','channeling','queued','defenseTask'}) do
    local s,env=setup(false)
    s[blocked]=true
    if blocked=='channeling' then s.teleporting=true end
    env.Think()
    assert(#s.orders==0 and not contains(s,'safe-return'), 'preserve the existing '..blocked..' owner gate')
end

do
    local s,env=setup(false)
    s.fountain=false
    env.Think()
    assert(#s.orders==0 and not contains(s,'safe-return'), 'other invulnerability still obeys the original action gate')
end

do
    local s,env=setup(false)
    env.J.Customize={TestSideRecoveryTransit=true}
    env.J.KeepSideRecoveryTransit=function() return true end
    local originalRequire=env.require
    env.require=function(name)
        if name=='bots/FunLib/engine_probe' then return {Emit=function() end} end
        return originalRequire(name)
    end
    env.Think()
    assert(#s.orders==0 and not contains(s,'safe-return'), 'an already owned native recovery remains ahead of reentry')
end

for _,blocked in ipairs({'coveredRecovery','pending','unsafe'}) do
    local s,env=setup(false)
    s[blocked]=true
    env.Think()
    assert(#s.orders==0, 'a disarmed return cannot bypass '..blocked)
    if blocked~='unsafe' then assert(not contains(s,'safe-return')) end
end

do
    local s,env,_,point=setup(false)
    s.holdTower=true
    env.Think()
    assert(#s.orders==1 and s.orders[1][2]==point,
        'a hold tower alone is not coveredRecovery: preserve the original second-return qualification')
end

for _,case in ipairs({
    {'covered-recovery','coveredRecovery'}, {'local-controller','override'},
    {'pending-shot','pending'}, {'no-return-planner','missing'}, {'no-safe-return','unsafe'},
}) do
    local s,env,bot=setup(case[2]=='override')
    if case[2]=='missing' then env.J.GetSideLaneReturnPoint=nil else s[case[2]]=true end
    env.J.Customize={TraceEngineDispatch=true}
    bot.GetItemInSlot=function() end
    local originalRequire=env.require
    env.require=function(name)
        if name=='bots/FunLib/engine_probe' then return {Emit=function(_,_,kind,interval,...)
            if kind=='lane-fountain-blocked' then
                local fields={...}
                assert(interval==2 and fields[1]=='disarmed' and fields[2]==case[1],
                    'the bounded disarm receipt explains the real safe-return rejection')
                s.blockedReceipt=true
            end
        end} end
        return originalRequire(name)
    end
    env.Think()
    assert(#s.orders==0 and s.blockedReceipt, 'observe the actual '..case[1]..' refusal without issuing an order')
end

do
    local s,env=setup(true)
    env.Think()
    assert(#s.orders==0 and not contains(s,'safe-return'), 'an external lane override retains its execution owner')
end

do
    local s,env,_,point=setup(false)
    s.disarmed=false
    env.Think()
    assert(#s.orders==1 and s.orders[1][2]==point)
    assert(table.concat(s.events,',')=='mid-return,rejoin,hold,pending,safe-return,move',
        'the ordinary return remains at its original place after mid return and lane rejoin')
end
print('PASS: disarm permits only the existing safe lane-return move while preserving action, defense and recovery owners')
