# 7.42 build 6998 side-lane forced retreat attribution

Round 129 runs e43504d3946cd81924451a54c665f8b22ebde44c under the comparable private local mirror. This change is diagnostic only. The critical recovery-transit trial and both opening behavior trials are off. Neither a launch nor a trace counts as a fix.

- Trace new forced retreat bids from 4:00 to 10:00 for assigned side lanes. Record reason, duration, HP, recent hero damage, nearby allies and nearest visible enemy tower distance, range and attack focus. An unattributed reason remains unknown.
- Compare each reason to the next observed mode, action, wave and last-hit window. Separate repeated forced withdrawal under live fire from safe farming outside tower range. Group consecutive bids in the same incident. Review at least ten timed lane decisions and all scored deaths/idle candidates.
- Only trial a behavior change when the same reason demonstrably interrupts useful actions. Preserve actual tower focus, unsafe approach, and immediate threat cases. Log gold, XP, lane presence and conversion; do not retune for a particular opponent or treat this diagnostic as phase-1 success.

## Round 130 single-policy trial

Use 041090f78d5913b7755434e2e156ef334fe3f035 with only TestSideLaneTowerRadius on; the two opening experiments and critical recovery-transit remain off. At round 129 the early enemy tower-radius rule caused four retreat bids at visible range +111 to +194 and displacement 415 to 568 game units. Participants were top Dragon Knight and bottom Wraith King/Shadow Shaman; each had no recent hero damage and the tower's focus was another unit. Match completion does not decide the attribution.

The candidate leaves current laning ownership alone outside live tower range plus 100 only with a visible matching side T1, known other focus, at least 65% HP, no recent hero damage and no nearby or targeting visible enemy. This is neither a go-in command nor a change to the rest of retreat rules. Pre-register the primary endpoint: after an exemption, the next two seconds should show a useful non-retreat order or actual continued positioning. Check the applicable wave and positive lane value (last-hit, deny, safe setup, real hero trade); compare HP loss, focus, avoidable deaths, lane time and the 5-10 economy and XP intervals. Confirm negative cases still retreat. Fewer retreat rows alone are not success. No opportunity means untested.
