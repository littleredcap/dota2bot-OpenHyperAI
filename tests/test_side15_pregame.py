"""Regress the reversed lobby, wrong workshop, missed horn and stale receipt."""
import importlib.util
from pathlib import Path

root = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('pregame', root / 'scripts/watch-side15-pregame.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
expected = ['npc_dota_hero_' + name for name in ('skeleton_king', 'sniper', 'dragon_knight', 'warlock', 'shadow_shaman')]
base = 'CSODOTALobby.bot_radiant: 1\nCSODOTALobby.bot_dire: 1627071163\n'
base += '\n'.join(f'PR:SetSelectedHero {slot}:[I:0:0] {hero}(1)' for slot, hero in enumerate(expected * 2))
text = base + '\n[OHA side15 clock] -89.900 p=0 lane=3\n'
assert module.inspect_pregame(text, expected)['status'] == 'ready'
assert module.inspect_pregame(base, expected)['status'] == 'waiting'
assert module.inspect_pregame(text.replace('bot_radiant: 1\n', 'bot_radiant: 1627071163\n'), expected)['status'] == 'wrong-scripts'
assert module.inspect_pregame(text.replace('bot_dire: 1627071163', 'bot_dire: 1573671599'), expected)['status'] == 'wrong-scripts'
assert module.inspect_pregame(text.replace(expected[0], 'npc_dota_hero_spectre'), expected)['status'] == 'wrong-roster'
assert module.inspect_pregame(text.replace('-89.900', '0.100'), expected)['status'] == 'too-late'
plan = dict(round=220, code='a'*40, behavior='b'*40, cutoffGameSeconds=600,
            returnPolicy='own-tower-direction-v2', nativeSideCores=[expected[0], expected[2]])
stamp = f"\n[OHA engine] config-version round=220 code={plan['code']} behavior={plan['behavior']} cutoff=600\n"
policies = ''.join(f'[OHA engine] native-side-audit-config {hero} enabled=true until=180 returnPolicy=own-tower-direction-v2\n'
                   for hero in plan['nativeSideCores'])
assert module.inspect_pregame(text + stamp + policies, expected, plan)['status'] == 'ready'
assert module.inspect_pregame(text, expected, plan)['status'] == 'waiting'
assert module.inspect_pregame(text + stamp, expected, plan)['status'] == 'waiting'
assert module.inspect_pregame(text + stamp.replace('round=220','round=217') + policies, expected, plan)['status'] == 'wrong-code'
assert module.inspect_pregame(text + '\n[OHA engine] config-version round=217 behavior=old cutoff=600\n', expected, plan)['status'] == 'wrong-code'
assert module.inspect_pregame(text + stamp.replace('a'*40,'c'*40) + policies, expected, plan)['status'] == 'wrong-code'
assert module.inspect_pregame(text + stamp + policies.replace('own-tower-direction-v2','old-return'), expected, plan)['status'] == 'wrong-policy'
assert module.inspect_pregame(text + stamp + policies.replace('own-tower-direction-v2','old-return') + policies, expected, plan)['status'] == 'wrong-policy'
assert module.inspect_pregame(text + stamp + policies.splitlines()[0] + '\n', expected, plan)['status'] == 'waiting'
receipt = '\nOHA_SIDE_SPEED_CONTROL_BEGIN\nhost_timescale = 4 (default 1)\nsv_cheats = true (default false)\nOHA_SIDE_SPEED_CONTROL_END\n'
after = '\n[OHA side15 clock] -84.900 p=0 lane=3\n'
assert module.inspect_speed(text + receipt + after, len(text), -89.9)['status'] == 'speed-ready'
assert module.inspect_speed(text + receipt + after, len(text + receipt), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + receipt, len(text), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + after + receipt, len(text), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + receipt.removesuffix('OHA_SIDE_SPEED_CONTROL_END\n') + after, len(text), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + receipt.replace('= 4 ', '= 1 ') + after, len(text), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + receipt + after.replace('-84.900', '0.100'), len(text), -89.9)['status'] == 'waiting'
assert module.inspect_speed(text + receipt + after, len(text), 0.1)['status'] == 'waiting'
print('PASS: pregame roster, workshop, horn timing and fresh complete speed receipts')

# Cold restart: version can be emitted before per-match log rotation. Missing
# telemetry must never postpone speed, while positively wrong data still aborts.
assert module.inspect_pregame(text, expected, plan, speed_first=True)['status']=='ready-for-speed'
assert module.inspect_pregame(text, expected, plan, stamp+policies)['status']=='ready'
assert module.inspect_pregame(text.replace(expected[0], 'npc_dota_hero_spectre'), expected, plan, speed_first=True)['status']=='wrong-roster'
assert module.inspect_pregame(text, expected, plan, stamp.replace('round=220','round=219'), True)['status']=='wrong-code'
assert module.inspect_pregame(text.replace('-89.900','1.0'), expected, plan, speed_first=True)['status']=='too-late'
pilot=dict(plan, nativeSideCores=[], unifiedSideHeroes=[expected[i]for i in (0,2,3,4)], controllerRevision='unified-side-lane-v2')
registration='\n'.join(f'[OHA lane controller] {i} {hero} unified-side-lane-v2'for i,hero in enumerate(pilot['unifiedSideHeroes']))
assert module.inspect_pregame(text+registration, expected, pilot, stamp)['status']=='ready'
assert module.inspect_pregame(text, expected, pilot, stamp)['status']=='waiting'
assert module.inspect_pregame(text+registration.replace('-v2','-v1'), expected, pilot, stamp, True)['status']=='wrong-controller'
import tempfile
with tempfile.TemporaryDirectory() as directory:
    path=Path(directory)/'console.log'
    old=stamp.replace('round=220','round=219').encode()
    path.write_bytes(old+stamp.encode())
    suffix=module.read_new_suffix(path,len(old))
    assert module.inspect_pregame(text+policies,expected,plan,suffix)['status']=='ready'
    assert module.read_new_suffix(path,path.stat().st_size)==''
    try:module.read_new_suffix(path,path.stat().st_size+1)
    except RuntimeError:pass
    else:raise AssertionError('truncation must not silently reuse stale headers')
print('PASS: immediate speed, startup suffix boundary and four actual unified registrations')

with tempfile.TemporaryDirectory() as directory:
    directory=Path(directory)
    previous=directory/'console.111.log'; cold=directory/'console.log'
    previous.write_bytes(old+stamp.encode());cold.write_bytes(old)
    rows,sources=module.read_startup_logs(directory,{'console.111.log':len(old),'console.log':len(old)})
    assert module.inspect_pregame(text+policies,expected,plan,rows)['status']=='ready'
    assert sources[0]['file']=='console.111.log' and sources[0]['offset']==len(old)
    rows,_=module.read_startup_logs(directory,{'console.111.log':previous.stat().st_size,'console.log':len(old)})
    assert rows=='' and module.inspect_pregame(text+policies,expected,plan,rows)['status']=='waiting'
print('PASS: warm-start prior-match suffix is admitted only after its own saved boundary')
