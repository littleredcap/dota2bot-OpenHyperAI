"""Instrument the existing melee-exit predicates without re-evaluating them.

Only for a frozen client diagnostic overlay. No source Bot policy is changed.
The inverse transformation must reproduce the input exactly.
"""
import hashlib

START = 'local function meleePursuitExit(bot,risk,at,previous,selected)'
END = '-- Earliest possible uncommitted melee hit.'

def instrument(text):
    normalized=text.replace('\r\n','\n')
    assert normalized.count(START)==1 and normalized.count(END)==1
    a=normalized.index(START);z=normalized.index(END,a)
    body=normalized[a:z];original=body;replacements=[]
    assert 'local function xyGate(' not in body,"diagnostic already applied"
    def swap(before,after,count=1):
        nonlocal body
        assert body.count(before)==count,(before,body.count(before),count)
        body=body.replace(before,after);replacements.append((before,after,count))
    helper='''    -- Diagnostic only: consume each predicate's actual returned value.
    -- No second threat/creep/route query and no command or policy write.
    local xyAudit=bot.xingyiLaneSafetyTrace==true and type(selected)=="table" and selected.meleePursuit==true
    if xyAudit then risk.xyPursuitGate="evaluating" end
    local function xyGate(value,reason)
        if value and xyAudit then risk.xyPursuitGate=reason end
        return value
    end
'''
    swap(START+'\n',START+'\n'+helper)
    gates=[
      ('(mode ~= BOT_MODE_ATTACK and not (mode == BOT_MODE_TEAM_ROAM and (picked or previous)))','mode'),
      ('not inSideLaneWindow(bot,at)','side-lane-window'),
      ('bot:GetAttackRange() >= 326','ranged-actor'),
      ('risk.heroDamage <= 0','no-hero-budget'),
      ('not bot:WasRecentlyDamagedByAnyHero(2.0)','no-recent-hero-damage'),
      ('J.CanNotUseAction(bot)','action-locked'),
      ('bot:IsRooted()','rooted'),
      ('J.IsAttacking(bot)','committed-windup'),
      ('bot:GetCurrentActiveAbility()','active-ability'),
      ('bot:GetAttackTarget() ~= nil','committed-attack-target'),
      ('hp-risk.damage >= reserve','reserve-restored'),
      ('not previous.meleePursuit','different-retreat-leg'),
      ('at < previous.started','leg-clock-reversed'),
      ('at >= previous.deadline','leg-expired'),
      ('GetUnitToLocationDistance(bot,previous.destination) <= laneRetreatArrivalDistance','leg-arrived'),
      ('action ~= BOT_ACTION_TYPE_MOVE_TO','leg-action-changed'),
      ('target ~= nil','leg-target-changed'),
      ('not IsLocationPassable(previous.destination)','leg-unpassable'),
      ('J.HasLaningCreepShot(bot,0.1,true)','imminent-creep-hit'),
      ('selectLaneRetreatWaypoint(bot,previous,risk,true) ~= previous.destination','leg-route-recheck'),
      ('not freshRetreatSelection(bot,selected,at)','selection-not-fresh'),
      ('target and target ~= picked','selected-target-changed'),
      ('action ~= BOT_ACTION_TYPE_ATTACK and not clearedRetreatHandoff(mode,action,picked)','unrelated-handoff-action'),
      ('elseif action ~= BOT_ACTION_TYPE_ATTACK','unrelated-attack-action'),
      ('not exposure','no-live-exposure'),
      ('not initialLaneTradeExitReason(bot,risk,hp,reserve)','lane-economy-admission'),
    ]
    if 'local meleeTrade=' in original:
        gates=[q for q in gates if q[1] not in {'ranged-actor','no-hero-budget','no-recent-hero-damage'}]
        gates=[('not initialLaneTradeExitReason(bot,risk,hp,reserve,exposure=="tower-pursuit" and "tower-pursuit" or nil)',reason)
               if reason=='lane-economy-admission' else (expression,reason) for expression,reason in gates]
        gates.append(('exposure~="tower-pursuit" and not meleeTrade','non-tower-pursuit-ineligible'))
    for expression,reason in gates:
        if expression.startswith('elseif '):
            swap(expression,'elseif xyGate('+expression[7:]+',"'+reason+'")')
        else:
            swap(expression,'xyGate('+expression+',"'+reason+'")',2 if reason=='imminent-creep-hit' else 1)
    swap('local hp,reserve = bot:GetHealth(),bot:GetMaxHealth()*laneTradeHealthReserve',
         'local hp,reserve = bot:GetHealth(),bot:GetMaxHealth()*laneTradeHealthReserve\n    if xyAudit then risk.xyPursuitHP=hp;risk.xyPursuitReserve=reserve end')
    swap('return {destination=previous.destination,reason="finish-retreat-leg",meleePursuit=true}',
         'if xyAudit then risk.xyPursuitGate="accepted-leg" end\n        return {destination=previous.destination,reason="finish-retreat-leg",meleePursuit=true}')
    swap('return {destination=destination,reason=exposure,meleePursuit=true,pursuitTarget=target,pickedAt=at}',
         'if xyAudit then risk.xyPursuitGate="accepted" end\n        return {destination=destination,reason=exposure,meleePursuit=true,pursuitTarget=target,pickedAt=at}')
    swap("""    end
end

""","""    end
    xyGate(not destination,"no-screened-route")
end

""")
    restored=body
    for before,after,count in reversed(replacements):
        assert restored.count(after)==count,(after,restored.count(after),count)
        restored=restored.replace(after,before)
    assert restored==original,'diagnostic inverse changed the decision body'
    after=normalized[:a]+body+normalized[z:]
    return after,{'originalBodySha256':hashlib.sha256(original.encode()).hexdigest(),
                  'instrumentedBodySha256':hashlib.sha256(body.encode()).hexdigest(),
                  'inverseEqualsSource':True,'predicateWrappers':len(gates)}


def retain_writer_choice(text):
    """Keep the existing timed choice for output after the writer consumes it."""
    text=text.replace('\r\n','\n');original=text
    before='function Think()\n'
    after=before+'    local xyRetreatTraceInput=selectedRetreat -- diagnostic reference only\n'
    assert text.count(before)==1;text=text.replace(before,after)
    old='traceSelectedRetreatHandoff("move-issued",risk)'
    new='traceSelectedRetreatHandoff("move-issued",risk,xyRetreatTraceInput)'
    assert text.count(old)==1;text=text.replace(old,new)
    assert text.replace(new,old).replace(after,before)==original
    return text
