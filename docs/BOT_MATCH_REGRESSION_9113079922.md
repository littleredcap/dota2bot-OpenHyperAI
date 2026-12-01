# R168 side-lane 10-minute screen (9113079922)

Frozen behavior `dd344aa02985f43e6944873be42b8392ae033adb`; 7.42 / build 6999 / Source 11286306. Private local normal-spectator mirror lobby, both Difficult, ten bots, no FretBots/Buff, both sides Sniper mid, DK/Warlock offlane and WK/Shaman safelane. Confirmed console readback 4x before horn, not four wall-clock times under heavy frames. 5/10 samples complete. Manual disconnect, replay last event 10:07.93; 7.93 seconds after cutoff, not an on-time or 15-minute/full-game result. Client remains open; original junction, override and workshop restored.

309-file manifest SHA256 `E13879F8C0110248C0D1CFCC5358BE0AD65C1F9532F917AD37640083D15697B3`; override `292CC8D96439E34FC38D478A4DF6E2743016A7DAC5E5A43227632E796EA66C08`; opponent original manifest `054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B`. Replay SHA256 `2389EE83FD9E6FF2160E47B4776376F06F227F09C47A1ED8FC982B45D77D60C5`, console `7DE97CBB596C65440821C58EB2D34CD7861BB7DA78C0672135F78FB7A465B510`. Replay origin 254.03334, tick 5232.

| Game clock | Net worth Radiant:Dire | XP delta | LH | Deny | Kills |
|---|---:|---:|---:|---:|---:|
| 5:00.60 | 8,299:8,556 (-257) | +130 | 66:68 | 17:21 | 1:1 |
| 10:00.60 | 12,671:14,771 (-2,100) | -917 | 121:157 | 35:52 | 1:3 |

| Ordinary gold by receipt location | Top Radiant:Dire | Bottom Radiant:Dire |
|---|---:|---:|
| 0-5 | 1,200:1,038 (+162) | 1,012:569 (+443) |
| 5-10 | 955:1,356 (-401) | 880:1,192 (-312) |
| 0-10 | 2,155:2,394 (-239) | 1,892:1,761 (+131) |

10-minute hero net worth/XP/LH, compare same heroes across opposite lanes: DK 3,163/2,793/44 vs 3,193/3,206/33; WK 2,371/2,267/22 vs 2,854/2,967/27; Sniper 2,763/4,514/31 vs 3,336/4,368/44. Warlock 1,912/2,505/9 vs 2,796/2,770/20; Shaman 2,462/2,994/15 vs 2,592/2,679/33. No T1 fell. T1 final HP (top/mid/bottom) Radiant 1,352/1,570/1,503 vs Dire 1,800/1,560/1,800, compared with R167 Radiant 1,590/1,660/1,126. The top tower degraded while bottom HP rose; neither one cast nor one replay proves better protection. Ordinary receipts do not include unrelated spend/income; exact inventory, spell mana budget, courier receipts and unjoined source details remain open.

## Decision windows

1. Bottom 0:50.10 WK's Hellfire secures ranged creep, retaining useful examples of a spell converting a window.
2. Bottom 1:16.57 ranged dies to creeps, gap 161 and sampled HP 111; check how long a short safe approach was available.
3. Bottom 2:24.70 WK dies; next ranged dies at 2:26.93 with both laners out (gap 2,433). Separate safety before death from replacement coverage.
4. Top 3:20.47 ranged dies to creeps within allied attack geometry; sample HP 92 does not prove a feasible attack in time.
5. Top 3:45.87 and 4:26.80 are independent ranged denies, nearest allied gaps 274 and 324. Review wave preparation and what kept the pair from a safe edge, not attack damage.
6. Top 4:30.60-4:42.60 DK remains within geometry of creeps. Replay idle check finds nearby units and HP loss; no credited attack in this segment. Check actual health predictions and target matches before claiming there was a lethal opportunity.
7. Top 4:56.37 flag dies to allied units at sampled 13 HP with ample allied attack geometry. Test whether a queued swing, allied damage or ownership displaced the opportunity.
8. Bottom 5:37.93 flag denied with gap 503, then ranged 5:57.70 dies to creeps with gap 298. Nearby but in-range action not established; 5:41-5:52 pair held still near enemy and outside own ranges.
9. Top 6:20.23 handoff marker, 6:20.30 Dragon Knight orders `held-wave` with `staged=true`, 6:20.57 actual spell release; 6:20.80-6:21.07 four enemy creeps took 160/148/160/160 and DK collected one melee. Two ranged were denied at 6:22.70 and 6:23.70; sampled 18 and 54 HP, closest allied deficits 401 and 253. Good clear, poor follow-through. Marker alone cannot identify the newly fixed in-range primary branch vs the existing alternate-group branch.
10. Top 6:44.47 melee denied despite allied geometry; support had just died to WK + Shaman focus and skeletons. Determine whether DK's timing or the preceding lost support was the first break.
11. Bottom 7:13.17 Shaman staging receipt, Ether Shock hit four at 7:13.63, then ranged was denied at 7:14.70 (gap 131 sampled); siege later died to own tower 7:22.83. Do not disallow the whole cast; account for its threat reduction as well as the finishing window.
12. Bottom 9:12.90 new marker; Ether Shock 9:13.80 hit three melee and a ranged, ranged was subsequently denied 9:15.13. Repeat class: ranged left inside a denial window, neither hero close enough at the last snapshot. Review candidate position and who can finish; no inference that the skill was always the wrong action.
13. Top 9:55.87 flag lost to tower while ally was in geometry (sampled HP 96). Check race against tower flight; cannot classify as a missed order without aim and launch evidence.

All four counted deaths: 2:24.70 Radiant WK (enemy Warlock is combat-log killer, cause label Vampiric Spirit; not a resurrection count); 2:30.97 Dire Warlock (Radiant Shaman Ether Shock); 6:41.97 Radiant Warlock (WK attacks, stuns, enemy Shaman hits and skeleton damage); 9:59.80 Radiant Shaman (enemy DK Dragon Tail at 9:58.60, then physical hit). Stationarity audit: 9 strict candidates (three active skills/item, three near enemy without auto, one in asset geometry, one fountain, one while tower pressured); four short and 13 drift, one simultaneous pair. In addition to DK at 4:30 and the bottom pair at 5:41, review DK behind top tower 7:00–7:12 (79 tower HP lost), Shaman behind bottom tower 6:47–7:07 with targets still out of range, plus fountain/reset. Warlock's 1:11 and 1:57 stationary links dealt recorded damage; 5:55 used Wand and healed. Remaining drift cases are candidates, not counted as proven stalls.

`TOWER-CAST-HANDOFF`: candidate marked, real release and wave contact verified; patch-only branch activation and causal tower benefit not isolated in this replay. Both lanes won 0-5 ordinary receipts, both lost 5-10: do not promote to the 15-minute frozen run on this result. Next issue: compare spell selection and intended follow-through for high-value creeps that survive a defensive AoE without a nearby finisher. Preserve necessary emergency damage and already-verified spell last hits.
