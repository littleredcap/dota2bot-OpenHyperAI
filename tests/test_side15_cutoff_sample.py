"""Real replay timing fixtures; no interpolation or approximate row joins."""
import csv
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
TOOL = Path(__file__).resolve().parents[1] / "scripts" / "report-side15-cutoff.py"
STATS = ("m_iNetWorth", "m_iTotalEarnedXP", "m_iLastHitCount", "m_iDenyCount")


class CutoffSamples(unittest.TestCase):
    def fixture(self, folder, horn=7534, missing=(), shifted=(), ticks=None, mirror=False,
                flags=True, human_slot=None, missing_flag=False):
        folder = Path(folder)
        (folder / "xp").mkdir()
        with (folder / "actions.tsv").open("w", newline="", encoding="utf-8") as f:
            csv.writer(f, delimiter="\t").writerow(
                ["263.30002", "GAME_STATE", 0, 0, "-", "-", "-", 5, "false", horn, 0])
        radiant = [42, 35, 27, 37, 49] if mirror else [83, 35, 49, 37, 27]
        heroes = radiant + [35, 49, 42, 27, 37]
        values = {
            16650: ((6474, 6263, 24, 11), (9055, 7435, 79, 42)),
            25650: ((10333, 13012, 65, 20), (15901, 15417, 176, 90)),
            14250: ((7610, 6507, 48, 18), (8617, 7362, 70, 27)),
            23250: ((12776, 14628, 111, 39), (14412, 15385, 152, 67)),
        }
        records = [[horn, "CDOTA_PlayerResource", 1, 1, "true", "", *(
            f"m_vecPlayerTeamData.{i:04d}.m_nSelectedHeroID={h}" for i, h in enumerate(heroes))]]
        if ticks is None:
            ticks = range((horn // 150 + 1) * 150, horn + 18000 + 151, 150)
        for tick in ticks:
            for side in (2, 3):
                if (tick, side) in missing:
                    continue
                actual_tick = tick + (1 if (tick, side) in shifted else 0)
                fields = []
                totals = values.get(tick, ((1000, 100, 1, 0), (1200, 120, 2, 0)))[side - 2]
                for slot in range(5):
                    fields.append(f"m_vecDataTeam.{slot:04d}.m_nPlayerID={(side - 2) * 10 + slot * 2}")
                    fields.extend(f"m_vecDataTeam.{slot:04d}.{stat}={totals[i] if slot == 0 else 0}"
                                  for i, stat in enumerate(STATS))
                records.append([actual_tick, "CDOTA_DataRadiant" if side == 2 else "CDOTA_DataDire",
                                side, side, "true", "", *fields])
        records.sort(key=lambda r: int(r[0]))
        with (folder / "xp" / "state.tsv").open("w", newline="", encoding="utf-8") as f:
            csv.writer(f, delimiter="\t").writerows(records)
        if flags:
            entries = []
            for slot in range(11):
                team = "2" if slot < 5 else "3" if slot < 10 else "1"
                is_bot = "true" if slot < 10 and slot != human_slot else "false"
                for name, value in (("m_iPlayerTeam", team), ("m_bIsBot", is_bot), ("m_bFakeClient", is_bot)):
                    if not (missing_flag and slot == 0 and name == "m_bIsBot"):
                        entries.append(["CDOTA_PlayerResource", f"m_vecPlayerData.{slot:04d}.{name}", value])
            with (folder / "fields.tsv").open("w", newline="", encoding="utf-8") as f:
                csv.writer(f, delimiter="\t").writerows(entries)

    def run_tool(self, folder):
        env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1", PYTHONIOENCODING="utf-8")
        return subprocess.run([sys.executable, "-B", str(TOOL), str(folder)],
                              text=True, encoding="utf-8", capture_output=True, env=env)

    def test_r177_first_true_common_sample_and_actual_clock(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 2, out.stdout + out.stderr)
        self.assertIn("5:03.87", out.stdout)
        self.assertIn("10:03.87", out.stdout)
        self.assertNotIn("5:00.387", out.stdout)
        self.assertIn("6,474:9,055", out.stdout)
        self.assertIn("10,333:15,901", out.stdout)
        self.assertIn("tick=16650", out.stdout)
        self.assertIn("tick=25650", out.stdout)
        self.assertIn("origin=7534", out.stdout)
        self.assertIn("offset=+3.87s", out.stdout)
        self.assertIn("cadence=150", out.stdout)
        self.assertIn("RosterMissing", out.stdout)
        self.assertIn("comparable=false", out.stdout)
        self.assertIn("83", out.stdout)

    def test_r176_selected_frames_and_values_remain_unchanged(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder, horn=5230, mirror=True)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("5:00.67", out.stdout)
        self.assertIn("10:00.67", out.stdout)
        self.assertIn("7,610:8,617", out.stdout)
        self.assertIn("12,776:14,412", out.stdout)
        self.assertIn("tick=14250", out.stdout)
        self.assertIn("tick=23250", out.stdout)
        self.assertIn("offset=+0.67s", out.stdout)
        self.assertIn("comparable=true", out.stdout)

    def test_missing_one_side_does_not_become_common(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder, missing={(16650, 3)}, mirror=True)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 1)
        self.assertIn("Unavailable", out.stdout)
        self.assertNotIn("| 5:03.87 |", out.stdout)

    def test_same_second_different_ticks_are_not_joined(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder, shifted={(16650, 3)}, mirror=True)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 1)
        self.assertIn("Unavailable", out.stdout)
        self.assertNotIn("| 5:03.87 |", out.stdout)

    def test_first_later_sample_outside_one_cycle_is_unavailable(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder, missing={(16650, 2), (16650, 3)}, mirror=True)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 1)
        self.assertIn("Unavailable", out.stdout)
        self.assertNotIn("| 4:58.87 |", out.stdout)
        self.assertNotIn("| 5:08.87 |", out.stdout)

    def test_unreliable_cadence_is_explicitly_unavailable(self):
        for ticks in ([16650, 25650], [16500, 16650, 16775, 25500, 25650],
                      [16650, 25650, 34650]):
            with self.subTest(ticks=ticks), tempfile.TemporaryDirectory() as folder:
                self.fixture(folder, ticks=ticks, mirror=True)
                out = self.run_tool(folder)
            self.assertEqual(out.returncode, 1)
            self.assertIn("Unavailable", out.stdout)
            self.assertIn("cadence", out.stdout)

    def test_correct_heroes_with_human_playing_slot_are_not_comparable(self):
        with tempfile.TemporaryDirectory() as folder:
            self.fixture(folder, horn=5230, mirror=True, human_slot=0)
            out = self.run_tool(folder)
        self.assertEqual(out.returncode, 2, out.stdout + out.stderr)
        self.assertIn("rosterComparable=true", out.stdout)
        self.assertIn("comparable=false", out.stdout)
        self.assertIn("BotStatusInvalid", out.stdout)
        self.assertIn("m_bIsBot=false", out.stdout)
        self.assertIn("7,610:8,617", out.stdout)

    def test_missing_identity_flags_remain_unknown(self):
        for options in ({"flags": False}, {"missing_flag": True}):
            with self.subTest(options=options), tempfile.TemporaryDirectory() as folder:
                self.fixture(folder, horn=5230, mirror=True, **options)
                out = self.run_tool(folder)
            self.assertEqual(out.returncode, 2, out.stdout + out.stderr)
            self.assertIn("BotStatusUnknown", out.stdout)
            self.assertIn("rosterComparable=true", out.stdout)
            self.assertIn("comparable=false", out.stdout)


if __name__ == "__main__":
    unittest.main()
