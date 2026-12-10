local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function setup()
 local s=fixture('skeleton_king');s.clock=510.433;s.bot.level=4;s.bot.hp=1010;s.bot.maxhp=1010;s.bot.mana=375
 s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=4;s.env.LANE_MID=2;s.env.LANE_TOP=1;s.env.LANE_BOT=3
 s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504
 s.env.ATTRIBUTE_AGILITY=1;s.env.ATTRIBUTE_INTELLECT=2
 s.bot.IsMuted=function()return false end
 s.bot.NumQueuedActions=function()return s.queued or 0 end;s.bot.GetTarget=function()return s.target end
 s.bot.GetItemInSlot=function()return nil end;s.bot.GetCurrentMovementSpeed=function()return s.speed or 330 end
 s.bot.IsRooted=function()return s.rooted or false end
 s.j.IsLaning=function()return true end;s.j.GetAttackEnemysAllyCreepCount=function()return 0 end
 s.j.GetTotalAttackWillRealDamage=function()return 0 end;s.j.IsAllysTarget=function()return false end
 s.q=s:activate('skeleton_king_hellfire_blast',2)
 s.enemy=s.unit(850);s.enemy.range=600;s.enemy.name='npc_dota_hero_warlock'
 s.enemy.modifiers={modifier_teleporting=true};s.enemy.modifierDurations={modifier_teleporting=.533}
 s.enemy.IsChanneling=function()return true end;s.nearby={s.enemy}
 -- Initialize the real hero coordinator's per-tick locals without inventing a cast.
 local q,w=s.module.ConsiderQ,s.module.ConsiderW
 s.module.ConsiderQ=function()return 0 end;s.module.ConsiderW=function()return 0 end
 s.module.SkillsComplement();s.module.ConsiderQ=q;s.module.ConsiderW=w
 s.j.SetQueuePtToINT=s.actualSetQueuePtToINT
 s.bot.Action_ClearActions=function()s.clears=(s.clears or 0)+1;s.cleared=true end
 function s:can()return self.j.CanBreakTeleport(self.bot,self.enemy,self.q:GetCastPoint(),self.q:GetSpecialValueFloat('blast_speed'),self.q:GetCastRange())end
 return s
end

test('R312 late out-of-range TP does not acquire a Q chase',function()
 local s=setup();assert(s.module.ConsiderQ()==0,'late interrupt accepted')
 s.module.SkillsComplement();assert(#s.actions==0 and not s.cleared,'late Q must not clear or enqueue work')
end)

test('an early out-of-range stationary teleport remains interruptible',function()
 local s=setup();s.enemy.modifierDurations.modifier_teleporting=3
 assert(s:can());s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][3]==s.enemy)
end)

test('close target still needs cast point and projectile arrival',function()
 local s=setup();s.enemy.x=400;s.enemy.modifierDurations.modifier_teleporting=.1
 assert(not s:can());assert(s.module.ConsiderQ()==0)
end)

test('ordinary close interrupt is preserved',function()
 local s=setup();s.enemy.x=400;s.enemy.modifierDurations.modifier_teleporting=2
 s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_hellfire_blast')
end)

test('time at exact impact deadline cannot promise an interrupt',function()
 local s=setup();s.enemy.x=400
 s.enemy.modifierDurations.modifier_teleporting=s.q:GetCastPoint()+400/s.q:GetSpecialValueFloat('blast_speed')
 assert(not s:can())
end)

test('expanded tactical range is never treated as physical Q cast range',function()
 local s=setup();assert(s.q:GetCastRange()==525)
 s.enemy.modifierDurations.modifier_teleporting=1.2
 assert(not s:can(),'walking must be paid even though old tactical range was expanded')
end)

test('walking distance reduces flight distance after reaching cast range',function()
 local s=setup();local correct=(850-525)/330+s.q:GetCastPoint()+525/s.q:GetSpecialValueFloat('blast_speed')
 s.enemy.modifierDurations.modifier_teleporting=correct+.01;assert(s:can(),'must not double count travel')
end)

test('rooted and zero-speed casters cannot walk into range',function()
 local s=setup();s.enemy.modifierDurations.modifier_teleporting=8;s.rooted=true;assert(not s:can())
 s.rooted=false;s.speed=0;assert(not s:can())
 s.enemy.x=400;assert(s:can(),'root or no movement does not prevent an in-range spell')
end)

test('missing or expired teleport duration does not become an infinite opportunity',function()
 local s=setup();s.enemy.modifierDurations={};assert(not s:can())
 s.enemy.modifierDurations.modifier_teleporting=0;assert(not s:can())
end)

test('a non-teleport channel retains normal interruption behavior',function()
 local s=setup();s.enemy.modifiers={};s.module.SkillsComplement();assert(#s.actions==1)
end)

test('unseen target does not expose position or teleport state',function()
 local s=setup();s.enemy.visible=false
 s.enemy.GetLocation=function()error('fog position')end;s.enemy.HasModifier=function()error('fog modifier')end
 assert(not s:can())
end)

test('a second feasible interrupt survives rejection of a late target',function()
 local s=setup();local e=s.unit(400);e.modifiers={modifier_teleporting=true};e.modifierDurations={modifier_teleporting=3}
 e.IsChanneling=function()return true end;s.nearby={s.enemy,e}
 local desire,target=s.module.ConsiderQ();assert(desire>0 and target==e)
end)

test('commit rechecks teleport expiry after candidate selection',function()
 local s=setup();s.enemy.x=400;s.enemy.modifierDurations.modifier_teleporting=3
 local consider=s.module.ConsiderQ
 s.module.ConsiderQ=function()local d,t=consider();s.enemy.modifierDurations.modifier_teleporting=.01;return d,t end
 s.module.SkillsComplement();assert(#s.actions==0 and not s.cleared)
end)

test('a stale kill or poke choice cannot bypass the final deadline',function()
 local s=setup();s.enemy.x=400;s.module.ConsiderQ=function()return .8,s.enemy end
 s.enemy.modifierDurations.modifier_teleporting=.01;s.module.SkillsComplement();assert(#s.actions==0)
end)

test('a non-teleport ordinary Q choice still uses the existing writer',function()
 local s=setup();s.enemy.modifiers={};s.enemy.IsChanneling=function()return false end
 s.module.ConsiderQ=function()return .8,s.enemy end;s.module.SkillsComplement()
 assert(#s.actions==1 and s.actions[1][3]==s.enemy)
end)

test('real spell and item callbacks preserve queue then release it after execution',function()
 local s=setup();s.enemy.x=400;s.enemy.modifierDurations.modifier_teleporting=3
 s.bot.hp=660;s.bot.maxhp=1000;s.bot.mana=660
 s.env.GameTime=function()return s.clock+1000 end
 for _,method in ipairs({'IsMuted','IsHexed','IsStunned','IsNightmared','IsSilenced'})do s.bot[method]=function()return false end end
 s.j.CanNotUseAbility=s.actualCanNotUseAbility
 local wand=s.ability('item_magic_wand');wand.castable=true
 -- Build 7022 items.txt CRC96b9d08b, item_magic_wand.AbilityBehavior.
 -- This item is absent from the hero-only fixture; retain its real cast shape.
 wand.d.AbilityBehavior='DOTA_ABILITY_BEHAVIOR_IMMEDIATE | DOTA_ABILITY_BEHAVIOR_NO_TARGET'
 wand.GetCurrentCharges=function()return 12 end
 s.bot.GetItemInSlot=function(_,slot)return slot==5 and wand or nil end
 local function up(fn,key,replace)
  for i=1,80 do local k,v=debug.getupvalue(fn,i);if not k then break end
   if k==key then if replace then debug.setupvalue(fn,i,replace)end;return v end
  end;error('missing real callback '..key)
 end
 s:loadGeneric()
 up(s.env.BuybackUsageThink,'BuybackUsageComplement',function()end)
 up(s.env.BuybackUsageThink,'UseGlyph',function()end)
 local items=up(s.env.BuybackUsageThink,'ItemUsageComplement');local x=up(items,'X')
 assert(x.ConsiderItemDesire.item_magic_wand(wand)>0,'eligible wand must compete with Q')
 local queue=s.bot.ActionQueue_UseAbilityOnEntity
 s.bot.ActionQueue_UseAbilityOnEntity=function(self,a,target)queue(self,a,target);s.queued=(s.queued or 0)+1 end
 s.env.AbilityUsageThink();s.env.ItemUsageThink();s.env.BuybackUsageThink()
 assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_hellfire_blast' and s.queued==1 and s.clears==1)
 s.clock=s.clock+.1;s.env.BuybackUsageThink();assert(#s.actions==1 and s.clears==1,'queued spell overwritten')
 s.clock=s.clock+.4;s.queued=0;s.q.castable=false;s.env.BuybackUsageThink()
 assert(#s.actions==2 and s.actions[2][2]=='item_magic_wand','finished spell must release the item writer')
 wand.castable=false;s.q.castable=true;s.bot.IsChanneling=function()return true end
 s.clock=s.clock+.1;s.env.BuybackUsageThink();assert(#s.actions==2 and s.clears==1,'TP overwritten')
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R313 teleport interrupt deadlines: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R313 interrupt regression')
