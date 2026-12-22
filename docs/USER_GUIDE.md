# DeuceMate User Guide

The complete reference for everything DeuceMate does — every gesture, match
format, statistic, coaching rule, and export mode. For a quick overview, see
the [project README](https://github.com/EMRahman/DeuceMate#readme); for help
and FAQs, see the [support page](https://emrahman.github.io/DeuceMate/support.html).

**Contents**

- [Animated guide](#animated-guide)
- [Score Tracking](#score-tracking)
- [Match Logistics](#match-logistics)
- [Point Outcome Tracking & Quantitative Analysis](#point-outcome-tracking--quantitative-analysis)
- [AI Coaching Prompts & Further Analysis](#ai-coaching-prompts--further-analysis)
- [Battery Usage](#battery-usage)
- [Padel compatibility](#padel-compatibility)
- [Tricky tennis rules to remember](#tricky-tennis-rules-to-remember)
- [Requirements](#requirements)

---

## Animated guide

On the watch, open **Guide → Animated guide** while no match or setup is active.
New users may also see **Learn the controls → Show guide / Not now** after launch
restoration and the Health permission presentation finish. Not now or dismissal
suppresses future automatic offers; Guide remains available.

Watch nine situations: winning, losing and undoing a point, recording an
unforced error, marking a second serve, recording a double fault, finding the
error stats, winning a game, and the 6–3 set-end reminder. Point tracking must
be enabled in a real match to record the outcomes and find their statistics.
The guide animates each gesture and shows the response. It selects categories,
scrolls stats and acknowledges messages for you. Use **Next** or **Previous**
at any time; the result waits for you. Previous starts that example again.
There are no lesson or replay menus and no gestures for you to perform.
Reduce Motion uses static arrows with the same explanations and screen responses.

The guide works offline, changes no real score or setting, and saves no match or
workout. **Done** closes the final Ready to play screen. Enable **Track point
outcome** in Settings before a real match to collect error statistics; detailed
shot tracking adds the ending-shot selection shown in the error example.

## Score Tracking

DeuceMate handles the full complexity of tennis scoring automatically so you never have to keep score in your head.

**Gesture-first scoring on Apple Watch**

| Gesture | Action |
|---------|--------|
| Swipe up | Award point to you |
| Swipe down | Award point to opponent |
| Double tap | Toggle second-serve context (yellow "2" badge on server indicator) |
| Swipe left | Undo last point (full game-state rollback) |
| Swipe right | Open live stats view |

**What the app tracks automatically**
- Point scores (Love / 15 / 30 / 40 / Deuce / Advantage)
- Game scores per set
- Set scores across the match
- Tiebreak point sequences with correct serve rotation
- Server identity — rotates automatically after each game and at tiebreak milestones
- Second-serve context — manually marked with a double-tap, drives double-fault detection and coaching metrics
- Break-point status — flagged in real time when the returner can win the game
- Side changes — visual prompt fires at the correct game totals; compass badge shows court bearing

**Match formats**

| Format | Sets | Deciding set |
|--------|------|--------------|
| Standard (Best of 3) | Win 2 | 10-point super tiebreak |
| Best of 3 — Full Final Set | Win 2 | Full set + 7-point tiebreak at 6–6 |
| Super Tiebreak | Single 10-point tiebreak | — |
| Perpetual Super Tiebreak | Ongoing tiebreak series (draw result when tied) | — |
| Short Sets | Single set to 4 games (by 2); 7-point tiebreak at 4–4; deciding point at deuce | — |
| FAST4 | Single set to 4 games; 5-point tiebreak at 3–3; deciding point at deuce | — |
| Quick 4 Games | Single set, first to 3 games; at 2–2 one sudden-death point decides | — |
| Perpetual Points | Continuous point accumulation | — |

Supports both **singles** and **doubles** with full service-order management for both teams.

**Undo stack** — every swipe left rolls back the complete game state: score, server, set progress, break-point flag, and any mid-game categorisation. Undo works across game and set boundaries.

**Persistent state** — the app automatically saves and restores an in-progress match when sent to the background. Pick up exactly where you left off after a notification, wrist-down pause, or overnight.

**Point Confirm Highlight** — when you score on the watch, the point badge blinks twice so a registered point is unmissable. While your finger is still down, the row that will receive the point also lights up green (a win) or red (a loss) so a wrong-direction swipe is visible before you lift (watch and iPhone Input). Toggle in Settings.

**Swipe vibration** — turn this on in watch Settings (or in the iPhone's Settings under Apple Watch; the two stay in sync, last change wins) to feel a tap on your wrist when a swipe scores or undoes a point, with a different pattern for win, lose and undo. No tap means the swipe didn't count, which is useful when sweat or rain makes swipes unreliable. Off by default.

**Momentum strip** — an optional 8-slot indicator above the scoreboard colours the last eight points by winner, giving a glanceable read of who is on a run. Mirrored on the iPhone live scoreboard; toggle in Settings.

**Appearance themes** — five court-inspired colour skins (Classic, Clay Court, Grass Court, Hard Court, Hard Court Night) recolour both the watch and iPhone UI; the theme is synced between devices.

---

## Match Logistics

Everything needed to run a match from setup through completion, without paper or a separate scorekeeper.

**Match setup**
- Choose singles or doubles before starting
- Enter player names (used by the iPhone announcement engine for personalised score calls)
- Select the match format that matches your event rules
- Optionally link a HealthKit workout session for fitness data

**Doubles service management**
- Full four-player service rotation tracked automatically
- Receiving team chooses which player receives first at the start of each set
- The app enforces the correct receiver order within each set and rotates the receiving team between sets

**Court and side-change tools**
- Automatic side-change prompts fire at the correct game totals (after game 1, then every odd game)
- Compass badge calibrated to your court heading shows which end you are currently on, so you always know where to go at the changeover

**Health & fitness (optional)**
- HealthKit workout session for tennis activity type
- Live heart rate display during the match
- Calorie, step count, and distance tracking
- Per-set and total match timer showing accumulated active play duration

**Pausing and resuming a match**

Use the Watch's **End Match** action to park unfinished play, then open **Past
Matches → In Progress** on your Watch and choose **Resume this match**. If an
older unfinished match is only on your iPhone, tap **Sync to Watch** from its
match detail or opponent page first. The tennis score continues in the same
match. Confirmed resumes appear in Play sessions, point history and the points
graph; known break durations are shown, and older records may say the duration is
unknown. Merely reopening the live match or lowering your wrist adds no marker.

Recorded play time excludes explicit parked breaks. Each resumed workout starts
a new fitness session, with prior steps, distance and calories carried forward.
Heart-rate averages and movement lines respect known session boundaries. After
match point, the play clock stops, while the fitness workout continues until you
close/finalize the match. Some
fitness insights are withheld when continuous-play assumptions are unsupported.
Reports include the same session context. Updating both apps preserves all session
metadata; older app versions may omit it when rewriting a match.

**iPhone live scoreboard**
- Stadium-style scoreboard mirrors the watch in real time over WatchConnectivity
- Red LIVE badge with blinking indicator; screen stays on so you can leave your phone courtside
- Full set-score history plus current game score in standard tennis notation
- Reachable-session path for instant updates; durable transfer queue for when the phone is backgrounded

**Umpire-style announcements (iPhone)**
- iPhone speaks scores aloud as points are scored — proper tennis terminology ("Love", "Fifteen", "Deuce")
- Uses the player name set on the watch for personalised calls ("Advantage Ehsan")
- Plays while DeuceMate is open on screen — keep the app in the foreground courtside; routes through the iPhone speaker or a connected Bluetooth speaker
- Ducks other audio while speaking each score, then restores it between points

**iPhone Input (courtside scoring)**
- Lets a coach, umpire or friend keep score on the player's paired iPhone while the player wears the Watch — see the illustrated [courtside scoring guide](COURTSIDE_SCORING.md)
- Optional swipe-to-score directly on the iPhone live scoreboard — up for you, down for opponent, left to undo — mirroring the watch gestures
- The same post-point categorisation panel surfaces on the iPhone when outcome tracking is on
- The Watch's pause screens appear on the iPhone too: changeover reminders ("Even games – balls change ends") with **OK**, and doubles' **Who serves next? — Me / Partner**. Answering on either device closes the screen on both
- With iPhone Input off, the iPhone still shows those screens, read-only
- The watch remains the source of truth; iPhone inputs are forwarded to it, applied exactly as if done on the wrist, and only shown on the iPhone once the Watch confirms them
- If the iPhone can't reach the watch, the scoreboard says **Waiting for Watch** and shows the last score it received. Swipes and category buttons pause until the watch reconnects, so open DeuceMate on the watch to carry on

**Manual match entry**
- Reconstruct a match that started on paper (or after a watch crash) using a simple form on the iPhone
- Enter completed set scores, the current set/game/tiebreak score, server, and 2nd-serve flag
- The match is saved as in-progress in the archive and pushed to the watch so live scoring can resume there

**Match history**
- Unlimited local archive of completed and in-progress matches, with an automatic
  backup copy in your personal iCloud Drive when available; HealthKit measurements
  are excluded from that copy
- Pull-to-refresh; swipe-to-delete individual records
- In-progress matches appear at the top with a live indicator
- Per-match and per-set filtering throughout all statistics views — Duration, Steps, Calories, Coaching Insights, and every Outcome / Serve / Return / Break-point / Pressure / Rally / Score-state / HR section follow the All / Set 1 / Set 2 / Set 3 picker
- Tiebreak set scores render with a superscript parenthetical, e.g. 7‑6(7‑2)

---

## Point Outcome Tracking & Quantitative Analysis

When outcome tracking is enabled, every point is tagged with a cause and an ending shot. This turns a raw score into a structured dataset that drives all of the coaching metrics below.

### Point categorisation workflow

**Step 1 — Choose outcome** (after each point)

| Outcome | When available |
|---------|----------------|
| Winner | Always |
| Forced Error | Always |
| Unforced Error | Always |
| Double Fault | Only when 2nd-serve context is active and server lost |
| (Skip) | Tap to record score without categorising |

**Step 2 — Choose ending shot** (when Detailed Shot Tracking is on; skipped for Double Fault)

The app auto-routes the question and available options based on who served and who won the point, ensuring the shot is attributed to the correct player.

| Server | Who won | Outcome | Question asked | Ending shot options |
|--------|---------|---------|----------------|---------------------|
| Me | Me | Winner | Winning shot? | Ace · S+1 · Rally |
| Me | Me | Forced Error | Shot that forced it? | Serve · S+1 · Rally |
| Me | Me | Unforced Error | Shot of the error? | Return · Rally |
| Me | Opp | Winner | Winning shot? | Return · Rally |
| Me | Opp | Forced Error | Shot that forced it? | Return · Rally |
| Me | Opp | Unforced Error | Shot of the error? | S+1 · Rally |
| Me | Opp | Double Fault | *(n/a)* | *(auto-locked to Serve)* |
| Opp | Me | Winner | Winning shot? | Return · Rally |
| Opp | Me | Forced Error | Shot that forced it? | Return · Rally |
| Opp | Me | Unforced Error | Shot of the error? | S+1 · Rally |
| Opp | Me | Double Fault | *(n/a)* | *(auto-locked to Serve)* |
| Opp | Opp | Winner | Winning shot? | Ace · S+1 · Rally |
| Opp | Opp | Forced Error | Shot that forced it? | Serve · S+1 · Rally |
| Opp | Opp | Unforced Error | Shot of the error? | Return · Rally |

In this table "Me" and "Opp" are the two sides of the score. Doubles matches show your side as **Us**.

**Step 3 — Choose the player** (doubles only, and only when the app can't tell)

- Aces and double faults go to the server without asking.
- Return winners, missed returns and errors forced by the serve belong to the receiver. Partners keep their receiving sides for a whole set, so the app asks once per receiving team in each set, then fills in the player from the court side. If you pick the wrong player, undo back to that point and choose again.
- S+1 and rally shots always ask, because either partner may have hit them. So does the deciding point in no-ad formats, where the receivers choose the side.
- With Detailed Shot Tracking off, the app doesn't know how the point ended, so it asks for every outcome except double faults.

S+1 is the server's third shot (serve plus one). It appears only when the server's shots are being attributed.

After categorisation, the score updates, the point is saved to the match record, and game/set/match completion is checked.

### Statistics computed per match (and per set)

All metrics are available filtered to an individual set or across the full match.

**Points summary**
- Total points played, points won, points lost (with percentages)

**Serve performance**
- Service points win %
- 1st serve in % and win %
- 2nd serve in % and win %
- Double faults (count and as % of second-serve opportunities)

**Return performance**
- Return win % versus opponent's first serve
- Return win % versus opponent's second serve

**Break points**
- Opportunities as returner and conversion rate
- Break points faced as server and save rate

**Error analysis**
- Winners, unforced errors, forced errors, double faults (yours and opponent's)
- Self-inflicted losses % — own errors (UE + DF) as a share of points lost
- Winners-to-Unforced-Error ratio (W:UE) — target >1.0
- Aggression Index — winners as a share of all aggressive outcomes (W + UE)

**Pressure vs. normal points**
- Win rate on "big" points (break points, deuce/advantage games, tiebreak points) versus all other points

**Rally depth breakdown**
- Win rate at each rally length stage: Serve (shot 1) / Return (shot 2) / S+1 (server's 3rd) / Rally (4+ shots)
- Shows where in the rally you win or lose points most often

**Score-state win rates**
- Win rate at 30-All
- Win rate at Deuce / Advantage
- Win rate in tiebreak points

**Heart rate analysis (when HealthKit active)**
- Win rate by HR zone (Zone 1 Recovery through Zone 5 Max)
- HR timeline correlated with point outcomes

**Set durations**
- Elapsed time per set alongside the game score

### Automated coaching insights (RecCoach)

Coaching Insights shows **up to three compact observations**, with the match
figures emphasized before a short suggestion. It requires at least **20 points
with recorded outcomes** in the selected match or set. The engine ranks the
qualifying findings by severity, sample size and specificity, then removes
suggestions that overlap. Fewer than three observations may appear.

Most rate comparisons require at least **80% relevant tracking coverage**.
Untracked points do not count as successful first serves. A percentage-point
difference means subtraction: 60% versus 40% is a 20-percentage-point gap.
The thresholds below are product heuristics, not universal performance targets.

| Finding | When it qualifies | Suggested focus |
|---|---|---|
| Double faults on break point | At least one own double fault while facing break point; known tiebreak points are excluded. Still requires the 20-point minimum. | Practise your second-serve routine under pressure. Shows how many faults occurred on break points. |
| Frequent double faults | At least 3 faults across at least 4 service games, averaging at least 0.5 per game. Known tiebreak faults and tiebreak service runs are excluded from this frequency. | Practise a repeatable second-serve routine. |
| Low first-serve percentage | Below 50% in over at least 30 tracked service points. | If second-serve points won are below 45% over at least 8 opportunities, try slightly less pace or familiar spin. Otherwise test a larger target and compare service-point results. Second-serve opportunities here include double faults. |
| Weaker second serves in play | At least 8 first-serve points and 8 second serves in play; the second-serve win rate is at least 20 percentage points lower. | Review spin, placement and next-shot preparation. This comparison excludes double faults. |
| Serve/return imbalance | At least 20 serving and 20 receiving points; receiving win rate is at least 25 percentage points lower. | Review returns and following rallies. The gap alone does not explain the cause. |
| Missed returns | At least 10 tracked return attempts, with at least 3 unforced misses accounting for at least 25% of attempts. | Review return position, split-step timing and preparation. Requires the point to end on the return shot; excludes serve endings and opponent double faults. |
| Errors after the return | At least 10 receiving losses with known ending phases; at least 40% are unforced errors ending at Serve+1 or Rally. | Review recovery position, spacing and shot selection. These are distinct from missed return shots. |
| High share of own errors | At least 25 classified points and 15 classified losses; at least 55% of losses are unforced errors or own double faults. | Review preparation, spacing and shot selection. This broader observation can be displaced by more specific advice. |
| Pressure-point drop | Serving and receiving are compared separately. Requires at least 8 pressure and 15 ordinary points, and a win-rate drop of at least 20 percentage points. | Use your usual routine and a clear target. Pressure includes break points, deuce/advantage and tiebreak points; missing scores are not assumed ordinary. |
| Better results at Serve+1 than in rallies | On your service points, at least 8 Serve+1 endings and 8 Rally endings, with a win-rate gap of at least 15 percentage points. | Review how rallies were lost before changing tactics. These are ending phases, not exact rally lengths. |
| Decline between sets | Unforced-error share of classified losses rises at least 10 percentage points to at least 25%, with 12 classified losses per set; or point-win rate drops at least 15 percentage points after a set lasting at least 30 minutes, with 20 points per set and both durations recorded. | Review preparation, positioning and shot selection. If both findings qualify, they appear in one observation; the app does not diagnose fatigue from them. |

**Serving after higher recorded effort**

For the recorder's **singles matches**, the engine also compares the next service
point after higher versus lower recorded effort. It uses the preceding point's
heart rate or movement, with at least **10 usable observations in each group**.
Groups are split at the match/set sample median, and must differ on average by
at least **10 bpm or 5 steps**. It can highlight:

- First-serve percentage falling by at least **15 percentage points**.
- Double-fault rate rising by at least **10 percentage points**, with at least
  **3 faults** in the higher-effort group.
- Service-point win rate falling by at least **20 percentage points**.

The suggestion is: **“Practise resetting your breathing and serve routine between
points.”** At most one exertion observation appears. Eligible points must follow
each other within the same regular service game, with usable score context and
no timestamp gap above 90 seconds. Tiebreaks, game/set changes, missing records
and reset step counts cannot join unrelated rallies.

Steps include between-point movement, and heart rate is captured when points
are logged rather than immediately before the next serve. These findings show
an association; they do not establish that fatigue caused a decline or rallies
were too long. Doubles exertion advice is suppressed because the saved serving
side identifies the team, not the individual server. The app does not measure
serve speed or spin, and never prescribes a kick serve specifically.

The insights follow the active **All / Set 1 / Set 2 / …** filter. A selected set
is compared with its predecessor for set-change advice; All evaluates adjacent
set transitions and can select the strongest. Qualifying advice is not guaranteed
to appear if a stronger or overlapping finding takes its place. PulseCoach below
is a separate existing panel.

See the [coaching rules reference](features/COACHING_INSIGHTS_PLAN.md) for exact
advice wording, coverage exceptions, ranking and implementation details.

### PulseCoach insights (heart-rate gated)

When ≥10 heart-rate tagged points are available, the engine generates up to three HR-correlated observations:

1. **Zone delta** — identifies the HR zone where you win most versus least, when the gap is ≥15 percentage points across zones with ≥5 points each
2. **Break-point HR spike** — flags when you lose ≥60% of break points played with a HR above the median, pointing to a measurable pressure response
3. **Late-match decline** — catches a ≥15% win-rate drop in the second half of the match combined with a ≥10 bpm average HR climb

### Points graph

In the expanded graph, **Serving** appears with **Outcomes** only when point
outcome data was collected. This applies to singles and doubles. Points recorded
with tracking off still contribute to the score graph, but never to serve pills
or serve markers; the current tracking setting does not change older match data.

In doubles, the sides are **Us** and **Opponent**. A **Me / Partner / S1 / S2**
row at the top narrows the counts and graph marks in every section to the players
you pick; pick none for everyone. Outcomes and Ending Shots go by who hit the
winner or made the error, Serving by who served. Points where the player isn't
known are left out while a player is picked.

The match's **Stats** tab has the same player names above the bars: **Me** or
**Partner** narrows our side, **S1** or **S2** the opponents', in Outcome
Breakdown, Serve and Return. Tap a picked player again for the whole team. Who
received is worked out from that set's return winners and errors, and the screen
says how many points it couldn't place.

An interactive timeline view on iPhone plots cumulative points for both players across the whole match, with the following overlays and controls:

- **Per-player outcome scatter** — independently toggle Winner / Unforced / Forced / Double Fault dots for you and your opponent
- **Per-player ending-shot scatter** — independently toggle Serve / Return / S+1 / Rally dots for you and your opponent
- **Heart-rate overlay** — when HealthKit was active, BPM is plotted as a secondary axis (toggle on/off)
- **Steps overlay** — real per-point cumulative step counts plotted as a secondary axis (toggle on/off)
- **Set-boundary bands** — alternating background bands mark where each set begins and ends; tiebreak segments are visually distinct
- **Touch-to-inspect** — tap or drag along the chart to see cumulative point totals and the tennis score **after the selected point**, alongside scatter markers and overlay values
- **Expandable fullscreen view** — tap the expand icon for a fullscreen chart with pinch-to-zoom and pan; landscape orientation is enabled inside this view for a wider field of view

---

## Match dates and Trends

Completed matches appear by finish date in history and Trends. A match started
last week and finished today appears with today's results; its original start
is preserved. Details and shared reports show both dates for a match spanning
multiple local days. Older completed records without a finish date say **Played**.

Trends' Last 5/10/20 windows and comparisons use finish order. Recent windows may
therefore change after this update. **Include In-Progress Matches** remains off
by default; enabled matches use their last recorded point (or start when no
points were saved) and are labelled **Provisional** in chart selections. They
remain one match when completed. Player **last played** reflects recorded play,
so ending an old parked match today does not claim the opponents played today.

A normal finish is dated when the winning point was scored, even if you classify
it or close the match later. Undoing that point clears the finish; winning again
records the new instant. **End at Current Score** uses the time you choose that
action. Shared export filenames retain the original start date.

## Match Info, opponents and private notes

Match Info sits under the score on an iPhone match's detail screen. It starts
collapsed and remembers whether you left it open.

### Finding past matches

On iPhone, pull down at the top of **Matches** to reveal search by opponent or
doubles partner. Use the filter menu to combine status, match type, competition
and, with a paired Watch, storage location. **Clear all** clears active filters,
and **Cancel** hides the search bar. Unfinished matches appear in **In Progress**
above **Past Matches**, while a live match stays visible separately.

### Adding match details

Tap the Match Info row to add opponents, a partner in doubles, and a competition
type: friendly, league, tournament or practice. Tap the selected type again to
clear it. Recent players are offered first, or use **Search or add player**.
Nothing changes until you tap **Save**. Names then appear with the match in your
archive and in your Apple Watch's Past Matches.

The same screen changes a completed match between singles and doubles if it was
started as the wrong type. You can also do this from a completed match's stats on
Apple Watch. Scores and statistics are kept. Changing to singles keeps one
opponent and removes the partner.

### Opponents and head-to-head

**Opponents → Head-to-head records** on the Matches screen lists everyone you have
played. Each opponent's page shows their playing style, your past matches and your
record, with singles and doubles counted separately. Doubles records need the same
opponent pair and the same partner.

With a paired Watch, each match on the opponent’s page shows its last known
Watch status. Tap **Sync to Watch** beside an iPhone-only match to send it.
**Waiting for Watch** means the transfer is waiting for a connection or
background delivery. **Syncing…** means the app is waiting for confirmation.
**On Watch** means the Watch reported a saved copy. **Sync failed** means a
transfer or save failed. After a minute without confirmation, **Sync unconfirmed**
appears. Check the Watch or tap **Retry** in the match details or opponent’s page.

Open **Past Matches → In Progress** on the Watch to find resumable matches.
The Watch keeps up to 25 completed matches (including draws) and up to 15
unfinished matches. If your Watch already holds 15 newer unfinished matches,
finish or remove one before transferring an older unfinished match. To finish an
unfinished match early without playing further, use **End at Current Score** on
your iPhone. An older completed match may likewise fall outside the 25 completed
slots. Your live match is separate and the iPhone keeps its full archive.

The head-to-head line in Match Info counts your other matches against that
opponent and leaves out the one you are viewing, so for a completed match it shows
one match fewer than the opponent's page.

### Managing players

Handedness, backhand, play style and notes are optional. Tap **Save** to keep
changes to the name or playing style; going back with unsaved changes asks before
discarding them. In **Settings → Match Details → Players**
you can rename a player, merge duplicates, or forget a player. Forgetting removes
that player from every match and keeps them from returning through sync or a
backup.

### Compare with Previous Match

This opens the match next to an earlier one of the same type. With an opponent
added, it uses your last completed match against them. If you have not played them
before, it asks you to choose a match. With no opponent added, it uses your most
recent earlier match by finish date (last recorded activity for an unfinished comparison). **Choose Another Match** picks a different one at any time. A
figure shows "Not recorded" when a match did not track it.

### Private notes

Add a note of up to 4,000 characters from Match Info. It saves automatically.
Notes stay on your iPhone: they are not sent to your Watch or included in iCloud
backups, so **they do not come back after a device restore** unless you included
them in a manual archive. A note goes into a report, AI prompt or manual archive
only if you turn on the include option for that export.

### Names and notes in exports

Reports include player names unless you turn off **Include player names** in the
share menu. AI Coach prompts leave names and the note out unless you turn them on.
Spoken announcements never say names.

### Prepare a game plan for a rematch

On an opponent's page, **Prepare Game Plan** builds an evidence pack from the
singles matches you recorded against them, ready to hand to an AI app (ChatGPT,
Claude, Gemini and others) that writes the plan. DeuceMate prepares the pack;
you read the plan in the AI app. Nothing is sent until you copy, share or open
an app yourself, and opening an app doesn't mean it received anything.

1. **Upcoming match** — set the competition (it starts unset, so the plan doesn't
   assume another friendly), format, an optional date and an optional note about
   surface, conditions or a worry. These are your statements, not tracked data.
2. **Evidence** — the latest five matches are selected. Choose **Last 10**, any
   **Count**, **All**, or pick matches yourself, and filter by date or
   competition. Friendly, league, tournament and practice results stay separate;
   for a league match the pack asks the AI to lead with league evidence. Doubles
   matches are left out (this version prepares singles), and unfinished matches
   are only included if you turn that on, as partial evidence.
3. **Pack contents** — names and private notes are off each time. Turning notes
   on shows each selected match's note so you can leave any out. Heart rate,
   steps, calories and other Health data are never included.
4. **Detail and size** — **Full detail** includes every saved point;
   **Summary only** leaves the point rows out and says so. The **Estimated
   input** figure is an approximate token count of exactly what you'll share;
   AI services count slightly differently. For very large histories choose
   numbered parts — the pack asks the AI to wait for the last part.
5. **Hand off** — **Copy Prompt** copies the whole pack, **Share Evidence File**
   sends it as a .txt file with a short message, or open an installed AI app
   (the pack is copied for you to paste). **Preview Evidence Pack** shows the
   exact text first.

The plan comes back as a short courtside checklist — three priorities, warm-up
checks, serve/return and rally plans, pressure routines, a plan B and what's
still unknown — with each point tied to the matches it came from. Treat warm-up
cues as things to test in the opening games, not proven weaknesses.

## Sharing a match as an interactive web page

From the match detail view's Share menu, **Interactive Web Page** exports the whole
match as a single, self-contained `.html` file. It opens in any browser — on a
phone, tablet, or computer — and needs **no app, no account, no link, and no
server**. The file works **fully offline**: it makes no network requests when
opened, so it's ideal for sending to an opponent who doesn't use DeuceMate.

Choose whose page it is:

- **My Perspective** — "Me" is you, exactly like the app.
- **Opponent's Perspective** — the page to send your opponent. "Me" is them, so
  it says they won when they did, and every score, chart and stat reads from
  their side. Your heart rate and steps are still included (useful when they ask
  an AI about the match) but labelled as yours ("Opp"); the heart-rate zone card
  and PulseCoach insights, which are about your own effort, are left out.

The page mirrors the iPhone match detail (you vs. your opponent, from the
reader's side):

- **Points Momentum chart** — cumulative points for both players with set-boundary
  bands and tap-to-inspect. Toggle scatter pills to overlay markers, each showing
  its colour, label, and **count**:
  - **Outcomes** — Winner / Unforced / Forced / Double Fault for both you and your
    opponent, with one-tap **Points Won** / **Points Lost** presets.
  - **Ending Shots** — Serve / Return / S+1 / Rally, with **All Won** / **All Lost**
    presets.
  - **Heart Rate** and **Steps** overlays when you recorded them (always yours —
    shown as "Opp Heart Rate" / "Opp Steps" on your opponent's page).
- **Stats / Points tabs**
  - **Stats** — the same Me-vs-opponent split-bar comparison as the app (serve,
    return, break points, outcome breakdown, pressure, rally depth, score states),
    filterable by **All / Set 1 / Set 2 …**, with a points-won bar and per-set
    durations and activity.
  - **Points** — the full point-by-point list, grouped by set.
- **AI Coach card** — copy the coaching prompt (My Stats or Opponent's perspective;
  your opponent's page offers only theirs) and one-tap launch links to ChatGPT, Claude, Gemini, Perplexity, Copilot, Poe,
  and Grok (see [AI Coaching Prompts](#ai-coaching-prompts--further-analysis) below
  for what the prompt contains).

**Get DeuceMate.** The page opens with a "Tracked with DeuceMate" strip linking to the
App Store and the DeuceMate website, for opponents who'd like the app.

**Privacy.** The page loads nothing from the network when opened. The only external
links are the AI-app launch buttons and the App Store / website links, and they open
only if the viewer taps one — nothing is uploaded automatically.

**Previews.** Some file previews can't run scripts (for example, the iPhone's
Quick Look when you tap the file). In that case the page still shows a full static
report — the header, the momentum charts with their scatter markers and pills, and
the Me-vs-opponent stat tables. For the fully interactive version (filters, tabs,
AI launcher), open the file in a web browser.

---

## AI Coaching Prompts & Further Analysis

DeuceMate exports match data in a format built for feeding directly into any large-language-model AI tool for deeper, conversational coaching analysis that goes beyond the automated insights.

### Export formats

Alongside the [interactive web page](#sharing-a-match-as-an-interactive-web-page)
above, three plain-text/AI export modes are available from the match detail view's
Share menu:

| Mode | Contents | Best for |
|------|----------|----------|
| Summary only | Match overview + all computed stats | Quick review or sharing a score card |
| Full export | Summary + raw point-by-point table | Spreadsheet analysis, archiving |
| AI coaching prompt | Structured coaching prompt + summary + raw point table | Pasting into ChatGPT, Claude, Gemini, or any other AI |

### What the AI prompt contains

The AI coaching prompt export is a self-contained document structured for immediate use with any GenAI tool. It includes:

- A **system-level coaching brief** instructing the AI to act as an experienced recreational-tennis coach, scoped to the NTRP band you set in iPhone Settings (Beginner 2.5–3.0, Intermediate 3.0–3.5, or Club 3.5–4.5)
- A **structured analysis framework** specifying four required output sections:
  1. Biggest Weakness — the single most impactful problem, identified using the match numbers
  2. Hidden Strength — one thing that is genuinely going well, cited with specific stats
  3. Two Tactical Adjustments — practical in-match changes requiring no extra practice (based on serve win rates, rally depth data, pressure-point performance)
  4. One Practice Drill — a single targeted drill for the biggest weakness, doable on a public court without a coach
- The full **match overview** (date, format, result, score, duration, steps, calories, distance)
- All **computed statistics sections** (serve, return, break points, error analysis, pressure points, rally depth, score states, HR zones if available)
- The raw **point-by-point table** (when outcome tracking was on) so the AI can spot patterns — error clusters in specific games, performance at key scores, serve/return trends — that summary stats alone miss. Each row gives the games score in the set and the point score before that point, both read Me–Opp, so the AI doesn't have to count games itself. The games score is left blank where a set has no games (a tiebreak-only format or a deciding super-tiebreak) or where the recorded points don't cover the whole set

The tone instruction in the prompt ("Direct and specific. Use the numbers. Skip any section where the data shows '—' or is missing.") prevents the AI from generating generic advice disconnected from your actual match data.

### Dual-perspective analysis

Every AI export can be generated from two perspectives:

- **My Stats** — the standard view, coaching you as the match recorder
- **Opponent's Stats** — flips the perspective and relabels all metrics so the output reads as coaching for your opponent; designed to be shared with them directly

This makes it straightforward to give your opponent useful feedback after a practice match using data collected from a single watch.

### One-tap AI app launch

The AI Coach sheet on iPhone detects which AI apps are installed and shows them as one-tap launch targets:

- Supported apps: ChatGPT, Claude, Gemini, Perplexity, Copilot, Poe, Grok
- Apps that support a prompt URL parameter receive the coaching prompt pre-filled and ready to submit
- All others copy the prompt to the clipboard and open the app, ready to paste
- A fallback system share sheet is always available for any app not in the detected list

The full prompt is also always copyable to the clipboard as a backup.

### Prompting tips for deeper analysis

The exported AI prompt is a starting point. After the AI returns its initial analysis you can continue the conversation with follow-up questions based on what the data actually showed:

**Serve strategy**
- "My first-serve win rate is [X]% but my second-serve win rate is only [Y]%. What is the optimal risk balance for my serve speed and placement?"
- "I had [N] double faults in [G] service games. What are two cues I can use to keep the ball in play on the second serve under pressure?"

**Return game**
- "I return [X]% of first serves but [Y]% of second serves. Does that ratio suggest a technique problem or a tactical one?"
- "My break-point conversion was [X]%. What mental or tactical routines do ATP/WTA players use to stay composed on break points?"

**Rally tactics**
- "My win rate at Serve+1 was [X]% versus [Y]% in long rallies. Design a two-week practice plan to close that gap."
- "I have a [Z]-point tiebreak win rate. What are the three highest-leverage points in a tiebreak and how should I approach each?"

**Physical / HR**
- "My win rate dropped from [X]% in set 1 to [Y]% in set 2 and my average HR climbed by [N] bpm. What conditioning drill addresses that specific fatigue pattern?"
- "I lost [N] of [M] break points when my HR was above [BPM]. What breathing or between-point routine would help me manage that HR spike?"

**Pattern mining from raw data**
- "Looking at the point-by-point table, identify any games where I lost three or more consecutive points and what the score context was."
- "Which game scores (e.g. 30-All, 0-30) appear most often before a run of points I lost? Is there a pattern?"
- "At what stage of the match (early sets vs. late sets) does my unforced-error rate spike most? What does that suggest about my stamina vs. concentration?"

The raw point table gives any AI enough context to answer these questions with your specific numbers rather than generic advice.

---

## Battery Usage

For typical matches:
- **1-hour match:** ~15-20% battery
- **2-hour match:** ~20-30% battery

The app automatically dims the display when your wrist is lowered for additional power savings.

---

## Padel compatibility

Padel uses the same game/set scoring structure as tennis (games to 6 with a 2-game margin, tiebreaks at 6–6, and a match-deciding super tiebreak in many formats). Because of that, DeuceMate can be used to keep score in padel matches without changes to the scoring logic.

Keep in mind that some of the rules tips and prompts are tennis-specific (for example, ball-change reminders and foot-fault notes). You can still use the scoring and server rotation for padel, but ignore tennis-only guidance that does not apply to your padel ruleset.

---

## Tricky tennis rules to remember

- **End changes after games:** Players change ends after the first game of each set and then after every odd-numbered game (1, 3, 5, etc.). They do not change ends if the set score reaches an even total (for example, 4–0) until the next odd game is completed.
- **Changing ends after a set:** If a set ends with an odd total of games (e.g., 6–3 or 7–6), players change ends before starting the next set. If the set ends on an even number of total games (e.g., 6–2), players stay on the same ends and change after the first game of the following set.
- **Tiebreak serve order:** The player whose turn it is to serve begins the tiebreak with a single point from the deuce court. The serve then switches every two points, starting from the ad court (e.g., points 2–3, 4–5, etc.).
- **Tiebreak end changes:** Players change ends after every six points during a standard tiebreak (6, 12, 18, …).
- **Serve and balls after a tiebreak:** The next set begins with the player who did **not** serve first in the tiebreak. A tiebreak counts as a game for ball-change timing, so if balls are due after an odd number of games, apply the change before the first game of the next set when a tiebreak ends it.

### Other commonly forgotten rules

- New balls are often introduced after the first seven games (including the warm-up) and then every nine games, but local tournaments may set different intervals—check the event sheet.
- In doubles, the receiving team can choose which player receives first and may not switch receiver order within the same set.
- A let on serve is replayed without penalty; a serve that touches the receiver or their partner before bouncing counts as a fault.
- Foot faults include stepping on or over the baseline before making contact **and** running outside the imaginary extension of the center mark when serving from the deuce court.
- If continuous play is paused for a toilet or medical timeout, warm-up serves are not permitted when resuming unless allowed by the official; otherwise, play resumes immediately.

---

## Requirements

**Compatible Devices:**
- Apple Watch Series 4 or later
- Apple Watch SE (1st generation or later)
- Apple Watch Ultra (all models)

**Software:**
- watchOS 9.0 or later
- iOS 17.0 or later (iPhone companion)

DeuceMate is [on the App Store](https://apps.apple.com/app/id6757105622).
