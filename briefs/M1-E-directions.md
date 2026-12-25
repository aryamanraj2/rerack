# M1-E: two visual directions for the Workout screen

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-e`
**Simulator:** `rerack-m1e`. Create it with
`xcrun simctl create rerack-m1e com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-3`

## Goal

Two different, finished-looking versions of the Workout screen, with sample data, so the owner can pick one from screenshots and a recording. The owner is an experienced SwiftUI developer who trains regularly and will notice anything generic. The interface decides whether this project wins, so spend your effort on proportion, type and spacing, not on features.

Only the picked version survives. Keep both self-contained.

## You may touch

- `ReRack/Directions/` (new). Everything lives here: `DirectionA.swift`, `DirectionB.swift`, `Sample.swift`, `Pieces.swift`
- `ReRack/RootView.swift`: only to show a direction when the app is launched with `-direction A` or `-direction B`. `UserDefaults.standard.string(forKey: "direction")` reads that by itself

## Skills

This brief leans on them the most. Work in these stages, and load each skill when its stage starts.

| Stage | Use | Take from it |
|---|---|---|
| 1. Before any code | `swiftui-design-skill`, `references/anti-ai-slop.md` and `references/typography-color.md` | the banned patterns, and a type scale with real contrast in size |
| 1 | **read** `~/.claude/skills/impeccable/reference/ios.md`, `operate.md`, `craft-floor.md` | the iOS slop test. This is an "Operate" screen: precision and restraint, not decoration |
| 1 | `axiom:axiom-design`, `skills/hig.md`, `skills/typography-ref.md`, `skills/sf-symbols.md` | system type widths, tracking at large sizes, symbol weights that match text |
| 2. Building the layout | `swiftui-expert-skill`, `references/view-structure.md`, `references/list-patterns.md`, `references/text-formatting.md` | small views, stable identity in `ForEach`, number formatting |
| 2 | `axiom:axiom-swiftui`, `skills/layout.md` | the rail's heights without `GeometryReader`: a custom `Layout` or fixed scale |
| 2 | **read** `~/.claude/skills/impeccable/reference/typeset.md` and `layout.md` | rhythm: tight inside a lift, generous between lifts |
| 3. The motion | `swiftui-animation`, all of `SKILL.md`, then `references/animation-advanced.md` | spring choice, scoped animation, `contentTransition`, Reduce Motion |
| 3 | `axiom:axiom-swiftui`, `skills/animation-ref.md` | how springs merge when Undo is tapped halfway through |
| 3 | **read** `~/.agents/skills/apple-design/SKILL.md`, parts 3, 4, 7, 11, 13 and 14 | motion that can be interrupted, that comes back the way it went, and a haptic on the settle |
| 3 | **read** `~/.agents/skills/swiftui-microinteractions/SKILL.md`, "Spring Presets" and "State & Code Rules" only | starting values to compare. "Physics settle" 0.45 / 0.7 and "Slow morph" 0.6 / 0.8 are the nearest to what we want |
| 3 | `axiom:axiom-media`, `skills/haptics.md` | one soft haptic, timed to the settle and not the start |
| 4. Looking at it | `swiftui-design-skill`, `references/design-review.md` | score both directions on its five dimensions. Fix anything under 8 |
| 4 | **read** `~/.claude/skills/review-animations/SKILL.md` and `STANDARDS.md` | run its findings table and verdict on your motion code |
| 4 | **read** `~/.claude/skills/impeccable/reference/critique.md` and `polish.md` | a hard look at your own screenshots |
| 4 | `axiom:axiom-accessibility`, `skills/accessibility-diag.md` | labels, contrast, large text |

**Audits when done, three at once:** `axiom:accessibility-auditor`, `axiom:swiftui-layout-auditor`, `axiom:swiftui-performance-analyzer`.

**This brief wins over the skills on:**

- **Colour.** `swiftui-design-skill` asks for a warm accent and a tinted background. We use neither. Colour is only for plates and station status.
- **Type.** It also asks for a serif display font. We use SF Pro only.
- **Style.** `swiftui-microinteractions` loves glass, glow, gradients, cyan and `DispatchQueue.main.asyncAfter`. Take its spring numbers and nothing of its look. Sequence with animation completions, not timers.
- **Length.** `review-animations` blocks anything over 300 ms. The reroute is 600 to 800 ms on purpose: it is rare, it explains where each lift went, and it is the signature moment. Everything else on the screen does stay under 300 ms. Logging a set happens 20 times a session, so it gets almost no animation.
- **Process.** The two directions are chosen already. Do not propose three, do not ask which one to build, and do not write a brand file.
- **Tests.** This is a visual prototype, so no test-first here. Screenshots and recordings are the proof.

## The sample

`Sample.swift` builds one `Session` from `SessionCore` types and the bundled exercises: Push, started 24 minutes ago.

- Bench Press, done, 4 sets at 80 kg: 8, 8, 7, 7. The first one is a PR.
- Incline Dumbbell Press, in progress, 3 sets, target 30 kg x 10. Set 1 logged as 30 x 10. Last time: 30 x 10, 30 x 9, 27.5 x 10.
- Seated Dumbbell Press, 3 x 10 at 22.5
- Cable Fly, 3 x 12 at 15
- Dumbbell Lateral Raise, 4 x 15 at 10
- Cable Pushdown, 3 x 12 at 25

Finish time 7:42 pm. Rest timer at 1:12 of 2:30. Clock times for the coming lifts: 7:04, 7:14, 7:22, 7:31, or whatever adds up for the time you choose.

Both directions show the same data, so the comparison is fair.

## What both must have

- The list is the screen. The lift in progress is open with its sets. The others are compact.
- One tap logs the next set. That button is in the bottom third, at least 60 pt high, and says what it will log, such as "Done 30 kg x 10".
- Weight and reps can be nudged with one thumb next to it: minus and plus, at least 52 pt.
- Last time's set next to today's set, clearly quieter.
- Finish time always visible. Rest countdown visible without covering the list.
- Each lift shows its station by name, and tapping that is how Taken opens later. It must look tappable without shouting. Show three states somewhere in the sample: free, in use with minutes left, and broken, each with a symbol or word as well as colour.
- Set kinds: show how a warm-up and a drop set look.
- The PR mark is small and quiet.
- The plate line for a barbell lift: "add 2.5 each side", with small plate shapes in the real plate colours. Show it on a second sample state where Bench Press is in progress.

## Direction A: Ledger

A training log that belongs in the hand of someone who has kept one for years. Close to Hevy in structure, far calmer.

- Full-width rows with hairline rules. No cards, no shadows, no filled boxes around lifts.
- A strict number grid: set, last time, kg, reps, in fixed columns that line up down the whole screen. Numbers in SF Pro with monospaced digits, today's numbers about twice the size of labels, the active set larger still.
- Black on white and white on black. Hierarchy comes from size, weight and space.
- The bottom bar carries rest, the nudges and the Done button as one piece.

## Direction B: Rail

The workout as time. This one is built around the reroute.

- A thin time rail on the left with clock times. Each lift is a solid block beside it, with a height that follows how long it takes, so a 13 minute bench is visibly taller than a 7 minute fly. Minimum height keeps text readable at large text sizes.
- "Now" is a marked point on the rail. Finished lifts collapse to one thin line each above it.
- The current set is one very large number pair, SF Pro in a compressed width, sitting low on the screen above the Done button. It is readable from the floor while lying on a bench.
- Blocks are flat and quiet, with one surface tone and no outline or shadow until they move.

## The motion, in both

This is the signature moment of the app. Add a small "Demo" button in the navigation bar that plays a reroute: Seated Dumbbell Press is taken, Lateral Raise comes forward, Seated Press slides back, times update. Tapping it again undoes it.

- Each block keeps its identity. Use the block's id. Nothing fades out in one place and in at another.
- Order: the moving blocks lift slightly (a touch of scale and a soft shadow), slide past each other, and settle with a spring that has a little weight and no wobble. The others make room. Clock times roll with `.contentTransition(.numericText())`.
- The whole thing takes 0.6 to 0.8 seconds. It must be easy to follow with your eye which lift went where.
- One soft haptic when it settles (`.sensoryFeedback`).
- With Reduce Motion: no lift and no slide. A short cross-fade, and the moved rows are marked for a second.

Compare a few springs by recording and watching frames. Do not take the first one.

## Rules of taste

- System fonts, SF Symbols, native controls and system materials. No gradients, no glow, no tinted card grid, no emoji, no badges for the sake of colour, no icons in coloured circles, no made-up statistics.
- Colour only for plates and station status. The Done button is the plain label colour. If a screenshot still works in greyscale, it is right.
- One corner radius per kind of thing. Spacing from one scale: 4, 8, 12, 16, 24, 32.
- Copy: "Done", "Last time", "Rest", "Finishes 7:42". No explaining sentences.
- iOS 26 and later draw bars with Liquid Glass by themselves. Let them. Do not add glass effects to list content.
- Dynamic Type up to accessibility size 2 must not clip or overlap. VoiceOver reads a set as one element, such as "Set 2, last time 30 kilos, 9 reps, today 30 kilos, 10 reps, not done".

## Acceptance checks

1. Build with zero warnings.
2. Screenshots at full size, named `shots/A-light.png` and so on. For **each** direction: light; dark; Bench Press in progress with the plate line; Taken settled; accessibility size 2 (`xcrun simctl ui rerack-m1e content_size accessibility-large`). Read a launch argument such as `-state bench` for each state, so a shot can be repeated.
3. One recording per direction of the reroute and its undo, `shots/A-motion.mp4`, with `xcrun simctl io rerack-m1e recordVideo --codec h264`. Tap the Demo button with `axe` while recording. Record it once more with a second tap 200 ms after the first, to prove the move can be interrupted without a jump. Pull out 8 frames across the move with ffmpeg and look at each one. Check that no block jumps, overlaps text or changes size suddenly.
4. Open every screenshot and write down three things you would still improve in each direction. Fix the two worst, then take them again.
5. In the report, two sentences per direction on what it is best at and what it gives up. Do not recommend one.

## Out of scope

Saving anything, SwiftData, the real engine (reorder the sample by hand), the real Taken sheet, other screens, sound.
