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
                standard=game.STANDARD, fullReview=True, unresolvedFaults=[],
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


if __name__ == "__main__":
    unittest.main()
