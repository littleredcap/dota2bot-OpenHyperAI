-- Resource area only, never a safety permission or original creep-spawn tag.
-- A pulled wave can remain closest to its lane while far from its centreline.
-- Shared base/river geometry and missing data do not invent lane ownership.
local M={}
local function finite(v)return type(v)=='number' and v==v and v>=0 and v<math.huge end
function M.Owner(distances,lanes)
    if type(distances)~='table' or type(lanes)~='table' or #lanes~=3 then return nil,'route-missing' end
    local owner,best,tied
    for _,lane in ipairs(lanes)do
        local distance=distances[lane]
        if not finite(distance) then return nil,'route-missing' end
        if best==nil or distance<best then owner,best,tied=lane,distance,false
        elseif distance==best then tied=true end
    end
    if tied then return nil,'route-ambiguous' end
    return owner,'nearest-lane'
end
return M
