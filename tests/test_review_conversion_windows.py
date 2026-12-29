import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from review_conversion_windows import incidents, window

HERO = 'npc_dota_hero_sniper'
LANE = 'npc_dota_goodguys_siege_upgraded'


def hit(tick, source, owner, tower='tower2_mid', side='2'):
    row = [''] * 19
    row[0:9] = [str(tick), 'DAMAGE', '', side, '3', source,
                'npc_dota_badguys_' + tower, '', '17']
    row[13:15] = ['false', 'false']
    row[17] = owner
    return row


class ConversionWindows(unittest.TestCase):
    def test_lane_summon_and_real_hero(self):
        rows = [hit(311, HERO, HERO), hit(313, 'ward', HERO),
                hit(315, LANE, LANE), hit(316, HERO, HERO), hit(317, 'unknown', '')]
        rows[3][13] = 'true'
        ev = list(incidents(rows, 0, 350, {HERO}))
        data = window(10, 72, ev, [])['targets']['tower2_mid']
        self.assertEqual({k: x['damage'] for k, x in data.items()},
                         dict(lane=17, hero=17, controlled=34, other=17))

    def test_window_edges(self):
        rows = [hit(tick, HERO, HERO) for tick in (330, 331, 2130, 2131)]
        ev = list(incidents(rows, 30, 3000, {HERO}))
        data = window(10, 70, ev, [[10, 1], [30, 0], [30.01, 2]])
        self.assertEqual(data['deaths20'], [[30, 0]])
        self.assertTrue(data['complete'])
        self.assertEqual(data['targets']['tower2_mid'], dict(hero=dict(firstAt=10.033, damage=34)))

    def test_clock_and_missing_opportunity(self):
        ev = list(incidents([hit(300, HERO, HERO), hit(350, HERO, HERO)], 0, 330, {HERO}))
        data = window(10, 11, ev, [[11.1, 1]])
        self.assertFalse(data['complete'])
        self.assertEqual(data['targets'], {})
        self.assertFalse(data['deaths20'])

    def test_tier_four_and_deny(self):
        rows = [hit(330, HERO, HERO, 'tower4'), hit(380, 'npc_dota_hero_warlock',
                'npc_dota_hero_warlock', 'tower4', '3')]
        for row in rows:
            row[1] = 'DEATH'
        data = window(10, 70, list(incidents(rows, 0, 400, {HERO})), [])
        self.assertEqual(data['targets']['tower4']['destroyedAt'], [11.0, 12.667])

    def test_exclude_friendly_and_nonobjective(self):
        rows = [hit(330, HERO, HERO, 'siege'), hit(340, HERO, HERO, side='3'),
                hit(350, HERO, HERO), hit(360, HERO, HERO)]
        rows[2][6] = 'npc_dota_goodguys_tower1_top'
        rows[3][8] = '0'
        self.assertEqual(list(incidents(rows, 0, 400, {HERO})), [])


if __name__ == '__main__':
    unittest.main()
