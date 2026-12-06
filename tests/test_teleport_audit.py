import importlib.util,json,tempfile,unittest
from pathlib import Path

SCRIPT=Path(__file__).resolve().parents[1]/'scripts/audit-match-teleports.py'
spec=importlib.util.spec_from_file_location('teleport_audit',SCRIPT)
audit=importlib.util.module_from_spec(spec);spec.loader.exec_module(audit)

class FullReplayTeleportAudit(unittest.TestCase):
    def test_late_end_and_censored_start_keep_original_clock(self):
        with tempfile.TemporaryDirectory()as tmp:
            root=Path(tmp);cache=root/'analysis';pre=root/'preflight';cache.mkdir();pre.mkdir()
            def save(folder,name,data):(folder/name).write_text(json.dumps(data),encoding='utf8')
            save(pre,'replay-review.json',dict(horn=0,horn_time=0,roster_handles={'0':'10'}))
            save(pre,'entry-ready.json',dict(roster={'0':'npc_dota_hero_dragon_knight'}))
            save(cache,'parser-complete.json',dict(lastTick=18600,hornTick=0))
            def channel(t,kind):return '\t'.join(map(str,[t,kind,2,2,'npc_dota_hero_dragon_knight',
                'npc_dota_hero_dragon_knight','modifier_teleporting',0,'true']))
            events=[channel(3,'MODIFIER_REMOVE'),channel(90,'MODIFIER_ADD'),channel(93,'MODIFIER_REMOVE'),
                channel(601.2,'MODIFIER_ADD'),channel(604.2,'MODIFIER_REMOVE'),
                channel(619,'MODIFIER_ADD'),channel(619.3,'MODIFIER_ADD')]
            (cache/'actions.tsv').write_text('\n'.join(events)+'\n',encoding='utf8')
            snapshots=['\t'.join(map(str,[t*30,2,'DragonKnight',10,t,0,1000,1000]))for t in [0,89,94,600,605,618,620]]
            (cache/'units.tsv').write_text('\n'.join(snapshots)+'\n',encoding='utf8')
            channels,boundary=audit.audit(cache,pre)
            self.assertEqual([c['a']for c in channels],[90,601.2,619])
            self.assertTrue(channels[1]['channelEnded'])
            self.assertFalse(channels[1]['censored'])
            self.assertEqual(channels[2]['b'],620)
            self.assertEqual(channels[2]['duration'],1)
            self.assertTrue(channels[2]['censored'])
            self.assertFalse(channels[2]['channelEnded'])
            self.assertEqual(len(boundary['unmatchedEnds']),1)
            self.assertEqual(len(boundary['duplicateStarts']),1)
            self.assertEqual(boundary['duplicateStarts'][0]['originalStart'],619)

if __name__=='__main__':unittest.main()
