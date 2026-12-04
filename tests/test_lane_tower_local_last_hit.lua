-- Real tower consumer + ordinary picker/ownership + full approach adapter.
-- Replay gives the missing-set geometry; forecast/risk budgets are fixtures.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(text,first,last)
 local a=assert(text:find(first,1,true),first)
 return text:sub(a,assert(text:find(last,a,true),last)-1)
end
local src=read('bots/FunLib/jmz_func.lua')
local lane=read('bots/mode_laning_generic.lua')
local existing=read('tests/test_lane_creep_approach.lua')
local base=assert(loadstring(existing:sub(1,assert(existing:find("run('actual old visible",1,true))-1)..'\nreturn fixture'))()
local attack=section(src,'local function LaneAttackDamage(', 'function J.IsFinishingLaningAttack(')
local picker=section(src,'local function GetLaneAttackers(', 'function J.GetWardTravelLastHit(')
local ownership=section(src,'function J.CanSupportTakeLaneLastHit(', 'function J.CanSecureLaneCreepWithSpell(')
local wave=section(src,'function J.GetTowerCoveredLaneCreeps(', '-- When one side laner')
local issue=section(src,'function J.IssueLaningAttack(', 'local function GetLaneAttackers(')
local selected=section(lane,'\tif holdTower ~= nil then', '\tlocal attackTarget = bot:GetAttackTarget()')
local a=lane:find('local function TryTowerLocalLastHit(',1,true)
local localHit=a and section(lane,'local function TryTowerLocalLastHit(', 'local function IssueTowerWaveMove(') or ''
local timing=dofile('bots/FunLib/attack_timing.lua')
local checks=0
local function check(v,msg) checks=checks+1;assert(v,msg) end
local function scene()
 local s=base();local bot,j,e=s.bot,s.j,s.env
 s.now,s.lane,s.core,s.recentIDs,s.enemies,s.harm=572.57,3,false,{},{},0
 bot.range,bot.damage=400,80
 local near=s.creep;near.loc=e.Vector(-110,0);near.hp=71
 local other=s.unit('other-melee',-88,0);other.creep=true;other.hp=209
 other.name='npc_dota_creep_badguys_melee'
 local ranged=s.unit('tower-ranged',340,0);ranged.creep=true;ranged.hp=312
 ranged.name='npc_dota_creep_badguys_ranged'
 local tower=s.unit('own-t1',1375,0);tower.building=true;tower.team=2
 s.creeps={other,near,ranged};s.owners={};s.tower=tower
 for _,u in ipairs(s.creeps) do
  u.GetHealthRegen=function()return 0 end
  u.GetIncomingTrackingProjectiles=function()return {} end
 end
 j.IsCore=function(u)return u==bot and s.core or u.core==true end
 j.GetAlliesNearLoc=function()return s.owners end
 j.GetAttackProDelayTime=function()return .35,.18,s.wait or 0 end
 j.GetTotalAttackWillRealDamage=function()return s.incoming or 0 end
 j.CanNotUseAction=function()return bot.using or bot.casting or bot.channeling end
 bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.creeps or s.allied end
 bot.GetNearbyHeroes=function()return {} end
 bot.GetNearbyTowers=function()return {} end
 bot.NumQueuedActions=function()return s.queued or 0 end
 bot.SetTarget=function(_,u) s.selectedTarget=u end
 local previous=e.require
 e.require=function(path)
  if path=='bots/FunLib/attack_timing' then return timing end
  return previous(path)
 end
 e.GetBot=function()return bot end
 e.BOT_MODE_NONE=0;e.BOT_ACTION_TYPE_ATTACK=4
 e.GetTower=function()return s.wrongTower and {} or tower end
 e.laneTierOne={[3]=3};e.botAssignedLane=3;e.bot=bot
 e.holdTower=tower;e.nInRangeEnemy=s.enemies;e.underPressure=false
 e.LaneCreepApproachEnabled=function(purpose)return j.UsesSideLaneCreepApproach(bot,s.lane,purpose)end
 e.TraceLaneThinkResult=function()end
 e.TraceSideTowerApproach=function()end
 e.TraceLaneDecision=function(kind,target)s.trace={kind,target}end
 e.TrySideTowerResidentShot=function()return false end
 e.ShootAtLaneClash=function()return false end
 e.IssueTowerWaveMove=function()error('local collection must not create a move')end
 e.IssueModeLaneAttack=function()error('local collection must use the original last-hit issue')end
 for _,name in ipairs({'GetLaningTowerJointHit','TryClearTowerSiege','GetTowerRangedPrepareStep',
  'GetLaningDenyTarget','GetSideLaneCoverAttack','GetSideLanePressureTarget'}) do j[name]=function()end end
 j.AdjustLocationWithOffsetTowardsFountain=function()return bot:GetLocation()end
 dofile('tests/helpers/lane_move_owner.lua')(e)
 setfenv(assert(loadstring(attack..'\n'..picker..'\n'..ownership..'\n'..wave..'\n'..issue)),e)()
 -- The tower's optional work is irrelevant to this window; keep these ordinary
 -- resource/ownership functions real, including their forecast and priority.
 j.GetTowerRangedPrepareStep=function()end
 j.GetSideTowerResidentShot=function()end
 s.run=setfenv(assert(loadstring(localHit..'\nreturn function() '..selected..' end')),e)()
 s.near,s.ranged,s.other=near,ranged,other
 return s
end
do
 local s=scene()
 local filtered,covered=s.j.GetTowerCoveredLaneCreeps(s.bot,s.tower,s.creeps,{},true)
 check(covered and #filtered==1 and filtered[1]==s.ranged,'real tower filter must reproduce the local resource omission')
 s.run()
 check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,
  'an already reachable qualified local last hit must not disappear behind the tower wave filter')
 check(s.bot.ohaLaningAttackTarget==s.near and s.bot.ohaLaningAttackOrder~=nil,
  'the original Issue records the actual shot receipt, not a parallel command')
 check(s.trace[1]=='tower-local-last-hit','the new trace describes an issued local shot')
 check(#s.creeps==3 and #filtered==1,'ordinary local collection does not relabel or mutate tower coverage')
 s.run();check(#s.orders==1,'the next tower callback preserves this pending shot without a duplicate order')
end
for _,kind in ipairs({'core-owns','hidden','dead','immune','too-far','not-lethal','dies-before-impact',
 'attack-recovery','danger','unknown-risk','unknown-effects','low-health','queue','cast','channel','tp',
 'pressure','supply','recovery','covered-recovery','switch-off','other-tower','mid'}) do
 local s=scene();local j,bot,e=s.j,s.bot,s.env
 if kind=='core-owns' then
  local core=s.unit('core',-100,0);core.team=2;core.core=true;core.damage=100
  s.owners={core}
 elseif kind=='hidden' then
  s.near.hidden=true
  s.near.GetHealth=function()error('hidden creep health read')end
  s.near.GetLocation=function()error('hidden creep location read')end
  -- The original tower filter also sees raw local units. Keep this hidden
  -- test at the new helper boundary, after that existing producer.
  j.GetTowerCoveredLaneCreeps=function()return {s.ranged},true end
 elseif kind=='dead' then s.near.invalid=true
 elseif kind=='immune' then s.near.attackable=false
 elseif kind=='too-far' then s.near.loc=e.Vector(-550,0)
 elseif kind=='not-lethal' then s.near.hp=260
 elseif kind=='dies-before-impact' then s.incoming=72
 elseif kind=='attack-recovery' then s.wait=.6
 elseif kind=='danger' then s.harm=600
 elseif kind=='unknown-risk' then s.heroMissing=true
 elseif kind=='unknown-effects' then bot.mods.modifier_warlock_fatal_bonds=true
 elseif kind=='low-health' then bot.hp=500
 elseif kind=='queue' then s.queued=1
 elseif kind=='cast' then bot.casting=true
 elseif kind=='channel' then bot.channeling=true
 elseif kind=='tp' then bot.mods.modifier_teleporting=true
 elseif kind=='pressure' then e.underPressure=true
 elseif kind=='supply' or kind=='recovery' then e.holdReason=kind
 elseif kind=='covered-recovery' then e.coveredRecovery=true
 elseif kind=='switch-off' then j.Customize.TestSideLaneCreepApproach=false
 elseif kind=='other-tower' then s.wrongTower=true
 elseif kind=='mid' then s.lane=2 end
 s.run()
 for _,order in ipairs(s.orders) do check(order[1]~='attack','no new local shot for '..kind)end
 check(bot.ohaLaningAttackTarget==nil,'a rejected local candidate creates no pending-shot identity: '..kind)
end
do
 local s=scene();s.bot.target=s.near;s.bot.attacking=true
 s.run();check(#s.orders==0,'a real unfinished creep swing outside the tower filter is preserved')
end
do
 local s=scene();s.bot.target=s.near;s.bot.attacking=true
 s.bot.GetBoundingRadius=function()return 24 end
 s.near.GetBoundingRadius=function()return 16 end
 s.near.loc=s.env.Vector(-416,0)
 s.j.AdjustLocationWithOffsetTowardsFountain=function()return s.env.Vector(300,0)end
 s.run();check(#s.orders==0,
  'a necessary physical-contact swing outside base range must not be replaced by tower hold movement')
 s.near.hp=209
 s.bot.ohaLaningAttackTarget=s.near;s.bot.ohaLaningAttackPreviousShot=s.bot:GetLastAttackTime()
 local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
 check(not d.allow and d.kind=='protected' and d.reason=='unreleased-lane-attack',
  'the same contact range protects a matching unreleased own shot before any new resource qualification')
end
for _,kind in ipairs({'outside-contact','unknown-hull','no-windup'})do
 local s=scene();s.bot.target=s.near;s.bot.attacking=kind~='no-windup'
 s.bot.GetBoundingRadius=function()return 24 end
 s.near.GetBoundingRadius=function()return kind~='unknown-hull' and 16 or nil end
 s.near.loc=s.env.Vector(kind=='outside-contact' and -441 or -416,0)
 check(not s.j.IsFinishingLaningAttack(s.bot,s.near),
  'the contact repair grants no new finishing protection for '..kind)
end
do
 local s=scene()
 s.bot.GetBoundingRadius=function()return 24 end
 s.near.GetBoundingRadius=function()return 16 end
 s.near.loc=s.env.Vector(-416,0)
 local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
 local rear=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.env.Vector(5,0),nil,s.enemies,'lane-last-hit')
 s.run();check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,
  'an idle in-contact tower last hit must pass the final same-point qualification')
 check(d.allow and d.kind=='in-range','actual contact is recognized by the complete unchanged safety model')
 check(not rear.allow and rear.reason=='no-resource-progress',
  'stepping away while still physically in range cannot borrow the stationary contact exception')
end
for _,kind in ipairs({'unknown-hull','outside-contact','danger','unknown-risk','core-owned'})do
 local s=scene()
 s.bot.GetBoundingRadius=function()return 24 end
 s.near.GetBoundingRadius=function()return kind~='unknown-hull' and 16 or nil end
 s.near.loc=s.env.Vector(kind=='outside-contact' and -441 or -416,0)
 if kind=='danger' then s.harm=600 end
 if kind=='unknown-risk' then s.heroMissing=true end
 if kind=='core-owned' then
  local core=s.unit('core',-400,0);core.team=2;core.core=true;core.damage=100;s.owners={core}
 end
 s.run();check(#s.orders==0 and s.bot.ohaLaningAttackTarget==nil,
  'same-point physical contact does not bypass safety, ownership or range evidence: '..kind)
end
do
 local s=scene();s.core=true;s.bot.range=150
 s.bot.GetBoundingRadius=function()return 24 end
 s.near.GetBoundingRadius=function()return 16 end
 s.near.loc=s.env.Vector(-188,0)
 local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
 check(d.allow and d.kind=='in-range' and #s.orders==0,
  'the shared melee qualifier recognizes actual contact without giving a native core a new Lua attack')
end
do
 local s=scene();s.near.loc=s.env.Vector(440,0);s.ranged.hp=50
 s.run();check(#s.orders==1 and s.orders[1][2]==s.ranged,
  'the original qualified immediate tower last hit retains priority')
end
do
 local s=scene();s.ranged.hp=120
 s.j.GetTotalAttackWillRealDamage=function(target,eta)
  return target==s.ranged and eta>.5 and 50 or 0
 end
 s.run();check(#s.orders==0,'an existing real tower shot reservation keeps its next attack window')
end
do
 local s=scene();s.j.IssueOwnedAction=function()end
 s.run();check(#s.orders==0 and s.bot.ohaLaningAttackTarget==nil and not s.trace,
  'a missing actual receipt is neither an issued shot nor a new pending owner')
end
print('PASS real tower local resource handoff '..checks..' checks')
