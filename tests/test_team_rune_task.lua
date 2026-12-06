-- Real team resolver/executor in independent hero VMs and observed action API.
-- The fixture supplies public map/body inputs, not fictional task receipts.
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function no()return false end
local function fixture()
    local function vector(x,y,z)return {x=x,y=y or 0,z=z or 0}end
    local s={now=-60,control=false,spots={[-1]=-2400,[0]=2400,[1]=-1000,[2]=1000},status={[-1]=0,[0]=0,[1]=0,[2]=0}}
    local heroes={}
    for i,x in ipairs({-1800,-1200,-600,-800,-2200})do
        local h={id=i-1,x=x,role=i,mode=1,action=1,hp=1,mp=1,orders={}}
        heroes[i]=h
        h.GetPlayerID=function()return h.id end
        h.GetLocation=function()return vector(h.x)end
        h.GetTeam=function()return 2 end
        h.GetAssignedLane=function()return h.role==2 and 2 or (h.role==3 or h.role==4) and 1 or 3 end
        h.IsBot=function()return not h.human end
        h.IsAlive=function()return not h.dead end
        h.GetHealth=function()return h.hp*1000 end
        h.GetCurrentMovementSpeed=function()return h.speed or 300 end
        h.GetActiveMode=function()return h.mode end
        h.GetActiveModeDesire=function()return h.desire or .86 end
        h.GetCurrentActionType=function()return h.action end
        h.GetAttackTarget=function()return h.target end
        h.GetAttackRange=function()return 600 end
        h.GetNearbyLaneCreeps=function()return h.creeps or {} end
        h.GetMostRecentPing=function()return h.ping end
        h.NumQueuedActions=function()return h.queued or 0 end
        h.IsChanneling=function()return h.channel end
        h.IsUsingAbility=function()return h.using end
        h.IsCastingAbility=function()return h.casting end
        h.IsRooted=function()return h.root end
        h.IsStunned=function()return h.stun end
        h.DistanceFromFountain=function()return h.fountain or 5000 end
        h.HasModifier=function(_,name)return h.teleport and name=='modifier_teleporting'
            or h.aura and name=='modifier_fountain_aura_buff'
            or h.rupture and name=='modifier_bloodseeker_rupture' or false end
        h.WasRecentlyDamagedByAnyHero=function()return h.hurt end
        h.Action_MoveToLocation=function(_,p)h.orders[#h.orders+1]={'move',p};h.action=2 end
        h.Action_PickUpRune=function(_,p)h.orders[#h.orders+1]={'pick',p};h.action=4 end
        h.Action_ClearActions=function()h.orders[#h.orders+1]={'clear'};h.action=1 end
    end
    local j={Customize={UnifiedSideLaneController=true},GetHP=function(h)return h.hp end,GetMP=function(h)return h.mp end,
        IsValidHero=function(h)return h and h:IsAlive() end,IsValid=function(h)return h~=nil end,
        IsCore=function(h)return h.role<=3 end,IsRetreating=function(h)return h.retreat end,
        IsGoingOnSomeone=function(h)return h.fight end,IsDoingRoshan=no,IsDoingTormentor=no,IsDefending=no,
        IsInLaningPhase=function()return s.now<1200 end,CanLeaveLane=function(h)return not h.stay end,
        HasPendingLaningLastHit=function(h)return h.pending end,
        IsFinishingLaningAttack=function(h)return h.windup end,GetLanePartner=function(h)return h.partner end,
        IsAttacking=function(h)return h.windup end,GetAttackRangeToTarget=function()return 600 end,
        GetDefenseTeleportDuty=function(h)return h.defense end,
        CanTakePostFightTrip=function()return not s.macro end,
        Utils={IsTeamPushingSecondTierOrHighGround=function()return s.push end},
        GetEnemiesNearLoc=function(p,r)return s.enemy and math.abs(s.enemy.x-p.x)<r and {s.enemy} or {} end,
        GetLastSeenEnemiesNearLoc=function(p)return s.threat==p.x and {9} or {} end,
        GetVisibleThreatAt=function()return s.damage or 0,s.control end,
        GetSideSupportNonHeroDamage=function()return s.nonhero or 0 end,
        GetCreepAttackProjectileWillRealDamage=function()return s.projectile or 0 end,
        GetLaneOngoingEffectCoverage=function(h)return {kind=h.effects or 'none',observedAt=s.now,evaluated=true}end,
        AllowsLaneResourceEffectAdmission=function(c,t)return c.observedAt==t and (c.kind=='none'or c.kind=='friendly-only')end,
        GetLocationTowardDistanceLocation=function(h,p,d)return vector(h.x+(p.x<h.x and -d or d))end,
        GetDistance=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end,
        IsInRange=function(a,b,r)return math.abs(a.x-b.x)<=r end,
        CanNotUseAction=function(h)return h.blocked or h.channel or h.queued and h.queued>0 end}
    local modules,envs={},{ }
    for i,h in ipairs(heroes)do
        local e=setmetatable({GetScriptDirectory=function()return 'bots'end,GetBot=function()return h end,
            DotaTime=function()return s.now end,GameTime=function()return s.now+90 end,
            GetTeamPlayers=function()return {0,1,2,3,4}end,GetTeamMember=function(k)return heroes[k]end,
            GetGameMode=function()return s.turbo and 23 or 0 end,GAMEMODE_TURBO=23,GAMEMODE_MO=99,GAMEMODE_1V1MID=21,
            Vector=vector,
            GeneratePath=function(a,z,_,callback)callback(math.abs(a.x-z.x),0,{z})end,
            GetAncient=function()return {x=-3000,GetLocation=function()return vector(-3000)end}end,
            GetTower=function()return {x=-500,GetLocation=function()return vector(-500)end}end,TOWER_TOP_1=0,TOWER_MID_1=3,TOWER_BOT_1=6,
            TEAM_RADIANT=2,TEAM_DIRE=3,LANE_TOP=1,LANE_MID=2,LANE_BOT=3,
            GetRuneSpawnLocation=function(k)return vector(assert(s.spots[k]))end,
            GetRuneStatus=function(k)return s.status[k]end,GetUnitToLocationDistance=function(a,p)return math.abs(a.x-p.x)end,
            IsLocationVisible=function()return not s.unseen end,IsLocationPassable=function(p)return p.x~=s.wall end,
            RUNE_BOUNTY_1=-1,RUNE_BOUNTY_2=0,RUNE_POWERUP_1=1,RUNE_POWERUP_2=2,
            RUNE_STATUS_MISSING=0,RUNE_STATUS_AVAILABLE=1,RUNE_STATUS_UNKNOWN=2,
            BOT_MODE_LANING=1,BOT_MODE_ATTACK=2,BOT_MODE_RETREAT=4,BOT_MODE_RUNE=7,BOT_MODE_WARD=22,
            BOT_MODE_DEFEND_TOWER_TOP=11,BOT_MODE_DESIRE_NONE=0,BOT_ACTION_TYPE_IDLE=1,BOT_ACTION_TYPE_PICK_UP_RUNE=4}, {__index=_G})
        local cache={}
        e._G=e
        e.require=function(path)
            if path=='bots/FunLib/jmz_func'then return j end
            if path=='bots/Customize/general'then return j.Customize end
            if path=='bots/FunLib/side_lane_controller'then return {
                OptionalBid=function()return nil end,OptionalThink=function()return false end} end
            if not cache[path]then cache[path]=setfenv(assert(loadfile(path..'.lua')),e)()end
            return cache[path]
        end
        dofile('tests/helpers/action_owner.lua')(e,j)
        modules[i]=e.require('bots/FunLib/team_rune_task');envs[i]=e
    end
    return s,heroes,modules,j,envs
end
local function plan(s,h,m,j,e,i)return m[i].Resolve(j,h[i],e[i])end
local function ordinary(s)s.now=900;s.status[-1]=1 end
do
    local s,h,m,j,e=fixture()
    s.spots[-1]=-6000
    for i=1,5 do
        local c=plan(s,h,m,j,e,i)
        check((i==4 or i==5)==(c~=nil),'same public team plan in five independent VMs')
        if c then check(c.member==h[i] and c.task.opening,'only the assigned actor receives an opening job')end
    end
    h[5].mode=7;m[5].Think(j,h[5],e[5]);check(h[5].orders[1][1]=='move','selected Rune owns opening movement')
    h[4].mode=1;m[4].Think(j,h[4],e[4]);check(#h[4].orders==0,'unselected callbacks cannot dispatch')
    s.now=-59;h[5].x=-2550
    for i=1,5 do plan(s,h,m,j,e,i)end
    s.now=7;s.status[-1]=1;h[5].x=-4800
    local c=plan(s,h,m,j,e,5)
    check(c and c.task.spot==-1,'same job survives horn plus six seconds and more than 700 range')
    h[5].x=-5950;m[5].Think(j,h[5],e[5]);check(h[5].orders[#h[5].orders][1]=='pick','arrival produces actual pickup submission')
    s.status[-1]=0;m[5].Think(j,h[5],e[5]);check(not h[5].ohaTeamRunes.active,'disappearance releases the work, not a fabricated team receipt')
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    h[5].mode=7;m[5].Think(j,h[5],e[5]);local a=h[5].ohaTeamRunes.active
    m[5].Think(j,h[5],e[5]);check(#h[5].orders==1,'current move is not restarted on every tick')
    h[5].x=-2350;m[5].Think(j,h[5],e[5]);check(h[5].orders[2][1]=='pick','walk and pickup share one executor')
    for k=1,5 do s.now=900+k*.5;m[5].Think(j,h[5],e[5])end
    check(#h[5].orders==2,'pending engine pickup has no unlimited resubmission')
    check(h[5].ohaTeamRunes.active==a,'a continuous task does not renew its deadline')
end
for _,field in ipairs({'dead','channel','using','casting','root','stun','fight','defense','stay'})do
    local s,h,m,j,e=fixture();ordinary(s);h[5][field]=true
    if field=='retreat'then h[5].mode=4 end
    if field=='fight'then h[5].mode=2 end
    if field=='defense' or field=='stay'then
        h[5].mode=11;j.IsDefending=function(member)return member.mode==11 end
    end
    check(not plan(s,h,m,j,e,5),field..' actor cannot reserve the rune')
    check(plan(s,h,m,j,e,4)~=nil,'another eligible support takes over: '..field)
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    h[5].target={x=h[5].x,IsCreep=function()return true end};h[5].windup=true
    check(not plan(s,h,m,j,e,5),'observed allied creep windup excludes candidate')
    check(plan(s,h,m,j,e,4)~=nil,'a protected actor cannot deny collection by another support')
    h[5].windup=false;h[5].pending=true
    check(not plan(s,h,m,j,e,5),'own pending shot protected at assignment')
    h[5].pending=false;h[5].queued=1;check(not plan(s,h,m,j,e,5),'actual queued action protected')
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    h[5].human=true;check(not plan(s,h,m,j,e,4),'nearby human reserves the rune for whole team')
    h[5].x=10000;h[5].ping={location=e[5].Vector(-2400),time=990,normal_ping=true}
    check(not plan(s,h,m,j,e,4),'human ping respected using GameTime')
    s.now=906;check(plan(s,h,m,j,e,4)~=nil,'expired ping releases human reservation')
end
do
    local s,h,m,j,e=fixture();ordinary(s);s.threat=-2400
    check(not plan(s,h,m,j,e,5),'recent public enemy at target denies trip')
    s.threat=nil;s.wall=-2400;check(not plan(s,h,m,j,e,5),'impassable target denies trip')
    s.wall=nil;s.macro=true;check(not plan(s,h,m,j,e,5),'accepted macro duty wins')
    s.macro=false;s.push=true;check(not plan(s,h,m,j,e,5),'team objective wins')
    s.push=false;s.nonhero=200;check(not plan(s,h,m,j,e,5),'tower/creep exposure denies the route')
    s.nonhero=0;s.projectile=200;check(not plan(s,h,m,j,e,5),'existing projectiles deny the route')
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    for i=1,5 do if i~=1 then h[i].dead=true end end
    for _,env in ipairs(e)do env.GetAncient=function()return {x=-10000,GetLocation=function()return env.Vector(-10000)end}end end
    h[1].x=-1965
    s.enemy={x=-3340,GetPlayerID=function()return 9 end,GetCurrentMovementSpeed=function()return 300 end}
    check(plan(s,h,m,j,e,1)~=nil,'publicly safe short local race remains available to a nearby core')
    s.control=true;check(not plan(s,h,m,j,e,1),'reachable control preempts even a faster local collector')
    s.control=false;s.enemy.x=-2500;check(not plan(s,h,m,j,e,1),'a closer enemy wins the race and cancels it')
end
do
    local s,h,m,j,e=fixture();s.now=225;s.spots[-1]=-6200
    for i=1,5 do h[i].x=-2000 end
    check(plan(s,h,m,j,e,4)~=nil or plan(s,h,m,j,e,5)~=nil,'a free support prepares in time for the four-minute spawn')
    s.now=176;check(not plan(s,h,m,j,e,5),'normal game has no three-minute bounty job')
    s.turbo=true;h[5].x=-6000
    check(plan(s,h,m,j,e,5)~=nil,'Turbo uses its existing separate interval')
end
do
    local s,h,m,j,e=fixture();s.now=236
    local c=plan(s,h,m,j,e,5);check(c and c.task.prepare,'short preparation waits until departure is due')
    h[5].mode=7;m[5].Think(j,h[5],e[5]);h[5].x=-2350;m[5].Think(j,h[5],e[5])
    check(h[5].orders[#h[5].orders][1]~='pick','no pickup before rune exists')
    s.now=241;s.status[-1]=1;m[5].Think(j,h[5],e[5])
    check(h[5].orders[#h[5].orders][1]=='pick','preparation hands over to pickup after spawn')
end
do
    local s,h,m,j,e=fixture();ordinary(s);h[5].mode=7
    for t=900,905 do s.now=t;for i=1,5 do plan(s,h,m,j,e,i)end end
    check(not plan(s,h,m,j,e,5),'move submission without public distance progress loses ownership')
    check(plan(s,h,m,j,e,4)~=nil,'other VMs independently reassign the stalled collector')
end
do
    local s,h,m,j,e=fixture();ordinary(s);h[5].mode=7
    m[5].Think(j,h[5],e[5]);local deadline=h[5].ohaTeamRunes.active.deadline
    s.now=901;h[5].mode=1;m[5].Release(j,h[5])
    s.now=902;h[5].mode=7;m[5].Think(j,h[5],e[5])
    check(h[5].ohaTeamRunes.active.deadline==deadline,'mode churn does not renew the original public attempt deadline')
    h[5].x=-2350;m[5].Think(j,h[5],e[5])
    local count=#h[5].orders
    s.now=902.2;m[5].Release(j,h[5]);m[5].Think(j,h[5],e[5])
    check(#h[5].orders<=count+1,'reentry cannot bypass the same pickup attempt cooldown')
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    for i=1,4 do h[i].dead=true end
    h[5].x=-2350;h[5].mode=7;m[5].Think(j,h[5],e[5])
    for t=901,906 do s.now=t;m[5].Think(j,h[5],e[5])end
    check(not h[5].ohaTeamRunes.active,'unconfirmed near pickup releases within its finite attempt')
    s.now=919;m[5].Think(j,h[5],e[5])
    check(h[5].orders[#h[5].orders][1]=='pick','after public backoff a fresh attempt cannot inherit the expired pickup timer')
end
do
    local s,h,m,j,e=fixture();ordinary(s);s.status[0]=1
    for i=1,3 do h[i].dead=true end
    h[4].x=-4000;h[5].x=-1500
    local a=plan(s,h,m,j,e,4);local b=plan(s,h,m,j,e,5)
    check(a and b and a.task.spot==-1 and b.task.spot==0,
        'global assignment preserves the inflexible collector and sends the flexible hero to the other rune')
    for i=1,5 do
        plan(s,h,m,j,e,i)
        local owners={}
        for _,c in pairs(h[i].ohaTeamRunes.assignments)do
            if c then check(not owners[c.id],'one actor cannot reserve two rune jobs');owners[c.id]=true end
        end
    end
end
do
    local s,h,m,j,e=fixture();ordinary(s);s.status[0]=1
    h[4].mode=3;h[5].mode=3
    j.IsGoingOnSomeone=function()error('self-only task mode must not classify the allied roster')end
    j.IsRetreating=function()error('private retreat context must not change team matching')end
    j.CanLeaveLane=function()error('private supply/hold state is not public team cover')end
    local a=plan(s,h,m,j,e,4);local b=plan(s,h,m,j,e,5)
    check(a and b and a.task.spot~=b.task.spot,'ordinary Roam actors get a consistent public assignment')
end
do
    local s,h,m,j,e=fixture()
    s.spots[-1]=-6000
    local f=assert(io.open('bots/mode_rune_generic.lua','rb'));local code=f:read('*a');f:close()
    setfenv(assert(loadstring(code)),e[5])()
    check(e[5].GetDesire()==.93,'actual Rune callback bids for opening ownership')
    h[5].mode=7;e[5].Think()
    check(h[5].orders[1][1]=='move','actual Rune callback executes, with no ability/Lane writer')
    s.now=-59;h[5].x=-2550;e[5].GetDesire()
    s.now=7;s.status[-1]=1;h[5].x=-4800
    check(e[5].GetDesire()==.93,'actual Rune bid survives the previous horn cutoffs')
    h[5].x=-5950;e[5].Think()
    check(h[5].orders[#h[5].orders][1]=='pick','actual Rune callback completes the pickup handoff')
    s.now=8;s.status[-1]=0
    check(e[5].GetDesire()==0,'ordinary power-rune fallback cannot create a second opening owner')
    e[5].Think();check(not h[5].ohaTeamRunes.active,'opening completion stays in the sole selected executor')
end
do
    local s,h,m,j,e=fixture();ordinary(s);h[5].mode=7
    h[5].ohaActionPolicy=function(_,method)
        return not method:find('Move') and not method:find('Clear') or m[5].Dispatching(h[5])
    end
    m[5].Think(j,h[5],e[5]);check(#h[5].orders==1,'selected dispatch obtains actual observed API receipt')
    j.IssueOwnedAction(h[5],'other','Action_MoveToLocation',100)
    check(#h[5].orders==1,'ordinary parallel writer rejected outside task dispatch')
    s.status[-1]=0;m[5].Think(j,h[5],e[5])
    check(h[5].orders[#h[5].orders][1]=='clear','release uses the same bounded dispatch permission')
    check(not m[5].Dispatching(h[5]),'permission expires synchronously')
end
do
    local s,h,m,j,e=fixture();ordinary(s)
    h[5].partner=h[1];h[5].creeps={{x=-2000}}
    check(plan(s,h,m,j,e,5)~=nil,'a healthy same-lane core in actual creep reach covers the departure')
    h[1].hp=.5;check(plan(s,h,m,j,e,5)~=nil,'a safe core at half health can still cover its actual wave')
    local threat=j.GetVisibleThreatAt
    j.GetVisibleThreatAt=function(actor)if actor==h[1]then return 200,true end;return 0,false end
    check(not plan(s,h,m,j,e,5),'a core exposed to actual control and damage keeps its support')
    j.GetVisibleThreatAt=threat
    h[1].hp=1;h[5].creeps[1].x=0
    check(not plan(s,h,m,j,e,5),'a remote core cannot cover the visible wave')
    h[5].creeps={};h[5].x=-2350;h[5].root=true
    check(plan(s,h,m,j,e,5)~=nil,'root does not forbid a confirmed in-range pickup')
    h[1].x=-2400;h[5].x=-1000;h[5].root=false
    check(plan(s,h,m,j,e,1)~=nil,'a core already at the rune does not summon a remote support for a free pickup')
end
do
    local s,h,m,j,e=fixture();ordinary(s);h[5].hp=.8;h[5].mp=.3;h[5].fountain=500;h[5].aura=true
    check(not plan(s,h,m,j,e,5),'public fountain recovery excludes incomplete reset')
    j.Customize.UnifiedSideLaneController=false
    check(not plan(s,h,m,j,e,4) and not m[4].Think(j,h[4],e[4]),'paired rollback gives the complete old owner back')
end
print('PASS: '..n..' team rune assignment, selected execution, horn, safety and public takeover checks')
