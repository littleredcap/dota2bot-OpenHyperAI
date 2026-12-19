"""Frozen-only selected-creep timing inputs, after the original admission.
Additional visible/own reads are explicit; no forecast, order or policy change.
"""
import hashlib

HELPER = r'''local function xyFrozenResourceTiming(unit,source)
    if bot.xingyiResourceTimingTrace~=true or source~="selected" then return end
    local ok,err=pcall(function()
        local at=DotaTime()
        if at<0 or at>615 or unit==nil or unit:IsNull() or not unit:CanBeSeen()
            or not J.IsUnownedLaneCreep(unit) then return end
        local old=bot.xyFrozenResourceTiming
        if old and old.count>=2400 then return end
        if old and old.unit==unit and at>=old.at and at-old.at<.25 then return end
        bot.xyFrozenResourceTiming={at=at,unit=unit,count=(old and old.count or 0)+1}
        local function read(obj,key)
            local f=obj and obj[key]
            if type(f)~="function" then return "missing" end
            local good,value=pcall(f,obj)
            return good and tostring(value) or "error"
        end
        local p,q=bot:GetLocation(),unit:GetLocation()
        local active=bot:GetCurrentActiveAbility()
        local sample=bot.publicLaneThreat
        local risk=sample and sample.at==at and sample.risk
        print(string.format("[XY resource-timing] t=%.3f game=%s hero=%s target=%s team=%s hp=%s maxhp=%s distance=%.3f x=%.3f y=%.3f tx=%.3f ty=%.3f last=%s interval=%s point=%s speed=%s range=%s projectile=%s move=%s activity=%s cycle=%s action=%s cast=%s using=%s channel=%s ability=%s phase=%s ownhp=%s mana=%s risk=%s heroRisk=%s fieldRisk=%s exit=%s",
            at,tostring(GameTime()),bot:GetUnitName(),unit:GetUnitName(),read(unit,"GetTeam"),read(unit,"GetHealth"),read(unit,"GetMaxHealth"),GetUnitToUnitDistance(bot,unit),p.x,p.y,q.x,q.y,
            read(bot,"GetLastAttackTime"),read(bot,"GetSecondsPerAttack"),read(bot,"GetAttackPoint"),read(bot,"GetAttackSpeed"),read(bot,"GetAttackRange"),read(bot,"GetAttackProjectileSpeed"),read(bot,"GetCurrentMovementSpeed"),
            read(bot,"GetAnimActivity"),read(bot,"GetAnimCycle"),read(bot,"GetCurrentActionType"),read(bot,"IsCastingAbility"),read(bot,"IsUsingAbility"),read(bot,"IsChanneling"),
            active and read(active,"GetName") or "none",active and read(active,"IsInAbilityPhase") or "none",read(bot,"GetHealth"),read(bot,"GetMana"),
            risk and tostring(risk.damage) or "not-current",risk and tostring(risk.heroDamage) or "not-current",risk and tostring(risk.fieldDamage) or "not-current",tostring(bot.publicLaneExitReason)))
    end)
    if not ok then bot.xyFrozenResourceTimingFailed=true;pcall(print,"[XY resource-timing-failed] reason="..tostring(err)) end
end

'''

def instrument(text):
    original=text.replace('\r\n','\n')
    assert 'xyFrozenResourceTiming' not in original,'already instrumented'
    start=original.index('function X.SubmitSelectedAttack(unit, source)')
    stop=original.index('function X.SupportFindTarget(',start)
    body=original[start:stop]
    anchor='    bot:Action_AttackUnit(unit,true)\n'
    assert body.count(anchor)==1
    body=HELPER+body.replace(anchor,'    xyFrozenResourceTiming(unit,source)\n'+anchor,1)
    result=original[:start]+body+original[stop:]
    restored=result.replace(HELPER,'',1).replace('    xyFrozenResourceTiming(unit,source)\n','',1)
    assert restored==original
    return result,dict(inverseEqualsSource=True,sourceSha256=hashlib.sha256(original.encode()).hexdigest(),diagnosticSha256=hashlib.sha256(result.encode()).hexdigest(),window='selected unowned visible lane creep only,0--615,.25seconds or target change,max2400',extraReads='own clocks/stats/animation/action/cast/own ability phase;visible target identity/team/HP/location/distance;original fresh publicLaneThreat only;no second forecast',actions='none; original single attack remains after guarded observer',failure='pcall cannot suppress original order;individual missing/error reads explicit')
