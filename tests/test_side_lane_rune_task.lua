-- Real Snapshot -> Plan -> selected Rune expert -> observed Action API.
local function read(p)local f=assert(io.open(p,'rb'));local v=f:read('*a'):gsub('\r\n','\n');f:close();return v end
local src=read('tests/test_unified_side_lane_controller.lua')
local fixture=assert(loadstring(src:sub(1,assert(src:find('\ndo\n',1,true))-1)..'\nreturn fixture'))()
local n=0
local function check(v,why)n=n+1;assert(v,why)end
local function scene()
    local s=fixture(false);local b,j,e=s.bot,s.j,s.env
    s.now=236;s.creeps={};s.alliedCreeps={}
    e.BOT_MODE_RUNE=7;e.BOT_ACTION_TYPE_PICK_UP_RUNE=9
    e.RUNE_BOUNTY_1=0;e.RUNE_BOUNTY_2=1;e.RUNE_POWERUP_1=2;e.RUNE_POWERUP_2=3
    e.RUNE_STATUS_MISSING=0;e.RUNE_STATUS_AVAILABLE=1;e.RUNE_STATUS_UNKNOWN=2
    e.GAMEMODE_TURBO=23
    e.TOWER_TOP_1=1;e.TOWER_MID_1=2;e.TOWER_BOT_1=3
    e.GetRuneSpawnLocation=function(id)return e.Vector(id==0 and 250 or 7000,0)end
    e.GetRuneStatus=function(id)return id==0 and (s.runeAvailable and 1 or 0) or 0 end
    e.GeneratePath=function(a,z,_,callback)callback(j.GetLocationToLocationDistance(a,z),0,{z})end
    local ancient={loc=e.Vector(-6000,0),GetLocation=function()return e.Vector(-6000,0)end}
    e.GetAncient=function()return ancient end
    e.GetTeamPlayers=function()return {0}end;e.GetTeamMember=function()return b end
    local originalTower=e.GetTower
    e.GetTower=function(team,id)return originalTower and originalTower(team,id) or s.tower end
    b.GetPlayerID=function()return 0 end;b.IsBot=function()return true end
    b.GetCurrentMovementSpeed=function()return 300 end
    b.GetMostRecentPing=function()end
    b.IsStunned=function()return false end;b.IsRooted=function()return false end
    b.Action_PickUpRune=function(_,spot)s.orders[#s.orders+1]={'rune',spot};b.action=9 end
    j.CanLeaveLane=function()return not s.runeStay end
    j.IsDoingRoshan=function()return false end;j.IsDoingTormentor=function()return false end
    j.IsGoingOnSomeone=function()return false end
    j.IsDefending=function(h)return h:GetActiveMode()==e.BOT_MODE_DEFEND_TOWER_BOT end
    j.GetLanePartner=function()end
    j.GetLocationTowardDistanceLocation=function(h,p,d)
        local a=h:GetLocation();local length=math.sqrt((p.x-a.x)^2+(p.y-a.y)^2)
        return e.Vector(a.x+(p.x-a.x)*d/length,a.y+(p.y-a.y)*d/length)
    end
    j.CanTakePostFightTrip=function()return not s.runeMacro end
    j.CanNotUseAction=function()return b.casting or (s.queued or 0)>0 end
    s.rune=e.require('bots/FunLib/team_rune_task')
    return s
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    check(s:bid(e.BOT_MODE_RUNE)==.86,'qualified team rune is a first-class lane proposal')
    check(s:bid(e.BOT_MODE_LANING)==0 and s:bid(e.BOT_MODE_ROAM)==0,'native Lane and Roam do not claim the rune task')
    check(#s.orders==0,'planning alone submits no order')
    b.mode=e.BOT_MODE_RUNE
    check(not s.controller.OptionalThink(j,b,e.BOT_MODE_RUNE,e),'actual selected Rune callback reaches its executor')
    s.rune.Think(j,b,e)
    check(#s.orders==1 and s.orders[1][1]=='move','selected team executor crosses real shared action policy')
    local receipt=j.CurrentActionSubmission(b)
    check(receipt and receipt.source=='team-rune-task','actual API submission is attributable to sole owner')
    j.IssueOwnedAction(b,'idle','Action_MoveToLocation',e.Vector(-100,0))
    check(#s.orders==1,'parallel idle movement cannot replace the rune order')
    s.now=241;s.runeAvailable=true;b.loc=e.Vector(200,0);b.action=1
    check(not s.controller.OptionalThink(j,b,e.BOT_MODE_RUNE,e),'spawn retains qualified selected executor')
    s.rune.Think(j,b,e)
    check(s.orders[#s.orders][1]=='rune','spawn and arrival turn into a real pickup action')
    s.runeAvailable=false;s.now=242
    s.rune.Think(j,b,e)
    check(not b.ohaTeamRunes.active,'missing rune ends that task')
    check(s:bid(e.BOT_MODE_RUNE)==0,'completed job gives back lane arbitration')
end
do
    local s=scene();s.runeMacro=true
    check(s:bid(s.env.BOT_MODE_RUNE)==0,'map task rejected when existing macro expert forbids departure')
    s.runeMacro=false;s.bot.mode=s.env.BOT_MODE_DEFEND_TOWER_BOT
    s.bot.GetActiveModeDesire=function()return .86 end
    check(s:bid(s.env.BOT_MODE_RUNE)==0,'lane cover refusal reaches final mode bid')
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    s.now=241;s.runeAvailable=true;s.creeps={s.near};s.near.hp=60
    check(s:bid(e.BOT_MODE_RUNE)==0,'real immediate creep resource beats scheduled rune departure')
    b.mode=e.BOT_MODE_ROAM;s:run()
    check(s.orders[1] and s.orders[1][1]=='attack','that protected lane opportunity still executes')
end
do
    local s=scene();local b,j,e=s.bot,s.j,s.env
    b.hp=200;s.mp=.15
    check(s:bid(e.BOT_MODE_RUNE)==.86,'critical safe body is not hidden behind generic home recovery')
    local state=b.ohaUnifiedSideLane
    state.recoveryGoal={actor=b,lane=b:GetAssignedLane(),startedAt=230}
    s.now=237
    check(s:bid(e.BOT_MODE_RUNE)==.86,'an accepted body reset may pause for an actually safe nearby rune')
    check(state.recoveryGoal and state.recoveryGoal.startedAt==230,'a safe diversion does not fabricate completion of the reset')
    b.mode=e.BOT_MODE_RUNE
    check(not s.controller.OptionalThink(j,b,e.BOT_MODE_RUNE,e),'selected low-body Rune callback passes the lane owner')
    s.rune.Think(j,b,e)
    check(s.orders[1] and s.orders[1][1]=='move','actual low-body Rune Move crosses shared execution policy')
    s.now=241;s.runeAvailable=true;b.loc=e.Vector(200,0)
    s.controller.OptionalThink(j,b,e.BOT_MODE_RUNE,e);s.rune.Think(j,b,e)
    check(s.orders[#s.orders][1]=='rune','low-body collector actually submits pickup')
    s.now=242;s.runeAvailable=false
    s.rune.Think(j,b,e)
    check(s:bid(e.BOT_MODE_RUNE)==0 and state.recoveryGoal~=nil,'unfinished body recovery resumes after rune disappears')
end
print('PASS: '..n..' real side-lane/team-rune ownership integration checks')
