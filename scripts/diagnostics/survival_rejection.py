"""Annotate the existing ordinary retreat receipt in a frozen diagnostic copy.

Keep production Lua untouched. Only mark reached branches and consume the
result of the original HP read. No additional native queries or actions.
"""
from hashlib import sha256


def instrument(text):
    original = text.replace('\r\n', '\n')
    text = original
    edits = []

    def replace(start, end, before, after):
        nonlocal text
        left = text.index(start)
        right = text.index(end, left)
        block = text[left:right]
        assert block.count(before) == 1, before
        text = text[:left] + block.replace(before, after) + text[right:]
        edits.append((before, after, start, end))

    start = 'local function ordinarySideSafetyCandidate(bot,risk,at,selected)'
    end = 'local function sideSafetyIntent('
    lane = 'local function laneTradeExit(bot,risk,at,selected)'
    done = '-- Only the original movement writer'
    flag = 'xySurvivalAudit'
    assert flag not in text, 'already applied'
    # Reuse the handoff trace fields only for ordinary trade-survival receipts.
    # The melee probe is restricted to selected.meleePursuit and stays separate.
    replace(lane, done, lane, lane + '''
    local xySurvivalAudit=bot.xingyiLaneSafetyTrace==true and type(selected)=="table"
        and selected.reason=="trade-survival-reserve" and not selected.meleePursuit
    if xySurvivalAudit then risk.xyPursuitGate="survival-before-ordinary" end''')
    for before, label in [
        ('if previous and previous.sideSafety then', 'existing-leg'),
        ('if not inSideLaneWindow(bot,at) then', 'outside-window'),
        ('and freshRetreatSelection(bot,selected,at)) then\n        return nil',
         'no-fresh-receipt'),
    ]:
        head = before.split('\n')[0]
        mark = 'if xySurvivalAudit then risk.xyPursuitGate="survival-' + label + '" end'
        replace(lane, done, before, head + '\n        ' + mark + before[len(head):])

    replace(start, end, start, start + '''
    local xySurvivalAudit=bot.xingyiLaneSafetyTrace==true and type(selected)=="table"
        and selected.reason=="trade-survival-reserve" and not selected.meleePursuit
    local function xySurvivalGate(value,label)
        if xySurvivalAudit and value then risk.xyPursuitGate="survival-"..label end
        return value
    end
    local function xyReadHealth(h,reserve)
        if xySurvivalAudit then risk.xyPursuitHP=h;risk.xyPursuitReserve=reserve end
        return h
    end''')
    for expr, label in [
        ('risk.disengage', 'emergency'),
        ('J.CanNotUseAction(bot)', 'action-locked'),
        ('bot:IsRooted()', 'rooted'),
        ('J.IsAttacking(bot)', 'windup'),
        ('J.HasAbilityCommitment(bot)', 'ability'),
        ('mode~=BOT_MODE_PUSH_TOWER_BOT', 'mode'),
        ('not freshRetreatSelection(bot,selected,at)', 'expired'),
        ('not risk.fieldPresent', 'no-threat'),
        ('bot:GetHealth()-risk.damage>=reserve', 'reserve-restored'),
        ('not reason', 'no-live-reason'),
        ('J.HasLaningCreepShot(bot,0.1,true,strike)', 'creep-shot'),
        ('J.CanKillTarget(target,bot:GetAttackDamage(),DAMAGE_TYPE_PHYSICAL)', 'hero-kill'),
    ]:
        original_expr = expr.replace('bot:GetHealth()', 'xyReadHealth(bot:GetHealth(),reserve)')
        replace(start, end, expr, 'xySurvivalGate(' + original_expr + ',"' + label + '")')
    point = 'local point,camp=selectLaneRetreatWaypoint(bot,nil,risk)'
    replace(start, end, point, point + '''
    if xySurvivalAudit then risk.xyPursuitGate=point and "survival-accepted" or "survival-no-route" end''')

    inverse = text
    for before, after, start, end in reversed(edits):
        a = inverse.index(start)
        b = inverse.index(end, a)
        assert inverse[a:b].count(after) == 1
        inverse = inverse[:a] + inverse[a:b].replace(after, before) + inverse[b:]
    assert inverse == original
    return text, dict(scope='ordinary-survival-receipt-only',
                      inverseEqualsSource=True, edits=len(edits),
                      originalSha256=sha256(original.encode()).hexdigest(),
                      observedSha256=sha256(text.encode()).hexdigest())

if __name__ == '__main__':
    import os
    from pathlib import Path
    import subprocess
    import tempfile

    root = Path(__file__).resolve().parents[2]
    with tempfile.TemporaryDirectory() as folder:
        dst = Path(folder)
        (dst / 'FunLib').mkdir()
        for name in ('FunLib/jmz_func.lua', 'mode_team_roam_generic.lua'):
            raw = (root / 'bots' / name).read_text(encoding='utf8')
            if name.startswith('FunLib/'):
                raw, proof = instrument(raw)
                print(proof, flush=True)
            (dst / name).write_bytes(raw.encode())
        subprocess.run([os.environ.get('LUA', 'lua5.1'),
                        'tests/client/test_survival_rejection.lua', dst.as_posix()],
                       cwd=root, check=True)
