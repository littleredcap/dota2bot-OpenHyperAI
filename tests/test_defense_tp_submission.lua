local file = assert(io.open('bots/ability_item_usage_generic.lua', 'rb'))
local source = file:read('*a'); file:close()
local function chunk(first, last)
    local a = assert(source:find(first, 1, true))
    local b = assert(source:find(last, a + #first, true))
    return source:sub(a, b - 1)
end
local function yes() return true end
local function no() return false end
local function empty() return {} end
local function fixture(kind, role)
    local state = {now=479.5, submissions={}, orders={}, lane=3, hp=.8, laning=true}
    local tower = {GetLocation=function() return 6000 end, GetHealth=function() return 1200 end}
    local rear = {GetLocation=function() return 5400 end, GetHealth=function() return 2500 end}
    local bot = {GetActiveMode=function() return 13 end, GetActiveModeDesire=function() return .83 end,
        IsRooted=no, HasModifier=no, GetHealth=function() return state.hp*1000 end,
        GetNearbyTowers=empty, GetLocation=function() return 0 end, GetLevel=function() return 5 end,
        DistanceFromFountain=function() return 6500 end, GetAssignedLane=function() return 1 end,
        GetAttackRange=function() return 150 end,GetCurrentMovementSpeed=function() return 300 end,
        WasRecentlyDamagedByAnyHero=no, GetAttackTarget=function() end}
    local primary = {hero={}, reach=700, teleport=5800, staging=5450}
    local assignment = role=='cover' and {hero=bot,reach=150,teleport=5800,staging=5500} or primary
    local plan = {lane=3,building=tower,hold=5450,evaluatedAt=479.46667,deadline=7.2366,
        primary=primary,backup=role=='cover' and assignment or nil}
    if kind=='planned' then
        bot._defend={waveClearLane=3,waveClearTower=tower,waveClearTeleport=5800,
            waveClearReach=850,waveClearCover=role=='cover'}
        bot.ohaOuterTowerHoldUntil=482.4
    end
    local J = {Customize={TestDefenseTPHandoff=true},IsInLaningPhase=function() return state.laning end,
        GetShrapnelEscapeLocation=function() end, IsDoingRoshan=no,IsModeTurbo=no,IsStuck=no,
        Role={ShouldTpToDefend=no},
        GetHP=function() return state.hp end,GetMP=function() return .7 end,
        GetAllyCount=function() return 1 end,IsItemAvailable=function() end,
        GetPostFightDuty=function() if kind=='post-fight' then return role,plan end end,
        -- This fixture isolates defense ownership; return geometry and readiness
        -- are exercised with the real predicates in test_lane_return_tp_handoff.
        ShouldKeepLaningWave=no,CanCommitToLaneTeleport=yes,CanReturnToLaneByTeleport=yes,IsDefending=yes,
        IsPushing=no,IsGoingOnSomeone=no,IsInTeamFight=no,IsValidBuilding=function(u) return u~=nil end,
        GetLaningHoldTower=function() end,GetTeamFountain=function() return -7000 end,
        GetOuterTowerThreat=function() return {damageRate=100,waveSize=4,count=2,eta=3} end,
        GetLocationToLocationDistance=function(a,b) return math.abs(a-b) end,
        GetDefenseTeleportActionDelay=function()return state.tpDelay or 4.5 end,
        CanSubmitDefenseTeleport=function()return true,'ready' end,
        AdjustLocationWithOffsetTowardsFountain=function(point,offset) return point-offset end,
        CanTakePostFightTrip=yes,TraceLaneTeleport=function() end,
        CommitDefenseTeleport=function(who,proposal)
            assert(who==bot and #state.orders==1, 'the task is acquired after the actual item order')
            state.submissions[#state.submissions+1]=proposal
        end}
    local X = {ConsiderItemDesire={},GetNumHeroWithinRange=function() return 0 end,
        CanTeleportForTowerDefense=yes,GetDefendTPLocation=function() return 5800,tower end,
        IsFarmingAlways=no,
        IsInvFull=function() return state.full==true end,GetNumStashItem=function() return 1 end,
        IsThereRecipeInStash=yes,GetLaningTPLocation=function() return 5800,true end}
    bot.Action_UseAbilityOnLocation=function(_,item,target)
        state.orders[#state.orders+1]={target=target,cast='ground'}
    end
    local env=setmetatable({X=X,J=J,bot=bot,botName='npc_dota_hero_dragon_knight',team=2,
        DotaTime=function() return state.now end,GetUnitToLocationDistance=function(_,point) return math.abs(point) end,
        GetLaneFrontAmount=function() return .5 end,GetAmountAlongLane=function() return {distance=6000,amount=0} end,
        BOT_MODE_RUNE=7,BOT_MODE_LANING=1,BOT_MODE_FARM=23,BOT_MODE_DEFEND_TOWER_TOP=11,
        BOT_MODE_DEFEND_TOWER_BOT=13,BOT_MODE_SIDE_SHOP=6,LANE_TOP=1,LANE_MID=2,LANE_BOT=3,
        BOT_ACTION_DESIRE_NONE=0,BOT_ACTION_DESIRE_HIGH=.75,BOT_ACTION_DESIRE_ABSOLUTE=1,
        BOT_MODE_DESIRE_MODERATE=.5,concealmentFade={},
        TraceSubmittedOuterTP=function() state.traces=(state.traces or 0)+1 end}, {__index=_G})
    dofile('tests/helpers/action_owner.lua')(env, J)
    setfenv(assert(loadstring(chunk('function X.SetUseItem(', 'function X.IsWithoutSpellShield('))),env)()
    setfenv(assert(loadstring(chunk('X.ConsiderItemDesire["item_tpscroll"] = function',
        'X.ConsiderItemDesire["item_urn_of_shadows"]'))),env)()
    local use=setfenv(assert(loadstring(chunk('local function UseConsideredItem(',
        'local function ItemUsageComplement(')..'return UseConsideredItem')),env)()
    local function consider()
        local d,t,c,m,f,e,defense,reset=X.ConsiderItemDesire.item_tpscroll({})
        state.selectedDefense=defense
        return d,t,c,m,f,e,defense,reset
    end
    local function submit(desire,target,cast,motive,followUp)
        use({name='item_tpscroll',item={},slot=15,target=target,castType=cast,motive=motive,followUp=followUp,
            defenseTP=state.selectedDefense})
    end
    return state,bot,plan,tower,rear,consider,submit,env
end

for _,role in ipairs({'clear','cover'}) do
    local s,_,plan,_,_,consider,_,env=fixture('post-fight',role)
    plan.deadline=5.5
    plan.primary.arrival=4
    if plan.backup then plan.backup.coverArrival=4 end
    env.J.GetDefenseTeleportActionDelay=function()return 6.5 end
    assert(consider()==0,
        'a defense TP must reject an expired first-action budget even when the cached plan understates stacked channel time')
end

for _,role in ipairs({'clear','cover'}) do
    local s,bot,plan,tower,_,consider,submit=fixture('post-fight',role)
    local d,target,cast,motive,followUp=consider()
    assert(d>0 and motive=='post-fight-cover' and #s.submissions==0 and bot.ohaLaneDefenseTP==nil,
        'considering a defense scroll must not acquire its task or compatibility receipt')
    s.now=479.6
    submit(d,target,cast,motive,followUp)
    assert(#s.submissions==1, 'R176: the submitted post-fight scroll must acquire a defense task')
    local p=s.submissions[1]
    assert(p.lane==3 and p.building==tower and p.role==role and p.landing==target and p.source=='post-fight')
    assert(math.abs(p.deadline-(479.46667+7.2366))<.00001, 'the cached plan deadline is not renewed at submission')
    assert(p.hold==5450 and p.reach==(role=='cover' and 150 or 700) and p.primary==plan.primary)
    assert(p.staging==(role=='cover' and 5500 or 5450))
    assert(bot.ohaLaneDefenseTP.lane==3 and bot.ohaLaneDefenseTP.time==479.6 and s.traces==1)
    followUp()
    assert(#s.submissions==1 and s.traces==1, 'a repeated callback cannot acquire the same submission twice')
end

for _,role in ipairs({'clear'}) do
    local s,bot,_,tower,_,consider,submit=fixture('planned',role)
    local d,target,cast,motive,followUp=consider()
    assert(d>0 and motive=='planned-lane-defense:3' and #s.submissions==0)
    submit(d,target,cast,motive,followUp)
    local p=assert(s.submissions[1], 'a submitted planned defense must transfer its actual assignment')
    assert(p.lane==3 and p.building==tower and p.role==role and p.source=='planned' and p.landing==target)
    assert(p.reach==850 and p.deadline==488.5,
        'the three-second dynamic bid lease is not extended or mistaken for a submitted-task deadline')
end

do
    local s,bot,_,_,_,consider=fixture('planned','cover')
    assert(consider()==0 and #s.orders==0 and #s.submissions==0 and bot.ohaLaneDefenseTP==nil,
        'a planned cover flag without a recorded protected clearer cannot submit a scroll')
end

do
    local s,bot,plan,_,_,consider=fixture('post-fight','cover')
    plan.primary=nil
    assert(consider()==0 and #s.orders==0 and #s.submissions==0,
        'a stale post-fight cover nomination also needs its original protected clearer')
end

do
    local s,bot,_,tower,_,consider,submit=fixture('routine','clear')
    local d,target,cast,motive,followUp=consider()
    assert(d>0 and motive=='前往守塔:tower_bot' and #s.submissions==0)
    submit(d,target,cast,motive,followUp)
    local p=assert(s.submissions[1], 'a submitted routine defense must transfer a bounded clear task')
    assert(p.lane==3 and p.building==tower and p.role=='clear' and p.source=='routine' and p.landing==target)
    assert(p.deadline==488.5, 'routine defense uses the existing nine-second actionable window')
end

do
    local s,bot,plan,_,_,consider,submit=fixture('post-fight','clear')
    plan.deadline=6;plan.primary.arrival=5
    local d,target,cast,motive,followUp=consider()
    assert(d>0)
    submit(d,target,cast,motive,followUp)
    local p=s.submissions[1]
    assert(math.abs(p.deadline-485.46667)<.00001 and p.firstActionEvidence.eta==5,
        'a timely source deadline below nine seconds keeps its original absolute end')
end

do
    local s,bot,_,tower,rear,consider,submit=fixture('planned','clear')
    bot._defend.waveClearRearTower=rear
    bot._defend.waveClearRally=5300
    bot._defend.nextWave={lane=3,tower=rear,expires=485.0}
    local d,target,cast,motive,followUp=consider()
    assert(d>0)
    submit(d,target,cast,motive,followUp)
    local p=s.submissions[1]
    assert(p.building==rear and p.deadline==485.0 and p.hold==5300 and p.staging==5300,
        'a matching following-wave assignment preserves its rear objective and absolute expiry')
end

for _,kind in ipairs({'post-fight','planned','routine'}) do
    local s,bot,plan,tower,_,consider=fixture(kind,'clear')
    if kind=='post-fight' then plan.deadline=4.51;plan.primary.arrival=4.5
    else tower.GetHealth=function() return 350 end end
    assert(consider()==0 and #s.orders==0 and #s.submissions==0 and bot.ohaLaneDefenseTP==nil,
        'a deadline at/before the first-action ETA is rejected before a scroll is submitted')
end

do
    local s,bot,_,_,_,consider,_,env=fixture('post-fight','clear')
    env.J.CommitDefenseTeleport=nil
    assert(consider()==0 and #s.orders==0 and bot.ohaLaneDefenseTP==nil,
        'an enabled handoff cannot submit a scroll without its unique task owner adapter')
end

for _,kind in ipairs({'post-fight','planned','routine'}) do
    local s,bot,plan,_,_,consider,submit,env=fixture(kind,'clear')
    env.J.Customize.TestDefenseTPHandoff=false
    plan.deadline=0
    env.J.GetOuterTowerThreat=function() error('disabled handoff reads no additional threat') end
    bot.GetAttackRange=function() error('disabled handoff reads no additional attack range') end
    bot.GetCurrentMovementSpeed=function() error('disabled handoff reads no additional movement speed') end
    local d,target,cast,motive,followUp=consider()
    assert(d>0 and #s.submissions==0)
    submit(d,target,cast,motive,followUp)
    assert(#s.orders==1 and #s.submissions==0 and bot.ohaLaneDefenseTP.lane==3,
        'the disabled pilot preserves the original scroll and compatibility receipt')
end

do
    local s,bot,_,_,_,consider,submit,env=fixture('planned','cover')
    env.J.Customize.TestDefenseTPHandoff=false
    local d,target,cast,motive,followUp=consider()
    assert(d>0)
    submit(d,target,cast,motive,followUp)
    assert(#s.orders==1 and #s.submissions==0 and bot.ohaLaneDefenseTP.lane==3,
        'the disabled pilot retains the original planned cover behavior')
end

for _,kind in ipairs({'return','home'}) do
    local s,bot,_,_,_,consider,submit,env=fixture(kind,'clear')
    if kind=='return' then bot.GetActiveMode=function() return 1 end
    else s.laning=false;s.full=true end
    local d,target,cast,motive,followUp=consider()
    assert(d>0 and (motive=='出去发育' or motive=='撤退:1'))
    submit(d,target,cast,motive,followUp)
    assert(#s.submissions==0 and bot.ohaLaneDefenseTP==nil,
        'ordinary lane returns and fountain trips do not acquire a defense task')
end
print('PASS: only actually submitted defense teleports acquire one bounded task with their original assignment')

do
    local s,b,_,_,_,consider,submit,e=fixture('post-fight','clear')
    e.Vector=function(x,y,z)return{x=x,y=y,z=z}end
    local point={x=5800,y=100,z=0}
    submit(1,point,'ground','ordinary-return',nil)
    local receipt=assert(b.ohaRecentTeleport)
    assert(#s.orders==1 and #s.submissions==0 and receipt.time==s.now and receipt.landing~=point
        and receipt.landing.x==5800,'only an actual accepted scroll records a copied friendly timing observation, without a defense task')
    e.X.SetUseItem=function()end
    submit(1,{x=5900,y=200},'ground','rejected',nil)
    assert(b.ohaRecentTeleport==receipt and #s.orders==1,'rejected item submission cannot publish a new timing observation')
end
