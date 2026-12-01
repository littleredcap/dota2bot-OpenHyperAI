-- Deterministic ownership for a recovered native ranged mid.
-- Point selection and current game API danger checks stay outside this module.
local M = {}

function M.Arm(now, distance, speed)
    return {
        started = now, deadline = now + math.min(14, math.max(5, distance / math.max(1,speed) + 3.5)),
        phase = 'rear', best = distance, improvedAt = now,
    }
end

function M.Decide(s, now, f)
    if now < s.started or now >= s.deadline then return 'release','deadline' end
    if f.veto then return 'release',f.veto end
    if f.hitPending then return 'hold','attack-in-flight' end
    if s.phase == 'rear' and f.toRear > 325 then
        if not f.rearPoint then return 'release','rear-route-unsafe' end
        if f.toRear <= s.best - 70 then
            s.best,s.improvedAt=f.toRear,now
        elseif now - s.improvedAt >= 1.85 then
            return 'release','no-rear-progress'
        end
        return 'walk',f.rearPoint
    end
    if s.phase == 'rear' then
        s.phase,s.waveSince,s.waveBest,s.waveProgress='wave',now,math.huge,now
    end
    if f.hit then return 'hit',f.hit end
    if f.wavePoint then
        if f.toWave <= s.waveBest - 50 then
            s.waveBest,s.waveProgress=f.toWave,now
        elseif now-s.waveProgress >= 1.30 then
            return 'release','no-wave-progress'
        end
        return 'walk',f.wavePoint
    end
    if f.coveredWave and now-s.waveSince < 2.0 then return 'hold','covered-wave' end
    if now-s.waveSince < 0.45 then return 'hold','evaluate-next-action' end
    return 'release',f.coveredWave and 'native-wave-handoff' or 'no-safe-wave'
end

return M
