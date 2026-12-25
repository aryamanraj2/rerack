# M1-D: plates, targets, next picks, tub maths

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-d`
**Simulator:** none. `swift test` runs on the Mac.

## Goal

Four small, pure files in SessionCore that the logger and the Tub screen need. Each is a few functions. Correct edge cases matter more than anything clever.

## You may touch

- `Packages/SessionCore/Sources/SessionCore/Plates.swift`, `Targets.swift`, `Picks.swift`, `Tub.swift`
- `Packages/SessionCore/Tests/SessionCoreTests/PlatesTests.swift`, `TargetsTests.swift`, `PicksTests.swift`, `TubTests.swift`

Another builder is writing `Engine.swift` and adding to `GymView.swift` in the same package. Do not touch those. `Availability`, `GymView.stations` and `availability(of:planned:)` already exist and are all you need.

Signatures are in `docs/CONTRACTS.md` section 3. Match them exactly. Numbers come from `Config` or from the generated `Load` properties. If `reference/engine.js` exists, read its plates and tub maths for ideas. This brief wins where they differ.

## Skills

| Stage | Use | Take from it |
|---|---|---|
| Everything here | `superpowers:test-driven-development` | each worked example is a test before it is code |
| Writing the Swift | `axiom:axiom-swift`, `skills/swift-modern.md` | value types, no floating point where whole numbers will do |
| Tests | `axiom:axiom-testing`, `skills/swift-testing.md` | parameterised tests with `arguments:`, for the plate and rounding tables |
| A wrong number | `superpowers:systematic-debugging` | work it out on paper first. If the brief's example is wrong, say so |

**Audits when done:** `axiom:testing-auditor`, `axiom:swift-simplifier`.

**This brief wins over the skills on:** public signatures and the numbers in the examples.

**For the final reviewer:** ask it to check the plate search and the tub maths by hand on three cases that are not in this brief.

## Plates

Work in whole quarter-kilos (`Int`) inside, so floating point never decides anything. Plates are per side and there are plenty of each.

- `perSide(total:barKg:plates:)`: heaviest first. Nil when the total is below the bar or cannot be made. The bar alone gives `[]`.
- `change(on:to:barKg:plates:)`: the fewest plates touched to get from the plates now on one side to the new total. Look at every subset of the current plates as the ones to take off, and fill the rest greedily with plates to put on. Pick the lowest count of plates moved, then the lowest kilos moved. A side has at most about 10 plates, so trying every subset is fine. Nil when the total cannot be made. No change gives empty `add` and `remove`.
  - `[20]` to 65 on a 20 bar: add 2.5. This is the "add 2.5 each side" line.
  - `[25, 5]` to 100: add 10. Do not rebuild it as 25 + 15.
  - `[25, 5]` to 70: remove 5.
  - `[25]` to 60: remove 25, add 20.
- `round(_:load:)`: the bar plus the closest multiple of `stepKg`, never below the bar. With no bar, the closest multiple, never below 0. A tie goes down. A step of 0 returns the number unchanged. Note that `stepKg` for a barbell is the total step, 2.5, which is 1.25 a side.

## Targets

- `afterLogging(_:in:config:)`: find the logged set. If it is a normal set with a weight, and the reps are `targetMiss.reps` or more under its target, the next unlogged **normal** set of the block gets `Plates.round(logged kg x (1 - drop), load:)`. Only that one set changes. If rounding gives the same weight, leave it. Warm-up, drop and failure sets never trigger it and are never changed by it. A weight of nil changes nothing. Return the block unchanged in every other case.
  - 80 kg barbell, target 8, got 6: next is 75 (76 rounds to 75).
  - Got 7: no change.
  - 20 kg dumbbells: 19 rounds to 20, no change.
  - 50 kg stack: 47.5 is a tie, so 45.
- `isRecord(kg:reps:history:)`: true when `history` is not empty and no entry has both weight and reps at or above this set. Nil weight counts as 0. Zero reps is never a record.
- `prefill(count:reps:lastTime:)`: `count` normal sets. Set `i` copies weight and reps from `lastTime[i]`, or from its last entry when there are fewer. With no last time: the given reps and a nil weight.

## Next picks

For a workout with no plan. Return up to three, best first.

Candidates: everything in `catalog` that is not in the session, has no avoid tag on its pattern, and is `.free` with `planned: false`. A busy lift comes back by itself once its station is free, because this is worked out again each time.

The score is the sum of:

- **Usually next, up to 3.** Take the last exercise in the session with a logged set. Among past workouts that contain it, the share where the candidate came right after it, times 3. When nothing is logged yet, the share of workouts that started with the candidate.
- **Still missing, up to 2.** Among past workouts that share at least one exercise with this session, the share that trained the candidate's main muscle, times 2, only if that muscle is not the main muscle of anything in the session yet. The muscle of a past exercise id comes from `catalog`. Skip ids that are not there.
- **Familiar, up to 1.** Times done in all history, capped at 5, divided by 5.
- **No history at all:** 1 when the candidate's main muscle is in the `alsoWorks` of something in the session and is not yet a main muscle there. For an empty session, 1 for compound lifts.

Ties go to catalog order. After picking one, skip later candidates with the same muscle and pattern, so three picks never look alike. If that leaves fewer than three, fill up from the skipped ones.

`why` comes from the largest part: "Usually next", "No {muscle name, lower case} yet", "You do this often", or "Free now" when every part is 0.

## Tub

`verdict` returns nil when net weight, serving size, protein, price or body weight is not above 0, or when protein is more than the serving size.

- `proteinPercent` = protein / serving x 100.
- `scoops` = net / serving.
- `costPer25g` = price / (scoops x protein) x 25.
- `gapGrams` = max(0, `proteinGPerKg` x body weight - daily protein).
- `needsTub` = gap above 0. Then `scoopsPerDay` = gap / protein, and `daysItLasts` = scoops / scoopsPerDay. Both nil when there is no gap.
- Round nothing. The screen formats.

`flags`, from `ingredients`, ignoring case, matching whole words:

- "Glycine added", "Taurine added", "Creatine added". L-glycine and creatine monohydrate count. "Glycinate" does not.
- "Blend without amounts" when the text has "blend", "matrix" or "complex" and `aminoAmountsListed` is false. "Vitamin B complex" alone does not count.

Known example, use it as a test: 1000 g tub, 33 g serving, 24 g protein, Rs 2,400, 70 kg, eating 90 g a day. 72.7%, 30.3 scoops, Rs 82.5 per 25 g, gap 22 g, 0.917 scoops a day, 33.1 days.

## Tests

Swift Testing. Reuse `load(_:_:)` and `repoRoot` from `ContractTests.swift`. Every example and rule above is a test. Also:

- Plates: for every total from 20 to 220 in steps of 2.5, `perSide` adds back up to the total. For 500 random pairs with a seeded generator, `result` adds up to the target, equals current minus `remove` plus `add`, and never moves more plates than clearing the bar and loading fresh would.
- Picks: never returns an avoided, busy, missing or already done lift. Works with an empty session and an empty history. Is the same on every call.
- Tub: each flag on and off, and every nil case.

## Acceptance checks

1. `cd Packages/SessionCore && swift build 2>&1 | grep -c warning` gives 0.
2. `swift test`: all pass. Give the count and the time.
3. Paste the three picks and their `why` for: an empty session with no history; and a session with only Bench Press logged, where history is 5 past workouts you made up. Say what the history was.

## Out of scope

UI, SwiftData, the reroute engine, calling Sarvam, any claim about whether a tub is genuine.
