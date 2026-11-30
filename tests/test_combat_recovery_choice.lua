local policy = dofile('bots/FunLib/combat_recovery_choice.lua')
local function option(damage, extra)
    local o = {reachable = true, visibleEvidence = true, interruptible = false, damageUpper = damage, margin = 60}
    for key, value in pairs(extra or {}) do o[key] = value end
    return o
end
local s = {health = 500, options = {
    walk = option(120, {protectedEndpoint = true}),
    teleport = option(30, {channelReady = true}),
}}
local function picks(expected, reason)
    local action, why = policy.Choose(s)
    assert(action == expected, tostring(action) .. ' expected ' .. tostring(expected) .. ': ' .. why)
    if reason then assert(reason == why, why) end
end
picks('walk', 'verified-local-exit')
s.options.walk.damageUpper = 500
picks(nil, 'no-verified-option')
s.walkInfeasible = true
picks('teleport', 'verified-channel-no-local-exit')
s.options.teleport.interruptible = true
picks(nil)
s.options.teleport.interruptible = false
s.options.walk.damageUpper = 120
s.immediateEscape = true
picks('teleport', 'verified-emergency-channel')
s.options.teleport.damageUpper = 400
picks('walk', 'verified-local-exit')
s.immediateEscape = false
s.options.contribute = option(140, {useful = true})
picks('contribute')
s.options.contribute.interruptible = true
s.options.recover = option(30, {usableSupply = true})
picks('recover')
s.options.recover.visibleEvidence = false
picks('walk')
s.options.walk.protectedEndpoint = false
s.walkInfeasible = false
s.options.teleport.damageUpper = 0/0
s.immediateEscape = true
picks(nil)
s.health = 0
picks(nil, 'unknown-health')
print('PASS: combat recovery separates short contribution, recovery, walk and emergency teleport')
