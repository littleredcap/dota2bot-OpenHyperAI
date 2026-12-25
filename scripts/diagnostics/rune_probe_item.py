"""Observe the original busy-owner decision without polling the actor again."""
import hashlib


def instrument(text):
    original = text.replace('\r\n', '\n')
    anchor = '    return name=="item_tango" or name=="item_tango_single"\n'
    assert original.count(anchor) == 1
    trace = '''    if bot.xingyiLaneSafetyTrace==true then
        pcall(function()
            if at<(bot.xyProbeItemAt or -1)+0.1 then return end
            bot.xyProbeItemAt=at
            print(string.format("[XY rune-probe-item] t=%.3f rune=%s item=%s distance=%.1f speed=%.1f deadline=%.3f",
                at,tostring(id),tostring(name),distance,speed,attempt.deadline))
        end)
    end
'''
    result = original.replace(anchor, trace + anchor)
    assert result.replace(trace, '', 1) == original
    return result, dict(inverseEqualsSource=True,
                        sourceSha256=hashlib.sha256(original.encode()).hexdigest(),
                        diagnosticSha256=hashlib.sha256(result.encode()).hexdigest(),
                        reads="original item name, ID, distance, speed, deadline and clock; no action or extra query",
                        scope="active probe item identity, sampled every 0.1 game seconds; not an arrival receipt")
