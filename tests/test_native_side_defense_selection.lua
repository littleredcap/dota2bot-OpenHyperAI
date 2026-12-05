-- Real Defend proposal writer, return planner, selected Roam and receipts.
-- Public map/risk observations are fixtures, not reconstructed replay vision.
local f=assert(io.open('tests/test_native_side_lane_handoff.lua','rb'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local prefix=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local a=assert(source:find('local function firstWave(side)',1,true))
local z=assert(source:find('\ndo\n',a,true))
local create,selectRoam,section,read=assert(loadstring(prefix..'\n'..source:sub(a,z-1)
    ..'\nreturn firstWave,selectRoam,section,read'))()
local checks=0
local function check(v,why)checks=checks+1;assert(v,why)end
local function scene(lane,team)
    local s=create(lane or 3);local b,e=s.bot,s.env;local J=e.J
    s.now,s.mode,s.team=452.7,1,team or 2
    b.ohaSideLaneReturnUntil=s.now+20
    e.BOT_MODE_DEFEND_TOWER_TOP,e.BOT_MODE_DEFEND_TOWER_MID,e.BOT_MODE_DEFEND_TOWER_BOT=11,12,13
    e.LANE_MID=2;J.Customize.TestSideLaneDefenseWalk=true
    local tower={GetLocation=function()return s.anchor end}
    local proposal={lane=lane or 3,building=tower,primary={hero=b,reach=650,staging=s.anchor},hold=s.anchor}
    J.GetExposedMidCover=function()end
    J.GetPostFightDuty=function()return s.role,proposal end
    e.jmz,e.Lane,e.BotModeDesire,e.____exports=J,{Top=1,Mid=2,Bot=3},{VeryLow=.1},{}
    e.IsBaseThreatActive=function()return false end
    local defend=read('bots/FunLib/aba_defend.lua')
    s.propose=setfenv(assert(loadstring('return function(bot,lane)\n'
        ..section(defend,'    if jmz.GetExposedMidCover and not IsBaseThreatActive() then',
            '    local botLevel = bot:GetLevel()')..'\nend')),e)()
    selectRoam(s)
    check(b.ohaNativeSideLaneTask and #s.commands==1,'a real fully qualified return is already selected and moving')
    return s,proposal
end

for _,lane in ipairs({1,3})do for _,team in ipairs({2,3})do for _,role in ipairs({'clear','cover'})do
    local s,proposal=scene(lane,team);local b=s.bot
    local task=b.ohaNativeSideLaneTask;local expiry,order,point=task.expires,task.order,task.point
    s.role=role
    check(s.propose(b,lane)==(role=='clear' and .83 or .80) and b.ohaMidCover.tower==proposal.building,
        'the actual Defend bidder writes its real one-second clear/cover proposal without issuing')
    check(not s.handoff.HasCommittedDefense(b),
        'an unselected defense proposal must not cancel the already selected resource return')
    selectRoam(s)
    check(b.ohaNativeSideLaneTask==task and task.expires==expiry and task.order==order and task.point==point
        and #s.commands==1,'bid ordering cannot steal the return or duplicate/renew its movement')
    s.mode=lane==1 and 11 or 13
    check(s.handoff.HasCommittedDefense(b),'engine selection of the matching Defend lane acquires that defense duty')
    s.handoff.Think(b)
    check(#s.commands==1,'a stale Roam callback cannot dispatch over selected defense')
    s.env.OnEnd()
    check(not b.ohaNativeSideLaneTask and #s.commands==1,'the actual mode lifecycle releases the old return without a competing move')
end end end

for _,kind in ipairs({'outer','high-ground'})do
    local s=scene();local b=s.bot;local old=b.ohaNativeSideLaneTask
    if kind=='outer' then b.ohaOuterTowerHoldUntil=s.now+1;b._defend={waveClearLane=3}
    else b.ohaHighGroundResponse={lane=3,expires=s.now+1}end
    check(not s.handoff.HasCommittedDefense(b),'another unselected proposal is not a selected duty: '..kind)
    selectRoam(s)
    check(b.ohaNativeSideLaneTask==old and #s.commands==1,
        'the real return planner and handoff agree on an unselected proposal: '..kind)
    s.mode=13
    check(s.handoff.HasCommittedDefense(b),'the selected matching duty remains protected: '..kind)
    s.mode=11
    check(not s.handoff.HasCommittedDefense(b),'a proposal for another lane cannot impersonate the selected lane: '..kind)
end

for _,kind in ipairs({'tp','base-hero','base-creeps'})do
    local s=scene();local b=s.bot
    if kind=='tp' then s.defense='clear'
    elseif kind=='base-hero' then b.ohaInnerHeroDefenseUntil=s.now+1
    else b._ohaCreepDefenseUntil=s.now+1 end
    check(s.handoff.HasCommittedDefense(b),'an accepted TP or urgent base duty preempts before ordinary mode selection: '..kind)
    s.handoff.Think(b)
    check(not b.ohaNativeSideLaneTask and #s.commands==1,'no new resource move can bypass urgent acquired work: '..kind)
end

do
    local s=scene();local b=s.bot
    s.role='clear';s.propose(b,3);s.mode=13;s.now=s.now+2
    check(not s.handoff.HasCommittedDefense(b),'expired candidate data cannot retain a selected defense indefinitely')
    s.now=s.now-2;s.mode=6;s.env.BOT_MODE_DEFEND_TOWER_MID=nil
    check(s.handoff.HasCommittedDefense(b),'unknown selection enums retain the existing protection')
end

do
    local s=scene();local b=s.bot
    b.ohaOuterTowerHoldUntil=s.now+1;b._defend={waveClearLane=3}
    s.env.J.Customize.TestSideLaneDefenseWalk=false
    check(s.handoff.HasCommittedDefense(b),'the paired handoff switch retains the original outer hold when disabled')
    local before=#s.commands;s.handoff.Think(b)
    check(not b.ohaNativeSideLaneTask and #s.commands==before,'rollback cannot leave a partially enabled return consumer')
end

do
    local selection=dofile('bots/FunLib/defense_selection.lua')
    local E={BOT_MODE_DEFEND_TOWER_TOP=11,BOT_MODE_DEFEND_TOWER_MID=12,BOT_MODE_DEFEND_TOWER_BOT=13,
        LANE_TOP=1,LANE_MID=2,LANE_BOT=3}
    for mode=0,28 do
        local bot={GetActiveMode=function()return mode end}
        for lane=1,3 do
            check(selection.Matches(bot,lane,E)==(mode==10+lane),'actual mode and lane determine selection, never the existence of a proposal')
        end
    end
    E.BOT_MODE_DEFEND_TOWER_MID=nil
    check(selection.Matches({GetActiveMode=function()return 6 end},3,E)==nil,'missing engine facts stay unknown')
end
print('PASS: '..checks..' defense proposal and selection handoff checks')
