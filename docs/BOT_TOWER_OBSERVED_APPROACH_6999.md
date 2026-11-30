# Build 6999: verify observed approach before preempting mid work

Candidate behavior: `84cb34dcfe216ff8bbb5bf67d2e60de8873ffff5`. First planned trial: round 145. Build 6999, controlled mirrored private lobby, 25:00 score. This is an isolated candidate, not a promotion.

## Evidence and intervention

Round 143 replay review found Sniper repeatedly assigned mid clear from about 5:53 to 6:45. During that interval a visible stationary siege creep was approximately 1129 units from the tower, no wave unit reached 850, the tower took no damage and Sniper inflicted no creep damage. The existing near-field path substituted unit speed for observed closing speed. The experiment requires positive observed approach in the 650–1280 band. Actual attacks and conservative immediate contact behavior are unchanged. The option defaults off; the trial sets `TestObservedTowerApproach = true`, keeps Watcher and read-only courier instrumentation unchanged, and keeps horizontal tower reposition off.

## Claim criteria

- Verify the full behavior SHA, bundle hash, runtime option and correct lobby before interpreting any match.
- A genuine opportunity requires a visible stationary siege creep in the outer band, no active tower attack and no other actual urgent threat. Match the diagnostic to the replay, not merely an absence of defense commands.
- Check whether Sniper escapes the continuous empty defense reservation within 10 seconds, what command then executes, and any actual last hit, farming, support or safe positioning benefit. Log missed first clear, extra tower damage, TP use and deaths as costs.
- An advancing siege creep or actual attack is a negative control: still dispatch and execute appropriate defense when it is safe. No opportunity is “pending”, not “fixed”. Keep economy/XP and phase-gate evaluation separate from single-scenario behavior.
- Offline Lua 5.1 replay-derived regression covers stationary siege at 1129, advancing siege, direct attack and hidden contact. It does not prove live benefit.
