local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return s
end
local src=read('bots/FunLib/jmz_func.lua')
local a=assert(src:find('function J.CanAdvanceSideLaneStep(',1,true))
local z=assert(src:find('-- A veto of the default straight approach',a,true))
local j={IsCore=function() return false end,CanSideSupportAdvance=function() return false,'current-exposed' end}
local env=setmetatable({J=j,LANE_TOP=1,LANE_BOT=3}, {__index=_G})
setfenv(assert(loadstring(src:sub(a,z-1))),env)()
assert(j.CanAdvanceSideLaneStep({GetAttackRange=function() return 580 end},1,{x=0,y=500},{x=0,y=900},{},'setup')==false,
    'production support advance must not return true before the shared actor qualification (R176/R178/R180)')
print('PASS support actor qualification replaces the old non-core early approval')

local M=assert(loadfile('bots/FunLib/side_support_advance.lua'))()
local start=assert(src:find('local function GetNonHeroDamageAt(',1,true))
local stop=assert(src:find('function J.CanLandByTeleport(',start,true))
local adapter=src:sub(start,stop-1)
local checks=0
local function fixture()
    local s={now=483.4,control=true,harm=50,calls=0,enumerations=0,units={},visible=true,phase=true}
    local function vector(x,y,z)
        local p=newproxy(true);getmetatable(p).__index={x=x,y=y,z=z or 0};return p
    end
    local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
    local function unit(x,y)
        local u={loc=vector(x,y),hp=940,mp=300,range=150,mods={}}
        function u:GetLocation() return self.loc end
        function u:GetHealth() return self.hp end
        function u:GetMana() return self.mp end
        function u:GetLastAttackTime() return -10 end
        function u:GetAttackTarget() return self.target end
        function u:GetAttackRange() return self.range end
        function u:GetCurrentMovementSpeed() return 300 end
        function u:GetPlayerID() return self.id or 1 end
        function u:GetAssignedLane() return 1 end
        function u:GetTeam() return 2 end
        function u:GetActiveMode() return self.mode or 1 end
        function u:GetCurrentActionType() return self.action or 1 end
        function u:GetAbilityInSlot(slot) if slot==0 then return self.ability end end
        function u:GetCurrentActiveAbility() return self.ability end
        function u:IsFacingLocation() return true end
        function u:IsDisarmed() return self.disarmed or false end
        function u:IsRooted() return self.rooted or false end
        function u:IsSilenced() return false end
        function u:IsChanneling() return self.channel or false end
        function u:IsUsingAbility() return self.using or false end
        function u:IsCastingAbility() return self.casting or false end
        function u:IsAlive() return true end
        function u:HasModifier() return false end
        function u:IsNull() return false end
        function u:CanBeSeen() return self.hidden~=true end
        function u:NumModifiers() return 0 end
        function u:GetNearbyTowers() return {} end
        function u:GetNearbyHeroes() return s.enemies end
        function u:GetNearbyNeutralCreeps() return {} end
        function u:GetActualIncomingDamage(value) return value end
        function u:GetUnitName() return self.name or 'npc_dota_creep_badguys_melee' end
        function u:GetSecondsPerAttack() return 1.7 end
        function u:GetAttackPoint() return .3 end
        function u:GetAttackDamage() return 100 end
        function u:GetAttackProjectileSpeed() return 0 end
        function u:GetExtrapolatedLocation() return self.extrap or self.loc end
        return u
    end
    local bot=unit(-6002.847656,4705.644531);bot.range=580;bot.id=2
    local core=unit(-5844.319824,5075.536133);core.id=3;core.hp=1066
    local foe=unit(-5741.604004,5446.692383);foe.id=7
    local spell={speed=1300,cast=.1,range=900}
    function spell:IsNull() return false end
    function spell:IsFullyCastable() return self.ready~=false end
    function spell:IsPassive() return false end
    function spell:IsHidden() return false end
    function spell:GetChannelTime() return 0 end
    function spell:GetTargetTeam() return 2 end
    function spell:GetCastRange() return self.range end
    function spell:GetAOERadius() return 0 end
    function spell:GetName() return 'fixture_projectile' end
    function spell:GetCastPoint() return self.cast end
    function spell:GetSpecialValueInt(key)
        if key=='projectile_speed' then return self.speed end
        if key=='blast_speed' then return self.blast or 0 end
        return 0
    end
    core.ability=spell
    s.bot,s.core,s.foe,s.spell,s.enemies,s.vector,s.unit=bot,core,foe,spell,{foe},vector,unit
    local jj={Customize={TestSideSupportAdvance=true},Utils={AbilityBehaviorHasFlag=function(v,flag) return v==flag end}}
    jj.IsCore=function(u) return u==core end
    jj.IsInLaningPhase=function() return s.phase end
    jj.IsValidHero=function(u) return u~=nil and not u.hidden end
    jj.IsValidBuilding=function(u) return u~=nil end
    jj.IsDisabled=function(u) return u.disabled or false end
    jj.IsRetreating=function(u) return u.retreat or false end
    jj.GetHP=function(u) return u.hp/1070 end
    jj.GetLanePartner=function() return core end
    jj.GetTeamFountain=function() return vector(-6600,-6400) end
    jj.GetLastSeenEnemiesNearLoc=function() return s.lastSeen or {} end
    jj.IsSuspiciousIllusion=function() return false end
    jj.GetCreepAttackProjectileWillRealDamage=function() return 0 end
    jj.IsSiegeSummon=function(name) return name=='fixture_summon' end
    jj.GetFightHardControlRemaining=function(u) return u.controlled or 0 end
    jj.GetAttackProDelayTime=function() return s.attackImpact or .3 end
    jj.IsStunProjectileSpell=function() return true end
    jj.VectorTowards=function(a,b,d)
        local gap=distance(a,b);return vector(a.x+(b.x-a.x)*d/gap,a.y+(b.y-a.y)*d/gap)
    end
    jj.GetLocationToLocationDistance=distance
    jj.GetVisibleThreatAt=function(_,enemies,at,seconds,check,burst,details)
        s.calls=s.calls+1
        if details then for _,e in ipairs(enemies) do details[e]={damage=s.harm,control=s.control,contacts=1} end end
        return #enemies>0 and s.harm or 0,#enemies>0 and s.control or false,#enemies
    end
    local env=setmetatable({J=jj,SideSupportAdvance=M,VisibleThreat={ControlCue=function() return s.cue end,IsControl=function() return false end},
        DotaTime=function() return s.now end,GameTime=function() return s.now end,Vector=vector,
        LANE_TOP=1,LANE_BOT=3,TOWER_TOP_1=0,TOWER_BOT_1=6,UNIT_LIST_ENEMY_CREEPS=2,
        DAMAGE_TYPE_PHYSICAL=1,BOT_MODE_NONE=0,BOT_MODE_RETREAT=4,BOT_ACTION_TYPE_MOVE_TO=2,
        GetTower=function() return nil end,GetUnitList=function() s.enumerations=s.enumerations+1;return s.units end,
        GetUnitToLocationDistance=function(u,p) assert(type(p)=='userdata','never pass a pure receipt point to an engine Vector API');return distance(u.loc,p) end,
        GetUnitToUnitDistance=function(a,b) return distance(a.loc,b.loc) end,
        IsLocationPassable=function() return s.blocked~=true end,IsLocationVisible=function() return s.dark~=true end}, {__index=_G})
    setfenv(assert(loadstring(adapter)),env)()
    dofile('tests/helpers/lane_move_owner.lua')(env)
    s.j=jj;s.env=env
    function s:sample()
        self.now=self.now-.5;self.j.ObserveSideSupportAdvance(self.bot);self.now=self.now+.5
    end
    return s
end
local function check(value,message) checks=checks+1;assert(value,message) end
-- A core already finishing a creep cannot supply an overlapping hero attack.
do
 local s=fixture()
 s.bot.loc,s.core.loc,s.foe.loc=s.vector(-180,0),s.vector(0,0),s.vector(100,0)
 s.core.ability=nil
 local creep={IsCreep=function() return true end}
 s.core.target=creep
 s.j.IsValid=function(u) return u~=nil end
 local committed,interval=.2,1.7
 s.core.GetSecondsPerAttack=function() return interval end
 s.j.GetAttackProDelayTime=function(_,target,currentOnly)
  if target==creep then return committed,committed,0 end
  return .3,.3,0
 end
 s:sample()
 local point=s.vector(-150,0)
 local result=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 check(not result.allow and not result.current.cover,
  'a core finishing its last hit cannot certify a second attack inside the same cover window')
 committed=0;s.now=s.now+.01
 check(s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step').allow,
  'a stale target after release is not a second unobserved windup')
 committed,interval=.1,.3;s.now=s.now+.01
 check(s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step').allow,
  'a real follow-up that still fits the existing deadline remains useful cover')
end
-- Whole production adapter, with opaque userdata Vectors, not a mock core-cover boolean.
do
 local s=fixture();s:sample()
 local point=s.vector(-5934.440918,4899.687988)
 local result=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 check(result.allow and result.current.cover,'actual front core with timely ready spell must preserve the R180 483.4-shaped trade')
 local calls=s.calls
 s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 check(s.calls==calls and s.enumerations==1,'same-clock same-input risk is shared; global nonhero list enumerates once')
 s.bot.hp=900;s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 check(s.calls>calls,'health change invalidates same-clock risk cache')
 s.core.using=true;s.spell.ready=false
 check(s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step').allow,'actually protecting friendly cast is not rejected solely by IsUsingAbility')
 s.spell.speed=0;s.spell.blast=1000;s.spell.cast=.35;s.spell.range=900
 s.foe.loc=s.vector(s.core.loc.x+700,s.core.loc.y)
 check(not s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step').allow,'blast_speed flight must fit the real cover deadline; zero projectile_speed is not instant')
end
do
 local s=fixture();s.now=340.5;s.bot.loc=s.vector(-6237.847168,4202.368164)
 s.core.loc=s.vector(-6241.015625,3941.129883);s.foe.loc=s.vector(-6055.113281,4859.621094);s:sample()
 check(s.j.GetSideSupportAdvanceDecision(s.bot,s.vector(-6209.136719,4305.633789),s.enemies,nil,'side-pressure-step').kind=='reject',
   'R180 340.5-shaped actor already exposed cannot inherit the safe core origin behind it')
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').kind=='constrained','low-budget potential control permits constrained current work without a new candidate')
end
do
 local s=fixture();s.j.ObserveSideSupportAdvance(s.bot);s.now=s.now+.5
 s.core.loc=s.vector(-5900,4850)
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
 check(d.withdrawing==true and d.constrained and not d.strictSafe,'actual core withdrawal invalidates extra cover although core mode remains Lane1')
end
do
 local s=fixture();s:sample();s.control=false;s.harm=0
 local ally=s.unit(-6000,4800)
 for i=1,4 do local creep=s.unit(-6000,4750);creep.target=ally;s.units[i]=creep end
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').allow,'wave fighting allied creeps is not TP landing damage against the current actor')
 for _,creep in ipairs(s.units) do creep.target=s.bot end
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').kind=='exit','same visible wave actually focused on actor is real damage')
end
do
 local s=fixture();s:sample();s.control=false;s.harm=0;s.units={}
 for i=1,4 do
   local creep=s.unit(-6000,4900);creep.name='fixture_summon';creep.extrap=s.vector(-6000,4750);s.units[i]=creep
 end
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').kind=='exit','visible closing summons count even before attack target is actor')
 for _,creep in ipairs(s.units) do creep.hidden=true;creep.GetHealth=function() error('never read hidden creep HP') end end
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').allow,'hidden summons are not read or fabricated as visible risk')
end
do
 local s=fixture();s:sample();local original=s.vector(-6200,4400)
 check(s.bot.ohaSupportAdvanceReceipt==nil,'queries do not create dispatch receipts')
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,original,'exit')
 local receipt=s.bot.ohaSupportAdvanceReceipt;local deadline=receipt.deadline
 s.enemies={};s.control=false
 check(s.j.GetSideSupportAdvanceDecision(s.bot,s.vector(-5900,5100),s.enemies,nil,'after-yield').kind=='exit',
   'live issued exit cannot be overwritten by reentry when current enemies disappear')
 s.now=deadline+.01;s.control=true;s.harm=300;s.enemies={s.foe} -- synthetic actual budget, not historical risk
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
 check(d.kind=='handoff' and d.noExit and receipt.deadline==deadline,'expired unfinished exit hands off instead of new exit lease')
 s.bot.mode=4;s.bot.action=2
 s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
 check(s.bot.ohaSupportAdvanceReceipt==nil,'actually selected Retreat movement receives and releases the expired lane exit')
end
do
 local s=fixture();s.j.Customize.TestSideSupportAdvance=false
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,nil,nil,'off')==nil and s.enumerations==0 and s.calls==0,'flag off has zero safety query/API collection')
end
print('PASS support-advance production adapter '..checks..' checks')

do
 local s=fixture();s:sample();s.control=false;s.harm=0
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(-6200,4400),'exit')
 local receipt=s.bot.ohaSupportAdvanceReceipt;s.now=receipt.deadline+.1
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').allow and s.bot.ohaSupportAdvanceReceipt==nil,
   'known safe expired unfinished exit completes instead of permanently suppressing lane')
end
do
 local s=fixture();s.now=599.8;s:sample();s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(-6200,4400),'exit')
 local prior=s.bot.ohaSupportAdvanceReceipt;local deadline=prior.deadline
 s.now=600.1;s.phase=false
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').kind=='exit','live original exit survives diagnostic 600 and actual phase end')
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(-6300,4300),'exit')
 check(s.bot.ohaSupportAdvanceReceipt==prior and prior.deadline==deadline,'phase-ended owner cannot mint changed-point exit lease')
 s.bot.channel=true
 local protected=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current')
 check(protected.kind=='protected' and prior.deadline==deadline,'live exit cannot override necessary channel protection')
 s.bot.channel=false
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'current').kind=='exit','after channel current danger is re-evaluated')
end
print('PASS support-advance phase and release '..checks..' cumulative checks')

local laneSource=read('bots/mode_laning_generic.lua')
local retreatSource=read('bots/mode_retreat_generic.lua')
local function section(text,first,last)
 local a=assert(text:find(first,1,true));local b=assert(text:find(last,a,true));return text:sub(a,b-1)
end
local native=section(src,'function J.ShouldHandSupportToNativeRetreat(', '-- A selected lane exit')
local retreatWrapper=section(retreatSource,'function GetDesire()', 'function GetDesireHelper(')
local laneBid=section(laneSource,'    if not local_mode_laning_generic and J.GetSideSupportAdvanceDecision then','	if bot.ohaCreepDrag ~= nil then')
local function installNative(s)
 s.env.bot=s.bot
 s.j.GetSideLaneYieldPoint=function() return s.safePoint end
 s.j.GetSideSupportSurvivalPoint=function() return s.fallbackPoint end
 setfenv(assert(loadstring(native)),s.env)()
 s.env.GetDesireHelper=function() return s.legacy or 0 end
 s.env.BOT_MODE_DESIRE_ABSOLUTE=1
 setfenv(assert(loadstring(retreatWrapper)),s.env)()
end
do
 local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202);s.harm=300;installNative(s) -- synthetic mandatory budget
 check(s.env.GetDesire()==1,'real Retreat wrapper takes full-health known-current-unsafe handoff when legacy score is zero and no Lane exit exists')
 s.legacy=1.15
 check(s.env.GetDesire()==1.15,'handoff preserves existing higher emergency priority')
 s.legacy=0;s.lastSeen={99}
 check(s.env.GetDesire()==0,'unknown observation never creates native survival priority')
 s.lastSeen=nil;s.control=false;s.harm=0;s.now=s.now+.01
 check(s.env.GetDesire()==0,'safe actor never receives a persistent native survival floor')
 s.control=true;s.harm=300;s.now=s.now+.01;s.bot.channel=true
 check(s.env.GetDesire()==0,'native owner handoff does not interrupt necessary channel')
 s.bot.channel=false;s.bot.casting=true
 check(s.env.GetDesire()==0,'native owner handoff does not interrupt existing cast')
 s.bot.casting=false;s.safePoint=s.vector(-6250,3900)
 check(s.env.GetDesire()==0,'checked original Lane exit stays with Lane rather than parallel Retreat owner')
 -- Actual GetDesire prefix before the first optional deny/camp consumer.
 s.env.enemyTower=nil;s.env.nInRangeEnemy=s.enemies;s.env.BOT_MODE_DESIRE_NONE=0
 local index=assert(laneSource:find('J.GetLaningDenyTarget(bot, nAllyCreeps',1,true))
 check(assert(laneSource:find('lane-bid-current',1,true))<index,'production current-safety bid precedes optional deny planning')
 local bid=assert(loadstring('return function() '..laneBid..' return 7 end'))
 s.env.local_mode_laning_generic=nil
 local run=setfenv(bid,s.env)()
 s.safePoint=nil
 check(run()==0,'real Lane bid yields arbitration with no checked exit')
 s.safePoint=s.vector(-6250,3900)
 check(run()==1,'fresh known-current-unsafe checked exit receives existing survival priority from the sole Lane executor')
 s.control=false;s.harm=0;s.safePoint=nil;s.now=s.now+.01
 check(run()==7,'normal safe lane work retains its existing optional deny path')
end
-- Selected Think protects the real channel before any new qualification/move.
do
 local s=fixture();s.env.bot=s.bot;s.j.CanNotUseAction=function() return false end;s.bot.channel=true
 local first=assert(laneSource:find('	local alive=bot:IsAlive()',1,true))
 local last=assert(laneSource:find('	if actionBlocked then return end',first,true))
 local prefix=laneSource:sub(first,last+#'	if actionBlocked then return end'-1)
 local entered=0;s.env.afterProtection=function() entered=entered+1 end
 setfenv(assert(loadstring('return function() '..prefix..' afterProtection() end')),s.env)()()
 check(entered==0 and s.enumerations==0,'real selected Think channel guard precedes support observation and optional actions')
 s.bot.channel=false
 setfenv(assert(loadstring('return function() '..prefix..' afterProtection() end')),s.env)()()
 check(entered==1,'channel completion allows fresh current-state review')
end
-- Real Contact response + original selected Lane execution block: no exit can
-- fall through to optional deny, while a safe actor still can.
do
 local s=fixture();s:sample();s.enemies={};s.env.bot=s.bot;s.env.nInRangeEnemy=s.enemies
 s.env.TraceLaneDecision=function() end;s.env.TraceSideTowerApproach=function() end
 s.env.LaneCamp={Cancel=function() end};s.j.GetSideLaneYieldPoint=function() return nil end
 s.j.GetSideSupportSurvivalPoint=function() return nil end
 s.env.supportDecision={kind='exit',knownUnsafe=true,now=s.now};s.env.supportExit=true
 local response=section(src,'function J.GetSideLaneContactResponse(', 'function J.HasRecentlySeenFightUltimate(')
 setfenv(assert(loadstring(response)),s.env)()
 local contact=section(laneSource,'	if not local_mode_laning_generic and J.GetSideLaneYieldPoint then','	if bot:IsDisarmed() then')
 s.env.DotaTime=function() return s.now end
 local optional=0;s.env.optionalDeny=function() optional=optional+1 end
 local dispatch=section(laneSource,'local function IssueSideLaneYield(', '-- Main Lane creep approach')
 local run=setfenv(assert(loadstring(dispatch..'return function() '..contact..' optionalDeny() end')),s.env)()
 run();check(optional==0,'current exposed actor with no point cannot fall through to optional deny after channel ends')
 s.env.supportDecision=nil;s.env.supportExit=false
 run();check(optional==1,'safe empty contact preserves normal optional deny')
end
print('PASS support-advance real Lane/Retreat owner '..checks..' cumulative checks')

-- Same ordinary mode scores, two unique survival executors; these are wrapper
-- arbitration fixtures, not evidence that a native in-client path already ran.
do
 local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202);s.harm=300;installNative(s) -- synthetic mandatory budget
 s.env.nInRangeEnemy=s.enemies;s.env.BOT_MODE_DESIRE_NONE=0;s.env.enemyTower=nil
 local runBid=setfenv(assert(loadstring('return function() '..laneBid..' return .55 end')),s.env)()
 local function winner()
   local values={Lane=runBid(),Retreat=s.env.GetDesire(),Attack=.95}
   local selected='Attack';for _,name in ipairs({'Lane','Retreat'}) do if values[name]>values[selected] then selected=name end end
   return selected
 end
 s.safePoint=s.vector(-6250,3900)
 check(winner()=='Lane','ordinary Attack .95 cannot steal the sole known-unsafe checked Lane exit')
 s.safePoint=nil
 check(winner()=='Retreat','without a checked Lane exit the same ordinary Attack loses to the sole native survival owner')
 s.control=false;s.harm=0;s.now=s.now+.01
 check(winner()=='Attack','known-safe ordinary Attack is not overruled by the new safety owner')
 s.lastSeen={99}
 check(winner()=='Attack','unknown actor risk cannot claim absolute survival ownership')
end
-- Original Lane yield block is the single dispatcher and receipts are post-order.
do
 local s=fixture();s:sample();s.enemies={};s.env.bot=s.bot;s.env.nInRangeEnemy=s.enemies
 s.safePoint=s.vector(-6250,3900)
 s.j.GetSideLaneYieldPoint=function() return s.safePoint,true end
 s.j.GetSideSupportSurvivalPoint=function() return nil end
 s.env.TraceLaneDecision=function() end;s.env.TraceSideTowerApproach=function() end;s.env.LaneCamp={Cancel=function() end}
 s.env.supportDecision={kind='exit',knownUnsafe=true,now=s.now};s.env.supportExit=true
 local response=section(src,'function J.GetSideLaneContactResponse(', 'function J.HasRecentlySeenFightUltimate(')
 setfenv(assert(loadstring(response)),s.env)()
 local contact=section(laneSource,'	if not local_mode_laning_generic and J.GetSideLaneYieldPoint then','	if bot:IsDisarmed() then')
 local moves=0
 s.bot.Action_MoveToLocation=function(_,point)
   check(point==s.safePoint and s.bot.ohaSideLaneYield==nil and s.bot.ohaSupportAdvanceReceipt==nil,
     'same original exit point reaches the actual order before any dispatched ownership receipt')
   moves=moves+1
 end
 local dispatch=section(laneSource,'local function IssueSideLaneYield(', '-- Main Lane creep approach')
 local run=setfenv(assert(loadstring(dispatch..'return function() '..contact..' error("optional deny must not follow exit") end')),s.env)()
 run()
 check(moves==1 and s.bot.ohaSupportAdvanceReceipt.kind=='exit' and s.bot.ohaSideLaneYield,
   'one original Lane Move creates one bounded exit receipt and cannot fall through to optional deny')
end
-- Opening can remain active to 100 seconds; known-current-unsafe post-horn
-- does not get overwritten by its ordinary destination. Pre-horn rune stays.
do
 local s=fixture();s.now=30;s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202)
 s.env.bot=s.bot;s.env.nInRangeEnemy=s.enemies;s.env.currentTime=s.now;s.env.botAssignedLane=1
 s.env.GetOpeningLaneDestination=function() return s.vector(-6336,1856),nil end
 local opening=section(laneSource,'	local opening, openingRune = GetOpeningLaneDestination','	if GetGameMode() == 23 then')
 local run=setfenv(assert(loadstring('return function() '..opening..' return 7 end')),s.env)()
 check(run()==7,'post-horn opening destination cannot outrank current known-unsafe exit')
 s.now=-20;s.env.currentTime=-20;s.env.GetOpeningLaneDestination=function() return s.vector(0,0),1 end
 check(run()==.93,'pre-horn normal rune destination remains selected')
end
print('PASS support-advance complete dispatcher '..checks..' cumulative checks')

do
 local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202);s.harm=300;installNative(s) -- synthetic mandatory budget
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.vector(-6300,3900),'exit')
 local prior=s.bot.ohaSupportAdvanceReceipt;s.phase=false;s.now=prior.deadline+.1
 local decision=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'phase-ended')
 check(decision and decision.noExit and decision.knownUnsafe and s.env.GetDesire()==1,
   'phase-ended expired known-unsafe exit delegates native survival without minting a new Lane lease')
 s.control=false;s.harm=0;s.now=s.now+.01
 check(s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'phase-ended').allow and s.bot.ohaSupportAdvanceReceipt==nil,
   'phase-ended expired safe actor releases old receipt before feature scope closes')
 check(s.j.GetSideSupportAdvanceDecision(s.bot,s.vector(-5900,5100),s.enemies,nil,'new-entry')==nil,
   'after closure there is no new support owner or post-phase entry lease')
end
do
 local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202);s.harm=300;installNative(s) -- synthetic mandatory budget
 s.j.GetDefenseTeleportDuty=function() return {} end
 check(s.env.GetDesire()==0,'existing actual defense TP duty keeps its own native owner')
 s.j.GetDefenseTeleportDuty=nil;s.j.GetSideSupportPeel=function() return s.foe end
 check(s.env.GetDesire()==0,'in-place checked emergency peel belongs to Lane, not a parallel native retreat')
end
do
 local s=fixture();s:sample();local point=s.vector(-5934.440918,4899.687988)
 local plain=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 local calls=s.calls;local lines={}
 s.env.GetScriptDirectory=function() return 'bots' end
 s.env.require=function(name)
   assert(name=='bots/FunLib/engine_probe')
   return {Emit=function(_,_,_,_,...)
     local fields={...};for i,v in ipairs(fields) do fields[i]=tostring(v) end
     lines[#lines+1]=table.concat(fields,' ')
   end}
 end
 s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
 local traced=s.j.GetSideSupportAdvanceDecision(s.bot,point,s.enemies,nil,'side-pressure-step')
 check(traced.kind==plain.kind and traced.allow==plain.allow and s.calls==calls,
   'candidate diagnostics do not rerun the risk model or change qualification')
 check(#lines==1 and lines[1]:find('point=-5934.441,4899.688',1,true)
   and lines[1]:find('origin=',1,true) and lines[1]:find('core=',1,true)
   and lines[1]:find('path=1:',1,true),
   'vetoed or accepted candidates expose the original point and already computed path risk')
end
print('PASS support-advance post-phase closure '..checks..' cumulative checks')

do
 local s=fixture();s:sample();s.core.loc=s.vector(-6241,3941);s.bot.loc=s.vector(-6237,4202);s.harm=300;installNative(s) -- synthetic mandatory budget
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,s.bot.loc,'exit')
 local prior=s.bot.ohaSupportAdvanceReceipt;s.phase=false;s.now=prior.deadline+.1
 local d=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'arrived-after-phase')
 check(d and d.noExit and d.knownUnsafe and s.env.GetDesire()==1 and s.bot.ohaSupportAdvanceReceipt==prior,
   'post-phase arrival does not mint another Lane exit while the actual actor remains unsafe')
end
print('PASS support-advance final closure '..checks..' cumulative checks')

-- Entire live post-phase continuation: real risk adapter, real Yield validator,
-- real Contact dispatcher and original Lane Move; visible enemy remains present.
do
 local s=fixture();s:sample();s.bot.loc=s.vector(0,0);s.core.loc=s.vector(-500,0);s.foe.loc=s.vector(500,0)
 local exit=s.vector(-540,0)
 s.j.RecordSideSupportAdvance(s.bot,'support-yield',s.bot.loc,exit,'exit')
 local receipt=s.bot.ohaSupportAdvanceReceipt
 s.bot.ohaSideLaneYield={point=exit,issuedAt=s.now,expires=receipt.deadline,avoidControl=true}
 s.phase=false;s.now=s.now+.1
 s.bot.DistanceFromFountain=function() return 5000 end
 s.bot.WasRecentlyDamagedByAnyHero=function() return false end
 s.bot.WasRecentlyDamagedByTower=function() return false end
 s.j.IsInRange=function(a,b,r) return s.j.GetLocationToLocationDistance(a.loc,b.loc)<=r end
 s.env.GetLaneFrontLocation=function() return s.vector(0,0) end
 local tower=s.unit(-1000,0);s.env.GetTower=function() return tower end
 s.j.GetVisibleThreatAt=function(_,enemies,point,seconds,check,burst,details)
   local risk=math.sqrt((s.foe.loc.x-point.x)^2+(s.foe.loc.y-point.y)^2)<=600
   if details then for _,foe in ipairs(enemies) do details[foe]={damage=risk and 20 or 0,control=risk,contacts=risk and 1 or 0} end end
   return risk and 20 or 0,risk,risk and 1 or 0
 end
 local yieldCode=section(src,'function J.GetSideLaneYieldPoint(', '-- Reuse the existing pressure-fallback anchor')
 setfenv(assert(loadstring(yieldCode)),s.env)()
 local response=section(src,'function J.GetSideLaneContactResponse(', 'function J.HasRecentlySeenFightUltimate(')
 s.env.GetScriptDirectory=function() return 'bots' end
 s.cue='windup' -- synthetic actual windup for this owner continuation boundary
 setfenv(assert(loadstring(response)),s.env)()
 local decision=s.j.GetSideSupportAdvanceDecision(s.bot,nil,s.enemies,nil,'live-post-phase')
 check(decision.knownUnsafe and decision.kind=='exit','real post-phase actor remains known unsafe while existing exit stays live')
 s.env.bot=s.bot;s.env.nInRangeEnemy=s.enemies;s.env.supportDecision=decision;s.env.supportExit=true
 s.env.TraceLaneDecision=function() end;s.env.TraceSideTowerApproach=function() end;s.env.LaneCamp={Cancel=function() end}
 local moves=0;s.bot.Action_MoveToLocation=function(_,point) check(point==exit,'only the original post-phase point may execute');moves=moves+1 end
 local contact=section(laneSource,'	if not local_mode_laning_generic and J.GetSideLaneYieldPoint then','	if bot:IsDisarmed() then')
 local dispatch=section(laneSource,'local function IssueSideLaneYield(', '-- Main Lane creep approach')
 setfenv(assert(loadstring(dispatch..'return function() '..contact..' error("live exit fell through") end')),s.env)()()
 check(moves==1 and s.bot.ohaSupportAdvanceReceipt==receipt and receipt.deadline==s.bot.ohaSideLaneYield.expires,
   'visible enemy does not block actual post-phase exit execution or renew the original deadline')
end
print('PASS support-advance full post-phase dispatcher '..checks..' cumulative checks')

-- The native movement API measures XY distance, while Vector:Normalized()
-- includes Z. Exercise the real production helper so flat fixture Vectors
-- cannot conceal shifted route samples when a lane point carries another Z.
local function nativeVector3D(x,y,z)
 local p=newproxy(true);local mt=getmetatable(p)
 mt.__index={x=x,y=y,z=z or 0}
 mt.__index.Normalized=function(a)
  local length=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)
  return nativeVector3D(a.x/length,a.y/length,a.z/length)
 end
 mt.__add=function(a,b) return nativeVector3D(a.x+b.x,a.y+b.y,a.z+b.z) end
 mt.__sub=function(a,b) return nativeVector3D(a.x-b.x,a.y-b.y,a.z-b.z) end
 mt.__mul=function(a,b) return nativeVector3D(a.x*b,a.y*b,a.z*b) end
 return p
end
local vectorTowards=section(src,'function J.VectorTowards(', 'function J.VectorAway(')
local function routeScene(z,endpointZ)
 local s=fixture();s:sample();s.enemies={};s.harm=0;s.control=false
 s.bot.loc=nativeVector3D(0,0,z);s.endpoint=nativeVector3D(480,0,endpointZ)
 s.env.Vector=nativeVector3D
 setfenv(assert(loadstring(vectorTowards)),s.env)()
 s.samples={}
 s.env.IsLocationPassable=function(point)
  s.samples[#s.samples+1]=point
  return not s.blockedAt or not s.blockedAt(point)
 end
 return s
end
do
 for _,zs in ipairs({{128,320},{384,0},{0,0}}) do
  local s=routeScene(zs[1],zs[2])
  local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.endpoint,s.enemies,nil,'last-hit-position')
  check(d.allow,'covered resource route keeps its original qualification with either native Z direction')
  check(#s.samples==4,'qualification retains all four original route samples')
  for i,p in ipairs(s.samples) do
   check(type(p)=='userdata' and math.abs(p.x-120*i)<.00001 and p.y==0,
     'each actual route check uses the exact XY fraction, independent of native Z')
   check(math.abs(p.z-(zs[1]+(zs[2]-zs[1])*i/4))<.00001,
     'intermediate native Z is interpolated without changing the planar route')
  end
  check(s.samples[4]==s.endpoint,'final qualification preserves the original native endpoint reference')
 end
end
do
 for _,kind in ipairs({'blocked','dark','damage','control','last-seen'}) do
  local s=routeScene(384,0)
  local function first(point) return math.abs(point.x-120)<.00001 end
  if kind=='blocked' then s.blockedAt=first end
  if kind=='dark' then s.env.IsLocationVisible=function(point) return not first(point) end end
  if kind=='last-seen' then s.j.GetLastSeenEnemiesNearLoc=function(point) return first(point) and {99} or {} end end
  if kind=='damage' or kind=='control' then
   s.j.GetVisibleThreatAt=function(_,_,point)
    if first(point) then return kind=='damage' and 500 or 200,kind=='control',kind=='control' and 2 or 1 end
    return 0,false,0
   end
  end
  local d=s.j.GetSideSupportAdvanceDecision(s.bot,s.endpoint,s.enemies,nil,'last-hit-position')
  check(not d.allow,kind..' at the true first quarter must prevent the original resource approach')
  check(s.bot.ohaSupportAdvanceReceipt==nil,kind..' rejection creates no movement ownership or order')
 end
end
do
 local s=routeScene(384,0)
 -- Explicit synthetic obstruction, not a claim about the historical map.
 s.blockedAt=function(point) return point.x>90 and point.x<100 end
 local old=s.j.VectorTowards(s.bot.loc,s.endpoint,120)
 check(old.x>90 and old.x<100,'the unchanged production helper reproduces the displaced old sample')
 check(s.j.GetSideSupportAdvanceDecision(s.bot,s.endpoint,s.enemies,nil,'last-hit-position').allow,
   'a synthetic obstruction only at the displaced sample cannot veto the different actual XY route samples')
end
print('PASS support-advance planar route '..checks..' cumulative checks')

-- An intact own tower is not a direction: both a front retreat and a
-- return from home can approach it. Exercise the real adapter with a tower.
for _,axis in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
 local function scenario(previous,current)
  local s=fixture()
  local function at(n) return s.vector(n*axis[1],n*axis[2]) end
  s.bot.loc,s.core.loc,s.foe.loc=at(900),at(previous),at(1200)
  local own=s.unit(2000*axis[1],2000*axis[2])
  s.env.GetTower=function() return own end
  s.j.GetTeamFountain=function() return at(-6000) end
  s:sample();s.core.loc=at(current)
  s.bot.Action_MoveToLocation=function() error('qualification must not issue movement') end
  local d=s.j.GetSideSupportAdvanceDecision(s.bot,at(950),s.enemies,nil,'side-pressure-step')
  check(s.bot.ohaSupportAdvanceReceipt==nil,'direction observation cannot create an action receipt')
  return d
 end
 local inbound=scenario(1000,1100)
 check(inbound.withdrawing==false and inbound.allow and inbound.current.cover,
  'a returning core behind its own tower is advancing from home and may provide real timely cover')
 local leaving=scenario(1100,1000)
 check(leaving.withdrawing==true and not leaving.allow,
  'a core actually moving homeward still cannot promise cover despite remaining in Lane')
 local staying=scenario(1100,1100)
 check(staying.withdrawing==false and staying.allow,'stationary actual cover remains eligible')
 local distant=scenario(-5000,-4900)
 check(distant.withdrawing==false and not distant.allow and not distant.current.cover,
  'a distant returning core still cannot cover merely because its direction is corrected')
end
print('PASS support-advance returning-core direction '..checks..' cumulative checks')
