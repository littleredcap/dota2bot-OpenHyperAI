"""Offline R371-R373 bounty observations. No client or source edits.
Run python -B verify_bounty_r371_r373.py DIR JARS GROOVY > check.json
DIR holds the six original .dem and console.<id>.log files, flat or under
r<round>-xingyi-regen-refill/. JARS holds the five named replay libraries.
GROOVY is groovy-4.0.29.jar. Use JDK 25.0.3. Compare parsed JSON values.
"""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys

TRIALS = [
    (371, 9137374829, 4390, 'c8e91edfc7a97d8a8d9b307a50a40a4d0093b2ee'),
    (372, 9137420572, 4414, 'b510303830f7aeaa6108167604dec29ec7541e09'),
    (373, 9137472425, 4424, '44de43abdae6da1064769a7e3353aa348bf81a46'),
]
LIBS = ['clarity-5.0.1.jar', 'clarity-protobuf-7.1.jar', 'fastutil-core-8.5.12.jar',
        'slf4j-api-2.0.17.jar', 'snappy-java-1.1.10.7.jar']
# Horn ticks are taken from the game-state-5 marks of the three replay exports.
# Scan every game tick. Compress unchanged lists after collecting explicit checks.
SCAN = r"""
import skadistats.clarity.model.*
import skadistats.clarity.processor.entities.*
import skadistats.clarity.processor.runner.*
import skadistats.clarity.source.MappedFileSource
@UsesEntities
@groovy.transform.CompileStatic
class Bounty {
    static Object prop(Entity e, String field) {
        var f=e.getFieldPathForName(field)
        if (f == null) throw new IllegalStateException(field)
        return e.getPropertyForFieldPath(f)
    }
    static double coord(Entity e, String axis) {
        return (((Number)prop(e,"CBodyComponent.m_cell"+axis)).intValue()-128)*128 +
            ((Number)prop(e,"CBodyComponent.m_vec"+axis)).doubleValue()
    }
    static void sample(Context ctx, int expected) {
        int tick=ctx.getTick()
        if (tick!=expected) throw new IllegalStateException("tick mismatch "+tick)
        def entities=ctx.getProcessor(Entities.class)
        List<String> a=new ArrayList<>()
        for (Entity e:entities.stream().filter(x->x.isActive()).filter(x->x.getDtClass().getDtName().equals("CDOTA_Item_Rune")).toList()) {
            if (((Number)prop(e,"m_iRuneType")).intValue()!=5) continue
            a.add(String.format(Locale.ROOT,"%d,%d,5,%.5f,%s,%s,%.5f,%.5f", e.getIndex(),e.getHandle(),
                prop(e,"m_flRuneTime"),prop(e,"m_nMapLocationTeam"),prop(e,"m_szLocation"),coord(e,"X"),coord(e,"Y")))
        }
        Collections.sort(a)
        System.out.println(tick+" "+String.join(" ",a))
    }
}
int horn=Integer.parseInt(args[1])
try (var file=new MappedFileSource(args[0])) {
    var runner=new ControllableRunner(file)
    try {
        runner.runWith(new Bounty())
        int t=horn+172*30
        runner.seek(t)
        while (true) {
            Bounty.sample(runner.getContext(),t)
            if (t>=horn+601*30) break
            runner.tick()
            ++t
        }
    } finally { runner.halt(); runner.join() }
}
"""


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def extract(demo, horn, cp, checks):
    command = ['java', '-XX:-UsePerfData', '-cp', cp, 'groovy.ui.GroovyMain',
               '-e', SCAN, str(demo), str(horn)]
    out = subprocess.run(command, check=True, capture_output=True, text=True).stdout
    all_ticks, catalog = {}, {}
    for line in out.splitlines():
        raw_tick, *entries = line.split()
        ids = []
        for entry in entries:
            i, handle, kind, spawn, team, loc, x, y = entry.split(',')
            row = [int(handle), int(kind), float(spawn), int(team), loc, float(x), float(y)]
            if catalog.setdefault(i, row) != row:
                raise ValueError('changed rune identity within a trial')
            ids.append(int(i))
        all_ticks[int(raw_tick)] = sorted(ids)
    assert list(all_ticks) == list(range(horn+172*30, horn+601*30+1))
    keep = {horn + round(t*30) for t in [172, 180, 240, 360, 480, 540, 600, 601, *checks]}
    for t, ids in all_ticks.items():
        if t-1 in all_ticks and ids != all_ticks[t-1]:
            keep.update((t-1, t))
    return catalog, [[t, round((t-horn)/30, 3), all_ticks[t]] for t in sorted(keep)]


def traces(log, n):
    excerpts, bids = [], 0
    for number, line in enumerate(log.read_bytes().split(b'\n'), 1):
        if b'[XY rune]' not in line:
            continue
        d = dict(re.findall(r'(\w+)=([^\s]+)', line.decode('utf8', 'replace').split('[XY rune]')[-1]))
        t, hero = float(d['t']), d['hero'].removeprefix('npc_dota_hero_')
        if t >= 172 and d['rune'] in ('2', '3') and d['event']=='bid':
            bids += 1
        if not ((n==371 and hero=='sniper' and 579<=t<581)
                or (n==373 and hero=='shadow_shaman' and 572.5<=t<578.1)
                or (n==373 and hero=='dragon_knight' and 233<=t<241)
                or (n==372 and 0<=t<1 and d['rune']=='3' and d['event']=='pickup-submitted')):
            continue
        excerpts.append([number, t, hero, d['event'], int(d['mode']), int(d['rune']), int(d['status']),
                         float(d['distance']), float(d['deadline']), d['phase'], int(d['action']),
                         int(d['queued']), *map(int, d['pos'].split(','))])
    return excerpts, bids


def main(root, jars, groovy):
    libs = [groovy, *(jars / name for name in LIBS)]
    cp = os.pathsep.join(str(p) for p in libs)
    result = dict(
        scope="7.42 build 7029. Active CDOTA_Item_Rune with m_iRuneType=5 only. Replay entities are not Bot visibility.",
        procedure="python -B verify_bounty_r371_r373.py DIR JARS GROOVY > check.json",
        runtime="JDK 25.0.3, Groovy 4.0.29, Clarity 5.0.1",
        sha256={p.name: sha(p) for p in libs},
        runeScriptBlob="5933b1bd3396a36edf6e92cc872d3d604185eb29",
        samples="Clarity ControllableRunner. All ticks from 172 to 601s inclusive. Keep changes with preceding tick, calibration points and selected trace windows. Seconds=(tick-hornTick)/30. Log uses DotaTime, allowing frame offsets.",
        coord="CBodyComponent (m_cell-128)*128+m_vec for X/Y",
        stateFields=["tick", "seconds", "activeEntityIndices"],
        catalogByEntityIndex=["handle", "m_iRuneType", "m_flRuneTime", "m_nMapLocationTeam", "m_szLocation", "x", "y"],
        traceFields=["line", "seconds", "hero", "event", "mode", "rune", "status", "distance", "deadline", "phase", "action", "queued", "x", "y"],
        limits="status=1 accepted by this script. released/no-task use nil candidate and synthetic -1. Native rejection reason, rune location visibility and pickup order target are unavailable. Bid counts refer only to printed traces.",
        trials=[])
    for n, match, horn, code in TRIALS:
        folder=root/f'r{n}-xingyi-regen-refill'
        if not folder.exists():
            folder=root
        demo, log=folder/f'{match}.dem', folder/f'console.{match}.log'
        target = {371:[579.600,579.767], 372:[577.733], 373:[233.433,238.033,577.667,577.700,577.733,578.067]}[n]
        catalog, states=extract(demo, horn, cp, target)
        xy, bids=traces(log, n)
        result['trials'].append(dict(round=n, matchId=str(match), behavior=code, hornTick=horn,
              sha256={f.name:sha(f) for f in (demo,log)}, catalog=catalog, states=states,
              printedBountyBidsAfter172=bids, traces=xy))
    print(json.dumps(result,ensure_ascii=True,separators=(',',':')))


if __name__ == '__main__':
    main(*map(Path, sys.argv[1:]))
