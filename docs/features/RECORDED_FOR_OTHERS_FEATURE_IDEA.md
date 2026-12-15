# Feature Idea: Matches recorded for someone else

## Status
**Parked (2026-12-14) — not planned, not scheduled.** DeuceMate stays focused on
people who play in the matches they record. A working implementation was built
and reviewed in PR #257 (closed without merging). Its branch,
`queue/tag-recorded-matches-as-not-mine-mxn6u8ry-20261214-1128`, holds the code
to start from if this is picked up again.

## TL;DR
Sometimes the person holding the Watch scores a match they aren't playing in:
a friend's singles match, or a doubles pair they're watching. Today that match
counts as their own tennis and skews their Trends, head-to-head records,
comparisons, opponent list and Game Plans. The idea is to mark such a match
"Recorded for someone else" so it keeps its report but leaves the recorder's
statistics.

If revived, the preferred direction is **iPhone-only**. Someone who isn't
playing doesn't need the Watch's workout, heart rate or steps, so the Watch
shouldn't be involved beyond what it already does.

---

## What PR #257 built
- `MatchTags.recordedForOthers: Bool`, with `MatchRecord.isRecordedForOthers`
  and `MatchRecord.exportableRecord`. It rides on the existing match details
  clock, so it synced, backed up and merged with no new wire key. Old archives
  decode as "my match". `canonicalContentKey` ranked the flagged copy first, so
  an older build's lossy re-save couldn't win a tie.
- A "Recorded for someone else" switch at the top of the iPhone Match Info
  editor. It could be set after the match or while the match was in progress,
  never before.
- Flagged matches were left out of Trends, head-to-head (`Matchup`,
  `HeadToHead.tally`), the previous-match baseline and picker,
  `OpponentDirectory`, Game Plan evidence and the review prompt's "win".
- In the match's own report: Pulse Coach and Health coaching hidden; exports
  and AI Coach stripped heart rate, steps and calories and never put the
  recorder's name on the "Me" side.
- It also fixed `PhoneStatsStore.updateMatchDetails` ignoring a save whose only
  change was a tags field other than players or competition. That bug only
  matters once such a field exists.
- Browser demo mirror and QA coverage, a golden archive fixture match, and
  about 20 Core tests.

## Open review comments on PR #257
Both were real bugs, unfixed when the PR closed:
1. **Browser demo:** a flagged singles match still showed Health-based Coaching
   Insights (exertion tips), because `DeuceMatePhoneCoaching.rec(...)` wasn't
   passed `allowHealth: false`. The native report suppressed them correctly.
2. **Compare with Previous Match:** a baseline the user picked by hand wasn't
   re-checked when that other match was later flagged, so the comparison kept
   using someone else's match.

## The pre-match question (why iPhone-only)
Marking a match before it starts would avoid recording the recorder's heart
rate and movement at all, but it means a Watch Match Setup option and a choice:
- **Skip the workout:** no sensors and nothing written to Health. But the Watch
  then keeps DeuceMate on screen only as it does for people without Health
  permission: lowering the wrist can return to the clock face, and live updates
  to the iPhone pause while it's off screen.
- **Run the workout but keep nothing:** reliable scoring; no heart rate or
  steps on points, and the workout discarded instead of saved. The sensors
  still run, so it costs battery.

Both put Watch work and a new kind of Watch-authored match detail behind a use
case outside DeuceMate's focus. An iPhone-only version (mark it afterwards,
strip Health from that match's report and exports) avoids all of that.

## Open questions before reviving
- Should a flagged match also hide or discard the Health data it already has,
  rather than only leaving it out of reports and exports?
- Is there a slot to name the player the match was recorded for in singles?
  The report still labels that side "Me".
- Is a flag on an otherwise normal match the right model, or should these
  matches live in their own section of the archive?

## Related
- `docs/features/MATCH_TAGS_PLAN.md` (match details model and sync)
- PR #257 (closed implementation)
