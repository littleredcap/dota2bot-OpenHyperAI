"""Read-only companion to calculate_tactical. Never writes a formal score."""
import argparse
import json
import statistics
import sys
from collections import Counter
from pathlib import Path

from calculate_tactical import evaluate_batch
from calculate_mirror_lane import require

KINDS = {"fight": "接战", "withdraw": "拖撤", "team": "协作", "resource": "资源交换"}
RESULTS = {"effective": "有效", "reasonableFailure": "合理失败", "error": "失误",
           "unknown": "证据不足", "unavailable": "无机会"}
SEGMENTS = ("10-15", "15-20", "20-25")
FIELDS = ("NetWorth", "HeroKillGold", "CreepKillGold", "BuildingGold", "TotalEarnedXP")


def read(path):
    return json.loads(path.read_bytes())


def interval(t):
    require(600 <= t < 1500, "decision outside [10,25)")
    return SEGMENTS[int((t-600)//300)]


def decisions(game, notes):
    for key in ("round", "matchId", "code"):
        require(game[key] == notes[key], "wrong annotation source")
    rows = []
    seen = set()
    for source, data in (("formal", game["decisions"]), ("review", notes["observations"])):
        for e in data:
            t, k, outcome = e["seconds"], e["choice"], e["outcome"]
            if source == "formal":
                if not 1200 <= t < 1500:
                    continue
                require(k in ("fight", "withdraw", "convert", "defend", "trade"), "unknown formal choice")
                if k in ("convert", "defend", "trade"):
                    k = "resource"
            else:
                require(t < 1200 or k == "team", "20–25 decisions must come from the formal review")
            require(t <= game["endSeconds"] and k in KINDS and outcome in RESULTS and e["evidence"].strip(),
                    "bad review row")
            key = (t, k, e["choice"])
            require(key not in seen, "duplicate observation")
            seen.add(key)
            rows.append(dict(e, dimension=k, source=source, segment=interval(t)))
    return sorted(rows, key=lambda x: x["seconds"])


def capture(game, notes, trial):
    """Snapshot common creep-gold anchors before local raw data rotation."""
    archive = read(trial / "archive.json")
    require(str(archive["matchId"]) == str(game["matchId"]), "wrong trial")
    by_tick = {}
    for r in read(trial / "ledgers.json"):
        if r["tick"] > game["endTick"]:
            continue
        pair = by_tick.setdefault(r["tick"], {})
        key = str(r["team"])
        require(key not in pair and len(r["players"]) == 5, "bad ledger")
        pair[key] = sum(p["m_iCreepKillGold"] for p in r["players"])
    ticks = sorted(t for t, a in by_tick.items() if set(a) == {"2", "3"})
    points = {}
    for e in decisions(game, notes):
        for sec in (e["seconds"], e["seconds"]+60):
            target = game["horn"] + round(sec*30)
            tick = next((k for k in ticks if target <= k < target+30), None)
            if tick is not None:
                points[tick] = by_tick[tick]["2"] - by_tick[tick]["3"]
    return dict(notes, commonCreepGold=sorted(points.items()), replaySha256=archive["replaySha256"])


def context(game, row, anchors):
    t = row["seconds"]
    rotation = game["rotation"]
    def at(s):
        target = game["horn"] + round(s*30)
        return next((n for k, n in anchors if target <= k < target+30 and k <= game["endTick"]), None)
    left, right = at(t), at(t+60)
    deaths = [i for s, i in rotation["deaths"] if t < s <= t+20]
    towers = [("我" if "goodguys" in k else "敌")+k.split("tower")[-1]
              for s, k in rotation["buildings"] if t < s <= t+60 and "tower" in k]
    return dict(deaths20=[sum(i//5 == team for i in deaths) for team in (0, 1)]
                if t+20 <= game["endSeconds"] else None,
                towers60=towers if t+60 <= game["endSeconds"] else None,
                creep60=right-left if left is not None and right is not None else None)


def counts(rows):
    groups = {}
    for segment in SEGMENTS:
        groups[segment] = {}
        for kind in KINDS:
            c = Counter(w["outcome"] for w in rows if w["segment"] == segment and w["dimension"] == kind)
            groups[segment][kind] = dict(eligible=c["effective"] + c["reasonableFailure"] + c["error"],
                                         **{r:c[r] for r in RESULTS})
    return groups


def report(games, evidence):
    # Reuse the existing chronology and version checks. Its output is untouched.
    evaluate_batch(games)
    all_rows, records, missing = [], [], []
    for g in games:
        if not g["qualified"]:
            continue
        prefix = evidence / f"xingyi-r{g['round']}"
        file = Path(str(prefix)+"-intervals.json")
        if not file.exists():
            missing.append(g["round"])
            continue
        notes = read(file)
        plan = read(Path(str(prefix)+"-plan.json"))
        require(notes["replaySha256"] == plan["replaySha256"], "different replay")
        values = read(Path(str(prefix)+"-independent.json"))
        require(all(values[k] == g[k] for k in ("round", "matchId", "code", "horn")), "wrong ledger")
        rows = decisions(g, notes)
        for row in rows:
            row.update(context(g, row, notes["commonCreepGold"]))
        all_rows.extend(rows)
        records.append(dict(round=g["round"], matchId=g["matchId"], counts=counts(rows),
                            rows=rows, segments=values["segments"], shield=notes["shield"]))
    medians = {}
    for key in SEGMENTS:
        available = [r["segments"][key] for r in records if key in r["segments"]]
        medians[key] = dict(samples=len(available), **{
            f: statistics.median([r[f] for r in available]) if available else None for f in FIELDS})
    return dict(batchStart=games[0]["batchStart"], missing=missing, records=records,
                medians=medians, counts=counts(all_rows))


def markdown(data):
    out = [f"# 从第{data['batchStart']}局开始的长局独立复盘", "",
           "仅作诊断。按决策起点分段，20–25 分直接引用正式记录，守塔、侧线交换和目标转化归入资源交换。协作独立观察，不与其他行相加。合理失败计入可评次数，无机会和证据不足另列。", "",
           "已补评 " + str(len(data["records"])) + " 局。" + ("缺资料局号 " + str(data["missing"]) + "。" if data["missing"] else ""), "",
           "## 分段变化中位数", "", "|分钟|局数|净值差变化|击杀金|兵金|建筑金|经验|",
           "|---|---:|---:|---:|---:|---:|---:|"]
    fmt = lambda n: "未知" if n is None else f"{n:+g}"
    for seg, v in data["medians"].items():
        out.append("|"+"|".join([seg, str(v["samples"]), *[fmt(v[f]) for f in FIELDS]])+"|")

    def table(summary):
        out.extend(["", "|分钟|维度|可评|有效|合理失败|失误|证据不足|无机会|",
                    "|---|---|---:|---:|---:|---:|---:|---:|"])
        for seg, group in summary.items():
            for k, c in group.items():
                out.append("|"+"|".join([seg, KINDS[k], str(c["eligible"]), *[str(c[o]) for o in RESULTS]])+"|")

    out += ["", "## 批次合计"]
    table(data["counts"])
    out += ["", "以下伤亡为起点后 20 秒全图真实阵亡（我/敌），排除重生。后两列为 60 秒全图兵金差变化及倒塔，取起点与期末首个共同账本，top、mid、bot 分别指上中下。仅作背景，窗口可重叠，不能加总或归功于当地小队。时间不足记未知。正式记录标 ※。", ""]
    for r in data["records"]:
        out += [f"## [第{r['round']}局](BOT_MATCH_REGRESSION_{r['matchId']}.md)", "", r["shield"]]
        table(r["counts"])
        out += ["", "|起点|维度|判断|依据|阵亡|兵金|倒塔|", "|---|---|---|---|---|---:|---|"]
        for w in r["rows"]:
            t = w["seconds"]
            tag = KINDS[w["dimension"]] + ("※" if w["source"] == "formal" else "")
            deaths = "/".join(map(str, w["deaths20"])) if w["deaths20"] is not None else "未知"
            towers = ("、".join(w["towers60"]) or "无") if w["towers60"] is not None else "未知"
            note = w["evidence"].replace("|", "／").replace("\n", " ")
            out.append(f"|{int(t//60)}:{t%60:04.1f}|{tag}|{RESULTS[w['outcome']]}|{note}|{deaths}|{fmt(w['creep60'])}|{towers}|")
        out.append("")
    return "\n".join(out).rstrip()+"\n"


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("games", type=Path, nargs="+", help="ordered formal midgame JSON files")
    cli.add_argument("--capture", nargs=2, type=Path, metavar=("NOTES", "TRIAL_DIR"))
    cli.add_argument("--output", type=Path, help="new JSON or markdown file")
    args = cli.parse_args()
    games = [read(p) for p in args.games]
    if args.capture:
        require(len(games)==1, "capture one match at a time")
        notes, trial = args.capture
        result = json.dumps(capture(games[0], read(notes), trial), ensure_ascii=False, indent=2)+"\n"
    else:
        result = markdown(report(games, args.games[0].parent))
    if args.output:
        with args.output.open("x", encoding="utf8") as stream:
            stream.write(result)
    else:
        sys.stdout.buffer.write(result.encode("utf8"))
