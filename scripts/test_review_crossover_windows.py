"""Crossover-only context must follow script identity and censored windows."""
import unittest

import review_crossover as cross
import review_crossover_windows as windows
from test_review_crossover import fixture


class Windows(unittest.TestCase):
    def test_all_lineups(self):
        for index in range(1, 7):
            xy = cross.ORDER[index][1]
            a, b = [42 if pick == "A" else 8 for pick in cross.ORDER[index][0]]
            args = fixture(index, xy, a, b)
            actors = cross.identities(*args)
            rows = {k: dict.fromkeys(cross.STATS, int(v["team"])) for k, v in actors.items()}
            pr = {k: dict.fromkeys(("Kills", "Deaths", "Assists", "BountyRunes", "WaterRunes",
                                   "PowerRunes"), int(v["team"])) for k, v in actors.items()}
            pr['xy.carry']['WaterRunes'] = None
            hit = {"2": 100, "3": 200}
            periods = [dict(team_totals=hit, damage=dict.fromkeys(("top", "mid", "bottom"), hit))]
            game = dict(teams=cross.layout(index), actors=actors, ticks={"5": 9000},
                        playerResources={"9000": pr}, snapshots={"5": rows},
                        damage=dict(periods=periods))
            result = windows.grouped(game, 5)
            sign = 1 if xy == "3" else -1
            for lane, size in (("top", 2), ("mid", 1), ("bottom", 2), ("all", 5)):
                diff = result[lane]["delta"]
                self.assertEqual(diff['NetWorth'], sign*size)
                self.assertEqual(diff['BountyRunes'], sign*size)
                self.assertEqual(diff['damage'], sign*100)
            self.assertIsNone(result["all"]["delta"]["WaterRunes"])

    def test_events_follow_script_and_stop(self):
        fields = ["m_i"+name for name in windows.FIELDS]
        ledgers = [dict(tick=t, team=team, players=[dict.fromkeys(fields, t*int(team))]*5)
                   for team in ("3", "2") for t in (18000, 19800, 19860)]
        meta = dict(round=515, matchId="sample", code="example", replaySha256="fixture", crossoverIndex=2)
        game = dict(meta, formal=False, horn=0, endTick=19800, ticks={}, teams=cross.layout(2),
                    lives=dict(deaths=[dict(actor="xy.carry", tick=t) for t in (18000, 18600, 18601)]))
        notes = dict(meta, observations=[dict(seconds=t, choice="withdraw", outcome="unknown",
                                              evidence="Example") for t in (600, 659)])
        towers = [[19800, "hero", "npc_dota_badguys_tower2_top"]]
        one, two = windows.review(game, ledgers, towers, notes)["decisions"]
        self.assertEqual(one["deaths20"], {"xy": 1, "tdx": 0})
        self.assertEqual(one["towers60"][0]["lostBy"], "xy")
        self.assertEqual(one["change60"]["NetWorth"], 9000)
        for key in ("deaths20", "towers60", "change60"):
            self.assertIsNone(two[key])
        with self.assertRaises(ValueError):
            windows.review(game, ledgers, towers, dict(notes, matchId="different"))


if __name__ == "__main__":
    unittest.main()
