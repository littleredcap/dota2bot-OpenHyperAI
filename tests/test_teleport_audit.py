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

    def test_dead_or_missing_anchors_cannot_prove_teleport_movement(self):
        for beforeHp,afterHp,expected in [(0,840,'dead-before'),(840,0,'dead-after'),(840,840,'alive-snapshot-pair')]:
            with self.subTest(expected=expected), tempfile.TemporaryDirectory()as tmp:
                root=Path(tmp);cache=root/'analysis';pre=root/'preflight';cache.mkdir();pre.mkdir()
                def save(folder,name,data):(folder/name).write_text(json.dumps(data),encoding='utf8')
                save(pre,'replay-review.json',dict(horn=0,horn_time=0,roster_handles={'2':'10'}))
                save(pre,'entry-ready.json',dict(roster={'2':'npc_dota_hero_skeleton_king'}))
                save(cache,'parser-complete.json',dict(lastTick=8100,hornTick=0))
                def channel(t,kind):return '\t'.join(map(str,[t,kind,2,2,'npc_dota_hero_skeleton_king',
                    'npc_dota_hero_skeleton_king','modifier_teleporting',0,'true']))
                (cache/'actions.tsv').write_text(channel(264.2,'MODIFIER_ADD')+'\n'+channel(267.2,'MODIFIER_REMOVE')+'\n',encoding='utf8')
                (cache/'units.tsv').write_text('\n'.join('\t'.join(map(str,[round(t*30),2,'SkeletonKing',10,x,0,hp,840]))
                    for t,x,hp in [(263.4,3296,beforeHp),(268.4,4860,afterHp)])+'\n',encoding='utf8')
                channels,_=audit.audit(cache,pre);c=channels[0]
                self.assertEqual(c['positionEvidence'],expected)
                self.assertEqual(c['snapshotDisplacement'],1564)
                self.assertEqual(c['observedDisplacement'],1564 if expected=='alive-snapshot-pair' else None)
                self.assertEqual(c['before']['hp'],beforeHp)
                self.assertTrue(c['channelEnded'])
                (cache/'units.tsv').write_text('',encoding='utf8')
                c=audit.audit(cache,pre)[0][0]
                self.assertEqual(c['positionEvidence'],'missing-before')
                self.assertIsNone(c['observedDisplacement'])
                self.assertIsNone(c['snapshotDisplacement'])

if __name__=='__main__':unittest.main()
