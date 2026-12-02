-- Reproduce an old authority cancelling a later, same-type hero movement.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return(s:gsub('\r\n','\n'))
end
local function section(s,a,b)
    local first=assert(s:find(a,1,true),a);local last=assert(s:find(b,first,true),b)
    return s:sub(first,last-1)
end
local original=read('tests/test_lane_creep_approach.lua')
local start=assert(original:find("run('actual old visible-plus-LastSeen",1,true))
local base=assert(loadstring(original:sub(1,start-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local executor=section(lane,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local jsrc=read('bots/FunLib/jmz_func.lua')
local guards=section(jsrc,'function J.HasQueuedAction(', 'local TempMovableModifierNames =')
local skills={
    wk=section(read('bots/BotLib/hero_skeleton_king.lua'),'function X.SkillsComplement()', 'function X.ConsiderQ()'),
    dk=section(read('bots/BotLib/hero_dragon_knight.lua'),'function X.SkillsComplement()', 'function X.ConsiderBreatheFire()'),
    ss=section(read('bots/BotLib/hero_shadow_shaman.lua'),'function X.SkillsComplement()', 'function X.GetLaneShacklesTarget()')}
local checks=0
local function check(value,why)checks=checks+1;assert(value,why)end
local function fixture(hero)
    hero=hero or 'wk'
    local s=base();s.now=40;s.goal=s.env.Vector(300,0,0)
    s.env.bot=s.bot;s.env.botAssignedLane=s.lane;s.env.nInRangeEnemy=s.enemies
    s.env.GetBot=function()return s.bot end
    s.bot.NumQueuedActions=function()return s.queue or 0 end
    s.bot.IsInvisible=function()return false end
    s.bot.IsInvulnerable=function()return false end
    s.bot.IsStunned=function()return s.stunned==true end
    s.bot.IsSilenced=function()return false end
    s.bot.IsHexed=function()return false end
    s.bot.IsNightmared=function()return false end
    s.bot.GetLevel=function()return 1 end
    s.bot.GetMana=function()return 291 end
    s.bot.GetMaxMana=function()return 291 end
    s.bot.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};s.bot.action=1 end
    s.bot.Action_MoveToUnit=function(_,target)s.orders[#s.orders+1]={'unit',target}end
    s.j.GetNearbyHeroes=function()return s.enemies end
    s.j.GetAlliesNearLoc=function()return {} end
    s.j.GetProperTarget=function()return nil end
    s.j.IsDefending=function()return false end
    s.j.IsItemAvailable=function()return nil end
    s.j.SetReportMotive=function()end
    s.bot.GetNearbyHeroes=function()return s.enemies end
    s.bot.GetAbilityByName=function()return {} end
    s.env.abilityW={IsHidden=function()return false end}
    s.env.X={ConsiderQ=function()return .5,s.enemies[1],s.env.Vector(100,200,0)end}
    if hero=='dk'then
        s.env.X.ConsiderElderDragonForm=function()return 0 end
        s.env.X.ConsiderBreatheFire=function()return .5,s.env.Vector(400,200,0),s.env.Vector(100,200,0)end
    elseif hero=='ss'then
        s.env.X.ConsiderW=function()return 0 end
        s.env.X.ConsiderR=function()return 0 end
        s.env.X.GetLaneShacklesTarget=function()return nil end
        s.env.X.ConsiderQ=function()return .5,s.enemies[1],'fixture-selected',s.env.Vector(100,200,0)end
    end
    setfenv(assert(loadstring(guards..'\n'..skills[hero])),s.env)()
    s.issue,s.stop=setfenv(assert(loadstring(executor..'\nreturn IssueQualifiedLaneCreepMove,StopOwnedLaneCreepMove')),s.env)()
    s.env.require('bots/FunLib/action_owner').Install(s.bot)
    function s:approach()
        return self.issue(self.goal,self.creep,nil,self.enemies,'lane-fallback')
    end
    return s
end

for _,hero in ipairs({'wk','dk','ss'})do
    local s=fixture(hero);check(s:approach(),'real creep approach must issue')
    local old=s.bot.ohaLaneCreepApproachLastOrder
    s.now=s.now+.1;s.env.X.SkillsComplement()
    check(#s.orders==2 and s.orders[2][1]=='move' and s.orders[2][2].y==200,
        'real '..hero..' execution must replace the goal while action type remains MOVE')
    s.creep.hidden=true -- The old visible resource is lost; no fabricated damage veto.
    local stopped=s.stop(nil,s.enemies)
    check(not stopped and #s.orders==2,
        'old creep cancellation must not clear the later hero movement when its old target is lost')
    check(not s.bot.ohaLaneCreepApproachLastOrder,'hero takeover releases old creep authority')
    check(old.moveOwner~=s.bot.ohaLaneMoveOwner,'same-type movement has a distinct submission identity')
    -- Even a stale receipt restored by an old observer has no cancellation rights.
    s.bot.ohaLaneCreepApproachLastOrder=old
    local queries=s.calls.threat
    check(not s.stop(nil,s.enemies) and #s.orders==2 and s.calls.threat==queries,
        'identity mismatch releases stale metadata without cancelling or recomputing another move')
end

do
    local s=fixture();s:approach();s.creep.hidden=true
    check(s.stop(nil,s.enemies)==true and s.orders[2][1]=='clear',
        'the current creep owner still cancels its own move on actual target loss')
end
for _,hero in ipairs({'wk','dk','ss'})do
for _,kind in ipairs({'using','casting','channeling','teleport','queue','stunned'})do
    local s=fixture(hero);s:approach();local old=s.bot.ohaLaneCreepApproachLastOrder
    if kind=='teleport'then s.bot.mods.modifier_teleporting=true;s.bot.channeling=true
    elseif kind=='queue'then s.queue=1
    elseif kind=='stunned'then s.stunned=true
    else s.bot[kind]=true end
    s.env.X.SkillsComplement()
    check(#s.orders==1,'real hero '..hero..' '..kind..' guard must retain its original action')
    check(s.bot.ohaLaneCreepApproachLastOrder==old,'protected hero callback cannot fabricate a handoff')
end
end

do
    local s=fixture();s.env.X.SkillsComplement();local heroOwner=s.bot.ohaLaneMoveOwner
    check(s:approach(),'later qualified Lane move can take over a hero move')
    local current=s.bot.ohaLaneMoveOwner
    check(current.id==heroOwner.id+1 and current.clock==heroOwner.clock and current~=heroOwner,
        'same-frame submissions still receive different monotonically increasing identities')
    check(not s.j.CancelLaneMove(s.bot,heroOwner) and #s.orders==2,
        'the prior hero owner cannot cancel a later Lane move')
    local order=s.bot.ohaLaneCreepApproachLastOrder
    s.harm=10000
    check(not s:approach() and #s.orders==2 and s.bot.ohaLaneMoveOwner==current
        and s.bot.ohaLaneCreepApproachLastOrder==order,
        'a real fresh safety rejection neither submits nor hands off ownership')
    check(s.stop(nil,s.enemies) and #s.orders==3 and s.orders[3][1]=='clear',
        'the current owner still stops its own newly dangerous move')
    check(not s.stop(nil,s.enemies) and #s.orders==3,'cancellation occurs once')
end
do
    local s=fixture();s:approach();local old=s.bot.ohaLaneMoveOwner
    local receipt=s.bot.ohaLaneCreepApproachLastOrder
    local move=s.bot.Action_MoveToLocation
    s.bot.Action_MoveToLocation=function()error('fixture API exception')end
    check(not pcall(s.j.SubmitLaneMove,s.bot,s.goal,'failed-call')
        and s.bot.ohaLaneMoveOwner==old and s.bot.ohaLaneCreepApproachLastOrder==receipt,
        'an API exception must not publish a new owner or retire the prior receipt')
    s.bot.Action_MoveToLocation=move
    local nextOwner=s.j.SubmitLaneMoveToUnit(s.bot,s.creep,'hold-wave-unit')
    check(nextOwner~=old and nextOwner.target==s.creep and s.orders[2][2]==s.creep
        and not s.bot.ohaLaneCreepApproachLastOrder,'MoveToUnit preserves the original target and hands off too')
    check(not s.j.CancelLaneMove(s.bot,old) and #s.orders==2,'old point movement cannot clear a newer unit movement')
end
for _,kind in ipairs({'using','casting','channeling','teleport','queue','pending','mode','action'})do
    local s=fixture();s:approach();s.creep.hidden=true
    if kind=='teleport'then s.bot.mods.modifier_teleporting=true
    elseif kind=='queue'then s.queue=1
    elseif kind=='pending'then s.j.HasPendingLaningLastHit=function()return true end
    elseif kind=='mode'then s.bot.mode=4
    elseif kind=='action'then s.bot.action=1
    else s.bot[kind]=true end
    check(not s.stop(nil,s.enemies) and #s.orders==1,
        'old cancel protection for '..kind..' remains effective even when its resource is lost')
end
print('PASS lane move handoff '..checks..' checks')
