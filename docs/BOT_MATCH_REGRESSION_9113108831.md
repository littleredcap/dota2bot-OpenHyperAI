# R169 ten-minute side-lane screen (9113108831)

Frozen behavior `e8635fd3c0a69bcf8f7bea8db7ad53657ac4f94f`, build 6999/source 11286306. Private local mirror, ten Difficult bots, ordinary spectator, no FretBots/Buff. Actual pairs: Radiant DK/Warlock upper, WK/Shaman lower, Sniper mid, mirrored versus Dire. Four times read back during draft; prehorn clock corroborates. Manual disconnect after both cutoff samples: replay last event 10:03.47; do not pass it off as an exact cutoff, 15-minute or full-game result. All original files and junction restored, client left open.

309-file SHA256 `96F177F4DD9367918E6169C187B64A4B17273024588E8DB0F3105781F983BF58`; override `292CC8D96439E34FC38D478A4DF6E2743016A7DAC5E5A43227632E796EA66C08`; workshop original manifest `054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B`; replay `1A214A372F8012C1D2E4FD6F20776576CD08CA4F50892EEBBAC66D791CB40141`; console `FDE02DE1744B60EB5670EFC898D38EB3F50ECFB4614FF0DC2148A13635477277`. Replay origin 186.76668, tick 5230.

| Game time | NW R:D | XP delta | Last hits | Denies | Kills |
|---|---:|---:|---:|---:|---:|
| 5:00.67 | 7,477:9,031 (-1,554) | -178 | 60:73 | 17:24 | 0:0 |
| 10:00.67 | 11,985:15,987 (-4,002) | -1,733 | 114:175 | 24:60 | 1:2 |

| Ordinary gold by receipt location | Top R:D | Bottom R:D |
|---|---:|---:|
| 0-5 | 708:1,379 (-671) | 878:563 (+315) |
| 5-10 | 1,070:1,695 (-625) | 380:1,901 (-1,521) |
| 0-10 | 1,778:3,074 (-1,296) | 1,258:2,464 (-1,206) |

At 10:00 NW/XP/LH by mirror hero, not lane assignment: DK 2,785/3,013/26 vs 3,584/2,709/43; WK 2,162/2,655/19 vs 3,118/3,062/22; Shaman 1,711/2,285/13 vs 3,301/3,479/43; Warlock 2,048/2,652/13 vs 2,602/2,684/23; Sniper 3,279/4,339/43 vs 3,382/4,743/44. Final T1 HP R top/mid/bot 1,639/1,669/1,465 vs D 1,800/1,725/1,700. No tower fell. Gold origin beyond ordinary hero receipt position, supply delivery and equipment details are not established by these totals.

## Decision windows

1. Top 0:47.23 ranged denied, gap 195, sampled 34 HP: no proof allied safe path before denial.
2. Bottom 0:50.03 ranged goes to a nonhero despite a gap of -15 and sampled 58 HP; check prediction and release rather than attributing to walking.
3. Top 1:40.53 (gap 87, 68 HP) and 1:48.73 (gap -80, 60 HP) ranged denies: geometry distinguishes reaching the wave from timing; not necessarily the same root cause.
4. Top 2:38.87 flag denied while already in allied geometry (-88, 72 HP). Need projectile-race evidence.
5. Bottom 3:42.70 flag denied at 55 sampled HP, closest step 146. Review earlier stance and coverage, not just the last moment.
6. Top 4:52.93 flag goes to tower at 62 sampled HP with both approach geometry and an opposing cooldown to review; trace exact tower flight before claiming a safe shot.
7. Bottom 5:40.23 flag denied at 30 HP, gap 235; by 6:22.20 ranged gap is 1,314. More than one wave lost before a candidate swing.
8. Bottom 6:54.23 allied tower kills flag following WK projectile hit at 6:54.13. A lethal spell was not guaranteed by the projectile's presence.
9. Top 7:54.97 flag goes to tower at 26 sampled HP, although allied geometry was available; bottom 7:49.23 ranged also goes to tower with gap 280. Separate tower timing from access.
10. Bottom 8:13.70 Shaman selects a 23-HP in-range melee at 384/400, 8:14.23 actual attack collects it. Positive control for preserving direct last hits.
11. Top 9:42.30 DK queues flag attack, Warlock Upheaval damages it at 9:42.97, DK gets the last hit at 9:43.03. Existing ranked in-range policy executes.
12. Top 9:48.00 DK orders to clear a ranged creep at 531/500 and 159 HP, then tower gets it at 9:49.10. This was not authenticated as a viable one-hit at order time. No evidence the new safe-step priority should override the existing choice.

Counted deaths: allied Warlock 7:17.43 (Dire WK Hellfire), enemy Shaman 8:19.60 (Radiant DK), allied Warlock 9:14.30 (Dire ranged creep terminal damage, not necessarily the engagement cause). First 5 minutes no deaths yet top already behind 671 ordinary wave gold. The larger late lower-lane deficit is not explained by deaths in that lane. Prioritize lost lower-lane coverage, then explain the top's contested timing windows independently.

No `side-tower-value-step` order by the 10-minute cutoff. Nine existing tower attack-order receipts were observed; a no-trigger match is not a strategy pass, and this match does not isolate the cause of the much worse team score. Keep the immediate-hit and siege guardrails. Next review: compare lower-lane commitment/coverage from minute 5 while tracing the new step gates, not repeated re-tuning on a non-trigger.

## Replay inventory audit: why Shaman walked back

The replay's hero handles identify Radiant Shadow Shaman as team 2/player ID 8, even though the bot-side trace labels him p=4. The real slot 15 scroll and supply slots show:

| Clock | Recorded before or after reset | Slot 15 cooldown remaining |
|---|---|---:|
| 6:03.67 | No Tango or Salve, only a ready 3-charge Stick; 153 mana | 0.0 s |
| 6:04.67 | Scroll channel in progress; mana dropped from 153 to about 80 | 79.4 s |
| 6:07.67 | At fountain: Stick spent, three new Tangos arrive in inventory | Slot empty in this sample |
| 6:15.67 | Replacement scroll has 1 charge; 406 mana and full HP, leaving base | 68.24 s |
| 6:36.67 | Walking, 495 mana, three Tangos | 47.24 s |
| 7:23.67 | 1 Tango; Wand 6.10 s cooldown; still under 30 percent HP | 0.24 s |
| 7:24.67 | Second home trip underway; the replacement scroll shares cooldown | 79.3 s |
| 7:35.67 | 484 mana, 1 Tango, walking out after recovering | 68.24 s |
| 7:57.67 | 495 mana, 1 Tango; still moving back to bottom | 46.24 s |

At 6:03.53 the courier with stash value 150 was recalled; the log does not identify that cargo, and the actual inventory proves no Tango/Salve had arrived. At 6:05 the supply gate recorded no safe tower. The available 3-charge Stick does not establish that Shaman could safely stay. During the second retreat the last Tango charge still existed, but he had already used Tango and Wand and fell to 219/830. Do not use this as evidence to block a real escape.

The inability to teleport back is confirmed, not an item-slot search failure. The alternative of walking costs time but is faster than waiting 68 seconds for a scroll. The actionable question is whether the first departure could have been avoided by a safe earlier resupply or a genuinely safe nearby hold; these data do not establish either. Positive controls are the second necessary retreat and leaving once healthy instead of waiting out cooldown. In minutes 5-10, bottom-region occupancy missed approximately 80 one-second samples for Shaman versus one for WK; receipt losses cannot all be attributed to those trips.

## Complete stationary-candidate inventory

Nearby resources and positions are descriptive. A candidate with ongoing damage/healing, last-hit waiting, no reachable unit, or combat risk is not proof of a script stall.

| Kind | Clock | Hero | Label | Observed evidence |
|---|---|---|---|---|
| strict | 1:20.67-1:30.67 | 骷髅王 | 近敌，未普攻 | nearest wave 627, foe 985 |
| strict | 2:33.67-2:43.67 | 龙骑 | 近敌，未普攻 | nearest wave 664, foe 847 |
| strict | 2:37.67-2:48.67 | 骷髅王 | 近敌，未普攻 | 治疗 82; nearest wave 314, foe 458 |
| strict | 2:38.67-2:52.67 | 小 Y | 近敌，未普攻 | 治疗 68; nearest wave 482, foe 664 |
| strict | 3:15.67-3:27.67 | 骷髅王 | 原地等待／无近目标 | nearest wave 1216, foe 1075 |
| strict | 3:16.67-3:27.67 | 小 Y | 近敌，未普攻 | nearest wave 1131, foe 995 |
| strict | 5:02.67-5:14.67 | 小 Y | 近敌，未普攻 | nearest wave 552, foe 720 |
| strict | 7:00.67-7:11.67 | 龙骑 | 近敌，未普攻 | damage taken 183; nearest wave 425, foe 452 |
| strict | 8:06.67-8:16.67 | 术士 | 停位但确认用技能／道具 | warlock_upheaval; 伤害 1244; nearest wave 435, foe 691 |
| strict | 9:23.67-9:40.67 | 龙骑 | 塔受压，需复核守位 | tower damage 上一塔 56; nearest wave 479, foe 940 |
| strict | 9:41.67-9:51.67 | 术士 | 塔受压，需复核守位 | 伤害 29; damage taken 36; tower damage 上一塔 73; nearest wave 134, foe 1211 |
| drift | 0:14.67-0:24.67 | 小 Y | 原地等待／无近目标 | nearest wave 2902, foe 3555 |
| drift | 0:15.67-0:25.67 | 骷髅王 | 原地等待／无近目标 | nearest wave 2401, foe 3104 |
| drift | 0:52.67-1:08.67 | 龙骑 | 射程内资源，未普攻 | damage taken 12; nearest wave 115, foe 806 |
| drift | 0:55.67-1:07.67 | 骷髅王 | 停位但确认用技能／道具 | skeleton_king_hellfire_blast; 伤害 88, 治疗 9; damage taken 104; nearest wave 103, foe 214 |
| drift | 0:59.67-1:09.67 | 术士 | 射程内资源，未普攻 | nearest wave 209, foe 805 |
| drift | 1:33.67-1:47.67 | 小 Y | 射程内资源，未普攻 | nearest wave 44, foe 544 |
| drift | 2:00.67-2:13.67 | 术士 | 停位但确认用技能／道具 | warlock_shadow_word; nearest wave 330, foe 923 |
| drift | 2:03.67-2:18.67 | 小 Y | 射程内资源，未普攻 | nearest wave 295, foe 871 |
| drift | 3:44.67-3:56.67 | 龙骑 | 射程内资源，未普攻 | damage taken 137; nearest wave 116, foe 406 |
| drift | 3:46.67-3:56.67 | 骷髅王 | 射程内资源，未普攻 | 治疗 244; damage taken 72; nearest wave 114, foe 400 |
| drift | 4:04.67-4:17.67 | 龙骑 | 近敌，未普攻 | shadow_shaman_voodoo; damage taken 185; nearest wave 227, foe 264 |
| drift | 4:28.67-4:39.67 | 骷髅王 | 射程内资源，未普攻 | 治疗 62; damage taken 118; nearest wave 72, foe 547 |
| drift | 5:47.67-5:58.67 | 小 Y | 射程内资源，未普攻 | 治疗 82; damage taken 64; nearest wave 284, foe 249 |
| drift | 6:04.67-6:16.67 | 龙骑 | 射程内资源，未普攻 | damage taken 75; nearest wave 62, foe 557 |
| drift | 6:31.67-6:44.67 | 骷髅王 | 原地等待／无近目标 | nearest wave 1021, foe 1176 |
| drift | 6:37.67-6:51.67 | 龙骑 | 射程内资源，未普攻 | nearest wave 83, foe 864 |
| drift | 7:16.67-7:27.67 | 骷髅王 | 近敌，未普攻 | damage taken 29; nearest wave 670, foe 640 |
