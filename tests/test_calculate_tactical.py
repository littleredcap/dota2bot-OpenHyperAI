"""Offline boundary and scoring tests for 20-40 minute trials."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import calculate_tactical as game


def event(t, kind="fight", outcome="effective"):
    return dict(seconds=t, choice=kind, outcome=outcome, evidence="reviewed window")


def batch():
    rows = [dict(round=i, matchId=str(i), batchStart=1, qualified=True, code="a",
                 standard=game.STANDARD, observedLanes={}, settings={"lanes": {}},
                 clientBuild=7052, endSeconds=2400, endReason="clock", fullReview=True,
                 systemicFaults=[], severeObjectiveLosses=[], pendingReview=[], unresolvedFaults=[], decisions=[])
            for i in range(1, 4)]
    for i in range(4):
        for kind in ("withdraw" if i==1 else "fight", "convert", "trade"):
            rows[i % 3]["decisions"].append(event(1200+i*100, kind,
                                             "effective" if i<3 else "reasonableFailure"))
    return rows


class TacticalScore(unittest.TestCase):
    def test_minimum(self):
        x = game.evaluate_batch(batch())
        self.assertTrue(x["stagePass"])
        self.assertEqual(x["categories"]["contact"]["rate"], .75)

    def test_exposure(self):
        r = batch()
        r[1]["decisions"][0]["choice"] = "fight"
        self.assertFalse(game.evaluate_batch(r)["stagePass"])
        r = batch()
        r[0]["decisions"] += r[1]["decisions"] + r[2]["decisions"]
        r[1]["decisions"], r[2]["decisions"] = [], []
        self.assertFalse(game.evaluate_batch(r)["stagePass"])

    def test_no_gaming_denominator(self):
        r = batch()
        r[1]["decisions"].extend([event(2380,"convert","unknown"), event(2270,"trade","unavailable")])
        self.assertTrue(game.evaluate_batch(r)["stagePass"])
        r[1]["decisions"].append(event(2240,"trade","error"))
        self.assertFalse(game.evaluate_batch(r)["stagePass"])

    def test_review(self):
        for key in ("systemicFaults","pendingReview","unresolvedFaults"):
            r = batch()
            r[1][key] = ["check"]
            self.assertFalse(game.evaluate_batch(r)["stagePass"])
        self.assertFalse(game.evaluate_batch(batch()[:2])["stagePass"])

    def test_repeated_objective_failure(self):
        r = batch()
        for row in r[:2]:
            row["severeObjectiveLosses"] = ["same lost tower mechanism"]
        self.assertFalse(game.evaluate_batch(r)["stagePass"])

    def test_mixed(self):
        for key in ("round","code","matchId","settings","clientBuild","standard"):
            r = batch()
            r[1][key] = "1" if key=="matchId" else "other"
            with self.assertRaises(ValueError):
                game.evaluate_batch(r)

    def test_time_and_duplicate(self):
        for bad in (event(1200,"withdraw"),event(1199),event(2401),event(2341,"convert")):
            r = batch()
            r[0]["decisions"].append(bad)
            with self.assertRaises(ValueError):
                game.evaluate_batch(r)

    def test_natural_end(self):
        cutoff = dict(target=2402, ended=True, sourceTVComplete=True,
                      state="already-ended", gameSeconds=2141)
        fort = ["64000","DEATH","","","","","npc_dota_badguys_fort"]
        self.assertEqual(game.boundary([fort], 100, 64100, cutoff)[0],64000)
        with self.assertRaises(ValueError):
            game.boundary([],100,64100,cutoff)
        r = batch()
        r[1].update(endReason="postgame",endSeconds=2138)
        self.assertTrue(game.evaluate_batch(r)["stagePass"])

    def test_late_disconnect(self):
        attempt = dict(target=2402, state="input-preparation-failed", error="window unavailable",
                       ended=False, reason="game-cutoff", gameSeconds=2402.2)
        late = dict(target=2402, ended=True, sourceTVComplete=True, state="late-disconnect",
                    gameSeconds=2656, reason="cutoff-input-failed", cutoffAttempt=attempt)
        self.assertEqual(game.boundary([],100,79800,late),(None,"clock"))
        for bad in ({},dict(attempt,gameSeconds=2530),dict(attempt,target=2700),dict(attempt,error="")):
            with self.assertRaises(ValueError):
                game.boundary([],100,79800,dict(late,cutoffAttempt=bad))
        with self.assertRaises(ValueError):
            game.boundary([],100,72099,late)

    def test_post_cutoff_tower_does_not_hide_censored_exchange(self):
        import review_midgame
        flags = review_midgame.triggers({}, [0,72000], [(71000,5),(71300,6)],
                                        {}, [(72100,3)], [], [])
        self.assertEqual([f["kind"] for f in flags], ["conversionCensored"])

    def test_cutoff(self):
        cutoff = dict(target=2402, ended=True, sourceTVComplete=True, state="user-disconnected",
                      reason="game-cutoff", gameSeconds=2402)
        self.assertEqual(game.boundary([],100,72198,cutoff),(None,"clock"))
        with self.assertRaises(ValueError):
            game.boundary([],100,72099,cutoff)


if __name__ == "__main__":
    unittest.main()
