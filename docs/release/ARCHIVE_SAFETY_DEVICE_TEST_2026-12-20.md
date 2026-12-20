# Archive safety device test — 20 December 2026

The "Damaged archive" checks for #246, #247 and #249 in
[SUBMISSION_REVIEW.md](SUBMISSION_REVIEW.md#246-247-249--archive-safety-archive-diagnostics-and-the-export-reminder),
run on the owner's **main** iPhone with real data (no spare device), with Claude
Code driving the Mac side. Every check that matters passed. Most importantly, the iCloud copy stayed
byte-for-byte unchanged for the whole 32 minutes the local archive was damaged,
across new saves, a Watch sync, relaunches and an export.

## Devices and build

| | |
|---|---|
| iPhone | iPhone 16 (iPhone17,3), iOS 27.2.1 (24B156), Developer Mode on, USB to the Mac |
| Apple Watch | Series 7 (Watch6,7), watchOS 26.6.1 (23U95), **connected throughout** (owner's choice: the real-world case) |
| Mac | Xcode 27.2 (27B52) |
| Build | Debug build of `main` at `c57c222`, run from Xcode on both devices. It reports itself as 1.4.0 (18) because the 1.5.0 (19) bump isn't on `main` yet |
| Network | iPhone Airplane Mode off, Wi-Fi on, so iCloud could upload at any time |
| Times | GMT (the iPhone's clock is UTC, so report timestamps match) |

## Files involved

Names, sizes and roles only. No file contents, Health values, player names or
notes appear in this document. Counts and checksums were computed on the Mac
without printing any record.

| File | Where | Size (bytes) | Role in the test |
|---|---|---:|---|
| `matchHistory.json` | iPhone, `Library/Application Support/MatchArchive/` | 1,680,062 | The local archive (68 matches). The one file damaged |
| `matchHistory.json.corrupt-20261220T163523` | same folder | 1,680,067 | The dated copy the app made of the damaged file (SHA-256 `9bc898d5…`) |
| `healthData.json` | same folder | 320,367 | Backup-excluded Health sidecar. Not edited; confirmed never offered by Share Damaged Files |
| `deletedMatchIDs.json`, `forgottenPlayers.json`, `archiveInitialized.json` | same folder | 2,965 / 34 / 4 | Tombstones (76), forgotten-player ledger (0), "archive set up" flag. Not edited; restored at reset |
| `matchNotes.json` | iPhone, `…/MatchNotes/` | 14,885 | Private notes (22). Not edited; restored at reset |
| WatchConnectivity queue and context | iPhone, `…/com.apple.watchconnectivity/` | small | Restored at reset |
| `watchMirror.json`, `ehsan.DeuceMate.plist` | iPhone, `Documents/`, `Library/Preferences/` | 633,873 / 1,686 | Phone's mirror of the Watch history; app settings. Restored at reset |
| `matchHistory.json`, `deletedMatchIDs.json`, `forgottenPlayers.json` | iCloud container `iCloud~ehsan~DeuceMate` | 1,680,062 / 2,965 / 34 | The backup. **Read only**, compared by SHA-256 at every checkpoint |
| Archive report (`.md`), two copies | shared from the app | 3,094 / 3,168 | Checked for structure and scanned for personal data (none) |
| Manual exports | owner's Mac | 3,164,871 (before) / 1,149,616 (while paused) | The safety net and the "Export Archive while paused" check; counted only |

## Safety net and how "iCloud unchanged" was measured

- Before starting: a full manual export with private notes (68 matches, 38 with
  Health, 32 with match details, 22 notes) and copies of the three iCloud
  container files, all checksummed, kept outside iCloud.
- A read-only script on the Mac ran `brctl download` on the container's
  `matchHistory.json`, `deletedMatchIDs.json` and `forgottenPlayers.json`, waited
  until they were readable, and compared SHA-256 against a baseline. The iCloud
  container was never written to.
- **The app's JSON key order isn't stable,** so every push changes the bytes even
  when nothing else changes (with no forgotten players, `forgottenPlayers.json`
  flipped between `{"playerIDs":[],"schemaVersion":1}` and the reverse order).
  This makes a byte check stricter: *any* push while paused would show as
  CHANGED. Each healthy push (15:56, 16:22, 16:33, 17:08) was checked by content:
  all 68 records matched the export once the Health fields were removed, with
  the same 76 tombstones and 0 forgotten players.
- The baseline for the paused phase was the healthy upload that landed at
  16:33:05, 45 s **before** the damaged file was pushed.

## Results

| Step | Expected | Observed | Result | Time |
|---|---|---|---|---|
| Healthy start | 68 matches, "No problems found" | 68 matches, "No problems found" | ✅ | 16:22 |
| Make the damage | Download Container; edit one `matchFormat` in a copy; Replace Container | Download Container **failed** (see deviations). Instead: `devicectl` copied the local `matchHistory.json` off the phone, record `[0]` `matchFormat` `standard` → `retiredFormat` (+5 bytes, nothing else changed, still valid JSON), and the file was written back as a single-file overwrite. Read back: SHA-256 `9bc898d5…` | ✅ (by another route) | 16:33:50 |
| Paused state | Empty archive; orange "iCloud backup paused — your iCloud copy is unchanged ›"; it opens Diagnostics with "Some match data couldn't be opened", Damaged copies (1); Settings row "Needs attention" | All as expected. The archive was empty at first, then filled with the 23 matches the Watch holds, because the Watch was connected. The rows' orange storage marks cleared once the iPhone saved them | ✅ | 16:35:23 |
| Report | Damaged copies section names `[n].matchFormat` / `retiredFormat`, then the coding-agent instructions | `matchHistory.json.corrupt-20261220T163523`, SHA-256 `9bc898d5…` (the pushed file), "`dataCorrupted` at `[0].matchFormat`: … invalid String value retiredFormat", then section 6. Scanned against the export: 0 player names, 0 notes, 0 match IDs, no UUIDs | ✅ | 16:36:16 |
| iCloud unchanged (key test) | A new match is saved, survives a force-quit; iCloud files unchanged | A new match (recorded on the Watch and stopped, so unfinished) was saved at 16:41:13 and was still there after a force-quit and relaunch. The second report (16:44) showed the new local `matchHistory.json` (576,993 bytes, 16:41:13) beside iCloud's untouched 1,680,062-byte file from 16:32:59. Script: ALL UNCHANGED at 16:38, 16:43 and 16:46 (5½ min after the save, after a container sync at 16:45:28) | ✅ **Pass** | 16:41–16:46 |
| Share damaged files | "Share Damaged Files?" alert first; sheet offers the report and `matchHistory.json.corrupt-<date>`, never `healthData.json` | The alert ("these files contain your scores … Never post them publicly") came first. The share delivered the report and the damaged copy (checksum matched) and **no** `healthData.json`. The files were saved to the owner's own iCloud Drive, then moved off iCloud | ✅ | 16:44 |
| Reminder while paused | The card says iCloud is paused / "won't include the match data DeuceMate couldn't open", never "keeps everything"; Export Archive saves only what the iPhone can open | **Card: not tested.** The owner chose to skip completing 5 matches; the card hadn't appeared (the 22 completed matches from the Watch predate the reminder baseline). Covered by `ArchiveExportReminderPolicyTests` (due at 5 with `[.everything, .iCloudPaused]`; paused copy contains "won't include the match data DeuceMate couldn't open"). **Export while paused: verified.** 24 matches (23 from the Watch + 1 new; 22 completed), 23 with Health, 18 notes, all belonging to those 24 matches. None of the 45 matches held only in the damaged copy | ⏭️ card skipped · ✅ export | 16:48 |
| End of the paused period | — | iCloud still ALL UNCHANGED, 32 min after the damage | ✅ | 17:07:47 |
| Reset | Original matches back, no paused line, "No problems found" | Container reset with `devicectl` (see deviations), all 12 data files verified byte-identical to the pre-test copy, no `.corrupt-*` left. App: 68 matches, no paused line, "No problems found" | ✅ | 17:07:33 |
| Backup resumes | iCloud updates after the reset | Upload landed 17:08:31: 68 matches, equal to the export once Health is removed, same 76 tombstones | ✅ | 17:08–17:10 |
| Watch Sync Now | — | Not applicable: the Watch was never offline | — | — |

## Deviations from the written procedure

1. **Xcode's Download Container fails on this iPhone.** It aborts on
   `Library/SplashBoard/Snapshots/…@3x.ktx` (EPERM, CoreDeviceError 7000). That's
   the app-switcher snapshot, which the system won't let it read. Without a
   download there is no `.xcappdata`, so Replace Container wasn't available.
   `xcrun devicectl device copy from|to --domain-type appDataContainer
   --domain-identifier ehsan.DeuceMate` was used instead. Copying a directory off
   the device was flaky; copying file by file was reliable.
2. **`devicectl device copy to … --remove-existing-content true` wipes the whole
   app container,** not just the destination folder (seen twice: once with an
   empty source folder, once with a non-empty one). It happened twice during the
   rehearsals, both times with the app force-quit. Both times every file was
   pushed back one by one and verified by checksum before the app ran. No data
   was lost, and iCloud was untouched.
   The reset was then done deliberately as "wipe with that flag + push every
   saved file + verify". It's equivalent to Replace Container, minus caches and
   snapshots, and it removes the `.corrupt-*` file together with restoring the
   archive (never the `.corrupt-*` file alone).
3. **The Watch stayed connected** (owner's choice, the real-world case). Effects:
   the "empty" paused archive filled with the Watch's 23 matches, and the paused
   export contained them.
4. **No iPhone restart after the reset** (owner's choice). The restored
   preferences file differed from iOS's cached values in three keys
   (`archiveExportReminderBaseline`, `archiveLastExportDate`,
   `watchManifestIDs`). Settings showed "Last exported 20 Dec 2026", which is
   ambiguous: both the real export and the test export were that day.

## Observations (not failures)

- Every healthy launch uploaded a full backup, even with nothing changed.
- In the report's "In iCloud" table, the container's empty `Documents` folder is
  listed with size "unknown". Cosmetic.

## Left to do

- Delete the throwaway match recorded on the Watch at 16:41 (unfinished) if it
  syncs back to the iPhone; it hadn't by 17:10 (68 matches).
- Make a fresh full export (Include private notes on) so "Last exported" refers
  to a complete archive.
- The "Healthy archive" checks in SUBMISSION_REVIEW.md were only partly covered
  here; see the ticks there.

## Recipe for next time (Download Container unavailable)

With the app force-quit and the iPhone unlocked on USB:

1. List the files: `xcrun devicectl device info files --device <udid>
   --domain-type appDataContainer --domain-identifier ehsan.DeuceMate`.
2. Copy every data file in `Documents/`, `Library/Application Support/` and
   `Library/Preferences/` off the phone **one file at a time** with `copy from`,
   and checksum them. This is the reset point; make it read-only.
3. Damage: `copy to` the edited `matchHistory.json` over
   `Library/Application Support/MatchArchive/matchHistory.json` (no flags).
4. Reset: `copy to` the saved `MatchArchive` folder with
   `--remove-existing-content true` (this wipes the **whole** container), then
   immediately `copy to` every other saved file one at a time. Read each one back
   and compare checksums before opening the app. Then restart the iPhone so the
   preferences file is read fresh.

Never run `--remove-existing-content` without a complete, verified per-file copy,
and never point it at an empty source folder.
