-- Ordinary in-place last hits need the same selected owner as contested ones.
-- These are explicit production fixtures, not reconstructed replay permission.
local function read(path)
    local f=assert(io.open(path,'rb'));local text=f:read('*a'):gsub('\r\n','\n');f:close();return text
end
local function section(text,a,b)
    local first=assert(text:find(a,1,true));return text:sub(first,assert(text:find(b,first+#a,true))-1)
end
local function prefix(path,result)
    local text=read(path)
    return assert(loadstring(text:sub(1,assert(text:find('\ndo\n',1,true))-1)..'\nreturn '..result))()
end
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function yes()return true end
local function no()return false end
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local realScene,proposal=prefix('tests/test_native_side_critical_shot.lua','realScene,proposal')
do
    local s=realScene();s.enemies={}
    local decision=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,s.enemies,'lane-last-hit')
    check(decision.allow and decision.kind=='in-range','retain the real complete in-place qualification')
    local shot,work=proposal(s)
    check(shot and shot.kind=='shot' and shot.target==s.near and work,
        'an idle native core must offer its fully qualified uncontested last hit')
    check(shot.purpose=='native-idle-last-hit' and shot.urgentResource==false,
        'ordinary idle work has an explicit purpose without inventing an enemy contest')
    check(#s.orders==0 and not s.bot.ohaNativeSideLaneTask,'prediction and qualification cannot dispatch or reserve')
end

local source=read('tests/test_native_side_critical_shot.lua')
local dispatchSource=section(source,'local fixture,selectRoam=prefix(',
    '\nfor _,side in ipairs({1,3})do for _,team in ipairs({2,3})do')
local env=setmetatable({read=read,section=section,prefix=prefix,check=check,
    yes=yes,no=no,Resource=Resource},{__index=_G})
local dispatchScene,selectRoam=setfenv(assert(loadstring(dispatchSource..'\nreturn dispatchScene,selectRoam')),env)()
for _,lane in ipairs({1,3})do for _,team in ipairs({2,3})do
    local s=dispatchScene();s.assigned,s.team=lane,team;s.hiddenEnemy=true
    local j=s.env.J
    j.GetNearbyHeroes=function()return {}end
    local owns,reason=s.handoff.OwnsLaneWork(s.bot)
    check(not owns and reason=='qualified-lua-work','native Lane has an actual ordinary successor, not an empty release')
    check(#s.commands==0,'the ordinary bid remains read-only')
    selectRoam(s)
    local task=assert(s.bot.ohaNativeSideLaneTask)
    check(task.kind=='shot' and task.purpose=='native-idle-last-hit' and #s.commands==1,
        'only the existing selected Roam executor issues the ordinary core shot')
    check(task.order==s.owner.Current(s.bot) and task.order==s.bot.ohaLaningAttackOrder,
        'ordinary collection retains the one original attack receipt')
    local expires=task.expires
    s.now=s.now+.05;selectRoam(s)
    check(s.bot.ohaNativeSideLaneTask==task and #s.commands==1 and task.expires==expires,
        'a repeated callback neither duplicates the attack nor renews its release boundary')
    s.last=s.now;s.windup=false;s.handoff.Think(s.bot);s.action=1
    check(not s.bot.ohaNativeSideLaneTask and #s.commands==1,'actual release ends the original shot without clearing it')
    -- The next resource is only a future reservation, not another collectible
    -- shot. Native work keeps it; the setup cooldown cannot own a ready tail.
    j.GetLaningLastHitTarget=function()return nil,false,true end
    check(s.handoff.OwnsLaneWork(s.bot) and not s.handoff.HasReadyShot(s.bot),
        'a future native reservation remains native after the real release')
end end

for _,failure in ipairs({'native-attack','queued','casting','teleport','root','unsafe','pressure','other-duty'})do
    local s=dispatchScene();s.hiddenEnemy=true;s.env.J.GetNearbyHeroes=function()return {}end
    if failure=='native-attack'then s.windup=true;s.target=s.creep
    elseif failure=='queued'then s.queued=1
    elseif failure=='casting'then s.channel=true
    elseif failure=='teleport'then s.teleport=true
    elseif failure=='root'then s.rooted=true
    elseif failure=='unsafe'then s.safe=false
    elseif failure=='pressure'then s.pressure=true
    else s.defense={}end
    local offer=s.handoff.Desire(s.bot)
    check(not offer and #s.commands==0 and not s.bot.ohaNativeSideLaneTask,
        'ordinary work cannot bypass existing protection: '..failure)
end
print('native idle last-hit checks: '..checks)
