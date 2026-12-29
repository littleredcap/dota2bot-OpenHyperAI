"""Production CLI counterexamples: corpses and filtered detail events."""
import csv
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parent.parent


class IdleAuditTests(unittest.TestCase):
    def setUp(self):
        (ROOT/'temp_build').mkdir(exist_ok=True)
        self.temporary=tempfile.TemporaryDirectory(prefix='idle-audit-',dir=ROOT/'temp_build')
        self.folder=Path(self.temporary.name)
        self.addCleanup(self.cleanup)
        meta=dict(complete=True,hornTick=300,hornTimestamp=10.0,lastTick=660)
        (self.folder/'parser-complete.json').write_text(json.dumps(meta),encoding='utf8')
        self.write('state.tsv',[[300,'CDOTA_PlayerResource',1,1,'true',
            'm_vecPlayerTeamData.0000.m_hSelectedHero=100',
            'm_vecPlayerTeamData.0005.m_hSelectedHero=200',
            'm_vecPlayerTeamData.0006.m_hSelectedHero=201']])
        units=[]
        for tick in range(300,661,30):
            def unit(team,kind,handle,x,hp,reach=600):
                return [tick,team,kind,handle,x,0,hp,1000,128,0,reach,0,0,300,'']
            units.extend([unit(2,'Warlock',100,0,1000),
                unit(3,'wave',300,100,0),unit(3,'wave',301,900,550),
                unit(4,'camp',400,50,0),unit(4,'camp',401,1200,600),unit(2,'camp',402,25,1000),
                unit(3,'Sniper',200,100,0),unit(3,'DragonKnight',201,1500,1000)])
        self.write('units.tsv',units)
        self.actions=[['10.0','GAME_STATE',0,0,'dota_unknown','dota_unknown','dota_unknown',5,'false',300,'0.0']]
        self.write('actions.tsv',self.actions)
        self.write('events.tsv',[])

    def cleanup(self):
        assert self.folder.resolve().is_relative_to((ROOT/'temp_build').resolve())
        self.temporary.cleanup()

    def write(self,name,rows):
        with (self.folder/name).open('w',encoding='utf8',newline='') as stream:
            csv.writer(stream,delimiter='\t',lineterminator='\n').writerows(rows)

    def run_audit(self,*options):
        output=self.folder/'result.json'
        run=subprocess.run([sys.executable,'-B','-X','utf8',str(ROOT/'scripts/audit-match-idle.py'),
            str(self.folder),'--output',str(output),*options],capture_output=True,text=True,encoding='utf8')
        self.assertEqual(run.returncode,0,run.stderr)
        return json.loads(output.read_text(encoding='utf8'))

    def test_dead_resources_and_heroes_do_not_create_opportunities(self):
        result=self.run_audit()
        self.assertEqual(len(result['strict']),1)
        candidate=result['strict'][0]
        self.assertEqual((candidate['wave'],candidate['camp'],candidate['foe']),(900,1200,1500))
        self.assertEqual(candidate['usable'],0)
        self.assertEqual(candidate['category'],'原地等待／无近目标')

    def test_full_actions_survive_filtered_extended_events(self):
        self.actions.append(['14.0','ABILITY',2,3,'npc_dota_hero_warlock',
            'npc_dota_creep_badguys_melee','warlock_fatal_bonds',0,'true',0,0])
        self.write('actions.tsv',self.actions)
        result=self.run_audit()
        candidate=result['strict'][0]
        self.assertIn('warlock_fatal_bonds',candidate['uncertain'])
        self.assertEqual(candidate['category'],'疑似施法，归属不明')
        self.assertEqual(result['provenance']['missingDetailRows'],2)

    def test_dire_carry_and_side_dependent_pressure(self):
        path=self.folder/'units.tsv'
        path.write_text(path.read_text(encoding='utf8').replace('DragonKnight','Juggernaut'),encoding='utf8')
        candidate,=self.run_audit('--team','3')['strict']
        self.assertEqual(candidate['hero'],'剑圣')
        self.assertEqual((candidate['foe'],candidate['wave'],candidate['camp']),(1500,10000,300))

    def test_postgame_motionless_tail_excluded(self):
        self.assertEqual(self.run_audit('--end-tick','540')['strict'],[])

    def test_existing_evidence_is_preserved(self):
        self.run_audit()
        output=self.folder/'result.json'
        original=output.read_bytes()
        run=subprocess.run([sys.executable,'-B',str(ROOT/'scripts/audit-match-idle.py'),
            str(self.folder),'--output',str(output)],capture_output=True)
        self.assertNotEqual(run.returncode,0)
        self.assertEqual(output.read_bytes(),original)

    def test_incomplete_export_is_not_scored(self):
        meta=json.loads((self.folder/'parser-complete.json').read_text())
        meta['complete']=False
        (self.folder/'parser-complete.json').write_text(json.dumps(meta),encoding='utf8')
        output=self.folder/'result.json'
        run=subprocess.run([sys.executable,'-B',str(ROOT/'scripts/audit-match-idle.py'),
            str(self.folder),'--output',str(output)],capture_output=True)
        self.assertNotEqual(run.returncode,0)
        self.assertFalse(output.exists())

    def test_unsupported_lineup_is_not_silently_empty(self):
        path=self.folder/'units.tsv'
        path.write_text(path.read_text(encoding='utf8').replace('Warlock','Axe'),encoding='utf8')
        output=self.folder/'result.json'
        run=subprocess.run([sys.executable,'-B',str(ROOT/'scripts/audit-match-idle.py'),
            str(self.folder),'--output',str(output)],capture_output=True)
        self.assertNotEqual(run.returncode,0)
        self.assertFalse(output.exists())


if __name__=='__main__':
    unittest.main()
