"""Regression fixtures for source-lane gold, including receipt/source disagreement."""
import csv
import importlib.util
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("side_gold", Path(__file__).parents[1] / "scripts/report-side15-gold.py")
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)
HORN = 1000


def event(tick, typ, side="0", victim="0", source="dota_unknown", target="dota_unknown", amount=0,
          x="", y="", reason="0", owner="dota_unknown"):
    row = [str(tick), typ, str((tick-HORN)/30), side, victim, source, target, "dota_unknown", str(amount), "0",
           str(x), str(y), "[]", "false", "false", reason, "0", owner]
    return row


def unit(tick, side, cls, uid, x, y, hp=550, maximum=550):
    return list(map(str, [tick, side, cls, uid, x, y, hp, maximum, 0, 0, 600]))


class SourceGold(unittest.TestCase):
    def held_wave(self):
        # R190 restored export sees an active, stationary full-health creep
        # before the horn. Its first movement is still in the real spawn window.
        return [(t,-6608,-4064,300,300) for t in range(700,1001,30)] + [
            (1020,-6720,-4203,300,300),(1050,-6695,-3994,300,300),(1080,-6673,-3675,300,300)]

    def test_precreated_stationary_wave_uses_first_observed_release(self):
        proof=M.source_wave('2',self.held_wave(),HORN)
        self.assertEqual(proof['lane'],'top')
        self.assertEqual(proof['launch'][0][0],1020)
        self.assertEqual(proof['held_origin'],[700,-6608,-4064,300,300])

    def test_held_wave_cannot_hide_damage_or_a_sampling_gap(self):
        for change in ('damage','gap'):
            seq=self.held_wave()
            if change=='damage':seq[3]=(790,-6608,-4064,299,300)
            else:del seq[3]
            self.assertEqual(M.source_wave('2',seq,HORN)['lane'],'unknown')

    def test_held_wave_released_outside_spawn_window_stays_unknown(self):
        seq=self.held_wave();seq[-3:]=[(t+120,x,y,hp,maximum)for t,x,y,hp,maximum in seq[-3:]]
        self.assertEqual(M.source_wave('2',seq,HORN)['lane'],'unknown')

    def test_a_moving_or_late_seen_creep_cannot_borrow_a_later_release(self):
        seq=self.held_wave();seq[1]=(730,-6600,-4050,300,300)
        self.assertEqual(M.source_wave('2',seq,HORN)['lane'],'unknown')
        self.assertEqual(M.source_wave('2',self.held_wave()[-3:],HORN)['lane'],'top')

    def test_held_wave_cannot_jump_into_another_launch_route(self):
        seq=self.held_wave();seq[-3:]=[(1020,-3500,-6150,300,300),
            (1050,-3100,-6150,300,300),(1080,-2700,-6150,300,300)]
        self.assertEqual(M.source_wave('2',seq,HORN)['lane'],'unknown')

    def run_fixture(self, *, waves=None, deaths=None, receipts=None, mirror_near=False, broken=False,
                    late_birth=False, delayed_receipt=False, missing_coordinate=False, evidence=False, held_birth=False):
        if waves is None: waves = [("a", "bottom", 550)]
        if deaths is None: deaths = [("melee", "npc_dota_hero_dragon_knight", "npc_dota_hero_dragon_knight")]
        if receipts is None: receipts = [("dragon_knight", 35)]
        rows = []
        for uid, route, maximum in waves:
            points = {"bottom": [(-3500,-6150),(-3100,-6150),(-2700,-6150)],
                      "top": [(-6600,-4000),(-6600,-3700),(-6600,-3400)],
                      "mid": [(-4800,-4300),(-4550,-4050),(-4300,-3800)]}[route]
            if held_birth:
                assert route == 'bottom'
                rows.extend(unit(tick,'2','wave',uid,-3600,-6150,maximum,maximum)for tick in range(700,1001,30))
            for tick, (x,y) in zip((1110,1140,1170) if late_birth else (1020,1050,1080), points):
                rows.append(unit(tick,"2","wave",uid,x,y,maximum,maximum))
            rows.append(unit(1290,"2","wave",uid,6636,-2390,20,maximum))
        # Both surrounding snapshots exist even when their wave set is empty.
        after = 1360 if broken else 1320
        for tick in (1290,after):
            for hero in ("DragonKnight","ShadowShaman","SkeletonKing","Warlock"):
                rows.append(unit(tick,"3",hero,"3"+hero,6612,-2205))
                rows.append(unit(tick,"2",hero,"2"+hero,6612 if mirror_near else -6000,-2205 if mirror_near else 5000))
        ev = [event(1300,"DEATH","3","2",direct,"npc_dota_creep_goodguys_"+kind,35,owner=owner)
              for kind,direct,owner in deaths]
        ev += [event(1304 if delayed_receipt else 1300,"GOLD",target="npc_dota_hero_"+hero,amount=amount,
                     x="" if missing_coordinate else 6612,y="" if missing_coordinate else -2205,reason="13")
               for hero,amount in receipts]
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            for name, contents in (("units.tsv",rows),("events.tsv",ev),("actions.tsv",[["0","GAME_STATE","0","0","-","-","-","5","false",str(HORN),"0"]])):
                with (p/name).open("w",newline="",encoding="utf-8") as out:csv.writer(out,delimiter="\t").writerows(contents)
            result=M.run(p,evidence_path=p/'audit.json' if evidence else None)
            if evidence:
                import json
                return result,json.loads((p/'audit.json').read_text(encoding='utf-8'))
            return result

    def test_recipient_outside_lane_keeps_spawn_source(self):
        result=self.run_fixture()
        self.assertEqual(result["ordinary_receipt_location"]["0/3/other"],35)
        self.assertEqual(result["source_lane_income"]["0/3/bottom"],35)
        self.assertEqual(result["source_lane_unknown"].get("0/3",0),0)

    def test_precreated_release_keeps_exact_death_and_receipt_ledger(self):
        result=self.run_fixture(held_birth=True)
        self.assertEqual(result['source_lane_income'],{'0/3/bottom':35})
        self.assertEqual(result['source_lane_unknown'],{})
        self.assertTrue(result['conservation']['ok'])

    def test_flag_share_does_not_follow_recipient_or_require_killer(self):
        result=self.run_fixture(deaths=[("flagbearer","npc_dota_hero_warlock","npc_dota_hero_warlock")], receipts=[("shadow_shaman",48)])
        self.assertEqual(result["source_lane_income"]["0/3/bottom"],48)

    def test_simultaneous_aoe_same_lane_counts_each_receipt_once(self):
        result=self.run_fixture(waves=[("a","bottom",550),("b","bottom",300)],
            deaths=[("melee","npc_dota_hero_dragon_knight","npc_dota_hero_dragon_knight"),("ranged","npc_dota_hero_dragon_knight","npc_dota_hero_dragon_knight")],receipts=[("dragon_knight",35),("dragon_knight",45)])
        self.assertEqual(result["source_lane_income"]["0/3/bottom"],80)
        self.assertTrue(result["conservation"]["ok"])

    def test_cross_lane_same_tick_stays_unknown(self):
        result=self.run_fixture(waves=[("a","bottom",550),("b","top",550)], deaths=[("melee","npc_dota_hero_warlock","npc_dota_hero_warlock")]*2, receipts=[("warlock",70)])
        self.assertEqual(result["source_lane_unknown"]["0/3"],70)
        self.assertEqual(result["lane_income_bounds"]["0/3/bottom"],[0,70])
        self.assertEqual(result["lane_income_bounds"]["0/3/top"],[0,70])

    def test_summon_kill_uses_owner_without_owner_position_as_source(self):
        result=self.run_fixture(deaths=[("melee","npc_dota_wraith_king_skeleton_warrior","npc_dota_hero_skeleton_king")],receipts=[("skeleton_king",35)])
        self.assertEqual(result["source_lane_income"]["0/3/bottom"],35)

    def test_mirror_nearby_keeps_team_unknown_and_upper_bounds(self):
        result=self.run_fixture(mirror_near=True)
        self.assertEqual(result["source_lane_income"],{})
        self.assertEqual(result["source_lane_unknown"]["0/?"],35)
        self.assertEqual(result["lane_income_bounds"]["0/2/bottom"],[0,35])
        self.assertEqual(result["lane_income_bounds"]["0/2/top"],[0,35],
                         'an unproved team cannot borrow one mirror death to exclude another lane')
        self.assertTrue(result["conservation"]["ok"])

    def test_missing_birth_or_death_bracket_never_borrows_receipt_lane(self):
        for kwargs in ({"broken":True},{"waves":[]},{"late_birth":True}):
            result=self.run_fixture(**kwargs)
            self.assertEqual(result["source_lane_unknown"]["0/3"],35)
            self.assertEqual(result["source_lane_income"],{})
            self.assertTrue(result["conservation"]["ok"])

    def test_cross_lane_flag_shares_stay_unknown(self):
        result=self.run_fixture(waves=[("a","top",550),("b","bottom",550)],
            deaths=[("flagbearer","npc_dota_hero_warlock","npc_dota_hero_warlock")]*2,
            receipts=[("shadow_shaman",48)])
        self.assertEqual(result["source_lane_unknown"]["0/3"],48)
        self.assertEqual(result["lane_income_bounds"]["0/3/top"],[0,48])
        self.assertEqual(result["lane_income_bounds"]["0/3/bottom"],[0,48])

    def test_non_flag_gold_needs_a_compatible_killer_or_owner(self):
        result=self.run_fixture(receipts=[("shadow_shaman",35)])
        self.assertEqual(result["source_lane_unknown"]["0/3"],35)

    def test_delayed_gold_does_not_guess_nearby_death(self):
        result=self.run_fixture(delayed_receipt=True)
        self.assertEqual(result["source_lane_unknown"]["0/3"],35)

    def test_missing_coordinate_is_preserved_in_raw_ledger(self):
        result=self.run_fixture(missing_coordinate=True)
        self.assertEqual(result["conservation"]["raw_reason13"],{"0/?":35})
        self.assertTrue(result["conservation"]["ok"])

    def test_identity_deficit_does_not_reuse_one_entity_twice(self):
        result=self.run_fixture(deaths=[("melee","npc_dota_hero_dragon_knight","npc_dota_hero_dragon_knight")]*2,
                                receipts=[("dragon_knight",70)])
        self.assertEqual(result["source_lane_income"],{})
        self.assertEqual(result["source_lane_unknown"]["0/3"],70)

    def test_each_receipt_has_inspectable_launch_and_death_evidence(self):
        result,audit=self.run_fixture(evidence=True)
        self.assertEqual(len(audit['receipts']),1)
        receipt=audit['receipts'][0]
        death=audit['deaths'][receipt['candidate_deaths'][0]]
        self.assertEqual(death['feasible_handles'],['a'])
        self.assertEqual(audit['wave_sources'][0]['lane'],'bottom')
        self.assertEqual(len(audit['wave_sources'][0]['launch']),3)

    def test_damaged_or_gapped_launch_cannot_establish_birth_route(self):
        ordinary=[(1020,-3500,-6150,550,550),(1050,-3100,-6150,550,550),(1080,-2700,-6150,550,550)]
        self.assertEqual(M.source_wave('2',ordinary,HORN)['lane'],'bottom')
        damaged=[*ordinary[:2],(1080,-2700,-6150,540,550)]
        self.assertEqual(M.source_wave('2',damaged,HORN)['lane'],'unknown')
        gapped=[ordinary[0],(1080,*ordinary[1][1:]),(1110,*ordinary[2][1:])]
        self.assertEqual(M.source_wave('2',gapped,HORN)['lane'],'unknown')

    def test_delayed_own_kill_cannot_be_claimed_by_unrelated_flag(self):
        # Same-tick bottom flag is not enough when this hero also killed a
        # top creep four ticks earlier. The shared-flag fallback must not
        # erase that alternative origin.
        original=event
        def shifted(tick,typ,*args,**kwargs):
            row=original(tick,typ,*args,**kwargs)
            if typ=='DEATH' and row[6].endswith('_melee'):
                row[0]='1296';row[2]=str((1296-HORN)/30)
            return row
        try:
            globals()['event']=shifted
            result=self.run_fixture(waves=[('a','bottom',550),('b','top',550)],
                deaths=[('flagbearer','npc_dota_hero_warlock','npc_dota_hero_warlock'),
                        ('melee','npc_dota_hero_shadow_shaman','npc_dota_hero_shadow_shaman')],
                receipts=[('shadow_shaman',48)])
        finally: globals()['event']=original
        self.assertEqual(result['source_lane_unknown']['0/3'],48)

if __name__ == "__main__": unittest.main()
