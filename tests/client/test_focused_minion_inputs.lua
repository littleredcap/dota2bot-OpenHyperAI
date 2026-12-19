local originalGetenv=os.getenv
local root=assert(arg[1],'instrumented source directory required')
local function scene(path,trace)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return originalGetenv(k)end
 local s=dofile('tests/baseline/patch742_fixture.lua')('dragon_knight');os.getenv=originalGetenv
 s.clock=587.2;s.bot.hp=865;s.bot.maxhp=1380;s.bot.xingyiLaneSafetyTrace=false;s.bot.xingyiPhysicalInputTrace=trace
 s.env.UNIT_LIST_ENEMIES=3;s.creeps={};s.neutrals={};s.catalogue={};s.logs={}
 local oldUnit=s.unit
 s.unit=function(x)local u=oldUnit(x);u.IsBuilding=function()return false end;return u end
 s.j.IsValid=s.actualIsValid;s.j.IsValidHero=s.actualIsValidHero;s.j.IsSuspiciousIllusion=function()return false end
 s.env.GetUnitList=function(k)if k==1 then return s.allies elseif k==2 then return s.nearby else return s.catalogue end end
 s.bot.GetNearbyCreeps=function()return s.creeps end;s.bot.GetNearbyNeutralCreeps=function()return s.neutrals end
 s.env.print=function(line)s.logs[#s.logs+1]=line end
 function s:source(x)
  local u=self.unit(x or 80);u.hero=false;u.range=650;u.damage=90;u.target=self.bot;u.name='npc_dota_test_ward'
  return u
 end
 function s:budget()return self.j.GetVisibleThreatBudget(self.bot,self.horizon or 3,self.landing,true)end
 return s
end
local cases={
 {'catalogue focus',function(s)s.catalogue={s:source()}end},
 {'nearby focus',function(s)s.creeps={s:source()}end},
 {'neutral focus',function(s)local u=s:source();u.team=4;s.neutrals={u}end},
 {'same instance overlap',function(s)local u=s:source();s.catalogue,s.creeps,s.neutrals={u},{u},{u}end},
 {'two independent bodies',function(s)s.catalogue={s:source(),s:source()}end},
 {'no focus',function(s)local u=s:source();u.target=nil;s.catalogue={u}end},
 {'other focus',function(s)local u=s:source();u.target=s.unit(300);s.catalogue={u}end},
 {'far source',function(s)local u=s:source(1400);u.GetAttackDamage=function()error('far damage')end;s.catalogue={u}end},
 {'hidden source',function(s)local u=s:source();u.visible=false;u.GetUnitName=function()error('hidden name')end;u.GetLocation=function()error('hidden pos')end;s.catalogue={u}end},
 {'dead source',function(s)local u=s:source();u.dead=true;s.catalogue={u}end},
 {'building source',function(s)local u=s:source();u.IsBuilding=function()return true end;s.catalogue={u}end},
 {'allied source',function(s)local u=s:source();u.team=2;s.catalogue={u}end},
 {'disarmed',function(s)local u=s:source();u.IsDisarmed=function()return true end;s.catalogue={u}end},
 {'ordinary creep',function(s)local u=s:source();u.name='npc_dota_creep_badguys_melee';u.GetPlayerID=function()return -1 end;s.creeps={u}end},
 {'different horizon',function(s)s.horizon=4;s.catalogue={s:source()}end},
 {'TP budget',function(s)s.landing=3;s.catalogue={s:source()}end},
 {'after bounded window',function(s)s.clock=620;s.catalogue={s:source()}end},
 {'zero direct R',function(s)
  local u=s.unit(200);u.name='npc_dota_hero_shadow_shaman';u.mana=400;u.damage=20
  local a=s.ability('shadow_shaman_mass_serpent_ward');a.trained=true;a.level=1
  a.GetCooldownTimeRemaining=function()error('enemy private cooldown query')end
  u.abilities={[5]=a};s.nearby={u};s.catalogue={u}
 end},
 {'untrained R',function(s)
  local u=s.unit(200);u.name='npc_dota_hero_shadow_shaman';u.mana=400;u.damage=20
  local a=s.ability('shadow_shaman_mass_serpent_ward');a.trained=false;a.level=0
  a.GetAbilityDamage=function()error('untrained damage query')end
  u.abilities={[5]=a};s.nearby={u};s.catalogue={u}
 end},
 {'friendly-filtered R',function(s)
  local u=s.unit(200);u.name='npc_dota_hero_shadow_shaman';u.mana=400;u.damage=20
  local a=s.ability('shadow_shaman_mass_serpent_ward');a.trained=true;a.GetTargetTeam=function()return 1 end
  a.GetAbilityDamage=function()error('filtered damage query')end
  u.abilities={[5]=a};s.nearby={u};s.catalogue={u}
 end},
 {'incoming rejected source',function(s)
  local u=s:source();u.IsBuilding=function()return true end;s.catalogue={u};s.bot.projectiles={{caster=u,is_attack=true}}
 end},
}
local function spy(s)
 s.reads={};local function wrap(obj,label)
  for k,v in pairs(obj)do if type(v)=='function'then local key,fn=k,v;obj[k]=function(...)s.reads[#s.reads+1]=label..key;return fn(...)end end end
 end
 wrap(s.bot,'bot.');wrap(s.env,'api.')
 local seen={};for _,pool in ipairs({s.catalogue,s.creeps,s.neutrals,s.nearby})do for i,u in ipairs(pool)do if not seen[u]then seen[u]=true;wrap(u,'source'..i..'.');for _,a in pairs(u.abilities or {})do wrap(a,'ability.')end end end end
end
local function filtered(reads)
 local out={};for _,k in ipairs(reads)do if not k:match('GetUnitName$')and not k:match('GetName$')and k~='api.DotaTime'and k~='api.print'then out[#out+1]=k end end
 return table.concat(out,',')
end
local passed=0
for _,case in ipairs(cases)do for _,trace in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace);case[2](a);case[2](b);spy(a);spy(b)
 local ra,rb=a:budget(),b:budget()
 for k,v in pairs(ra)do if type(v)~='table'then assert(rb[k]==v,case[1]..' risk '..k..' changed')end end
 for k,v in pairs(rb)do if type(v)~='table'then assert(ra[k]==v,case[1]..' extra risk '..k)end end
 assert(#a.actions==0 and #b.actions==0,'diagnostic gained actions')
 if not trace then assert(table.concat(a.reads,',')==table.concat(b.reads,','),case[1]..' disabled trace changed ordered reads')
 else assert(filtered(a.reads)==filtered(b.reads),case[1]..' actual decision queries changed')end
 assert(#a.logs==0,'original source gained log')
 if not trace or case[1]=='ordinary creep'or case[1]=='hidden source'or case[1]=='different horizon'or case[1]=='TP budget'or case[1]=='after bounded window'then assert(#b.logs==0,case[1]..' unexpected output')
 elseif case[1]=='catalogue focus'then
  assert(#b.logs==1 and b.logs[1]:find('catalogue=all%-visible')and b.logs[1]:find('focus=true')and b.logs[1]:find('damage=180'))
 elseif case[1]=='no focus'then assert(b.logs[1]:find('focus=false')and b.logs[1]:find('damage=nil'),'invented skipped damage')
 elseif case[1]=='untrained R'then assert(#b.logs==1 and b.logs[1]:find('trained=false')and b.logs[1]:find('raw=nil'))
 elseif case[1]=='friendly-filtered R'then assert(#b.logs==1 and b.logs[1]:find('targetTeam=1')and b.logs[1]:find('raw=nil'))
 elseif case[1]=='incoming rejected source'then assert(#b.logs==1 and b.logs[1]:find('valid=false')and b.logs[1]:find('damage=nil'))
 elseif case[1]=='zero direct R'then assert(#b.logs==1 and b.logs[1]:find('spell%-filter%-input')and b.logs[1]:find('raw=0')and b.logs[1]:find('mana=400'))end
 passed=passed+1
end end
do
 local s=scene(root,true);s.catalogue={s:source()};s:budget();assert(#s.logs==1);s:budget();assert(#s.logs==1)
 s.clock=s.clock+1.1;s:budget();assert(#s.logs==2);passed=passed+1
end
do
 local s=scene(root,true);for i=1,90 do s.catalogue[i]=s:source()end
 s:budget();assert(#s.logs==16,'bounded output cap');passed=passed+1
end
print('Focused source input equivalence: '..passed..' passed, 0 failed')
