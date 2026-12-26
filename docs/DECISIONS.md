# Decisions

One line each. Newest at the bottom.

- Tabs are Home, Gym, Tub and History. Workout is a full-screen cover opened from Home, so the live session never competes with a tab bar.
- `data/enums.json` is the only list of muscles, patterns, stations and loads. `scripts/gen_enums.py` writes the Swift enums from it.
- `data/config.json` holds every tuning number. The app and the server read the same file.
- Compound or isolation comes from the movement pattern, so 105B does not have to tag it.
- Wire format is snake_case JSON with times as Unix seconds. Apple's ISO 8601 decoder rejects fractional seconds, so we avoid it.
- The live workout is one `Session` value saved whole after every change. Undo keeps the old value. History rows are written when the workout ends.
- A half-done lift that slides back stays one block and carries its finished sets with it, so it keeps its identity in the animation.
- A half-done lift that is swapped becomes two blocks: the finished sets stay under the old name, the rest go to the new lift.
- Rotation has no saved pointer. Next is the routine after the last finished one.
- A manual report marks every unit that looks free as taken, because "taken" means none was free for me.
- The nudge for next in line is a 60 second hold in the shared state, not a separate message.
- Fatigue ranks the moves. It does not change target weights.
- A miss drops the next set to the closest weight the kit allows near 95%. If that is the same weight, it stays.
- A station that is not in the gym's list is never suggested, but planned lifts on it are treated as free.
- Remaining planned work that matches an avoid tag is left out of a reroute and named in `dropped`.
- `exercises.json` is hand tagged and marked as a placeholder until the 105B script replaces it.
- Builders do not use git beyond reading. The orchestrator commits, opens the PR and merges.
- Reps are prefilled from last time, like the weight. The routine's reps are used only when there is no history. The number on screen is the target for the miss rule.
- A wait shorter than one setup (1.5 min) is not worth another lift, so the engine stops bringing work forward at that point.
- A set is a PR when no earlier normal set of that lift had both the same or more weight and the same or more reps. The first ever session shows none.
- Builders use the installed iOS, motion, design and process skills by stage. Each brief names them and says where the brief wins.
- The app has no hue at all, by the owner's choice. This replaces the real plate colours: plates are told apart by size and number.
- Copy is lower case everywhere, exercise names included.
- The Workout screen is chosen from two built directions, machine and dust. The app shell's stock screens are placeholders.
- Shaders need Apple's Metal Toolchain, a separate Xcode download: `xcodebuild -downloadComponent MetalToolchain`. The README has to say so.
- `LM_SKIP_METADATA_EXTRACTION` is on to keep the build free of warnings. It has to go if App Intents are added, such as buttons on a Live Activity.
- Pictures in `reference/ui/` belong to other people. They stay out of git.
- Machine is the direction. Both were too brutalist for the owner, so it gets lighter, thinner and calmer before anything else is built on it.
- Dust is not a direction any more, but its parts stay: the reroute in grains, the receipt, and one grain for one kilo.
- `ui-backup` keeps both first directions as they were. Nobody commits to it.
- Every brief gets a new builder chat. Only fixes and the next stage of the same brief stay in the old one.
