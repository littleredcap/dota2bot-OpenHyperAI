local scene=dofile('tests/baseline/fixture.lua')
local passed,errors=0,{}
local function test(name,fn)local ok,err=pcall(fn);if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(err)end end
local function setup(tower,support)
 local s=scene();local c=s.unit{hp=40,maxhp=550,team=3}
 s.creep=c;s.current=c
 s.x.CarryFindTarget=function()return s.current,s.current and 1 or 0 end
 if support then
  s.x.IsSpecialCarry=function()return false end;s.x.IsSpecialSupport=function()return true end
  s.x.SupportFindTarget=s.x.CarryFindTarget
 end
 if tower then
  s.bot.v.fountain=5000;s.x.CarryFindTarget=function()return nil,0 end
  s.x.ShouldAttackTowerCreep=function()return 2,s.current end
 end
 assert(s.roam.GetDesire()>0 and s.bot:GetTarget()==c)
 function s:attacks()
  local n=0;for _,a in ipairs(self.actions)do if a[1]=='attack'then n=n+1 end end;return n
 end
 function s:assertReleased()
  assert(self:attacks()==0,'invalid target received an attack')
  assert(self.bot:GetTarget()==nil,'expired private selection still owns the target')
  for _,a in ipairs(self.actions)do assert(a[1]~='clear','releasing selection cleared real engine work')end
 end
 return s
end

for _,tower in ipairs({false,true})do
 local label=tower and 'tower preparation' or 'selected resource'
 for _,state in ipairs({'hidden','immune','invulnerable','dead'})do
  test(label..' rechecks '..state..' at submission',function()
   local s=setup(tower);s.creep.v[state]=true;s.roam.Think();s:assertReleased()
  end)
 end
 test(label..' rechecks current friendly deny health',function()
  local s=setup(tower);s.creep.v.team=2;s.creep.v.hp=400;s.roam.Think();s:assertReleased()
 end)
 test(label..' rechecks glyph protection',function()
  local s=setup(tower);s.creep.v.modifiers={modifier_fountain_glyph=true};s.roam.Think();s:assertReleased()
 end)
 for _,state in ipairs({'disarmed','hexed'})do
  test(label..' never submits attacks while '..state,function()
   local s=setup(tower);s.bot.v[state]=true;s.roam.Think();assert(s:attacks()==0)
   for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
  end)
 end
 test(label..' retains one normal once-only attack',function()
  local s=setup(tower);s.roam.Think();assert(s:attacks()==1)
  local a=s.actions[#s.actions];assert(a[1]=='attack'and a[2]==s.creep and a[3]==true)
 end)
 test(label..' does not clear or overwrite a queued spell',function()
  local s=setup(tower);s.bot.v.queued=1;local before=#s.actions;s.roam.Think();assert(#s.actions==before)
 end)
 test(label..' releases target then can select the next real resource',function()
  local s=setup(tower);s.creep.v.hidden=true;s.roam.Think();s:assertReleased()
  s.current=s.unit{hp=35,team=3};assert(s.roam.GetDesire()>0);s.roam.Think()
  assert(s:attacks()==1 and s.actions[#s.actions][2]==s.current)
 end)
end

test('an expired support target uses the same guard',function()
 local s=setup(false,true);s.creep.v.immune=true;s.roam.Think();s:assertReleased()
end)

test('release never clears a newer target assigned by another owner',function()
 local s=setup(false);local newer=s.unit{hero=true,team=3};s.bot.v.target=newer
 s.creep.v.hidden=true;s.roam.Think();s.roam.OnEnd();assert(s:attacks()==0 and s.bot:GetTarget()==newer)
end)

test('OnEnd of an older selection preserves a different newer target',function()
 local s=setup(false);local newer=s.unit{hero=true,team=3};s.bot.v.target=newer;s.roam.OnEnd()
 assert(s.bot:GetTarget()==newer)
 for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)

test('current TP and ability phase are preserved',function()
 for _,state in ipairs({'channel','using','casting','stunned','nightmared'})do
  local s=setup(false);s.bot.v[state]=true;local before=#s.actions;s.roam.Think();assert(#s.actions==before)
 end
end)

test('an in-range rooted caster may retain the already acquired attack',function()
 local s=setup(false);s.bot.v.rooted=true;s.roam.Think();assert(s:attacks()==1)
end)

test('release and OnEnd never cancel an existing last-hit windup',function()
 local s=setup(false);s.bot.v.activity=1503;s.bot.v.attackTarget=s.creep;s.creep.v.hidden=true
 s.roam.Think();s.roam.OnEnd()
 for _,a in ipairs(s.actions)do assert(a[1]~='clear'and a[1]~='attack')end
end)

test('unseen target is rejected before reading hidden health or protection',function()
 local s=setup(false);s.creep.v.hidden=true
 s.creep.IsAlive=function()error('fog life state')end;s.creep.IsAttackImmune=function()error('fog protection')end
 s.roam.Think();s:assertReleased()
end)

test('null target is rejected before calling live entity methods',function()
 local s=setup(false);s.creep.IsNull=function()return true end
 s.creep.IsAlive=function()error('null life access')end;s.creep.CanBeSeen=function()error('null visibility access')end
 s.roam.Think();s:assertReleased()
end)

test('a delay started after bidding is not overwritten by an attack',function()
 local s=setup(false);s.bot.v.action=s.env.BOT_ACTION_TYPE_DELAY;s.roam.Think();assert(s:attacks()==0)
 for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)

test('new ordinary invisibility preserves the existing no-break policy',function()
 local s=setup(false);s.bot.v.invisible=true;s.roam.Think();assert(s:attacks()==0)
 for _,a in ipairs(s.actions)do assert(a[1]~='clear')end
end)

test('existing hero-specific attacking invisibility remains permitted',function()
 local s=setup(false);s.bot.v.invisible=true;s.bot.v.name='npc_dota_hero_riki';s.roam.Think();assert(s:attacks()==1)
end)


for _,tower in ipairs({false,true})do
 test((tower and 'tower' or 'selected')..' rejection identifies its actual hero and mode',function()
  local s=setup(tower);s.bot.xingyiLaneSafetyTrace=true
  s.bot.v.name=tower and 'npc_dota_hero_shadow_shaman'or'npc_dota_hero_skeleton_king';s.bot.v.mode=16
  local logs={};s.env.print=function(line)logs[#logs+1]=line end;s.creep.v.immune=true
  assert(s.x.SubmitSelectedAttack(s.creep,tower and'tower-creep'or'selected')==false)
  assert(#logs==1 and logs[1]:find('hero='..s.bot.v.name,1,true)and logs[1]:find('mode=16',1,true))
  assert(logs[1]:find('source='..(tower and'tower-creep'or'selected'),1,true)and logs[1]:find('result=target-invalid',1,true))
  s:assertReleased()
 end)
end

test('disabled rejection observation adds no actor-mode read or command',function()
 local s=setup(false);s.bot.xingyiLaneSafetyTrace=false;s.creep.v.hidden=true
 s.bot.GetActiveMode=function()error('disabled trace mode read')end
 s.env.print=function()error('disabled trace print')end
 assert(s.x.SubmitSelectedAttack(s.creep,'selected')==false);s:assertReleased()
end)

for _,err in ipairs(errors)do io.stderr:write('FAIL '..err..'\n')end
print('R314 resource attack commit: '..passed..' passed, '..#errors..' failed')
assert(#errors==0,'R314 attack commit regression')
