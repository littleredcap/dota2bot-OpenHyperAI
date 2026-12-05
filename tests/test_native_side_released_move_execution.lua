-- Real release qualifier, owner receipts and selected executor. Old native
-- Lane is deliberately modeled as retaining its prior movement direction.
local f=assert(io.open('tests/test_native_side_lane_reentry.lua','rb'))
local text=f:read('*a'):gsub('\r\n','\n');f:close()
local setup=assert(loadstring(text:sub(1,assert(text:find('\ndo\n',1,true))-1)..'\nreturn setup'))()
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function scene(mode)
    local s=setup();s.bot.mode=mode or 4;s.near.loc=s.env.Vector(400,0);s.near.hp=300
    s.bot.Action_ClearActions=function()s.bot.action=1;s.orders[#s.orders+1]={'clear'}end
    return s
end
local function acquire(s)
    local score,offer=s.handoff.Desire(s.bot)
    check(score==.82 and offer and offer.kind=='stage' and offer.purpose=='native-reentry',
        'released movement must offer one owned resource stage, not only a native Lane bid')
    check(s.laneBid()==0 and #s.orders==0 and not s.bot.ohaNativeSideLaneTask,
        'no native mode takeover or movement can occur before selection')
    return offer
end
do
    local s=scene();local offer=acquire(s);local expires=offer.releasedMoveEvidence.expires
    s.bot.mode=3
    s.handoff.Think(s.bot,offer)
    local task=s.bot.ohaNativeSideLaneTask
    check(#s.orders==1 and s.orders[1][1]=='move' and s.orders[1][2]==offer.point,
        'the selected existing executor must replace the old backward move with the exact qualified point')
    check(task and task.kind=='stage' and task.purpose=='native-reentry'
        and task.order==s.j.CurrentActionSubmission(s.bot) and task.expires==expires,
        'the original action receipt and original whole-path deadline own the approach')
    s.handoff.Think(s.bot,offer)
    check(#s.orders==1 and task==s.bot.ohaNativeSideLaneTask and task.expires==expires,
        'repeated selected ticks neither duplicate nor renew the resource move')
    s.bot.loc=offer.point
    s.handoff.Think(s.bot,offer)
    check(#s.orders==1 and s.bot.ohaNativeSideLaneTask==task,
        'arrival does not blindly abandon the still-qualified ordinary resource before its original deadline')
    s.now=expires+.01
    s.handoff.Think(s.bot,offer)
    check(not s.bot.ohaNativeSideLaneTask and #s.orders==2 and s.orders[2][1]=='clear',
        'the owned movement ends at its original deadline without acquiring another lease')
end
for _,kind in ipairs({'cast','queue','tp','danger','control','unseen','death','actor','lane','mode',
    'future-clock','expired','extended-deadline','new-order','new-action','new-target','new-point'})do
    local s=scene();local offer=acquire(s);s.bot.mode=3
    local proof=offer.releasedMoveEvidence
    if kind=='cast' then s.bot.casting=true
    elseif kind=='queue' then s.queued=1
    elseif kind=='tp' then s.bot.mods.modifier_teleporting=true
    elseif kind=='danger' then s.harm=73
    elseif kind=='control' then s.control=true
    elseif kind=='unseen' then s.recentIDs={99}
    elseif kind=='death' then s.near.invalid=true
    elseif kind=='actor' then proof.actor=s.other
    elseif kind=='lane' then proof.lane=1
    elseif kind=='mode' then proof.mode=7
    elseif kind=='future-clock' then proof.observedAt=s.now+.1
    elseif kind=='expired' then s.now=proof.expires
    elseif kind=='extended-deadline' then proof.expires=proof.observedAt+3
    elseif kind=='new-order' then s.j.IssueOwnedAction(s.bot,'different-duty','Action_MoveToLocation',s.env.Vector(-100,0))
    elseif kind=='new-action' then s.bot.action=4
    elseif kind=='new-target' then proof.target=s.other
    elseif kind=='new-point' then proof.point=s.env.Vector(1,0)end
    local before=#s.orders
    s.handoff.Think(s.bot,offer)
    check(#s.orders==before and not s.bot.ohaNativeSideLaneTask,
        'selected evidence cannot authorize changed work: '..kind)
end
do
    local s=scene();local offer=acquire(s);s.bot.mode=3
    s.handoff.Think(s.bot,offer)
    local task=s.bot.ohaNativeSideLaneTask
    s.control=true
    s.handoff.Think(s.bot,offer)
    check(not s.bot.ohaNativeSideLaneTask and #s.orders==2 and s.orders[2][1]=='clear',
        'continuation retains the original no-control release budget instead of ordinary weaker setup admission')
    s=scene(13);offer=acquire(s)
    check(s.defenseYield(s.bot,s.lane,'bid'),'ordinary defense can release to this exact qualified stage')
    s.defenseScope=false;s.bot.mode=3;s.handoff.Think(s.bot,offer)
    check(#s.orders==0,'an acquired real defense duty vetoes the later selected stage')
end
for _,kind in ipairs({'priority-ended','new-order','queue','cast','windup'})do
    local s=scene();local offer=acquire(s);s.bot.mode=3;s.handoff.Think(s.bot,offer)
    if kind=='new-order' then s.j.IssueOwnedAction(s.bot,'another-task','Action_MoveToLocation',s.env.Vector(-100,0))
    elseif kind=='queue' then s.queued=1
    elseif kind=='cast' then s.bot.casting=true
    elseif kind=='windup' then s.bot.attacking=true end
    local before=#s.orders
    s.handoff.End(s.bot,'priority-ended')
    check(not s.bot.ohaNativeSideLaneTask,'released ownership must not retain a private task: '..kind)
    check(#s.orders==before+(kind=='priority-ended' and 1 or 0),
        'only unprotected movement from the same original receipt may be cancelled: '..kind)
end
do
    local s=scene();local e,j,b=s.env,s.j,s.bot
    local f=assert(io.open('bots/mode_roam_generic.lua','rb'));local code=f:read('*a'):gsub('\r\n','\n');f:close()
    local a=assert(code:find('function GetDesireHelper()',1,true))
    local z=assert(code:find('function ThinkIndividualRoaming()',a,true))
    local function no()return false end
    local function none()end
    b.GetUnitName=function()return 'npc_dota_hero_test' end
    b.IsHero=function()return true end;b.IsIllusion=no;b.IsInvulnerable=no
    j.GetChronosphereAvoidanceLocation=none;j.GetShrapnelEscapeLocation=none;j.GetProperTarget=none
    j.Utils=j.Utils or {};j.Utils.GetItemFromFullInventory=none
    e.ConsiderUseTango=function()return 0 end;e.TinkerWaitInBaseAndHeal=no;e.ConsiderHeroMoveOutsideFountain=no
    e.ConsiderHeroSpecificRoaming={};e.ConsiderGeneralRoamingInConditions=function()return 0 end
    e.BOT_MODE_DESIRE_ABSOLUTE=1;e.BOT_ACTION_DESIRE_ABSOLUTE=1;e.Customize=j.Customize
    setfenv(assert(loadstring('local nativeSideTaskSelected=false;local nativeSideSelectedOffer;local roamExecutor\n'
        ..code:sub(a,z-1))),e)()
    check(e.GetDesireHelper()==.82 and #s.orders==0,'the actual Roam bidder selects the owned approach read-only')
    b.mode=3
    check(e.GetDesireHelper()==.82 and #s.orders==0,'the actual callback retains the selected release proof across mode entry')
    e.Think()
    check(#s.orders==1 and s.orders[1][1]=='move' and b.ohaNativeSideLaneTask
        and b.ohaNativeSideLaneTask.purpose=='native-reentry',
        'the actual selected Roam callback reaches the sole executor and submits the resource move')
end
print('PASS: '..checks..' released movement execution checks')
