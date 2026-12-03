-- Actual Issue and final callback installation blocks, not observer mirrors.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a');f:close();return (s:gsub('\r\n','\n'))
end
local function section(text,first,last)
    local a=assert(text:find(first,1,true),first);local b=assert(text:find(last,a,true),last)
    return text:sub(a,b-1)
end
local source=read('tests/test_lane_resource_stage_consumers.lua')
local marker=assert(source:find('do\n    local s=fixture();local consumed',1,true))
local base=assert(loadstring(source:sub(1,marker-1)..'\nreturn fixture'))()
local lane=read('bots/mode_laning_generic.lua')
local generic=read('bots/ability_item_usage_generic.lua')
local moduleCode=read('bots/FunLib/lane_creep_execution_trace.lua')
local executor=section(lane,'local function LaneCreepApproachEnabled(', 'local function TryBlockedSideLaneReplan(')
local laneInstall=lane:sub(assert(lane:find('-- Lane creep execution callback boundary:',1,true)))
local genericInstall=section(generic,'-- Lane creep execution callback boundary:','return X')
local checks=0
local function check(value,why)checks=checks+1;assert(value,why)end
local function fixture(enabled)
    local s=base();s.now=31.2;s.logs={};s.audit={}
    s.j.Customize.TraceEngineDispatch=true;s.j.Customize.TraceSideLaneExit=true
    s.j.Customize.TraceLaneCreepExecution=enabled~=false
    s.env.print=function(line)
        if line:find('lane-creep-execution ',1,true)then s.logs[#s.logs+1]=line end
    end
    s.probe=setfenv(assert(loadstring(moduleCode)),s.env)()
    local previousRequire=s.env.require
    s.env.require=function(path)
        if path=='bots/FunLib/lane_creep_execution_trace'then return s.probe end
        return previousRequire(path)
    end
    function s.bot:IsStunned()return false end
    function s.bot:IsHero()return true end
    function s.bot:IsInvulnerable()return false end
    function s.bot:IsIllusion()return false end
    function s.bot:DistanceFromFountain()return 5000 end
    s.env.LaneCamp={Cancel=function()s.audit[#s.audit+1]='camp-cancel'end}
    s.issue,s.stop=setfenv(assert(loadstring(executor..'\nreturn IssueQualifiedLaneCreepMove,StopOwnedLaneCreepMove')),s.env)()
    return s
end
local function issue(s)
    return s.issue(s.env.Vector(300,0,0),s.creep,nil,s.enemies,'lane-fallback',
        function()s.audit[#s.audit+1]='qualified'end,s.goal)
end
do
    local off,on=fixture(false),fixture(true)
    local a,ad=issue(off);local b,bd=issue(on)
    check(a==b and ad.allow==bd.allow and #off.orders==1 and #on.orders==1,'on/off real Issue returns and Move count are unchanged')
    check(off.orders[1][1]=='move'and on.orders[1][1]=='move'
        and off.orders[1][2].x==on.orders[1][2].x and off.orders[1][2].y==on.orders[1][2].y,'on/off sends the same original actual endpoint')
    check(table.concat(off.audit,',')==table.concat(on.audit,',')and on.audit[1]=='qualified','original onQualified action order is preserved')
    check(off.calls.threat==on.calls.threat and off.calls.seen==on.calls.seen and off.enumerations==on.enumerations,'trace does not duplicate visible, recent or nonhero qualification')
    check(not off.bot.ohaLaneCreepExecutionTrace and on.bot.ohaLaneCreepExecutionTrace~=nil,'only a real active Move registers a diagnostic')
    local a=on.bot.ohaLaneCreepApproachLastOrder;local d=on.bot.ohaLaneCreepExecutionTrace.diag
    check(d.authority==a and d.expires==a.expires and d.point.x==a.nativePoint.x and d.requested.x==on.goal.x,'Register consumes the real post-Move authority/expiry and preserves intent')
    check(#on.logs==1 and on.logs[1]:find('phase=registered',1,true),'first Move does not fabricate an old-ticket before sample')
    local first=d.id;issue(on)
    check(#on.orders==2 and on.bot.ohaLaneCreepExecutionTrace.diag.id==first+1,'same-clock second real Move gets its own observational ID')
    check(on.logs[2]:find('phase=before-next-move',1,true)and on.logs[3]:find('phase=registered',1,true),'old diagnostic is observed before actual next Move, new authority is registered after')
end
for _,kind in ipairs({'channel','risk','query-only'})do
    local s=fixture()
    if kind=='channel'then s.bot.channeling=true
    elseif kind=='risk'then s.harm=500 end
    if kind=='query-only'then s:qualify(s.env.Vector(300,0,0),'lane-fallback')else issue(s)end
    check(#s.orders==0 and not s.bot.ohaLaneCreepExecutionTrace,'real '..kind..' is not promoted to an execution diagnostic')
end
do
    local s=fixture();issue(s);local authority=s.bot.ohaLaneCreepApproachLastOrder
    s.harm=500
    s.bot.Action_ClearActions=function()s.orders[#s.orders+1]={'clear'};s.bot.action=1 end
    local stopped=s.stop(nil,s.enemies)
    check(stopped and s.orders[2][1]=='clear'and not s.bot.ohaLaneCreepApproachLastOrder,'original StopOwned cancellation still occurs exactly once')
    check(s.bot.ohaLaneCreepExecutionTrace.diag.authority==authority,'clearing real authority leaves only its bounded diagnostic copy')
end

local function installLane(s,hasThink)
    s.env.botName='npc_dota_hero_skeleton_king';s.env.BOT_MODE_DESIRE_NONE=0
    s.env.PickOneAnnouncer=function()end;s.env.AnnounceMessages=function()end
    s.env.IsInvulnerableOutsideFountain=function()return false end
    local observed=0
    s.j.ObserveSideLaneCreepDrag=function()observed=observed+1 end
    s.j.GetDefenseTeleportDuty=function()return 'cover'end
    s.j.CanNotUseAction=function()return true end
    local get=section(lane,'function GetDesire()','-- Diagnostic wrapper covers')
    local think=section(lane,'local function ThinkLane()','-- Omitting this callback')
    local finish=section(lane,'function OnEnd()','function PickOneAnnouncer()')
    setfenv(assert(loadstring(get..'\n'..think..'\n'..finish..'\nThink='..(hasThink and 'ThinkLane'or'nil'))),s.env)()
    local original={GetDesire=s.env.GetDesire,Think=s.env.Think,OnEnd=s.env.OnEnd}
    setfenv(assert(loadstring(laneInstall)),s.env)()
    return original,function()return observed end
end
for _,hasThink in ipairs({false,true})do
    local s=fixture();issue(s);local original,observed=installLane(s,hasThink)
    check((s.env.Think~=nil)==hasThink,'final Lane wrapper preserves native nil Think contract')
    check(s.env.GetDesire()==0 and observed()==1,'real final GetDesire early return is called once and retains its bid')
    if hasThink then
        check(select('#',s.env.Think())==0 and #s.orders==1,'real protected Think does not add a Clear/Move or return value')
    end
    s.env.OnEnd()
    check(not s.bot.ohaLaneCreepApproachLastOrder and s.audit[#s.audit]=='camp-cancel','actual OnEnd cleanup remains owned by the original callback')
    check(s.bot.ohaLaneCreepExecutionTrace~=nil,'OnEnd cleanup cannot erase the independent fixed diagnostic')
    s=fixture(false);local off=installLane(s,hasThink)
    check(s.env.GetDesire==off.GetDesire and s.env.Think==off.Think and s.env.OnEnd==off.OnEnd,'disabled final installation preserves all original Lane identities')
end
do
    local s=fixture();issue(s);s.env.X={};s.env.Customize={ThinkLess=1};s.env.botName='npc_dota_hero_skeleton_king'
    s.bot.frameProcessTime=.1
    s.bot.lastAbilityFrameProcessTime=s.now-1;s.bot.lastItemFrameProcessTime=s.now-1
    local refreshes,abilities,items=0,0,0
    s.env.RefreshBotHandle=function()refreshes=refreshes+1;return false end
    s.env.GetGameState=function()return 5 end;s.env.GAME_STATE_PRE_GAME=4
    s.j.CheckBotIdleState=function()end
    s.j.IsNoAbilityIllution=function()return false end;s.j.IsNoItemIllution=function()return false end
    s.j.KeepProtectedDefenseChannel=function()return false end
    s.env.BotBuild={SkillsComplement=function()abilities=abilities+1 end}
    s.env.ItemUsageComplement=function()items=items+1 end
    s.j.Customize.TraceLaneDecisions=false
    setfenv(assert(loadstring(section(generic,'function ItemUsageThink()','function X.TraceDefenseMovement(')
        ..'\n'..section(generic,'function AbilityUsageThink()','function BuybackUsageThink()'))),s.env)()
    local originalAbility,originalItem=s.env.AbilityUsageThink,s.env.ItemUsageThink
    setfenv(assert(loadstring(genericInstall)),s.env)()
    check(s.env.AbilityUsageThink==s.env.X.AbilityUsageThink and s.env.ItemUsageThink==s.env.X.ItemUsageThink,'global and X export share one identical wrapper each')
    s.env.X.AbilityUsageThink();s.env.ItemUsageThink()
    check(refreshes==2 and abilities==1 and items==1,'real ability/item callbacks execute their original refresh/complement exactly once')
    check(#s.orders==1,'callback observation adds no second Move/Clear')
    local priorRequire = s.env.require
    local protecting = true
    s.env.require = function(path)
        if path == 'bots/FunLib/native_side_lane_handoff' then
            return {ProtectsWindup=function(actor) return actor == s.bot and protecting end}
        end
        return priorRequire(path)
    end
    s.bot.ohaNativeSideLaneHandoff = true
    s.now = s.now + 1
    s.env.X.AbilityUsageThink();s.env.ItemUsageThink()
    check(abilities==1 and items==1,'ability and item consumers do not interrupt the native windup')
    protecting = false
    s.now = s.now + 1
    s.env.X.AbilityUsageThink();s.env.ItemUsageThink()
    check(abilities==2 and items==2,'a released or unsafe windup leaves ability and item decisions available')
    s.j.Customize.TraceLaneCreepExecution=false
    s.env.AbilityUsageThink=originalAbility;s.env.ItemUsageThink=originalItem
    setfenv(assert(loadstring(genericInstall)),s.env)()
    check(s.env.X.AbilityUsageThink==originalAbility and s.env.X.ItemUsageThink==originalItem,'disabled generic installation preserves original identity in globals and exports')
end
print('PASS lane creep execution consumers '..checks..' checks')
