"""Postgame diagnostics only. Run python -B tests/test_review_midgame.py."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
import review_midgame as m


class IndependentReview(unittest.TestCase):
    def test_net_and_segments(self):
        ticks = [18005,27005,36005,45005]
        ledger = []
        for j,t in enumerate(ticks):
            for side in (2,3):
                unit = {"m_i"+k:(1+j*j if side==2 else 1) for k in m.FIELDS}
                ledger.append(dict(tick=t,seconds=t/30,team=side,players=[unit]*5))
        series,bounds=m.net_series(ledger)
        self.assertEqual(bounds,ticks)
        z=m.segments(series,bounds)
        self.assertEqual([v["NetWorth"] for v in z.values()],[5,15,25,45])
        first=dict(round=1,code="a",batchStart=1,settingsHash="s",build=1,segments=z)
        self.assertEqual(m.medians([first,dict(first,round=2)]),z)
        with self.assertRaises(ValueError):
            m.medians([first,dict(first,round=2,build=2)])

    def test_strict_drawdown_and_clock(self):
        self.assertEqual(m.declines({0:[4000],1800:[1500]}),[])
        self.assertEqual(m.declines({0:[4000],1801:[0]}),[])
        flags=m.declines({0:[4000],30:[1400],1800:[500],1830:[4200]})
        self.assertEqual(len(flags),1)
        self.assertEqual(flags[0]["loss"],3500)

    def test_control_and_deaths_merge(self):
        flags=m.triggers({},[0,10000],[(10,1),(40,2),(910,4)],
                         {(70,"enemy","stun"):{0,1,2}},[],[(7,40)],[])
        self.assertEqual(len(m.group_flags(flags)),1)
        self.assertEqual({f["kind"] for f in flags},{"areaControl","threeDeaths","deepWithoutCarry"})

    def test_casualties_delayed_after_control(self):
        flags = [dict(kind="areaControl",start=120,end=120),
                 dict(kind="threeDeaths",start=321,end=620),
                 dict(kind="threeDeaths",start=950,end=1060)]
        self.assertEqual(len(m.group_flags(flags)),2)

    def test_objectives_and_missing_time(self):
        def detect(until,towers=[],pickups=[]):
            return [f["kind"] for f in m.triggers({},[0,until],[(5,6),(15,8)],{},towers,[],pickups)]
        self.assertEqual(detect(1815),["checkConversion"])
        self.assertEqual(detect(1814),["conversionCensored"])
        self.assertEqual(detect(2000,[(1815,3)]),[])
        self.assertEqual(detect(2000,[],[(30,2)]),[])
        self.assertEqual(detect(2000,[(1816,3)]),["checkConversion"])


if __name__=="__main__":
    unittest.main()
