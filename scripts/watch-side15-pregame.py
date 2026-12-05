"""Read the current trial's pregame and speed receipts without controlling Dota."""
import argparse
import json
from pathlib import Path
import re
import time


def inspect_pregame(text, expected, plan=None, startup_text='', speed_first=False):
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
        current = text + '\n' + startup_text
        stamps = re.findall(r'\[OHA engine\] config-version ([^\r\n]+)', current)
        wanted = f"round={plan['round']} code={plan['code']} behavior={plan['behavior']} cutoff={plan['cutoffGameSeconds']}"
        policy_rows = re.findall(r'native-side-audit-config (npc_dota_hero_\w+) enabled=true until=\d+ returnPolicy=([\w-]+)', current)
        policies = dict(policy_rows)
        rows = re.findall(r'\[OHA lane controller\]\s+\d+\s+(npc_dota_hero_\w+)\s+(unified-side-lane-v[\w-]+)', current)
        registered = dict(rows)
        wanted_heroes = set(plan.get('unifiedSideHeroes', []))
        result['runtimeStamp'] = stamps
        result['returnPolicies'] = policies
        result['unifiedRegistered'] = registered
        if stamps and any(stamp != wanted for stamp in stamps):
            result['status'] = 'wrong-code'
        elif any(value != plan['returnPolicy'] for _, value in policy_rows):
            result['status'] = 'wrong-policy'
        elif any(hero in wanted_heroes and revision != plan['controllerRevision'] for hero, revision in rows):
            result['status'] = 'wrong-controller'
        elif result['status'] == 'ready' and not speed_first and (not stamps
                or not set(plan['nativeSideCores']) <= policies.keys() or not wanted_heroes <= registered.keys()):
            result['status'] = 'waiting'
    if speed_first and result['status'] == 'ready':
        # This authorizes the immediate speed command, not trial acceptance.
        # Full version/registration verification follows the fresh 4x receipt.
        result['status'] = 'ready-for-speed'
    return result


def read_new_suffix(path, offset):
    if offset < 0 or path.stat().st_size < offset:
        raise RuntimeError('Startup log rotated/truncated since the saved baseline; do not read old headers.')
    with path.open('rb') as stream:
        stream.seek(offset)
        return stream.read().decode('utf-8', errors='replace')


def read_startup_logs(directory, sizes):
    # Cold start writes console.log; a warm new VM may initialize before
    # rotation in the previous per-match log. Every source needs its own
    # pre-Start byte boundary. Never search an old file from its beginning.
    lines, sources = [], []
    for name, offset in sizes.items():
        if Path(name).name != name or not name.startswith('console') or not name.endswith('.log'):
            raise ValueError('Invalid console baseline filename')
        path = directory/name
        if not path.exists() or path.stat().st_size == offset:
            continue
        suffix = read_new_suffix(path, offset)
        found = [line for line in suffix.splitlines() if 'config-version ' in line
                 or 'native-side-audit-config ' in line or '[OHA lane controller]' in line]
        if found:
            lines.extend(found)
            sources.append(dict(file=name, offset=offset, endBytes=path.stat().st_size))
    return '\n'.join(lines), sources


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
    parser.add_argument('--startup-baseline', type=Path, help='pre-Start console filename-to-byte-size map; only new bounded startup rows are read')
    parser.add_argument('--speed-first', action='store_true', help='set speed immediately after correct roster/scripts and negative clock; missing stamps cannot delay it')
    parser.add_argument('--log', type=Path)
    parser.add_argument('--offset', type=int)
    parser.add_argument('--before', type=float)
    parser.add_argument('--wait', type=float, default=45)
    args = parser.parse_args()
    plan = json.loads(args.plan.read_text(encoding='utf-8-sig')) if args.plan else None
    sizes = json.loads(args.startup_baseline.read_text(encoding='utf-8-sig')) if args.startup_baseline else None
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
                startup, sources = read_startup_logs(args.directory, sizes) if sizes is not None else ('', [])
                result = inspect_pregame(path.read_text(encoding='utf-8', errors='replace'), expected, plan, startup, args.speed_first)
                result['startupSources'] = sources
                result.update(log=str(path), matchId=path.name.split('.')[1])
        if result['status'] != 'waiting' or time.monotonic() >= deadline:
            print(json.dumps(result))
            return
        time.sleep(0.25)


if __name__ == '__main__':
    main()
