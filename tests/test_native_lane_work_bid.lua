-- Actual Lane callback and its production eligibility functions.
local f=assert(io.open('tests/test_7_42_laning_decisions.lua','rb'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local stop=assert(source:find('\ndo\n',1,true))
local fixture=assert(loadstring(source:sub(1,stop-1)..'\nreturn fixture'))()
local function yes() return true end
local s,env,creep,_,bot=fixture(true,false,false,'handoff')
local handoff=env.require('bots/FunLib/native_side_lane_handoff')
local alternative,queries=nil,0
handoff.Desire=function(unit)
    assert(unit==bot)
    queries=queries+1
    return alternative
end
env.BOT_MODE_LANING,env.BOT_MODE_ROAM=1,6
env.BOT_ACTION_TYPE_IDLE,env.BOT_ACTION_TYPE_MOVE_TO,env.BOT_ACTION_TYPE_ATTACK=1,2,4
local mode,action,queued=1,1,0
bot.GetActiveMode=function() return mode end
bot.GetCurrentActionType=function() return action end
bot.NumQueuedActions=function() return queued end
bot.GetAttackRange=function() return 150 end
bot.CanBeSeen,bot.GetBoundingRadius=yes,function() return 24 end
bot.GetNearbyHeroes=function() return {} end
creep.CanBeSeen,creep.GetBoundingRadius=yes,function() return 16 end
creep.GetLocation=function(self) return self.x end
s.time,s.creepHP,creep.x=420,300,368
assert(env.GetDesire()==.74 and #s.orders==0,
    'R225: no immediate last hit and no qualified successor must retain native approach and positioning')
alternative=.78
assert(env.GetDesire()==0 and queries==2 and #s.orders==0,
    'R224: a qualified existing Lua trade can take over idle native positioning without raising its bid')
alternative=nil
mode=13
assert(env.GetDesire()==.74 and #s.orders==0,
    'R225: an idle declined outer-defense mode must be able to return to native positioning')
mode=1
s.creepHP,creep.x=30,181.3
assert(env.GetDesire()==.74 and #s.orders==0,'an actual native last hit retains the original bid without a Lua order')
s.creepHP,s.incomingHits=80,{{time=.4,damage=40}}
assert(env.GetDesire()==.74 and #s.orders==0,'a real imminent native reservation keeps its swing')
s.creepHP,s.incomingHits,creep.x=300,nil,368
s.deniable=true
local deny=setmetatable({x=170,CanBeSeen=yes,GetHealth=function() return 30 end,
    GetLocation=function(self) return self.x end,GetTeam=function() return 2 end}, {__index=creep})
s.allies={deny}
assert(env.GetDesire()==.74 and #s.orders==0,'a genuine friendly deny is also native work')
s.noCreeps=true
assert(env.GetDesire()==.74 and #s.orders==0,
    'a friendly deny remains native work after the last enemy creep has died')
s.noCreeps=false
s.allies,s.deniable={},false
action=2
assert(env.GetDesire()==.74 and #s.orders==0,'an actual native Lane movement is retained rather than mistaken for idle')
mode=6
assert(env.GetDesire()==0 and #s.orders==0,'another mode movement cannot be used to reclaim Lane without a real native opportunity')
mode,action,queued=1,1,1
assert(env.GetDesire()==.74 and #s.orders==0,'queued work remains protected')
queued=0
local j=env.require('bots/FunLib/jmz_func')
local canNotUse=j.CanNotUseAction
j.CanNotUseAction=yes
assert(env.GetDesire()==.74 and #s.orders==0,'an existing Lane cast keeps ownership')
mode=6
assert(env.GetDesire()==0 and #s.orders==0,'another mode cast cannot be claimed as native Lane work')
j.CanNotUseAction=canNotUse
mode=1
queued,s.noCreeps=0,true
assert(env.GetDesire()>0 and env.GetDesire()<.74 and #s.orders==0,
    'an empty idle lane retains its ordinary return bid rather than the real-work bid')
assert(bot.ohaNativeSideLaneTask==nil,'bid inspection creates no native task or ownership lease')
print('PASS: native Lane retains navigation unless a qualified successor takes over, without issuing orders')

local function urgentScene()
    local st,ev,target,_,actor=fixture(true,false,false,'handoff')
    local j=ev.J
    local s={state=st,env=ev,target=target,bot=actor,mode=1,action=1}
    st.time,st.creepHP=420,30
    actor.GetActiveMode=function() return s.mode end
    actor.GetCurrentActionType=function() return s.action end
    actor.GetAttackRange=function() return 150 end
    actor.CanBeSeen,actor.GetBoundingRadius=yes,function() return 24 end
    target.x=395;target.GetLocation=function(u) return u.x end
    target.CanBeSeen,target.GetBoundingRadius=yes,function() return 16 end
    st.allies={setmetatable({x=300,GetTeam=function() return 2 end,
        GetHealth=function() return 550 end}, {__index=target})}
    j.GetDefenseTeleportDuty=function() end
    j.GetNearbyHeroes=function() return {} end
    j.GetSideLaneYieldPoint=function() end
    j.IsLaningUnderPressure=function() return false end
    j.GetScreenedSideWaveSetup=function() error('rearm may not evaluate optional screen work') end
    j.GetSideLaneReturnPoint=function() error('rearm may not evaluate optional return work') end
    ev.BOT_MODE_LANING,ev.BOT_MODE_ROAM,ev.BOT_ACTION_TYPE_MOVE_TO=1,6,2
    actor.ohaNativeSideLaneRearmAt=st.time+actor:GetSecondsPerAttack()
    s.handoff=ev.require('bots/FunLib/native_side_lane_handoff')
    return s
end

do
    local s=urgentScene()
    assert(s.handoff.Desire(s.bot)==.82 and #s.state.orders==0,
        'the actual lane picker and short-route qualifier must supply an urgent successor during optional rearm')
    s.mode=6;s.handoff.Think(s.bot)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    assert(#s.state.orders==1 and s.state.orders[1][1]=='move' and task.point==225
        and task.purpose=='last-hit','actual producer urgency reaches the existing native position executor')
    s.action=2;s.state.time=s.state.time+.1;s.handoff.Think(s.bot)
    assert(s.bot.ohaNativeSideLaneTask==task and #s.state.orders==1,
        'actual held-point qualification continues during the previous task rearm')
    s=urgentScene();s.state.creepHP=70
    assert(not s.handoff.Desire(s.bot) and #s.state.orders==0,
        'the real near-window picker output is insufficient when the predicted arrival is not lethal')
    s.state.incomingHits={{time=.25,damage=30}}
    assert(s.handoff.Desire(s.bot)==.82 and #s.state.orders==0,
        'real currently incoming damage can make the same future arrival collectible')
    s=urgentScene();s.state.towerDive=true
    assert(not s.handoff.Desire(s.bot) and #s.state.orders==0,
        'actual existing last-seen route refusal still vetoes an otherwise lethal future impact')
end
print('PASS: actual native picker urgency retains the original short-route safety and sole dispatcher')
