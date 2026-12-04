-- Exercise the live context and its original fatal-threat consumer together.
-- These are public-state fixtures, not reconstructed visibility or predictions
-- from R240. The old unused GetUnitDesire helper is deliberately not loaded.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function slice(s,a,z)
    local i=assert(s:find(a,1,true),a);return s:sub(i,assert(s:find(z,i+#a,true),z)-1)
end
local src=read('bots/mode_retreat_generic.lua')
local valid=slice(read('bots/FunLib/jmz_func.lua'),'function J.IsValid( nTarget )','function J.IsValidTarget(')
local context=slice(src,'local C = {','-- === existing functions')
local consumer=slice(src,'    -- build world once','    if botHP < 0.50 and bot:GetAttackRange() < 310')
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function no()return false end
local function empty()return {}end
local function fixture()
    local s={health=1000,heroDamage=850,units={},towers={},commands=0,reads=0}
    local bot={GetTeam=function()return 2 end,GetNearbyLaneCreeps=empty,
        GetNearbyTowers=function(_,_,enemy)return enemy and s.towers or {}end,
        IsChanneling=function()return s.channel end,HasModifier=function(_,name)return name=='modifier_teleporting'and s.tp end,
        GetActualIncomingDamage=function(_,damage)return damage end}
    local function unit(name)
        local u={name=name or 'npc_dota_generic_attacker',team=3,distance=100,damage=60,period=1,visible=true,alive=true,target=bot,hero=false}
        u.IsNull=no;u.IsAlive=function()return u.alive end;u.CanBeSeen=function()return u.visible end
        u.IsBuilding=function()return u.building==true end;u.IsHero=function()return u.hero end
        u.GetTeam=function()return u.team end;u.HasModifier=no
        u.GetUnitName=function()assert(u.visible,'hidden name read');return u.name end
        u.GetAttackTarget=function()assert(u.visible,'hidden attack target read');return u.target end
        u.IsDisarmed=function()return u.disarmed end
        u.GetAttackRange=function()return 150 end
        u.GetAttackDamage=function()s.reads=s.reads+1;return u.damage end
        u.GetSecondsPerAttack=function()return u.period end
        return u
    end
    s.bot,s.unit=bot,unit
    local enemy=unit('npc_dota_hero_enemy');enemy.hero=true;enemy.damage=999
    s.units={enemy,unit()};s.attacker=s.units[2]
    local J={IsValidHero=function(u)return u.visible and u.alive and u.hero end,
        IsValidBuilding=function(u)return u.visible and u.alive and u.building end,
        IsSuspiciousIllusion=no,IsMeepoClone=no,IsLethalChaseStep=no,
        IsInRange=function(_,u,range)return u.distance<=range end,
        GetVisibleThreatAt=function(_,enemies,point,seconds)
            check(#enemies==1 and enemies[1]==enemy and seconds==3,'same original hero-threat input and time window')
            return s.heroDamage
        end}
    s.j=J
    local env=setmetatable({J=J,bot=bot,botName='npc_dota_hero_fixture',
        UNIT_LIST_ALL=1,TEAM_NEUTRAL=4,TEAM_NONE=0,DAMAGE_TYPE_PHYSICAL=1,
        BOT_MODE_DESIRE_ABSOLUTE=1,GetTeam=bot.GetTeam,
        GetUnitList=function()return s.units end,GetDroppedItemList=empty,
        GetUnitToUnitDistance=function(_,u)return u.distance end,
        DotaTime=function()return 370 end,GetScriptDirectory=function()return'bots'end,
        require=function(path)
            assert(path=='bots/FunLib/engine_probe')
            return {Emit=function(_,actor,event,interval,...)
                check(actor==bot and event=='retreat-focused-threat-bid'and interval==.7)
                s.receipt=table.concat({...},' ')
            end}
        end}, {__index=_G})
    setfenv(assert(loadstring(valid)),env)()
    s.evaluate=setfenv(assert(loadstring(context..'\nreturn function()\n'
        ..'local botHP=state.health/1000;local botHealth=state.health;local botHealthRegen=0\n'
        ..'local botLocation=0;local botTarget=nil;local nAllyHeroes,nEnemyHeroes\n'
        ..consumer..'\nreturn 0,C.focusedUnitDps\nend')),setmetatable({state=s},{__index=env}))()
    return s
end
do
    local s=fixture();local bid=s.evaluate()
    check(bid==1.15,'visible focused nonhero damage must reach the active lethal retreat bid')
    check(s.reads==1 and s.commands==0,'hero damage is not counted again and evaluation issues no order')
end
for _,kind in ipairs({'skeleton','ward','golem','unknown-name','building-twice'})do
    local s=fixture();local u=s.attacker
    u.name=({skeleton='npc_dota_wraith_king_skeleton_warrior',ward='npc_dota_shadow_shaman_ward_1',
        golem='npc_dota_warlock_golem', ['unknown-name']='npc_dota_test_new_summon'})[kind]or'enemy_tower'
    if kind=='building-twice'then u.building=true;s.towers={u}end
    check(s.evaluate()==1.15,'live fatal consumer includes visible focused '..kind)
    check(s.reads==1,'one attacker is counted once, including a tower also present in all units')
end
for _,kind in ipairs({'other-target','hidden','dead','ally','neutral','team-none','out-of-range',
    'disarmed','harmless','slow','channel','teleport'})do
    local s=fixture();local u=s.attacker
    if kind=='other-target'then u.target={}
    elseif kind=='hidden'then u.visible=false
    elseif kind=='dead'then u.alive=false
    elseif kind=='ally'then u.team=2
    elseif kind=='neutral'then u.team=4
    elseif kind=='team-none'then u.team=0
    elseif kind=='out-of-range'then u.distance=231
    elseif kind=='disarmed'then u.disarmed=true
    elseif kind=='harmless'then u.damage=1
    elseif kind=='slow'then u.period=10
    elseif kind=='channel'then s.channel=true
    elseif kind=='teleport'then s.tp=true end
    check(s.evaluate()==0,'normal occupancy/committed channel is unchanged for '..kind)
end
do
    local s=fixture();check(s.evaluate()==1.15)
    s.attacker.target={}
    local bid,dps=s.evaluate()
    check(bid==0 and dps==0,'a disengaged attacker cannot leave stale damage in the next context')
end
do
    local s=fixture();s.j.Customize={TraceEngineDispatch=true,TraceSideLaneExit=true}
    check(s.evaluate()==1.15 and s.reads==1,'observability does not re-evaluate the damage model')
    check(s.receipt:find('nonhero=180',1,true)and s.receipt:find('hero=850',1,true)
        and s.receipt:find('healthBudget=1000',1,true),'only the estimates that produced the actual bid are recorded')
end
print('PASS active focused nonhero retreat '..n..' checks')
