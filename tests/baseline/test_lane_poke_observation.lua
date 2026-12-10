local fixture=dofile('tests/baseline/patch742_fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,e=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(e)end end
local function setup(hero)
 local s=fixture(hero or 'skeleton_king');s.clock=368.467;s.bot.level=4;s.bot.maxhp=1000;s.bot.hp=1000;s.bot.mana=1000
 s.env.BOT_MODE_LANING=1;s.env.LANE_MID=2;s.env.ACTIVITY_ATTACK=1503;s.env.ACTIVITY_ATTACK2=1504;s.env.GameTime=function()return s.clock+1000 end
 s.bot.GetAssignedLane=function()return 3 end;s.bot.NumQueuedActions=function()return 0 end;s.j.CanNotUseAbility=s.actualCanNotUseAbility
 for _,method in ipairs({'IsCastingAbility','IsUsingAbility','IsStunned','IsHexed','IsNightmared'})do s.bot[method]=function()return false end end
 s.bot.IsChanneling=function()return false end
 s.bot.GetTarget=function()return nil end;s.bot.GetAnimActivity=function()return 0 end
 s.creep=s.unit(100);s.creep.hero=false;s.creep.hp=1000;s.creep.team=3
 s.bot.GetNearbyLaneCreeps=function(_,_,enemy)return enemy and{s.creep}or{}end
 s.j.GetTotalAttackWillRealDamage=function()return 0 end;s.j.GetAttackEnemysAllyCreepCount=function()return 0 end;s.j.IsAllysTarget=function()return false end
 s.enemy=s.unit(450);s.enemy.hp=1000;s.nearby={s.enemy};s.ally=s.unit(0);s.ally.team=2;s.allies={s.bot,s.ally};s.j.IsLaning=function()return true end
 s.q=s:activate(hero=='shadow_shaman'and'shadow_shaman_ether_shock'or'skeleton_king_hellfire_blast',2)
 local old={};for k,v in pairs(s.module)do if k:match('^Consider')then old[k]=v;s.module[k]=function()return 0 end end end
 s.module.SkillsComplement();for k,v in pairs(old)do s.module[k]=v end
 s.logs={};s.env.print=function(v)s.logs[#s.logs+1]=v end
 s.bot.xingyiLaneSafetyTrace=true
 function s:pick()return self.j.SelectLanePoke(self.bot,self.q,0)end
 function s:count(part)local n=0;for _,v in ipairs(self.logs)do if v:find(part,1,true)then n=n+1 end end;return n end
 function s:countBoth(a,b)local n=0;for _,v in ipairs(self.logs)do if v:find(a,1,true)and v:find(b,1,true)then n=n+1 end end;return n end
 return s
end
test('an accepted poke cannot be hidden by the immediately prior refusal',function()
 local s=setup();s.bot.hp=600;local target,why=s:pick();assert(not target and why=='recovering')
 s.clock=s.clock+.467;s.bot.hp=1000;assert(s:pick()==s.enemy)
 assert(s:count('result=ready')==1 and s:count('result=recovering')==1)
end)
test('repeated rejected polling retains its one second bound',function()
 local s=setup();s.bot.hp=600;s:pick();s.clock=s.clock+.1;s:pick();assert(#s.logs==1)
end)
test('a successful choice cannot suppress a subsequent refusal observation',function()
 local s=setup();assert(s:pick()==s.enemy);s.clock=s.clock+.1;s.bot.hp=600;s:pick()
 assert(s:count('result=ready')==1 and s:count('result=recovering')==1)
end)
test('identical accepted polling is bounded without hiding its first success',function()
 local s=setup();assert(s:pick()==s.enemy);s.clock=s.clock+.1;assert(s:pick()==s.enemy)
 assert(s:count('result=ready')==1)
end)
test('a new acceptance after a refusal is recorded inside the same second',function()
 local s=setup();assert(s:pick()==s.enemy);s.clock=s.clock+.1;s.bot.hp=600;s:pick()
 s.clock=s.clock+.1;s.bot.hp=1000;assert(s:pick()==s.enemy);assert(s:count('result=ready')==2)
end)
test('the planner records actual selections without issuing an action',function()
 local s=setup();assert(s:pick()==s.enemy);assert(#s.actions==0 and s.bot:GetTarget()==nil)
end)
test('tracing disabled preserves the selected target and emits nothing',function()
 local s=setup();s.bot.xingyiLaneSafetyTrace=false;assert(s:pick()==s.enemy);assert(#s.logs==0 and #s.actions==0)
end)
test('WK actual selected Q logs its motive and queues one unchanged action',function()
 local s=setup();s.module.SkillsComplement()
 assert(#s.actions==1 and s.actions[1][2]=='skeleton_king_hellfire_blast'and s.actions[1][3]==s.enemy)
 assert(s:count('[XY WK-cast]')==1 and s:countBoth('[XY WK-cast]','motive=lane-poke')==1)
end)
test('SS actual selected Q logs its existing motive and unchanged target',function()
 local s=setup('shadow_shaman');s.module.SkillsComplement()
 assert(#s.actions==1 and s.actions[1][2]=='shadow_shaman_ether_shock'and s.actions[1][3]==s.enemy)
 assert(s:count('[XY SS-cast]')==1 and s:countBoth('[XY SS-cast]','motive=Q-LanePoke')==1)
end)
test('both real coordinators keep the same action when tracing is disabled',function()
 for _,hero in ipairs({'skeleton_king','shadow_shaman'})do local s=setup(hero);s.bot.xingyiLaneSafetyTrace=false;s.module.SkillsComplement()
  assert(#s.actions==1 and s.actions[1][3]==s.enemy and #s.logs==0)
 end
end)
test('nonpoke Q dispatch records its actual returned motive',function()
 local s=setup();s.module.ConsiderQ=function()return 1,s.enemy,'retreat'end;s.module.SkillsComplement()
 assert(#s.actions==1 and s.actions[1][3]==s.enemy and s:countBoth('[XY WK-cast]','motive=retreat')==1)
end)
test('SS logging cannot add a hidden target-name read to the existing dispatch',function()
 local s=setup('shadow_shaman');s.enemy.visible=false;s.enemy.GetUnitName=function()error('private fog name')end
 s.module.ConsiderQ=function()return 1,s.enemy,'Q-Test'end;s.module.SkillsComplement()
 assert(#s.actions==1 and s.actions[1][3]==s.enemy and s:count('target=unavailable')==1)
end)
test('spell intent records the current attack before queue preparation clears it',function()
 local s=setup();s.module.ConsiderQ=function()return 1,s.enemy,'retreat'end
 s.creep.name='npc_dota_creep_badguys_melee';s.bot.GetAttackTarget=function()return s.prepared and nil or s.creep end
 s.bot.GetCurrentActionType=function()return s.prepared and 1 or 4 end
 s.j.SetQueuePtToINT=function()assert(s:count('phase=before-prepare')==1);s.prepared=true end
 s.module.SkillsComplement();assert(#s.actions==1 and s:count('action=4')==1 and s:count('attackTarget=npc_dota_creep_badguys_melee')==1)
end)
test('a hidden prior attack target is labelled without private reads',function()
 local s=setup();s.module.ConsiderQ=function()return 1,s.enemy,'retreat'end
 local hidden=s.unit(100);hidden.visible=false;hidden.GetUnitName=function()error('fog name')end;hidden.GetHealth=function()error('fog health')end
 s.bot.GetAttackTarget=function()return hidden end;s.module.SkillsComplement()
 assert(#s.actions==1 and s:count('attackTarget=fog')==1)
end)
test('the disabled intent logger reads no extra own attack state',function()
 local s=setup();s.bot.xingyiLaneSafetyTrace=false;s.module.ConsiderQ=function()return 1,s.enemy,'retreat'end
 s.bot.GetAttackTarget=function()error('disabled trace extra read')end
 s.module.SkillsComplement();assert(#s.actions==1 and #s.logs==0)
end)
for _,e in ipairs(errors)do io.stderr:write(e..'\n')end
print('Lane poke observation: '..passed..' passed, '..#errors..' failed');assert(#errors==0)
