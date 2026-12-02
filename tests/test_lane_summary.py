import importlib.util
from collections import Counter
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("lane_summary", Path(__file__).parents[1] / "scripts/report-lane-summary.py")
summary = importlib.util.module_from_spec(spec)
spec.loader.exec_module(summary)

NAMES = tuple(summary.KINDS.values())
ROSTERS = {side: Counter(f"hero_{i}" for i in range(5)) for side in ("2", "3")}


def payout(gold, count=1):
    return [(hero, gold) for _ in range(count) for hero in ROSTERS["2"]]


class IdentityTests(unittest.TestCase):
    def fixture(self):
        resource, units, teams = {}, {}, {"Radiant": [], "Dire": []}
        for slot in range(10):
            hero_id = tuple(summary.KINDS)[slot % 5]
            handle, raw_id = str(1000 + slot), 901 + 13 * slot
            resource[f"m_vecPlayerTeamData.{slot:04d}.m_hSelectedHero"] = handle
            resource[f"m_vecPlayerTeamData.{slot:04d}.m_nSelectedHeroID"] = str(hero_id)
            side = "2" if slot < 5 else "3"
            unit = ["0", side, summary.KINDS[hero_id], handle] + [""] * 8
            unit[11] = str(raw_id)
            units[handle] = unit
            teams["Radiant" if side == "2" else "Dire"].insert(0, {
                "player_id": raw_id, "slot": 4 - slot % 5,
                "values": (slot * 100 + 20, slot * 50, slot * 3, slot)})
        return {"teams": teams}, resource, units

    def test_scrambled_ledger_and_nonstandard_raw_ids_join_by_handle(self):
        sample, resource, units = self.fixture()
        heroes = summary.join_heroes(sample, resource, units)
        self.assertEqual(heroes[3]["values"][0], 320)
        self.assertEqual(heroes[3]["raw_id"], 940)
        self.assertEqual(heroes[3]["ledger_slot"], 1)

    def test_selected_handle_excludes_same_name_clone(self):
        sample, resource, units = self.fixture()
        units["clone"] = ["0", "2", "Sniper", "clone"] + [""] * 7 + ["901"]
        self.assertEqual(summary.join_heroes(sample, resource, units)[0]["hero_handle"], "1000")

    def test_duplicate_ledger_identity_is_rejected(self):
        sample, resource, units = self.fixture()
        sample["teams"]["Radiant"].append(dict(sample["teams"]["Radiant"][0]))
        with self.assertRaises(ValueError):
            summary.join_heroes(sample, resource, units)

    def test_wrong_selected_hero_or_side_is_rejected(self):
        sample, resource, units = self.fixture()
        units["1000"][1] = "3"
        with self.assertRaises(ValueError):
            summary.join_heroes(sample, resource, units)

    def test_lane_assignment_is_explicit_and_swap_changes_sign(self):
        sample, resource, units = self.fixture()
        heroes = summary.join_heroes(sample, resource, units)
        mapping = {slot: ("top", "mid", "bottom", "top", "bottom")[slot % 5] for slot in range(10)}
        a = summary.lane_totals(heroes, mapping, "2")
        b = summary.lane_totals(heroes, mapping, "3")
        self.assertEqual(a["top"]["net_worth_delta"], -1000)
        self.assertEqual(a["top"]["last_hits_delta"], -30)
        self.assertEqual(a["top"]["net_worth_delta"], -b["top"]["net_worth_delta"])
        del mapping[9]
        with self.assertRaises(ValueError):
            summary.lane_totals(heroes, mapping, "2")


class BountyTests(unittest.TestCase):
    def test_four_starting_runes_two_each_are_not_twenty_pickups(self):
        self.assertEqual(summary.bounty_interval({"2": [80] * 5, "3": [80] * 5}, payout(40, 4), ROSTERS),
                         {"2": [2, 2], "3": [2, 2]})

    def test_two_simultaneous_pickups_keep_both(self):
        self.assertEqual(summary.bounty_interval({"2": [134] * 5, "3": [0] * 5}, payout(67, 2), ROSTERS),
                         {"2": [2, 2], "3": [0, 0]})

    def test_multiple_denominations_remain_ambiguous(self):
        self.assertEqual(summary.bounty_interval({"2": [80] * 5, "3": [80] * 5}, payout(40, 2) + payout(80), ROSTERS),
                         {"2": [1, 2], "3": [1, 2]})

    def test_partial_payout_is_not_rounded(self):
        with self.assertRaises(ValueError):
            summary.bounty_interval({"2": [40] * 5, "3": [0] * 5}, payout(40)[:-1], ROSTERS)

    def test_nonuniform_gold_is_not_assumed_to_be_standard_bounty(self):
        with self.assertRaises(ValueError):
            summary.bounty_interval({"2": [80, 40, 40, 40, 40], "3": [0] * 5}, payout(40), ROSTERS)

    def test_ledger_conservation_and_recipient_names_are_required(self):
        for awards in (payout(49), [("not_a_player", 40)] * 5):
            with self.assertRaises(ValueError):
                summary.bounty_interval({"2": [40] * 5, "3": [0] * 5}, awards, ROSTERS)

    def test_exact_cutoff_excludes_later_pickup(self):
        frames = {0: {"2": [0] * 5, "3": [0] * 5}, 30: {"2": [40] * 5, "3": [0] * 5},
                  60: {"2": [40] * 5, "3": [49] * 5}}
        awards = [(15, hero, gold) for hero, gold in payout(40)] + [(45, hero, gold) for hero, gold in payout(49)]
        result = summary.bounty_counts(frames, awards, 0, 30, ROSTERS)
        self.assertEqual(result["counts"], {"2": [1, 1], "3": [0, 0]})
        self.assertEqual(result["status"], "confirmed")

    def test_missing_or_nonzero_baseline_is_not_zero_runes(self):
        for frames in ({30: {"2": [0] * 5, "3": [0] * 5}},
                       {0: {"2": [40] * 5, "3": [0] * 5}, 30: {"2": [40] * 5, "3": [0] * 5}}):
            with self.assertRaises(ValueError):
                summary.bounty_counts(frames, [], 0, 30, ROSTERS)


if __name__ == "__main__":
    unittest.main()
