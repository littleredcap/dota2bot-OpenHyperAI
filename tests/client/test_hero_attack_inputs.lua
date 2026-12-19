local originalGetenv=os.getenv
local root=assert(arg[1],'instrumented source directory required')
local function scene(path,trace)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return originalGetenv(k)end
 local s=dofile('tests/baseline/patch742_fixture.lua')('sniper');os.getenv=originalGetenv
 s.clock=551.5;s.bot.hp=595;s.bot.maxhp=1160;s.bot.xingyiHeroAttackInputTrace=trace;s.bot.xingyiPhysicalInputTrace=false;s.bot.xingyiLaneSafetyTrace=false
 local e=s.unit(100);e.name='npc_dota_hero_sniper';e.damage=60;e.range=600;e.mana=0
 local h,a=s.ability('sniper_headshot'),s.ability('sniper_take_aim');h.level=2;h.special={damage=50};a.special={headshot_chance=100}
 e.abilities={[0]=h,[1]=a};e.modifiers={modifier_sniper_take_aim_bonus=true};e.modifierDurations={modifier_sniper_take_aim_bonus=2.5};e.PassivesDisabled=function()return false end
 s.enemy=e;s.headshot=h;s.aim=a;s.nearby={e};s.logs={};s.env.print=function(line)s.logs[#s.logs+1]=line end
 function s:budget()return self.j.GetVisibleThreatBudget(self.bot,self.horizon or 3,self.landing,true)end
 return s
end
local function wrath(s)
 s.enemy.name='npc_dota_hero_dragon_knight'
 local a=s.ability('dragon_knight_wyrms_wrath');a.special={magic_damage=10};a.level=1
 s.enemy.abilities={[0]=a};s.enemy.modifiers={};s.enemy.modifierDurations={}
end
local cases={
 {'current guarantee',function()end},
 {'magical attack',wrath},
 {'broken magical attack',function(s)wrath(s);s.enemy.PassivesDisabled=function()return true end end},
 {'zero physical with magical attack',function(s)wrath(s);s.enemy.damage=0 end},
 {'current magical value',function(s)wrath(s);s.enemy.abilities[0].special.magic_damage=17 end},
 {'ordinary random',function(s)s.enemy.modifiers={}end},
 {'first release only',function(s)s.enemy.modifierDurations.modifier_sniper_take_aim_bonus=.9 end},
 {'exact expiry',function(s)s.enemy.modifierDurations.modifier_sniper_take_aim_bonus=.3 end},
 {'broken',function(s)s.enemy.PassivesDisabled=function()return true end end},
 {'disarmed',function(s)s.enemy.IsDisarmed=function()return true end end},
 {'untrained',function(s)s.headshot.level=0;s.headshot.trained=false end},
 {'hidden',function(s)s.enemy.visible=false;s.enemy.GetUnitName=function()error('hidden identity')end;s.enemy.GetAbilityByName=function()error('hidden ability')end end},
 {'far but visible',function(s)s.enemy.x=1800 end},
 {'no reachable attack',function(s)s.enemy.x=1500;s.enemy.GetCurrentMovementSpeed=function()return 1 end end},
 {'different horizon',function(s)s.horizon=4 end},
 {'TP horizon',function(s)s.landing=3 end},
 {'before horn',function(s)s.clock=-.1 end},
 {'after bound',function(s)s.clock=616 end},
 {'no enemies',function(s)s.nearby={}end},
 {'future cast occupation',function(s)
  s.enemy.modifierDurations.modifier_sniper_take_aim_bonus=1
  local a=s.ability('sniper_shrapnel');a.special={damage=100,AbilityCastPoint=.8,AbilityManaCost=0,AbilityCastRange=700};a.GetAbilityDamage=function()return 100 end;s.enemy.abilities[2]=a
 end},
}
local function spy(s)
 s.reads={};local function wrap(obj,label)
  for k,v in pairs(obj)do if type(v)=='function'then local key,fn=k,v;obj[k]=function(...)s.reads[#s.reads+1]=label..key;return fn(...)end end end
 end
 wrap(s.bot,'bot.');wrap(s.env,'api.');wrap(s.enemy,'source.');wrap(s.headshot,'headshot.');wrap(s.aim,'aim.')
end
local function filtered(reads)
 local out={};for _,k in ipairs(reads)do if not k:match('GetUnitName$')and k~='api.DotaTime'and k~='api.print'then out[#out+1]=k end end;return table.concat(out,',')
end
local passed=0
for _,case in ipairs(cases)do for _,trace in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace);case[2](a);case[2](b);spy(a);spy(b)
 local ra,rb=a:budget(),b:budget()
 for k,v in pairs(ra)do if type(v)~='table'then assert(rb[k]==v,case[1]..' risk changed '..k)end end
 for k,v in pairs(rb)do if type(v)~='table'then assert(ra[k]==v,case[1]..' extra risk '..k)end end
 assert(#a.actions==0 and #b.actions==0 and not a.cleared and not b.cleared,'gained native action')
 assert(#a.logs==0,'production gained log')
 if not trace then assert(table.concat(a.reads,',')==table.concat(b.reads,','),case[1]..' disabled query order')
 else assert(filtered(a.reads)==filtered(b.reads),case[1]..' numeric query order')end
 local excluded=case[1]=='hidden'or case[1]=='far but visible'or case[1]=='different horizon'or case[1]=='TP horizon'or case[1]=='before horn'or case[1]=='after bound'or case[1]=='no enemies'
 if not trace or excluded then assert(#b.logs==0,case[1]..' unwanted observation')
 else assert(#b.logs==1 and b.logs[1]:find('%[XY hero%-attack%-input%]'),case[1]..' missing original observation')end
 if trace and case[1]=='current guarantee'then assert(b.logs[1]:find('attack=60.000')and b.logs[1]:find('bonus=50.000')and b.logs[1]:find('remaining=2.500000')and b.logs[1]:find('budget=220.000'),'recorded non-original number')end
 passed=passed+1
end end
do
 local s=scene(root,true);s.enemy.modifiers={};s:budget();assert(#s.logs==1);s.clock=s.clock+.2;s:budget();assert(#s.logs==1)
 s.enemy.modifiers={modifier_sniper_take_aim_bonus=true};s:budget();assert(#s.logs==2);s.clock=s.clock+.2;s:budget();assert(#s.logs==2)
 s.enemy.modifiers={};s:budget();assert(#s.logs==3);s.clock=s.clock+1.1;s:budget();assert(#s.logs==4);passed=passed+1
end
do
 local s=scene(root,true);s.env.print=function(line)if line:find('hero%-attack%-input%]')then error('observer output failed')end;s.logs[#s.logs+1]=line end
 local risk=s:budget();assert(risk.heroDamage==220 and s.bot.xyFrozenHeroAttackInputFailed and #s.actions==0 and #s.logs==1 and s.logs[1]:find('hero%-attack%-input%-failed'));passed=passed+1
end
do
 local s=scene(root,true);wrath(s);local r=s:budget()
 assert(r.heroDamage==140 and #s.logs==1 and s.logs[1]:find('magical=10.000') and s.logs[1]:find('budget=140.000'),'magical component not original value')
 s.enemy.abilities[0].level=0;s.enemy.abilities[0].trained=false;s.clock=s.clock+.2;s:budget()
 assert(#s.logs==2 and s.logs[2]:find('magical=0.000'),'passive availability transition not observed');passed=passed+1
end
print('Hero attack original-input equivalence: '..passed..' passed, 0 failed')
