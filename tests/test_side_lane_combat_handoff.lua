-- Actual callback registration, planner, policy and executor. The fallback
-- test expert requests real owned actions; it is not a substitute for a C++
-- return-nil contract. The legacy full expert is smoke-tested below as well.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,msg)n=n+1;assert(v,msg)end
local function register(s,actual)
    local e,j,b=s.env,s.j,s.bot;local old=e.require
    s.expertBids,s.expertThinks=0,0
    local foe=s.unit('visible-enemy',100,0);s.foe=foe
    if s.prepareReal then s.prepareReal(foe) end
    local expert={GetDesire=function()s.expertBids=s.expertBids+1;return s.expertScore or .99 end,
        Think=function()
            s.expertThinks=s.expertThinks+1
            if s.expertFault then error('combat-fixture-error')end
            return j.IssueOwnedAction(b,'combat','Action_AttackUnit',foe,true)
        end}
    e.require=function(path)
        if path=='bots/FunLib/custom_loader'then return j.Customize end
        if path=='bots/FunLib/jmz_func'then return j end
        if path=='bots/FunLib/utils'then return j.Utils end
        if path=='game/botsinit'then return setfenv(assert(loadfile('game/botsinit.lua')),e)()end
        return old(path)
    end
    e.dofile=function(path)
        check(path=='bots/FunLib/override_generic/mode_attack_generic','paired callback uses the complete existing expert')
        return actual and setfenv(assert(loadfile(path..'.lua')),e)()or expert
    end
    e.GetDesire=nil;e.Think=nil;e.OnStart=nil;e.OnEnd=nil
    setfenv(assert(loadfile('bots/mode_attack_generic.lua')),e)()
    return e
end

do
    local s=fixture(true);s.bot.mode=2;local e=register(s)
    check(e.GetDesire()==0 and s.expertBids==0,'qualified core last hit excludes competing Attack, even a high fallback score')
    check(s:bid(3)==.84,'ordinary resource score is unchanged')
    s.bot.mode=3;s:run()
    check(#s.orders==1 and s.orders[1][1]=='attack' and s.orders[1][2]==s.near,'actual selected executor consumes the qualified creep')
end
do
    local s=fixture(true);s.bot.range=150;s.near.hp=550;s.near.loc=s.env.Vector(300,0);s.setupPoint=s.env.Vector(140,0)
    local e=register(s)
    check(e.GetDesire()==0,'qualified contact excludes hero combat before the creep is already lethal')
    s:run();s.now=180.1;s.bot.loc=s.env.Vector(30,0)
    check(e.GetDesire()==0 and s.expertBids==0,'accepted progressing contact keeps the same exclusive successor')
end
do
    local s=fixture(true);s.near.hp=140;s.j.GetTotalAttackWillRealDamage=function(_,seconds)return seconds>.5 and 80 or 40 end
    local e=register(s)
    check(e.GetDesire()==0,'near-future resource waiting also excludes hero combat')
end
do
    local s=fixture(true);s.creeps={};s.bot.mode=2;local e=register(s)
    check(e.GetDesire()==.99 and s.expertBids==1,'ordinary default has a concrete combat desire, never nil passthrough')
    e.Think()
    check(s.expertThinks==1 and s.orders[1][2]==s.foe,'complete fallback actually executes through owned action policy')
    check(s.bot.ohaUnifiedSideLane.combatDispatch==nil,'combat permission ends with the synchronous Think')
    local before=#s.orders;s.j.IssueOwnedAction(s.bot,'combat','Action_MoveToLocation',s.env.Vector(500,0))
    check(#s.orders==before,'fallback permission cannot leak into another callback')
end
do
    local s=fixture(true);s.creeps={};s.bot.mode=2;local e=register(s);e.GetDesire()
    s.creeps={s.near};e.Think()
    check(s.expertThinks==0 and #s.orders==0,'fresh selected callback discovers a new creep and denies stale combat permission')
end
do
    local s=fixture(true);s.bot.mode=2;s.bot.target=s.unit('committed-hero',100,0);s.bot.attacking=true
    local old=s.j.GetAttackProDelayTime
    s.j.GetAttackProDelayTime=function(b,t,only)if only then return .2,.2,0 end;return old(b,t)end
    local e=register(s)
    check(e.GetDesire()==.9,'real current Attack windup keeps its actual selected mode')
    e.Think();check(s.expertThinks==0 and #s.orders==0,'protection does not run a second hero order or clear')
    s.now=180.3;s.j.GetAttackProDelayTime=function(b,t,only)if only then return 0,0,0 end;return old(b,t)end
    check(e.GetDesire()==0 and s:bid(3)==.84,'release hands immediately to qualified resource, without reserving the next hero swing')
end
for _,kind in ipairs({'cast','queue','macro','phase-exit','death','fountain','fault'})do
    local s=fixture(true);s.creeps={};s.bot.mode=2
    if kind=='cast'then s.bot.casting=true
    elseif kind=='queue'then s.queued=1;s.queuedKind=6
    elseif kind=='macro'then s.accepted={id='selected-teleport'}
    elseif kind=='phase-exit'then s.now=901
    elseif kind=='death'then s.bot.IsAlive=function()return false end
    elseif kind=='fountain'then s.bot.IsInvulnerable=function()return true end
    else s.expertFault=true end
    local e=register(s);local bid=e.GetDesire()
    if kind=='cast'or kind=='queue'then
        e.Think();check(s.expertThinks==0 and #s.orders==0,'combat preserves '..kind)
    elseif kind=='death'or kind=='fountain'then
        check(type(e.Think)=='function'and bid==0,'paired callbacks are installed but inactive during '..kind)
    elseif kind=='fault'then
        local ok=pcall(e.Think);check(not ok,'expert failure is surfaced')
        check(s.bot.ohaUnifiedSideLane.combatDispatch==nil,'expert failure also releases dispatch permission')
    else
        e.Think();check(bid==.99 and s.expertThinks==1 and #s.orders==1,'complete successor remains usable at '..kind)
    end
end
for _,kind in ipairs({'feature-off','mid-role','mid-lane','special-mode','unknown-role'})do
    local s=fixture(true)
    if kind=='feature-off'then s.j.Customize.UnifiedSideLaneController=false
    elseif kind=='mid-role'then s.j.GetPosition=function()return 2 end
    elseif kind=='mid-lane'then s.lane=s.env.LANE_MID
    elseif kind=='special-mode'then s.env.GetGameMode=function()return s.env.GAMEMODE_MO end
    else s.j.GetPosition=function()return nil end end
    local e=register(s)
    check(e.GetDesire==nil and e.Think==nil,'original native registration remains absent for '..kind)
end

-- Load the full production fallback, not just the interface test double.
for _,phase in ipairs({180,901})do
    local s=fixture(true);local j,b,e=s.j,s.bot,s.env
    s.creeps={};s.bot.mode=2;s.now=phase
    s.prepareReal=function(foe)
        foe.hp=500;foe.name='npc_dota_hero_axe'
        foe.IsHero=function()return true end;foe.IsInvulnerable=function()return false end
        foe.IsNull=function()return false end
        foe.GetMaxHealth=function()return 1000 end;foe.GetHealthRegen=function()return 0 end
        foe.GetPlayerID=function()return 6 end
        foe.GetEstimatedDamageToTarget=function()return 50 end
        b.GetBoundingRadius=function()return 24 end;b.GetPlayerID=function()return 0 end
        b.IsStunned=function()return false end;b.IsHexed=b.IsStunned;b.IsNightmared=b.IsStunned
        b.WasRecentlyDamagedByCreep=b.IsStunned;b.WasRecentlyDamagedByTower=b.IsStunned
        b.GetEstimatedDamageToTarget=function()return 100 end
        b.GetNearbyHeroes=function()return s.hideEnemy and {}or{foe}end
        j.IsValidHero=function(u)return u~=nil and u:CanBeSeen()and u:IsAlive()and u:IsHero()end
        j.WeAreStronger=function()return true end
        j.IsInLaningPhase=function()return s.now<900 end
        j.IsRetreating=function()return false end
        j.GetAlliesNearLoc=function()return {b}end
        j.GetEnemiesNearLoc=function()return s.hideEnemy and {}or{foe}end
        j.GetTeamFightLocation=function()end
        j.IsInTeamFight=function()return false end
        j.GetSpecialModeAllies=function()return {b}end
        j.GetTotalEstimatedDamageToTarget=function()return 300 end
        j.IsEarlyGame=function()return true end;j.IsMidGame=function()return false end
        j.GetAttackableWeakestUnit=function()return not s.hideEnemy and foe or nil end
        j.TryHoldFightApproach=function()return false end;j.TryTeamfightSpread=j.TryHoldFightApproach
        e.UNIT_LIST_ALLIED_HEROES=1;e.UNIT_LIST_ENEMY_HEROES=2;e.UNIT_LIST_ENEMIES=3
        e.GetUnitList=function(kind)return kind==1 and {b}or s.hideEnemy and {}or{foe}end
        e.RemapValClamped=function(x,a,z,c,d)return c+(d-c)*math.max(0,math.min(1,(x-a)/(z-a)))end
        e.GetTeamPlayers=function()return {}end;e.GetOpposingTeam=function()return 3 end
        e.DAMAGE_TYPE_ALL=3;e.DAMAGE_TYPE_PHYSICAL=1
        e.BOT_MODE_DESIRE_NONE=0;e.BOT_MODE_DESIRE_VERYLOW=.1
        e.BOT_MODE_DESIRE_MODERATE=.5;e.BOT_MODE_DESIRE_VERYHIGH=.8;e.BOT_MODE_DESIRE_ABSOLUTE=1
    end
    local callback=register(s,true)
    check(callback.GetDesire()>0,'real full combat expert offers visible engagement at phase '..phase)
    callback.Think()
    check(#s.orders==1 and s.orders[1][1]=='attack'and s.orders[1][2]==s.foe,
        'real full combat expert executes visible engagement at phase '..phase)
    s.now=phase+.2;s.hideEnemy=true;s.foe.hidden=true
    s.foe.GetHealth=function()error('hidden health read')end
    s.foe.GetLocation=function()error('hidden position read')end
    check(callback.GetDesire()==0,'hidden target does not retain a fabricated visible fight at phase '..phase)
end

print('side lane paired combat handoff: '..n..' checks passed')
