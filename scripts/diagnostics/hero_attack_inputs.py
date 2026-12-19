"""Frozen-only observation of the original visible hero attack budget.
Numbers are the originals; extra identity reads occur only in the opt-in trace.
No decision, stat query, cooldown query or order is introduced by this observer.
"""
import hashlib

BLOCK = r'''                if bot.xingyiHeroAttackInputTrace==true and horizon==3 and not landingDeadline and distance<=1600 then
                    local xyOK,xyError=pcall(function()
                        local at=DotaTime()
                        if at>=0 and at<=615 then
                            local name=enemy:GetUnitName()
                            local key=name
                            local boosted=extra>0
                            bot.xyFrozenHeroAttackAt=bot.xyFrozenHeroAttackAt or {}
                            local old=bot.xyFrozenHeroAttackAt[key]
                            if not old or at<old.at or at-old.at>=1 or old.boosted~=boosted then
                                bot.xyFrozenHeroAttackAt[key]={at=at,boosted=boosted}
                                print(string.format("[XY hero-attack-input] t=%.3f hero=%s source=%s distance=%.3f contact=%.3f point=%.6f interval=%.6f move=%.3f lock=%.3f after=%.3f attack=%.3f bonus=%.3f remaining=%.6f budget=%.3f spell=%.3f",
                                    at,bot:GetUnitName(),name,distance,attackRange,point,interval,move,lock,after,attack,extra,remaining,budget,bestSpell))
                            end
                        end
                    end)
                    if not xyOK then
                        bot.xyFrozenHeroAttackInputFailed=true
                        pcall(print,"[XY hero-attack-input-failed] reason="..tostring(xyError))
                    end
                end
'''

ANCHOR='                if budget>0 then result.heroThreatSources[enemy]=true end\n'

def instrument(text):
    original=text.replace('\r\n','\n')
    assert 'xyFrozenHeroAttackAt' not in original,'already instrumented'
    assert 'local extra,remaining=observedGuaranteedAttackBonus(enemy)' in original,'current guaranteed profile required'
    assert original.count(ANCHOR)==1,'original budget anchor must be unique'
    result=original.replace(ANCHOR,BLOCK+ANCHOR,1)
    assert result.count(BLOCK)==1 and result.replace(BLOCK,'',1)==original
    return result,{'inverseEqualsSource':True,'sourceSha256':hashlib.sha256(original.encode()).hexdigest(),'diagnosticSha256':hashlib.sha256(result.encode()).hexdigest(),'numericReads':'original locals only','extraReads':'DotaTime and currently visible own/enemy names only','failure':'pcall reports observer failure without suppressing original risk result','window':'0--615,3seconds nonTP,1600current range;1second or guaranteed-state transition'}
