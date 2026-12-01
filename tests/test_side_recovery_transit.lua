local T = dofile('bots/FunLib/side_recovery_transit.lua')
local s
s=T.Observe(nil,250,7600,true,false); assert(s==nil,'do not arm without a critical hit')
s=T.Observe(s,255,8400,true,true)
assert(not T.Keep(s,255,true,true,false,true),'a bid without movement cannot take control')
s=T.Observe(s,256,8140,true,false)
assert(T.Keep(s,256.2,true,true,false,true),'follow proven homeward travel when lane mode resumes')
assert(not T.Keep(s,256.2,true,false,false,true),'never keep movement toward the enemy')
assert(not T.Keep(s,256.2,false,true,false,true),'no idle blocking')
assert(not T.Keep(s,256.2,true,true,true,true),'an actual safe local recovery takes precedence')
assert(not T.Keep(s,256.2,true,true,false,false),'no fountain hold later in main lane')
assert(not T.Keep(s,258,true,true,false,true),'a stale trip cannot postpone lane rejoin')
s=T.Observe(s,258,8711,true,false)
assert(not T.Keep(s,258.01,true,true,false,true),'observed reversal clears')
s=T.Observe(s,259,4000,true,false)
assert(not T.Keep(s,259,true,true,false,true),'large movement jump is not a walk')
s=T.Observe(s,284.6,3600,true,false)
assert(not T.Keep(s,285.01,true,true,false,true),'an episode is not open indefinitely')
assert(T.Observe(s,286,3000,true,false)==nil,'no re-arm absent a fresh critical hit')
print('PASS: actual escape gets a bounded non-blocking handoff; no bid-only, stationary, wrong-way or local-supply override')

assert(T.DesireFloor(0.40,true)==0.86, 'one confirmed owner survives ordinary competing bids')
assert(T.DesireFloor(0.40,false)==0.40, 'unowned, expired or safely released trips cannot block another role')
assert(T.DesireFloor(-.639306247,true)==0.86, 'R174 negative routine bid cannot abandon an existing owner')
assert(T.DesireFloor(1.15,true)==1.15, 'existing emergency action remains unchanged')
print('PASS: one confirmed recovery owner controls both lane deferral and retreat preference')

local before=T.Observe(nil,596.5,5200,true,true)
before=T.Observe(before,599.3,4431,true,true)
assert(T.Keep(before,599.9,true,true,false,true),'confirmed progressive lease at 9:59')
assert(not T.CanArm(600.03) and T.MayTrack(before,600.03), 'phase cutoff stops new trips, not the existing walk')
local carried=T.Observe(before,600.03,4200,true,T.CanArm(600.03))
assert(T.MayTrack(carried,600.1) and T.Keep(carried,600.1,true,true,false,true), 'homeward departure survives the 10-minute boundary')
assert(not T.MayTrack(nil,600.03) and not T.MayTrack({started=600},600.03), 'no fresh trip outside the observation phase')
assert(not T.MayTrack(carried,626.5), 'cross-phase travel cannot be extended beyond the original 30 seconds')
assert(not T.Keep(carried,600.1,true,false,false,true),'observed reversal still cancels the lease')
print('PASS: the phase boundary preserves only an already active bounded recovery trip')

assert(T.FollowsObservedProgress({distance=6197.04},6114.33),'R176 real progress remains authoritative')
assert(T.FollowsObservedProgress({distance=3656.11},3539.43),'R176 continues across nav-query disagreement')
assert(T.FollowsObservedProgress({distance=8000},8000),'the current observation does not erase an existing lease')
assert(not T.FollowsObservedProgress({distance=8000},8056),'observed reversal releases')
assert(not T.FollowsObservedProgress({distance=8000},7099),'position jump releases')
assert(not T.FollowsObservedProgress({},8000),'missing proof releases')
assert(not T.FollowsObservedProgress({distance=8000},0/0),'invalid current input releases')
assert(not T.FollowsObservedProgress({distance=math.huge},8000),'invalid prior input releases')
print('PASS: actual bounded progress replaces a future straight-line navigation veto')

local bounded=T.Observe(nil,300,8000,true,true)
bounded=T.Observe(bounded,300.4,7900,true,false)
local originalExpiry=bounded.untilTime
for i=1,4 do
    local now=300.4+i*.4
    local distance=7900+i*10
    bounded=T.Observe(bounded,now,distance,true,false)
    assert(bounded.untilTime==originalExpiry,'stationary/small outward steps cannot renew a past lease')
    for _=1,125 do
        T.Keep(bounded,now,true,T.FollowsObservedProgress(bounded,distance),false,true)
    end
    assert(bounded.untilTime==originalExpiry,'readers cannot turn old progress into a fresh lease')
end
assert(not T.Keep(bounded,originalExpiry,true,true,false,true),'small outward movement still expires at the original deadline')
print('PASS: repeated readers and non-progressing movement never extend a recovery trip')
