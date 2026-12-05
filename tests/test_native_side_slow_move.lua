-- R237: urgent native moves were refused by a generic speed predicate even
-- while the body was moving. Exercise real picker + 2D safety, not a fabricated
-- "safe" flag. Approaches retain direction; ready shots use full qualification.
local function read(path)
    local f=assert(io.open(path,'rb'));local s=f:read('*a'):gsub('\r\n','\n');f:close();return s
end
local source=read('tests/test_native_side_critical_shot.lua')
local head=source:sub(1,assert(source:find('\ndo\n',1,true))-1)
local a=assert(source:find('local function nativeAwayScene()',1,true))
local z=assert(source:find('\ndo\n',a,true))
local scene=assert(loadstring(head..'\n'..source:sub(a,z-1)..'\nreturn nativeAwayScene'))()
local Resource=dofile('bots/FunLib/native_side_resource.lua')
local checks=0
local function check(ok,why)checks=checks+1;assert(ok,why)end
local function offer(s)
    return Resource.Plan(s.j,s.engine,s.bot,s.lane,s.enemies,nil,nil,{})
end
for _,distance in ipairs({60,1,180}) do
    local s=scene()
    s.bot.GetExtrapolatedLocation=function()return s.env.Vector(distance,0)end
    if distance<135 then
        check(not s.j.IsMoving(s.bot),'the actual generic predicate excludes this real slow-away projection')
    end
    local shot=offer(s)
    check(shot and shot.kind=='shot' and shot.purpose=='native-away-last-hit',
        'a safe immediate shot must not require retreat motion to exceed the legacy speed fraction')
    check(#s.orders==0 and not s.bot.ohaNativeSideLaneTask,'directional eligibility stays read-only')
end
for _,kind in ipairs({'stationary','toward','missing-point','missing-interface','windup','queued',
    'hidden-target','unsafe','unknown-risk','other-target','not-lethal'}) do
    local s=scene();local b=s.bot
    b.GetExtrapolatedLocation=function()return s.env.Vector(60,0)end
    if kind=='stationary' then b.GetExtrapolatedLocation=function()return s.env.Vector(0,0)end
    elseif kind=='toward' then b.GetExtrapolatedLocation=function()return s.env.Vector(-60,0)end
    elseif kind=='missing-point' then b.GetExtrapolatedLocation=function()end
    elseif kind=='missing-interface' then b.GetExtrapolatedLocation=nil
    elseif kind=='windup' then b.attacking=true;b.target=s.near
    elseif kind=='queued' then s.queued=1
    elseif kind=='hidden-target' then s.near.hidden=true
    elseif kind=='unsafe' then s.harm=600
    elseif kind=='unknown-risk' then s.heroMissing=true
    elseif kind=='other-target' then b.GetAttackTarget=function()return s.other end
    elseif kind=='not-lethal' then s.near.hp=260 end
    local result=offer(s)
    if kind=='stationary' or kind=='toward' then
        check(result and result.kind=='shot' and result.nativeMoveEvidence,
            'a fully qualified in-place shot does not need outward motion: '..kind)
    else
        check(not result,'slow motion cannot borrow resource permission for '..kind)
    end
    check(#s.orders==0 and not b.ohaNativeSideLaneTask,'rejected directions never dispatch '..kind)
end
print('PASS native side slow-move qualification '..checks..' checks')
