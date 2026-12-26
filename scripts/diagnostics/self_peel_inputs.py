"""Frozen-only original self-peel admission inputs; no counterfactual call or order."""
import hashlib

HELPER = r'''local function xyFrozenSelfPeelInput(bot,phase,source,point,duration,full,first,running)
    if bot.xingyiSelfPeelInputTrace~=true then return end
    local ok,err=pcall(function()
        local seen=source and not source:IsNull() and source:CanBeSeen()
        print(string.format("[XY self-peel-input] t=%.3f phase=%s hero=%s hp=%d maxhp=%d mana=%.3f move=%.3f point=%.6f duration=%.6f full=%.3f unsafe=%s field=%s unknownDot=%s source=%s sourceMove=%.3f distance=%.3f first=%s running=%s",
            DotaTime(),phase,bot:GetUnitName(),bot:GetHealth(),bot:GetMaxHealth(),bot:GetMana(),bot:GetCurrentMovementSpeed(),point,duration,full.damage,
            tostring(full.unsafe),tostring(full.fieldPresent),tostring(full.unknownDot),seen and source:GetUnitName() or "none",
            seen and source:GetCurrentMovementSpeed() or -1,seen and GetUnitToUnitDistance(bot,source) or -1,tostring(first),tostring(running)))
    end)
    if not ok then
        bot.xyFrozenSelfPeelInputFailed=true
        pcall(print,"[XY self-peel-input-failed] reason="..tostring(err))
    end
end

'''

def instrument(text):
    original=text.replace('\r\n','\n')
    assert 'xyFrozenSelfPeelInput' not in original,'already instrumented'
    start=original.index('function J.GetLaneSelfPeelChannel(')
    stop=original.index('function J.GetLaneEscapeTarget(',start)
    body=original[start:stop]
    changes=[]
    def edit(before,after):
        nonlocal body
        assert body.count(before)==1,('self-peel anchor',before)
        body=body.replace(before,after,1);changes.append((before,after))
    edit('function J.GetLaneSelfPeelChannel(',HELPER+'function J.GetLaneSelfPeelChannel(')
    edit('    if full.unsafe or full.fieldPresent or full.unknownDot\n','    xyFrozenSelfPeelInput(bot,"full",nil,point,duration,full,nil)\n    if full.unsafe or full.fieldPresent or full.unknownDot\n')
    edit('            if h then first,running=firstPursuitControl(bot,bot,enemy,h,0,true) end\n','            if h then first,running=firstPursuitControl(bot,bot,enemy,h,0,true) end\n            xyFrozenSelfPeelInput(bot,"controller",enemy,point,duration,full,first,running)\n')
    edit('    return best\n','    xyFrozenSelfPeelInput(bot,"selected",best,point,duration,full,deadline)\n    return best\n')
    restored=body
    for before,after in reversed(changes):
        assert restored.count(after)==1
        restored=restored.replace(after,before,1)
    assert restored==original[start:stop]
    result=original[:start]+body+original[stop:]
    return result,dict(inverseEqualsSource=True,sourceSha256=hashlib.sha256(original.encode()).hexdigest(),diagnosticSha256=hashlib.sha256(result.encode()).hexdigest(),originals='point,duration,full and first/selected from original admission;no second prediction',extraReads='opt-in DotaTime,own health/maxhp/mana/movement/name;visible source name/movement/distance/null/visibility;print',failure='pcall flags observer failure without changing original decision',actions='none',state='trace failure flag only',window='original eligible self-peel call only,before600')


def instrument_hero(text):
    original=text.replace('\r\n','\n')
    start=original.index('\tcastWDesire, castWTarget, sMotive = X.ConsiderW(leaving)')
    stop=original.index('\tcastRDesire = 0',start)
    body=original[start:stop]
    before='\t\tJ.SetQueuePtToINT( bot, true )\n'
    extra='\t\tif bot.xingyiSelfPeelInputTrace==true then pcall(J.TraceLaneSpellIntent,bot,abilityW,castWTarget,sMotive) end\n'
    assert body.count(before)==1 and extra not in original
    after=body.replace(before,extra+before,1)
    assert after.replace(extra,'',1)==body
    result=original[:start]+after+original[stop:]
    return result,dict(inverseEqualsSource=True,sourceSha256=hashlib.sha256(original.encode()).hexdigest(),diagnosticSha256=hashlib.sha256(result.encode()).hexdigest(),observation='original positive W desire,target and motive before original queue preparer',failure='pcall preserves original hex action when observer fails',actions='none')
