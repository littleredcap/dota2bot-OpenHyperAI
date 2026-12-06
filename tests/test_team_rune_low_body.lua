-- Public safety, rather than a health percentage or lingering Retreat mode,
-- decides who may collect. Real danger hands back to the one Retreat expert.
local function read(p)local f=assert(io.open(p,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s end
local source=read('tests/test_team_rune_task.lua')
local fixture=assert(loadstring(source:sub(1,assert(source:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function scene()
    local s,h,m,j,e=fixture();s.now=900;s.status[-1]=1
    for i=1,4 do h[i].dead=true end
    return s,h,m,j,e
end
for _,hp in ipairs({.1,.25,.45,.67})do
    local s,h,m,j,e=scene();h[5].hp=hp;h[5].mode=4;h[5].desire=1
    check(m[5].Resolve(j,h[5],e[5])~=nil,'safe low body in Retreat mode remains eligible: '..hp)
    h[5].hurt=true;h[5].fountain=500
    check(m[5].Resolve(j,h[5],e[5])~=nil,'past damage and fountain proximity do not invent a current danger')
    h[5].mode=7;m[5].Think(j,h[5],e[5])
    check(h[5].orders[1]and h[5].orders[1][1]=='move','low-body proposal reaches the sole actual Rune mover')
end
do
    local s,h,m,j,e=scene();h[5].hp=.25;h[5].aura=true
    check(not m[5].Resolve(j,h[5],e[5]),'actual unfinished fountain regeneration is existing work')
    h[5].aura=false;h[5].rupture=true
    check(not m[5].Resolve(j,h[5],e[5]),'walking through a real movement-damage modifier is not safe collection')
    h[5].x=-2350
    check(m[5].Resolve(j,h[5],e[5])~=nil,'Rupture does not forbid an in-place pickup')
end
for _,danger in ipairs({'hostile-effect','unknown-effect','incoming-projectile','combined-budget','actual-cast','creep-windup'})do
    local s,h,m,j,e=scene();h[5].hp=.25
    if danger=='hostile-effect'then h[5].effects='hostile-unquantified'
    elseif danger=='unknown-effect'then h[5].effects='observation-unknown'
    elseif danger=='incoming-projectile'then s.projectile=50
    elseif danger=='combined-budget'then
        h[5].x=-2350;s.nonhero=25;s.damage=25
        s.enemy={x=-3200,GetPlayerID=function()return 9 end,GetCurrentMovementSpeed=function()return 300 end}
    elseif danger=='actual-cast'then h[5].casting=true
    else h[5].target={x=h[5].x,IsCreep=function()return true end};h[5].windup=true end
    check(not m[5].Resolve(j,h[5],e[5]),'actual safety/commitment stays protected: '..danger)
end
do
    local s,h,m,j,e=scene();h[5].hp=.25;h[5].mode=7
    m[5].Think(j,h[5],e[5]);check(h[5].ohaTeamRunes.active~=nil,'escape test owns a real submitted task')
    s.now=901;s.enemy={x=-2150,GetPlayerID=function()return 9 end,GetCurrentMovementSpeed=function()return 300 end}
    h[5].casting=true
    check(m[5].EscapeReason(j,h[5],e[5])==nil,'Rune exit cannot steal an actual cast')
    h[5].casting=false
    check(m[5].EscapeReason(j,h[5],e[5])~=nil,'new nearby enemy requests existing Retreat expert before another Rune move')
    m[5].Think(j,h[5],e[5]);check(not h[5].ohaTeamRunes.active,'unsafe task relinquishes its actual move')
    check(m[5].EscapeReason(j,h[5],e[5])~=nil,'mode end retains the observed danger handoff')
    s.enemy=nil;s.now=902
    check(m[5].EscapeReason(j,h[5],e[5])==nil,'physical safety completes the exit without a fabricated timeout')
end
do
    local s,h,m,j,e=scene();local env=e[5];h[5].hp=.25;h[5].mode=4
    local code=read('bots/mode_retreat_generic.lua')
    local first=assert(code:find('function GetDesire()',1,true))
    local last=assert(code:find('    local settings = J.Customize',first,true))
    local original=env.require
    env.require=function(name)
        if name=='bots/FunLib/side_lane_controller'then return {Bid=function()return nil end}end
        return original(name)
    end
    env.J=j;env.bot=h[5];env.BOT_MODE_DESIRE_NONE=0
    setfenv(assert(loadstring(code:sub(first,last-1)..'return .44\nend')),env)()
    check(env.GetDesire()==0,'actual Retreat callback also yields a safe low-body mid/out-of-scope actor')
    h[5].mode=7;m[5].Think(j,h[5],env)
    s.now=901;s.enemy={x=-2150,GetPlayerID=function()return 9 end,GetCurrentMovementSpeed=function()return 300 end}
    check(env.GetDesire()==.98,'actual Retreat callback bids for fresh rune-route danger')
end
print('PASS: '..n..' public low-body rune admission and real threat handoff checks')
