"""Run with python -B tests/test_calculate_midgame.py."""
from copy import deepcopy
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import calculate_midgame as game


def row(i, nw=2500):
    scores = dict(all=dict(values=[[20000+nw], [20000]], delta=[nw]))
    return dict(round=i, matchId=str(i), code="a"*40, clientBuild=7052,
                observedLanes={"0": "mid"}, settings={"lanes": {"0": "mid"}},
                standard=game.LEGACY, fullReview=True, unresolvedFaults=[],
                qualified=True, numericPass=nw >= 2500,
                periods=[dict(minute=m, scores=scores) for m in game.MINUTES])


class MidgameTests(unittest.TestCase):
    def setUp(self):
        self.rows = [row(i) for i in range(5)]

    def test_exact_threshold(self):
        self.assertTrue(game.evaluate_batch(self.rows)["stagePass"])

    def test_no_average_or_cherry_picking(self):
        self.rows[2] = row(2, 2499)
        self.rows += [row(5, 10000), row(6, 5000)]
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])
        self.assertTrue(game.evaluate_batch(self.rows + [row(7)])["stagePass"])

    def test_excluded(self):
        self.rows[3]["qualified"] = False
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])
        self.assertEqual(game.evaluate_batch(self.rows + [row(5)])["rounds"], [0, 1, 2, 4, 5])

    def test_full_review(self):
        self.rows[0]["fullReview"] = False
        result = game.evaluate_batch(self.rows)
        self.assertEqual(result["numericPasses"], 5)
        self.assertFalse(result["stagePass"])
        self.rows[0].update(fullReview=True, unresolvedFaults=["order conflict"])
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])

    def test_reject_mixed_or_missing(self):
        for key, value in [("code", "b"*40), ("clientBuild", 7053), ("settings", {}),
                           ("round", 9), ("matchId", "1"), ("observedLanes", {}),
                           ("numericPass", False), ("periods", []), ("qualified", None)]:
            with self.subTest(key=key):
                batch = deepcopy(self.rows)
                batch[2][key] = value
                with self.assertRaises(ValueError):
                    game.evaluate_batch(batch)

    def test_unpaired_and_late(self):
        for tick in (45010, 45030):
            ledger = [dict(team="2", tick=tick, seconds=tick/30, players=[])]
            if tick == 45030:
                ledger.append(dict(ledger[0], team="3"))
            with self.assertRaises(ValueError):
                game.cutoff(ledger, 0, 25, {})

    def test_first_paired(self):
        ledger = [dict(team=s, tick=t, seconds=t/30, players=[])
                  for t, s in [(45005, "2"), (45019, "3"), (45012, "2"), (45012, "3"), (45019, "2")]]
        self.assertEqual(game.cutoff(ledger, 0, 25, {})["tick"], 45012)


def current(i, nw=2500, opening=2500):
    r = row(i, nw)
    r["periods"] = [dict(minute=m, tick=m*1800, scores=row(i, opening if m==10 else nw)["periods"][0]["scores"])
                    for m in game.MINUTES]
    r.update(standard=game.STANDARD, batchStart=0, seriousFaults=[], pendingReview=[],
             towerEvidence=[dict(owner=3, handles=["94"], deaths=[[45000, "tower"]])])
    r.update(game.score(r))
    return r


class ConversionTests(unittest.TestCase):
    def setUp(self):
        self.rows = [current(i) for i in range(5)]

    def test_exact_limits_and_intersection(self):
        self.rows[4] = current(4, 2499, 1000)
        self.rows[3] = current(3, 3200, 3201)
        result = game.evaluate_batch(self.rows)
        self.assertTrue(result["stagePass"])
        self.assertEqual((result["numericPasses"], result["conversions"]), (4, 3))
        self.rows[2] = current(2, 3000, 4500)
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])
        self.rows[2] = current(2, 2499, 2000)
        self.rows[3] = current(3)
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])

    def test_missing_and_either(self):
        r = self.rows[0]
        self.assertIsNone(r["netAegis"])
        self.assertTrue(r["conversionPass"])
        del r["towerEvidence"]
        self.assertIsNone(game.score(r)["conversionPass"])
        r["aegisEvidence"] = dict(complete=True, source="review", fromTick=18000, throughTick=45000,
                                  pickups=[dict(id=1, kind="pickup", team=3, tick=18000),
                                           dict(id=2, kind="pickup", team=2, tick=45000)])
        self.assertTrue(game.score(r)["conversionPass"])
        r["aegisEvidence"]["pickups"][1]["kind"] = "roshan_kill"
        with self.assertRaises(ValueError):
            game.score(r)

    def test_no_sliding(self):
        self.rows[0]["qualified"] = False
        self.rows[0]["exclusion"] = "aborted"
        self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])
        self.rows.append(current(5))
        self.assertTrue(game.evaluate_batch(self.rows)["stagePass"])
        with self.assertRaises(ValueError):
            game.evaluate_batch(self.rows[1:])
        with self.assertRaises(ValueError):
            game.evaluate_batch(self.rows + [current(6)])

    def test_every_hero_every_game(self):
        for change in [dict(seriousFaults=["retreat"]), dict(fullReview=False),
                       dict(pendingReview=["tower"]), dict(unresolvedFaults=["script"])]:
            self.rows[4] = dict(current(4, 1), **change)
            self.assertFalse(game.evaluate_batch(self.rows)["stagePass"])

    def test_boundaries_and_duplicate(self):
        towers = [dict(owner=team, handles=[str(i)], deaths=[(t, "tower")])
                  for i, (t,team) in enumerate([(10,2),(11,3),(19,2),(20,3),(21,2)])]
        self.assertEqual(game.objectives(10,20,towers), (1,None,True))
        with self.assertRaises(ValueError):
            game.objectives(10,20,towers+towers)

    def test_denial_duplicate_and_missing_source(self):
        from tempfile import TemporaryDirectory
        with TemporaryDirectory() as folder:
            raw = Path(folder)
            units = "".join(f"{t}\t{s}\ttower\t{s}-{i}\t0\t0\t1800\t1800\n"
                            for t in (10,40,70) for s in (2,3) for i in range(11)
                            if not (s == 3 and t > 10 and i == 2))
            (raw/"units.tsv").write_text(units)
            (raw/"events.tsv").write_text("20\tDEATH\t0\t3\t3\ta\tnpc_dota_badguys_tower1_top\n"*2)
            meta = dict(complete=True, lastTick=70, events=2)
            evidence = game.tower_evidence(raw, meta, 11, 69)
            self.assertEqual(game.objectives(11,69,evidence)[0], 1)
            self.assertEqual(game.objectives(20,69,evidence)[0], 0)
            (raw/"events.tsv").write_text("")
            self.assertIsNone(game.tower_evidence(raw, meta, 11, 69))

    def test_no_mixing_or_stale_data(self):
        for change in [dict(matchId="0"),dict(code="other"),dict(clientBuild=77),dict(settings={}),
                       dict(observedLanes={}),dict(round=4),dict(qualified=None),dict(G10=0),
                       dict(conversionPass=False),dict(qualified=False)]:
            self.rows[1] = dict(current(1), **change)
            with self.assertRaises(ValueError):
                game.evaluate_batch(self.rows)


if __name__ == "__main__":
    unittest.main()
