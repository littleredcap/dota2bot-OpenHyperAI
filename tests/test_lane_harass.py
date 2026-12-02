import copy
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("lane_harass", Path(__file__).parents[1] / "scripts/report-lane-harass.py")
report = importlib.util.module_from_spec(spec)
spec.loader.exec_module(report)


def event(seconds=1, team="2", target_team="3", actor="npc_dota_hero_a", target="npc_dota_hero_b",
          value=100, owner=None, hero=True, illusion=False):
    e = ["0"] * 27
    e[0], e[1], e[3], e[4] = str(1000 + round(seconds * 30)), "DAMAGE", team, target_team
    e[5], e[6], e[8] = actor, target, str(value)
    e[14], e[17], e[19], e[23] = str(illusion).lower(), owner or actor, str(hero).lower(), "true"
    return e


class TradeTests(unittest.TestCase):
    def setUp(self):
        self.groups = {("2", "npc_dota_hero_a"): "top", ("3", "npc_dota_hero_b"): "top",
                       ("3", "npc_dota_hero_a"): "bottom"}

    def test_owned_units_cross_group_and_conservation(self):
        events = [event(), event(value=30, actor="imp", owner="npc_dota_hero_a", hero=False),
                  event(team="3", target_team="2", actor="npc_dota_hero_a", target="npc_dota_hero_a", value=70),
                  event(actor="tower", hero=False, value=40), event(seconds=300, value=9),
                  event(team="4", actor="npc_dota_neutral_creep", hero=False, value=13)]
        r = report.collect(events, 1000, self.groups)
        self.assertEqual(r["status"], "confirmed")
        p, later = r["periods"]
        self.assertEqual(p["team_totals"], {"2": 130, "3": 70})
        self.assertEqual(p["damage"]["top"]["2"], 130)
        self.assertEqual(p["damage"]["cross-group"]["3"], 70)
        self.assertEqual(p["environment_received"]["3"], 53)
        self.assertEqual(p["by_hero"][0]["owned_unit_damage"], 30)
        self.assertEqual(later["team_totals"]["2"], 9)

    def test_illusions_friendly_damage_and_cutoff_excluded(self):
        r = report.collect([event(illusion=True), event(team="3", target_team="3"),
                            event(seconds=600), event(seconds=-1), event(value=11)], 1000, self.groups)
        self.assertEqual(r["periods"][0]["team_totals"], {"2": 11, "3": 0})
        self.assertEqual(r["periods"][1]["team_totals"]["2"], 0)

    def test_unknown_and_conflicting_owner_stay_unresolved(self):
        groups = {**self.groups, ("2", "npc_dota_hero_c"): "top"}
        r = report.collect([event(actor="npc_dota_hero_missing", value=15),
                            event(owner="npc_dota_hero_c", value=7)], 1000, groups)
        self.assertEqual(r["status"], "partial")
        self.assertEqual(r["periods"][0]["team_totals"]["2"], 0)
        self.assertEqual(sum(r["periods"][0]["unresolved_damage"].values()), 22)

    def test_identity_rejects_duplicate_or_changed_mirror(self):
        names = {str(i): f"npc_dota_hero_{i % 5}" for i in range(10)}
        heroes = {str(i): {"side": "2" if i < 5 else "3", "raw_id": i * 2, "hero_handle": str(100 + i)}
                  for i in range(10)}
        summary = {"bot_status": "ConfirmedTenBots", "roster_issues": [],
                   "cutoffs": [{"heroes": heroes}, {"heroes": copy.deepcopy(heroes)}]}
        assignment = {str(i): "top" for i in range(10)}
        self.assertEqual(len(report.groups_from_inputs({"roster": names}, assignment, summary)), 10)
        summary["cutoffs"][1]["heroes"]["0"]["hero_handle"] = "changed"
        with self.assertRaises(ValueError):
            report.groups_from_inputs({"roster": names}, assignment, summary)
        summary["cutoffs"][1]["heroes"]["0"]["hero_handle"] = "100"
        names["1"] = names["0"]
        with self.assertRaises(ValueError):
            report.groups_from_inputs({"roster": names}, assignment, summary)


if __name__ == "__main__":
    unittest.main()
