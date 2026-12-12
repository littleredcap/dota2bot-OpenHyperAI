local fixture=dofile('tests/baseline/patch742_fixture.lua')
local count,errors=0,{}
local function scene(kind,point)
 local s=fixture('shadow_shaman');s.clock=230.433
 s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
 s.bot.GetAssignedLane=function()return s.lane or 3 end
 s.bot.level=4;s.bot.hp,s.bot.maxhp=665,760
 s.j.IsEndingLaneTrade=function()return false end
 s.j.CanNotUseAbility=s.actualCanNotUseAbility
 s.bot.NumQueuedActions=function()return 0 end
 s.bot.IsHexed=function()return false end
 s.j.IsDisabled=function(t)return t.stunned end
 s.target=s.unit(200);s.target.name='npc_dota_hero_warlock';s.target.casting=true
 s.a=s.ability('warlock_shadow_word');s.a.phase=true
 s.a.GetCastPoint=function()return point or .3 end
 s.target.GetCurrentActiveAbility=function()return s.a end
 s.target.GetEstimatedDamageToTarget=function()return 100 end
 s.target.IsChanneling=function()return s.channel==true end
 s.nearby={s.target}
 local ally=s.unit(50);ally.team=2;s.allies={s.bot,ally}
 s.own=s:activate(kind or 'shadow_shaman_shackles',1)
 function s:check(expected)
  self.module.SkillsComplement()
  if not expected then assert(#self.actions==0,'unexpected cast '..tostring(self.actions[1]and self.actions[1][2]))
  else assert(#self.actions==1 and self.actions[1][2]==expected and self.actions[1][3]==self.target,'wrong dispatch')end
 end
 return s
end
local function test(name,fn)local ok,e=pcall(fn);if ok then count=count+1 else errors[#errors+1]=name..': '..tostring(e)end end
local e,w='shadow_shaman_shackles','shadow_shaman_voodoo'
test('R373 and R375 Word cannot be interrupted by an equal cast point bind',function()scene(e,.3):check()end)
test('R373 Breathe Fire is faster than a reactive bind',function()scene(e,.2):check()end)
test('instant Hex retains its possible Word interrupt',function()scene(w,.3):check(w)end)
test('instant Hex retains its possible Fire interrupt',function()scene(w,.2):check(w)end)
test('a truly longer phase remains a bind candidate',function()scene(e,1.7):check(e)end)
test('a longer phase remains a Hex candidate',function()scene(w,1.7):check(w)end)
test('the phase flag alone cannot reject a longer visible cast',function()local s=scene(e,1.7);s.a.phase=false;s:check(e)end)
test('missing active metadata retains the old uncertain candidate',function()local s=scene();s.a=nil;s:check(e)end)
test('a current channel is still interruptible with bind',function()local s=scene();s.channel=true;s.a.phase=false;s:check(e)end)
test('a current channel is still interruptible with Hex',function()local s=scene(w);s.channel=true;s.a=nil;s:check(w)end)
test('a normal offensive bind can still be selected after rejecting the interrupt reason',function()
 local s=scene(e);s.going=true;s.bot.target=s.target;s.bot.mana=1000
 local old=s.j.CanStartOffensiveLaneChannel;local checked=0
 s.j.CanStartOffensiveLaneChannel=function(...)checked=checked+1;return old(...)end
 s:check(e);assert(checked==1,'ordinary fallback skipped channel admission')
end)
test('ordinary fallback still obeys channel admission',function()
 local s=scene(e);s.going=true;s.bot.target=s.target;s.bot.mana=1000
 local checked=0;s.j.CanStartOffensiveLaneChannel=function()checked=checked+1;return false end
 s:check();assert(checked==1,'fallback pretended to be an interrupt')
end)
test('ordinary Hex is retained as a separate offensive candidate',function()
 local s=scene(w);s.going=true;s.bot.target=s.target;s:check(w)
end)
test('an unseen target does not disclose its active spell',function()
 local s=scene();s.target.visible=false
 s.target.GetCurrentActiveAbility=function()error('hidden cast')end
 assert(not s.j.IsCastInterruptStillPossible(s.bot,s.target,s.own))
end)
test('no private cooldown query is needed',function()
 local s=scene(e,1.7);s.a.GetCooldownTimeRemaining=function()error('private cooldown')end;s:check(e)
end)
test('negative or missing point data does not invent a timing veto',function()
 local s=scene();s.a.GetCastPoint=function()return -1 end
 assert(s.j.IsCastInterruptStillPossible(s.bot,s.target,s.own))
 s.a.GetCastPoint=function()return nil end
 assert(s.j.IsCastInterruptStillPossible(s.bot,s.target,s.own))
end)
test('nonfinite own point retains uncertainty',function()
 local s=scene();s.own.GetCastPoint=function()return 0/0 end
 assert(s.j.IsCastInterruptStillPossible(s.bot,s.target,s.own))
end)
test('a same-time zero point is not an interrupt window',function()
 local s=scene(e,0);s.own.GetCastPoint=function()return 0 end;s:check()
end)
test('mid retains existing behavior',function()local s=scene();s.lane=2;s:check(e)end)
test('outside ten minutes retains existing behavior',function()local s=scene();s.clock=600;s:check(e)end)
test('before horn retains existing behavior',function()local s=scene();s.clock=-1;s:check(e)end)
test('queued own action remains untouched',function()local s=scene(e,1.7);s.bot.NumQueuedActions=function()return 1 end;s:check()end)
test('own cast remains untouched',function()local s=scene(e,1.7);s.bot.casting=true;s:check()end)
test('the pure filter neither moves nor changes public cast history',function()
 local s=scene(e,1.7);local old=s.bot.publicInterruptCasts
 assert(s.j.IsCastInterruptStillPossible(s.bot,s.target,s.own))
 assert(s.bot.publicInterruptCasts==old and #s.actions==0)
end)
print(string.format('Cast interrupt admission: %d passed, %d failed',count,#errors))
if #errors>0 then error(table.concat(errors,'\n'))end
