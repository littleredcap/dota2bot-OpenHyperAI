"""Checks for the exploratory carry comparison. Does not invoke Dota."""
import unittest
from review_crossover_contacts import RATE, sample, summarize


class ContactTest(unittest.TestCase):
    def setUp(self):
        self.at = 710 * RATE
        self.actors = {f"{side}.{role}": {"name": role} for side in ("tdx", "xy")
                       for role in ("mid", "shaman", "carry", "warlock", "offlane")}
        self.game = dict(formal=False, actors=self.actors, round=519, matchId="test", code="v1", horn=0,
                         endTick=2400*RATE, replaySha256="demo", lives=dict(deaths=[]),
                         teams={"2": dict(side="tdx"), "3": dict(side="xy")}, ticks={"25": 1500*RATE})
        self.proof = dict(matchId="test", replaySha256="demo", modes={})
        self.opps = dict(matchId="test", code="v1", rows=[])
        self.combat = dict(heroDamage=[], structureHits=[], objectiveDeaths=[])
        self.frames = {k: [[t*RATE, 3000 if k=="xy.carry" else 100, 0, 100] for t in range(695, 821)]
                       for k in self.actors}
        for t in [710, 711, 720, 730, 750]:
            self.combat["heroDamage"].extend([[t*RATE, "xy.mid", "tdx.shaman", 3, "", "mid"],
                                               [t*RATE+6, "tdx.mid", "xy.shaman", 7, "", "mid"]])

    def result(self):
        return summarize(self.game, self.frames, self.combat, self.proof, self.opps)["windows"]

    def test_disjoint_and_mirrored(self):
        rows = self.result()
        self.assertEqual([r["second"] for r in rows], [710, 750])
        self.assertTrue(rows[0]["xy"]["remote"])
        self.assertFalse(rows[0]["tdx"]["remote"])
        self.assertIsNone(rows[0]["tdx"]["modes"])

    def test_missing_and_dead_are_not_remote(self):
        self.frames["xy.carry"][13][3] = 0
        self.frames["tdx.carry"].clear()
        row = self.result()[0]
        self.assertFalse(row["xy"]["remote"])
        self.assertIsNone(row["tdx"]["distance"])
        self.assertIsNone(sample(self.frames["xy.mid"], 821*RATE))

    def test_disjoint_fights_and_summons(self):
        for f in self.frames["tdx.mid"]:
            f[1] = 9000
        self.assertFalse(self.result())
        self.setUp()
        for event in self.combat["heroDamage"][::2]:
            event[-1] = "ward"
        self.assertFalse(self.result())

    def test_delayed_arrival_and_exchange(self):
        for f in self.frames["xy.carry"]:
            if f[0] > self.at+RATE*5:
                f[1] = 0
        self.combat["heroDamage"].append([self.at+RATE*7,"xy.carry","tdx.mid",20,"","carry"])
        self.combat["objectiveDeaths"].append([self.at+RATE*60,"","npc_dota_goodguys_tower1_top"])
        self.game["lives"]["deaths"].append(dict(actor="tdx.mid", tick=self.at+20*RATE))
        self.opps["rows"].append(dict(tick=self.at+1, killer="xy.carry", category="carry"))
        r = self.result()[0]
        self.assertTrue(r["xy"]["remote"])
        self.assertEqual(r["xy"]["firstNearbyFrame"], 6)
        self.assertEqual(r["xy"]["firstContact"], 7)
        self.assertEqual(r["xy"]["localDamage"], 20)
        self.assertEqual(r["xy"]["exchange60"]["laneKills"], 1)
        self.assertTrue(r["tdx"]["exchange60"]["towers"][0][-1])
        self.assertEqual(r["tdx"]["trueDeaths"], 1)

    def test_truncated_outcome_and_formal_exclusion(self):
        self.game["endTick"] = self.at+RATE*26
        self.assertIsNone(self.result()[0]["xy"]["exchange60"])
        self.game["formal"] = True
        with self.assertRaises(ValueError):
            self.result()


if __name__ == "__main__":
    unittest.main()
