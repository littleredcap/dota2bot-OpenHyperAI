-- Legacy suites still test their specific PREVENTIVE admission. An ordinary
-- survival exit can now coexist with a rejected preventive opportunity.
-- Check its shared public contract explicitly; never silently accept any exit.
local A={}
function A.ordinary(s,r)
 assert(not r.disengage and not s.bot.publicLaneRetreat)
 local x=r.laneExit
 if not x then return r end
 assert(x.sideSafety and (x.reason=='trade-survival-reserve' or x.reason=='avoid-camp-while-retreating'),x.reason)
 assert(s.bot:GetHealth()-r.damage<s.bot:GetMaxHealth()*.30)
 assert(s.bot:WasRecentlyDamagedByAnyHero(2) or s.bot:WasRecentlyDamagedByTower(2))
 assert(not s.j.CanNotUseAction(s.bot) and not s.bot:IsRooted() and not s.j.IsAttacking(s.bot))
 assert(s.env.IsLocationPassable(x.destination))
 assert(s.env.GetUnitToLocationDistance(s.bot,x.destination)<=600.001)
 return r
end
function A.pending(s,leg)
 leg=leg or s.bot.publicLaneRetreat
 local started,deadline=leg and leg.started,leg and leg.deadline
 local count=#s.actions
 local panic,r=s.j.ShouldDisengageLane(s.bot)
 assert(not panic and #s.actions==count)
 if not leg then return A.ordinary(s,r) end
 if s.bot.publicLaneRetreat then
  assert(s.bot.publicLaneRetreat==leg and leg.started==started and leg.deadline==deadline)
 end
 local x=r.laneExit
 if not x then return r end
 assert(x.sideSafety and s.env.IsLocationPassable(x.destination))
 if x.reason=='finish-retreat-leg' or x.reason=='retreat-route-changed' then
  assert(s.clock>=started and s.clock<deadline and not leg.completed)
 else
  assert(x.reason=='lane-reentry-unsafe' or x.reason=='unresolved-observed-contact'
   or x.reason=='avoid-camp-while-retreating',x.reason)
  assert(r.reentryDamage and s.bot:GetHealth()-r.reentryDamage<s.bot:GetMaxHealth()*.30)
  assert(s.j.GetLocationToLocationDistance(x.destination,leg.destination)>96)
 end
 return r
end
return A
