"""Read the current trial's pregame and speed receipts without controlling Dota."""
import argparse
import json
from pathlib import Path
import re
import time


def inspect_pregame(text, expected, plan=None):
    scripts = {}
    for side in ('radiant', 'dire'):
        match = re.search(rf'CSODOTALobby\.bot_{side}: (\d+)', text)
        scripts[side] = int(match[1]) if match else None
    roster = dict(re.findall(r'PR:SetSelectedHero (\d+):[^\n]*? (npc_dota_hero_\w+)\(', text))
    times = re.findall(r'\[OHA (?:side15 clock|engine)\] (-?\d+\.\d+) p=\d+', text)
    clock = max(map(float, times)) if times else None
    result = dict(status='waiting', scripts=scripts, roster=roster, gameSeconds=clock, offset=len(text))
    if all(value is not None for value in scripts.values()) and scripts != {'radiant': 1, 'dire': 1627071163}:
        result['status'] = 'wrong-scripts'
    elif clock is not None:
        actual = [sorted(roster.get(str(slot), '') for slot in range(start, start + 5)) for start in (0, 5)]
        if actual != [sorted(expected), sorted(expected)]:
            result['status'] = 'wrong-roster'
        elif clock >= 0:
            result['status'] = 'too-late'
        elif scripts == {'radiant': 1, 'dire': 1627071163}:
            result['status'] = 'ready'
    if plan is not None:
        stamps = re.findall(r'\[OHA engine\] config-version ([^\r\n]+)', text)
        wanted = f"round={plan['round']} code={plan['code']} behavior={plan['behavior']} cutoff={plan['cutoffGameSeconds']}"
        policy_rows = re.findall(r'native-side-audit-config (npc_dota_hero_\w+) enabled=true until=\d+ returnPolicy=([\w-]+)', text)
        policies = dict(policy_rows)
        result['runtimeStamp'] = stamps
        result['returnPolicies'] = policies
        if stamps and any(stamp != wanted for stamp in stamps):
            result['status'] = 'wrong-code'
        elif any(value != plan['returnPolicy'] for _, value in policy_rows):
            result['status'] = 'wrong-policy'
        elif result['status'] == 'ready' and (not stamps or not set(plan['nativeSideCores']) <= policies.keys()):
            result['status'] = 'waiting'
    return result


def inspect_speed(text, offset, before):
    tail = text[offset:]
    block = re.search(r'OHA_SIDE_SPEED_CONTROL_BEGIN([\s\S]*?)OHA_SIDE_SPEED_CONTROL_END', tail)
    # A clock before END cannot prove the command completed before the horn.
    after_receipt = tail[block.end():] if block else ''
    clocks = re.findall(r'\[OHA (?:side15 clock|engine)\] (-?\d+\.\d+) p=\d+', after_receipt)
    after = max(map(float, clocks)) if clocks else None
    values = bool(block and re.search(r'host_timescale = 4(?:\s|$)', block[1])
                  and re.search(r'sv_cheats = true(?:\s|$)', block[1]))
    ready = values and before < 0 and after is not None and before < after < 0
    return dict(status='speed-ready' if ready else 'waiting', valuesConfirmed=values,
                beforeClock=before, afterClock=after, receipt=block[0] if block else None)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path)
    parser.add_argument('--known', type=Path, help='JSON array of console filenames present before Start')
    parser.add_argument('--expected', type=Path, help='previous confirmed entry-ready.json')
    parser.add_argument('--plan', type=Path, help='require this trial stamp and actual imported return revision')
    parser.add_argument('--log', type=Path)
    parser.add_argument('--offset', type=int)
    parser.add_argument('--before', type=float)
    parser.add_argument('--wait', type=float, default=45)
    args = parser.parse_args()
    plan = json.loads(args.plan.read_text(encoding='utf-8-sig')) if args.plan else None
    assert 0 <= args.wait <= 55
    if args.log:
        assert args.offset is not None and args.before is not None
    else:
        assert args.directory and args.known and args.expected
        known = set(json.loads(args.known.read_text(encoding='utf-8-sig')))
        previous = json.loads(args.expected.read_text(encoding='utf-8-sig'))['roster']
        expected = [previous[str(slot)] for slot in range(5)]
    deadline = time.monotonic() + args.wait
    result = {'status': 'waiting'}
    while True:
        if args.log:
            text = args.log.read_text(encoding='utf-8', errors='replace')
            result = inspect_speed(text, args.offset, args.before)
        else:
            paths = [path for path in args.directory.glob('console.*.log') if path.name not in known]
            if len(paths) > 1:
                raise RuntimeError('More than one new match log. Inspect the active client before continuing.')
            if paths:
                path = paths[0]
                result = inspect_pregame(path.read_text(encoding='utf-8', errors='replace'), expected, plan)
                result.update(log=str(path), matchId=path.name.split('.')[1])
        if result['status'] != 'waiting' or time.monotonic() >= deadline:
            print(json.dumps(result))
            return
        time.sleep(0.25)


if __name__ == '__main__':
    main()
