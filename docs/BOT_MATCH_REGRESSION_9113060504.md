# R167 10-minute side-lane diagnosis (9113060504)

Frozen script revision `f0264f61be5af272fcdab1b1c65df347100fb8f1` (adds diagnostics only); build 6999, source 11286306, 309 files. Private local All Pick, normal spectator, ten Difficult bots, mirror pairs: Radiant DK + Warlock top, WK + Shaman bottom, Sniper mid; Dire mirror across lanes. No FretBots or buffs. Console read back `host_timescale 4` during draft; negative game-clock ticks independently confirm acceleration. Loaded configuration SHA256 `292CC8D96439E34FC38D478A4DF6E2743016A7DAC5E5A43227632E796EA66C08`; bot manifest `FCF46859A8004F08C4AF3BEF6394A3C2E4E3444E6C86AB243F0EE90489823CB1`; original opposing workshop manifest `054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B`. Replay SHA256 `08748C4C8063E4660A7C06C2FF9D443EF86B7C4C769C9F935F97EDAB28F32D52`; console SHA256 `581F9736C78BF21160A8A90AE7DC63BF3EAC075868AF3E26339672D4035BF880`.

Disconnect executed manually, client kept open and original junction/config/workshop restored. Latest replay event 10:26.30 (the first submitted input was blocked and had to be repeated); 10-minute snapshot is preserved but the run is not a strict cutoff pass or full-game result. Replay clock origin 185.76668, tick 5230.

| Game clock | Net worth Radiant:Dire | XP difference | Last hits | Denies | Kills |
|---|---:|---:|---:|---:|---:|
| 5:00.67 | 7,579:8,116 (-537) | -471 | 59:67 | 20:25 | 0:0 |
| 10:00.67 | 11,925:14,699 (-2,774) | -1,420 | 111:160 | 35:57 | 0:1 |

| Ordinary wave gold by receipt position | Radiant:Dire top | Radiant:Dire bottom |
|---|---:|---:|
| 0-5 | 744:980 (-236) | 851:637 (+214) |
| 5-10 | 603:1,800 (-1,197) | 817:1,297 (-480) |

By hero at 10:00.67, net worth/XP/LH: DK 2,263/2,523/18 vs 3,509/2,608/42; WK 2,092/2,075/15 vs 2,771/2,552/30; Sniper 3,297/4,526/44 vs 2,577/4,028/31. Warlock 2,086 vs 2,631 and Shaman 2,187 vs 3,211 in net worth. Top 5-10 largest joined gap is melee gold (189:803); bottom joins 251:553 melee and 46:239 ranged, but 334:251 flagbearer. Do not pool summon and hero gold: 93 of Dire's top ranged gold in 5-10 uniquely joins summons, and 48:267 top / 186:186 bottom could not be uniquely sourced. Neither side lost a T1 before the scoring cutoff in the action log. Exact equipment, tower damage and supply receipts not yet fully joined.

## Decision windows (clock, evidence and first observable break)

1. Top 0:42.87 ranged denied, best allied geometry still 290 beyond own range. Access failed before timing; no evidence of an in-range lethal miss.
2. Bottom 1:13.13 melee denied even with both close at the final sample. Sample HP 100, previously 203; test when own projectile could hit relative to the enemy's, not proximity alone.
3. Top 1:27.43 ranged denied. Warlock was only 46 outside range about four seconds before death, then both backed out. Review damage and visibility before changing the approach thresholds.
4. Bottom 2:17.97 enemy denies ranged at 4 sampled HP, nearest allied gap 192. Forecast whether the lane could stage safely before this window, not after the creep dies.
5. Top 2:47.97 flag denied with an ally geometrically in range and HP 87 at final sample. Check ownership and opponent arrival; range alone is insufficient.
6. Top 3:11.20 Warlock at 93% HP, ranged candidate projected 62 vs 66 damage, but logged `hero-not-ready` and chose a pressure step. Reason includes recent damage, not just HP. Do not remove the gate without checking combat events.
7. Top 3:17.93 Warlock projected 54 vs 66 and was out of range by 32. Initially no staging, but movement put him in range by 3:18.13; he waited through recovery, ordered 3:18.43, released 3:18.73, collected at 3:19.03. Positive control: a veto sample is not a lost creep; post-release `too-late` concerns another hit, not the launched projectile.
8. Bottom 3:33–3:52 allied duo waited out of range; at 3:49.97 Shaman's target was 612 vs 400 range, and even the projected impact would leave 341 vs 67 damage. No current viable last-hit step at that sample. Diagnose pre-wave stance/pressure, not a missed lethal dispatch.
9. Bottom 4:29.40 ranged died to friendly tower, allied gap 6 and prior HP 42. Audit release deadline vs tower projectile; classify as a timing candidate, not a failed order.
10. Top 5:03.50 flag denied with gap -61 and HP 126. Enemy won a contested hit; damage/flight order needed before claiming a fault.
11. Bottom 5:56.00 WK's spell secured a flagged creep; at 6:32.27 a different siege creep died to tower while allied geometry was available, sampled HP 206. Preserve successful spell use; audit no lethal shot vs missing prep separately.
12. Top 8:22.20 DK used TP, landed on bottom at 8:26.27, with the cover plan explicitly assigning him to bottom at 8:22.03. Top ranged denied at 8:40.80 with both out, and again at 9:00.93 with only Warlock near. The first proven break is source-lane coverage during this rotation; the TP did answer a live assignment, so whether its gain justified the cost still needs auditing.
13. Bottom 8:29.23 and 8:32.63 WK and Shaman used TP, then the 8:48.20 flag and 8:50.90 ranged went to tower/creeps, both allies out. Check the last safe time to stagger reset; watching both at the fountain does not show whether earlier HP losses made both departures necessary.

Only counted death: allied Warlock, 8:26.03, enemy Shaman auto after visible WK stun/attacks and Shaman Ether Shock (179 at 8:21.33). Warlock did apply Shadow Word at 8:20.57; tower aura reached 8:22.37 but did not end pursuit. DK's cross-map channel overlapped it; this does not establish that staying would have saved him. Strict stationary audit: 11 candidates (3 no target, 3 using abilities/items, 3 near enemies without auto, 1 in geometry without auto, 1 fountain); 2 short, 18 slow movement, no strict team overlap in the audit. In-range Warlock 1:02–1:14 needs opponent denial and attack-windup check; bottom 3:33–3:52 no attack and Shaman healed 110, bottom Shaman 4:29–4:45 healed 145 without nearby wave, WK 6:03–6:15 healed 200 behind tower. Warlock 2:03–2:15 used Wand/links, 2:54–3:04 cast links, and 9:49–9:59 dealt 533 via activity during Upheaval; these are not idle solely because position was unchanged.

`LANE-STEP-DIAG`: active trace loaded in live play and distinguishes three hero-readiness samples from 82 no-shot-window samples by 10:00, plus four deferred core routes and one different candidate. Samples are not independent opportunities; no Shaman case showed an actionable step veto matching the exact R166 flag geometry. Do not mark fixed. Next candidate investigation: why a valid bottom cover plan pulled DK away while top lost both laners, and whether a cheaper nearby responder could have met the actual deadline. Compare damage prevented and attendance at both towers before changing selection; keep emergency saves eligible.
