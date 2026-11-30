'use strict';
const assert=require('node:assert/strict');
const {audit}=require('../scripts/audit-outer-defense-shadow');
const row=(t,id,type,body)=>`[VScript] [OHA engine] ${t} p=${id} npc_dota_hero_dragon_knight ${type} mode=12 desire=0.540 action=1 q=0 pos=-123,456 ${body}`;
const result=audit([
    row('1282.23',4,'outer-plan','ready old=mid:2:4 new=mid:2:clear@walk+1.00 inputs=d:x:1!'),
    row('1282.30',2,'outer-plan','ready old=mid:2:4 new=mid:2:clear@walk+1.00 inputs=d:x:1!'),
    row('1282.35',3,'outer-plan','ready old=mid:2:4 new= inputs=d:x:1'),
    row('1282.37',3,'outer-plan','unresolved-active-anchor 0'),
    row('1282.00',4,'outer-tp','submitted 4:1282.000 planned tower1_mid tower1_mid -123 456'),
    row('1282.17',4,'outer-tp','channel 4:1282.000'),
    row('1287.17',4,'outer-tp','landed-near-request 4:1282.000 -124 454 5.00'),
    row('1300.17',4,'outer-tp','submitted 4:1300.170 routine tower1_mid tower1_mid -123 456'),
    row('1300.48',4,'outer-tp','no-channel-sampled 4:1300.170')
].join('\n'));
assert.equal(result.samples,2);
assert.equal(result.equalInputGroups,1);
assert.equal(result.equalInputDisagreements,0);
assert.deepEqual(result.counts,{submitted:2,channel:1,landedNearRequest:1,unresolved:1,orphans:0});
assert.deepEqual(result.incomplete,{ready:1,'unresolved-active-anchor':1});
console.log('Outer defense receipt and equal-input audit regression passed');
