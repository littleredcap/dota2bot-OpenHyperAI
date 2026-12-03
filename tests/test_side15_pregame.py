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
