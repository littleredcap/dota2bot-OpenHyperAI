-- Reuse the production lane fixture; do not replace either picker or owner.
local f=assert(io.open('tests/test_7_42_laning_decisions.lua','rb'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local stop=assert(source:find('\ndo\n',1,true))
local prefix=source:sub(1,stop-1)
if arg[2] then
    local first=assert(prefix:find('bots/FunLib/jmz_func.lua',1,true))
    prefix=prefix:sub(1,first-1)..arg[2]..prefix:sub(first+#'bots/FunLib/jmz_func.lua')
end
local fixture=assert(loadstring(prefix..'\nreturn fixture'))()
local function yes() return true end
local function setup(core)
    local s,env,creep,_,bot=fixture(core,false)
    bot.CanBeSeen,bot.GetBoundingRadius=yes,function() return 24 end
    creep.CanBeSeen,creep.GetBoundingRadius=yes,function() return 16 end
    creep.x,s.creepHP=181.3,30
    creep.GetLocation=function(self) return self.x end
    return s,env,creep,bot
end
if not arg[1] or arg[1]=='deny' then
    local s,env,creep,bot=setup(true)
    s.deniable=true
    bot.GetAttackRange=function() return 150 end
    creep.GetTeam=function() return 2 end
    assert(env.J.GetLaningDenyTarget(bot,{creep},nil,{})==creep,
        'the dedicated production deny picker must recognize the same already-reachable creep as native last hitting')
end
if not arg[1] or arg[1]=='owner' then
    local s,env,creep,bot=setup(false)
    s.partner=true
    local core=env.J.GetLanePartner(bot)
    core.x=0
    core.CanBeSeen,core.GetBoundingRadius=yes,function() return 24 end
    assert(not env.J.CanSupportTakeLaneLastHit(bot,creep),
        'an idle native core already within real contact can finish first; no fabricated approach or target pointer is required to preserve ownership')
end
print('PASS: dedicated denies and support farm ownership agree with actual public attack contact')
