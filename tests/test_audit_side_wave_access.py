"""Check that lead-up samples do not guess missed frames or hero availability."""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import sys
import unittest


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


if __name__ == "__main__":
    unittest.main()
