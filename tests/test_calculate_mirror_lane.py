"""Run with python -B tests/test_calculate_mirror_lane.py (standard library only)."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import calculate_mirror_lane as mirror


def trial():
    """R357 WK/SS and team totals, with permuted hero IDs and ledger slots."""
    code = "a" * 40
    entry = dict(matchId="9136822621", roster={}, loaded=[], scripts={"dire": ["1627071163"]})
    brief = dict(matchId=entry["matchId"], round=357, client={"build": 7029},
                 playedCode=code, docHeadAtStart="b"*40, hero10={}, cutoffs=[],
                 vectorFields=["NW", "earnedXP", "LH", "deny"])
    # 5m and 10m. The three non-pair heroes hold the balance of team NW.
    records = {
        "2": [((1480, 1200, 10, 5, 552), (1437, 1202, 11, 6, 529), 7896),
              ((1969, 2528, 17, 8, 872), (2209, 2500, 23, 17, 1202), 12777)],
        "3": [((1247, 1100, 6, 5, 281), (1427, 1194, 10, 8, 413), 7312),
              ((1658, 1644, 9, 4, 353), (2121, 3004, 22, 17, 858), 11421)],
    }
    ledgers = []
    for j, minute in enumerate((5, 10)):
        tick = minute * 1800 + 4410
        cutoff = dict(minute=minute, tick=tick, clock=f"{minute}:00.73", team={})
        brief["cutoffs"].append(cutoff)
        for side, offset in (("3", 5), ("2", 0)):
            wk, ss, team = records[side][j]
            cutoff["team"][side] = [team, wk[1] + ss[1] + 3]
            remaining = team - wk[0] - ss[0]
            players = [None] * 5
            for i, name in enumerate(("Warlock", "ShadowShaman", "DragonKnight", "Sniper", "SkeletonKing")):
                pid = str(offset+i)
                slot = (i + int(side)) % 5
                npc = "npc_dota_hero_" + mirror.NAMES[name]
                raw_id = 2 * int(pid)
                entry["roster"][pid] = npc
                vector = {1: ss, 4: wk}.get(i, (remaining-2000 if i == 3 else 1000, 1, 2, 3, 777))
                players[slot] = dict(zip(mirror.FIELDS.values(), vector),
                                     m_nPlayerID=raw_id, m_iSummonKillGold=123,
                                     m_iNeutralKillGold=456)
                if j == 1:
                    brief["hero10"][pid] = dict(hero=name, side=side, ledger_slot=slot, hero_handle=str(900+int(pid)),
                                                raw_id=raw_id, values=list(vector[:4]))
                    if side == "2":
                        entry["loaded"].append([code, side, pid, npc])
            ledgers.append(dict(tick=tick, seconds=minute*60+.73, team=side, players=players))
    lines = []
    for cutoff in brief["cutoffs"]:
        fields = [str(cutoff["tick"]), "CDOTA_PlayerResource", "1", "100", "true"]
        for i in reversed(range(10)):
            key = f"m_vecPlayerTeamData.{i:04d}"
            fields += [f"{key}.m_hSelectedHero={900+i}", f"{key}.m_iKills=0", f"{key}.m_iAssists={i}"]
        lines.append("\t".join(fields))
    return brief, ledgers, entry, lines


def history(*passes, start=472):
    rows = []
    for n, passed in enumerate(passes, start):
        row = mirror.calculate(*trial())
        row.update(round=n, matchId=str(n), historical=n<472, qualified=True, settings="fixed", fullReview=True,
                   unresolvedFaults=[], numericPass=passed)
        ten = row["cutoffs"][-1]
        for key in ("teamNetWorth", "sniperNW"):
            ten["xy"][key] += 144
            ten["delta"][key] += 144
        if not passed:
            ten = row["cutoffs"][-1]
            ten["tdx"]["teamEarnedXP"] = ten["xy"]["teamEarnedXP"] + 1
            ten["delta"]["teamEarnedXP"] = -1
        rows.append(row)
    return rows


class MirrorScores(unittest.TestCase):
    def test_read_only_cli_mirrors_actual_pair_at_both_cutoffs(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "state.tsv"
            path.write_text("\n".join(trial()[3]))
            for name, obj in zip(("brief", "ledgers", "entry-ready"), trial()):
                (Path(folder) / f"{name}.json").write_text(json.dumps(obj), encoding="utf-8-sig")
            before = {p.name: p.read_bytes() for p in Path(folder).iterdir()}
            proc = subprocess.run([sys.executable, "-B", mirror.__file__, folder, str(path)],
                                  check=True, capture_output=True, text=True)
            self.assertEqual(before, {p.name: p.read_bytes() for p in Path(folder).iterdir()})
        self.assertEqual(proc.stderr, "")
        result = json.loads(proc.stdout)
        self.assertEqual(result["code"], "a" * 40)
        self.assertTrue(result["historical"] and result["numericPass"])
        five, ten = result["cutoffs"]
        self.assertEqual(five["delta"], dict(netWorth=243, earnedXP=108, lastHits=5,
                         denies=-2, m_iCreepKillGold=387, teamEarnedXP=108, sniperNW=341, dkWarlockNW=0, teamNetWorth=584, kills=0, teamKills=0))
        self.assertEqual(ten["delta"], dict(netWorth=399, earnedXP=380, lastHits=9,
                         denies=4, m_iCreepKillGold=863, teamEarnedXP=380, sniperNW=957, dkWarlockNW=0, teamNetWorth=1356, kills=0, teamKills=0))
        self.assertEqual((ten["xy"]["m_iCreepKillGold"], ten["tdx"]["m_iCreepKillGold"]),
                         (2074, 1211))

    def test_wrong_roster_code_opponent_or_match_fails(self):
        for field in ("roster", "code", "opponent", "matchId"):
            brief, ledgers, entry, lines = trial()
            if field == "roster":
                entry["roster"]["9"] = "npc_dota_hero_sniper"
            if field == "code":
                entry["loaded"][0][0] = brief["docHeadAtStart"]
            if field == "opponent":
                entry["scripts"]["dire"] = ["1"]
            if field == "matchId":
                entry["matchId"] = "other"
            with self.subTest(field=field), self.assertRaises(ValueError):
                mirror.calculate(brief, ledgers, entry, lines)

    def test_mismatch_at_either_snapshot_fails(self):
        for index in range(4):
            for field in ("tick", "seconds", "m_nPlayerID", "m_iNetWorth"):
                brief, ledgers, entry, lines = trial()
                row = ledgers[index]
                target = row if field in row else row["players"][0]
                target[field] += 1
                with self.subTest(index=index, field=field), self.assertRaises(ValueError):
                    mirror.calculate(brief, ledgers, entry, lines)

    def test_no_missing_or_duplicate_snapshots(self):
        brief, ledgers, entry, lines = trial()
        for rows in (ledgers[:-1], ledgers + ledgers[:1]):
            with self.assertRaises(ValueError):
                mirror.calculate(brief, rows, entry, lines)

    def test_first_common_tick_cannot_be_skipped(self):
        for index in (0, 2):
            brief, ledgers, entry, lines = trial()
            pair = ledgers[index:index+2]
            earlier = [dict(row, tick=row["tick"]-15, seconds=row["seconds"]-.5) for row in pair]
            # A unilateral sample does not change the first common tick.
            mirror.calculate(brief, ledgers[::-1] + earlier[:1], entry, lines)
            # Even with matching PR rows for both ticks, a later cut cannot win.
            lines.append(lines[index//2].replace(str(pair[0]["tick"]) + "\t",
                                                str(earlier[0]["tick"]) + "\t", 1))
            with self.subTest(minute=brief["cutoffs"][index//2]["minute"]), self.assertRaises(ValueError):
                mirror.calculate(brief, ledgers + earlier, entry, lines)

    def test_only_ten_minutes_and_exact_ties(self):
        delta = dict(netWorth=-200, teamEarnedXP=0, teamNetWorth=1)
        self.assertTrue(mirror.numeric_pass(delta))
        for field in delta:
            self.assertFalse(mirror.numeric_pass({**delta, field: delta[field]-1}))
        brief, ledgers, entry, lines = trial()
        ledgers[-1]["players"][brief["hero10"]["1"]["ledger_slot"]]["m_iCreepKillGold"] = 0
        self.assertTrue(mirror.calculate(brief, ledgers, entry, lines)["numericPass"])

    def test_pair_kills_only_at_ten_minutes(self):
        brief, ledgers, entry, lines = trial()
        lines[-1] = lines[-1].replace("0009.m_iKills=0", "0009.m_iKills=2").replace("0003.m_iKills=0", "0003.m_iKills=6")
        lines.append(lines[-1].replace("22410\t", "22440\t").replace("0001.m_iKills=0", "0001.m_iKills=3"))
        result = mirror.calculate(brief, ledgers, entry, lines)
        self.assertTrue(result["numericPass"])
        self.assertEqual(result["cutoffs"][-1]["delta"]["kills"], -2)
        self.assertEqual(result["cutoffs"][-1]["delta"]["teamKills"], 4)
        lines[1] = lines[1].replace("0001.m_iKills=0", "0001.m_iKills=1").replace("0004.m_iKills=0", "0004.m_iKills=1")
        self.assertTrue(mirror.calculate(brief, ledgers, entry, lines)["numericPass"])

    def test_missing_duplicate_and_incorrect_kills_do_not_default_to_zero(self):
        brief, ledgers, entry, lines = trial()
        for rows in (lines[:1], lines + lines[-1:], [lines[0], lines[1].replace("m_iKills=0", "m_iKills=-1")],
                     [lines[0], lines[1].replace("m_hSelectedHero=901", "m_hSelectedHero=902")]):
            with self.assertRaises(ValueError):
                mirror.calculate(brief, ledgers, entry, rows)

    def test_four_wins_must_be_the_same_four(self):
        rows = history(True, True, True, True, False)
        ten = rows[0]["cutoffs"][-1]
        ten["xy"]["netWorth"] = ten["tdx"]["netWorth"] - 201
        ten["xy"]["dkWarlockNW"] += 600
        ten["delta"] = mirror.score_delta(ten["xy"], ten["tdx"])
        rows[0]["numericPass"] = False
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])


class MirrorBatch(unittest.TestCase):
    def test_full_window_medians_and_review(self):
        rows = history(True, True, True, True, False)
        result = mirror.evaluate_batch(rows)
        self.assertTrue(result["stagePass"])
        self.assertEqual(result["medians"]["teamNetWorth"], 1500)
        for key in ("teamNetWorth", "sniperNW", "dkWarlockNW", "netWorth"):
            ds = [dict(r["cutoffs"][-1]["delta"]) for r in rows]
            for i in (0, 1, 4):
                ds[i][key] = 1499 if key == "teamNetWorth" else -1
            self.assertFalse(mirror.summarize_numeric(ds)["numericBatchPass"])
        rows[-1]["fullReview"] = False
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])
        rows[-1]["fullReview"] = True
        rows[-1]["unresolvedFaults"] = ["severe"]
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])
        rows[-1]["unresolvedFaults"] = []
        rows[1]["settings"] = "different difficulty"
        self.assertEqual(mirror.evaluate_batch(rows)["qualified"], 3)

    def test_latest_five_only(self):
        rows = history(True, True, True, True, False, False)
        self.assertFalse(mirror.evaluate_batch(rows[:4])["stagePass"])
        self.assertTrue(mirror.evaluate_batch(rows[:5])["stagePass"])
        result = mirror.evaluate_batch(rows)
        self.assertEqual((result["rounds"], result["numericPasses"]), (list(range(473,478)), 3))
        self.assertFalse(result["stagePass"])

    def test_old_rounds_and_mixed_code_build_or_standard_cannot_pass(self):
        rows = history(*([True] * 5), start=471)
        self.assertEqual(mirror.evaluate_batch(rows)["qualified"], 4)
        for field, value in (("standard", "old"), ("code", "c"*40), ("clientBuild", 7028)):
            rows = history(*([True] * 6))
            rows[2][field] = value
            self.assertEqual(mirror.evaluate_batch(rows)["qualified"], 3)

    def test_review_and_open_faults_gate_all_five(self):
        rows = history(*([True] * 6))
        rows[0]["unresolvedFaults"] = ["confirmed unresolved stall"]
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])
        del rows[0]["unresolvedFaults"]
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])

    def test_explicit_disqualification_and_unreported_gap_differ(self):
        rows = history(True, False, True, True, True, True)
        rows[1]["qualified"] = False
        self.assertTrue(mirror.evaluate_batch(rows)["stagePass"])
        del rows[1]
        self.assertFalse(mirror.evaluate_batch(rows)["stagePass"])

    def test_batch_recomputes_deltas_from_both_sides(self):
        for field in ("netWorth", "m_iCreepKillGold", "kills", "teamNetWorth"):
            rows = history(True, True, True, True, False)
            ten = rows[0]["cutoffs"][-1]
            ten["tdx"][field] = ten["xy"][field] + 1
            with self.subTest(field=field), self.assertRaises(ValueError):
                mirror.evaluate_batch(rows)

    def test_batch_rejects_stale_five_minute_data_and_missing_fields(self):
        rows = history(True, True, True, True, True)
        rows[-1]["cutoffs"][0]["xy"]["kills"] += 1
        with self.assertRaises(ValueError):
            mirror.evaluate_batch(rows)
        rows = history(True, True, True, True, True)
        del rows[-1]["cutoffs"][-1]["tdx"]["kills"]
        with self.assertRaises(ValueError):
            mirror.evaluate_batch(rows)

    def test_duplicate_matches_and_stale_numeric_flags_do_not_count(self):
        rows = history(True, True, True, True, False)
        rows[-1]["numericPass"] = True
        with self.assertRaises(ValueError):
            mirror.evaluate_batch(rows)
        rows[-1].update(numericPass=False, matchId=rows[0]["matchId"])
        with self.assertRaises(ValueError):
            mirror.evaluate_batch(rows)


if __name__ == "__main__":
    unittest.main()
