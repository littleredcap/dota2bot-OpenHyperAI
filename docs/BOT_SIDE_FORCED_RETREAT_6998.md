# 7.42 build 6998 side-lane forced retreat attribution

Round 129 runs e43504d3946cd81924451a54c665f8b22ebde44c under the comparable private local mirror. This change is diagnostic only. The critical recovery-transit trial and both opening behavior trials are off. Neither a launch nor a trace counts as a fix.

- Trace new forced retreat bids from 4:00 to 10:00 for assigned side lanes. Record reason, duration, HP, recent hero damage, nearby allies and nearest visible enemy tower distance, range and attack focus. An unattributed reason remains unknown.
- Compare each reason to the next observed mode, action, wave and last-hit window. Separate repeated forced withdrawal under live fire from safe farming outside tower range. Group consecutive bids in the same incident. Review at least ten timed lane decisions and all scored deaths/idle candidates.
- Only trial a behavior change when the same reason demonstrably interrupts useful actions. Preserve actual tower focus, unsafe approach, and immediate threat cases. Log gold, XP, lane presence and conversion; do not retune for a particular opponent or treat this diagnostic as phase-1 success.

## Round 130 single-policy trial

Use 041090f78d5913b7755434e2e156ef334fe3f035 with only TestSideLaneTowerRadius on; the two opening experiments and critical recovery-transit remain off. At round 129 the early enemy tower-radius rule caused four retreat bids at visible range +111 to +194 and displacement 415 to 568 game units. Participants were top Dragon Knight and bottom Wraith King/Shadow Shaman; each had no recent hero damage and the tower's focus was another unit. Match completion does not decide the attribution.

The candidate leaves current laning ownership alone outside live tower range plus 100 only with a visible matching side T1, known other focus, at least 65% HP, no recent hero damage and no nearby or targeting visible enemy. This is neither a go-in command nor a change to the rest of retreat rules. Pre-register the primary endpoint: after an exemption, the next two seconds should show a useful non-retreat order or actual continued positioning. Check the applicable wave and positive lane value (last-hit, deny, safe setup, real hero trade); compare HP loss, focus, avoidable deaths, lane time and the 5-10 economy and XP intervals. Confirm negative cases still retreat. Fewer retreat rows alone are not success. No opportunity means untested.

## Round 130 activation failure and round 131 restart

Round 130 is **not a treatment match**. The external file correctly set the trial flag but the tested module read its packaged defaults through a separate require path. The diagnostic function used the effective table, so logs worked without the candidate. Keep round 130 as an activation-failed observation; it does not establish that the tower-distance policy is ineffective.

Round 131 repeats the original single-policy trial with 155298fe147f558fac92f7eeff9c4c0e4b7c2e88. No thresholds or safety rules change relative to the intended R130 candidate. Before trusting the result, require the retreat callback receipt side-tower-radius-config with effective=true from all five Radiant scripts (or four assigned side heroes and a documented reason for missing mid). If the expected side receipts are absent or false, investigate activation before treating the game as a trial. Preserve the fixed 25-minute clock and the same behavior success/cost criteria.

## Round 132 shared rule trial

Round 131 confirmed the retreat override on all five bots, but at 3:06.70 and 3:12.27 Dragon Knight's safe-radius exceptions were followed by mode 17 at desire 1.10; the second moved 444 units away while the wave became harder to reach. The farm mode contains independent fixed-radius early escape blocks. The exact farm return branch in R131 remains inferred because that revision did not tag it.

Round 132 uses bd006897c2fc300fde2604d5bac5ddcd414b04b3 and the original flag. Both retreat and every farm fixed-proximity branch read one shared visible T1 safety function. Actual tower aggro, recent hero damage, enemy pressure, fog, lane or mode uncertainty and other escape branches retain their protection. Preflight requires runtime flag receipts from both consumers. Compare farm-escape/yield receipts, the next actual mode and movement, replay damage, creep receipts and deaths. Keep any unsafe or non-beneficial result separate and do not loosen unrelated retreat rules to force a pass.

## Round 133 unchanged policy / identify approach owner

Round 132 showed both tower safety consumers could yield together, followed by a new steps-and-retreat pattern: for example Warlock 6:29.47 outside range+100 and 6:29.70 inside, despite good HP and no recent hit. A scripted mode handoff is no longer the whole explanation. Round 133 uses 3399afe5b3715a514d13530129963081212fc761. Only add read-only lane move receipts; do not count this as a new policy. The new line contains current and requested position relative to a visible tower, issuing path, range, and focus. Compare with actual approach and positive output, not just a MoveTo call. R132 to R133 comparison is for mechanism and safety, not declaration of overall phase success.

## Round 134 clamp only the proved unsafe default path

Round 133's new move receipts identified lane-front-fallback as the recorded order source. Warlock's 3:24.60 order targeted distance 631 from a range-700 T1; at 3:25.30 he reached 746 and the farm escape fired. At 3:44.60 the same path targeted 611, he reached 784 and the system fired again. The prior two-mode guard cannot override a later independently unsafe move.

Round 134 freezes e4d276f2246557eb725cdddb6ce0f0f1c228053d. On the same opt-in flag, the generic forward fallback shares the visible matching side T1's actual range plus 100. When a line segment enters that band it is clipped to a visible passable point before entry, or the speculative move is skipped if there is no useful safe step. Long crossing chords cannot bypass the check. Outward movement, exact timed last hits, ordinary safe approach, and other emergency actions are preserved. The endpoint is fewer unsafe move requests and fewer actual crossings without replacing the problem with idle time: check safe local movement, last hits / useful skill and support receipts, tower damage received, lane economy and XP versus R132–133. Do not promote after one game.

## Round 135 replicate before changing another rule

Freeze the exact same R134 behavior and enabled flags. Compare actual tower-boundary crossings, brief no-room waits, effective attacks and local damage. In parallel, classify lost 5–10-minute side-lane access by movement/assignment, recovery, lost trade or reachable but unissued last hit. Do not interpret the R134 command reduction as a phase pass.
