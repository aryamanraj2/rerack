# M1-E: the look

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-e`
**Simulator:** `rerack-m1e`. Create it with
`xcrun simctl create rerack-m1e com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-3`

## Goal

The owner saw the first version, which was stock tabs and empty states, and rejected it. They then rejected every popular gym app as a reference. What they asked for, in their words: make it so someone from Teenage Engineering or Kanye himself can appreciate it, "design language of a pro", "looks crazy", "go all in", monochrome, and built from scratch.

So this is not a logger with a nice theme. **The app is an object.** A designer who sees one screenshot with no caption should stop, zoom in, and ask who made it. You are the design lead here, not a pair of hands. This brief gives you the ideas and the limits. The craft is yours.

There are two parts. **Do part 1 and stop.** The owner picks a direction. Part 2 comes after, in the same session.

## Look at these first

Open every file in `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/ui/` with the Read tool. The folder is not in git, so use that full path.

| File | What to learn from it |
|---|---|
| `owner-1.png` | Type that breaks into dust and falls. Photocopy texture. One strange object alone on white |
| `owner-5.png` | A statistic set like a receipt. Lower case, one typeface, dashed rules, nothing else |
| `owner-6.png` | Left: the phone is the machine, with a display, knobs and pads. Right: a wall of text with one glass ball rolling over it |
| `owner-2.png`, `owner-3.png`, `owner-4.png` | Confidence. Full-bleed bands, one huge number, a map drawn in thin white lines |
| `te-tp7-disc.webp` | The most important picture here. A black disc on black, one white line, one lamp. That is the whole interface |
| `sheet-teenage-engineering.png` | The all-black keyboard in the third row: meaning carried only by steps of grey |
| `sheet-tapotron.png`, `sheet-spotted-in-prod.png` | How far others have pushed the phone as an object |
| `AVOID-gym-apps.png` | What the owner called slop. Black, one neon accent, cards, rings, pills |

Take the level of these, never the picture. Do not copy a layout, a logo or a name, and do not put these images in the repo. They belong to other people.

What the makers say, which fits what the owner wants:

- Jesper Kouthoofd, Teenage Engineering: "I set up restrictions when I design. I always work with simple geometric shapes." He writes only in lower case. He ties a shape or tone to one meaning and keeps it. He says designing a product is like making a film: you tell a story. And that people keep a love for turning a knob, because the hand remembers it. ([source](https://www.sfmoma.org/read/stay-curious-stay-naive-an-interview-with-teenage-engineering-jesper-kouthoofd/))
- Nick Knight, on what Kanye asked for on the Yeezy site: nothing in a box, everything as big as possible. The result had almost no words. ([source](https://www.itsnicethat.com/news/nick-knight-showstudio-kanye-west-yeezy-supply-website-redesign-digital-300620))
- Andy Allen, (Not Boring) Software: one checkbox got six or seven layers of sound, haptics and motion, because a button press can feel like tiptoeing or like a sledgehammer. ([source](https://developer.apple.com/news/?id=9ab1g4r3))

## Laws, for both directions

1. **No hue. Anywhere.** Black, white and neutral greys, where red, green and blue are equal. No warm paper, no blue-black. Plates are told apart by diameter, thickness and the number cast into them. Station status is told by tone, shape and a word.
2. **One object per screen.** Everything else on it serves that object or goes.
3. **Everything visible is true.** Every mark carries real data or does a real job. No fake serial numbers, no decorative meters, no lorem labels. If a lamp is lit, something is on.
4. **It has weight.** Things have mass, friction and sound. Nothing fades in when it could land.
5. **Lower case everywhere,** exercise names too. "kg" and people's initials keep their form.
6. **Few words.** If the object already says it, delete the label. Still, somebody who has never seen the app must be able to log a set in five seconds.
7. **At most two typefaces.** Choose them for this app, on purpose, by testing them in the real layout.

## Direction A: machine

The phone becomes one piece of hardware for lifting. Not a retro toy and not a synth costume. Think of the instrument a serious company would make if it only made this.

**The display.** A black window across the top. Your session is drawn as a sequence: one track per lift, time running left to right, each track cut into its sets. Lifts follow each other in time, so the tracks form a clean diagonal staircase. Logged sets are solid, the rest are outlines, and a thin line for "now" moves across in real time. **When a station is taken, the staircase breaks. The reroute heals it.** That is the signature moment, and you can read it from across a room.

**The disc.** One large iron disc in the lower half, partly off the edge of the screen, sized for a thumb. It is a weight plate and it is the main control.

- Turn it to change the weight. One detent is one real step for that lift (`Load.stepKg`), each with a click you can feel and hear. It has inertia and it stops on a detent.
- Press its centre to log the set. It travels down and comes back.
- While you rest, it turns slowly by itself like a tape reel. The one white line on it goes round exactly once in the rest time and arrives at the top when rest is over. Push it back with your thumb to add time.
- Its light moves when the phone tilts.

**The number.** Weight and reps, huge, in the display. Last time's number sits behind today's as unlit segments, the way an old display shows the parts that are off. You see both without a second label.

**The rest.** A second, smaller control for reps. Real keys for the few other actions. One lamp for the station you are on: steady when it is free, blinking when it is taken, dead when it is broken, always with its word. The faceplate is pale grey in light mode and black in dark mode. Shadows come from one light source and they agree with each other.

## Direction B: dust

Almost nothing on the screen. White space, one iron plate, one enormous number, and gravity.

**Every grain is one kilo.** This is the whole idea. Log 10 reps with two 30 kg dumbbells and 600 grains fall. They pile up at the bottom of the screen and stay there for the whole session. A full Push day in the sample is 8,190 grains. At about 2 pt each, that is a real heap across the width of the phone. By the last set you are looking at everything you lifted today, and it is exact.

**Rest is the hourglass.** Log a set and its number starts to erode from the top. Its grains fall for exactly as long as the rest lasts, and the last grain lands when rest is over. By then the next set's number has formed. The time left is also written small, because you need it.

**The reroute is dust too.** When a station is taken, that lift's name breaks into grains. They stream down the list to its new time and become the name again, while the other lifts drop into the gap. It is the same grains all the way, so you never lose track of which lift went where.

**The iron.** One plate, big, heavy, close to a photograph, printed like a bad photocopy: halftone, high contrast, grain. Press it to log the set. It drops, and the heap jumps a little from the impact.

**The finish** is a receipt. One typeface, lower case, dashed rules, the sets as line items, printed at the pace of a printer.

**The type** is stamped or typed, never sleek. The paper is pure neutral, light grey in light mode and black in dark mode, where the grains are white.

## What both must do

The object never gets in the way of logging. These come from `docs/PRODUCT.md` and they do not bend:

- One tap logs the next set, in the bottom third, and it is obvious what it will log.
- Weight and reps change with one thumb. Targets of 52 pt or more. There is always a plain way to do it as well as the clever one, such as tapping the number to type it.
- The whole session is on this screen: what is done, what is next, and at what time.
- Last time's set, the finish time and the rest left are readable at arm's length.
- Each coming lift shows its station, and tapping that is how Taken opens later. Show all three states in the sample: free, in use with minutes left, broken.
- Set kinds: how a warm-up and a drop set look. A quiet mark for a PR.
- For a barbell lift, the plates to add on each side, drawn as plates.
- Light and dark, both designed. Neither is an inverted copy of the other.

## The sample

`Sample.swift` builds one `Session` from `SessionCore` types and the bundled exercises: push, started 24 minutes ago.

- Bench Press, done, 4 sets at 80 kg: 8, 8, 7, 7. The first one is a PR.
- Incline Dumbbell Press, in progress, 3 sets, target 30 kg x 10. Set 1 logged as 30 x 10. Last time: 30 x 10, 30 x 9, 27.5 x 10.
- Seated Dumbbell Press, 3 x 10 at 22.5
- Cable Fly, 3 x 12 at 15
- Dumbbell Lateral Raise, 4 x 15 at 10
- Cable Pushdown, 3 x 12 at 25

Finish time 7:42 pm. Rest at 1:12 of 2:30. Times for the coming lifts: whatever adds up.

Both directions show the same data, so the comparison is fair. Dumbbells count twice in the grains. Bench is 2,400 and the logged incline set is 600, so the heap starts at 3,000.

## The motion

`-state demo`, or a hidden double tap on the session's name, plays the reroute: Seated Dumbbell Press is taken, Lateral Raise comes forward, Seated Press slides back, times update. Again undoes it.

- Every lift keeps its identity from start to end. Nothing disappears in one place and appears in another.
- 0.6 to 0.8 seconds in the machine. The dust may take up to 1.2, but the list is usable from the first frame.
- It can be interrupted. Undo halfway through turns the motion around from where it is. No jump.
- The haptic and the sound land with the thing you see landing.
- Reduce Motion: no grains, no spinning disc, no slide. A short cross-fade, the moved lifts are marked for a second, and rest is a plain countdown.
- Logging a set happens 20 times a session. Its effect starts within one frame, never blocks the next tap, and is still good the twentieth time.

## How to build it

Suggestions, except where it says must.

- **Shaders.** SwiftUI's `colorEffect`, `distortionEffect` and `layerEffect` work on iOS 18. The Metal Toolchain is installed on this Mac. A `.metal` file in a synced folder is compiled by itself. Call `Shader.compile(as:)` early, so the first set does not stutter.
- **Grains.** One particle system for rest, heap and reroute. Get each grain's home position by drawing the text once and sampling its pixels. A Metal view with instanced points handles this count easily. The heap can be a simple height per column, where grains topple when the slope is too steep. UIKit-backed views do not draw inside a SwiftUI layer effect, so keep the two apart.
- **The disc and the plate.** Real iron: a cast surface, a machined lip, a highlight that stretches along the turning direction. A shader with a light position is likely better than stacked gradients. `RealityView` or SceneKit is fine if it looks better and stays smooth. No stock renders, and no AI image generation without asking the owner, because it costs money.
- **Tilt.** Core Motion does not exist in the simulator. Feed the light from one value, so a launch argument can move it for recordings.
- **Sound.** Made in code, short and dry. Session category `.ambient`, so the owner's music never stops and the silent switch is respected. One setting turns it off.
- **Haptics.** Core Haptics for the detents and the landing. The simulator cannot play them. Say in the report that they are untested on a phone.
- **Type.** Any SF width, or an open licence font bundled with its licence file. Worth testing: Doto, Geist Mono and Geist Pixel, Departure Mono, Courier Prime, Archivo with its width axis. Avoid Space Mono, Space Grotesk and Inter, which now read as default choices. Must use `relativeTo:`, so Dynamic Type works. Digits that change must not shift their neighbours.
- **Battery.** Nothing draws when nothing moves. During rest, 30 frames a second is enough. Pause it all in the background.
- **Navigation.** The system tab bar may go. Keep `TabView(selection:)` underneath with its bar hidden, and give your own control the tab bar trait.

## You may touch

- `ReRack/Directions/` (new). Everything for part 1 lives here, with `Machine/`, `Dust/` and `Sample.swift`
- `ReRack/Resources/` (new): fonts and their licences
- `ReRack-Info.plist`: only `UIAppFonts` and `NSMotionUsageDescription` if it turns out to be needed
- `ReRack/RootView.swift`: only to show a direction for `-direction machine` or `-direction dust`
- `ReRackTests/`: the tests named below

## Skills

**Six skills lead this brief.** The owner installed them for exactly this work. Read each one in full at its stage and build from it. Axiom is only the reference shelf, further down. The Axiom message at the start of your session says you must use its skills for any SwiftUI work. For this brief the order below wins.

| Lead skill | How to open it | Owns |
|---|---|---|
| `swiftui-design-skill` | Skill tool | the look: hierarchy, type, what is banned, the final score |
| `swiftui-microinteractions` | **read** `~/.agents/skills/swiftui-microinteractions/SKILL.md` | the object: metal, shaders, grains, press, haptic timing |
| `apple-design` | **read** `~/.agents/skills/apple-design/SKILL.md` | the feel: tracking, velocity, interruption, sound with motion |
| `swiftui-gestures` | Skill tool | the hand: turning the disc |
| `motion-design`, by LottieFiles | **read** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/skills/motion-design/SKILL.md` | the direction of the motion: character, weight, choreography |
| `swiftui-animation` | Skill tool | the motion in code: springs, keyframes, the reroute |

The three marked **read** do not show up in the Skill tool. `swiftui-microinteractions` is over 100 KB, too long for one Read, so list its headings with `grep -n '^##'` and read it in parts. The files named under `motion-design` below sit next to its `SKILL.md`.

### What to take, stage by stage

| Stage | From | Take |
|---|---|---|
| 1. Before any code | `swiftui-design-skill`: `SKILL.md`, `references/anti-ai-slop.md`, `references/typography-color.md` | the banned patterns, a type scale, "one signature detail at 120% effort per screen" |
| 1 | `apple-design`, parts 15 and 16 | tracking and leading at very large sizes, the eight foundations |
| 1 | `motion-design`: `director/motion-personality.md`, `director/emotion-mapping.md` | one motion character per direction, written down before any code: a signature curve, three durations, one way things arrive. The two directions must not move alike |
| 1 | `frontend-design:frontend-design` | the two passes: plan, then attack your own plan. Skip the CSS |
| 1 | **read** `~/.claude/skills/impeccable/reference/craft-floor.md`, `overdrive.md`, `delight.md` | the floor, and what "extraordinary" means for a tool someone uses mid-set |
| 2. The object, machine | `swiftui-microinteractions`: "Metal Shaders", "SceneKit 3D Object Showcase", "SceneKit Metallic Badge" | the height field to normal to moving light recipe, the transparent SceneKit embed, the light rig. **Its headline trap is our disc:** flat pure metal facing the camera goes black. Use satin metal, a front fill light and a bevel |
| 2. The object, both | `swiftui-microinteractions`: "Grid ⇄ Cylinder Morph" | spin up by animating the integral of the speed, so the disc starts from rest. The quintic smoothstep for grains that are carried, not thrown. One delay budget shared by both halves of a move |
| 2. The object, dust | `swiftui-microinteractions`: "State & Code Rules" | seeded randomness, so grains never flicker. Heavy maths in plain functions |
| 2 | `swiftui-animation`: `references/core-animation-bridge.md` | when to leave SwiftUI animation, the display link, ProMotion hints |
| 3. The hand | `swiftui-gestures`: `SKILL.md`, `references/gesture-patterns.md` | drag to rotation, velocity, `UIGestureRecognizerRepresentable`, no fight with scrolling, the accessibility part |
| 3 | `apple-design`, parts 1, 2, 4, 5, 6, 9 and 10 | react on touch down, one-to-one tracking, hand the velocity to the spring, project where the flick lands and snap that to a detent, soft ends |
| 3 | `swiftui-microinteractions`: "Haptics", "Press Feedback" | one tick per detent, fire once per crossing and rearm, haptic on the way down |
| 4. The motion, on paper | `motion-design`: `director/choreography.md`, `director/narrative-structure.md`, `reference/timing-easing-tables.md` | the reroute as setup, action, resolution. Which lift leads, what answers it, how much delay in total. Easing by material: metal is slower and never overshoots |
| 4. The motion, in code | `swiftui-animation`: `SKILL.md`, `references/animation-advanced.md` | `KeyframeAnimator`, `CustomAnimation`, transactions, completions in place of timers |
| 4 | `apple-design`, parts 3, 7, 11, 13 and 14 | turning a move around halfway, symmetric paths, sound and haptic on the same frame as the picture, Reduce Motion |
| 4 | `swiftui-microinteractions`: "Spring Presets", and "Haptics" on `TimelineView` | spring values to start tuning from. Haptics fire on a phase change, never on the clock |
| 5. Judging | `swiftui-design-skill`: `references/design-review.md` | five scores for each direction. Nothing under 9 on originality, nothing under 8 elsewhere |
| 5 | `motion-design`: `reference/quality-checklist.md`, `reference/troubleshooting.md` | run it on your recordings, frame by frame. "Appropriate on 100th viewing" is the line that matters for logging a set |
| 5 | the "Review Checklist" in `swiftui-animation` and in `swiftui-gestures` | go through both against your real code |
| 5 | **read** `~/.claude/skills/review-animations/SKILL.md` and `STANDARDS.md`, `~/.claude/skills/impeccable/reference/critique.md` | a hard look at your own work |

### Reference shelf

Open one of these only when you have the question. Do not load them up front.

| Question | Look in |
|---|---|
| Why is it not running at 120 Hz? | `axiom:axiom-graphics`, `skills/display-performance.md` |
| How do I write this Core Haptics pattern? | `axiom:axiom-media`, `skills/haptics.md` |
| Why does the whole screen redraw? | `swiftui-expert-skill`, `references/performance-patterns.md` |
| How does VoiceOver adjust a dial? | `axiom:axiom-accessibility`, `skills/accessibility-diag.md` |
| Does this API exist on iOS 18? | `axiom:axiom-apple-docs`, then the SDK |

### Proof

Under SKILLS USED in the report, each of the six lead skills gets its own line per direction: the technique you took, the `file:line` where it lives, and what it changed on screen. "Loaded, changed nothing" is not an answer for these six.

**Audits when done, three at once:** `axiom:accessibility-auditor`, `axiom:swiftui-performance-analyzer`, `axiom:energy-auditor`.

**One cold eye.** Then start one `general-purpose` agent that knows nothing about the project. Give it only your final screenshots and the full paths of the six `owner-*.png` files. Ask which of your screens looks most generated and why, which looks weakest next to the references, and what it thinks each control does. Act on the answer.

**This brief wins over the skills on:**

- **`swiftui-microinteractions`: its house style.** No cyan, gold or glass, no emoji progress lines, no "Inferred from prompt" block, no `ContentView` registration, and files go where this brief says. Take its physics, shader and haptic knowledge.
- **`swiftui-microinteractions`: chained `asyncAfter` and "refuse taps mid-morph".** Both break a motion that has to turn around halfway. Use one state that can be driven both ways.
- **`swiftui-microinteractions`: its gesture-only press.** VoiceOver cannot use it. Keep a real `Button`, or add the button trait and an accessibility action.
- **`motion-design`: a few of its fixed rules.** No constant ambient layer, because nothing draws when nothing moves. No wind-up before a logged set, which must answer at once. Its limit of 20 particles is for the web. Its colour advice and its Creator MCP suggestion do not apply. "Fitness" in its table points to big overshoot and bright bursts, which is the look the owner rejected. A rest line that turns at constant speed is a clock, so linear is right there.
- **`swiftui-design-skill`: its warm accent, warm greys and serif headings.**
- **iOS versions.** These skills are written for iOS 26 and 27. The app runs on iOS 18, so check every API and gate what is newer.
- **Copied code.** `swiftui-microinteractions` is MIT. If you take a real piece of its code, not only the idea, say so in the report so that the licence notice can be added.
- **Asking first.** Skills that want you to propose directions and wait: the two directions are set. Build them.
- **Colour and type.** No accent, no warm tint, no serif display default.
- **Native look.** Several of these skills push stock controls. Here a custom control is right when it is better to use, and it still has to work with VoiceOver, large text and Reduce Motion.
- **The 300 ms limit** in `review-animations`. It holds for ordinary controls, not for the reroute, the rest, or the disc's inertia.
- **Ponytail.** It shortens code. It never simplifies the look. If the better picture needs 80 more lines, write them.
- **Test first.** Only for the logic named below. The rest is proven by looking.

## How to work

1. Look at the references. For each direction, write ten lines for yourself: the object, the type, the greys as numbers, the one thing people will remember.
2. **Attack the plan.** For each choice, ask if you would have made it for any other app. If yes, change it.
3. Build the object alone first, on an empty screen: the disc, then the dust. Do not start on layout until the object is worth looking at by itself. This is where most of your time goes.
4. Then the screen, the motion, sound and haptics.
5. Screenshot, look, fix, at least five rounds for each direction. Look at full size and then at 25 percent. Keep one screenshot of each round, so the owner can see it develop.
6. Before you finish, take one thing away from each screen.

Stop and start over if you see any of these: rounded cards in a stack, a progress ring, pills, a gradient standing in for a material, small tracked capitals above a heading, items joined with middle dots, a glow, a monospaced font used only to look technical, thin grey text that is there to look refined, or a screen that would work for a banking app with the words changed.

## Part 1: acceptance checks

1. Build with zero warnings.
2. Tests: turning the disc by an angle gives the right weight, both ways and across several turns, and never below zero. The heap holds exactly as many grains as kilos moved: 3,000 at the start of the sample and 8,190 at the end. The disc's line and the last grain both finish at the end of rest, to within a frame, for 75 and 150 seconds.
3. Full size stills in `shots/`, for each direction: light, dark, bench in progress with plates, resting halfway, reroute settled, accessibility size 2 (`xcrun simctl ui rerack-m1e content_size accessibility-large`). Dust also at 0, 3,000 and 8,190 grains. A launch argument `-state` sets each one.
4. **No hue.** Run this on every still. The largest difference between channels must be 4 or less:
   `uv run -q --no-project --with pillow python -c "import sys;from PIL import Image;[print(f,max(max(p)-min(p) for p in Image.open(f).convert('RGB').resize((400,870)).getdata())) for f in sys.argv[1:]]" shots/*.png`
5. Recordings of 10 to 20 seconds each, with `xcrun simctl io rerack-m1e recordVideo --codec h264`, driven with `axe`: logging a set and the start of rest; changing the weight; the reroute, its undo, and an undo 200 ms in. Pull out frames with ffmpeg and look at them.
6. Drive a set with VoiceOver's order in mind: every control has a name, the disc can be adjusted, and nothing important exists only as a picture.
7. Frame times while the heap is full and something moves. Say that they come from the simulator.
8. The report has, for each direction, two sentences on what it is best at and what it gives up, plus the weakest thing left in it. Do not recommend one.

**Then stop and wait for the pick.**

## Part 2: after the pick

**Replaced.** The owner picked machine and wants it much quieter, so `briefs/UI-2-refine.md` takes over from here. Nothing below is built from this brief. The seeds for the other screens stay as notes for a later one.

The orchestrator pastes the pick and any changes. Then, in this order:

1. **The kit.** Move what the picked direction needs to `ReRack/Look/`: type, greys, material, the object, sound, haptics. Delete `ReRack/Directions/` and the direction not picked, its fonts included.
2. **Workout, Home, History and the finish,** in their own folders. Then stop and report, because the logger builder needs these first.
3. **Taken, Gym, Tub,** the app icon and the launch screen.

Every screen is a plain view that takes values and closures. No storage, no network, no workout rules. `-sample` runs the whole app on sample data. Read `docs/PRODUCT.md` again before each screen, and find its one object. Some seeds, to beat or to throw away:

- **Home:** the next session as a thing you pick up, not a card with a button.
- **History:** in dust, every workout is a heap on one long horizon, so a year of training is a landscape. In the machine, every workout is a strip you load back into the display.
- **Gym:** every real unit in the room is a socket or a mark, and a person using it is plugged into it. Simulated people always carry the word "simulated".
- **Taken:** three huge keys. Two taps, under three seconds.
- **Tub:** a test instrument reading one number that matters, how much of the tub is protein.

## Out of scope

Saving anything, SwiftData, the real engine (reorder the sample by hand), the server, widgets, iPad.
