-- Full Ward consumer with the real support adapter and shared action observer.
-- Risk is a synthetic boundary, never R204's unrecorded historical ward route.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local s=read('tests/test_side_support_advance.lua')
local edge=assert(s:find('-- Whole production adapter',1,true))
local fixture=assert(loadstring(s:sub(1,edge-1)..'\nreturn fixture'))()
local total=0
local function check(x,message)total=total+1;assert(x,message)end
local function case()
 local s=fixture();s:sample();s.control=false;s.harm=0;s.enemies={};s.bot.mode=22;s.bot.action=1
 s.bot.name='npc_dota_hero_shadow_shaman';s.orders={};s.clears=0;s.spells={};s.leave=true
 local j,env=s.j,s.env;j.Customize.TestSideSupportWardWork=true
 local spot={location=s.vector(s.bot.loc.x+1800,s.bot.loc.y)};s.spot=spot
 local item={GetName=function()return s.itemName or 'item_ward_observer'end,IsNull=function()return false end,
  GetToggleState=function()return s.toggle==true end}
 s.item=item;s.bot.GetItemInSlot=function(_,n)if n==0 then return s.item end end
 s.bot.GetActiveModeDesire=function()return .9 end
 s.bot.IsInvulnerable=function()return false end;s.bot.IsHero=function()return true end;s.bot.IsIllusion=function()return false end
 s.bot.WasRecentlyDamagedByAnyHero=function()return false end
 s.bot.NumQueuedActions=function()return s.queued or 0 end
 s.bot.HasModifier=function(_,name)return name=='modifier_teleporting' and s.tp==true end
 s.bot.Action_MoveToLocation=function(_,p)s.orders[#s.orders+1]=p;s.bot.action=2 end
 s.bot.Action_AttackUnit=function(_,target)s.bot.target=target;s.bot.action=4 end
 s.bot.Action_ClearActions=function()s.clears=s.clears+1;s.bot.action=1 end
 s.bot.Action_UseAbilityOnLocation=function(_,a,p)s.spells[#s.spells+1]={a,p}end
 s.bot.Action_UseAbilityOnEntity=function(_,a,t)s.spells[#s.spells+1]={a,t}end
 j.GetPosition=function()return 5 end;j.CanCastAbility=function(a)return a~=nil end
 j.CanNotUseAction=function()return false end;j.CanLeaveLane=function()return s.leave end
 j.IsDefending=function()return false end;j.IsGoingOnSomeone=function()return false end;j.IsRealInvisible=function()return false end
 j.HasSentryCoverage=function()return s.covered==true end
 j.HoldLaningAttack=function()error('a qualification must never call the attack cancellation mutator')end
 j.IsValid=function(u)return u~=nil end;j.IsAttacking=function()return s.windup==true end
 j.GetAttackRangeToTarget=dofile('bots/FunLib/attack_timing.lua').Reach
 j.IsInRange=function(u,v,range)return j.GetLocationToLocationDistance(u.loc,v.loc)<=range end
 local src=read('bots/FunLib/jmz_func.lua')
 local first=assert(src:find('function J.IsFinishingLaningAttack(',1,true))
 local last=assert(src:find('function J.IssueLaningAttack(',first,true))
 setfenv(assert(loadstring(src:sub(first,last-1))),env)()
 first=assert(src:find('function J.HasPendingLaningLastHit(',1,true))
 last=assert(src:find('function J.HoldLaningAttack(',first,true))
 setfenv(assert(loadstring(src:sub(first,last-1))),env)()
 j.GetWardTravelLastHit=function()return nil end
 j.RecordSentryOrder=function()s.sentryRecorded=true end;j.IsModeTurbo=function()return false end
 j.Item={GetSentryCharges=function()return 1 end}
 j.Utils.IsTeamPushingSecondTierOrHighGround=function()return false end;j.Utils.CountEnemyHeroesNear=function()return 0 end
 j.Utils.IsBotThinkingMeaningfulAction=function()s.busyChecks=(s.busyChecks or 0)+1;return s.busy or false end
 env.GetBot=function()return s.bot end;env.GetTeam=function()return 2 end;env.GetOpposingTeam=function()return 3 end
 env.GetAncient=function()return s.core end;env.GetTeamPlayers=function()return {} end
 env.BOT_MODE_WARD=22;env.BOT_MODE_RUNE=7;env.BOT_MODE_DEFEND_ALLY=18
 env.BOT_MODE_DESIRE_NONE=0;env.BOT_MODE_DESIRE_VERYHIGH=.9;env.BOT_MODE_DESIRE_ABSOLUTE=1
 env.RemapValClamped=function(v,a,b,c,d)return c+(d-c)*math.max(0,math.min(1,(v-a)/(b-a)))end
 env.RandomVector=function()return s.vector(s.randomOffset or 0,0)end
 local W={GetAvailabeObserverWardSpots=function()return {s.spot}end,GetClosestObserverWardSpot=function()return s.spot end,
  GetPossibleSentryWardSpots=function()return s.sentrySpot and {s.sentrySpot} or {}end,GetClosestSentryWardSpot=function()return s.sentrySpot end,
  IsOtherWardClose=function()return s.nearWard==true end}
 local prior=env.require or require
 env.require=function(p)
  if p=='bots/FunLib/jmz_func'then return j end
  if p=='bots/FunLib/aba_ward_utility'then return W end
  if p=='bots/Customize/general'then return j.Customize end
  return prior(p)
 end
 setfenv(assert(loadfile('bots/mode_ward_generic.lua')),env)()
 return s
end
local function upvalue(f,key)
 for i=1,100 do local name,value=debug.getupvalue(f,i);if name==key then return value end;if not name then break end end
 error('missing production upvalue '..key)
end
local function work(s)return upvalue(upvalue(s.env.Think,'QueryWardWork'),'wardWork')end
local function started()
 local s=case();check(s.env.GetDesire()>0,'safe original ward bid');s.env.Think()
 check(#s.orders==1 and work(s),'only actual submission publishes the actual Ward segment')
 return s
end

do
 local s=case();check(s.env.GetDesire()>0,'safe existing ward candidate has a bid')
 s.dark=true;s.env.Think()
 check(#s.orders==0,'a route becoming unobserved after selection must not drive the old far Ward Move')
end
do
 local s=case();check(s.env.GetDesire()>0,'safe bid before lane coverage changes')
 s.leave=false;s.env.Think()
 check(#s.orders==0,'selected optional ward cannot leave after the core needs lane coverage')
end
for _,field in ipairs({'ohaIdleRecoveryUntil','ohaOuterTowerHoldUntil'}) do
 local s=started();local old=work(s);local now=s.now
 s.bot[field]=now+2
 check(s.env.GetDesire()==0,'the necessary '..field..' claim rejects a Ward bid')
 s.env.Think()
 check(s.clears==1 and #s.orders==1 and not work(s),
  'a late selected Ward Think releases its own obsolete move after '..field..' claims the bot')
 s=case();s.spot.location=s.vector(s.bot.loc.x+75,s.bot.loc.y)
 check(s.env.GetDesire()>0,'an in-range ward can be selected before a higher priority claim')
 s.bot[field]=s.now+2;s.env.Think()
 check(#s.spells==0,'an in-range ward cannot bypass a newer '..field..' claim during Think')
end
do
 local s=started();local duty=false
 s.j.GetDefenseTeleportDuty=function()return duty and {role='cover'} or nil end
 duty=true
 check(s.env.GetDesire()==0,'an actual defense TP commitment is a required duty before its old tower timer is armed')
 s.env.Think()
 check(s.clears==1 and #s.orders==1 and not work(s),'a committed defense TP releases only the older optional Ward move')
end
do
 local s=case();check(s.env.GetDesire()>0,'safe route bid')
 s.env.Think();check(#s.orders==1,'safe route has one actual Ward order')
 check(s.orders[1]~=s.spot.location and s.j.GetLocationToLocationDistance(s.bot.loc,s.orders[1])<=510,
  'actual dispatched endpoint must be the bounded qualified segment, not the distant original ward intent')
end
do
 local s=case();s.dark=true
 check(s.env.GetDesire()==0 and #s.orders==0,'unknown route cannot bid or issue an order')
 s=started();local old=work(s);local identity=s.j.CurrentActionSubmission(s.bot)
 s.now=s.now+.1;s.bot.loc=s.vector(s.bot.loc.x+100,s.bot.loc.y);s.env.Think()
 check(#s.orders==1 and s.j.CurrentActionSubmission(s.bot)==identity,'safe ongoing Ward segment is not resubmitted or pushed farther')
 check(work(s)==old and work(s).expires==old.expires,'fresh observations cannot renew the original segment budget')
 s=started();s.dark=true;s.busy=true;local seen=s.busyChecks or 0;s.env.Think()
 check(#s.orders==1 and s.clears==1 and work(s)==nil,'fresh unknown-point refusal cancels only its original actual order')
 check(s.busyChecks==seen,'a meaningful old movement cannot swallow the qualification refusal')
end
for _,state in ipairs({'channel','using','casting','tp','windup','queued'})do
 local s=started();local old=work(s);local expiry=old.expires
 s[state]=state=='queued' and 1 or true
 if state=='channel' or state=='using' or state=='casting' then s.bot[state]=true end
 if state=='windup'then
  s.bot.target=s.unit(s.bot.loc.x+50,s.bot.loc.y);s.bot.target.IsCreep=function()return true end
  s.bot.ohaLaningAttackTarget=s.bot.target;s.bot.ohaLaningAttackPreviousShot=s.bot:GetLastAttackTime()
 end
 s.dark=true;s.env.Think();s.env.OnEnd()
 check(#s.orders==1 and s.clears==0 and work(s)==old and old.expires==expiry,
  'unknown path cannot clear necessary '..state..' or renew the old segment')
 s[state]=state=='queued' and 0 or false
 if state=='channel' or state=='using' or state=='casting' then s.bot[state]=false end
 s.env.Think();check(s.clears==1 and work(s)==nil,'after '..state..' ends, stale unsafe Ward releases without issuing a new Move')
end
for _,hidden in ipairs({false,true})do
 local s=started();local target=s.unit(s.bot.loc.x+50,s.bot.loc.y);target.IsCreep=function()return true end
 local attack=s.j.IssueOwnedAction(s.bot,'real-pending-shot','Action_AttackUnit',target,true)
 s.bot.ohaLaningAttackTarget=target;s.bot.ohaLaningAttackOrder=attack
 s.bot.ohaLaningAttackPreviousShot=s.bot:GetLastAttackTime();s.bot.ohaLaningAttackOrderedAt=s.now;s.bot.ohaLaningAttackUntil=s.now+.5
 if hidden then
  target.hidden=true;target.GetLocation=function()error('never read a hidden pending target position')end
  target.GetHealth=function()error('never read hidden target health')end
 end
 s.dark=true;s.env.Think();s.env.OnEnd()
 check(#s.orders==1 and s.clears==0 and s.j.CurrentActionSubmission(s.bot)==attack and work(s),
  'real pending shot remains protected, visible='..tostring(not hidden))
 s.now=s.now+.6;s.env.Think()
 check(not work(s) and s.clears==0 and s.j.CurrentActionSubmission(s.bot)==attack,
  'ended original pending window releases stale Ward without cancelling or extending a newer attack')
end
do
 local s=started();local old=work(s);local goal=s.vector(s.bot.loc.x-100,s.bot.loc.y)
 local newer=s.j.IssueOwnedAction(s.bot,'other-work','Action_MoveToLocation',goal)
 s.dark=true;s.env.Think();s.env.OnEnd()
 check(s.clears==0 and s.j.CurrentActionSubmission(s.bot)==newer and not work(s),'a later same-mode same-method submission is never cancelled by the old Ward')
 s=started();s.bot.mode=4;s.env.Think()
 check(s.clears==0 and #s.orders==1 and not work(s),'changed native mode is preserved rather than cleared or reclaimed')
 s=started();s.bot.action=4;s.dark=true;s.env.Think()
 check(s.clears==0 and #s.orders==1 and not work(s),'different native action type with the same Lua receipt is not cleared as Ward movement')
 s=started();old=work(s);s.now=old.expires+.01;s.busy=true;s.env.Think()
 check(s.clears==1 and not work(s) and #s.orders==1,'expired own segment is released before the old meaningful-Move guard')
end
do
 local s=started();s.leave=false;s.env.Think()
 check(s.clears==1 and #s.orders==1 and not work(s),'loss of permission to leave the lane releases the actual own Ward move')
 s=started();s.item=nil;s.env.Think()
 check(s.clears==1 and #s.orders==1 and not work(s),'lost active-slot Ward item ends the actual optional task')
 s=started();s.spot.location=s.vector(s.bot.loc.x,s.bot.loc.y+1800);s.env.Think()
 check(s.clears==1 and #s.orders==2 and s.orders[2].y>s.bot.loc.y and s.orders[2].x==s.bot.loc.x,
  'changed eye intent releases the original segment and qualifies its own new actual point')
 s=case();s.env.GetDesire()
 s.j.Utils.IsBotThinkingMeaningfulAction=function()s.dark=true;return false end
 s.env.Think();check(#s.orders==0,'risk changing inside the old busy getter forces a final fresh point qualification')
 s=case();s.env.GetDesire()
 local risk=s.j.GetSideSupportAdvanceDecision;local newer
 s.j.GetSideSupportAdvanceDecision=function(...)
  local d=risk(...)
  if not newer then newer=s.j.IssueOwnedAction(s.bot,'new-during-observation','Action_MoveToLocation',s.vector(s.bot.loc.x-100,s.bot.loc.y)) end
  return d
 end
 s.env.Think()
 check(#s.orders==1 and s.clears==0 and s.j.CurrentActionSubmission(s.bot)==newer and not work(s),
  'a newer action submitted during qualification cannot be adopted then overwritten by a second Ward query')
end
for _,kind in ipairs({'observer','sentry'})do
 local s=case();s.spot.location=s.vector(s.bot.loc.x+100,s.bot.loc.y)
 if kind=='sentry' then
  s.itemName='item_ward_sentry';s.sentrySpot=s.spot
  getmetatable(s.spot.location).__add=function(x,y)return s.vector(x.x+y.x,x.y+y.y)end
 end
 check(s.env.GetDesire()>0,'normal nearby '..kind..' is still selected');s.env.Think()
 check(#s.orders==0 and #s.spells==1 and s.spot[kind=='sentry' and 'plant_time_sentry' or 'plant_time_obs']==s.now,
  'normal nearby '..kind..' preserves its actual single placement and post-submission time')
 if kind=='sentry'then check(s.sentryRecorded,'real sentry placement publishes the existing sentry record')end
 s=case();s.spot.location=s.vector(s.bot.loc.x+100,s.bot.loc.y)
 if kind=='sentry'then
  s.itemName='item_ward_sentry';s.sentrySpot=s.spot
  getmetatable(s.spot.location).__add=function(x,y)return s.vector(x.x+y.x,x.y+y.y)end
 end
 s.env.GetDesire();s.j.CurrentActionSubmission(s.bot)
 s.bot.Action_UseAbilityOnLocation=function()s.rejected=true end -- outside the real observed native boundary
 s.env.Think()
 check(s.rejected and #s.spells==0 and not s.spot.plant_time_obs and not s.spot.plant_time_sentry and not s.sentryRecorded,
  'rejected '..kind..' API cannot publish planting success or a sentry record')
end
do
 local s=case();s.itemName='item_ward_dispenser';s.spot.location=s.vector(s.bot.loc.x+100,s.bot.loc.y)
 s.env.GetDesire();s.env.Think()
 check(#s.spells==1 and not s.spot.plant_time_obs,'normal dispenser toggle does not claim a placement')
 s.toggle=true;s.env.Think()
 check(#s.spells==2 and s.spot.plant_time_obs==s.now,'selected observer is placed after actual toggle')
 s=case();s.itemName='item_ward_sentry';s.sentrySpot=s.spot;s.spot.location=s.vector(s.bot.loc.x+490,s.bot.loc.y)
 getmetatable(s.spot.location).__add=function(x,y)return s.vector(x.x+y.x,x.y+y.y)end
 s.nearWard=true;s.randomOffset=30;s.env.GetDesire();s.env.Think()
 check(#s.spells==0 and #s.orders==0 and not s.sentryRecorded and not s.spot.plant_time_sentry,
  'sentry offset cannot silently turn a range-qualified placement into an unqualified native approach')
 s=case();s.itemName='item_ward_sentry';s.sentrySpot=s.spot;s.env.GetDesire();s.covered=true;s.env.Think()
 check(#s.orders==0 and #s.spells==0,'new sentry coverage ends a now-unneeded task')
end
for _,kind in ipairs({'off','shared-off','core','pre-horn','phase-closed'})do
 local s=case()
 if kind=='off'then s.j.Customize.TestSideSupportWardWork=false
 elseif kind=='shared-off'then s.j.Customize.TestSideSupportAdvance=false
 elseif kind=='core'then local prior=s.j.IsCore;s.j.IsCore=function(u)return u==s.bot or prior(u)end
 elseif kind=='pre-horn'then s.now=-20
 else s.phase=false end
 check(s.env.GetDesire()>0,'legacy '..kind..' bid remains unchanged');s.env.Think()
 check(#s.orders==1 and s.orders[1]==s.spot.location and not work(s) and s.calls==0,
  'legacy '..kind..' has its original endpoint and no new qualification or segment receipt')
end
print('PASS side support Ward work '..total..' checks')
