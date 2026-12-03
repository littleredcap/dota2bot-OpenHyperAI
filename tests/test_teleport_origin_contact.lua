-- Reuse the production threat/TP fixture before its first channel assertion.
-- No replacement CanStartTeleportHere implementation or fabricated allow flag.
local f=assert(io.open('tests/test_visible_threat.lua','rb'))
local source=f:read('*a');f:close()
local first=assert(source:find("assert(not j.CanStartTeleportHere(bot),'4:37:",1,true))
local fixture=assert(loadstring(source:sub(1,first-1)..'\nreturn {j=j,bot=bot,env=env,caster=caster,setTime=function(t) now=t end}'))()
local j,bot=fixture.j,fixture.bot
local function no() return false end
local quiet=fixture.caster(18,850,0,700,110,'warlock_shadow_word')
local visible,seen={quiet},{7,18}
j.GetEnemiesNearLoc=function() return visible end
j.GetLastSeenEnemiesNearLoc=function() return seen end
bot.WasRecentlyDamagedByAnyHero=no
bot.ohaUnsafeChannel=nil
assert(not j.CanStartTeleportHere(bot),
    'first TP request cannot ignore a recently missing enemy because one harmless opponent remains visible')
fixture.setTime(279.5)
assert(not j.CanStartTeleportHere(bot),
    'an old rejection timer cannot expire still-fresh public contact')
visible={}
assert(not j.CanStartTeleportHere(bot),
    'a first quiet-looking request without an earlier denial also checks recent missing contact')
visible,seen={quiet},{18}
assert(j.CanStartTeleportHere(bot),
    'complete current vision and an unaffordable control preserve a quiet escape')
visible,seen={},{}
assert(j.CanStartTeleportHere(bot),
    'public contact expiry releases an otherwise quiet origin without another lease')
local hidden=fixture.caster(7,500,200,500,70,'shadow_shaman_shackles')
hidden.visible=false
hidden.GetLocation=function() error('hidden coordinates are not TP input') end
hidden.GetMana=function() error('hidden mana is not TP input') end
hidden.GetAbilityInSlot=function() error('hidden abilities are not TP input') end
visible,seen={hidden,quiet},{7,18}
assert(not j.CanStartTeleportHere(bot),
    'missing contact uses public IDs without querying a stale hidden handle')
local message
j.Customize={TraceLaneDecisions=true}
bot.GetUnitName=function() return 'npc_dota_hero_test' end
quiet.GetUnitName=function() return 'npc_dota_hero_warlock' end
fixture.env.print=function(s) message=s end
local before=bot.ohaUnsafeChannel
assert(not j.CanStartTeleportHere(bot) and bot.ohaUnsafeChannel==before)
assert(message and message:find('missing=7 reach=1150',1,true),
    'the existing bounded diagnostic exposes the missing public contact without hidden reads or a new policy state')
print('PASS: teleport origin uses fresh public contact independently of prior requests or denial leases')
