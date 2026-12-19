local root=assert(arg[1],'instrumented source directory required')
local getenv=os.getenv
local function scene(path,trace)
 os.getenv=function(k)if k=='COMPAT_BOTS'then return path end;return getenv(k)end
 local s=dofile('tests/baseline/patch742_fixture.lua')('shadow_shaman');os.getenv=getenv
 s.clock=237.4;s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
 s.bot.GetAssignedLane=function()return 3 end;s.bot.level,s.bot.hp,s.bot.maxhp,s.bot.mana=4,584,760,170
 s.bot.NumQueuedActions=function()return 0 end;s.bot.xingyiSelfPeelInputTrace=trace
 local e=s.unit(376);e.name,e.mana='npc_dota_hero_dragon_knight',121;e.abilities={[1]=s.ability('dragon_knight_dragon_tail')}
 e.IsHexed=function()return false end
 e.GetCooldownTimeRemaining=function()error('private enemy cooldown')end
 s.enemy=e;s.nearby={e};s.channel=s:activate('shadow_shaman_shackles',1)
 s.j.IsChasingTarget=function(a,b)return a==e and b==s.bot end
 s.j.IsDisabled=function()return false end
 s.j.GetVisibleThreatBudget(s.bot,3,nil,true)
 s.j.ShouldDisengageLane=function()return false,s.j.GetVisibleThreatBudget(s.bot,3,nil,true)end
 s.logs={};s.env.print=function(line)s.logs[#s.logs+1]=line end
 function s:query()return self.j.GetLaneSelfPeelChannel(self.bot,self.channel,self.nearby)end
 return s
end
local cases={
 {'normal slower escape',function()end},
 {'faster escape',function(s)s.bot.GetCurrentMovementSpeed=function()return 400 end end},
 {'rooted fast actor',function(s)s.bot.GetCurrentMovementSpeed=function()return 400 end;s.bot.IsRooted=function()return true end end},
 {'outside bind range',function(s)s.enemy.x=470 end},
 {'already in instant control range',function(s)s.enemy.x=100 end},
 {'low health',function(s)s.bot.hp=330 end},
 {'insufficient own mana',function(s)s.bot.mana=20 end},
 {'insufficient enemy mana',function(s)s.enemy.mana=0 end},
 {'not chasing',function(s)s.j.IsChasingTarget=function()return false end end},
 {'hidden enemy',function(s)s.enemy.visible=false end},
 {'queue',function(s)s.bot.NumQueuedActions=function()return 1 end end},
 {'active salve',function(s)s.bot.modifiers={modifier_flask_healing=true}end},
 {'linked damage',function(s)s.bot.modifiers={modifier_warlock_fatal_bonds=true}end},
 {'cold native duration',function(s)s.channel.GetChannelTime=function()return 0 end end},
 {'unknown own duration',function(s)s.channel.GetChannelTime=function()return 0 end;s.channel.special={channel_time=0}end},
 {'outside lane window',function(s)s.clock=600 end},
}
local function spy(s)
 s.reads={}
 local function wrap(obj,label)
  for k,v in pairs(obj)do if type(v)=='function'then local key,fn=k,v;obj[k]=function(...)s.reads[#s.reads+1]=label..key;return fn(...)end end end
 end
 wrap(s.bot,'bot.');wrap(s.enemy,'source.');wrap(s.env,'api.');wrap(s.channel,'ownChannel.')
end
local extras={['bot.GetLocation']=true,['source.GetLocation']=true,['api.DotaTime']=true,['api.print']=true,['api.GetUnitToUnitDistance']=true,['bot.GetHealth']=true,['bot.GetMaxHealth']=true,['bot.GetMana']=true,['bot.GetCurrentMovementSpeed']=true,['bot.GetUnitName']=true,['source.IsNull']=true,['source.CanBeSeen']=true,['source.GetUnitName']=true,['source.GetCurrentMovementSpeed']=true}
local function filtered(reads)local out={};for _,k in ipairs(reads)do if not extras[k]then out[#out+1]=k end end;return table.concat(out,',')end
local passed=0
for _,case in ipairs(cases)do for _,trace in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace);case[2](a);case[2](b);spy(a);spy(b)
 local ra,rb=a:query(),b:query();assert((ra~=nil)==(rb~=nil),case[1]..' admission changed')
 assert(#a.actions==0 and #b.actions==0 and not b.cleared,case[1]..' gained native action')
 assert(#a.logs==0,'production gained trace')
 if not trace then assert(table.concat(a.reads,',')==table.concat(b.reads,','),case[1]..' disabled call order changed');assert(#b.logs==0)
 else assert(filtered(a.reads)==filtered(b.reads),case[1]..' original non-observer query order changed')end
 assert(not b.bot.xyFrozenSelfPeelInputFailed,case[1]..' unexpected observer failure')
 if trace and case[1]=='normal slower escape'then
  assert(#b.logs==3 and b.logs[1]:find('phase=full')and b.logs[2]:find('phase=controller')and b.logs[3]:find('phase=selected'))
  assert(b.logs[1]:find('hp=584')and b.logs[1]:find('duration=2.400000')and b.logs[1]:find('move=300.000'),'unoriginal self input')
 end
 if trace and case[1]=='faster escape'then assert(not rb and #b.logs==3 and b.logs[2]:find('first='..tostring(math.huge),1,true))end
 passed=passed+1
end end
do
 local s=scene(root,true);s.env.print=function(line)if line:find('self%-peel%-input%]')then error('trace output failed')end;s.logs[#s.logs+1]=line end
 local result=s:query();assert(result==s.enemy and s.bot.xyFrozenSelfPeelInputFailed and #s.actions==0 and #s.logs==3);passed=passed+1
end
for _,trace in ipairs({false,true})do for _,fail in ipairs({false,true})do
 local a,b=scene('bots',trace),scene(root,trace)
 for _,q in ipairs({a,b})do
  q:activate('shadow_shaman_voodoo',1);q.j.IsEndingLaneTrade=function()return false end
  q.module.ConsiderW=function()return .9,q.enemy,'W-Check2:dragon_knight'end
  q.j.TraceLaneSpellIntent=function(_,ability,target,motive)
   if fail then error('intent observer failed')end
   assert(ability:GetName()=='shadow_shaman_voodoo'and target==q.enemy and motive=='W-Check2:dragon_knight')
   q.intentCount=(q.intentCount or 0)+1
  end
 end
 a.module.SkillsComplement();b.module.SkillsComplement()
 assert(#a.actions==1 and #b.actions==1 and a.actions[1][2]=='shadow_shaman_voodoo'and b.actions[1][2]=='shadow_shaman_voodoo','hex writer changed')
 assert(a.intentCount==nil and b.intentCount==((trace and not fail)and 1 or nil),'hex observer scope changed')
 passed=passed+1
end end
print('Self peel original-input equivalence: '..passed..' passed, 0 failed')
