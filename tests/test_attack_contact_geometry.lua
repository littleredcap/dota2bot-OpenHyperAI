local M=dofile('bots/FunLib/attack_timing.lua')
assert(M.ContactRange(150,24,16)==190 and M.ContactRange(150,24,8)==182)
assert(M.ContactRange(550,24,24)==598 and M.ContactRange(150,0,0)==150)
for _,bad in ipairs({-1,math.huge,0/0,'24',false}) do
    assert(M.ContactRange(150,bad,16)==150 and M.ContactRange(150,24,bad)==150)
end
assert(M.ContactRange(150,nil,16)==150)
local visible=true
local target={CanBeSeen=function() return visible end,
    GetBoundingRadius=function() assert(visible,'hidden hull queried');return 16 end}
local attacker={CanBeSeen=function() return visible end,
    GetAttackRange=function() assert(visible,'hidden range queried');return 150 end,
    GetBoundingRadius=function() assert(visible,'hidden hull queried');return 24 end}
assert(M.Reach(attacker,target)==190)
target.CanBeSeen=function() return false end
assert(M.Reach(attacker,target)==150,'missing target geometry preserves base range')
target.CanBeSeen=function() return true end
target.GetBoundingRadius=function() error('unavailable radius') end
assert(M.Reach(attacker,target)==150,'failed optional getter cannot fabricate contact or break the caller')
visible=false
assert(M.Reach(attacker,target)==0,'hidden attackers supply no geometry or range input')
print('PASS: public attack contact is shared, finite and never inferred from hidden radii')
