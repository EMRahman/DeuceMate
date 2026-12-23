# DeuceMate - App Store Submission Review

Current pre-flight review of DeuceMate against the
[App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
focused on upload blockers, likely rejection reasons, and the manual work needed
in App Store Connect.

## Released — 1.5.2 (build 21), 23 December 2026

`MARKETING_VERSION = 1.5.2` and `CURRENT_PROJECT_VERSION = 21` in both Debug and
Release. The baseline is the released `v1.5.1` tag (build 20).

This is a patch release with doubles changes only: the Watch asks for the
receiver once per set and labels your side "Us" (#266), and the iPhone shows
per-player bars in match stats and a player filter on the points graph (#267).
No persisted data, sync or permission changes. The App Store screenshots all
show singles matches, which look the same, so they carry over from 1.5.1.

Build 21 was archived from `7f41a2d` and uploaded with `xcodebuild -exportArchive`
on 22 December 2026. It is in the internal TestFlight group. The 1.5.2 version
page has What's New, App Review notes and build 21, with automatic release after
approval. The owner submitted 1.5.2 (21) for review on 22 December 2026; App
Store Connect showed Waiting for Review. App Review approved it and 1.5.2 (21)
was released on the App Store on 23 December 2026. The TestFlight boxes below
were not confirmed one by one, as with 1.5.1.

- [ ] Install 1.5.2 (21) through TestFlight as an upgrade over 1.5.1.
- [ ] Watch: score a tracked doubles set; the receiver is asked once per
  receiving team, then filled in; undo and choose again works.
- [ ] iPhone: that match shows three bars per stat and the graph's player filter;
  a singles match looks unchanged.
- [x] Finalise What's New and the App Review notes
  ([1.5.2](APP_STORE_METADATA.md#version-152---clearer-doubles-stats)),
  then submit for review. Submitted on 22 December 2026.
- [x] Tag the uploaded commit `v1.5.2`: an annotated tag on `7f41a2d`, pushed on
  22 December 2026.
- [x] Released on the App Store, 23 December 2026.

## Released — 1.5.1 (build 20), 22 December 2026

The iPhone app and embedded Apple Watch app are configured as
`MARKETING_VERSION = 1.5.1` and `CURRENT_PROJECT_VERSION = 20` in both Debug and
Release. The baseline is the released `v1.5.0` tag (build 19).

This is a patch release: the only change is the more compact iPhone Matches
screen (#262, #263) — the combined Trends and Opponents card, iCloud status as a
toolbar icon with a popover and an issue-only banner, the "Completed · N"
section and shorter rows. No persisted data, sync or permission changes. The
Watch app has no changes beyond the version number.

Test devices are the same as 1.5.0: iPhone 16 (iOS 27.2.1) and Apple Watch
Series 7 GPS (watchOS 26.6.1).

Build 20 was archived from `28b4c28` and uploaded with `xcodebuild -exportArchive`
on 22 December 2026; App Store Connect kept the build number at 20. It is in the
internal TestFlight group. The 1.5.1 version page has the draft What's New and
App Review notes, build 20 and the two replaced screenshots (slots 1 and 7);
Description and Keywords carried over from 1.5.0. Promotional Text was replaced
the same day with an evergreen line that describes the app, and goes live with
1.5.1. The owner submitted 1.5.1 (20) for review on 22 December 2026. The
TestFlight boxes below were not confirmed one by one, as with 1.4.0 and 1.5.0.
App Review approved it and 1.5.1 (20) was released on the App Store on
22 December 2026 (confirmed by the owner).

- [ ] Install 1.5.1 (20) through TestFlight as an upgrade over 1.5.0 and check
  the Matches screen: the top card opens Trends and Opponents; the iCloud icon
  shows Backed up and its popover lists the Watch limits and Archive
  Diagnostics; no banner while backup is healthy; In Progress above
  Completed · N; rows, search and swipe-to-delete still work.
- [ ] With iCloud Drive off for DeuceMate, the icon turns orange, the banner
  appears and "Turn On iCloud Drive…" is offered.
- [ ] Watch: start and finish a short match; it arrives on the iPhone.
- [x] Finalise What's New and the App Review notes
  ([1.5.1](APP_STORE_METADATA.md#version-151---a-more-compact-matches-screen)),
  then submit for review. Submitted on 22 December 2026.
- [x] Tag the uploaded commit `v1.5.1`: an annotated tag on `28b4c28`, pushed on
  22 December 2026.
- [x] Released on the App Store, 22 December 2026.

## Release candidate — 1.5.0 (build 19)

The iPhone app and embedded Apple Watch app are configured as
`MARKETING_VERSION = 1.5.0` and `CURRENT_PROJECT_VERSION = 19` in both Debug and
Release. The baseline is the released `v1.4.0` tag (build 18). Xcode has raised
the build number at upload before (1.3.0), so record the build App Store Connect
shows.

This is a minor release, not a patch, because it adds user-facing features:
- doubles outcomes by player, on the Watch and the iPhone (#256);
- pull-down match search and filters, with In Progress first on both devices (#259);
- the Watch keeping 25 completed and 15 unfinished matches, with Sync to Watch
  receipts, retry and a "Watch is full" message (#259);
- a reminder to export a full archive (#246);
- archive safety: a damaged iPhone archive is kept and iCloud backup pauses
  instead of being overwritten (#247), plus Archive Diagnostics (#249);
- a games-score column in the AI export's point table (#254).

It also includes versioned archive readers and the Watch's "History
Unavailable" screen (#229, kept by #239). Persisted data only gained optional
fields (`PointStat.doublesOutcomePlayer`, `PendingPointInfo.doublesServer`); the
Watch AppState schema version stays 7.

**Gate status.** The damaged-archive test passed on 20 December 2026 (#260).
The same day the owner confirmed TestFlight testing of 1.5.0 (19) was done, on
the same devices as 1.4.0: iPhone 16 (iOS 27.2.1) and Apple Watch Series 7 GPS
(watchOS 26.6.1). As with 1.4.0, the boxes in the
[manual testing gate](#next-release--manual-testing-gate) were not confirmed one
by one, so they are kept as written.

Build 19 was archived from `fd5f410` and uploaded from Xcode Organizer on
20 December 2026; App Store Connect kept the build number at 19. The version
page has What's New, Promotional Text, the App Review notes, build 19 and the two
recaptured screenshots (In Progress first). Submitted for review on 20 December 2026.

- [x] Confirm build 19 is unused in App Store Connect.
- [x] Install it through TestFlight as an upgrade and work through
  [Upgrade over 1.4.0](#upgrade-over-140), the Healthy archive boxes under
  [#246, #247, #249](#246-247-249--archive-safety-archive-diagnostics-and-the-export-reminder),
  [#259](#259--watch-limits-search-and-sync-to-watch),
  [#256](#256--doubles-outcomes-by-player),
  [#254](#254--games-score-in-the-ai-export) and
  [cross-version](#cross-version--the-watch-app-updates-later).
- [ ] Recommended, not gating: the [workout save checks](#workout-save-investigation--9-november-2026)
  and two #175 checks (Sync Now after a resume, Swap between two matches), because
  #256 and #259 touch the same code. 1.4.0 shipped with them unticked.
- [x] Take out of What's New any line whose feature fails or is deferred, then
  finalise the [What's New and App Review notes](APP_STORE_METADATA.md#version-150---doubles-player-stats-match-search-and-safer-backups).
- [x] **Privacy policy.** Done in this release PR (#261) at the owner's request
  on 20 December 2026, instead of its own `[Web]` PR. `privacy.html` gained a
  "Damaged Archive Files & Archive Diagnostics" section (the dated damaged
  copies, the iCloud pause, Share Report, "Share Report and Damaged Files" and
  the export reminder), an Archive Diagnostics item under sharing and a summary
  line. The support page's "Match state was lost" now points to Archive
  Diagnostics. `docs/website/` publishes when the PR merges, so merge it after
  approval, like #201. The App Privacy label stays "Data Not Collected": nothing
  leaves the device unless the user shares it.
- [ ] On an iPhone with no Watch, follow the App Review route: manual entry →
  match detail, and Settings › Backup & Transfer › Archive Diagnostics.
- [x] In App Store Connect, on the 1.5.0 version page: What's New, App Review
  notes, the build. Promotional text and two screenshots were updated too
  (In Progress is listed first); keywords stay.
- [x] Answer the new age-rating questions (location sharing, dating) App Store
  Connect asks for by 15 January 2027. The owner answered them on 20 December 2026.
- [x] Submit for review. The owner submitted 1.5.0 (19) on 20 December 2026.
  The App Review notes as submitted say watchOS 26.2.1; the Watch was on 26.6.1.
- [x] Tag the uploaded commit `v1.5.0`: an annotated tag on `fd5f410`, pushed on
  20 December 2026 before this PR merged. Merge #261 only after approval, because
  it publishes the privacy and support pages.

## Released — 1.4.0 (build 18)

1.4.0 is live on the App Store. On 20 November 2026 the owner confirmed that
the App Store version reports `1.4.0` build `18`, so Xcode did not raise the
build number at upload this time. The submitted commit is tagged `v1.4.0`
(`1d6bcc9`, #213). PR #201, with the 1.4.0 privacy policy, website, demo and
README, merged on 20 November 2026. The checklist below is kept as written
before submission. Its open boxes were not confirmed one by one, so they do not
show that those checks ran.

The iPhone app and embedded Apple Watch app are configured as
`MARKETING_VERSION = 1.4.0` and `CURRENT_PROJECT_VERSION = 18` in both Debug and
Release. The baseline is the released `v1.3.1` tag. The `1.3.2 (16)` and
`1.3.3 (17)` TestFlight-only candidates are superseded and never ship; App Store
Connect only requires the version to be higher than the released 1.3.1.

This is a minor release, not a patch, because it adds new user-facing features:
Prepare Game Plan (#182) with playing-style notes (#189), the FAST4 and Short Sets
formats (#186; Quick 4 Games stays in match setup), and play
sessions with finish-date ordering (#175). It also includes the live scoreboard's
unreachable-Watch state (#174, with refused-swipe feedback from #195), the App
Store rating request plus Send Feedback / Rate DeuceMate rows (#179), and the
workout saving/recovery fixes (#185, #187). Since the first draft it has gained
the condensed playing-style card (#190, #191), a Game Plan that opens ready and pre-filled with names and playing-style notes
included by default (#193; #200 restores private match notes to off-by-default
with exact-text review and remembers the names/playing-style-notes choices),
save-only-on-Save for player details and notes (#194, #195; #207 raises
playing-style notes to 4,000 characters with a live counter), the recorder's
name in reports and AI prompts with AI Coach names on by default (#197), a
separate name for announcements (#198), version/build in the Watch Guide
(#202), live reconnect recovery with Watch-confirmed iPhone input (#203),
Watch changeover / "Who serves next?" prompts shown and answerable on iPhone
(#204), Trends' Serve & Return split by deuce and ad side (#206), live score
recovery after the Watch reconnects (#209, #210, #211) and a live scoreboard
that opens straight in landscape (#212). #192
raised the watchOS minimum for the Watch **test** targets only; the shipping
Watch app stays on watchOS 9.0.

**Owner approval, 19 November 2026.** The owner reported that this version was
tested on the same devices as 1.3.1, iPhone 16 (iOS 27.2) and Apple Watch Series
7 GPS (watchOS 26.6), and approved it for release. As with 1.3.0, the individual
checks below and in the manual testing gate were not confirmed one by one, so
their boxes stay open as a record of what the testing was meant to cover rather
than as proof that each one ran.

Test targets keep their non-shipping version/build values. Build 18 is the
number recorded in this repository; Xcode has raised build numbers during
previous uploads, so record the build App Store Connect actually shows for the
submission here.

**Website, README and demo wait for approval.** `docs/website/` is live on merge,
so PR #201 holds the privacy policy update together with the 1.4.0 website copy,
browser demo, website screenshots and README changes. Merge it once 1.4.0 is
approved and released, updating the privacy policy's Last Updated date to the
merge date. This document and `APP_STORE_METADATA.md` are not published, so they
merge before submission.

- [ ] Install it through TestFlight as an upgrade over the currently installed
  build. Confirm both apps report `1.4.0 (18)` (or the build number assigned at
  upload): Settings > About on iPhone, the foot of the Guide on Apple Watch
  (#202). Check that the existing archive is intact.
- [ ] Complete the [manual testing gate](#next-release--manual-testing-gate) and
  the [workout save checks](#workout-save-investigation--9-november-2026) below.
- [ ] Exercise Prepare Game Plan from an opponent's page (#182, #193, #200),
  including the pre-filled upcoming match, an unfinished previous match, match
  selection, turning names/playing-style notes off (and confirming the choice is
  remembered), switching private match notes on with exact-text review (and
  confirming they reset to off on the next visit), and sharing.
- [ ] Set "Your name" and "Name for announcements" on iPhone and check both sync
  to the Watch. Check the name appears in a shared report and AI prompt only with
  Include player names on, and that announcements say the short name (#197, #198).
- [ ] Edit a player and a match note, then leave without saving. Confirm nothing
  is overwritten and emptying notes asks before deleting them (#194, #195).
- [x] Merge PR #201 (privacy policy for 1.4.0, plus the website, demo and README)
  once 1.4.0 is approved and released. It still says AI prompts leave names out
  by default until then. Re-confirm the App Privacy label ("Data Not Collected")
  on the 1.4.0 version page, as noted in `APP_STORE_METADATA.md`.
- [ ] Play a Short Sets and a FAST4 match on the Watch, including a tiebreak and a
  deciding point at deuce, and check the "Receiver chooses side" banner (#186).
  Start a Quick 4 Games match from setup and play it to 2–2 and the sudden-death
  point; open an existing Quick 4 Games match and check its score still reads correctly.
- [ ] On paired devices, trigger a Watch changeover and a doubles "Who serves
  next?" prompt; confirm the prompt card appears on the iPhone live scoreboard
  (read-only with iPhone Input off) and answering it with iPhone Input on
  clears both screens (#204).
- [ ] In Trends > Serve & Return, switch between Both Sides, Deuce and Ad and
  confirm the filter persists across launches (#206).
- [x] Finalise the
  [What's New and App Review notes](APP_STORE_METADATA.md#version-140---game-plan-fast4-and-play-sessions),
  including #209–#212 and the tested devices.
- [ ] On an iPhone with no Watch paired, follow the App Review notes' manual-entry
  route to Prepare Game Plan.
- [ ] In App Store Connect, on the 1.4.0 version page: promotional text, keywords,
  description, What's New, App Review notes, the build, and the iPhone screenshots
  listed under "What changed for 1.4.0" in
  [`docs/app-store-screenshots/README.md`](../app-store-screenshots/README.md).
- [x] Submit for review.
- [x] Tag the uploaded commit `v1.4.0`.

## Workout save investigation — 9 November 2026

The owner reported a fresh explicitly parked session missing from both Health
and Fitness after enabling the Watch app's Workouts permission. Sensor values
and the green Health indicator alone do not prove the workout was saved.
The follow-up fix retains sessions/builders through the HealthKit save callback,
uses stop → save → end ordering and displays failures on the Watch. This is a
code-level fix for a lifecycle risk, not confirmed reproduction of the owner's
HealthKit failure.

- [ ] On the updated build, start a fresh session with Watch Workouts permission
  enabled, play for a few minutes, then explicitly park it. Confirm a Tennis
  workout in Health and Fitness while the match remains In Progress.
- [ ] Resume and park again. Confirm a second workout with no break time and no
  duplicate; finish the match in a third session and check its workout too.
- [ ] Repeat with Workouts permission denied, then re-enabled for a fresh session.
  Failed recording/saving must show a Watch warning; scoring remains available.
- [ ] Record devices/OS/build and whether any failure is absent from Health too.

## Live reconnect finding — 16 November 2026

During #175 testing the owner disabled Bluetooth, incremented the score and
restored Bluetooth. The iPhone reported the Watch reachable but did not catch up.
The tested build/devices and recovery after a subsequent point are not recorded.
At the time, reconnect synced stored history, excluding the live match; this
explains a recovery gap without establishing a regression introduced by #175.

Track recovery as [technical debt #28](../features/TECHNICAL_DEBT.md#28--recover-current-live-state-and-confirm-courtside-phone-input),
with archive revision ordering tracked separately in #2. The [Live Watch sync proposal](../features/LIVE_WATCH_SYNC_PROPOSAL.md)
keeps the Watch authoritative for courtside iPhone scoring. The working branch now
implements the agreed smaller request/reply flow, one request at a time and timeout
refresh without replay. Durable receipts, heartbeat/age UI and archive revisions
remain deferred. Paired-device validation is still required; reachability alone
must not count as successful recovery.

- [ ] Record build, devices/OS, score before/after and whether another connected
  point recovers. Disconnect, score on Watch, reconnect, then **do not score
  again**. Capture whether/when the iPhone catches up.
- [ ] On the updated build, repeat with undo, pending categorisation and
  park/finish during the gap. The phone must recover current state automatically;
  input stays disabled until that state is confirmed. Delay an older history
  push and verify it cannot roll the recovered score back.

**Branch verification, 16 November 2026:** 1,033 Core tests passed. Both apps'
production Swift modules and the focused iPhone/Watch live-sync test files
successfully type-check against their simulator SDKs. This is not a full Xcode
build or an executed app test run: Xcode package-cache writes and CoreSimulator
services were blocked by the workspace sandbox. Browser syntax, model/coaching
and generated-export drift checks passed; Chromium could not launch because the
sandbox denied its Mach-port registration. Interactive browser and physical-pair
checks above remain pending. Existing command tests were intentionally updated
for current-state confirmation and one request in flight; no tests were skipped
or assertions weakened to hide a failure.

## Next release — manual testing gate

**1.5.0:** confirm every box under [#246, #247, #249](#246-247-249--archive-safety-archive-diagnostics-and-the-export-reminder)
and the sections after it before finalising the 1.5.0 release notes. Test on the
TestFlight build of 1.5.0 (19), and record the devices and date in each section.

**1.4.0 (shipped):** the owner approved the release on 19 November 2026 after testing on the
same devices as 1.3.1; see the 1.4.0 section above. The #175 and #174 boxes below
were not confirmed one by one, and are kept as written.

**Originally: before writing release notes for the release after 1.3.1, confirm that every
box below is ticked.** Two changes merged since `v1.3.1` have not been tested on a
physical iPhone and Apple Watch. Xcode can't currently connect to the owner's
Watch, so test through a TestFlight build. The build number must be higher than
15. Record the devices and date here when done, and fix or defer anything that
fails before the change ships.

### #175 — play sessions and resuming a parked match

Use throwaway matches with the Watch and iPhone connected unless a step says
otherwise. Note the score at each step. To disconnect, turn on Airplane Mode on
the iPhone, then turn off Wi-Fi and Bluetooth in the Settings app: the Control
Centre toggles can leave the Watch connected.

- [ ] **Sync Now after a resume.** Start a match, score a few points and choose
  End Match (score X). On the Watch, open Past Matches, pick the match and tap
  Resume this match. Score at least 6 more points (score Y), then tap
  Settings > Sync Now on the iPhone. **Expected:** the archive row and Live
  Scoreboard stay at Y and never fall back to X.
- [ ] **Reconnect and iPhone relaunch.** In the same live match, disconnect for 30
  seconds without scoring, reconnect, then force-quit and reopen the iPhone app.
  **Expected:** the iPhone stays at Y each time, and the next point updates it.
- [ ] **The live match isn't in Past Matches.** While it's live, open Past Matches
  on the Watch. **Expected:** it isn't listed, and the button is hidden if it's the
  only saved match. The iPhone shows it under Live Match with a Live badge, and its
  detail screen can say "Saved on iPhone only".
- [ ] **Park, resume again and finish.** Choose End Match, resume again, then play
  to a win. **Expected:** after parking, one row returns on the Watch at the latest
  score and the iPhone shows In Progress. After the win, both devices show one
  completed match with the right score, and the point history includes every
  session.
- [ ] **Force-quit the Watch app.** Resume a parked match, score, then force-quit
  and reopen the Watch app. **Expected:** Home offers Resume Match at the latest
  score, Past Matches doesn't list the match and the iPhone has one row. Score a
  point and tap Sync Now: the score doesn't fall back.
- [ ] **Swap between two matches.** With match A parked, start match B and score.
  Resume A from Past Matches and tap Replace, score, then resume B the same way.
  **Expected:** each keeps its own score, only the parked one is listed on the
  Watch, and nothing is duplicated. Sync Now changes neither score.
- [ ] **Match details survive a resume.** On the iPhone, add an opponent and
  competition type to a parked match. Resume it on the Watch and score, change the
  details on the iPhone while it's live, then park and finish it. **Expected:** the
  newest details are on both devices after parking and finishing, and the score is
  unaffected.
- [ ] **End from the iPhone.** Resume a match and score, then tap End at Current
  Score on the iPhone. **Expected:** the Watch ends it at its own latest score, and
  both devices show one completed match at that score.
- [ ] **Undo.** Resume a match, score 3 points and undo one. Then win the match,
  undo the winning point and win it again. **Expected:** the iPhone follows each
  undo, the match returns to in progress on both devices, and it ends as one
  completed match.
- [ ] **Resume while disconnected.** Park a match and disconnect. Resume it on the
  Watch, score and choose End Match. Reconnect and tap Sync Now. **Expected:** the
  iPhone shows the latest parked score as In Progress, with one row.
- [ ] **Workouts, Health, accessibility and reports.** Complete the
  [pending physical-Watch checklist](../features/MATCH_RESUME_MARKERS_PLAN.md#pending-physical-watch-checklist-required-before-release)
  on the same build.

**Original #175 acceptance limits:** that PR allowed the iPhone to retain the
last score until another point after reconnect, and a late history push to
temporarily revert it ([technical debt #2](../features/TECHNICAL_DEBT.md)). These
describe the pre-fix behavior; the working-branch #28 implementation now fetches
current live state. Older history can still revert the archive (#2), while the
compact live board follows its separate Watch state. Record either symptom during testing. A score that stays wrong after the
next connected point also requires investigation beyond the missing reconnect
snapshot. The #28 acceptance requires recovery without another point.

### #174 — live scoreboard when the Watch can't be reached

The simulator can't show when a real Watch counts as unreachable. With iPhone
Input on, open the iPhone's Live Scoreboard during a match:

- [ ] **Health off, wrist down:** the badge changes to WAITING FOR WATCH and swipes
  stop.
- [ ] **Wrist up:** LIVE and input come back.
- [ ] **Workout running, wrist down:** the Watch stays reachable and the badge
  stays LIVE.
- [ ] **Watch out of range mid-match:** the waiting state appears, then recovers
  on return.
- [ ] **iPhone Input off (spectator):** the badge and copy are correct, with no
  mention of scoring.

#174's PR notes that if the badge flickers on a device, a delay may be added to the
badge only, never to the input gate.

### #246, #247, #249 — archive safety, Archive Diagnostics and the export reminder

These merged after 1.4.0, so the 1.4.0 approval above doesn't cover them. Tick
every box before writing release notes for the release after 1.4.0, and record
the devices and date here. The simulator has no iCloud, so the check that matters most, that **the iCloud
copy doesn't change while iCloud is paused**, can only be done on a device.

**Damaged archive: tested 20 December 2026** on iPhone 16 (iOS 27.2.1) with the
Apple Watch Series 7 (watchOS 26.6.1) connected, Debug build of `main` at
`c57c222`. Every check passed except the reminder card, which was skipped and is
unit-tested. The iCloud copy stayed byte-for-byte unchanged for the 32 minutes
the archive was damaged. Full results, deviations and a `devicectl` recipe:
[ARCHIVE_SAFETY_DEVICE_TEST_2026-12-20.md](ARCHIVE_SAFETY_DEVICE_TEST_2026-12-20.md).
The Healthy archive checks were only partly covered.

**Before you start.** On any iPhone with real matches, use Settings › Backup &
Transfer › Export Match Archive, turn on **Include private notes** (it's off by
default) and save the file somewhere off the phone. iCloud doesn't keep Health
data or private notes, so this file is the safety net: an export made with the
switch off doesn't contain the notes. If you can, do the damaged-archive steps
on a spare iPhone or a test Apple ID, with throwaway matches.

**Healthy archive.** A TestFlight build on any iPhone with iCloud signed in.

- [~] **Archive Diagnostics.** (20 Dec: "No problems found" and iCloud files
  "Uploaded" seen; the absent Share Report and Damaged Files action not checked.)
  Open Settings › Backup & Transfer › Archive
  Diagnostics, the last row. **Expected:**
  - the row has no orange "Needs attention", and the screen says "No problems
    found";
  - Files in iCloud lists the backup files (at least `matchHistory.json` and
    `deletedMatchIDs.json`) with real sizes, dates and "Uploaded" (the simulator
    can only say "unavailable");
  - there's no Share Report and Damaged Files action.
- [x] **The report holds no personal data.** (20 Dec, on the paused-state report:
  0 names, notes or match IDs.) Tap Share Report, then open the
  `.md` file in Files or Mail. **Expected:** the app and iOS versions, the file
  tables and the accepted values. No player names, notes, scores or device
  identifiers.
- [ ] **Matches screen.** **Expected:** "N matches kept on iPhone…" and the
  iCloud line sit directly under the Past Matches title, not below the last
  match.
- [ ] **Export reminder.** With iCloud on, complete 5 matches that record Health
  data or have a private note. **Expected:**
  - "Keep a full copy of your matches" appears above Trends and names what iCloud
    doesn't keep;
  - Later hides it until 5 more such matches;
  - Don't Remind Me Again hides it and turns off Settings › Backup & Transfer ›
    Remind Me to Export, and turning that back on shows it again;
  - Export Archive saves a file, the card goes, and "Last exported" updates.

**Damaged archive.** A build installed from Xcode on a spare iPhone with iCloud
signed in. Download Container and Replace Container only work with a build
installed from Xcode, not TestFlight. **On iOS 27.2.1 with Xcode 27.2, Download
Container fails** (EPERM on `Library/SplashBoard/Snapshots`). Use the `devicectl`
recipe in [ARCHIVE_SAFETY_DEVICE_TEST_2026-12-20.md](ARCHIVE_SAFETY_DEVICE_TEST_2026-12-20.md) instead.
**Never** use `devicectl … --remove-existing-content` without a verified
per-file copy: it wipes the whole app container. The Watch isn't needed for these steps;
use manual entry for new matches.

- [x] **Note the iCloud files.** (20 Dec: checksummed from a Mac instead.) In Archive Diagnostics › Files in iCloud, take
  a screenshot of each file's size and modified time.
- [x] **Make the damage.** (20 Dec: via `devicectl`; record `[0]`.)
  1. In Xcode, open Window › Devices and Simulators, select the iPhone, then
     DeuceMate › gear menu › Download Container…. Keep this download untouched:
     it's the reset.
  2. In a copy of it, open
     `AppData/Library/Application Support/MatchArchive/matchHistory.json`.
  3. Change one match's `"matchFormat"` value, for example `"standard"`, to
     `"retiredFormat"`.
  4. Use Replace Container… with the edited copy.
- [x] **Paused state.** (20 Dec: the Watch was connected, so the archive then
  filled with the Watch's 23 matches.) Launch the app. **Expected:**
  - the archive is empty;
  - under "No Matches Yet" (later, under the Past Matches title), the orange
    "iCloud backup paused — your iCloud copy is unchanged ›" appears;
  - tapping it opens Archive Diagnostics, with "Some match data couldn't be
    opened" and Damaged copies (1) for `matchHistory.json`;
  - the Settings row shows orange "Needs attention";
  - Share Report includes "Damaged copies", whose decoding failure is at
    `[n].matchFormat` with the value `retiredFormat`, followed by the coding-agent
    instructions.
- [x] **iCloud stays unchanged.** (20 Dec: unchanged 5½ min after the save and
  relaunch, and still at the end of the paused period.) Add a match with manual entry, force-quit the
  app and reopen it. **Expected:**
  - the new match is saved;
  - iCloud is still paused after relaunch;
  - Files in iCloud shows the same sizes and modified times as your screenshot.
    This is the most important check.
- [x] **Sharing damaged files.** Tap Share Report and Damaged Files.
  **Expected:** a "Share Damaged Files?" alert explaining what the files contain
  comes first. The share sheet then offers the report and
  `matchHistory.json.corrupt-<date>`, and never a copy of `healthData.json`.
- [~] **Reminder while paused.** (20 Dec: card skipped by the owner and covered
  by `ArchiveExportReminderPolicyTests`; Export Archive while paused verified.) Complete 5 new matches; while paused, every
  completed match counts. **Expected:**
  - the card says "iCloud backup is paused, so they're only on this iPhone… It
    won't include the match data DeuceMate couldn't open…", and never "keeps
    everything";
  - Export Archive saves a file holding only the new matches.
- [x] **Reset.** (20 Dec: via `devicectl`; backup resumed with 68 matches.) Use
  Replace Container… with the untouched download and relaunch.
  **Expected:** the original matches are back, there's no paused line, and
  Diagnostics says "No problems found".
  - **Don't reset by deleting only the `.corrupt-<date>` file.** iCloud would
    resume and upload the reduced archive over the good backup. That's by
    design, because only a fixing app update should end the pause.
  - If the download is lost, delete and reinstall the app instead. iCloud
    restores the matches from before the test, which also shows the backup
    survived. Then import the export from "Before you start" to get Health data
    and notes back.

**Not tested by hand.** A failed launch read (the unscheduled follow-up under
[technical debt #18](../features/TECHNICAL_DEBT.md)), a damaged Health file and
1.4.0's undated `.corrupt` files are covered by unit tests.

**Optional preview on the simulator.** To look at the paused screens without a
device:
1. Install a debug build and run
   `xcrun simctl get_app_container <simulator> ehsan.DeuceMate data`.
2. Before the first launch, put three files in
   `Library/Application Support/MatchArchive/`:
   - a valid `matchHistory.json`;
   - `archiveInitialized.json` containing `true`;
   - a file named `matchHistory.json.corrupt-20261124T080000`, with any content.

The pause comes from the dated copy, so the matches still show. The simulator
can't show iCloud files.

### Upgrade over 1.4.0

Before installing, export the archive with **Include private notes** on and keep
the file off the phone. Don't downgrade from TestFlight to the App Store 1.4.0:
a downgrade is one of the realistic ways to damage an archive, and 1.4.0 still
overwrites iCloud when that happens.

- [ ] Both apps report `1.5.0 (19)` (or the build App Store Connect assigned):
  Settings › About on iPhone, the foot of the Guide on Apple Watch.
- [ ] The match count, the newest match, an older match's stats and its Health
  graph are unchanged.
- [ ] The Watch keeps every match it had, and its Past Matches lists In Progress
  first.

### #259 — Watch limits, search and Sync to Watch

- [ ] **Search.** Pull down on Matches to reveal Search players. Combine the
  status, storage, type and competition filters, then clear them. **Expected:**
  In Progress sits above Past Matches, and the Watch-limits summary collapses and
  expands.
- [ ] **25 completed.** With 25 completed matches on the Watch, complete a parked
  match. **Expected:** the oldest completed match leaves the Watch but stays on
  the iPhone, and no unfinished match is dropped.
- [ ] **Large transfer.** Sync to Watch an old match with many points (it goes by
  file transfer). **Expected:** the Watch confirms, the row shows it's on both
  devices, and it can be resumed from Past Matches › In Progress.
- [ ] **Offline, then deleted.** Sync to Watch while the Watch is unreachable.
  **Expected:** Retry is offered after 60 seconds. Permanently delete the match
  while still offline, then reconnect: it never arrives on the Watch.
- [ ] **15 unfinished.** With 15 unfinished matches on the Watch, Sync to Watch
  another. **Expected:** the iPhone explains that 15 unfinished matches already
  fill the Watch.
- [ ] **Head to Head.** An opponent's page shows each match's Watch status and
  offers Sync to Watch.

### #256 — doubles outcomes by player

- [ ] **On the Watch,** in a doubles match with outcome tracking on: a double
  fault and an ace are credited to the server without a question. A winner asks
  "Who hit the winner?" and an error asks "Who made the error?". Back returns to
  the outcomes, and Skip leaves the point unassigned.
- [ ] **From the iPhone,** with iPhone Input on, categorise a point and pick the
  player. **Expected:** the Watch follows, nothing is scored twice, and undo
  removes the attribution.
- [ ] **Stats.** Stats › Outcomes by Player matches the points on both devices.
  The iPhone Points tab labels attributed points. Skipped points and doubles
  points recorded before 1.5.0 count only in the team totals.
- [ ] **Singles** is unchanged: no player step.

### #254 — games score in the AI export

- [ ] Share an AI prompt for a real match. **Expected:** the point table has
  Games in Set (Me–Opp) and Point Score (Me–Opp), tiebreak points are marked
  `TB`, and the games score is blank, not 0–0, in a deciding super-tiebreak.

### Cross-version — the Watch app updates later

The Watch app can update after the iPhone app. With automatic app updates off on
the Watch, keep it on 1.4.0 and update only the iPhone, then the reverse if you
can.

- [ ] Live scoring, iPhone Input and Sync Now work in both directions, and no
  match is duplicated or rolled back.
- [ ] Sync to Watch to a 1.4.0 Watch completes. The Watch's match list confirms
  it, since a 1.4.0 Watch sends no receipt, and Retry doesn't loop.
- [ ] A 1.4.0 Watch shows no player step, and the iPhone shows team totals only.

## Submitted — 1.3.1 (build 15), 4 November 2026

The iPhone app and embedded Apple Watch app are both configured as
`MARKETING_VERSION = 1.3.1` and `CURRENT_PROJECT_VERSION = 15` in their Debug and
Release shipping configurations. The test targets remain at their non-shipping
version/build values. The owner tested it on the same iPhone and Apple Watch as
1.3.0, confirmed every check below, and submitted build 15 to App Review on
4 November 2026. It is tagged `v1.3.1`.

The baseline is the released `v1.3.0` tag. So far this candidate adds **Trends
filters for competition type and opponent**, optional **swipe vibration** on Apple
Watch with a matching iPhone setting, and an opponent screen that puts summaries
and management above match history. No plist, entitlement or privacy manifest
differs from `v1.3.0`, and it collects no new kind of data. The text to paste is in
[`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#whats-new-4000-characters-max)
and [`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#app-review-information--notes-version-updates).

Before submission:

- [x] Archive the exact release `HEAD`, validate, upload, and install the
  TestFlight build as an upgrade over `1.3.0 (13)`. Confirm iPhone and embedded
  Watch both report `1.3.1 (15)`, because Xcode raised the build number at upload
  for 1.3.0, and that the existing archive is intact.
- [x] Turn swipe vibration on and off from each device and confirm the other
  follows. With it on, confirm a swipe that scores or undoes a point taps the wrist,
  and that iPhone score commands do not.
- [x] With at least three point-tracked matches, filter Trends by each competition
  type and by opponent, then relaunch and confirm the filters are remembered.
- [x] Open a player from Opponents and confirm Head to Head, Playing Style, Pending
  Matches and Past Matches appear in that order, and that Manage is available.
- [x] Re-run the unpaired-iPhone reviewer path in the review notes.
- [x] Upload the recaptured `iphone-6.9/09-opponent-head-to-head.png` to the 1.3.1
  submission in App Store Connect, replacing the old image in slot 9 of the iPhone
  6.9-inch set. It shows Head to Head first and the Manage button.
- [x] Upload the recaptured `iphone-6.9/06-trends-overview.png` to the 1.3.1
  submission in App Store Connect, replacing the old image in slot 10 of the iPhone
  6.9-inch set. It shows the new Trends filters. See
  [`docs/app-store-screenshots/README.md`](../app-store-screenshots/README.md).
- [x] Add the tested devices to App Review Information → Notes: iPhone 16
  (iOS 27.2) and Apple Watch Series 7 GPS (watchOS 26.6). The owner reported
  testing 1.3.1 on these devices on 4 November 2026.
- [x] Tag the uploaded commit `v1.3.1`.

## Released — 1.3.0 (build 13)

1.3.0 went live on 4 November 2026. The checklist below is kept
as written at submission. Its open boxes were not confirmed one by one, so they do
not show that those checks ran, except for the post-release item, which is still
to do.

Build 13 was archived from the commit tagged `v1.3.0`, where the source still says
build 11: Xcode raised the number at upload, so that archive still shows 11 in
Organizer. Builds 11 and 12 were earlier uploads of the same commit and are not
the submission build. The owner reported testing of build 13 as passed on
3 November 2026. The boxes below were not confirmed one by one, so they stay open.

This candidate adds **Match Info** (players, competition type, private notes),
**Opponents and head-to-head**, **Compare with Previous Match**, the
opponent's-perspective web report, names and notes export switches, ranked
Coaching Insights, match-type conversion and tappable Watch tracking chips. It
introduces no account, purchase, advertising, tracking, server, entitlement, or
permission change: no plist, entitlement or privacy manifest differs from
`1.2.1 (10)`. It does add user-entered third-party names, so the App Privacy label
must be re-confirmed below. The App Store Connect **What's New** and
**App Review Information → Notes** to paste are in
[`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#whats-new-4000-characters-max)
and [`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#app-review-information--notes-version-updates).

Before submission:

- [ ] Archive the exact release `HEAD`, validate, upload, and install the
  TestFlight build as an upgrade over `1.2.1 (10)`. Confirm iPhone and embedded
  Watch both report `1.3.0 (13)`, and that the existing archive is intact.
- [ ] On physical hardware, add players and a competition type to a match and
  confirm they reach the Watch's Past Matches. Add a note and confirm it does not
  reach the Watch. Run Sync Now and relaunch, and confirm nothing is lost.
- [ ] Rename, merge and forget a player, and confirm a forgotten name does not
  return after a sync or an archive import.
- [ ] Change a completed match between singles and doubles from both iPhone and
  Watch, and confirm it survives sync and moves between Trends and head-to-head
  buckets.
- [ ] Export a report and an AI prompt with names and the note on and off, in both
  perspectives. Confirm the review and disclosure alerts, and the exported text.
- [ ] Re-confirm **Data Not Collected** against this build and Apple's current
  wording. See the match details entries in
  [`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#app-privacy-nutrition-label-guidance).
- [ ] Re-run the unpaired-iPhone reviewer path, including the new-feature steps
  in the review notes: **Matches → pencil icon → enter two matches → Match Info →
  same opponent on both → Compare → Opponents**.
- [ ] Upload the iPhone screenshots in the order given in
  [`docs/app-store-screenshots/README.md`](../app-store-screenshots/README.md).
- [x] Add the tested devices to App Review Information → Notes: iPhone 16
  (iOS 27.2) and Apple Watch Series 7 GPS (watchOS 26.6).
- [x] Tag the uploaded commit `v1.3.0`.
- [ ] After release: update the website
  copy, setup guide images and browser demo. `docs/website/` publishes on merge,
  so they deliberately waited until 1.3.0 was on the store. This can now go ahead.

The historical review evidence below remains useful background; it is not proof
that the 1.3.1 binary was archived or tested.

---

## Codex codebase audit - 11 July 2026

Items marked **CODEX FINDING** were found by Codex during a fresh review of the
source, Xcode project and scheme, entitlements, privacy and store metadata,
compiled products, tests, and a generated archive. They are current repository
findings, not historical notes copied from an earlier PR.

**Historical status: rejected under Guideline 2.1 - Information Needed (August
2026); Resolution Center reply sent 17 August 2026.**
Apple cited no bug, crash, or guideline violation in the app itself. The
rejection is the standard new-app information request: a screen recording
captured on a physical device running the latest OS, plus six written answers
(devices tested, app description and audience, setup instructions, external
services, regional differences, and regulated-industry/third-party-material
status). The seven-item response sent on 17 August 2026 and the recording
capture plan are in
[`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#app-review-information--notes-guideline-21-information-request);
that block links the recording on YouTube rather than attaching a file; the
video has since been taken down and the link is marked `<video removed>`
pending a replacement. Update the OS versions, TestFlight build number, and
the recording link before reusing it for a future submission.

Build 2 was archived, uploaded, installed via TestFlight as an
upgrade, and confirmed at `1.0.0 (2)` before submission. The App Privacy
answer, age-rating questionnaire (calculated 9+, matching the prediction), and
EU DSA trader/non-trader declaration (non-trader) were completed as part of
the mandatory App Store Connect submission flow. The reproducible
physical-device cases for Blockers 2-4 are complete; HealthKit-unavailable
remains documented as not manually reproducible on supported hardware. No demo
video was attached to the App Review notes for the 6 August submission; the 2.1
information request subsequently asked for one, so a physical-device recording
was captured and linked (rather than attached) in the 17 August 2026
Resolution Center reply.

Legend: `[ ]` to do, `[x]` verified, `[~]` partly verified or awaiting a product
decision.

---

## Next manual pass - 5-6 August 2026

This is the next useful test order after reviewing the current source and the
4 August device evidence. Production-code changes since the first TestFlight
pass are limited to the iPhone fresh-Watch synchronization fix in PR #78:
empty manifests now complete **Sync Now**, Watch installation/reachability state
refreshes after activation, and successful syncs show both device counts plus
zero-on-Watch guidance. The Watch sender, scoring engine, HealthKit flow, iCloud
archive policy, backup exclusion, and export-consent paths did not change.

The full iOS scheme passed again on 5 August 2026 on an iPhone 17 Pro iOS 26.3
simulator, including the three focused PR #78 tests and the no-Watch manual-entry
and export UI route. One opt-in marketing-screenshot helper was skipped as
designed. The remaining risk is the real WatchConnectivity lifecycle, which a
simulator/unit test cannot prove; the 6 August device pass below subsequently
verified that behavior.

**OWNER DEVICE VERIFICATION - 6 August 2026:** The owner completed manual steps
2-9 from the prioritized handoff on physical iPhone and Apple Watch hardware and
reported that all passed. This covered the fresh empty-Watch state and live
installation status, empty-manifest **Sync Now** result and counts, selected
**Sync to Watch** restore, new Watch match transfer without duplication,
unreachable/reachable recovery, the no-Watch reviewer path, Health-bearing and
Health-free exports, foreground/background announcements, and local archive use
with iCloud Drive unavailable. The behavior gate is therefore closed. Build 2
was subsequently uploaded and installed via TestFlight as an upgrade, confirmed
at `1.0.0 (2)`, and submitted to Apple for review on 6 August 2026.

### 1. Prepare one exact release candidate

- [x] Increment `CURRENT_PROJECT_VERSION` from `1` to `2` for both the iPhone app
  and embedded Watch app in Debug and Release, while keeping
  `MARKETING_VERSION = 1.0.0`. **Repository update - 6 August 2026.** Test-target
  build numbers remain at 1 because they are not shipped.
- [x] Commit the intended release changes, archive and upload build 2, then
  install it from TestFlight as an **upgrade** over the previous iPhone build.
  Confirm iPhone and Watch both display `1.0.0 (2)`, launch successfully, retain
  the existing archive/settings without duplicates, and complete one basic
  **Sync Now**. This is a distribution-candidate sanity check, not a repeat of
  the already-passed full matrix. **Owner verification — confirmed via
  TestFlight before the 6 August 2026 submission.**

### 2. Test the fixed fresh-Watch path first - submission gate

Start with at least two archived iPhone matches and a newly installed Watch app
with zero Watch matches. Keep iPhone Settings -> Connection Details visible
where a step specifically asks for live state.

- [x] Remove/reinstall or freshly install the Watch app and verify **Watch App
  Installed** changes to **Yes** without relaunching the iPhone app. Confirm
  **Watch Paired**, **Watch Reachable**, and **Pending Transfers** remain
  truthful rather than frozen at their activation-time values.
- [x] With the empty Watch app open and reachable, tap **Sync Now**. Within ten
  seconds it must show **Sync complete**, never **No response from watch**. The
  message must report the correct non-zero iPhone count, **Apple Watch: 0
  matches**, and the fresh-Watch **Sync to Watch** guidance.
- [x] Open one older iPhone match, choose **Sync to Watch**, and confirm exactly
  that match appears in Watch history. Run **Sync Now** again and verify the
  counts update (for example, iPhone: 2 matches / Apple Watch: 1 match) and the
  fresh-Watch guidance disappears.
- [x] Create a distinct short match on the Watch, exercise score and undo, watch
  the live iPhone scoreboard update, then finish the match. Confirm it appears
  exactly once in the iPhone archive, the older restored match is not
  duplicated, and a final **Sync Now** reports the expected counts.
- [x] While Connection Details stays open, make the Watch temporarily
  unreachable, then open the Watch app again. **Watch Reachable** may correctly
  say **No (normal)** while unavailable, but it must recover without an iPhone
  relaunch; **Ping Watch** and **Sync Now** must succeed once reachable.

If any of these fail, stop the submission and record the exact iPhone/Watch
build numbers, which apps were foregrounded, the displayed counts/state, and
whether the failure recovered after relaunch. If all pass, the only known
code/device submission gate is cleared.

### 3. Concise final-candidate smoke pass

- [x] On an unpaired/spare iPhone if available, follow the reviewer route:
  **Manual Match Entry -> history -> detail -> statistics/Points Graph ->
  export**. It must not wait indefinitely for WatchConnectivity. The automated
  version of this path already passes, but one TestFlight pass is still useful.
- [x] Open one Health-bearing archived match and one Health-free match. Confirm
  a health-bearing export still names the fields present and Cancel stops the
  share flow; confirm the Health-free export still opens sharing directly.
- [x] With both apps foregrounded, confirm one live score announcement. Lock or
  background the iPhone for the next point and confirm it stays silent, then
  foreground it and confirm announcements resume.
- [x] Launch the archive with iCloud Drive temporarily unavailable and confirm
  local history still opens. A destructive clean restore or a repeat of the
  full signed-out/deletion/backup-exclusion matrix is **not** needed unless the
  final candidate changes those already-verified code paths.

Do not hold submission for the HealthKit-unavailable cases: supported physical
hardware does not expose a reproducible way to force `HKHealthStore` itself to
be unavailable, and grant, denial, partial authorization, and revocation have
already passed.

---

## Copy-only follow-up - 13 July 2026

At the owner's direction, this follow-up updates disclosure and configuration
copy only; it makes no Swift implementation changes:

- [x] The Watch `NSHealthShareUsageDescription` now names heart rate, calories,
  steps, walking/running distance, and date of birth in both build
  configurations.
- [x] App Review notes and the Markdown/HTML privacy policy now distinguish
  DeuceMate's automatic app-managed iCloud Drive archive (HealthKit-derived
  fields stripped) from Apple-managed device backups and user-initiated
  exports.
- [x] The chosen disclosure says a user may deliberately share HealthKit-derived
  match data with another person or an AI/LLM for analysis, or include it in a
  manual archive backup. The developer has no backend and does not receive
  those exports.
- [x] The accepted HealthKit posture is now explicit: the Watch requests access
  on first launch. Once authorized, the HealthKit integration applies
  automatically to each match. Scoring remains available when access is denied
  or revoked; no in-app toggle is planned.
- [x] ~~This copy change does **not** exclude local files or preferences from
  Apple device backups, add health-specific export consent, or change what any
  export contains. Blocker 4 therefore remains open.~~ **Superseded:** the
  device-backup work (15 July) excludes the Health-bearing local files, and the
  export-consent gate (16 July, PRs #64–#68) added the health-specific
  disclosure. Blocker 4's code is resolved; only owner device/App-Store-Connect
  steps remain.

---

## Implementation update - 15 July 2026

Birth year is no longer read from HealthKit. This is a code change (not copy),
made to shrink the HealthKit surface and remove a health-derived value from
`UserDefaults` ahead of the Blocker 4 device-backup work:

- [x] Removed the HealthKit `dateOfBirth` read (`WorkoutManager` no longer
  requests the characteristic; `requestBirthYearAuthorization` /
  `fetchBirthYearFromHealth` deleted). Birth year is now entered by the user in
  the app's Birth Year picker only. Max HR resolves as
  `manual override → 220 − age → 190`.
- [x] Deleted the `userBirthYearFromHealth` provenance flag and the dead
  computed-percentile path (`maxHRComputed`, the `pulseCoachMaxHR` wire key, and
  the `historical99thPct` parameter of `HRZone.resolveMaxHR`). The watch now
  computes the resolved max HR locally from the synced birth year and override.
- [x] Reconciled the Watch `NSHealthShareUsageDescription`, privacy policy
  (Markdown + HTML), and App Store metadata / App Review notes to drop date of
  birth from the HealthKit read list. This supersedes the 13 July copy-follow-up
  statement that the usage string names date of birth.
- See `docs/features/TECHNICAL_DEBT.md` #16 for the full rationale.

---

## Device-backup implementation update - 15 July 2026

The five HealthKit-derived match fields are now separated from the iPhone's
normally backed-up canonical history. `matchHistory.json` contains the stripped
records; `healthData.json` contains only the Health projection and is
marked backup-excluded after every save. The watch's Health-bearing match
history and live state files are likewise marked backup-excluded after every
atomic write. Automatic iCloud Drive and iPhone device restores therefore retain
scores and non-health statistics but not recorded heart rate, steps, distance,
or calories. A restored Watch starts without those backup-excluded files;
selected records can be copied back from the iPhone archive. A user-initiated
manual archive remains the full-fidelity migration path on iPhone.

- [x] Added pure split/merge policy tests covering all five protected fields.
- [x] Added app-target tests for legacy migration, corrupt/missing sidecars,
  unreadable-main write suspension, import repair, and repeated backup-exclusion
  application.
- [x] Verify exclusion and restore behavior on signed physical iPhone and Apple
  Watch hardware before submission. **Owner verification — 4 August 2026:** the
  iPhone restore retained scores and non-Health tennis statistics while heart
  rate, steps, calories, and distance did not return. The backup-excluded Watch
  history/live-state files did not repopulate the Watch; selected stripped
  records could be copied back from the restored iPhone archive with **Sync to
  Watch**. The manual full-fidelity archive remained the successful control path
  for restoring the HealthKit-derived measurements on iPhone.

---

## Export-consent implementation update - 16 July 2026

The consent gate from Blocker 4 is now implemented across every user-initiated
export path (PRs #64–#67). Per the 16 July decision, exports stay
**full-fidelity** — the change adds an informed **disclosure**, not stripping:

- A single Core policy, `HealthExportConsent`, is the source of truth. It reports
  exactly which HealthKit-derived fields a given export would expose
  (`presentFields` for rendered text/HTML/AI; `archiveFields` for the raw manual
  archive) and builds the "Share health data?" copy naming those fields plus the
  recipient.
- The iPhone match-detail share menu (summary/full/HTML, both perspectives), the
  AI Coach hand-off, and the Settings manual-archive export each present that
  disclosure before a health-bearing export leaves the device; a match with no
  recorded health data exports without a prompt.
- Rendered exports gate totals on `> 0` (they omit zeros); the raw archive
  discloses any non-nil value, including a stored `0` that still ships in the JSON.

- [x] Consent gate implemented for the share menu, AI hand-off, and manual
  archive; disclosure copy centralised in Core.
- [x] Proving tests: `HealthExportConsentTests` verifies the disclosure names
  exactly the fields each representation exposes (per perspective and export
  kind, and for the raw archive); a UI test confirms health-free matches skip the
  prompt and share directly.
- [x] Verify the health-bearing disclosure on a real match (with recorded
  HealthKit data) on signed hardware. **Owner verification — 1 August 2026:** on
  the production-signed TestFlight build, the text/summary, HTML, AI Coach, and
  manual-archive export paths all showed the health-specific disclosure before
  sharing; the named fields matched the data present, Cancel prevented the Share
  sheet from opening, confirmation opened the expected sharing flow, and a
  health-free match exported directly without an unnecessary prompt.

---

## Configuration re-audit - 18 July 2026

A three-surface re-audit (project configuration, code behavior, and store
metadata/docs, including every change merged after 16 July — PRs #68–#70) found
**no new blockers**. Changes from that pass:

- [x] Corrected two "Verified implementation details" entries below (the Watch
  privacy-manifest reason codes and the iOS icon appearance variants were
  overstated).
- [x] Recorded three newly verified configuration facts below (`WKApplication`
  in the generated Watch Info.plist, the `LSApplicationQueriesSchemes` ↔
  `AICoachLauncher` match, and the WatchConnectivity transit shape).
- [x] Added the iPhone-side HealthKit prompt to the Blocker 3 device matrix and
  the final smoke test — the previous matrix was Watch-only.
- [x] Reconciled the remaining "iCloud backup" wording in `SUPPORT_PAGE.md`
  (since retired — it duplicated the support page), `docs/website/support.html`,
  and the `docs/website/index.html` badge to the iCloud Drive archive
  terminology agreed in Item 5.

---

## TestFlight fresh-Watch sync finding - 1 August 2026

**CODEX FINDING — FIX BEFORE SUBMISSION:** A production-signed TestFlight build
was installed on an iPhone and a freshly installed paired Apple Watch. Live
reachability and normal match transfer worked, but the empty-Watch recovery path
displayed two misleading failure states:

- The iPhone showed **Watch App Installed: No** while the Watch app was open and
  reachable. `PhoneMatchSyncService` snapshots `session.isWatchAppInstalled`
  during initial activation but does not refresh it through
  `sessionWatchStateDidChange(_:)` when installation state changes.
- **Sync Now** ended with **No response from watch** when the fresh Watch had no
  match history. The Watch correctly replied with an empty manifest, but
  `MatchSyncTransport.sendHistory` intentionally sends no history payload for an
  empty array and the iPhone does not count the manifest as a completed sync.
  Once the Watch held a new match, the same path reported **Sync complete** and
  transferred it normally.

The empty Watch is expected after a fresh installation. The iPhone archive may
have been restored from iCloud, but archived matches are not automatically
copied back to the Watch; the user can restore selected records with each
match's **Sync to Watch** action, subject to the Watch's 25-match rolling cap.

**OWNER DEVICE VERIFICATION - 1 August 2026:** The following passed on the
production-signed TestFlight build:

- [x] A fresh first-install iCloud restore completed without hanging or creating
  duplicate matches.
- [x] The expected matches, scores, and normal tennis statistics were restored.
- [x] Heart rate, steps, calories, and distance were absent from the restored
  matches, as required for the automatic Health-stripped iCloud archive.
- [x] Merging a previously exported full-fidelity manual archive restored the
  recorded HealthKit-derived data, confirming the intended user-initiated
  full-fidelity migration path.
- [x] Restoring a selected older iPhone match with **Sync to Watch** worked, and
  a newly created Watch match synced back to the iPhone normally.

Those 1 August results did not by themselves verify Apple device-backup
exclusion or the remaining iCloud and HealthKit cases; the reproducible gaps
were subsequently verified on signed hardware on 4 August 2026 below.

Required work:

- [x] Treat receipt of a Watch manifest — including an empty manifest — as a
  successful response to **Sync Now**, rather than allowing the ten-second
  timeout to report a connectivity failure. **Repository fix — 4 August 2026.**
- [x] Refresh the published paired/installed Watch state from
  `sessionWatchStateDidChange(_:)` so Connection Details reflects the live
  installation state. **Repository fix — 4 August 2026.**
- [x] After a successful sync, show the iPhone and Watch match counts. When the
  iPhone has archived matches and the Watch has none, explain that a fresh Watch
  starts empty and direct the user to open a match and choose **Sync to Watch**
  if they want to copy selected records back. **Repository fix — 4 August 2026.**
- [x] Add focused tests for an empty-manifest sync response, Watch installation
  state changes, and the zero-on-Watch restore guidance. **Added 4 August 2026.**
- [x] Verify the corrected empty-Watch flow on a new TestFlight build: no false
  error, accurate installation state/counts, selected **Sync to Watch** restore,
  and normal Watch-to-iPhone transfer of a newly created match. **Behavior
  verified on physical devices - 6 August 2026;** build 2's TestFlight
  install/build-number and basic launch/sync sanity were subsequently confirmed
  ahead of the 6 August 2026 submission.

---

## Blockers

### 1. Archive configuration fixed; signed validation pending

**CODEX FINDING:** An unsigned Release archive produced this layout:

```text
Products/Applications/DeuceMate.app
Products/Applications/DeuceMate Watch App.app
Products/Applications/DeuceMate.app/Watch/DeuceMate Watch App.app
```

The Watch app is correctly embedded in the iPhone app, but it is also installed
as a second top-level product. This produces the generic archive shape described
in [TN3110](https://developer.apple.com/documentation/technotes/tn3110-resolving-generic-xcode-archive-issue),
which cannot be distributed as an iOS app archive.

**REPOSITORY FIX VERIFIED - 13 July 2026:** The embedded Watch target now uses
`SKIP_INSTALL = YES` in Debug and Release, its Release configuration no longer
pins a development signing identity, and the iPhone scheme archives only the
iPhone target. The existing target dependency and Embed Watch Content phase
continue to build and embed the Watch app.

An Xcode 26.2 unsigned Release archive completed successfully after the fix.
`Products/Applications` contained only `DeuceMate.app`, the Watch app remained
at `DeuceMate.app/Watch/DeuceMate Watch App.app`, and the archive metadata
identified `Applications/DeuceMate.app` with bundle identifier
`ehsan.DeuceMate`. No valid code-signing identity is installed on the audit
machine, so signed Organizer classification and App Store validation remain
owner steps.

Required work:

- [x] Set the embedded Watch target to `SKIP_INSTALL = YES` for archive builds.
- [x] Remove the redundant Watch app archive entry from the iPhone scheme.
- [x] Remove the explicit `Apple Development` identity from the Watch Release
  configuration and let automatic distribution signing choose the identity.
- [x] Create a signed archive in Xcode Organizer and confirm it is classified as
  an iOS app archive with only `DeuceMate.app` at `Products/Applications`.
- [x] Run **Distribute App -> App Store Connect -> Validate App** successfully.

### 2. iCloud Documents source, signing, and device behavior verified

**CODEX FINDING:** Before this fix,
`DeuceMate/DeuceMate/DeuceMate.entitlements` declared `CloudDocuments` and
`com.apple.developer.icloud-container-identifiers`, but not
`com.apple.developer.ubiquity-container-identifiers`. The app calls
`FileManager.url(forUbiquityContainerIdentifier:)` in `PhoneStatsStore.swift`,
so the source entitlements did not fully configure the advertised iCloud
Documents feature. Apple's
[iCloud configuration guide](https://developer.apple.com/documentation/Xcode/configuring-icloud-services)
states that enabling iCloud Documents adds both container entitlement arrays.

The original in-app guide in `PastMatchesView.swift` also told users to enable
**iCloud Backup**. This feature uses **iCloud Drive/Documents**, which is a
different setting and should be named accurately.

**REPOSITORY FIX VERIFIED - 13 July 2026:** The iPhone source entitlements now
declare `CloudDocuments`, `com.apple.developer.icloud-container-identifiers`,
and `com.apple.developer.ubiquity-container-identifiers`, with both container
arrays set to `iCloud.ehsan.DeuceMate`. Debug and Release both use that
entitlements file. An Xcode 26.2 Release simulator build succeeded, and its
generated simulated entitlement payload contained all three declarations.

The recovery sheet now says iCloud Drive and directs the user through
**Settings -> Apple Account -> iCloud -> Drive -> Sync this iPhone**, followed
by the per-app DeuceMate switch under **Saved to iCloud**.

**OWNER VERIFICATION - 1 August 2026:** The production App ID has iCloud enabled
with the `iCloud.ehsan.DeuceMate` container assigned. Xcode 26.2 generated a new
App Store distribution profile containing `CloudDocuments`, both required
container arrays, and the production container environment. The resulting
signed iOS archive passed App Store Connect validation.

Required work:

- [x] Configure the iPhone target's source entitlements for iCloud Documents and
  the `iCloud.ehsan.DeuceMate` container.
- [x] Verify the source and generated simulator entitlements contain both
  `com.apple.developer.icloud-container-identifiers` and
  `com.apple.developer.ubiquity-container-identifiers`.
- [x] Verify the distribution-signed product entitlements contain both
  container arrays and use the production `iCloud.ehsan.DeuceMate` container.
- [x] Confirm iCloud Documents and the `iCloud.ehsan.DeuceMate` container are
  enabled for the production App ID in the Apple Developer portal.
- [x] Change the in-app recovery instructions from iCloud Backup to iCloud
  Drive, including the correct Settings path.
- [x] Test upload, update, deletion, signed-out/Drive-disabled handling, and
  first-install restore on a physical iPhone using the production container.
  **1 August 2026:** first-install restore passed on the production-signed
  TestFlight build with the expected scores/statistics, no duplicates or hang,
  and no HealthKit-derived measurements. **Owner verification — 4 August 2026:**
  new and updated archive states backed up without duplicates, and deletion
  tombstones survived a clean restore without resurrection. Signed-out and
  Drive-disabled states left local history fully usable; signing back in and
  re-enabling Drive resumed the stripped archive backup and restore.

### 3. HealthKit first-launch posture and reproducible device states verified

**PRODUCT DECISION - 13 July 2026:** The owner confirmed that the intended
experience is one optional HealthKit system request when the Watch app first
launches. watchOS normally presents the authorization prompt only until the user
makes a choice. When access is granted, each match automatically starts or
resumes a Tennis workout; when access is denied, revoked, partially granted,
or unavailable, tennis scoring must continue without the unavailable fitness
measurements. The user can review or revoke HealthKit authorization in system
settings.

No separate in-app workout toggle is planned. The earlier finding that public
copy promised an off-by-default toggle was stale: the current policy describes
HealthKit access as optional and explains denial and revocation. Apple's
[HealthKit HIG](https://developer.apple.com/design/human-interface-guidelines/healthkit/)
recommends requesting protected data in context, but the owner accepts the
first-launch request for this prominently advertised Watch fitness integration.
The unused `workoutSessionEnabled` wire key is technical debt, not a product
control or a submission blocker.

The Watch authorization request reads workout, heart rate, active and basal
energy, steps, and walking/running distance. (Date of birth is no longer read —
see the 15 July 2026 implementation update; birth year is now user-entered.) The
Watch read-purpose string now names those requested measurements. The privacy
policy and App Review notes now also state the first-launch timing and automatic
per-match workout behavior.

Required work:

- [x] Confirm the intended first-launch authorization and automatic per-match
  workout behavior; no separate in-app toggle is required by the chosen design.
- [x] Expand the Watch read-purpose string to accurately mention steps and
  walking/running distance.
- [x] Update `PRIVACY_POLICY.md`, `docs/website/privacy.html`, `APP_STORE_METADATA.md`,
  and App Review notes to describe the implemented behavior.
- [x] Test the manually reproducible fresh-install grant, denial, partial
  authorization, and revocation states. (The date-of-birth authorization case was
  removed on 15 July 2026 — the app no longer reads it.) **Owner device
  verification — 1 August 2026:** the production TestFlight Watch app presented
  the expected first-launch request. With every Health permission denied, a
  short match supported scoring, undo, completion, and Watch-to-iPhone sync
  without another blocking prompt; it saved no Health-derived match fields or
  Tennis workout, showed the expected health-empty UI, and exported without a
  health-sharing disclosure. **Owner verification — 4 August 2026:** full grant
  created one Tennis workout per match and recorded the authorized measurements;
  partial authorization recorded only available measurements; revocation did not
  block scoring, undo, completion, or Watch-to-iPhone sync, corrupt a match, or
  cause another blocking prompt. Health-bearing export disclosures continued to
  match the fields present.
- [~] HealthKit-unavailable behavior cannot be manually forced on supported
  physical hardware, so it remains an explicitly unverified platform state.
- [~] Test the iPhone's own HealthKit read prompt (`HealthKitHRFetcher`),
  triggered the first time the user selects the Per-point avg heart-rate view
  in the Points Graph or Pulse Coach section: verify grant, denial, and
  HealthKit-unavailable states on a health-bearing match, with scoring and all
  non-heart-rate statistics unaffected. (Added 18 July 2026 — the earlier
  matrix covered only the Watch prompt.) **Owner device verification — 1 August
  2026:** on the production TestFlight build, denied access showed the expected
  Settings guidance only for Per-point avg while Raw and Smoothed remained
  available from the match's stored snapshots; after access was granted,
  Per-point avg loaded correctly. The HealthKit-unavailable case remains open.

### 4. Health-derived data protections implemented; ASC answer pending

**CODEX FINDING:** `ArchiveBackupPolicy` correctly strips the match's five
HealthKit-derived metrics from the app-managed iCloud archive. Other paths still
need resolution before the document can claim Health data stays on-device:

- ~~Full records containing health-derived values are stored in Documents or
  Application Support on iPhone and Watch, and are not marked as excluded from
  normal device backup.~~ **Resolved 15 July 2026:** the phone persists a
  health-stripped main archive plus a backup-excluded Health sidecar, and both
  Health-bearing watch files reapply backup exclusion after every save.
- ~~Health-derived preferences such as birth-year provenance and Pulse Coach max
  heart rate are stored in `UserDefaults`, which is also part of device backup.~~
  **Resolved 15 July 2026:** the birth-year provenance flag and the computed max
  heart rate were removed (see the implementation update above). The remaining
  Pulse Coach preferences in `UserDefaults` — the user-entered birth year and the
  manual max-HR override — are user-supplied values, not HealthKit-derived data.
- ~~Full-fidelity manual archive export can be saved to iCloud Drive.~~
  **Addressed 16 July 2026:** the export now names iCloud Drive as a possible
  destination and requires confirmation; it remains a user-chosen, user-owned
  location, not developer-managed iCloud storage.
- ~~Normal text, HTML, and AI exports can contain heart rate, zones, steps,
  calories, and distance. The opponent summary still receives match-level
  movement/energy totals, and the AI hand-off has no health-specific consent.~~
  **Resolved 16 July 2026:** every such export now presents the per-export
  disclosure — including the opponent summary and the AI hand-off — before
  leaving the device (see the implementation update above).

Guideline 5.1.3 says apps may not store personal health information in iCloud.
Apple's
[HealthKit privacy guidance](https://developer.apple.com/documentation/healthkit/protecting-user-privacy)
also limits disclosure to third parties and requires prior express consent.
Treat these paths as unresolved rather than assuming user-controlled backup or
the generic Share sheet makes every transfer compliant.

**PRODUCT DECISION - 15 July 2026:** The owner chose to **consent-gate**
health-bearing user exports rather than strip them. The automatic app-managed
iCloud archive stays HealthKit-stripped (unchanged); the manual full-fidelity
archive and the match / HTML / AI-analysis exports may still contain the five
HealthKit-derived fields, but only behind an explicit, informed consent step
that names the exact data being shared and the recipient/purpose before it
leaves DeuceMate.

**Refinement (16 July 2026):** the consent is a per-export **disclosure that
always includes health data** — a two-way *Share / Cancel* prompt, not a
three-way include/exclude. An opt-out that strips health is deferred to future
work. **Implemented 16 July 2026** (PRs #64–#67); see the export-consent
implementation update above.

Chosen disclosure posture and remaining work before submission:

- [x] Exclude health-bearing local archive files from device backup, while
  retaining a normally backed-up health-stripped phone archive. The remaining
  preferences are user-entered rather than HealthKit-derived (implemented and
  tested 15 July 2026; signed-device restore verified 4 August 2026).
- [x] The manual full-fidelity archive export is now gated behind the
  informed-consent step (PR #67, 16 July 2026). The disclosure names iCloud Drive
  as a possible destination; the archive remains a user-chosen, user-owned
  location, not developer-managed iCloud storage.
- [x] User-initiated match, HTML, and AI/LLM analysis exports keep the health
  fields but now show the specific informed-consent step before any such export
  or AI hand-off (PRs #65–#66, 16 July 2026), including the opponent summary.
- [x] Focused tests prove the consent-gated representation discloses exactly the
  fields it exposes: `HealthExportConsentTests` cross-checks `presentFields`
  against the rendered exporters (both perspectives, both export kinds) and
  covers the raw archive's non-nil field set; a UI test confirms the health-free
  path shares directly.
- [x] Update the privacy policy and App Review notes to describe the current
  automatic-backup and user-export behavior without the false "never
  transmitted" claim; the per-export disclosure is now documented there too
  (16 July 2026).
- [~] In App Store Connect, select **No, we do not collect data from this app**
  and compare the resulting product-page preview with the final privacy policy
  before publishing the answer. The codebase audit and Apple's current
  definition support **Data Not Collected**: DeuceMate has no developer backend
  or integrated third-party vendor code, and neither the user's personal iCloud
  container nor an explicit user-directed export gives the developer access to
  the data. Do not submit while the ASC answer and policy disagree. *Some* App
  Privacy answer was necessarily submitted for the 6 August 2026 submission —
  it's a mandatory App Store Connect gate — but which value was selected, and
  whether the product-page preview was compared against the policy, is
  unconfirmed. Leave open until the owner confirms the selected answer was
  exactly **Data Not Collected**.

---

## High-risk review items

### 5. Privacy copy reconciled; App Privacy answer pending

**CODEX FINDING:** The codebase has no developer-controlled web service and no
`URLSession` networking stack. Before this reconciliation, README, support,
marketing, and in-app copy went further and claimed that the app made no network
requests, never transmitted HealthKit data, and kept all data on the user's
devices. Those statements were not accurate because the app:

- automatically writes its stripped archive to the user's iCloud Documents
  container;
- sends match data between Watch and iPhone;
- creates user-initiated exports and AI-app hand-offs; and
- generates seven external AI-service links in the HTML match experience.

The public policy also previously described an obsolete iPhone Documents
storage path and `.completeFileProtection`, while the canonical phone archive
uses Application Support and the stores use
`.completeFileProtectionUntilFirstUserAuthentication`.

**REPOSITORY FIX VERIFIED - 13 July 2026:** Current public, support, and in-app
copy now uses one description of the implemented behavior: the developer has no
backend and does not collect or receive DeuceMate data; WatchConnectivity sync
is local; the automatic archive uses the user's personal iCloud Drive and
excludes HealthKit measurements; and user-initiated exports or AI hand-offs are
handled by the recipient or service the user selects. File-specific statements
that the self-contained HTML export opens without automatic network requests,
and that compass data stays on-device, remain because those narrower claims are
accurate. Settings now opens the dedicated Support & FAQ page directly.

Required work:

- [x] Replace "no network" / "never transmitted" with the narrower and accurate
  claim: no developer-controlled backend and no data collected by the developer;
  system-managed personal iCloud storage and explicit user sharing are separate.
  Completed across store metadata, privacy, README, marketing, support, user
  guide, App Review notes, and current iPhone/Watch copy.
- [x] Reconcile `APP_STORE_METADATA.md`, `PRIVACY_POLICY.md`,
  `docs/website/privacy.html`, `docs/website/support.html`, README, App Review notes, and in-app
  copy from one agreed description of the implemented behavior.
- [x] Update the policy's storage locations, file-protection class, and date.
- [x] Point Settings -> Support & FAQ directly to `docs/website/support.html` rather
  than the marketing root.
- [x] **Data Not Collected** is the recommended App Privacy answer under
  [Apple's current definition](https://developer.apple.com/app-store/app-privacy-details/).
  Apple defines collection around off-device data accessible to the developer
  or integrated third-party vendor code; the source audit found neither. Keep
  the narrower public explanation: personal iCloud storage and explicit
  user-directed sharing can move data off-device even though the developer does
  not collect it.

### 6. The iPhone experience must be reviewable without a Watch

Reviewers may not pair an Apple Watch. The no-Watch review path is
**Manual Match Entry -> history -> statistics -> points graph -> export**.

- [x] Manual Match Entry is reachable from the "No Apple Watch Paired" empty
  state in `PastMatchesView.swift`.
- [x] Put Manual Match Entry first in the App Review notes' test instructions.
- [x] Provide a demo video showing Watch scoring, iPhone live scoreboard, and
  foreground announcements. It was not attached for the 6 August 2026
  submission, and Apple's Guideline 2.1 information request explicitly asked
  for a screen recording captured on a physical device running the latest OS,
  beginning with app launch and showing every sensitive data prompt. Captured
  per the capture plan in
  [`APP_STORE_METADATA.md`](APP_STORE_METADATA.md#demo-screen-recording--capture-plan)
  and linked (rather than attached, to stay under the Resolution Center
  attachment limit) in the 17 August 2026 Resolution Center reply. That video
  has since been taken down; the link is marked `<video removed>` in
  `APP_STORE_METADATA.md` pending a replacement.
- [x] Confirm every central iPhone screen has a useful no-Watch state and no
  indefinite connectivity loading state. WatchConnectivity activation now
  leaves the connecting state after at most 10 seconds (and immediately when
  unsupported); manually entered matches expose truthful statistics and Points
  Graph empty states plus the normal export menu. Four focused iOS unit tests
  and the Manual Entry -> history -> detail -> export UI test passed on an
  unpaired iPhone 17 Pro simulator with Xcode 26.2 on 13 July 2026.

### 7. Age rating needs the current questionnaire

**CODEX FINDING:** The existing checklist assumes age 4+. Apple's current age
rating questionnaire includes **Health or Wellness Topics**, including exercise
recommendations and calorie tracking. DeuceMate's heart-rate zones, fitness
coaching, and calorie display mean the calculated rating is likely 9+ on newer
OS versions, subject to App Store Connect's regional result.

- [x] Complete the current questionnaire accurately instead of forcing the old
  4+ assumption. See Apple's
  [age-rating definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions).
  **Owner confirmation — 6 August 2026:** the App Store Connect questionnaire
  calculated **9+**, matching the Health/Wellness-topics prediction.
- [x] Update `APP_STORE_METADATA.md` to the rating App Store Connect calculates.
  **16 July 2026:** the metadata stated the expected **9+** (Health/Wellness
  topics) instead of the stale 4+. **Confirmed 6 August 2026:** the
  ASC-calculated rating is 9+, matching the metadata as written.
- [x] Do not describe DeuceMate as diagnosing or treating a medical condition.
  **Audited 16 July 2026:** no diagnose/treat/medical-condition language in the
  public or in-app copy — the coaching insights are tennis-performance advice
  (one clinical-sounding verb in `USER_GUIDE.md` softened to "recommends").

---

## Build and test evidence

Codex ran the following checks on 11 and 13 July and 4-5 August 2026:

- [x] `swift test`: 345 DeuceMateCore tests passed with zero failures.
- [x] Watch unit tests, including the StatsStore tests, passed on a Series 11
  46 mm watchOS 26.2 simulator.
- [x] iOS Release generic-simulator build succeeded and embedded the Watch app.
- [x] Watch Release simulator build succeeded.
- [x] After the Blocker 1 configuration fix, an unsigned Release archive
  contained one top-level `DeuceMate.app`, retained the embedded Watch app, and
  included iOS application archive metadata. This is not a signed distribution
  validation.
- [x] An Xcode 26.2 Release simulator build succeeded after the Blocker 2 source
  fix; its generated simulated entitlements contained `CloudDocuments` and both
  iCloud container arrays for `iCloud.ehsan.DeuceMate`.
- [x] Privacy, Support, and Marketing URLs all returned HTTP 200 on 11 July 2026:
  `https://emrahman.github.io/DeuceMate/privacy.html`,
  `https://emrahman.github.io/DeuceMate/support.html`, and
  `https://emrahman.github.io/DeuceMate/`.
- [x] On 1 August 2026, an Xcode 26.2 signed iOS archive used App Store
  distribution profiles for the iPhone and embedded Watch products, included
  the production iCloud Documents entitlements for `iCloud.ehsan.DeuceMate`,
  and passed **Validate App** in Organizer.
- [x] On 4 August 2026, the full iOS `DeuceMate` scheme passed on an iPhone 17
  Pro iOS 26.3.1 simulator, including the new empty-manifest acknowledgement,
  live Watch-installation state, and zero-on-Watch count/guidance tests. The one
  opt-in marketing screenshot helper remained intentionally skipped.
- [x] On 5 August 2026, the full iOS `DeuceMate` scheme passed again on an
  iPhone 17 Pro iOS 26.3 simulator from the current checkout. All app unit and
  UI tests passed; the same opt-in marketing-screenshot helper was skipped as
  designed.
- [x] On 6 August 2026, a Release generic-simulator build succeeded after the
  build-number increment. The generated iPhone app and its embedded Watch app
  both report `CFBundleShortVersionString = 1.0.0` and `CFBundleVersion = 2`.

Remaining gaps:

- [~] The iOS targets now cover WatchConnectivity activation fallbacks and the
  Manual Entry -> history -> detail empty states -> export no-Watch route.
  `PhoneStatsStoreTests` now also covers the on-device persistence contract:
  the Health-sidecar split/merge and backup exclusion, tombstone persistence and
  no-resurrection across reload (via `syncToPhone`/`mergeIncoming`), legacy
  Documents migration into the backup-excluded canonical store, `appendMatch`
  same-id update semantics, manual `.replace` import, and read-failure ≠ empty
  archive on both the history and tombstone files. The shared Core target already
  covers backup policy and export derivation. **Device-only verification:** the
  iCloud ubiquity-container push/restore path uses
  `FileManager.url(forUbiquityContainerIdentifier:)`, which is not injectable;
  its production-container matrix passed on signed hardware by 4 August 2026 but
  remains outside automated coverage.
- [~] Signed-device verification is substantially complete. The production
  TestFlight build has passed first-install iCloud restore, selected
  iPhone-to-Watch restore, new-match Watch-to-iPhone transfer, health-bearing
  export consent, and foreground/background announcement behavior. The
  reproducible HealthKit authorization matrix, previously outstanding iCloud
  states, and backup exclusion passed on signed hardware by 4 August 2026. The
  corrected
  fresh-Watch sync result and broader connectivity transitions still need a new
  TestFlight build.
- [~] The broad physical-device matrix has been run across the 1 and 4 August
  passes. On the final TestFlight candidate, run the focused fresh-Watch,
  upgrade, connectivity-transition, and concise smoke sequence in **Next manual
  pass** above. Do not repeat destructive restore/authorization combinations
  whose code did not change unless the candidate exposes a regression.

Non-blocking Release build warnings to clean up:

- [x] `MatchExporter.swift` calls main-actor-isolated helpers from
  `nonisolated` synchronous functions. **Resolved 15 July 2026:** the whole
  pure string-builder type is now `nonisolated`, so its private helpers are
  non-isolated too and the public builders call them without a main-actor
  warning. No behavior change; the iOS unit-test build is warning-free for this
  file.
- [x] Replace deprecated iOS 17 `onChange(of:perform:)` uses in Settings and the
  app entry point. **Resolved 15 July 2026:** the four sites in `DeuceMateApp`
  and `SettingsView` now use the two-parameter `onChange(of:_:)` form. The
  `.build` grep and the iOS test build report zero `onChange(of:perform:)`
  deprecation warnings.

---

## Verified implementation details

- [x] The prior background-audio keep-alive was removed. Announcements are
  foreground-only and scores received while backgrounded are skipped. **Owner
  device verification — 1 August 2026:** the production TestFlight build spoke
  points while both apps were foregrounded, stayed silent while the iPhone was
  locked or DeuceMate was backgrounded, and resumed announcements after the app
  returned to the foreground.
- [x] Both app icons are 1024 x 1024 RGB images with no alpha channel. The iOS
  set ships light and tinted assets; the dark appearance reuses the light PNG
  per the asset catalog's `Contents.json`.
- [x] Privacy manifests are bundled for both targets. The iPhone manifest
  declares UserDefaults `CA92.1` and System Boot Time `35F9.1`
  (`ProcessInfo.systemUptime` is used only in `LiveScoreboardView.swift`); the
  Watch manifest declares `CA92.1` only, which is correct because the Watch app
  uses no boot-time API.
- [x] Location use is heading-only; the code does not request GPS location.
- [x] `ITSAppUsesNonExemptEncryption = false` is declared on both targets.
- [x] The iPhone target correctly omits `NSHealthUpdateUsageDescription`; it
  reads HealthKit but does not write workouts.
- [~] Source configuration is currently `1.3.1` / `15` across both production
  targets in Debug and Release. Test targets remain non-shipping and are not
  included in the App Store bundle. The current-head archive still needs the
  validation listed in **Current release candidate** above.
- [x] No third-party package dependencies or developer-controlled backend were
  found.
- [x] No production force-unwraps were found in the source audit.
- [x] The empty AccentColor asset falls back to system blue; this is polish, not
  an App Store blocker, because runtime theming is handled by `AppTheme`.
- [x] `WKApplication` is `true` in the generated Watch `Info.plist` — verified
  in a Release build product on 18 July 2026. The key is injected by Xcode's
  generated-Info.plist path (`GENERATE_INFOPLIST_FILE = YES`), so its absence
  from the source tree is not an upload risk.
- [x] `LSApplicationQueriesSchemes` in the iPhone `Info.plist` declares exactly
  the seven AI-app schemes `AICoachLauncher` probes with `canOpenURL`
  (`chatgpt`, `claude`, `googlegemini`, `perplexity`, `ms-copilot`, `poe`,
  `grok`), so no scheme is probed undeclared and the launcher cannot silently
  report every app as uninstalled.
- [x] WatchConnectivity transit uses `sendMessage`, `transferUserInfo`, and
  `transferFile` (the latter with an ephemeral temporary-directory copy that is
  deleted after hand-off and never backed up); `updateApplicationContext` is
  not used. This is local device-to-device sync, consistent with the disclosed
  privacy posture.

---

## Screenshot and demo-video plan

### Required formats

- [x] Prepare an upload-ready screenshot package under
  [`docs/app-store-screenshots/`](../app-store-screenshots/README.md): five
  iPhone 6.9-inch PNGs at 1320 x 2868 and four physical Apple Watch Series 7
  (45 mm) PNGs at 396 x 484. Dimensions and absence of alpha were verified on
  6 August 2026.
- [x] Upload an accepted iPhone 6.9-inch portrait set: 1260 x 2736,
  1290 x 2796, or 1320 x 2868 pixels. A separate 6.5-inch set is only required
  when no 6.9-inch set is supplied. **Owner verification — 6 August 2026:** all
  five 1320 x 2868 screenshots were uploaded to App Store Connect.
- [x] Upload all four 396 x 484 Series 7 Watch screenshots consistently across
  every localization. A separate 41 mm plus 45 mm set is not required. **Owner
  verification — 6 August 2026:** all four screenshots were uploaded.
- [x] Confirm the accepted dimensions in Apple's current
  [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
  immediately before capture. **Verified 6 August 2026.**

### Recommended shot list

Use one theme across the set. The first three images carry the most weight in
search results.

- **Watch:** live scoreboard mid-match, match setup, live stats,
  point-category sheet, and history.
- **iPhone:** live scoreboard, match detail stats, points graph with overlays,
  AI Coach sheet, archive list, and Manual Match Entry.
- Capture HealthKit-dependent screens on real hardware; simulators cannot
  provide authentic HealthKit workout data.
- Record the demo video on real devices where possible: Watch scoring -> iPhone
  live scoreboard -> foreground announcements.
- The upload package intentionally uses the latest completed match with point
  statistics from the 6 August full-fidelity archive. Its authentic score,
  outcomes, steps, calories, heart-rate samples, coaching insights, and Pulse
  Coach output are shown; no screenshot data was fabricated.

---

## App Store Connect checklist

### Build and compliance

- [x] Blockers 1-4 resolved in code, configuration, tests, and public copy;
  PR #78's final TestFlight device verification remains the separate next gate.
- [x] Archive and validate with Xcode 26 / the iOS 26 SDK or newer. Submissions
  have required this toolchain since 28 April 2026; see
  [Upcoming Requirements](https://developer.apple.com/news/upcoming-requirements/).
- [x] Test the validated build on a real iPhone and Apple Watch, then
  TestFlight. Verified across the 4-6 August 2026 device passes and the
  build-2 TestFlight upgrade install ahead of the 6 August 2026 submission.
- [x] HealthKit and iCloud production capabilities/container verified for the
  iPhone and Watch App IDs and signed products.
- [x] Final bundle ID `ehsan.DeuceMate` explicitly accepted as permanent.

### Store record

- [x] App Review notes start with the no-Watch Manual Match Entry path and
  include the hardware demo video. Manual Match Entry is first (see Item 6);
  no demo video was attached for the 6 August 2026 submission, but the
  17 August 2026 Resolution Center reply links the physical-device recording
  (see Item 6; the video has since been taken down and the link is marked
  `<video removed>` pending a replacement).
- [~] App Privacy answers are based on final behavior, not the old absolute
  "on-device only" wording. *Some* answer was necessarily submitted as part of
  the mandatory App Store Connect submission flow, but the exact selected
  value is unconfirmed — see the matching item under Blocker 4 above.
- [x] Current age-rating questionnaire completed and metadata updated to match.
  Confirmed 9+ on 6 August 2026 (see Item 7).
- [x] EU Digital Services Act trader/non-trader status supplied (declared
  non-trader). See Apple's
  [DSA guidance](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/).
- [~] Content Rights question, support contact, copyright, app availability
  (including Mac/Vision compatibility), and manual/automatic release mode set.
  Content Rights and release mode are mandatory to submit, so both are set;
  worth a quick spot check that the Mac/Vision-compatibility toggle reflects
  the intended iPhone/Watch-only availability.
- [ ] Accessibility Nutrition Labels claimed only after auditing the supported
  common tasks on both iPhone and Watch.
- [~] Privacy, Support, and Marketing URLs rechecked while logged out immediately
  before submission. Whether this recheck happened during the 6 August 2026
  submission window is unconfirmed. **Separately re-verified 12 August 2026**
  (six days after submission, so it doesn't stand in for the pre-submit check):
  all three (`emrahman.github.io/DeuceMate/`, `/privacy.html`, `/support.html`)
  returned HTTP 200 on an unauthenticated request.
- [x] Correct iPhone and Watch screenshot sets uploaded and accepted. Uploaded
  6 August 2026 (see Screenshot and demo-video plan); acceptance confirmed by
  the successful 6 August 2026 submission.

### Final smoke test

- [x] Fresh install without a paired Watch can create, inspect, and export a
  manually entered match. Verified in the **Concise final-candidate smoke
  pass** above.
- [x] Paired Watch can create a match, live-sync it, finish it, and recover it on
  iPhone without duplicates. Verified in the **Next manual pass** section above
  (item 2, fourth bullet).
- [x] A fresh Watch install presents the optional HealthKit request; granting
  access starts or resumes one Tennis workout per match and records only the
  measurements the user authorized. Verified 4 August 2026.
- [x] HealthKit denial/revocation never blocks scoring or corrupts a match.
  Fresh-install denial passed on the production TestFlight build on 1 August
  2026; revocation passed on signed hardware on 4 August 2026.
- [~] On iPhone, the Per-point avg heart-rate view's own HealthKit prompt
  handles grant, denial, and unavailable states without affecting the rest of
  the match detail. Grant and denial passed on the production TestFlight build
  on 1 August 2026; HealthKit unavailable remains outstanding.
- [x] iCloud disabled/signed out never blocks local history; a later sign-in
  backs up and restores the stripped archive correctly. Verified 4 August 2026.
- [x] The automatic app-managed iCloud archive contains no HealthKit-derived
  values; any approved user-initiated export follows the final disclosure and
  consent design. Verified through production-container and device-backup restore
  checks by 4 August 2026.
- [x] Foreground announcements work; locking/backgrounding the iPhone stops them
  without a background-audio entitlement. Verified on the production TestFlight
  build on 1 August 2026.
