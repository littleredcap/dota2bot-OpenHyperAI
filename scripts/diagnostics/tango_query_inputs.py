"""Record original Tango candidate distances and tower forecasts in a frozen run only."""
import hashlib

HELPER = '''local function xyTangoObserve(actor,kind,format,...)
    if actor.xingyiTangoInputs~=true then return end
    local ok=pcall(function(...)
        local t=DotaTime()
        if t<0 or t>615 then return end
        local state=actor.xyTangoObservations or {count=0}
        if state.count>=1400 or (kind~="submit" and state[kind] and t-state[kind]<0.20) then return end
        state.count=state.count+1
        state[kind]=t
        actor.xyTangoObservations=state
        print(string.format("[XY tango-input] t=%.3f hero=%s kind=%s ",t,actor:GetUnitName(),kind)..string.format(format,...))
    end,...)
    if not ok then actor.xyTangoObservationFailed=true;pcall(print,"[XY tango-input-failed]") end
end

'''


def instrument(text, name):
    original = text.replace('\r\n', '\n')
    assert 'xyTangoObserve' not in original
    edits = []
    def add(anchor, fragment, after=False):
        nonlocal text
        assert text.count(anchor) == 1, (name, anchor)
        replacement = anchor + fragment if after else fragment + anchor
        text = text.replace(anchor, replacement, 1)
        edits.append((anchor, replacement))

    text = original
    if name == 'ability_item_usage_generic.lua':
        add('local function tangoTreeAllowed(item,tree,loc,distance)', HELPER)
        add('    if type(radius)~="number" or radius~=radius or radius<0 or radius>=math.huge then return nil end',
            '''    if bot.xingyiTangoInputs and type(radius)=="number" and radius<0 then
        xyTangoObserve(bot,"negative","radius=%.3f",radius)
    end
''')
        add('            if d<=radius and d<distance and (eligible==nil or eligible(loc,d))',
            '''            if bot.xingyiTangoInputs and d>radius then
                xyTangoObserve(bot,"outlier","radius=%.3f tree=%s distance=%.3f",radius,tostring(tree),d)
            end
''')
        add('    return best\nend\n\n--吃树',
            '''    if bot.xingyiTangoInputs and best then
        xyTangoObserve(bot,"chosen","radius=%.3f tree=%s distance=%.3f",radius,tostring(best),distance)
    end
''')
        add('        if bot.publicTangoSubmitTraceAt==nil or now-bot.publicTangoSubmitTraceAt>=1 then',
            '''        xyTangoObserve(bot,"submit","item=%s tree=%s motive=%s",itemName,tostring(hItemTarget),tostring(sMotive))
''')
    else:
        assert name == 'FunLib/jmz_func.lua'
        add('local function towerHitDuringWalk(bot,creep,walk,risk)', HELPER)
        add('    if narrow then return first.canLastHit and later.expires end',
            '''    if bot.xingyiTangoInputs then
        local hold=narrow and first.canLastHit and later.expires
        xyTangoObserve(bot,hold and "yield" or "forecast","narrow=%s extra=%.2f walk=%.3f eta=%.3f delayed=%.3f risk=%.1f first=%s expires=%s",
            tostring(narrow),extra,walk,eta,delayed,risk.damage,tostring(first.canLastHit),tostring(later.expires))
    end
''')
    restored = text
    for old, new in reversed(edits):
        assert restored.count(new) == 1
        restored = restored.replace(new, old, 1)
    assert restored == original
    return text, dict(inverseEqualsSource=True,
                      sourceSha256=hashlib.sha256(original.encode()).hexdigest(),
                      diagnosticSha256=hashlib.sha256(text.encode()).hexdigest(),
                      reads='original candidate IDs and distances, original item/motive and tower forecast only; own hero and clock',
                      limit='0..615 seconds, max 1400 per actor, .2s per kind except submissions. Sampled, not an exhaustive candidate list.')
