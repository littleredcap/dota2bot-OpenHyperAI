"""Independent diagnosis must never rewrite a scored opportunity."""
import copy
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import review_tactical_intervals as diag
import calculate_tactical as official


class IntervalReview(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base = ROOT / "docs/evidence"
        cls.game = diag.read(cls.base / "xingyi-r511-midgame.json")
        cls.notes = diag.read(cls.base / "xingyi-r511-intervals.json")

    def test_real_fixture(self):
        before = copy.deepcopy(self.game)
        result = diag.report([self.game], self.base)
        self.assertEqual(self.game, before)
        self.assertEqual(official.evaluate_batch([self.game]), self.game["batch"])
        self.assertNotIn("stagePass", result)
        self.assertEqual(result["medians"]["20-25"]["NetWorth"], -6069)
        self.assertEqual(result["counts"]["20-25"]["withdraw"],
                         dict(eligible=5, effective=0, error=3, reasonableFailure=2,
                              unknown=0, unavailable=0))
        self.assertEqual(result["counts"]["20-25"]["fight"]["effective"], 1)
        self.assertEqual(result["counts"]["20-25"]["fight"]["eligible"], 3)
        self.assertEqual(result["counts"]["20-25"]["resource"]["unavailable"], 1)
        self.assertEqual(result["counts"]["15-20"]["withdraw"]["unknown"], 2)
        formal = [r for r in result["records"][0]["rows"] if r["source"] == "formal"]
        self.assertEqual([(r["seconds"],r["outcome"]) for r in formal],
                         [(r["seconds"],r["outcome"]) for r in self.game["decisions"]
                          if r["seconds"] < 1500])
        self.assertEqual(next(r for r in formal if r["seconds"]==1460)["deaths20"], [3,1])
        self.assertEqual(next(r for r in formal if r["seconds"]==1255)["creep60"], 563)
        self.assertEqual(diag.markdown(result),
                         (ROOT / "docs/BOT_MATCH_TACTICS_R511.md").read_text(encoding="utf8"))

    def test_boundaries(self):
        self.assertEqual([diag.interval(t) for t in (600, 900, 1200)], list(diag.SEGMENTS))
        for t in (599.9, 1500):
            with self.assertRaises(ValueError):
                diag.interval(t)
        row = {"seconds": 1470}
        short = dict(self.game, endSeconds=1480)
        self.assertEqual(diag.context(short, row, []),
                         dict(towers60=None, deaths20=None, creep60=None))

    def test_reject_relabel_and_duplicates(self):
        event = self.notes["observations"][0]
        for fake in (event, dict(event, seconds=1200), dict(event, evidence="")):
            notes = dict(self.notes, observations=self.notes["observations"]+[fake])
            with self.assertRaises(ValueError):
                diag.decisions(self.game, notes)
        with self.assertRaises(ValueError):
            diag.decisions(self.game, dict(self.notes, matchId="another"))

    def test_absent_review(self):
        import tempfile
        with tempfile.TemporaryDirectory() as folder:
            result = diag.report([self.game], Path(folder))
        self.assertEqual(result["missing"], [511])
        self.assertEqual(result["records"], [])
        self.assertIsNone(result["medians"]["10-15"]["NetWorth"])

    def test_unscored(self):
        c = diag.counts([dict(segment="10-15",dimension="team",outcome=o)
                         for o in diag.RESULTS])["10-15"]["team"]
        self.assertEqual(c["eligible"], 3)
        self.assertEqual(c["effective"], 1)
        self.assertEqual(c["unknown"], 1)
        self.assertEqual(c["unavailable"], 1)
