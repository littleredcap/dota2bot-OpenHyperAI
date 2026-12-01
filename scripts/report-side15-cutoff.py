"""Report the first actual common scoreboard sample after each fixed cutoff.

The current XP export supports scoreboard cadences up to 150 ticks (five
seconds at 30 Hz). Infer a demonstrated cadence, permit at most one cycle of
delay, and print the actual clock. Missing samples are never interpolated.
Exit 1 means unavailable data; exit 2 means a descriptive, noncomparable roster.
"""
from collections import Counter, defaultdict
from pathlib import Path
import argparse
import csv
import re

HEROES = {35: "火枪", 49: "龙骑", 42: "骷髅王", 27: "小 Y", 37: "术士"}
STATS = ("m_iNetWorth", "m_iTotalEarnedXP", "m_iLastHitCount", "m_iDenyCount")
SIDES = ("Radiant", "Dire")
MAX_CADENCE_TICKS = 150


def rows(path):
    with Path(path).open(encoding="utf-8-sig") as stream:
        yield from csv.reader(stream, delimiter="\t")


def clock(ticks):
    """Round the actual 30 Hz clock to hundredths, including second rollover."""
    centiseconds = (ticks * 100 + 15) // 30
    minutes, rest = divmod(centiseconds, 6000)
    seconds, fraction = divmod(rest, 100)
    return f"{minutes}:{seconds:02d}.{fraction:02d}"


def infer_cadence(common_ticks):
    """Require repeated base intervals and no off-grid common samples.

    Missing full samples may create integer multiples of the base interval;
    they cannot make a sparse five-minute gap an acceptable sampling cadence.
    The 150-tick ceiling is the supported XP exporter contract, not a fallback
    used when the actual common sequence cannot establish its cadence.
    """
    gaps = [b - a for a, b in zip(common_ticks, common_ticks[1:])]
    if len(gaps) < 2:
        return None, "cadence needs at least three complete common samples"
    base = min(gaps)
    if base <= 0 or base > MAX_CADENCE_TICKS:
        return None, "cadence exceeds the supported 150-tick XP export contract"
    if gaps.count(base) < 2 or any(gap % base for gap in gaps):
        return None, "cadence is not demonstrated by a repeated regular common sequence"
    return base, None


def roster_check(selected, teams):
    issues = []
    for team_index, side in enumerate(SIDES):
        ids = [selected.get(team_index * 5 + slot) for slot in range(5)]
        if Counter(ids) != Counter(HEROES.keys()):
            missing = sorted((Counter(HEROES.keys()) - Counter(ids)).elements())
            unexpected = [value for value in ids if value not in HEROES]
            issues.append(f"{side} selectedHeroIDs={ids} missing={missing} unexpected={unexpected}")
        player_ids = [player["player_id"] for player in teams[side]]
        if len(set(player_ids)) != 5:
            issues.append(f"{side} does not have five distinct scoreboard player IDs: {player_ids}")
    return issues


def bot_status(folder):
    """Check the export's recorded identities; missing flags prove nothing.

    fields.tsv contains first-observed field values, not a new live preflight.
    Match build, difficulty and later client changes still need external proof.
    """
    path = Path(folder) / "fields.tsv"
    if not path.exists():
        return "BotStatusUnknown", ["fields.tsv is missing"]
    players = defaultdict(dict)
    for row in rows(path):
        if len(row) < 3 or row[0] != "CDOTA_PlayerResource":
            continue
        match = re.fullmatch(r"m_vecPlayerData\.(\d+)\.(m_iPlayerTeam|m_bIsBot|m_bFakeClient)", row[1])
        if match:
            players[int(match[1])][match[2]] = row[2]
    unknown, invalid = [], []
    for slot in range(10):
        expected = {"m_iPlayerTeam": "2" if slot < 5 else "3",
                    "m_bIsBot": "true", "m_bFakeClient": "true"}
        for key, value in expected.items():
            actual = players[slot].get(key)
            if actual is None or key != "m_iPlayerTeam" and actual not in ("true", "false"):
                unknown.append(f"PlayerData.{slot:04d}.{key} missing/unknown")
            elif actual != value:
                invalid.append(f"PlayerData.{slot:04d}.{key}={actual}, expected {value}")
    for slot, fields in players.items():
        if slot >= 10 and fields.get("m_iPlayerTeam") in ("2", "3"):
            invalid.append(f"extra PlayerData.{slot:04d} occupies playing team {fields['m_iPlayerTeam']}")
    if invalid:
        return "BotStatusInvalid", invalid + unknown
    if unknown:
        return "BotStatusUnknown", unknown
    return "ConfirmedTenBots", []


def run(folder, minutes=10):
    folder = Path(folder)
    horn = next((row for row in rows(folder / "actions.tsv")
                 if len(row) > 9 and row[1] == "GAME_STATE" and row[7] == "5"), None)
    if horn is None:
        raise ValueError("no GAME_STATE=5 horn origin")
    origin = int(horn[9])
    snapshots = defaultdict(dict)
    roster_snapshots = []
    selected = {}
    incomplete = []
    for row in rows(folder / "xp" / "state.tsv"):
        if len(row) < 5:
            continue
        tick = int(row[0])
        fields = dict(value.split("=", 1) for value in row[5:] if "=" in value)
        if row[1] == "CDOTA_PlayerResource":
            for key, value in fields.items():
                match = re.fullmatch(r"m_vecPlayerTeamData\.(\d{4})\.m_nSelectedHeroID", key)
                if match:
                    selected[int(match[1])] = int(value)
            roster_snapshots.append((tick, dict(selected)))
        if tick < origin or row[1] not in ("CDOTA_DataRadiant", "CDOTA_DataDire"):
            continue
        side = row[1][10:]
        try:
            players = []
            for slot in range(5):
                prefix = f"m_vecDataTeam.{slot:04d}."
                players.append({"slot": slot, "player_id": int(fields[prefix + "m_nPlayerID"]),
                                "values": tuple(int(fields[prefix + stat]) for stat in STATS)})
        except (KeyError, ValueError):
            incomplete.append((tick, side))
            continue
        if side in snapshots[tick] and snapshots[tick][side] != players:
            raise ValueError(f"conflicting {side} scoreboard rows at tick={tick}")
        snapshots[tick][side] = players
    common = sorted(tick for tick, teams in snapshots.items() if all(side in teams for side in SIDES))
    cadence, cadence_error = infer_cadence(common)
    identity, identity_issues = bot_status(folder)
    report = {"origin": origin, "cadence": cadence, "cadence_error": cadence_error,
              "incomplete_rows": incomplete, "cutoffs": [], "roster_issues": [],
              "bot_status": identity, "bot_status_issues": identity_issues,
              "comparison_scope": "sample-roster-exported-bot-flags", "comparable": True}
    for minute in range(5, minutes + 1, 5):
        target = origin + 1800 * minute
        later = [tick for tick in common if tick >= target]
        tick = later[0] if later else None
        sample = {"minute": minute, "target": target, "available": False}
        if cadence is None:
            sample["reason"] = cadence_error
        elif tick is None:
            sample["reason"] = "no complete common sample at or after target"
        elif tick - target > cadence:
            sample["reason"] = f"first later common tick={tick} exceeds one cadence={cadence}"
        else:
            rosters = [roster for at, roster in roster_snapshots if at <= tick]
            roster = rosters[-1] if rosters else {}
            teams = snapshots[tick]
            issues = roster_check(roster, teams)
            report["roster_issues"].extend(issue for issue in issues if issue not in report["roster_issues"])
            sample.update(available=True, tick=tick, clock=clock(tick - origin),
                          offset_ticks=tick - target, teams=teams, roster=roster,
                          totals={side: tuple(map(sum, zip(*(player["values"] for player in teams[side]))))
                                  for side in SIDES})
        report["cutoffs"].append(sample)
    report["roster_comparable"] = not report["roster_issues"] and all(sample["available"] for sample in report["cutoffs"])
    report["comparable"] = report["roster_comparable"] and identity == "ConfirmedTenBots"
    return report


def format_report(report):
    lines = []
    comparable = str(report["comparable"]).lower()
    lines.append(f"comparable={comparable} rosterComparable={str(report['roster_comparable']).lower()} "
                 f"botStatus={report['bot_status']} scope={report['comparison_scope']} "
                 f"origin={report['origin']} cadence={report['cadence']} ticks")
    if report["roster_issues"]:
        lines.append("RosterMissing: " + "; ".join(report["roster_issues"]))
    if report["bot_status_issues"]:
        lines.append(report["bot_status"] + ": " + "; ".join(report["bot_status_issues"]))
    if report["roster_issues"] or report["bot_status_issues"]:
        lines.append("Descriptive actual team ledgers only; excluded from comparable/stability counts.")
    for sample in report["cutoffs"]:
        if not sample["available"]:
            lines.append(f"Unavailable: target={sample['minute']}:00 target_tick={sample['target']} "
                         f"origin={report['origin']} cadence={report['cadence']}: {sample['reason']}")
            continue
        a, b = (sample["totals"][side] for side in SIDES)
        lines.append(f"| {sample['clock']} | {a[0]:,}:{b[0]:,}（{a[0]-b[0]:+,}） | "
                     f"{a[1]-b[1]:+,} | {a[2]}:{b[2]} | {a[3]}:{b[3]} | "
                     f"tick={sample['tick']} origin={report['origin']} target={sample['minute']}:00 "
                     f"offset=+{sample['offset_ticks']/30:.2f}s cadence={report['cadence']} |")
    if report["comparable"]:
        for name in ("龙骑", "术士", "骷髅王", "小 Y", "火枪"):
            pairs = []
            for sample in report["cutoffs"]:
                indexes = [next(slot for slot in range(5)
                                if HEROES.get(sample["roster"].get(team * 5 + slot)) == name)
                           for team in range(2)]
                pairs.append((sample["minute"], *(sample["teams"][side][slot]["values"]
                                                   for side, slot in zip(SIDES, indexes))))
            lines.append(f"{name} {pairs}")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("replay", type=Path)
    parser.add_argument("--minutes", type=int, choices=(10, 15), default=10)
    args = parser.parse_args()
    try:
        report = run(args.replay, args.minutes)
    except (OSError, ValueError) as error:
        print(f"Unavailable: {error}")
        return 1
    print(format_report(report))
    if not all(sample["available"] for sample in report["cutoffs"]):
        return 1
    return 0 if report["comparable"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
