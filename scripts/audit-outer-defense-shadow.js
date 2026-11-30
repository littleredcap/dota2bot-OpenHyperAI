// Read-only R103 audit; never treats the legacy order API as an arrival.
'use strict';
const fs = require('node:fs');

function audit(text) {
    const rows = [], receipts = new Map(), incomplete = {};
    const broken = [];
    for (const line of text.split(/\r?\n/)) {
        const prefix = line.match(/\[OHA engine\] (\d+\.\d+) p=(\d+) \S+ (outer-plan|outer-tp) .*? pos=-?\d+,-?\d+ (.*)$/);
        if (!prefix) continue;
        const [,t,id,type,body] = prefix;
        if (type === 'outer-plan') {
            const plan = body.match(/^ready old=(\S*) new=(\S*) inputs=(\S*)!$/);
            if (plan) rows.push({time:Number(t), id:Number(id), old:plan[1], next:plan[2], inputs:plan[3]});
            else {
                const reason = body.split(' ')[0] || 'malformed';
                incomplete[reason] = (incomplete[reason] || 0) + 1;
            }
            continue;
        }
        const [phase,key,...value] = body.trim().split(/\s+/);
        const order = receipts.get(key) || {key, phases:{}};
        if (order.phases[phase]) broken.push({key, phase});
        order.phases[phase] = {time:Number(t), value};
        receipts.set(key,order);
    }
    const seen = new Map();
    for (const row of rows) {
        const key = Math.floor(row.time/2)+' '+row.inputs;
        const same = seen.get(key) || {ids:new Set(), outputs:new Set(), hasJob:false};
        same.ids.add(row.id);
        same.outputs.add(row.next);
        same.hasJob ||= row.next !== '';
        seen.set(key,same);
    }
    const groups=[...seen.values()].filter(g=>g.ids.size>1);
    const counts = {submitted:0, channel:0, landedNearRequest:0, unresolved:0, orphans:0};
    for (const order of receipts.values()) {
        const p=order.phases;
        if (!p.submitted) {counts.orphans++; continue;}
        counts.submitted++;
        if (p.channel) counts.channel++;
        if (p.channel && p['landed-near-request'] && p.submitted.time<=p.channel.time
            && p.channel.time<=p['landed-near-request'].time) counts.landedNearRequest++;
        else counts.unresolved++;
    }
    return {samples:rows.length, equalInputGroups:groups.length,
        equalInputActionGroups:groups.filter(g=>g.hasJob).length,
        equalInputDisagreements:groups.filter(g=>g.outputs.size>1).length,
        incomplete, counts, broken, receipts:[...receipts.values()]};
}
module.exports={audit};
if (require.main===module) {
    const file=process.argv[2];
    if (!file) {console.error('Usage: node scripts/audit-outer-defense-shadow.js <console.log>');process.exitCode=2;}
    else console.log(JSON.stringify(audit(fs.readFileSync(file,'utf8')),null,2));
}
