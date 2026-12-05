-- Ready ordinary resources share one selected shot owner across idle, native
-- movement and an already-owned approach. These are explicit API fixtures;
-- replay geometry alone is not permission to take the historical shot.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local function section(s,a,b)
    local i=assert(s:find(a,1,true));return s:sub(i,assert(s:find(b,i+#a,true))-1)
end
local source=read('tests/test_native_side_critical_shot.lua')
local first=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local away=section(source,'local function nativeAwayScene()', '\ndo\n')
local dispatch=section(source,'local fixture,selectRoam=prefix(', '\nfor _,side in ipairs({1,3})do')
local owned=section(source,'local function realMoveObservation(kind)', '\nfor _,kind in ipairs({\'stage\',\'rejoin\'})do')
local realScene,proposal,nativeScene,dispatchScene,selectRoam,ownedScene=assert(loadstring(
    first..'\n'..away..'\n'..dispatch..'\n'..owned
    ..'\nreturn realScene,proposal,nativeAwayScene,dispatchScene,selectRoam,realMoveObservation'))()
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end

do
    local s=nativeScene();s.forward=true;s.enemies={}
    local d=s.j.QualifyLaneCreepApproach(s.bot,s.lane,s.near,s.bot:GetLocation(),nil,{},'lane-last-hit')
    check(d.allow and d.kind=='in-range','the current in-place shot has full production qualification')
    local offer=proposal(s)
    check(offer and offer.kind=='shot' and offer.target==s.near,
        'a qualified ready ordinary last hit must not wait for native movement to turn away')
    check(offer.nativeMoveEvidence and #s.orders==0,'native movement hands off only a read-only proof')
end

for _,projection in ipairs({-180,0,180})do
    local s=nativeScene();s.enemies={}
    s.bot.GetExtrapolatedLocation=function()return s.env.Vector(projection,0)end
    local offer=assert(proposal(s))
    check(offer.kind=='shot','every plain native movement direction uses the same ready-resource contract')
    s.bot.mode=s.engine.BOT_MODE_ROAM;s.engine.nativeMoveEvidence=offer.nativeMoveEvidence
    local selected=proposal(s)
    check(selected and selected.kind=='shot' and #s.orders==0,'the selected callback revalidates the same movement and target')
end

for _,kind in ipairs({'stage','rejoin'})do
    local s=ownedScene(kind);s.enemies={}
    local offer=Resource.ShotCandidate(s.j,s.engine,s.bot,s.lane,{},nil,s.observation,nil,s.task)
    check(offer and offer.kind=='shot' and #s.orders==1,
        'an owned approach reaching a ready ordinary creep must retain collection, without requiring an enemy contest')
end

for _,lane in ipairs({1,3})do for _,team in ipairs({2,3})do
    for _,entry in ipairs({'idle','toward','stationary','away'})do
        local s=dispatchScene();s.assigned,s.team=lane,team;s.hiddenEnemy=true
        s.env.J.GetNearbyHeroes=function()return {}end
        if entry~='idle'then
            s.action=2
            s.bot.GetExtrapolatedLocation=function()
                return s.pos+(entry=='away' and -180 or entry=='toward' and 60 or 0)
            end
        end
        -- A setup/task just ended. A fresh collectible creep is necessary
        -- resource work, even while optional positioning is still cooling down.
        s.bot.ohaNativeSideLaneRearmAt=s.now+1
        check(not s.handoff.OwnsLaneWork(s.bot),'a ready shot has one successor during optional rearm')
        selectRoam(s)
        local task=assert(s.bot.ohaNativeSideLaneTask)
        check(task.kind=='shot' and #s.commands==1 and task.order==s.owner.Current(s.bot),
            'selected ordinary resource work submits once through the existing attack owner')
        local deadline=task.expires
        s.now=s.now+.05;selectRoam(s)
        check(s.bot.ohaNativeSideLaneTask==task and task.expires==deadline and #s.commands==1,
            'the accepted shot neither duplicates its order nor extends its original release deadline')
        s.last=s.now;s.windup=false;s.handoff.Think(s.bot)
        check(not s.bot.ohaNativeSideLaneTask and #s.commands==1,'actual release hands the original shot back without cancellation')
    end
end end

for _,failure in ipairs({'windup','pending','queue','cast','tp','root','pressure','unsafe','other-target',
    'other-mode','other-order','different-target','future-proof','changed-lane','hidden','not-lethal','unknown-risk'})do
    local s=nativeScene();s.forward=true;s.enemies={}
    local initial=assert(proposal(s));local b,j=s.bot,s.j
    b.mode=s.engine.BOT_MODE_ROAM;s.engine.nativeMoveEvidence=initial.nativeMoveEvidence
    if failure=='windup'then b.attacking=true;b.target=s.near
    elseif failure=='pending'then j.HasPendingLaningLastHit=function()return true end
    elseif failure=='queue'then s.queued=1
    elseif failure=='cast'then b.casting=true
    elseif failure=='tp'then b.mods.modifier_teleporting=true
    elseif failure=='root'then b.rooted=true
    elseif failure=='pressure'then s.harm=600
    elseif failure=='unsafe'then s.harm=600
    elseif failure=='other-target'then b.target=s.other
    elseif failure=='other-mode'then b.mode=4
    elseif failure=='other-order'then j.IssueOwnedAction(b,'other','Action_MoveToLocation',s.env.Vector(20,0))
    elseif failure=='different-target'then initial.nativeMoveEvidence.target=s.other
    elseif failure=='future-proof'then initial.nativeMoveEvidence.observedAt=s.now+1
    elseif failure=='changed-lane'then initial.nativeMoveEvidence.lane=2
    elseif failure=='hidden'then s.near.hidden=true
    elseif failure=='not-lethal'then s.near.hp=260
    elseif failure=='unknown-risk'then s.heroMissing=true end
    local offer=proposal(s)
    check(not offer or offer.kind~='shot','ready-resource handoff cannot bypass '..failure)
end
print('native ready-resource checks: '..checks)
