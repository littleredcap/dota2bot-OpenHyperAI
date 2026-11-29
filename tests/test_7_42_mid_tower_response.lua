local function yes() return true end
local function no() return false end
local f=assert(io.open('bots/FunLib/jmz_func.lua','rb'))
local src=f:read('*a'); f:close()
local function extract(a,b,env)
    local start=assert(src:find(a,1,true)); local stop=assert(src:find(b,start+1,true))
    return setfenv(assert(loadstring(src:sub(start,stop-1))),env)()
end
local function unit(x,hp,id)
    return {x=x,hp=hp,id=id, GetLocation=function(self) return self.x end,
        GetPlayerID=function(self) return self.id end, GetCurrentMovementSpeed=function() return 300 end,
        GetTeam=function() return 2 end, IsBot=yes, IsIllusion=no, IsInvulnerable=no, IsChanneling=no,
        HasModifier=no, WasRecentlyDamagedByAnyHero=no, GetAttackTarget=function(self) return self.target end,
        GetAttackRange=function(self) return self.range or 150 end}
end
local bot, ally, tower, foe = unit(-700,.86,1),unit(-840,.85,2),unit(0,1,8),unit(0,.72,11)
local danger, cover, attack, objective, incoming = false,true,true,true,{}
local towers, secondWave = {}, nil
foe.target=tower
bot._defend={waveClearLane=2,waveClearTower=tower}
bot.ohaOuterTowerHoldUntil=1001
local now, enemiesAlive, reinforcement, wave = 1000, 2, 24, {waveSize=0,eta=0}
local j={
    IsValidHero=function(u) return u and u~=tower end, GetHP=function(u) return u.hp end,
    IsSuspiciousIllusion=no, CanBeAttacked=yes, IsDefending=yes, IsDisabled=no, IsRetreating=no,
    IsValidBuilding=function(u) return objective and (u==tower or u and u.structure) end,
    GetAvailableFightAllies=function() return cover and 1 or 0 end,
    GetEnemiesNearLoc=function(point, radius) return point==0 and attack and {foe} or (danger and {foe,foe} or {}) end,
    IsInRange=function(a,b,n) return math.abs(a.x-b.x)<=n end,
    GetAlliesNearLoc=function() return {bot,ally} end, GetOuterTowerThreat=function(b) return b==tower and wave or secondWave end,
    GetNumOfAliveHeroes=function(enemy) return enemy and enemiesAlive or 4 end,
    AdjustLocationWithOffsetTowardsFountain=function(point, offset) return point-offset end,
    CanCommitToLaneTeleport=yes, GetPosition=function() return 2 end,
    GetEnemyReinforcementWindow=function() return reinforcement end,
    GetLocationToLocationDistance=function(a,b) return math.abs(a-b) end,
    VectorTowards=function(a,b,d) return a + (b >= a and d or -d) end,
    GetItem2=function() end, CanCastAbility=no, ShouldKeepLaningWave=no, IsInLaningPhase=no,
    GetLastSeenEnemiesNearLoc=function() return {} end,
    Utils={GetCachedVars=function() end, SetCachedVars=no},
}
local env=setmetatable({J=j, LANE_MID=2, TOWER_MID_3=23, BARRACKS_MID_MELEE=10,
    DotaTime=function() return now end, GetUnitToLocationDistance=function(a,x) return math.abs(a.x-x) end,
    GetTower=function(_,id) return towers[id] end, GetBarracks=function(_,id) return id==10 and tower or nil end,
    GetAncient=function() end, LANE_TOP=1, LANE_BOT=3,
    TOWER_TOP_1=11,TOWER_TOP_2=12,TOWER_TOP_3=13,TOWER_MID_1=21,TOWER_MID_2=22,
    TOWER_BOT_1=31,TOWER_BOT_2=32,TOWER_BOT_3=33,BARRACKS_MID_RANGED=20,
    BARRACKS_TOP_MELEE=30,BARRACKS_TOP_RANGED=34,BARRACKS_BOT_MELEE=35,BARRACKS_BOT_RANGED=36,
    GetIncomingTeleports=function() return incoming end, TOWER_BASE_1=40, TOWER_BASE_2=41,
    GetWaveClearScore=function(u) return u==bot and 400 or 220,1000,250 end}, {__index=_G})
extract('local function GetCoveredMidPokeTarget','function J.RunOuterTowerHold',env)
assert(j.GetMidDefensePokeTarget(bot,800)==foe,'a ranged defender at a protected point can hit a visible tower attacker')
assert(not j.GetMidDefensePokeTarget(bot,650),'never issue a poke that requires walking into range')
foe.range=610
assert(not j.GetMidDefensePokeTarget(bot,800),'avoid trading into enemy attack range')
foe.range=150
cover=false
assert(not j.GetMidDefensePokeTarget(bot,800),'do not poke without another available defender')
cover,danger=true,true
assert(not j.GetMidDefensePokeTarget(bot,800),'do not poke into a group already at the defender')
danger=false
do
    bot.IsRooted,bot.IsDisarmed=no,no
    bot.GetHealth=function() return 900 end
    env.GetUnitToUnitDistance=function(a,b) return math.abs(a.x-b.x) end
    env.IsLocationPassable,env.IsLocationVisible=yes,yes
    j.GetTeamFountain=function() return -7000 end
    j.GetVisibleThreatAt=function() return 150 end
    local target,step=j.GetMidDefensePokeTarget(bot,650,-700)
    assert(target==nil and step==-630,'close the small gap on our side without issuing a chasing attack')
    j.GetVisibleThreatAt=function() return 400 end
    target,step=j.GetMidDefensePokeTarget(bot,650,-700)
    assert(not target and not step,'an unaffordable step stays blocked')
    env.IsLocationPassable=no
    j.GetVisibleThreatAt=function() return 0 end
    target,step=j.GetMidDefensePokeTarget(bot,650,-700)
    assert(not target and not step,'never step through impassable terrain')
    env.IsLocationPassable=yes
end
do
    extract('function J.ShouldDisengageAtLostTower','function J.ShouldRetreatFromEnemyReinforcements',env)
    local foes, readiness, loss = j.GetEnemiesNearLoc,nil,false
    local other=unit(50,1,12)
    other.CanBeSeen,foe.CanBeSeen=yes,yes
    tower.IsNull=no
    tower.IsAlive=function() return not loss end
    bot.IsFacingLocation,j.IsMoving=yes,yes
    j.GetEnemiesNearLoc=function() return {foe,other} end
    j.GetLocalFightReadiness=function() return readiness end
    j.GetVisibleThreatAt=function() return 600 end
    j.recentlyBesiegedTowers={[tower]={seen=now,point=0}}
    assert(not j.ShouldDisengageAtLostTower(bot,now),'keep living tower protection')
    loss=true
    assert(j.ShouldDisengageAtLostTower(bot,now+1),'stop an unsupported advance through the newly lost tower')
    readiness=true
    assert(not j.ShouldDisengageAtLostTower(bot,now+1),'retain a supported counterattack')
    readiness=nil
    assert(not j.ShouldDisengageAtLostTower(bot,now+9) and not next(j.recentlyBesiegedTowers),'expire the siege')
    j.GetEnemiesNearLoc=foes
end
do
    local state, expiry = bot._defend, bot.ohaOuterTowerHoldUntil
    bot._defend, bot.ohaOuterTowerHoldUntil = {}, nil
    bot.ohaMidCover = {lane=2,tower=tower,cover=false,expires=now+1}
    assert(j.GetMidDefensePokeTarget(bot,800)==foe,
        'a live shared defense assignment can poke the tower attacker before the tower falls')
    bot.ohaMidCover.expires=now
    assert(not j.GetMidDefensePokeTarget(bot,800),'expired cover cannot authorize an attack')
    bot.ohaMidCover,bot._defend,bot.ohaOuterTowerHoldUntil=nil,state,expiry
end
env.LaneTeleportPolicy = dofile('bots/FunLib/lane_teleport_policy.lua')
extract('local function BuildDefenseLanePlan','local function GetOuterTowerHoldPoint',env)
local spare=unit(-1000,.90,3)
do
    local oldTowers,oldWave,oldBot,oldAlly=towers,wave,bot.x,ally.x
    towers={[env.TOWER_MID_3]=tower}
    wave={waveSize=0,count=0,score=0,towerHP=553/2500}
    tower.ohaSiegeWatch={lastHit=now-15}
    bot.x,ally.x=-450,-2000
    local watch=j.GetPostFightCoverage(2)
    assert(watch and watch.primary and watch.primary.hero==bot and watch.primary.onStation
        and not watch.needsBackup and not watch.primary.teleport,
        'during a gap between waves, keep one nearby safe clearer at the recently hit low T3')
    assert(j.CanTakePostFightTrip(spare,6500,true),'the watch releases the rest of the team')
    bot.x=-5000
    assert(not j.GetPostFightCoverage(2),'an empty wave cannot summon a distant clearer')
    bot.x=-450
    wave.towerHP=.8
    assert(not j.GetPostFightCoverage(2),'a healthy tower does not need a between-wave watch')
    wave.towerHP=553/2500
    tower.ohaSiegeWatch.lastHit=now-21
    assert(not j.GetPostFightCoverage(2),'an empty wave cannot renew the watch')
    towers,wave,bot.x,ally.x=oldTowers,oldWave,oldBot,oldAlly
    tower.ohaSiegeWatch,tower.ohaCoverOwner=nil,nil
end
do
    local savedWave,savedBot,savedAlly=wave,bot.x,ally.x
    towers[env.TOWER_MID_1]=tower
    tower.GetHealth=function() return 1200 end
    wave={waveSize=5,eta=0,count=3,underAttack=true,damageRate=40,clearAt=0}
    bot.x,ally.x=-5300,-5000
    j.CanCastAbility=yes
    j.GetHighGroundResponseTeleport=function() return -550 end
    local active=j.GetPostFightCoverage(2)
    assert(active.deadline==8 and active.primary and active.primary.teleport==-550 and active.backup,
        'a wave already hitting a healthy tower leaves time for a real teleport, cast and screen')
    local previousScore=env.GetWaveClearScore
    env.GetWaveClearScore=function(hero, travel, teleport)
        if hero==bot and teleport then return 0,0,0,math.huge end
        return previousScore(hero, travel)
    end
    local reassigned=j.GetPostFightCoverage(2)
    assert(reassigned.primary and reassigned.primary.hero==ally and reassigned.backup and reassigned.backup.hero==bot,
        'a clearer who cannot cast after the chosen TP may still cover an affordable replacement')
    env.GetWaveClearScore=previousScore
    j.ShouldKeepLaningWave=yes
    assert(not j.GetPostFightCoverage(2).primary,'do not assume a remote defender will abandon a protected lane wave')
    j.ShouldKeepLaningWave=no
    j.IsInLaningPhase=yes
    j.CanTakeLaneDefenseTeleport=function(_, lane, _, b, _, planned, _, observed)
        assert(lane == env.LANE_MID and b == tower and planned and observed == wave)
        return false
    end
    assert(not j.GetPostFightCoverage(2).primary, 'early shared defense cannot plan a scroll denied by lane travel policy')
    j.IsInLaningPhase=no
    local oldSeen=j.GetLastSeenEnemiesNearLoc
    j.GetLastSeenEnemiesNearLoc=function(point, radius) return point<=-5000 and radius==1600 and {foe.id} or {} end
    assert(not j.GetPostFightCoverage(2).primary,'do not plan a channel with recently seen enemies at the departure')
    j.GetLastSeenEnemiesNearLoc=oldSeen
    tower.GetHealth=function() return 60 end
    local dying=j.GetPostFightCoverage(2)
    assert(dying.deadline==2 and not dying.primary,'the same trip cannot save a tower about to fall')
    j.CanCastAbility=no
    towers[env.TOWER_MID_1]=nil
    wave,bot.x,ally.x=savedWave,savedBot,savedAlly
end
local guard, building, reach=j.GetExposedMidCover(2)
assert(guard==bot and building==tower and reach==1000, 'retain one nearby clearer when the window is safe')
assert(j.CanTakePostFightTrip(spare,6500,true), 'other heroes are not locked at base')
assert(not j.CanTakePostFightTrip(bot,6500,true), 'the incumbent may not cash out the defensive TP')

enemiesAlive, reinforcement, wave = 4, 1, {waveSize=3,eta=5,count=2}
local plan=j.GetPostFightCoverage(2)
assert(plan.deadline == 6 and plan.needsBackup and plan.backup.hero==ally,'react to the visible counterpush plus imminent reinforcements')
assert(not j.CanTakePostFightTrip(ally,6500,true),'the only backup cannot spend the escape route')
assert(j.CanTakePostFightTrip(spare,6500,true),'the remaining offense is allowed while both duties are covered')
ally.x=-4000
assert(not j.CanTakePostFightTrip(spare,6500,true),'do not leave when the backup could not return')
assert(j.CanTakePostFightTrip(spare,-1300,false),'nearby activity is permitted despite the narrow window')
ally.HasModifier=function(_,name) return name=='modifier_teleporting' end
incoming={{playerid=ally.id,location=-750,time_remaining=2.5}}
assert(j.GetPostFightCoverage(2).backup.hero==ally,'an actual inbound backup keeps its assignment')
assert(not j.CanTakePostFightTrip(spare,6500,true),'an inbound backup is not already at the line')
incoming={}
ally.HasModifier=no

reinforcement, enemiesAlive, wave = 24, 2, {waveSize=0,eta=0}
bot.x, ally.x = -1700, -3600
assert(not j.CanTakePostFightTrip(spare,6500,true),'ticket to arrive is not actual coverage')
ally.x=-760
assert(j.GetExposedMidCover(2)==ally,'handoff occurs after another clearer actually reaches the line')
assert(j.CanTakePostFightTrip(spare,6500,true),'reopen conversion after confirmed handoff')
wave={waveSize=1,eta=0,underAttack=true,count=0}
assert(j.GetPostFightCoverage(2).backup==nil,'a single unescorted creep does not recall the backup')
danger=true
assert(not j.GetExposedMidCover(2),'no assignment into an already overrun hold point')
danger=false
do
    local oldThreats = j.GetEnemiesNearLoc
    local oldWave = wave
    bot.x,ally.x=-1250,-750
    wave={waveSize=4,eta=0,underAttack=true,count=3,clearAt=-300}
    j.GetEnemiesNearLoc=function(point) return point==-750 and {foe,foe} or {} end
    local response=j.GetPostFightCoverage(2)
    assert(response.primary and response.primary.hero==bot and response.primary.onStation,
        'an unsafe rally must not dismiss a live clearer already in safe casting range')
    assert(not response.backup,'the unsafe rally does not recruit the other hero as a screen')
    bot.x=-1600
    assert(not j.GetPostFightCoverage(2).primary,'no unsafe advance when the actual wave is outside cast reach')
    wave,j.GetEnemiesNearLoc=oldWave,oldThreats
end
objective=false
assert(not j.GetExposedMidCover(2) and j.CanTakePostFightTrip(spare,6500,true),'release if no vulnerable objective remains')
print('PASS: shared post-fight cover protects the return budget, validates handoff, and preserves safe conversion')

do
    objective=true
    wave={waveSize=3,eta=5,count=2}
    local outer, rear = unit(5200,1,9), unit(3600,1,10)
    outer.structure,rear.structure=true,true
    outer.GetHealth=function() return 60 end
    rear.GetHealth=function() return 1000 end
    towers[env.TOWER_TOP_1],towers[env.TOWER_TOP_2]=outer,rear
    secondWave={waveSize=4,eta=0,count=3,underAttack=true,damageRate=40}
    bot.x, ally.x=-760,3050
    local plan=j.GetPostFightCoverage(2)
    assert(#plan.lanes==2 and plan.lanes[1].lane==env.LANE_TOP and plan.lanes[1].building==rear,
        'transfer a doomed outer front to the rear tower regardless of lane identity')
    assert(plan.lanes[1].primary.hero==ally and plan.lanes[2].primary.hero==bot,
        'two credible fronts recruit distinct clearers, never assign one hero twice')
end
print('PASS: generic simultaneous top and mid deadlines allocate two defenders and skip a doomed tower')

do
    local oldTowers, oldThreat = towers, j.GetOuterTowerThreat
    local top, bottom = unit(0,1,40), unit(3800,1,41)
    top.structure, bottom.structure = true,true
    towers = {[env.TOWER_TOP_2]=top, [env.TOWER_BOT_2]=bottom, [env.TOWER_MID_1]=tower}
    bot.x, ally.x = -475,3300
    local empty = {waveSize=0, eta=0, count=0, score=0}
    local topWave = {waveSize=2, eta=7, count=0, siege=true, clearAt=2750}
    local bottomWave = {waveSize=3, eta=4, count=3, clearAt=4300}
    j.GetOuterTowerThreat=function(b)
        if b==top then return topWave end
        if b==bottom then return bottomWave end
        return empty
    end
    local plan=j.GetPostFightCoverage(2)
    assert(plan.lane==env.LANE_BOT and plan.primary.hero==ally, 'an escorted push gets first choice')
    assert(plan.lanes[2].primary.hero==bot and not plan.lanes[2].primary.onStation,
        'a defender behind a tower cannot yet reach the distant wave')
    topWave=empty
    plan=j.GetPostFightCoverage(2)
    assert(#plan.lanes==1 and plan.lane==env.LANE_BOT, 'release the quiet lane while the real push continues')
    j.GetOuterTowerThreat, towers=oldThreat, oldTowers
end

do
    local outer = unit(3000,0.60,9)
    outer.structure = true
    outer.GetHealth = function() return 600 end
    towers = {[env.TOWER_TOP_1]=outer}
    secondWave={waveSize=4,eta=0,count=3,underAttack=true,damageRate=100}
    wave={waveSize=3,eta=5,count=2}
    local heroes = j.GetAlliesNearLoc
    j.GetAlliesNearLoc = function() return {bot} end
    bot.x = 0
    local plan = j.GetPostFightCoverage(2)
    assert(plan.lanes[1].lane==env.LANE_TOP and not plan.lanes[1].primary
        and plan.lanes[2].primary.hero==bot, 'a missed deadline must not block another reachable lane')
    bot.x = 2400
    plan = j.GetPostFightCoverage(2)
    assert(plan.lanes[1].primary.hero==bot and not plan.lanes[2].primary,
        'the highest-priority lane still takes the only clearer if on time')
    j.GetAlliesNearLoc = heroes
end
print('PASS: an impossible first response does not steal a timely second-lane defender')

-- Early outer-lane catch-up only activates on a visible, meaningful wave
-- when no healthy defender can receive it. It never pulls from a live source wave.
do
    local oldNow,oldTowers,oldWave,oldX,oldOther=now,towers,wave,bot.x,ally.x
    local oldNear,oldPressure,oldSafe,oldSource = j.GetAlliesNearLoc,j.GetOuterTowerThreat,j.CanCommitToLaneTeleport,j.ShouldKeepLaningWave
    local oldVisible, oldBarracks = env.IsLocationVisible, env.GetBarracks
    now,towers=420,{[env.TOWER_BOT_1]=tower}
    env.GetBarracks=function() return nil end
    bot.x,ally.x=-1700,-3400
    wave={waveSize=3,eta=7,count=0,clearAt=190}
    j.GetOuterTowerThreat=function() return wave end
    j.GetAlliesNearLoc=function(point,r)
        local found={}
        for _,a in ipairs({bot,ally}) do if math.abs(a.x-point)<=r then found[#found+1]=a end end
        return found
    end
    env.IsLocationVisible=yes
    local function side()
        local result=j.GetPostFightCoverage(2)
        for _,x in ipairs(result and result.lanes or {}) do if x.lane==env.LANE_BOT then return x end end
    end
    local first=side()
    assert(first and first.primary and first.primary.hero==bot and not first.backup and not first.primary.teleport,
        'reserve one safe clearer before the uncovered early side wave hits')
    assert(first.primary.arrival <= wave.eta, 'first damage, not feet at the hold point, must beat wave arrival')
    assert(j.CanTakePostFightTrip(ally,ally.x,false), 'a speculative early catch leaves other heroes alone')
    bot.x=-1350; now=421; wave.eta=6
    assert(side() and side().primary.hero==bot, 'continue the same assignment when its defender crosses the presence radius')
    bot.x=-1700
    j.ShouldKeepLaningWave=function(hero) return hero==bot end
    assert(not (side() and side().primary), 'do not leave an active source wave for a speculative side assignment')
    j.ShouldKeepLaningWave=oldSource
    j.CanCommitToLaneTeleport=no
    assert(not (side() and side().primary), 'do not enter an unsafe route')
    j.CanCommitToLaneTeleport=oldSafe
    bot.x=-3200
    assert(not (side() and side().primary), 'a late walking clearer must not claim the wave')
    bot.x,ally.x=-1700,-950
    assert(not side(), 'leave a healthy nearby defender in charge')
    ally.x=-3400
    env.IsLocationVisible=no
    assert(not side(), 'fog cannot trigger a preemptive assignment')
    env.IsLocationVisible=yes
    wave.waveSize=2
    assert(not side(), 'do not rotate for an ordinary two-creep wave')
    wave.waveSize=3
    local urgent=unit(50,1,88)
    urgent.structure=true
    towers[env.TOWER_MID_1]=urgent
    j.GetOuterTowerThreat=function(b) return b==urgent and {waveSize=3,count=2,eta=5,clearAt=150} or wave end
    assert(not side(), 'an actual tower defense, including its backup, outranks a speculative catch')
    towers[env.TOWER_MID_1]=nil
    j.GetOuterTowerThreat=function() return wave end
    now=650
    assert(not side(), 'the new case is limited to the early lane period')
    now,towers,wave,bot.x,ally.x=oldNow,oldTowers,oldWave,oldX,oldOther
    j.GetAlliesNearLoc,j.GetOuterTowerThreat,j.CanCommitToLaneTeleport,j.ShouldKeepLaningWave=oldNear,oldPressure,oldSafe,oldSource
    env.IsLocationVisible,env.GetBarracks=oldVisible,oldBarracks
end
print('PASS: only a timely safe local clearer catches the otherwise unattended early side wave')

do
    objective=true
    wave={waveSize=3,eta=2,count=2,clearAt=1200}
    towers={}
    bot.x,ally.x=-750,-1050
    local previous=env.GetWaveClearScore
    local oldThreat=j.GetOuterTowerThreat
    j.GetOuterTowerThreat=function() return wave end
    env.GetWaveClearScore=function(u)
        if u==bot then return 1600,1000,300,5 end
        return 450,2350,200,0.5
    end
    reinforcement,enemiesAlive=12,3
    assert(j.GetExposedMidCover(2)==ally,'arriving early is insufficient if the cast misses the deadline')
    env.GetWaveClearScore=previous
    j.GetOuterTowerThreat=oldThreat
end


do
    objective=true
    enemiesAlive,reinforcement,wave=4,6,{waveSize=3,eta=5,count=2}
    towers={}
    bot.x,ally.x=-750,-840
    local clear=env.GetWaveClearScore
    env.GetWaveClearScore=function(hero, travel)
        if hero==ally then return 0,0,0 end
        return clear(hero, travel)
    end
    local plan=j.GetPostFightCoverage(2)
    assert(plan.primary.hero==bot and plan.backup.hero==ally,
        'a nearby screen counts even when it cannot clear the wave')
    ally.x=-3900
    plan=j.GetPostFightCoverage(2)
    assert(not plan.backup, 'a screen that cannot arrive does not grant coverage')
    spare.x=4000
    env.IsLocationVisible,env.IsLocationPassable=yes,yes
    assert(j.CanTakePostFightTrip(spare,4100,false,true), 'a distant unassigned bot can take safe nearby resources')
    assert(not j.CanTakePostFightTrip(spare,4100,false), 'normal rotations still need coverage')
    assert(not j.CanTakePostFightTrip(spare,4100,true,true), 'this exception does not spend a teleport')
    assert(not j.CanTakePostFightTrip(spare,4850,false,true), 'this exception cannot justify a distant route')
    assert(not j.CanTakePostFightTrip(bot,4100,false,true), 'a primary defender cannot use the exception')
    spare.x=900
    assert(not j.CanTakePostFightTrip(spare,1550,false,true),
        'an unassigned bot still capable of covering uses the normal local budget')
    spare.x=4000
    env.IsLocationVisible=no
    assert(not j.CanTakePostFightTrip(spare,4100,false,true), 'no new farming order into fog')
    env.IsLocationVisible=yes
    j.CanCommitToLaneTeleport=function(_,point) return point~=4050 end
    assert(not j.CanTakePostFightTrip(spare,4100,false,true), 'reject an unsafe midpoint')
    j.CanCommitToLaneTeleport=yes
    env.GetWaveClearScore=clear
end
print('PASS: time shared screens separately; only distant unassigned heroes may walk to short safe resources')

do
    local function v(x) return {x=x,y=0} end
    local function u(x,id,wealth)
        local hero=unit(x,.9,id)
        hero.GetLocation=function(self) return v(self.x) end
        hero.GetNetWorth=function() return wealth end
        return hero
    end
    local strong, recovering, injured=u(1300,1,10500),u(1450,2,4500),u(4650,3,9500)
    injured.hp=.35
    local function c(x)
        return {CanBeSeen=yes,GetLocation=function() return v(x) end,
            GetUnitName=function() return 'npc_dota_creep_enemy_ranged' end}
    end
    local roster={strong,recovering,injured}
    j.IsInLaningPhase, j.IsGoingOnSomeone, j.IsDoingRoshan, j.IsDoingTormentor=no,no,no,no
    j.IsInAllyArea,j.IsCore,j.IsValid=yes,yes,yes
    j.GetAlliesNearLoc=function() return roster end
    j.GetEnemiesNearLoc,j.GetLastSeenEnemiesNearLoc=function() return {} end,function() return {} end
    j.GetPostFightDuty=function() return nil end
    j.CanTakePostFightTrip=yes
    j.GetLocationToLocationDistance=function(a,b) return math.abs(a.x-b.x) end
    j.VectorTowards=function(a,b,d) return v(a.x+(b.x>=a.x and d or -d)) end
    env.GetUnitToLocationDistance=function(a,p) return math.abs(a.x-p.x) end
    env.GetUnitList=function() return {c(1700),c(1730),c(1760),c(3900),c(3925)} end
    assert(j.GetScheduledFarmWaveOwner(strong,v(1700))==recovering.id,'prefer the recovering but still timely core')
    assert(j.GetScheduledFarmWaveOwner(recovering,v(3900))==strong.id,'assign the other wave to a distinct healthy core')
    j.GetPostFightDuty=function(hero) return hero==recovering and 'clear' or nil end
    assert(j.GetScheduledFarmWaveOwner(strong,v(1700))==strong.id,'defensive coverage outranks a farm grant')
end
print('PASS: opponent-neutral resource assignments prefer timely recovering cores without double claims')
