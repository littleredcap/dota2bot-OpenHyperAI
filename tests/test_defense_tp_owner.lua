local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close()
    return (s:gsub('\r\n','\n'))
end
local source=read('bots/FunLib/jmz_func.lua')
local laneSource=read('bots/mode_laning_generic.lua')
local function between(text,first,last)
    local a=assert(text:find(first,1,true),first)
    local z=assert(text:find(last,a+#first,true),last)
    return text:sub(a,z-1)
end
local function vec(x,y,z)return {x=x,y=y,z=z or 0} end
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function fixture()
    local s={now=479.5,valid=true,apiReads=0,logs={},planReads=0}
    local tower={location=vec(4620,-6378),valid=true}
    function tower:GetLocation() return self.location end
    function tower:GetHealth() return 1200 end
    function tower:GetUnitName() assert(s.valid,'invalid building must not be read by release tracing');return 'npc_dota_goodguys_tower1_bot' end
    local function actor(id,location)
        local b={id=id,location=location,alive=true,hp=.8,attackAt=0,score=1000}
        function b:GetPlayerID()return self.id end
        function b:GetUnitName()return 'npc_dota_hero_dragon_knight' end
        function b:GetTeam()return 2 end
        function b:GetLocation()return self.location end
        function b:IsAlive()return self.alive end
        function b:IsHero()return true end
        function b:IsBot()return true end
        function b:IsIllusion()return false end
        function b:IsInvulnerable()return false end
        function b:IsUsingAbility()return false end
        function b:IsCastingAbility()return false end
        function b:IsChanneling()return self.teleporting==true end
        function b:HasModifier(name)return name=='modifier_teleporting' and self.teleporting==true end
        function b:GetLastAttackTime()return self.attackAt end
        function b:GetActiveMode()return self.retreat and 4 or 13 end
        function b:GetCurrentActionType()return 1 end
        function b:GetAttackTarget()return nil end
        function b:GetAttackRange()return 650 end
        function b:GetActiveModeDesire()return self.retreat and 1 or .8 end
        function b:GetCurrentMovementSpeed()return 300 end
        function b:WasRecentlyDamagedByAnyHero()return false end
        function b:DistanceFromFountain()return 7000 end
        return b
    end
    local bot=actor(4,vec(-7431,1642))
    s.actors={bot}
    s.sight={waveSize=4,count=2,eta=0,underAttack=true,damageRate=100}
    local J={Customize={TestDefenseTPHandoff=true,TraceEngineDispatch=true},Utils={}}
    J.IsValidHero=function(b)return b~=nil and b.alive~=false end
    J.IsValid=function(b)return b~=nil end
    J.IsValidBuilding=function(b)return s.valid and b~=nil and b.valid~=false end
    J.GetOuterTowerThreat=function()s.apiReads=s.apiReads+1;return s.sight end
    J.GetHP=function(b)return b.hp end
    J.IsRetreating=function(b)return b.retreat==true end
    J.GetNativeChaseScreenLease=function()if s.nativeLeaseValid then return {active=true} end end
    J.GetPostFightCoverage=function()s.planReads=s.planReads+1;return s.coverage end
    J.GetLocationToLocationDistance=distance
    J.CanNotUseAction=function()return false end
    J.ObserveSideLaneCreepDrag=function()end
    local env=setmetatable({J=J,DotaTime=function()return s.now end,Vector=vec,
        GetScriptDirectory=function()return 'bots' end,
        GetUnitToLocationDistance=function(b,p)return distance(b.location,p) end,
        require=function(name)
            if name:find('defense_tp_handoff',1,true) then return dofile('bots/FunLib/defense_tp_handoff.lua') end
            if name:find('engine_probe',1,true) then return {Emit=function(...)s.logs[#s.logs+1]={...}end} end
            error(name)
        end},{__index=_G})
    local chunk=between(source,'local function TraceDefenseTeleportTask(',
        '-- When the shared plan has filled the roles')
    setfenv(assert(loadstring(chunk)),env)()
    local function commit(role,primary,overrides)
        local p={lane=3,building=tower,role=role or 'clear',landing=tower.location,
            deadline=s.now+12,reach=650,hold=vec(4070,-6378),primary=primary,
            source=primary and 'post-fight' or 'planned',firstActionEvidence={eta=4.5,evaluatedAt=s.now}}
        for k,v in pairs(overrides or {}) do p[k]=v end
        assert(J.CommitDefenseTeleport(bot,p))
        return assert(bot.ohaDefenseTPTask)
    end
    J.GetNumOfAliveHeroes=function()return 5 end
    J.GetEnemyReinforcementWindow=function()return 8 end
    J.AdjustLocationWithOffsetTowardsFountain=function(v,amount)return vec(v.x-amount,v.y,v.z) end
    J.GetEnemiesNearLoc=function()return {} end
    J.GetLastSeenEnemiesNearLoc=function()return {} end
    J.GetAlliesNearLoc=function()return s.actors end
    J.IsDisabled=function()return false end
    J.CanCommitToLaneTeleport=function()return true end
    J.GetItem2=function()return nil end
    J.CanCastAbility=function()return false end
    J.IsInLaningPhase=function()return false end
    J.GetPosition=function()return 3 end
    J.VectorTowards=function(a,b,length)
        local d=distance(a,b)
        if d==0 then return a end
        return vec(a.x+(b.x-a.x)*length/d,a.y+(b.y-a.y)*length/d)
    end
    J.Utils.SetCachedVars=function(_,value)s.cached=value end
    env.GetTower=function()return nil end
    env.GetIncomingTeleports=function()return {} end
    env.TOWER_BASE_1=1;env.TOWER_BASE_2=2;env.LANE_MID=2
    env.GetWaveClearScore=function(b)return b.score,650,100,.35 end
    env.LaneTeleportPolicy=dofile('bots/FunLib/lane_teleport_policy.lua')
    env.BuildDefenseLanePlan=setfenv(assert(loadstring(between(source,
        'local function BuildDefenseLanePlan(', 'function J.GetPostFightCoverage(')
        ..'return BuildDefenseLanePlan')),env)()
    local tail=between(source,'\tlocal lanes, claimed = {}, {}',
        '-- Compatibility for consumers that only need the primary wave-clear role.')
    s.build=setfenv(assert(loadstring('return function(team,demands,now)\n'
        ..'local key="owner-test"\nlocal function holdBetweenWaves()return nil end\n'..tail)),env)()
    env.bot=bot;env.botName='npc_dota_hero_dragon_knight';env.BOT_MODE_DESIRE_NONE=0
    env.PickOneAnnouncer=function()end;env.AnnounceMessages=function()end
    env.IsInvulnerableOutsideFountain=function()return false end
    s.laneDesire=setfenv(assert(loadstring(between(laneSource,'function GetDesire()',
        '\tlocal cfg = J.Customize')..'return "normal-lane" end\nreturn GetDesire')),env)()
    s.laneThink=setfenv(assert(loadstring(between(laneSource,'local function ThinkLane()',
        '\tif J.Customize and J.Customize.TestSideRecoveryTransit then')
        ..'return "normal-lane-think" end\nreturn ThinkLane')),env)()
    return s,bot,tower,J,env,commit,actor
end

-- The old first failure was a planned cover with no saved primary: it acquired
-- a task and then sticky cancelOnLand released it despite a real under-attack
-- tower. Production now rejects that incomplete role before acquiring a task.
do
    local s,b,tower,J,env,commit=fixture()
    local ok=J.CommitDefenseTeleport(b,{lane=3,building=tower,role='cover',landing=tower.location,
        deadline=490,source='planned'})
    assert(not ok and b.ohaDefenseTPTask==nil,
        'a cover proposal without a real protected clearer must fail before owning a task')
end

-- R176 DK: 7:59.50 submission, observed channel, 8:02.67 actual arrival.
-- No current shared-plan nomination exists at any point in this replay input.
do
    local s,b,tower,J,env,commit,actor=fixture()
    local primary={hero=actor(2,vec(5200,-6100)),reach=650}
    local task=commit('cover',primary,{deadline=486.7032842})
    s.now=479.7;b.teleporting=true
    assert(J.GetPostFightDuty(b)=='cover' and task.phase=='inflight')
    s.now=481
    assert(J.GetPostFightDuty(b)=='cover' and s.planReads==0)
    s.now=482.67;b.teleporting=false;b.location=vec(4620,-6378)
    local role,plan=J.GetPostFightDuty(b)
    assert(role=='cover' and task.phase=='arrived' and plan.defenseTPTaskId==task.id)
    assert(s.laneDesire()==0 and s.laneThink()==nil,
        'both real Lane entries must yield after the defense TP lands')
    assert(task.firstReleaseAt==nil and task.firstEffectiveAt==nil,
        'arrival and a blocked Lane move are not first effective defense')
    b.attackAt=483;s.now=483
    assert(J.GetDefenseTeleportDuty(b)=='cover' and task.firstReleaseAt==483)
    assert(task.firstEffectiveAt==nil,'an attack release is not an impact or a successful defense')
end

-- R176 SS: 8:35.63 submission -> 8:38.70 arrival -> 8:41.87 Lane attempts
-- its old home-lane return. The actual submitted clear role remains the owner.
do
    local s,b,tower,J,env,commit=fixture()
    s.now=515.63;tower.location=vec(-6344,1616);b.location=vec(5353,-5637)
    local task=commit('clear',nil,{lane=1,deadline=525,landing=tower.location})
    s.now=515.8;b.teleporting=true
    assert(J.GetDefenseTeleportDuty(b)=='clear')
    s.now=518.7;b.teleporting=false;b.location=vec(-6345,1616)
    assert(J.GetDefenseTeleportDuty(b)=='clear' and task.phase=='arrived')
    s.now=521.87
    assert(s.laneDesire()==0 and s.laneThink()==nil and b.ohaDefenseTPTask==task)
end

for _,cause in ipairs({'empty','unsafe','expired','dead','invalid-building','urgent-retreat'}) do
    local s,b,tower,J,env,commit=fixture()
    local task=commit()
    s.now=479.7;b.teleporting=true;J.GetDefenseTeleportDuty(b)
    s.now=482.67;b.teleporting=false;b.location=vec(4620,-6378)
    assert(J.GetDefenseTeleportDuty(b)=='clear')
    b.ohaMidCover={defenseTPTaskId=task.id,tower=tower,expires=490}
    s.now=483
    if cause=='empty' then s.sight={waveSize=0,count=0,eta=math.huge}
    elseif cause=='unsafe' then b.hp=.49
    elseif cause=='expired' then s.now=task.deadline
    elseif cause=='dead' then b.alive=false
    elseif cause=='invalid-building' then s.valid=false
    else b.retreat=true end
    assert(J.GetDefenseTeleportDuty(b)==nil and b.ohaDefenseTPTask==nil and b.ohaMidCover==nil,
        cause..' must release task and same-task cached guard in this call')
    assert(task.phase=='released')
    if cause=='empty' or cause=='expired' or cause=='invalid-building' then
        assert(s.laneDesire()=='normal-lane' and s.laneThink()=='normal-lane-think',
            'released defense must not keep suppressing Lane')
    end
end

do
    local s,b,tower,J,env,commit=fixture()
    local task=commit()
    b.ohaMidCover={defenseTPTaskId='a-different-task'}
    s.now=479.8;b.hp=.1
    assert(J.GetDefenseTeleportDuty(b)==nil and b.ohaMidCover.defenseTPTaskId=='a-different-task',
        'releasing one task cannot clear an unrelated cached guard')
end

-- The disabled adapter reads no engine inputs, even when stale task/guard
-- locals remain. Production can roll back without invoking new threat APIs.
do
    local s,b,tower,J,env,commit=fixture()
    local task=commit()
    b.ohaMidCover={defenseTPTaskId=task.id}
    J.Customize.TestDefenseTPHandoff=false
    local before=s.apiReads
    env.DotaTime=function()error('disabled adapter must not read game time')end
    env.GetUnitToLocationDistance=function()error('disabled adapter must not read distance')end
    b.GetLastAttackTime=function()error('disabled adapter must not read attack state')end
    J.GetOuterTowerThreat=function()error('disabled adapter must not read demand')end
    assert(not J.CommitDefenseTeleport(b,{}))
    assert(J.GetDefenseTeleportDuty(b)==nil and b.ohaDefenseTPTask==nil and b.ohaMidCover==nil)
    assert(s.apiReads==before)
end

do
    local s,b,tower,J,env,commit=fixture()
    local task=commit()
    s.now=479.7;b.teleporting=true;J.GetDefenseTeleportDuty(b)
    s.now=482.67;b.teleporting=false;b.location=vec(4620,-6378)
    b.ohaMidCover={defenseTPTaskId=task.id}
    b.ohaNativeChaseLease={};s.nativeLeaseValid=true
    assert(J.GetDefenseTeleportDuty(b)==nil and task.releaseReason=='higher-priority-retreat'
        and b.ohaMidCover==nil, 'a real native chase safety lease must release defense ownership')
end

do
    local s,b,tower,J,env,commit=fixture()
    local task=commit()
    s.now=479.7;b.teleporting=true;J.GetDefenseTeleportDuty(b)
    s.now=482.67;b.teleporting=false;b.location=vec(4620,-6378)
    J.GetChronosphereAvoidanceLocation=function()return nil end
    J.GetShrapnelEscapeLocation=function()return nil end
    J.GetStalledWatcherExit=function()error('ordinary watcher cannot plan over the submitted defense')end
    b.Action_MoveToLocation=function()error('ordinary watcher cannot move over the submitted defense')end
    env.watcherExitLocation=vec(-5000,2000);b.ohaWatcherRecoveryUntil=490
    env.Customize=J.Customize;env.BOT_MODE_DESIRE_ABSOLUTE=1
    local roam=read('bots/mode_roam_generic.lua')
    local desire=setfenv(assert(loadstring(between(roam,'function GetDesireHelper()',
        '\ttrySeduce = false')..'return "normal-roam" end\nreturn GetDesireHelper')),env)()
    local think=setfenv(assert(loadstring(between(roam,'function Think()',
        '    if J.CanNotUseAction(bot) then return end')
        ..'return "normal-roam-think" end\nreturn Think')),env)()
    assert(desire()==0 and think()==nil and b.ohaDefenseTPTask==task,
        'ordinary watcher cannot outbid or dispatch before the committed defense owner')
end

-- Both distant heroes really submit to the same building. The protected
-- clearer's short submitted grace and then its actual channel establish
-- inbound cover need; the old unconditional 2000-distance gate fails here.
do
    local s,b,tower,J,env,commit,actor=fixture()
    local clear=commit('clear')
    local cover=actor(5,vec(-7400,1600))
    assert(distance(b.location,tower.location)>2000)
    assert(J.CommitDefenseTeleport(cover,{lane=3,building=tower,role='cover',landing=tower.location,
        deadline=491.5,reach=650,source='post-fight',primary={hero=b,reach=650},
        firstActionEvidence={eta=4.5,evaluatedAt=479.5}}))
    local coverTask=cover.ohaDefenseTPTask
    s.now=479.6
    assert(J.GetDefenseTeleportDuty(cover)=='cover' and coverTask.phase=='submitted',
        'a real matching clear submission in its one-second grace establishes inbound cover')
    s.now=479.7;b.teleporting=true;cover.teleporting=true
    assert(J.GetDefenseTeleportDuty(b)=='clear' and J.GetDefenseTeleportDuty(cover)=='cover')
    assert(clear.phase=='inflight' and coverTask.phase=='inflight' and not coverTask.cancelOnLand,
        'matching actual channels must preserve distant clear and cover together')
    s.now=482.67;b.teleporting=false;cover.teleporting=false
    b.location=vec(4620,-6378);cover.location=vec(4900,-6378)
    assert(J.GetDefenseTeleportDuty(b)=='clear' and J.GetDefenseTeleportDuty(cover)=='cover')
    assert(clear.phase=='arrived' and coverTask.phase=='arrived' and not coverTask.cancelOnLand,
        'synchronous actual landing must not complete cover from an earlier false empty-target verdict')
end

for _,cause in ipairs({'no-task','expired','not-started'}) do
    local s,b,tower,J,env,commit,actor=fixture()
    if cause~='no-task' then commit('clear',nil,{deadline=cause=='expired' and 480.5 or 491.5}) end
    s.now=481
    b.teleporting=cause=='expired' -- An active modifier cannot revive an expired task.
    local cover=actor(5,vec(-7400,1600))
    assert(J.CommitDefenseTeleport(cover,{lane=3,building=tower,role='cover',landing=tower.location,
        deadline=493,reach=650,source='post-fight',primary={hero=b,reach=650},
        firstActionEvidence={eta=4.5,evaluatedAt=481}}))
    cover.teleporting=true
    local coverTask=cover.ohaDefenseTPTask
    assert(J.GetDefenseTeleportDuty(cover)=='cover' and coverTask.cancelOnLand==true,
        cause..' distant primary must not establish inbound cover need; only the active cover channel is protected')
    s.now=484.2;cover.teleporting=false;cover.location=vec(4620,-6378)
    assert(J.GetDefenseTeleportDuty(cover)==nil and coverTask.releaseReason=='no-longer-needed',
        cause..' cannot protect an empty/uncovered duty after landing')
end

local function twoOwners()
    local s,b,tower,J,env,commit,actor=fixture()
    local clear=commit('clear')
    s.now=479.7;b.teleporting=true
    J.GetDefenseTeleportDuty(b)
    s.now=482.67;b.teleporting=false;b.location=vec(4620,-6378)
    assert(J.GetDefenseTeleportDuty(b)=='clear')
    -- The protected clearer is actually near this tower before cover starts.
    -- This is the production cover eligibility contract, not a future arrival.
    s.now=482.7
    local cover=actor(5,vec(-7400,1600))
    assert(J.CommitDefenseTeleport(cover,{lane=3,building=tower,role='cover',landing=tower.location,
        deadline=491.5,reach=650,hold=vec(4070,-6378),source='post-fight',
        primary={hero=b,reach=650},firstActionEvidence={eta=4.5,evaluatedAt=482.7}}))
    s.now=482.9;cover.teleporting=true
    J.GetDefenseTeleportDuty(b);J.GetDefenseTeleportDuty(cover)
    s.now=485.9;cover.teleporting=false;cover.location=vec(4900,-6378)
    assert(J.GetDefenseTeleportDuty(b)=='clear' and J.GetDefenseTeleportDuty(cover)=='cover')
    local faster=actor(6,vec(4070,-6378));faster.score=100000
    local best=actor(7,vec(4070,-6378));best.score=200000
    s.actors={b,cover,faster,best}
    return s,b,tower,J,env,cover,faster,best,actor
end

do
    local s,b,tower,J,env,cover=twoOwners()
    local plan=s.build(2,{{lane=3,building=tower,sight=s.sight,value=100}},s.now)
    assert(plan.primary.hero==b and plan.backup.hero==cover,
        'same-front higher-score clearers and faster covers cannot replace submitted roles and recruit a third defender')
    assert(plan.primary.id~=plan.backup.id)
end

do
    local s,b,tower,J,env,cover,faster,best,actor=twoOwners()
    local other={location=vec(-6300,1600),valid=true,
        GetLocation=function(self)return self.location end,GetHealth=function()return 1200 end,
        GetUnitName=function()return 'npc_dota_goodguys_tower1_top' end}
    faster.location=vec(-6850,1600);best.location=vec(-6850,1600)
    local plan=s.build(2,{{lane=1,building=other,sight=s.sight,value=200},
        {lane=3,building=tower,sight=s.sight,value=100}},s.now)
    local top,bottom=plan.lanes[1],plan.lanes[2]
    assert(top.primary and top.primary.hero~=b and top.primary.hero~=cover,
        'a higher-priority other front cannot claim either submitted role')
    assert(not top.backup or top.backup.hero~=b and top.backup.hero~=cover)
    assert(bottom.primary.hero==b and bottom.backup.hero==cover)
end

print('PASS: real defense TP adapter, Lane entries and shared-role reservation preserve one submitted owner, release safely and avoid duplicate defenders')
