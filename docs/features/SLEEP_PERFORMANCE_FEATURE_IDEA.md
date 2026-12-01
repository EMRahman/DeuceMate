# Feature Idea: Sleep before matches (sleep ↔ performance)

## Status
**Idea — not planned, not scheduled.** Captured 1 December 2026 for future
consideration. No code changes have been made. Promote it to a `_PLAN.md` before
building, after the open questions below are resolved.

## TL;DR
With the user's permission, read the sleep Apple Health already records and show
it next to the match it preceded: "6 h 10 min asleep the night before" on a match
report, and, once there's enough history, a Trends view asking whether the user
plays differently after short or broken nights.

Keep it **iPhone-only and read-on-demand**. HealthKit stays the store: sleep is
never written to `MatchRecord`, never sent to or from the Watch, never in the
iCloud backup, and never in an export unless a later phase adds its own
disclosure. This avoids the costliest parts of this codebase: the persisted
schema, sync wire keys and the iCloud Health rules.

Main risk: coverage. People often charge their Watch overnight, and that Watch
is also the scorer. Many matches will have no sleep data, so every surface must
say how many matches it is based on and show a gap rather than a zero.

---

## Why it's worth doing

Sleep is one of the few factors outside the court that a recreational player can
change and that plausibly affects results: reaction time, error rate, how well
they hold up in the deciding set. DeuceMate already has the other half of the
comparison: per-match unforced errors, first-serve %, break points, and the
Fatigue first-set-versus-final-set metrics (`HEALTH_TRENDS_PLAN.md` §3). Putting
the two side by side answers a question no screen currently answers: "Do I play
worse after a bad night, and by how much?"

---

## Data source

Apple Watch sleep tracking, and third-party trackers such as Oura, Whoop and
Withings, write to HealthKit. On the iPhone, DeuceMate would read:

| HealthKit type | Use | Phase |
|---|---|---|
| `HKCategoryType(.sleepAnalysis)`: `asleepCore` / `asleepDeep` / `asleepREM` / `asleepUnspecified` / `awake` / `inBed` | Time asleep, time in bed, efficiency, stage split, number of awakenings | 1 |
| `HKQuantityType(.restingHeartRate)` | Readiness context: resting HR versus the user's 30-day baseline | later |
| `HKQuantityType(.heartRateVariabilitySDNN)` | Readiness context: overnight HRV versus baseline | later |
| `HKQuantityType(.appleSleepingWristTemperature)`, `.respiratoryRate` | Probably never, because they add a medical feel without clear tennis value | — |

Read on the **iPhone**, not the Watch. The phone's HealthKit store holds the
whole history. The Watch's store is a partial, recent subset, and nothing about
this feature needs to happen on the wrist during a match.

### Data traps (these must be in the plan)

1. **Overlapping sources.** HealthKit doesn't merge category samples. A user
   with both an Apple Watch and an Oura ring has two overlapping copies of the
   same night, and summing them doubles the sleep. The plan needs a source rule
   (prefer one source per night, using the one with the most staged samples, or
   merge time intervals before summing) and a test for it.
2. **`asleepUnspecified` vs staged.** Older data and some third-party apps
   record only "asleep" with no stages. The stage split must read "Stages not
   recorded", not "0 min deep".
3. **`inBed` overlaps `asleep*`.** Time in bed is its own interval and must not
   be added to time asleep.
4. **Denied read looks like no data.** HealthKit never tells an app that read
   access was denied. Copy must say "No sleep recorded", never "Permission
   denied", and must not keep re-prompting (see `MatchTrackingStatus` /
   `HealthAccess` for how Health access is described today).
5. **`nil` is never zero** (the same rule as `HEALTH_TRENDS_PLAN.md` trap 1). A
   night with no samples gives no dot, not a 0 h night.

---

## Which night belongs to a match

This needs to be a pure, tested Core policy (working name `SleepWindowPolicy`),
because the edge cases are where the feature would quietly be wrong:

- **Anchor:** the match's first play-session start (`MatchRecord.startTime`).
  For a multi-day resumed match, use the first session only. A match resumed the
  next day doesn't get a second night (`MatchSessions`).
- **The "main sleep":** the longest merged sleep period that **ends** within a
  window before the anchor, for example between 18 hours before and the anchor
  itself. A 7 am match takes last night. A 7 pm match takes last night too, not
  an afternoon nap.
- **Naps:** sleep periods shorter than about 3 hours are kept apart from the
  main sleep and shown as "+ 25 min nap". They are never added to the main sleep.
- **Ownership:** a night belongs to the **first** match after it. With two
  matches in one day, the second shows the same night with an "also before your
  earlier match" note. It isn't counted twice in Trends.
- **Time zones / travel:** compare absolute `Date`s. Use only local calendar
  dates for captions (as `MatchChronology` does).

---

## Metrics

Per night (Phase 1):

- **Time asleep** (sum of `asleep*`, after the overlap rule above)
- **Time in bed** and **efficiency** (asleep ÷ in bed), only when `inBed` exists
- **Stage split** (deep / REM / core), only when staged
- **Awakenings** (count of `awake` periods ≥ N minutes inside the main sleep)

Across nights (Phase 2, personal and baseline-relative, never population norms):

- **vs your usual**: last night against the user's 14- or 30-night median
  ("52 min less than usual")
- **3-night sleep debt**: the sum of shortfalls against that median
- **Consistency**: how far bedtime moved from the user's median over 7 nights

---

## Presentation

### Phase 1: match report (iPhone)
A compact **"Sleep before this match"** row in `MatchDetailView`, near the Health
sections: time asleep, efficiency and stage chips, the "vs your usual" delta, and
a tap-through to a small breakdown. It is hidden when sleep access is off. When
access is on but the night has no data, it reads "No sleep recorded the night
before".

### Phase 2: Trends (iPhone)
A **Sleep** group on the Trends screen (`Views/Trends/`, new `TrendMetricGroup`):

- Bucket matches by time asleep (e.g. < 6 h, 6–7 h, 7–8 h, ≥ 8 h, or by
  "below / near / above your usual", which handles different personal needs
  better) and show **pooled** UE rate, first-serve %, points-won % and the
  Fatigue deltas per bucket. Pool as Σnum/Σden, never as a mean of per-match
  rates (the `PerformanceTrends` rule).
- Hide a bucket below a minimum number of matches, and caption how many scoped
  matches had sleep data at all (as the Fatigue group already does for Health
  coverage).
- Wording is **association, not cause**: "In matches after < 6 h sleep, your
  unforced-error rate was 18% vs 13%." Never "sleep caused…". Short nights tend
  to come with early tournament starts, travel and tougher draws, so the screen
  must not overclaim.

### Later / maybe
- **Watch pre-match chip:** "Slept 6 h 10" on the start screen next to the
  tracking strip. This needs a Watch-side read or a one-off phone → Watch push,
  so it's deferred because it reopens the sync and settings questions this idea
  avoids.
- **Rec Coach / AI Coach:** a coaching line such as "your last three losses all
  followed short nights" (`RecCoachInsights`), and an opt-in sleep summary in
  the AI prompt. See the export note below.

---

## Architecture & invariants

| Concern | Decision | Why |
|---|---|---|
| Where it's stored | **Nowhere new.** It's queried from HealthKit when a screen needs it, with an optional in-memory cache keyed by match ID. | No `MatchRecord` field means no §4 backward-compat recipe, no golden-file append and no merge-clock work. |
| If caching is ever needed | A backup-excluded sidecar like `HealthSidecarPolicy`'s, never in the iCloud backup | App Store Guideline 5.1.3(ii): HealthKit data stays out of iCloud (`ArchiveBackupPolicy`) |
| Watch / sync | None in Phases 1–2. No `MatchSyncKey`. | The Watch owns live scoring, and sleep is irrelevant to it |
| On/off setting | A phone-local `sleepInsightsEnabled` key, **not synced**. Add it to the CLAUDE.md §0 phone-local exceptions list. | It's a phone-only display choice, like the Trends filters |
| Pure logic | Core: the night value type (e.g. `SleepNight`), `SleepWindowPolicy`, overlap/source merge, the baseline, Trends bucketing. All in `DeuceMateCoreTests`. | The CLAUDE.md rule: logic lives in Core with tests; Core stays HealthKit-free (map HealthKit samples onto a portable struct, as `HealthAccess` does) |
| HealthKit adapter | A new iOS `HealthKitSleepFetcher.swift`, next to `HealthKitHRFetcher` | Follows the existing pattern; the new file goes in `docs/architecture/file-inventory.md` |
| Permission | Ask for the extra read type **only when the user turns the feature on**, not at first launch | Asking only when needed makes it clear why the app wants it |

### Privacy & App Store
- Update `NSHealthShareUsageDescription` (in both the pbxproj build settings and
  `Info.plist`) to mention sleep. That's a build-setting edit, so flag it in the
  PR (CLAUDE.md §0).
- Update the published privacy policy (`docs/website/privacy.html`) and the App
  Store privacy label (`docs/release/APP_STORE_METADATA.md`), and add to
  `docs/architecture/health-data-flow.md`.
- **Exports:** sleep is excluded from every export and from the AI hand-off in
  Phases 1–2. If a later phase adds it, it must go through
  `HealthExportConsent` (named in the disclosure with the other fields), stay
  off by default like private notes (`ExportInclusionDefaults`), and never
  appear in the opponent's perspective HTML.
- No use beyond showing the user their own data. There is no analytics in the
  app, and this must not add any.

### Browser demo parity
The `try.html` iPhone replica would need an invented sleep night per demo match,
labelled as simulated like its other sensor data, plus the Trends Sleep group
(`phone-demo-reports.js`, `phone-demo-trends.js`). See
`IPHONE_DEMO_PARITY_PLAN.md`.

---

## Phasing

1. **Phase 1:** permission and Settings toggle, the Core night policy with
   tests, and the match-report row. Small and self-contained, and on its own
   shows whether users wear their Watch to bed.
2. **Phase 2:** baseline and the Trends Sleep group, with coverage gates.
3. **Phase 3 (optional):** readiness context (resting HR / HRV), a Rec Coach
   line, and opt-in sleep in exports / AI Coach behind the consent gate.
4. **Phase 4 (deferred):** the Watch pre-match chip.

---

## Open questions to resolve before promoting this to a plan
1. **Coverage reality.** How many matches actually have a night of sleep data
   for a typical user? If most people charge overnight, Phase 2 may never reach
   its minimum sample size. Check this with Phase 1 before building Phase 2.
2. **Absolute vs personal buckets.** Fixed hour bands are easier to read.
   "Relative to your usual" is fairer across people. Pick one, or offer a toggle.
3. **Which source wins** when several apps write sleep: the one with the most
   staged samples, the user's Health "data source priority" (not readable by
   apps), or a picker?
4. **Should the Trends screen's existing filters** (format, singles/doubles,
   competition, opponent) apply to the Sleep group? Probably yes, which shrinks
   the sample further.
5. **Is a medical-adjacent screen worth the review risk?** Keep the wording to
   "your own data, your own matches", with no health advice and no "you should
   sleep more".

## Related
- `HEALTH_TRENDS_PLAN.md`: coverage gates, `nil`-is-never-zero, the Fatigue group
- `PERFORMANCE_TRENDS_PLAN.md`: pooling and Trends filters
- `HEALTH_EXPORT_CONSENT_PLAN.md`: the gate any future sleep export must pass
- `docs/architecture/health-data-flow.md`: where Health data may and may not go
