# ReRack: product

ReRack is an iPhone gym logger for people who already train regularly. It logs like Hevy. When a station is taken, it rearranges the session around it.

"Hevy logs the workout you planned. ReRack fixes it when the gym gets in the way."

Three pillars sit on a fast logger:

1. **Taken.** Tap a busy station and the session resettles at once.
2. **Live gym.** Logging a set on the bench tells friends the bench is in use. The log is the crowd sensor.
3. **Tub check.** Photograph a protein tub and get the real protein percentage and cost.

Never claim to be the first app that swaps exercises. The difference is that the logger, the live gym and the reroute feed each other.

**Not in this product:** chatbot, chat box, text to speech, speech to text, AI trainer, social feed, comments, exercise videos, plan import from messages, accounts, payments, TestFlight.

## Starting

- **Split:** the next session in rotation is ready on Home. Rotation, not weekdays. If I skip Tuesday, Push is still next.
- **Empty:** plan as you go. After each exercise, offer three next picks based on what I usually do next, what this session still lacks, and what is free. Save as a routine at the end.

## Logging

- Weight and reps are prefilled from last time. A normal set is one tap.
- Show last time's sets inline. Support warm-up, normal, drop and failure sets, supersets and notes.
- The rest timer starts when a set is done. 150 s for compound lifts, 75 s for isolation, editable per exercise.
- Miss the target by 2 or more reps and the next set drops about 5%, rounded to what the kit allows.
- The plate view shows only the change from the current bar: "add 2.5 each side".
- Finish time is always visible.
- PRs appear inline, quietly.
- Everything here works with the server off.

## Taken

Tapping a station opens three large buttons. No typing.

| Button | Assume | Default move |
|---|---|---|
| Someone's on it | free in about 10 min | bring easy work forward, slide the blocked lift back |
| There's a queue | about 20 min | swap to the closest free lift |
| Broken | gone today | swap and remember for today |

- The best move applies immediately. The list animates into its new order. Undo and "Other ways" sit underneath.
- When the station should be free, ask once: "Bench free?" Yes puts it next. No pushes it back by the same estimate.
- Target: two taps, under three seconds.

Cases that must work:

1. Halfway through: finished sets stay logged, only the remaining sets move.
2. Marking a station busy moves every exercise that needs it.
3. An exercise can need several stations. It is blocked if any of them is unavailable.
4. Superset with one half blocked: move the pair together. If the wait is over 10 min, split it.
5. The blocked lift is the last one: offer a swap or finish.
6. No plan: the lift leaves the next picks and returns when free.
7. Everything blocked: offer a wait, never an empty list.
8. A swap with no history leaves weight blank. Never guess a load.

## Live gym

- Each gym has a station list with a **count** per station. One friend benching does not mean the bench is full.
- Free = count, minus members logging there, minus manual reports.
- A manual "taken" covers people without the app. It expires after its estimate.
- A member's time to free = sets left x (set time + rest).
- **Next in line:** join a queue and get a nudge when it is your turn. If two people claim one station, the server decides and the second becomes next in line.
- **Work in:** two people share one station and alternate sets. Logging a set passes the turn. Each phone shows whose turn it is and which plates to change between the two loads. Either person can leave at any time.
- If I am the only user in my gym, manual reports still make Taken fully useful.
- Simulated members are always labelled as simulated.

## Notes

A note such as "left shoulder thoda tight hai" is read by Prism. It returns which movement patterns to avoid today. Reroutes and next picks leave those out. Show a small removable tag that says why. This is a preference filter, not medical advice. If the note describes sharp pain, show one fixed line: "Sharp pain: stop that lift and get it checked."

## Tub check

- Pick a photo with PhotosPicker. Keep a camera path for a real device.
- Draw a box on the photo around each value that was read. Any value under 0.8 confidence, or missing, asks me to confirm or type it.
- I type the price.
- Code calculates protein percentage, scoops, cost per 25 g of protein, scoops needed to cover my gap (target 1.6 g per kg of body weight), and days the tub lasts.
- Flag added glycine, taurine or creatine, and blends without amounts.
- If I have no gap, say I do not need a tub. Never claim a photo can prove a tub is genuine.

## Design bar

The app is an object, not a logger with a theme. The bar is Teenage Engineering and Yeezy, not other gym apps. A designer should stop at one screenshot.

- One-handed, sweaty, mid-set. Primary actions in the bottom third. Targets of 52 pt or more in the logger.
- Numbers are the biggest thing on screen. Changing digits never shift their neighbours.
- The whole session is visible on the Workout screen. **The reroute is the signature moment:** every lift keeps its identity through the move and lands with weight.
- **No hue.** Black, white and neutral greys only. Plates are told apart by size and number, station status by tone, shape and a word.
- Everything visible is true. Every mark carries real data or does a job.
- A custom control is welcome when it is better to use than the native one. It still supports VoiceOver, Dynamic Type and Reduce Motion, in light and dark.
- Haptics on set done, reroute settle and "your turn". Short sounds that never stop my music and respect the silent switch.
- Avoid cards in a stack, progress rings, pills, gradients, glows, sparkles, emoji, dashboard tiles, long explanations, anything that looks generated.
- Copy is lower case, short and plain. Say "bench", not "equipment". No em dashes.

Screens: Home, Workout, Gym, Tub, History.
