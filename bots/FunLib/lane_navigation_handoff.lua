-- The default no-wave Lane bid and its final navigation share one release.
-- No orders, leases, damage forecasts, enemy identities or game queries here.
local M = {}
local function finite(x) return type(x)=='number' and x==x and math.abs(x)<math.huge end
function M.Decide(input)
    if not input or input.active~=true then return false,'inactive' end
    if not finite(input.clock) or input.observedAt~=input.clock then return true,'observation-unknown' end
    if input.hasVisibleResource==true then return false,'visible-resource-owner' end
    if type(input.hasVisibleResource)~='boolean' then return true,'resource-observation-unknown' end
    if not finite(input.healthFraction) or not finite(input.healthFloor) then return true,'health-unknown' end
    if input.healthFraction>=input.healthFloor then return false,'state-ready' end
    return true,'low-state-no-resource'
end
return M
