"""40-minute review. Prepare offline evidence with a trial folder or score reviewed JSON files."""
import csv
import json
import sys
from pathlib import Path

import calculate_midgame as mid
from calculate_mirror_lane import first_common_tick, require

STANDARD = "team-decisions-40m-v1"
CATEGORIES = {"fight": "contact", "withdraw": "contact", "convert": "conversion",
              "defend": "defense", "trade": "defense"}
RESULTS = {"effective", "reasonableFailure", "error", "unknown", "unavailable"}


def boundary(events, horn, final_tick, cutoff):
    """Stop at the ancient or post-game marker, never infer a win from the last score."""
    natural = []
    for e in events:
        if e[1] == "GAME_STATE" and e[8] == "6":
            natural.append((int(e[0]), "postgame"))
        if e[1] == "DEATH" and e[6] in ("npc_dota_goodguys_fort", "npc_dota_badguys_fort"):
            natural.append((int(e[0]), e[6]))
    require(cutoff["target"] == 2402 and cutoff["ended"] and cutoff["sourceTVComplete"],
            "incomplete recording or unplanned stop")
    if natural:
        t, source = min(natural)
        require(horn <= t <= final_tick, "bad natural end")
        if t <= horn + 2400*30:
            return t, source
    # Lost input focus may delay the actual disconnect. Only accept a
    # documented on-time attempt and still sample the original common tick.
    attempt = cutoff.get("cutoffAttempt", {})
    delayed = (cutoff["state"] == "late-disconnect" and cutoff["reason"] == "cutoff-input-failed"
               and attempt.get("target") == cutoff["target"]
               and attempt.get("state") == "input-preparation-failed"
               and attempt.get("reason") == "game-cutoff" and attempt.get("error")
               and attempt.get("ended") is False
               and 2402 <= attempt.get("gameSeconds", -1) < 2403
               and attempt["gameSeconds"] <= cutoff["gameSeconds"])
    normal = cutoff["state"] == "user-disconnected" and cutoff["reason"] == "game-cutoff"
    require((normal or delayed) and cutoff["gameSeconds"] >= 2400 and final_tick >= horn + 2400*30,
            "short replay or missing scheduled disconnect evidence")
    return None, "clock"


def prepare(q):
    read = lambda key: json.loads((q / (key + ".json")).read_bytes())
    plan, archive, ledger = map(read, ("plan", "archive", "ledgers"))
    require(plan["standard"] == STANDARD and plan["cutoffGameSeconds"] == 2400
            and plan["stopGameSeconds"] == 2402 and plan["naturalEndAllowed"] is True,
            "wrong stage")
    raw = q.parent / f"review-r{plan['round']}-{plan['matchId']}-analysis"
    meta = json.loads((raw / "parser-complete.json").read_bytes())
    require(meta["complete"] and plan["matchId"] == archive["matchId"], "archive mismatch")
    horn = meta["hornTick"]
    with (raw / "events.tsv").open(encoding="utf8") as src:
        final, reason = boundary(csv.reader(src, delimiter="\t"), horn, meta["lastTick"], archive["cutoff"])
    if final is None:
        final = first_common_tick(ledger, 2400)
        require(final is not None and 0 <= final-horn-72000 < 30, "missing common 40:00 tick")
    minutes = tuple(m for m in range(5, 41, 5) if horn + m*1800 <= final
                    and (first_common_tick(ledger, m*60) or final+1) <= final)
    require(len(minutes) >= 4 and minutes == tuple(range(5, minutes[-1]+1, 5)),
            "missing common snapshots or no midgame")
    r = mid.calculate(q, minutes, diagnostic_only=True)
    require(r["code"] == plan["code"] and r["matchId"] == plan["matchId"], "wrong match")
    r.update(standard=STANDARD, endTick=final, endReason=reason, horn=horn,
             endSeconds=(final-horn)/30)
    r.pop("numericPass", None)
    return r


def evaluate_batch(rows):
    """Count each eligible decision once per responsibility. No automatic trigger is a verdict."""
    require(bool(rows), "empty batch")
    groups = {k: dict(effective=0, opportunities=0, unknown=0, unavailable=0, rounds=[])
              for k in ("contact", "conversion", "defense")}
    first = rows[0]
    qualified, examples, matches, faults = [], set(), set(), []
    losses = {}
    reviewed = 0
    for n, r in enumerate(rows):
        number = r["round"]
        require(number == first["batchStart"]+n and r["batchStart"] == first["batchStart"],
                "missing or repeated trial")
        require(type(r["qualified"]) is bool and r["standard"] == STANDARD, "wrong stage or status")
        if not r["qualified"]:
            require(r.get("exclusion"), "unexplained exclusion")
            continue
        if qualified:
            require(all(r[k] == qualified[0][k] for k in ("code", "clientBuild", "settings")),
                    "incomparable trials")
        require(r["observedLanes"] == r["settings"]["lanes"], "wrong assignments")
        require(r["matchId"] and r["matchId"] not in matches, "duplicate match")
        matches.add(r["matchId"])
        end = r["endSeconds"]
        require(1200 < end < 2401 and r["endReason"] in
                ("clock", "postgame", "npc_dota_goodguys_fort", "npc_dota_badguys_fort")
                and (r["endReason"] != "clock" or end >= 2400), "missing finish")
        qualified.append(r)
        faults.extend(r["systemicFaults"])
        for cause in set(r["severeObjectiveLosses"]):
            losses.setdefault(cause, []).append(number)
        if r["fullReview"] is True and not r["pendingReview"] and not r["unresolvedFaults"]:
            reviewed += 1
        seen = set()
        for event in r["decisions"]:
            kind, t, outcome = event["choice"], event["seconds"], event["outcome"]
            require(kind in CATEGORIES and outcome in RESULTS and event["evidence"].strip(),
                    "decision needs choice, outcome and evidence")
            category = CATEGORIES[kind]
            require(1200 <= t <= min(end, 2400) and (category,t) not in seen,
                    "duplicate or out-of-period opportunity")
            seen.add((category,t))
            counts = groups[category]
            if outcome in ("unknown", "unavailable"):
                counts[outcome] += 1
                continue
            require(kind != "convert" or t+60 <= end, "truncated 60-second objective window")
            counts["opportunities"] += 1
            if number not in counts["rounds"]:
                counts["rounds"].append(number)
            if outcome == "effective":
                counts["effective"] += 1
                examples.add(kind)
    for g in groups.values():
        num, den = g["effective"], g["opportunities"]
        g.update(rate=num/den if den else None,
                 passed=den >= 4 and len(g["rounds"]) >= 2 and 4*num >= 3*den)
    coverage = {"fight", "withdraw", "convert"} <= examples and bool({"trade","defend"} & examples)
    faults.extend(cause for cause, rounds in losses.items() if len(rounds) >= 2)
    success = len(qualified) >= 3 and all(g["passed"] for g in groups.values())
    return dict(rounds=[r["round"] for r in qualified], qualified=len(qualified), reviewedCount=reviewed,
                categories=groups, effectiveExamples=sorted(examples), systemicFaults=faults,
                stagePass=success and coverage and reviewed == len(qualified) and not faults)


if __name__ == "__main__":
    files = [Path(x) for x in sys.argv[1:]]
    result = (prepare(files[0]) if len(files) == 1 and files[0].is_dir()
              else evaluate_batch([json.loads(f.read_bytes()) for f in files]))
    print(json.dumps(result, ensure_ascii=False, indent=2))
