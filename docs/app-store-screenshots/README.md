# App Store screenshot upload package

Two kinds of asset live here:

- **Advertisement frames** ([`iphone-6.9-marketing/`](./iphone-6.9-marketing/)) —
  three art-directed frames with headlines and device framing, generated from
  [`marketing/`](./marketing/). These lead the gallery.
- **Raw product screenshots** (`iphone-6.9/`, `watch-45mm/`) — captured from the
  current codebase and physical Watch hardware, with no device frames,
  marketing overlays, or alpha channel. Capture dates are recorded below.

## iPhone upload order (10 slots)

The App Store shows roughly the first three screenshots in search results, so
the ad frames take those slots and the raw captures follow for anyone who taps
through. All ten are 1320 x 2868 with no alpha — a set must be one size.

| # | File | Kind |
|---|------|------|
| 1 | `iphone-6.9-marketing/01-watch-and-iphone.png` | ad — Watch scorer + iPhone companion |
| 2 | `iphone-6.9-marketing/02-match-analysis.png` | ad — momentum graph |
| 3 | `iphone-6.9-marketing/03-ai-coach.png` | ad — AI coach hand-off |
| 4 | `iphone-6.9/01-match-overview.png` | raw — result, Match Info and graph |
| 5 | `iphone-6.9/08-compare-previous-match.png` | raw — Compare with Previous Match |
| 6 | `iphone-6.9/04-coaching-insights.png` | raw — ranked Coaching Insights |
| 7 | `iphone-6.9/05-match-archive.png` | raw — In Progress first, then Past Matches |
| 8 | `iphone-6.9/06-trends-overview.png` | raw — Trends filters and Errors |
| 9 | `iphone-6.9/09-opponent-head-to-head.png` | raw — opponent playing style, head-to-head and Prepare Game Plan |
| 10 | `iphone-6.9/10-game-plan.png` | raw — Prepare Game Plan, ready on arrival |

### What changed for 1.5.1

1.5.1 makes the iPhone Matches screen more compact, so the screenshot showing
it and the ad frame that composites it were recaptured on 22 December 2026.
Slot order is unchanged.

- `iphone-6.9/05-match-archive.png` (slot 7) — the combined Trends and
  Opponents card, the backed-up iCloud icon in the toolbar, **In Progress · 1**
  and **Completed · 67**. iPhone 18 Pro Max simulator (iOS 27.2), status bar
  9:41, from the same sanitized 20 December archive as 1.5.0.
- `iphone-6.9-marketing/01-watch-and-iphone.png` (slot 1) — rebuilt with
  `marketing/build.sh`. Ads 2 and 3 are unchanged.

No scratch build was needed: `ScreenshotTests/test_captureMatchArchive` launches
with the DEBUG-only `--screenshot-mode`, which shows iCloud as backed up and
hides the export reminder (#264; see `docs/screenshots/README.md`).

### What changed for 1.5.0

1.5.0 lists unfinished matches first on both apps, so the two screenshots that
show a match list were recaptured on 20 December 2026 and uploaded to App Store
Connect the same day. Slot order is unchanged.

- `iphone-6.9/05-match-archive.png` (slot 7) — the Matches screen with
  **In Progress · 1** above **Past Matches**, "Backed up to iCloud", Trends and
  Opponents. iPhone 18 Pro Max simulator (iOS 27.2), status bar 9:41.
- `watch-45mm/06-watch-past-matches.png` (slot 6) — **In Progress · 1** above
  **Completed · 25**. Apple Watch Series 7 45 mm simulator (watchOS 26.2); this
  replaces the 6 August physical-device capture. `simctl status_bar` doesn't
  work on watchOS, so the clock shows the capture time.
- `iphone-6.9-marketing/01-watch-and-iphone.png` (slot 1) — rebuilt with
  `marketing/build.sh`, because it composites `05-match-archive.png`. Ads 2 and
  3 don't use either new capture and are unchanged.

Both captures come from a sanitized copy of the owner's 20 December archive
(68 matches, 1 in progress): every player renamed to a generic name and all
notes and playing-style notes removed. The archive was seeded with
`DeuceMateArchiveTool seed`; the Watch got the latest 25 completed and 1
unfinished match as `matchHistory.json`.

> **The iCloud line needed a scratch build.** Simulators here can't turn on
> iCloud Drive, so the real app shows "iCloud unavailable". The iPhone capture
> came from a throwaway build in a separate clone whose
> `PhoneStatsStore.iCloudBackupStatus` returned `.backedUp`; that change was
> never committed. The Matches-screen export reminder was also switched off on
> the simulator (`archiveExportReminderEnabled` = NO). A DEBUG-only screenshot
> mode that does both is a planned follow-up, so the next capture needs no
> patch.

### What changed for 1.4.0

- **Remove in App Store Connect:** the 1.3.1 slot 6 (`03-match-stats.png`) and
  slot 9 (the old opponent page).
- **Upload, in this order:** the recaptured `iphone-6.9/09-opponent-head-to-head.png`
  (condensed Playing Style card with notes, gear for Manage, Prepare Game Plan)
  and the new `iphone-6.9/10-game-plan.png`. New uploads land at the end, so the
  result is the order in the table above with no dragging: Trends moves up to
  slot 8.
- `03-match-stats.png` stays in this folder but is no longer uploaded. Ad 02
  already shows match analysis, and Game Plan is 1.4.0's headline feature.

### What changed for 1.3.1

- **Replace in App Store Connect:**
  - Slot 9, `iphone-6.9/09-opponent-head-to-head.png`, which now shows Head to Head
    first and the Manage button.
  - Slot 10, `iphone-6.9/06-trends-overview.png`, which now shows the competition
    and opponent filters.

### What changed for 1.3.0

- **Replace in App Store Connect:** slots 1, 4, 7 and 8.
- **New:** slots 5 and 9. They take the places of `02-points-momentum.png` (ad 02
  already shows the graph) and `07-trends-serve-return.png` (the second Trends
  shot), which stay in this folder but are no longer uploaded.
- **Unchanged:** ads 02 and 03, `03-match-stats.png` and `06-trends-overview.png`.
- **Ad 03 keeps its existing AI Coach capture on purpose.** Its new Prompt Contents
  section only appears for a match with player details or a note, so the capture
  is still accurate for other matches. The simulator cannot show installed AI
  apps, so a retake needs a physical iPhone with those apps.

Player names in the new captures are fictional. The source archive was copied
with each real player replaced by a generic name and its notes and oldest
matches removed. Never commit that archive or capture real names.

Slot 1 exists because nothing in the previous all-iPhone gallery told a shopper
browsing on an iPhone that this is an **Apple Watch** app — the single most
important fact about the product.

The Watch set keeps its six raw captures unchanged: Apple shows those in the
Watch section, where framing a Watch inside a drawn Watch adds nothing.

## iPhone 6.9-inch

Directory: [`iphone-6.9/`](./iphone-6.9/)

All ten PNGs are **1320 x 2868**, portrait, with no alpha. Items 2 and 3 were
captured on the iPhone 17 Pro Max simulator using the point-tracked match
`44ACB61B-BBF0-444C-86BC-2A0125E0DF6D` (5 August 2026, 3-6 1-6, 124 tracked
points), from `deucemate_archive_2026-08-06.json`. Items 5–7 were captured in
September 2026 from the supplied full-fidelity archive after excluding its five
newest short-format matches (three Super Tiebreak and two Perpetual Points).
Items 1, 4, 5, 8 and 9 were recaptured in November 2026 for 1.3.0 on the same
simulator from a sanitized copy of the current archive; the overview, comparison
and archive use the 2 November match and Coaching Insights the 15 October match.
Item 6 was recaptured on 4 November 2026 for 1.3.1 on the iPhone 18 Pro Max
simulator (same 1320 x 2868 size) from a sanitized copy of the 2 November archive.
Item 9 was recaptured the same day, on the same simulator and from a sanitized copy
of the same archive.

1. `01-match-overview.png` - completed score, result, points split, Match Info,
   and graph
2. `02-points-momentum.png` - full-screen point momentum, authentic health
   overlays, and outcome filters
3. `03-match-stats.png` - outcome and serve comparisons
4. `04-coaching-insights.png` - match duration and ranked coaching
5. `05-match-archive.png` - In Progress above Past Matches, the iCloud line,
   Trends summary and Opponents (recaptured for 1.5.0)
6. `06-trends-overview.png` - trend filters including competition and opponent,
   Errors, and Serve & Return
7. `07-trends-serve-return.png` - Serve & Return and Attack history (not uploaded
   since 1.3.0)
8. `08-compare-previous-match.png` - this match next to the previous match against
   the same opponent
9. `09-opponent-head-to-head.png` - playing style card with notes, head-to-head,
   Prepare Game Plan, and past matches
10. `10-game-plan.png` - Prepare Game Plan as it opens: Upcoming, Matches,
    Includes, Focus and the hand-off

Items 9 and 10 were captured on 19 November 2026 for 1.4.0 on the iPhone 18 Pro
Max simulator (iOS 27.2) by `ScreenshotTests.test_captureGamePlanScreens`, from a
sanitized copy of the owner's 19 November archive: every player renamed to a
generic name, all private notes removed, and the playing-style notes replaced by
one invented note on the opponent shown.

This one 6.9-inch set satisfies the iPhone screenshot-size requirement; do not
mix in the older 6.3/6.5-inch files from `docs/website/screenshots/` for this
slot. App Store Connect scales this highest-resolution set for smaller iPhones.

## Apple Watch

Directory: [`watch-45mm/`](./watch-45mm/)

All six PNGs are **396 x 484**, portrait, with no alpha. Items 1–5 were
captured manually on a physical Apple Watch Series 7 45 mm — the four new 1.1.0
shots on 19 August 2026, `03` on 6 August 2026. Item 6 was recaptured for 1.5.0
on 20 December 2026 on a Series 7 45 mm simulator (see "What changed for 1.5.0"
above).

1. `01-watch-home.png` - start screen: remembered setup row and the
   Points / Health / Pulse tracking chips
2. `02-watch-match-setup.png` - the Singles/Doubles + format sheet
3. `03-watch-live-scoreboard.png` - the primary live-scoring experience
4. `04-watch-changeover-prompt.png` - the set-complete changeover modal
5. `05-watch-changeover-sticky.png` - the sticky ends reminder that follows it
6. `06-watch-past-matches.png` - In Progress above Completed, synced history

Reordered for 1.1.0 to run in the order a player meets them — set up, score,
change ends, review — rather than leading with the scoreboard. Items 1, 2, 4
and 5 are the 1.1.0 features; `03` and `06` carry over unchanged from the
6 August set (`03` is the former `01-watch-live-scoreboard.png`, renamed).

> **`03-watch-live-scoreboard.png` is a build input.** The App Store ad frame
> `01-watch-and-iphone.png` composites it, so `marketing/build.sh` reads it by
> path. Renaming it again breaks that build — loudly, at the staging `cp`, not
> silently — so update `marketing/build.sh` and its README in the same change.

All six were uploaded into the same 396 x 484 Watch set.

## Validation performed

Every PNG was opened for a visual check and verified with `sips` for its exact
pixel dimensions and `hasAlpha: no`. The iPhone capture UI test passed against
the seeded real archive; Watch images 1–5 are physical-device captures and 6 is
a simulator capture (1.5.0).

The supplied full-fidelity archive restores the match's recorded steps,
calories, and heart-rate samples alongside its score and point outcomes. Those
real measurements are visible in the graph and Pulse Coach capture; no health
values were generated or invented for the screenshots.

1.3.0 went live with its captures on 4 November 2026. The separate hardware demo/review video described in
`docs/release/SUBMISSION_REVIEW.md` still needs to be recorded on the physical
iPhone and
Apple Watch and attached in App Store Connect.
