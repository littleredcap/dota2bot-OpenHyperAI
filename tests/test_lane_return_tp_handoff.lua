-- Actual return planner, helper and consumer; explicit public world fixtures.
local function read(path)
 local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function cut(s,a,z)
 local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local function yes()return true end
local function no()return false end
local function empty()return {}end
local tests=read('tests/test_7_42_laning_decisions.lua')
local base=assert(loadstring(tests:sub(1,assert(tests:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local setup=cut(tests,"    local tpStart = assert(source:find('X.ConsiderItemDesire[\"item_tpscroll\"] = function'",'    env.GetTower().x = 300')
local create=setfenv(assert(loadstring('return function(state,env,bot,source,j)\n'..setup..'\nreturn teleport end')),
 setmetatable({yes=yes,no=no,empty=empty},{__index=_G}))()
local source=read('bots/ability_item_usage_generic.lua')
local shared=read('bots/FunLib/jmz_func.lua')
local checks=0
local function check(v,msg)checks=checks+1;assert(v,msg)end
local function fixture()
 local s,e,_,_,b=base(false,false);local j=e.J
 local tp=create(s,e,b,source,j)
 s.atBase,s.mode,s.hp,s.mp,s.pressure=true,3,.85,.5,false
 s.enemyGap=1800
 j.GetMP=function()return s.mp end
 b.GetAssignedLane=function()return s.lane or 3 end
 b.GetActiveMode=function()return s.mode end
 e.BOT_MODE_LANING,e.BOT_MODE_ROAM,e.BOT_MODE_RETREAT,e.BOT_MODE_RUNE,e.BOT_MODE_FARM=1,3,4,7,17
 e.GetGameMode=function()return s.midOnly and 21 or 1 end;e.GAMEMODE_1V1MID,e.GAMEMODE_MO=21,23
 j.IsInLaningPhase=function()return s.laning~=false end
 j.GetLastSeenEnemiesNearLoc=function(_,radius)return s.enemyGap<=radius and {7}or{}end
 j.GetEnemiesNearLoc=empty
 j.GetPostFightDuty=function()if s.duty then return 'clear',s.duty end end
 e.GetIncomingTeleports=function()return s.incoming or{}end
 e.GetTeamForPlayer=function()return 3 end;e.GetOpposingTeam=function()return 3 end
 e.IsLocationVisible=yes;e.IsLocationPassable=function()return not s.blocked end
 j.GetLocationToLocationDistance=function(a,c)return math.abs(a-c)end
 setfenv(assert(loadstring(cut(shared,'function J.CanCommitToLaneTeleport(',
  '-- Route only on information our team can observe.'))),e)()
 s.bot,s.j,s.env,s.teleport=b,j,e,tp
 return s
end
do
 local s=fixture();local point,allowed=s.env.X.GetLaningTPLocation(s.bot,5500,s.bot:GetLocation())
 check(allowed and s.j.CanReturnToLaneByTeleport(s.bot,point,4600),'the original actual return predicate allows this recovered side laner')
 local d,p=s.teleport()
 check(d>0 and p==point,'Roam return must be evaluated by the same safe return predicate instead of a second recovery threshold')
end
do
 local s=fixture();s.hp,s.mp,s.enemyGap=1,.9,1300
 local point,ok=s.env.X.GetLaningTPLocation(s.bot,5500,s.bot:GetLocation())
 check(ok and s.j.CanReturnToLaneByTeleport(s.bot,point,4600),'the original 1100 return safety is clear')
 check(not s.j.CanCommitToLaneTeleport(s.bot,point,true),'a second default circle would reject a different situation')
 local d,p=s.teleport();check(d>0 and p==point,'the final ordinary return rechecks the original predicate and radius')
end
for _,lane in ipairs({1,3})do for _,mode in ipairs({1,3,4,13,17})do
 local s=fixture();s.lane,s.mode=lane,mode
 check(s.teleport()>0,'the same actual side return is not gated by the engine current mode')
end end
for _,mode in ipairs({1,3})do
 local s=fixture();s.mode,s.hp,s.mp=mode,1,1
 s.bot.ohaMidCover={expires=s.time+10}
 check(s.teleport()==0,'a real assigned cover cannot be overwritten by an otherwise qualified ordinary lane return')
end
for _,kind in ipairs({'health','mana','near-enemy','blocked','pre-game','rune','mid-only','outside-phase','away'})do
 local s=fixture()
 if kind=='health'then s.hp=.79
 elseif kind=='mana'then s.mp=.34
 elseif kind=='near-enemy'then s.enemyGap=1000
 elseif kind=='blocked'then s.blocked=true
 elseif kind=='pre-game'then s.time=-1
 elseif kind=='rune'then s.mode=7
 elseif kind=='mid-only'then s.midOnly=true
 elseif kind=='outside-phase'then s.time=600;s.mode=3
 elseif kind=='away'then s.atBase=false end
 check(s.teleport()==0,'unsafe/unavailable original return still rejects '..kind)
end
do
 local s=fixture();local point,ok=s.env.X.GetLaningTPLocation(s.bot,5500,s.bot:GetLocation());check(ok)
 s.incoming={{playerid=7,location=point,time_remaining=2}}
 check(s.teleport()==0,'the actual incoming-enemy TP gate invalidates a previously safe destination')
end
do
 local s=fixture();local original=s.j.CanReturnToLaneByTeleport;local seen=0
 s.j.CanReturnToLaneByTeleport=function(...)
  seen=seen+1;if seen==2 then s.hp=.5 end
  return original(...)
 end
 check(s.teleport()==0,'the final consumer rechecks current readiness rather than trusting an earlier safe candidate')
 check(#s.orders==0,'return consideration never submits or owns an action')
end
local function itemConsumer(s)
 local b,j,e=s.bot,s.j,s.env
 local item={IsNull=no,IsPassive=no,IsHidden=no,IsTrained=yes,IsActivated=yes,
  IsFullyCastable=function()return not s.unavailable end,GetName=function()return 'item_tpscroll'end}
 b.GetItemInSlot=function(_,slot)return slot==15 and item or nil end
 b.Action_UseAbilityOnLocation=function(_,used,point)
  check(used==item,'the original selected scroll is used');s.orders[#s.orders+1]={'teleport',point}
 end
 local a=assert(shared:find('function J.CanCastAbility(ability)',1,true))
 local z=assert(shared:find('\nfunction J.',a+20,true))
 setfenv(assert(loadstring(shared:sub(a,z-1))),e)()
 dofile('tests/helpers/action_owner.lua')(e,j)
 j.CanStartTeleportHere=function()return not s.originUnsafe end
 j.CanLandByTeleport=function()return not s.landingUnsafe end
 j.TraceLaneTeleport=function()s.receipts=(s.receipts or 0)+1 end
 e.combatItems={};e.concealmentFade={};e.bDebugMode=false;e.X.IsItemInStash=no
 setfenv(assert(loadstring(cut(source,'function X.SetUseItem(', 'function X.IsWithoutSpellShield('))),e)()
 local consider=setfenv(assert(loadstring(cut(source,'local function ConsiderItemSlot(',
  'local function EmitOuterTP(')..'\nreturn ConsiderItemSlot')),e)()
 local submit=setfenv(assert(loadstring(cut(source,'local function UseConsideredItem(',
  'local function ItemUsageComplement(')..'\nreturn UseConsideredItem')),e)()
 return consider,submit
end
for _,kind in ipairs({'normal','unavailable','origin-unsafe','landing-unsafe'})do
 local s=fixture();local consider,submit=itemConsumer(s)
 s.unavailable=kind=='unavailable';s.originUnsafe=kind=='origin-unsafe';s.landingUnsafe=kind=='landing-unsafe'
 local choice=consider(15,false,false,false)
 check(#s.orders==0,'the actual item selection is read-only')
 if kind=='normal'then
  check(choice and choice.motive=='出去发育','the ordinary actual item selector receives the valid recovered return')
  submit(choice)
  check(#s.orders==1 and s.receipts==1 and s.j.CurrentActionSubmission(s.bot).method=='Action_UseAbilityOnLocation',
   'one real item dispatcher records the scroll only after the actual API boundary')
 else check(not choice and #s.orders==0,'original item availability and channel/landing boundaries still reject '..kind)end
end
print('PASS: '..checks..' actual lane return TP handoff checks')
