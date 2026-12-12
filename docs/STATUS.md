# Status

Kept by the builder session ("SpotMe - Frontend (Mac Studio)"). Read by `/next`. Update it with the work.

## Now

**Build 17 = the day as sessions on the watch, plus the rest line fix, on the owner's iPhone and watch since 12 Dec ("Install on both"; branch `packs-1`, not merged).** 34 sessions and 698 sets on both, before and after; copies in `build/backups/{iphone,watch}-before-build-17/`. His words and the behaviour: SPEC, "Packs", "The day as sessions". The run is the day's first session with the same header and Start as a list; its controls have List; finishing a session puts the next up, to be started by hand; "next" is the one after the session just finished. The iPhone's button names that session, its hero still shows the next list. Screenshots: `design/built/sessions-1/`. 29 watch UI tests passed on "SpotMe Watch 46mm" (his size: Series 12, 46 mm).

**In build 17: the rest line turned into a square box after swiping** to the controls or Now Playing and back (his report). `ContainerRelativeShape` takes its corners from whatever holds the view, and after paging that is a plain rectangle. `EdgeTimer.loop` now draws the corners itself (50 pt on 46 mm, 44 pt on 42 mm, matched to the system's first render pixel for pixel); the same line is used on the break and timed holds. A watch UI test covers it (it fails on the old code).

**Build 16 = small packs and a packs library, on the owner's iPhone and watch since 12 Dec ("Yes, install in both"; branch `packs-1`, not merged).** Asked: "we need to create small packs for workouts and in multiple packs can be done on a day"; asked what was missing, he picked "Split my days into packs" and "A packs library". In the code it is as SPEC "Packs" says: `plan.json` days carry `parts`, the iPhone has a Packs tab, a pack's editor has a switch for each weekday. Which exercise sits in which pack was my grouping (the table in SPEC): he may want it changed.

- **Checks:** `swift test` 269 passed; watch UI tests 27 passed on "Watch 42" (one new: a small pack taken out of turn, finished, checked off, the next put up); the iOS scheme builds. Screenshots: `design/built/packs-2/`.
- **Not checked:** the library and the Days switches by real taps on the iPhone (screenshots only); anything on real devices.
- **Install:** Release build, both opened once; 34 sessions and 698 sets on each, as before. No schema change. Store copies from before: `build/backups/{iphone,watch}-before-build-16/` (not in git).

## Before it: builds 14 and 15

**Build 15 = packs, plan 13 and its figures, on the owner's iPhone and watch since 12 Dec (branch `packs-1`, not merged; "Install on both").** Build 14 went on the same day without the figures. He asked to try it before the Designer's review ("Install in iPhone for me to check"; "For initial phase install the attached plan in the app. Then I will test").

- **Packs** (SPEC, "Packs"): record every workout in SpotMe (it replaces Nike Run Club): outdoor and indoor run, indoor cycle, elliptical, Stair Master, HIIT and core circuits, several workouts in a day.
- **Plan 13** (SPEC, "The plan"): his "Daily Flex Training Plan", running at Phase 1. Days are Weights A/B/C, Calisthenics A/B/C, active recovery; runs and HIIT circuits are packs. Plan 12 ships as `plan-12.json` for History and the old key migration. Changes to days made before plan 13 are cleared once; on his phone that cleared 3 (Tuesday, Wednesday, Friday), kept his custom Single Arm Suitcase Walk, and left 34 sessions and 698 sets as they were (checked on the phone after first launch, and rehearsed on a copy first). Backup of his store before the install: `build/backups/iphone-before-build-14/` on the Mac (not in git).
- **Checks (build 15):** `swift test` 261 passed; watch UI tests 26 passed on "Watch 42" (they tap through plan 12's days with `-plan 12`); the iOS scheme builds; Release build installed. Screenshots: `design/built/plan-13/` and `design/built/packs-1/`.
- **Watch:** builds 14 and 15 installed directly on 12 Dec ("Install on my watch as well"; `devicectl device install app` with the `Watch/RepCoachWatch.app` inside the iPhone build; the connection dropped twice, the third try worked). Opened once: 34 sessions and 698 sets as on the phone. **The watch's store is in the app group container** (`--domain-type appGroupDataContainer --domain-identifier group.com.yeshu.RepCoach`); the `default.store` in its app container stopped on 7 Oct and is stale. Backup: `build/backups/watch-before-build-14/group/`.
- **Figures for plan 13 (12 Dec, "Let's add all the new workouts movements as well"):** 40 new (the 8 exercises that had none, their 25 swap choices, the circuit moves, bike, rower, neck resistance), 220 in all. Drawn by the builder with the Designer's tools (`design/figures`), for the Designer to check (`design/built/plan-13/figures/`). The circuit screen's figure is 56 pt (was 44). Store copies from before the install: `build/backups/{iphone,watch}-before-build-15/` (no schema or migration change).
- **In the plan, not in the app:** run phases 2–4 and time trials; Full / Standard / Minimum sizes; the plan's own deload (the app halves sets at 85%); the back-from-a-break weeks.
- **For him to do:** Settings → Program start is still 28 Sep, so 14–20 Dec shows as a deload week (week 12); set it to 14 Dec to count from now. His old setting names the Copenhagen plank "Plank" (rest 60 s).
- **Not checked, needs real use:** GPS route and distance, pace, floors, heart rate and kcal, the Health workouts and their types, the location and Health permission prompts, haptics, and a finished session reaching the phone (in the paired simulators the watch queues it and nothing is delivered; the payload's round trip is unit-tested).

## Build 13 (merged into `main` on 13 Oct)

**Build 13 = plan 12 and a figure for every swap, merged into `main` on 13 Oct (owner's word, merge commit `7fa3dda`).** The Designer's handoff `design/handoff/plan-12/BUILD.md`. The merge brought iPhone builds 11 and 12 with it (branches `iphone-build-11`, `iphone-build-12` and `plan-12-build-13` are all in `main` now). In it:

- **Plan v12** (`plan.json` and `exercises.json` from the handoff): Friday Legs B, Saturday Push B, Sunday Full Rest, Wednesday opens with Barbell Bench Press, Thursday has Seated Cable Row, Tuesday Weighted Plank (3 × 30–45s, Core). Plan 11's Long Run + Mobility + Core B left the week. Tests that pinned plan 11's days now pin plan 12's (day keys, item counts, Full Rest on Sunday, the bench leads Wednesday's ramp-up roles); no engine rule or engine expectation changed.
- **Day keys moved, and what was stored under them follows** (`PlanKeyMigration`; SPEC, "A plan day maps a weekday to a workout"). A "friday" session of Push B's exercises becomes "saturday" and a "saturday" session of Full Rest becomes "sunday", judged by what was logged, so it is safe to repeat and to run on a session from a device still on plan 11. Plan 11's Sunday sessions keep "sunday", and History calls them "Long Run + Mobility + Core B". `PlanEdits.planKeys` (none = 11) moves edited lists with their workout, replaces the Copenhagen plank and the single-arm row in place, puts the barbell bench ahead of the incline press on an edited Wednesday, drops other removed exercises and resets a Rearrange days mapping made on plan 11. `friday-warmup` and `friday-cooldown` are renamed `saturday-…` (`ExerciseIdRenames`). It runs at launch on both devices and on each session or plan the other device sends; the counts are logged and kept in `planKeyMigrationReport`.
- **Figures by database id.** `Resources/figures.json` is the Designer's bundle (180 figures under 192 ids, 226 KB; decoding takes about 50 ms on the Mac in a Debug test, once, on first use). A swapped-in item already carries its database id, so every figure lookup finds its figure, and `FigureLibrary.figure(forExercise:)` also tries the database's other ids for the same exercise. The Swap sheet's rows show each choice's 44 pt still. Tests: every plan lift and every Swap choice has a figure. The four stability-ball figures draw as round discs.
- **Checks.** `swift test` 233 passed; the watch UI tests (21) passed on "SpotMe Watch 46mm"; the iOS scheme (with the watch app) builds in Debug and Release. Screenshots named by board are in `design/built/plan-12/`: watch 46 and 42 mm, phone, and `sync/` (a watch set screen follows a swap made on the phone to Machine Lateral Raise, which had no figure before).
- Debug only: `-swapTo <database id>` on both demos swaps the `-item` before the screen opens. `Scripts/watch-boards.sh` uses plan 12's days.

Start workout on the phone asks the watch to start (`HKHealthStore.startWatchApp`): only a real watch can show it works.

Phone screenshots: `Scripts/phone-shot.sh <Board> <launch args>` on the "SpotMe iPhone 16 Pro Max" simulator (its own, paired with "SpotMe Watch 46mm", so other sessions' apps stay out of the shots). A paired sync check needs `-sync YES` on both apps (the demo keeps sync off otherwise). A "Watch 42" simulator (Series 12, 42 mm) was made on 13 Oct for the 42 mm boards.

## Next

1. **The owner's test of build 17** (it has everything from builds 14 to 16), then the Designer's review of `packs-1` (`design/built/sessions-1/`, `design/built/packs-2/`, `design/built/plan-13/README.md` with the 40 new figures). He said he has more tasks to add.
2. **Edge-timer corners, old report (7 Oct): the line cut off in the screen corners on the real watch.** Probably the square box fixed on 12 Dec (a swipe between the workout's pages turned the line square, and square corners run into the glass). Build 17 has the fix: ask him whether it still happens. Only if it does: his straight-on photo of the rest screen (two corners) before changing any radius, then if needed a throwaway calibration build (hairlines at 0, 2, 4.5 pt inset), with his OK, never merged.
3. **Small, not blocking** (the Designer, 13 Oct): Plan rows say "/side" where the plan's display says "/leg" (Reverse Lunge, Bulgarian split squat); it predates build 13. Wants a look at `Format` and the Plan row text, and the Designer's word on which one it should be.

## Waiting

- **The owner's test of build 17** (iPhone and watch, 12 Dec).
- **The Designer's review of packs, small packs and plan 13** (`packs-1`; no Designer session could be reached from here).
- **The owner's try-out of build 13**, installed on his iPhone on 13 Oct after the Designer approved it (`design/reviews/14-build-plan-12.md`) and he said yes in the session (Release, SpotMe 1.0 (13), `devicectl device install app`; the build number was bumped to 13 in `project.yml` on top of the approved ae8cbe3). First launch on his phone: `planKeyMigrationReport` = "2 sessions moved" (no plan edits, nothing dropped, no Rearrange mapping to reset), `exerciseRenameReport` = "0 sets in 2 logs" (Push B's warmup and cooldown renamed), `bodyMigrationReport` = 0 body measurements. His watch still had SpotMe 1.0 (10) after the install: the phone's Watch app has to take the update (watch on the charger, near the phone); until then the watch is on plan 11 and the phone moves its sessions when they arrive. Branch `plan-12-build-13` is pushed.
- **The owner's try-out of build 12**, installed on his iPhone on 13 Oct (Release, SpotMe 1.0 (12), `devicectl device install app`; the embedded watch app installs through the iPhone's Watch app, not confirmed from here). Build 13 contains it. He tries: Swap from the phone (the watch changes within a second or two), Start workout from the phone, Rearrange days (the watch's Today and complication follow), the body log keeps his arm and waist (`bodyMigrationReport`).
- After build 13 is on his devices: read `planKeyMigrationReport` (and the "Moved workout keys" log line) to tell the Designer what was moved, edited, dropped or reset in his real store. Nothing could be checked from here: his data is on the devices.
- Which build is on the owner's watch: Swap is in watch builds 9 and 10 only (swipe left on an open row in Today; the small figure on a set or break screen → How → Swap exercise).
- Nothing is merged to `main` without the owner's word (my own commits are pushed without asking).

## Log

- 2026-10-06: watch redesign (build 7) passed the Designer's check on `watch-redesign-1`.
- 2026-10-07: merged to `main` as build 8 (`f288823`). Designer's watch-2 handoff arrived at `2d59549`; build 9 built on `watch-build-9`.
- 2026-10-13: iPhone builds 11 and 12 passed the Designer's check (`design/reviews/13-build-iphone-1.md`); build 12 installed on the owner's iPhone. The plan 12 handoff arrived (5544406, figures a9cdf40); build 13 built on `plan-12-build-13`.
