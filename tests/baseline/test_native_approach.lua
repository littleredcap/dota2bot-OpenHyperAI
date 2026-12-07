local scene=dofile('tests/baseline/fixture.lua')
local s=scene();local creep=s.unit{hp=40,team=3,x=500}
s.bot.v.hp,s.bot.v.maxhp=700,1000;s.nearby={creep}
assert(s.roam.GetDesire()==1,'actual reference CarryFindTarget admits a collectible out-of-range resource')
assert(s.bot:GetTarget()==creep,'selected distant resource reaches the actual engine target')
s.roam.Think()
local a=s.actions[#s.actions]
assert(a[1]=='attack'and a[2]==creep and a[3]==true,'native AttackUnit owns the approach and hit; no second Lua move handover')
assert(#s.actions==2,'no extra stop or move competes with the selected approach')
print('PASS reference native approach 4 checks')
