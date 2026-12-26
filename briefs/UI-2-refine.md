# UI-2: machine, made quiet

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/ui`, branch `ui`
**Simulator:** `rerack-m1e`. It exists. Boot it with `xcrun simctl boot rerack-m1e`.

## Goal

Round one built two directions. The owner picked **machine**, and said both are too brutalist for their taste and need a lot of refining. The idea stays: the app is an instrument for lifting. The voice changes, from heavy, loud and black to **light, precise and calm**. Think of something you want to pick up.

Work in two stages. **Stage 1 is stills only. Stop there for a pick.** Stage 2 finishes the Workout screen in the picked study.

## Look first

Open these with the Read tool, in this order.

1. The screen you are refining: `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-e/shots/final-machine-light-live.png`, then `final-machine-dark-live.png` and `final-machine-light-bench.png` next to it.
2. In `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/ui/`:

| File | What to learn from it |
|---|---|
| `te-op1-field.webp` | **The target.** Matte pale keys, a small dark window, numerals drawn with one thin line, thin gaps, soft shadows. It is dense, yet nothing shouts |
| `braun-t3.jpg`, the white radio on the right | **The second target.** A white body, a grid of holes, one round dial with its scale printed around it. That is our screen, solved in 1958 |
| `braun-et66.jpg` | Round convex keys with room between them. Dark, and still friendly |
| `sheet-teenage-engineering.png` | How fine aluminium and plastic look when the light is soft |
| `owner-4.png` | One number in a normal weight, with air around it |
| `owner-3.png` | A black screen that is quiet, because its lines are thin and most of it is grey |

The other files are round one's references. Use the quality of all of these, never a layout, logo or name.

## Why round one is brutal

Measured on the light screenshot:

- **48% of the screen is near black.** On the OP-1 it is 6%. In dark mode it is 76%.
- The display is a solid slab across the top 51% of the screen, edge to edge.
- The numerals are solid white blocks. The type is one wide semibold cut for everything.
- Everything is at full contrast, so nothing is quiet and nothing is loud.
- The materials are rough: coarse knurling, cast iron grain, a wide black rim.
- Parts collide. The bar cuts across the disc, the disc runs off the screen, the keys sit 10 pt from the edge.
- "2.5 kg" turns upside down on the disc, and tells you the step, not the weight.
- The lift names start at six different places, so the list cannot be scanned.

## Rules for the refined machine

1. **No hue**, as before. Neutral greys only.
2. **Light mode is pale.** Near black covers at most 15% of the screen. Pure white is for highlights, not surfaces.
3. **Dark mode is graphite, not black.** The body is a dark grey, so keys can be lighter and recesses darker than it. Near black at most 50%.
4. **Thin before thick.** The big number is large and light, ideally drawn with one stroke. Nothing is heavier than medium. Three text sizes, plus the big number.
5. **One loud thing.** The weight you are about to lift. All else steps down in grey, not in size alone. Text you need mid-set keeps a contrast of 7:1, the rest 4.5:1.
6. **Air.** 20 pt margins, at least 12 pt between controls, an 8 pt grid. Nothing overlaps. The whole disc is on the screen.
7. **Soft edges, small ones.** Continuous corners that follow the corner of the phone. Shadows are short and soft, from one light at the top.
8. **Fine material.** Satin, bead-blasted, matte. Grain only shows when you look for it.
9. **Everything visible is still true.** No fake grilles, screws or labels.

## Two ideas to build on

**The holes are your sets.** The T3 has a grid of holes. In ours every hole is a set of today's session: one row per lift, one hole per set. Empty is a recess, done is filled, the next one is lit. The names stand in one straight column beside them. The day fills up like a pegboard, and a reroute moves whole rows. No other gym app could use this picture.

**The scale is your weights.** The dial has the real weights printed around it, small, as the T3 has its stations: 25, 27.5, 30, 32.5. The one you have chosen stands at the mark and is darker. Turning moves the scale. Nothing on it is ever upside down where you read it. The same rim shows the rest.

## What comes over from dust

The owner likes the parts dust designed, so they come along, redrawn in the quiet voice, without the slab type and without the photocopy look:

- **The reroute in grains.** A blocked lift dissolves, streams to its new place and forms again. It was the best moment of round one, and in machine the rows slid over each other and could not be read halfway. Use fine points here, few and light.
- **The receipt** for a finished workout, later also for History.
- **One grain is one kilo.** Use it where the day's total belongs, if it earns its place.

The code is in `ReRack/Directions/Dust/`. The full round one, both directions, is kept for good on the branch `ui-backup`, so you can change or remove what you do not need here.

## Stage 1: three studies

Three stills of the same moment, the sample session as it opens. They differ in **how much machine there is**:

- **porcelain.** The most object. A pale matte body in the spirit of the T3 and the OP-1. No dark screen at all: the holes, the scale and the number sit straight on the body, printed or recessed.
- **window.** Pale body, one small dark glass window with a margin around it, at most 28% of the height. Inside it, the session drawn in thin lines of light. A white disc, like a tape reel.
- **air.** The least object. Almost no body and no fake material. The dial is the only thing with depth. The rest is light type and thin lines on an empty ground.

They must be three designs, not one with three skins. Each has its own layout.

- Static SwiftUI. No motion, sound, haptics or gestures yet. Reuse `Sample.swift` and `Workout.swift`.
- Put them in `ReRack/Directions/Studies/`, opened by `-direction porcelain`, `window` and `air`.
- For each one: the opening moment, light and dark, and bench press in progress with its plates, light. Nine stills in all.
- Everything from "What both must do" in `briefs/M1-E-directions.md` is on the screen: log, weight, reps, rest left, last time, finish time, the whole session with times, the three station states, undo, the set kind.
- At least four rounds of look, fix and look again on each study. Keep one picture of each round.

Before you show anything, put each still next to `te-op1-field.webp` at the same size and ask: which one is calmer? Would a designer believe both came from the same good studio? If not, go on.

**Stop and report.** The owner picks one, or parts of several.

## Stage 2: the Workout screen, finished

Only after the pick.

1. Build the picked study as the real screen in `ReRack/Look/`, with everything round one could do: turn, flick, press to log, reps, typing, set kinds, rest and its thumb control, undo, reroute both ways and turned around halfway, sound, haptics, tilt, Reduce Motion, VoiceOver, large type. That code works and has tests, so keep its logic (`Dial.swift`, `Workout.swift`, `Settle.swift`, `Feel.swift`, `NumberKey.swift`) and change what it looks like.
2. Every screen is a plain view that takes values and closures, because the logger builder connects it to real data.
3. The motion becomes quieter too. Fine parts, small distances, soft clicks. Metal still never overshoots.
4. Delete `ReRack/Directions/` with the studies that lost, the parts of round one you did not use, and their fonts.
5. Station rows are at least 52 pt high to the touch. In round one they were 42 to 46.

## You may touch

`ReRack/Directions/`, `ReRack/Look/`, `ReRack/Resources/`, `ReRackTests/`, `ReRack/RootView.swift` for the launch arguments, and in `ReRack-Info.plist` only `UIAppFonts` and `CADisableMinimumFrameDurationOnPhone` set to true.

## Skills

The same six lead as in round one, with the same way to open them: see the first table under "Skills" in `briefs/M1-E-directions.md`, its reference shelf, and its list of what the brief overrules. Read those parts. This is what matters now:

| Stage | From | Take |
|---|---|---|
| 1 | `swiftui-design-skill`: `SKILL.md`, `references/typography-color.md`, `references/anti-ai-slop.md` | hierarchy by tone and space, with few sizes |
| 1 | **read** `~/.claude/skills/impeccable/reference/quieter.md`, `typeset.md`, `layout.md`, `distill.md` | how to turn a loud design down without making it dull |
| 1 | `apple-design`, parts 12, 15 and 16 | depth, tracking at large light sizes, restraint |
| 1 | `swiftui-microinteractions`: "Metal Shaders", "Light Theme" | soft light on a pale surface. Not its colours |
| End of 1 | `swiftui-design-skill`: `references/design-review.md`, and **read** `~/.claude/skills/impeccable/reference/critique.md` | score each study. Nothing under 9 on craft |
| 2 | `swiftui-gestures`, `apple-design` parts 1 to 11, `swiftui-microinteractions` "Haptics" and "Press Feedback" | keep the feel of round one while the look changes |
| 2 | `motion-design`, then `swiftui-animation` | a quieter character for the motion, then the code |

**Audits, only at the end of stage 2, three at once:** `axiom:accessibility-auditor`, `axiom:swiftui-performance-analyzer`, `axiom:energy-auditor`.

**The cold eye, at the end of stage 1.** Start one `general-purpose` agent that knows nothing about the project. Give it the nine stills and the paths of `te-op1-field.webp`, `braun-t3.jpg` and `owner-4.png`. Ask: which still is the loudest and why, which looks most like a template, what does each control do. Act on the answers.

## Checks

Stage 1:

1. Build with zero warnings. The 52 tests still pass.
2. No hue: the command from `briefs/M1-E-directions.md`, at most 4 on every still.
3. Not brutal. Run this on every still. Light at most 15%, dark at most 50%:
   `uv run -q --no-project --with pillow python -W ignore -c "import sys;from PIL import Image;[print(f, round(100*sum(x<40 for x in p)/len(p)),'% near black') for f in sys.argv[1:] for p in [list(Image.open(f).convert('L').resize((300,652)).getdata())]]" shots/*.png`
   This is a floor, not a goal. A dull grey screen passes it and still fails.
4. In the report, two sentences for each study: what it is best at, and what it gives up. Do not recommend one.

Stage 2: checks 1 to 7 from part 1 of `briefs/M1-E-directions.md`, for the one screen, with recordings that start when the app is already open.

## Out of scope

Home, History, Taken, Gym and Tub come next, in their own chat. No storage, server or engine.
