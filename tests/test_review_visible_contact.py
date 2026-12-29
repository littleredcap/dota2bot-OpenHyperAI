import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from review_visible_contact import NAMES, SLOTS, audit, candidate


class Screen(unittest.TestCase):
    def setUp(self):
        self.frame = {i: (3000, 4000, 1000, 'true') for i in range(10)}
        for i in (3, 4):
            self.frame[i] = (-4000, -3000, 1500, 'true')

    def test_reinforcement(self):
        self.assertEqual(candidate(self.frame, 1)['visible'], [5,6,7,8,9])
        self.frame[3] = (3000, 1600, 1400, 'true')
        self.assertIsNone(candidate(self.frame, 1))

    def test_hidden_dead_and_distant(self):
        for record in [(3000,4000,10,'false'), (3000,4000,10,'unknown'),
                       (3000,4000,0,'true'), (3000,5601,10,'true')]:
            self.frame[5] = record
            self.assertIsNone(candidate(self.frame, 2))
        del self.frame[5]
        self.assertIsNone(candidate(self.frame, 2))

    def test_defense(self):
        for i in range(10):
            self.frame[i] = (-3200, -3300, 500, 'true' if i != 9 else 'unknown')
        self.frame[3] = self.frame[4] = (0, 0, 0, 'false')
        self.frame[9] = (-3200, -3300, 500, 'true')
        self.assertIsNone(candidate(self.frame, 2))

    def test_frame_alignment_and_actual_trace_independent(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            q = root/'trial'
            vis = q/'midvis'
            vis.mkdir(parents=True)
            detail = root/'review-r526-42-analysis'
            detail.mkdir()
            (detail/'hero-details.tsv').write_text(''.join(
                f'1\t{2+i//5}\t{NAMES[i%5]}\t{i}\textra\n' for i in range(10)))
            lines = ['tick\tseconds\thandle\tteam\tclass\thp\tx\ty\trad_visible\n']
            for seconds in (1200,1201,1202):
                for i,(x,y,hp,mask) in self.frame.items():
                    if i == 1 and seconds == 1202:
                        x -= 300
                    lines.append(f'{seconds*30+5}\t{seconds}\t{i}\t{2+i//5}\tCDOTA_Unit_Hero_{NAMES[i%5]}\t{hp}\t{x}\t{y}\t{mask}\n')
            lines.append('36005\t1200\t99\t3\tCDOTA_Unit_Hero_Sniper\t1200\t3000\t4000\ttrue\n')
            (vis/'visibility.tsv').write_text(''.join(lines))
            (vis/'complete.json').write_text(json.dumps(dict(complete=True,hornTick=5,rows=31)))
            info = dict(matchId='42', code='foo')
            files = {'plan': dict(**info, heroes=['npc_dota_hero_'+n for n in SLOTS]),
                     'midgame': dict(**info, round=526,horn=5,endSeconds=1203),
                     'entry-ready': {'scripts':dict(radiant=['1'],dire=['1627071163'])},
                     'review-support':{'modeAction':[[1200.2,1,2,'4',''],[1200.5,1,2,'4',''],
                                                     [1200.9,2,2,'4',''],[1201,1,17,'4','']]},
                     'rotation':dict(deaths=[[1202,2],[1204,3]],buildings=[]),
                     'safety-traces':[dict(t=1201,hero='npc_dota_hero_dragon_knight',
                                      event='retreat-move-submitted',tradeExit='visible-overmatch',
                                      pos='3000,4000',dest='2400,4000')]}
            for key, obj in files.items():
                (q/(key+'.json')).write_text(json.dumps(obj))
            data = audit(q)
            self.assertEqual(len(data['windows']), 1)
            self.assertEqual(len(data['windows'][0]['observations']), 1)
            self.assertEqual(data['windows'][0]['deaths20'], [[1202,2]])
            self.assertEqual(data['trace'][0]['progress'], [[1202,300,1000]])


if __name__ == '__main__':
    unittest.main()
