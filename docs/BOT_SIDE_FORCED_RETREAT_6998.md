# 7.42 build 6998 side-lane forced retreat attribution

Round 129 runs e43504d3946cd81924451a54c665f8b22ebde44c under the comparable private local mirror. This change is diagnostic only. The critical recovery-transit trial and both opening behavior trials are off. Neither a launch nor a trace counts as a fix.

- Trace new forced retreat bids from 4:00 to 10:00 for assigned side lanes. Record reason, duration, HP, recent hero damage, nearby allies and nearest visible enemy tower distance, range and attack focus. An unattributed reason remains unknown.
- Compare each reason to the next observed mode, action, wave and last-hit window. Separate repeated forced withdrawal under live fire from safe farming outside tower range. Group consecutive bids in the same incident. Review at least ten timed lane decisions and all scored deaths/idle candidates.
- Only trial a behavior change when the same reason demonstrably interrupts useful actions. Preserve actual tower focus, unsafe approach, and immediate threat cases. Log gold, XP, lane presence and conversion; do not retune for a particular opponent or treat this diagnostic as phase-1 success.
