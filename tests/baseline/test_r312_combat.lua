local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function replaceUp(fn,key,value)
 for i=1,80 do local k=debug.getupvalue(fn,i);if not k then break end;if k==key then debug.setupvalue(fn,i,value);return end end
 error('missing real callback upvalue '..key)
end
local function setup(hero)
 local s=fixture(hero or 'skeleton_king');s.clock=270;s.bot.level=4;s.bot.mana=700;s.bot.hp=1000;s.bot.maxhp=1000
 s.env.BOT_MODE_LANING=1;s.env.BOT_MODE_RETREAT=4;s.env.LANE_MID=2;s.env.LANE_TOP=1;s.env.LANE_BOT=3
 s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504;s.env.GameTime=function()return s.clock+1000 end
 s.bot.GetAssignedLane=function()return 3 end;s.bot.NumQueuedActions=function()return s.queued or 0 end
 s.bot.GetTarget=function()return s.target end;s.bot.GetAnimActivity=function()return s.attack and 1503 or 0 end
 s.bot.GetModifierByName=function(_,name)return s.bot:HasModifier(name)and 0 or -1 end
 s.bot.GetModifierStackCount=function()return s.stack or 0 end
 s.j.IsDisabled=function(u)return u.disabled==true end;s.j.IsLaning=function()return true end
 s.j.GetTotalAttackWillRealDamage=function()return 0 end;s.j.GetAttackEnemysAllyCreepCount=function()return 0 end
 s.j.IsAllysTarget=function()return false end
 s.creep=s.unit(100);s.creep.team=3;s.creep.hero=false;s.creep.hp=1000;s.wave={s.creep}
 s.bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and s.wave or {}end
 s.enemy=s.unit(450);s.enemy.hp=1000;s.nearby={s.enemy};s.ally=s.unit(0);s.ally.team=2;s.allies={s.bot,s.ally}
 s.q=s:activate(hero=='shadow_shaman'and'shadow_shaman_ether_shock'or'skeleton_king_hellfire_blast',2)
 s.w=s.abilities.skeleton_king_bone_guard
 if s.w then s.w.castable=false;s.w.level=1 end
 local original={};for k,v in pairs(s.module)do if k:match('^Consider')then original[k]=v;s.module[k]=function()return 0 end end end
 s.module.SkillsComplement();for k,v in pairs(original)do s.module[k]=v end
 s.j.CanNotUseAbility=s.actualCanNotUseAbility
 for _,method in ipairs({'IsMuted','IsHexed','IsStunned','IsNightmared','IsSilenced'})do s.bot[method]=function()return false end end
 s.bot.GetItemInSlot=function()return nil end
 function s:bone(stacks)
  self.q.castable=false;self.w.castable=true;self.stack=stacks;self.bot.modifiers={modifier_skeleton_king_bone_guard=true}
  self.module.IsNearLaneFront=function()return true end
 end
 function s:tick()
  self:loadGeneric()
  replaceUp(self.env.BuybackUsageThink,'ItemUsageComplement',function()end)
  replaceUp(self.env.BuybackUsageThink,'BuybackUsageComplement',function()end)
  replaceUp(self.env.BuybackUsageThink,'UseGlyph',function()end)
  assert(type(self.env.AbilityUsageThink)=='function','native ability hook remains open')
  self.env.AbilityUsageThink();self.env.BuybackUsageThink()
 end
 return s
end
test('Wraith King actual public hooks keep one Lua Q writer',function()
 local s=setup();s:tick();assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_hellfire_blast')
end)
test('empty native callback cannot issue a second spell',function()
 local s=setup();s:loadGeneric();assert(type(s.env.AbilityUsageThink)=='function');s.env.AbilityUsageThink();assert(#s.actions==0)
end)
test('existing real queued work survives both hooks with no new cast',function()
 local s=setup();s.queued=1;s:tick();assert(#s.actions==0 and not s.cleared)
end)
test('ongoing TP channel survives both hooks',function()
 local s=setup();s.bot.IsChanneling=function()return true end;s:tick();assert(#s.actions==0 and not s.cleared)
end)
test('current Bone Guard charge modifier can produce a real W command',function()
 local s=setup();s:bone(3);s:tick();assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_bone_guard')
end)
test('old unrelated aura cannot fabricate Bone Guard charges',function()
 local s=setup();s:bone(3);s.bot.modifiers={modifier_skeleton_king_vampiric_aura=true};assert(s.module.ConsiderW()==0)
end)
test('missing current counter yields no default free skeletons',function()
 local s=setup();s:bone(0);s.bot.modifiers={};assert(s.module.ConsiderW()==0)
end)
test('zero charges and zero base spawn do not waste W mana',function()
 local s=setup();s:bone(0);assert(s.module.ConsiderW()==0)
end)
test('current maximum charges rather than stale eight drives a lane cast',function()
 local s=setup();s:bone(3);assert(s.w:GetSpecialValueInt('max_skeleton_charges')==3 and s.module.ConsiderW()>0)
end)
test('invalid maximum cannot divide by zero or allow a cast',function()
 local s=setup();s:bone(3);s.w.special={max_skeleton_charges=0};assert(s.module.ConsiderW()==0)
end)
test('partial charges remain reserved without a genuine combat target',function()
 local s=setup();s:bone(1);assert(s.module.ConsiderW()==0)
end)
test('meaningful partial charges can support one nearby actual hero target',function()
 local s=setup();s:bone(2);s.target=s.enemy;assert(s.module.ConsiderW()>0)
end)
test('outnumbered combat does not justify spending partial charges',function()
 local s=setup();s:bone(2);s.target=s.enemy;s.nearby={s.enemy,s.unit(500)};assert(s.module.ConsiderW()==0)
end)
test('full charges away from any lane or farm do not trigger unrelated W',function()
 local s=setup();s:bone(3);s.module.IsNearLaneFront=function()return false end;assert(s.module.ConsiderW()==0)
end)
test('retreat and shared lethal danger cannot acquire a farm summon',function()
 local s=setup();s:bone(3);s.retreat=true;assert(s.module.ConsiderW()==0);s.retreat=false;s.bot.hp=20;s.enemy.x=100
 assert(s.module.ConsiderW()==0)
end)
test('ongoing recovery and finite life do not spend W to re-enter combat',function()
 local s=setup();s:bone(3);s.bot.modifiers.modifier_flask_healing=true;assert(s.module.ConsiderW()==0)
 s.bot.modifiers.modifier_flask_healing=nil;s.bot.modifiers.modifier_skeleton_king_reincarnation_scepter_active=true;assert(s.module.ConsiderW()==0)
end)
test('summoning protects an actual last-hit windup',function()
 local s=setup();s:bone(3);s.attack=true;assert(s.module.ConsiderW()==0)
end)
test('a ready Reincarnation mana reserve remains enforced',function()
 local s=setup();s:bone(3);s.bot.level=6;s.bot.mana=200
 s.abilities.skeleton_king_reincarnation.GetCooldownTimeRemaining=function()return 0 end
 s.module.SkillsComplement();assert(#s.actions==0)
end)
test('pure Ether Shock may follow a teammate stun in ordinary Lane',function()
 local s=setup('shadow_shaman');s.enemy.disabled=true
 local t=s.j.SelectLanePoke(s.bot,s.q,s.q:GetSpecialValueInt('damage'));assert(t==s.enemy)
 s.module.SkillsComplement();assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock')
end)
test('a normal WK stun still avoids overlapping current control',function()
 local s=setup();s.enemy.disabled=true;assert(s.j.SelectLanePoke(s.bot,s.q,0)==nil)
end)
test('disabling status does not allow damage beyond actual cast range',function()
 local s=setup('shadow_shaman');s.enemy.disabled=true;s.enemy.x=601;assert(s.j.SelectLanePoke(s.bot,s.q,100)==nil)
end)
test('burst followup still protects allied core last hits from spill',function()
 local s=setup('shadow_shaman');s.enemy.disabled=true;s.creep.hp=100
 local t,why=s.j.SelectLanePoke(s.bot,s.q,s.q:GetSpecialValueInt('damage'));assert(t==nil and why=='ally-spill-last-hit')
end)
test('burst followup still protects current own attack and queued action',function()
 local s=setup('shadow_shaman');s.enemy.disabled=true;s.attack=true;assert(s.j.SelectLanePoke(s.bot,s.q,100)==nil)
 s.attack=false;s.queued=1;assert(s.j.SelectLanePoke(s.bot,s.q,100)==nil)
end)
test('disabled unseen target never exposes fog health or position',function()
 local s=setup('shadow_shaman');s.enemy.disabled=true;s.enemy.visible=false
 s.enemy.GetLocation=function()error('fog position')end;s.enemy.GetHealth=function()error('fog health')end
 assert(s.j.SelectLanePoke(s.bot,s.q,100)==nil)
end)
test('normal healthy uncoordinated lane Q remains available',function()
 local s=setup('shadow_shaman');assert(s.j.SelectLanePoke(s.bot,s.q,100)==s.enemy)
end)
for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R312 sole spell owner and followup: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R312 combat regression')
