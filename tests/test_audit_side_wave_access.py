"""Check that lead-up samples do not guess missed frames or hero availability."""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import sys
import unittest
from unittest.mock import patch


spec = spec_from_file_location("wave_audit", Path(__file__).resolve().parents[1] / "scripts/audit-side-wave-access.py")
wave = module_from_spec(spec)
sys.modules[spec.name] = wave
spec.loader.exec_module(wave)


class LeadUpTest(unittest.TestCase):
    def test_observes_only_the_matched_live_creep_before_death(self):
        ticks = [10, 40, 70, 100, 130, 160]
        target = ("3", "matched")
        unrelated = ("3", "other")
        creep = wave.Unit(0, 0, 335, 935)
        support = ("2", "Support")
        ally = wave.Unit(453, 0, 500, 550, 400)
        waves = {tick: {target: creep} for tick in ticks}
        waves[70] = {unrelated: creep}
        heroes = {tick: {support: ally} for tick in ticks}
        heroes[100] = {support: wave.Unit(453, 0, 0, 550, 400)}
        actual = wave.approach_samples(ticks, waves, heroes, 5, "3", "matched", "2",
                                      ["Support", "Core"], 150, 4)
        self.assertEqual([row["seconds_before_death"] for row in actual], [3.67, 1.67, 0.67])
        self.assertEqual(actual[0]["allies"][0]["gap"], 53)
        self.assertEqual(actual[1]["allies"], [])
        self.assertEqual(actual[-1]["creep_hp"], 335)


class TerminalTest(unittest.TestCase):
    def test_zero_then_removal_is_one_terminal_and_survivor_is_excluded(self):
        live = wave.Unit(4420, -6324, 135, 550)
        dead = wave.Unit(4287, -6362, 0, 550)
        a, b = ("3", "terminal"), ("3", "alive")
        waves = {0: {a: live, b: live}, 30: {a: dead, b: live}, 60: {b: live}}
        heroes = {t: {} for t in waves}
        death = (1.033, "melee", "2", "npc_dota_goodguys_tower1_bot", "dota_unknown")
        deaths = {(1, "3"): [death], (2, "3"): [death]}
        duo = {"top": [], "bottom": []}
        with patch.object(wave, "series", return_value=([0, 30, 60], waves, heroes, deaths, 0)):
            result = wave.analyze(Path("synthetic"), 0, 2, duo, dire_duo=duo)
        self.assertEqual(len(result["events"]), 1)
        e = result["events"][0]
        self.assertEqual((e["entity_id"], e["terminal_tick"], e["observed_zero_hp"]), ("terminal", 30, True))
        self.assertEqual(result["counts"]["2/unmapped/tower"], 1)

    def test_same_kind_melee_opposite_lane_and_mirrored_heroes(self):
        bot = wave.Unit(5581, -5674, 64, 550)
        top = wave.Unit(-5909, 4796, 53, 550)
        actor = wave.Unit(-5909, 4796, 500, 1000, 150)
        pos = {("2", "DragonKnight"): actor, ("3", "DragonKnight"): wave.Unit(5500, -5700, 800, 1000, 150),
               ("2", "SkeletonKing"): wave.Unit(5439, -5792, 600, 1000, 150)}
        dk = (348.133, "flagbearer", "2", "npc_dota_hero_dragon_knight", "dota_unknown")
        wk = (348.733, "melee", "2", "npc_dota_hero_skeleton_king", "dota_unknown")
        units = {"b": bot, "t": top}
        self.assertEqual(wave.pair_unambiguous([dk, wk], units, (pos, pos)), ["t", "b"])
        self.assertEqual(wave.pair_unambiguous([dk, wk], units, (pos, {})), [None, None])
        self.assertTrue(wave.compatible_lane(dk[:-1] + ("breath",), bot, (pos, pos)))
        self.assertEqual(wave.pair_unambiguous([wk, wk], {"b": bot}, (pos, pos)), [None, None])


class SymmetricOutcomeTest(unittest.TestCase):
    def test_legacy_reports_only_misses_and_symmetric_keeps_real_receipts(self):
        folder = Path("synthetic")
        ticks = [0, 30]
        creep = wave.Unit(-6100, 3200, 45, 300)
        waves = {0: {("2", "radiant_creep"): creep, ("3", "dire_creep"): creep}, 30: {}}
        radiant = wave.Unit(-6500, 3200, 550, 550, 150)
        dire = wave.Unit(-6200, 3200, 550, 550, 150)
        heroes = {0: {("2", "RadCore"): radiant, ("3", "DireCore"): dire}, 30: {}}
        deaths = {(1, "2"): [(0.7, "ranged", "3", "npc_dota_hero_test", "dota_unknown")],
                  (1, "3"): [(0.8, "ranged", "3", "npc_dota_hero_test", "dota_unknown")]}
        rad = {"top": ["RadCore", "RadSupport"], "bottom": []}
        enemy = {"top": ["DireCore", "DireSupport"], "bottom": []}
        with patch.object(wave, "series", return_value=(ticks, waves, heroes, deaths, 0)):
            old = wave.analyze(folder, 0, 1, rad)
            paired = wave.analyze(folder, 0, 1, rad, dire_duo=enemy)
        self.assertEqual(len(old["events"]), 1)
        self.assertNotIn("farming_team", old["events"][0])
        self.assertEqual(old["counts"]["2/top/within-250-step"], 1)
        events = {e["farming_team"]: e for e in paired["events"]}
        self.assertEqual(events["Dire"]["outcome"], "own-last-hit")
        self.assertEqual(events["Dire"]["in_range"], ["DireCore"])
        self.assertEqual(events["Radiant"]["outcome"], "enemy-deny")
        self.assertEqual(events["Radiant"]["in_range"], [])
        self.assertEqual(paired["counts"]["3/top/own-last-hit/attack-geometry"], 1)


if __name__ == "__main__":
    unittest.main()
