# M1-F: the logger

**Do not start until UI-2 has been merged and the orchestrator has filled in the next line.** The orchestrator also updates the look and the file list in this brief then, because the Workout, Home, History and finish screens will already exist as views on sample data.
**Picked direction:** machine, refined in `briefs/UI-2-refine.md`. The study is NOT PICKED YET

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-f`
**Simulator:** `rerack-m1f`. Create it with
`xcrun simctl create rerack-m1f com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-3`

## Goal

I can log a full Push workout, start to finish, one-handed, with the server off, and see it in History afterwards. Closing the app in the middle loses nothing. This is the gate for the whole milestone.

## You may touch

- `ReRack/Models/` (new): the SwiftData models
- `ReRack/Home/`, `ReRack/Workout/` (new), `ReRack/History/`, `ReRack/Shared/` (new)
- `ReRack/ReRackApp.swift`, `ReRack/RootView.swift`, `ReRack/Data/Bundled.swift`
- `ReRack/Directions/`: move the picked direction into `ReRack/Workout/`, then delete this folder
- `ReRackTests/`

SessionCore is read only. Read all of it before you write anything: `Engine.timeline`, `Engine.finishAt`, `Engine.undo`, `Plates`, `Targets`, `Picks`. If you find yourself writing workout logic in the app, it probably exists there. If it is missing or wrong, report it.

## Skills

A big brief. Build it in these stages, in this order, and load each stage's skills when you get there.

| Stage | Use | Take from it |
|---|---|---|
| 1. Models and store | `axiom:axiom-data`, `skills/swiftdata.md` and `skills/codable.md` | relationships, `#Index`, `Data` for coded values, no `try?` that hides a failure |
| 1 | `superpowers:test-driven-development` | rotation, resume, finish, last time and superset order, all before any view |
| 1 | `axiom:axiom-concurrency`, `skills/swift-concurrency.md` | models stay on the main actor |
| 1 | `swiftui-expert-skill`, `references/state-management.md` | who owns `WorkoutStore`, and how views get only the values they need |
| 2. Screens and navigation | `axiom:axiom-swiftui`, `skills/architecture.md` and `skills/nav.md` | the cover from Home, and resuming it |
| 2 | `swiftui-expert-skill`, `references/list-patterns.md`, `view-structure.md`, `sheet-navigation-patterns.md`, `text-formatting.md` | stable identity, small rows, `.sheet(item:)`, number formats |
| 2 | `axiom:axiom-swiftui`, `skills/containers-ref.md` and `skills/search-ref.md` | reorder and swipe in a list, and the add-lift search |
| 3. Touch | `swiftui-gestures`, `SKILL.md` and `references/gesture-patterns.md` | hold to repeat on the nudges, long press on a set, and neither one blocking the scroll |
| 3 | `swiftui-animation` | `contentTransition(.numericText())` on nudges, scoped animation. Almost nothing on logging a set |
| 3 | **read** `~/.agents/skills/swiftui-microinteractions/SKILL.md`, the parts "Haptics", "Press Feedback" and "State & Code Rules" | one tick per step, haptic on the way down, stable identity. Not its colours or its `asyncAfter` chains |
| 3 | **read** `~/.agents/skills/apple-design/SKILL.md`, parts 1, 2, 3 and 10 | react on touch down, never make a tap wait for a motion |
| 3 | `axiom:axiom-media`, `skills/haptics.md` | `.sensoryFeedback` for set done, nudge and rest over |
| 4. Rest timer | `axiom:axiom-integration`, `skills/push-notifications.md`, the parts on **local** notifications and asking for permission | ask at the first rest, replace the pending one, clear it when the app is back in front |
| 5. Look | `swiftui-design-skill`, `references/anti-ai-slop.md` and `design-review.md` | score each screen, and fix anything under 8 |
| 5 | **read** `~/.claude/skills/impeccable/reference/ios.md`, `harden.md`, `onboard.md`, `clarify.md`, `polish.md` | edge cases, empty states, short copy |
| 5 | `axiom:axiom-accessibility`, `skills/accessibility-diag.md` | one VoiceOver element per set, large text |
| 6. Speed | `axiom:axiom-swiftui`, `skills/swiftui-performance.md` | logging one set must redraw that lift only. Prove it with `Self._printChanges()`, then remove the call |

**Audits when done, in this order, three at once:**

1. `axiom:swiftdata-auditor`, `axiom:codable-auditor`, `axiom:concurrency-auditor`
2. `axiom:swiftui-architecture-auditor`, `axiom:swiftui-performance-analyzer`, `axiom:swiftui-nav-auditor`
3. `axiom:accessibility-auditor`, `axiom:ux-flow-auditor`, `axiom:energy-auditor`

**This brief wins over the skills on:**

- **Look.** The picked direction is the design. No hue, no stock look creeping back in.
- **Architecture.** One `WorkoutStore`, plain views, models from the contract. No view model per screen, no repository layer, no protocols for testing.
- **Schema versions.** `VersionedSchema` and migrations are not needed before the first release. If an auditor asks for them, reject it with that reason.
- **CloudKit rules.** We do not sync with iCloud, so `.unique` is fine.
- **Tests.** Test first for the store and all logic. Views are proven by driving the app and by screenshots.

**For the final reviewer:** ask it to find a way to lose a logged set: a failed save, a kill in the middle of a set, finishing twice, or removing a lift.

## Data

Models exactly as in `docs/CONTRACTS.md` section 4. One `ModelContainer`, main context only.

**One source of truth.** While a workout is live, that is one `Session` value held by `WorkoutStore`, an `@Observable` main-actor class:

- `session: Session`, and `func change(_ edit: (inout Session) -> Void)`. Every change goes through it. It applies the edit, encodes the session into `Workout.sessionData` and saves, in that order, before it returns.
- A failed save shows one plain line on the screen, "Not saved. Trying again.", keeps the change in memory and tries again on the next change and when the app becomes active. Never swallow it.
- On launch, a `Workout` with `endedAt == nil` is opened again exactly as it was. If its data cannot be read, keep the row, say so, and let me start a new one. Never delete it.
- On finish, in one save: write one `SetRecord` per logged set, set `endedAt`. If no set was logged, delete the workout.
- Exercises: the bundled list, with `ExerciseRecord` rows replacing the same id or adding new ones.

First launch: create the three routines and the gym from the bundled `seed.json`. While `placeholder` is true, Home shows a small "Sample split" label.

"Last time" for a lift is its sets from the latest finished workout that has it, in the order they were done, without warm-ups. Fetch once when a lift is added, not in a view body.

## Home

- The next session in the rotation, ready to start: its name, its lifts, the number of sets and how long it should take (`Engine.finishAt` on a fresh session). One large "Start Push" button in the bottom third.
- Next = the routine after the one in the latest finished workout that has a `routineId`, in `position` order, wrapping round. With none, the first. Weekdays never matter.
- "Start empty" is a clear second choice.
- Other routines are reachable in one tap, without changing the rotation rule: doing Legs early means Push follows Legs.
- When a workout is live, Home shows "Resume Push" with the time it has been running, in place of Start.
- Editing a routine: a simple native form to add, remove and reorder lifts, and set sets and reps. Nothing more.

## Workout

Build it in the picked direction. Full-screen cover from Home. It can be swiped or tapped away and resumed. Keep the screen awake while it is open (`isIdleTimerDisabled`), and turn that off when it closes.

**Logging**

- One tap on Done logs the next set with the numbers shown. The next set is ready at once. Tapping any other set selects it instead.
- Nudges move weight by the load's `stepKg` and reps by 1. Holding repeats. Tapping the number opens a number pad for exact values. A lift with a blank weight says "Set weight" and Done waits until there is one, except for bodyweight and band lifts, which log without.
- Right after logging, call `Targets.afterLogging`. When it lowers the next set, show it on that set as "Dropped to 75".
- A logged set can be fixed or unlogged by tapping it. Fixing keeps its id and its time.
- Set kinds: warm-up, normal, drop, failure, from a long press or a menu on the set. Add and remove sets. A logged set needs a confirmation before it is removed.
- PRs: `Targets.isRecord` against all earlier normal sets of that lift, including earlier ones today. A quiet mark on the set. No pop-up.
- Plate line for lifts whose load has `usesPlates`: from what is on the bar now (the last logged set of this lift, or an empty bar) to the next set, through `Plates.change`. "Add 2.5 each side", "Take off 5 each side", or nothing when it is the same. When a weight cannot be made, say "Not possible with these plates".
- Notes per lift, one line that grows.
- Supersets: join a lift with the one below it from its menu, and split it again. After a set of one half, the other half's next set becomes the active one. Rest starts after both.

**Rest**

- Starts by itself when a set is logged: `restSeconds` of the block. 150 or 75 from the config by `pattern.isCompound`, unless I have my own for that lift. Changing it on a lift is saved in `ExerciseRecord.restSeconds`.
- Store the end time, not a ticking count, so it is right after the app was in the background. Show it with `Text(timerInterval:)` or a `TimelineView`. Plus and minus 15 seconds, and skip.
- One local notification at the end if the app is in the background. Ask for permission the first time a rest starts, not at launch. If I say no, everything still works.

**Always visible:** the finish time from `Engine.finishAt`, updated after every change and every minute. Use a `GymView` with every station of my gym free. Reroute comes in the next milestone.

**Lifts**

- Add a lift: a searchable list of all exercises, most used first, with muscle names. Reorder by drag. Remove, with a confirmation only when it has logged sets.
- A lift that is not in the list: typing its name offers "Add Incline Smith Press". It asks two taps, muscle and station, and is loggable at once. Pick the most common pattern for that muscle among the exercises, set `tagState` to "waiting", and guess nothing else: no weight. AI tagging comes later.
- Show the station name on each lift as plain text for now. The next milestone makes it a button.

**Empty start**

After each finished lift, and at the start, show up to three `Picks.next` with their `why`. One tap adds it with 3 sets of 10 prefilled from last time. "Something else" opens the search. At the end, offer "Save as routine" with a name.

**Finish**

"Finish" in the navigation bar. When unlogged sets remain, ask once and say how many. Then a short summary: time, sets, PRs. No total of kilos lifted as a trophy, no confetti.

## History

A list of finished workouts, newest first, by month. Tapping one shows its lifts and sets with notes. A lift's own page shows every past session for that lift, with its best set marked. No charts. Swipe to delete asks first. An empty History has one plain sentence.

## Feel

- Haptics: success on a logged set, a light one on nudges, one at the end of rest.
- Everything one-handed. Targets of 52 pt or more in the workout.
- Dynamic Type to accessibility size 2, VoiceOver labels on every control and one element per set, Reduce Motion respected, light and dark.
- Logging a set must feel instant. No work in view bodies beyond layout.

## Tests in `ReRackTests`

With an in-memory container:

- Rotation: none done, one done, wrapping, a skipped day, an empty workout in between, and a routine done out of turn.
- A live session comes back the same after making a new store from the same container.
- Finishing writes one record per logged set with the right values, and none for unlogged ones. Finishing twice does not double them.
- Last time picks the latest finished workout, skips warm-ups and ignores the live one.
- Superset order of the active set. Rest starts only after both halves.
- A custom lift can be logged before it is tagged.

## Acceptance checks

1. Build with zero warnings. All tests pass, in the app and in SessionCore. Give the counts.
2. With no server running, do a full Push on the simulator, all 20 sets, with: one missed target that drops the next set, one PR, one note, one drop set, one added lift, one superset. The history needed for "last time" and the PR may come from a first workout you log yourself. Drive it with `axe`, and keep the script you used in `shots/` so the orchestrator can run it again.
3. In the middle of it, run `xcrun simctl terminate rerack-m1f dev.rerack.app`, launch again, and show that nothing is missing and the rest timer is right.
4. Screenshots in light and dark: Home, Workout mid-set, Workout with the plate line, empty start with picks, the add list, History, one past workout. Two more at accessibility size 2.
5. Look at each one and compare it with the picked direction. List any difference.

## Out of scope

The Taken sheet, reroute motion, Undo of a reroute, note reading by AI, the WebSocket, AI tagging, the Tub and Gym screens, widgets, a Live Activity, iPad, charts.
