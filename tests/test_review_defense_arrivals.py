import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from review_defense_arrivals import inspect, records

HERO = 'npc_dota_hero_sniper'
PREFIX = f't=1200.000 hero={HERO}'
ROUTE = f'[XY tp-arrival] {PREFIX} stage=submit lane=2 tier=1 enemies=4 allies=0 front=20,0 rear=-2400,0'
REQUEST = f'[XY tp-motive] {PREFIX} motive=前往守塔:tower_mid'
WRITE = f'[XY safety] t=1200.000 event=item_tpscroll-submitted hero={HERO} mode=12'


class Arrivals(unittest.TestCase):
    def setUp(self):
        self.frames = {t: {i: (0, 0, 1500, 'true') for i in range(10)} for t in (1199.9, 1203.2)}
        self.frames[1199.9][0] = (-6000, 0, 1400, 'true')
        self.frames[1199.9][5] = (20, 0, 800, 'false')
        self.frames[1203.2][0] = (-2400, 0, 1400, 'true')
        self.channels = [dict(slot='0', a=1200.1, b=1203.)]
        self.rotation = dict(deaths=[[1203, 2], [1223, 3], [1223.1, 1]], buildings=[[1263, 'top']])

    def run_case(self, lines, end=1263):
        return inspect(records(lines, end), self.channels, self.frames, self.rotation, end)

    def test_hidden_enemy_and_exact_boundaries(self):
        x = self.run_case([ROUTE, REQUEST, WRITE])[0]
        self.assertEqual(x['reroute'], [0])
        self.assertTrue(x['writer'])
        r = x['readout']
        self.assertEqual(r['deaths20'], [[1223, 3]])
        self.assertEqual(r['buildings60'], [[1263, 'top']])
        self.assertNotIn('s', r['front']['nearAtRequest'])
        self.assertEqual(r['rear']['error'], 0)

    def test_rejection_without_request(self):
        self.assertEqual(self.run_case([ROUTE]), [])

    def test_no_cross_actor_or_old_target(self):
        x = self.run_case([ROUTE.replace('sniper', 'dragon_knight'), ROUTE.replace('1200.', '1199.'), REQUEST])[0]
        self.assertFalse(x['writer'])
        self.assertNotIn('rear', x['readout'])

    def test_ambiguous_request_has_no_arrival_credit(self):
        self.assertTrue(all(x['readout'] is None for x in self.run_case([REQUEST, REQUEST, WRITE])))

    def test_no_future_frame_or_partial_channel_credit(self):
        self.assertIsNone(self.run_case([REQUEST], 1203.1)[0]['readout'])
        self.frames[1200.1] = self.frames.pop(1199.9)
        self.assertIsNone(self.run_case([REQUEST])[0]['readout'])

    def test_unknown_visibility_is_not_an_empty_area(self):
        self.frames[1199.9][5] = (20, 0, 800, 'unknown')
        self.assertIsNone(self.run_case([ROUTE, REQUEST])[0]['readout']['front']['nearAtRequest'])

    def test_short_window_keeps_only_observed_events(self):
        x = self.run_case([REQUEST, WRITE], 1220)[0]['readout']
        self.assertFalse(x['complete'])
        self.assertEqual(x['deaths20'], [])
        self.assertEqual(x['buildings60'], [])

    def test_competing_motive_cannot_claim_the_landing(self):
        previous = REQUEST.replace('1200.000', '1199.967').replace('前往守塔:tower_mid', '支援团战')
        x = self.run_case([previous, ROUTE, REQUEST])[0]
        self.assertEqual(x['otherRequests'], [0])
        self.assertFalse(x['uniqueAttribution'])
        self.assertIsNotNone(x['readout'])
        self.assertNotIn('rear', x['readout'])
