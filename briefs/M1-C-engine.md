# M1-C: reroute engine

**Worktree:** `/Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-c`
**Simulator:** none. `swift test` runs on the Mac.

## Goal

The pure Swift engine that rearranges a workout when a station is taken. This is the heart of ReRack. It decides what every reroute looks like when Prism is slow or off, and it makes the options Prism picks from. It must be right, instant and boring.

## You may touch

- `Packages/SessionCore/Sources/SessionCore/Engine.swift` (new, split into `Engine+*.swift` if it passes 300 lines)
- `Packages/SessionCore/Sources/SessionCore/GymView.swift` (add to it, keep what is there)
- `Packages/SessionCore/Tests/SessionCoreTests/Engine*.swift`

Another builder is working in the same package on `Plates.swift`, `Targets.swift`, `Picks.swift` and `Tub.swift`. Do not create those.

Signatures are in `docs/CONTRACTS.md` section 3. Match them exactly. All numbers come from `Config`. No number from `config.json` is written in code.

If `reference/engine.js` exists, read it for ideas about ordering and wording. Ignore its `diagnose` and `fix` code. Where it and this brief differ, this brief wins.

## Skills

| Stage | Use | Take from it |
|---|---|---|
| Everything here | `superpowers:test-driven-development` | this brief is ideal for it: the two worked examples first, then the fuzz test, then one rule at a time |
| Writing the Swift | `axiom:axiom-swift`, `skills/swift-modern.md` | value types, `switch` expressions, clear names |
| Tests | `axiom:axiom-testing`, `skills/swift-testing.md` | parameterised tests with `arguments:`, for the three reasons |
| A fuzz failure | `superpowers:systematic-debugging` | shrink the failing seed by hand to the smallest session, make that a named test, then fix the cause |
| The timing check | `axiom:axiom-performance`, `skills/swift-performance.md` | needless copies of `Session` inside loops |

**Audits when done:** `axiom:testing-auditor`, `axiom:swift-performance-analyzer`, `axiom:swift-simplifier`.

**This brief wins over the skills on:** public signatures, which are fixed by the contract, and plain readable code over clever speed. The engine handles about ten blocks.

**For the final reviewer:** ask it to find a session where a logged set is lost or changed, or where a lift starts on a busy station. Give it the invariants in test 17.

## Words used below

- **Unit:** one block, or all neighbouring blocks that share a `supersetId`. Units are never broken up except by the split move.
- **Undone unit:** has at least one unlogged set.
- **Affected:** an undone unit where any exercise needs the taken station.
- **Blocked lift:** the first affected block, in session order.
- **Fatigue overlap** of exercise `a` on `b`: give the main muscle weight 1 and each `alsoWorks` muscle 0.5, add up the products over shared muscles, cap at 1. Bench Press and Dumbbell Lateral Raise: 0.5 x 1 = 0.5.

## GymView

`init(state:me:now:)`, for each station in the state:

- broken: `.gone`.
- I am using it, I am in a work-in on it, or it is held for me: `.free`.
- Otherwise take `free`, minus 1 if it is held for someone else. If that is above 0: `.free`.
- Otherwise `.busy(until:)` with the hold's end if it is held for someone else and later, else `freeAt`. If the time is missing use now + `occupiedMinutes`. If it is already past use now + 1 minute, because that person is running over.

`marking(_:_:now:config:)` returns a copy with one station changed:

- `occupied`: a live `.busy(until:)` that is still in the future is better than our guess, so keep it. Otherwise now + `occupiedMinutes`.
- `queue`: the later of now + `queueMinutes` and any live time.
- `broken`: `.gone`.

## Timeline

Walk undone units in order from `now`. Done units have no slot.

- A set takes `compoundSetMinutes` or `isolationSetMinutes` by `pattern.isCompound`. A warm-up set always takes `isolationSetMinutes`. These times include rest.
- Each block adds `setupMinutes`, except when the first undone unit already has a logged set. That unit is in progress, so its blocks add none.
- A superset's blocks share one start and one end. Its length is the sum.
- A unit starts at the later of the cursor and the time its stations are free (`planned: true`). The gap is `waitMinutes`. A `.gone` station causes no wait here.

`finishAt` is the last end, or `now` when nothing is left.

Worked example, use it as a test. Push from `data/seed.json`, nothing logged, all free, now = 0. Bench 0 to 13.5, incline to 24.0, seated press to 34.5, fly to 41.7, lateral raise to 50.8, pushdown to 58.0.

## Ordering (the scheduler)

One function used by every move. Input: units in session order, a `GymView`, now. Output: the new order.

Loop until no undone unit is left, with a cursor that starts at now:

1. Take the first waiting unit in session order. If its stations are free, or will be within `setupMinutes` of the cursor, place it.
2. Otherwise pick a filler: a waiting unit whose stations are free at the cursor. Choose the lowest overlap with the unit from step 1. A tie goes to session order. For a superset use the highest overlap among its pairs of blocks. Place it.
3. If there is no filler, place the waiting unit that frees up first. It will have a wait.
4. Move the cursor to that unit's end.

A unit with a `.gone` station is never placed. Remove its unlogged sets and add its name to `dropped`.

Done blocks keep their position at the top in their old order. Blocks keep their ids.

Worked example, use it as a test. The same Push, bench marked `occupied` at 0, so free at 10. Lateral raise and pushdown tie at overlap 0.5, so lateral raise comes first and ends at 9.1. Bench is 0.9 minutes away, which is under one setup, so it goes next. Order: lateral raise, bench (starts at 10.0, wait 0.9), incline, seated press, fly, pushdown. Finish 58.9.

## Making a move

Every move goes through the same three steps, in this order:

1. **Avoid.** Remove unlogged sets of any block whose pattern has an active avoid tag. Add the name to `dropped`. A block left with no sets is removed. A block with logged sets stays with those.
2. **Order** with the scheduler. A wait keeps the old order instead, but still drops the unlogged sets of any lift whose station is `.gone`, and names it in `dropped`. A finish has nothing left to order.
3. **Trim.** If there is a time limit and the finish is later than `startedAt` + limit, go from the end and remove the unlogged sets of isolation blocks until it fits. Never touch compound blocks or logged sets. Add each name to `dropped`. If it still does not fit, leave it.

`gym` is passed in unmarked. `moves` calls `marking` itself.

### The moves

- **shuffle.** The scheduler's order. Offered when the reason is not `broken` and at least one undone unit can start within `setupMinutes`. Title "Do {first lift} first". If the order did not change, because the station will be free by the time we get there, the title is "Keep the order".
- **swap.** Replace the blocked lift with another exercise, then order. Candidates come from `catalog`: same muscle, not already in the session, no avoid tag on its pattern, and `availability(planned: false)` is `.free` in the marked view. Rank by same pattern first, then lifts with a known weight in `lastKg`, then more shared `alsoWorks`, then the same `load`, then id. Up to three.
  - No logged sets: replace the exercise in the same block, keeping the block id.
  - Some logged sets: the old block keeps only its logged sets. A new block with the unlogged ones goes right after it. Warm-up sets are not copied.
  - `targetKg` is `lastKg[id]`, or nil. Never a guess, never the old lift's weight. Target reps stay. `restSeconds` comes from the config by the new pattern. `swappedFrom` is the old exercise.
  - In a superset, the new lift takes the old one's place and keeps the `supersetId`.
  - With `broken`, every other affected block is swapped too, each with its own best candidate that is not used yet. If there is none, its unlogged sets go to `dropped`.
  - Title "Swap to {name}".
- **wait.** Order stays the same. Offered when the blocked lift's unit is the first undone one and the wait is at most `occupiedMinutes`. Also always offered, at any length, when no undone unit can start within `setupMinutes`; then put the unit that frees up first at the front. Never when the station is gone. Title "Wait about {n} min", rounded up.
- **split.** Only when the blocked lift is in a superset, another block in it is not affected, the reason is not `broken`, and the wait is over `workInMaxWaitMinutes`. Remove the `supersetId` from both, then order. Title "Split the superset".
- **skip.** Only for `broken`, and only when other work is left. Remove unlogged sets of every affected block, then order. Title "Skip {lift} today".
- **finish.** Only when the affected unit is the last undone one, or when nothing else on this list is possible. Remove all unlogged sets. Title "Finish here".

### Ranking

| Reason | Order |
|---|---|
| occupied | shuffle, wait, best swap, split, finish, other swaps |
| occupied, and it is the last lift | best swap, wait, finish, other swaps |
| queue | split, best swap, shuffle, wait, finish, other swaps |
| broken | best swap, skip, finish, other swaps |

Then cut to `prism.maxMoves`. The list is never empty. If no block is affected at all, return one shuffle with the title "Keep the order".

### The `when` text

One or two short sentences that let someone who sees only this text choose. Prism reads it. Whole minutes, whole percents. No clock times, because the engine has no time zone. Shapes:

- shuffle: "Do Dumbbell Lateral Raise now and Bench Press in about 10 minutes. Finishes 1 minute later than planned. Bench Press loses about 2% to fatigue."
- swap: "Do Smith Bench Press now instead of Bench Press. Same muscle, same movement. Finishes on time." Or "Same muscle, different movement." Add "Never done before." when it is not in `lastKg`.
- wait: "Stand and wait about 10 minutes for Bench. Finishes 10 minutes later than planned."
- Add "Drops Cable Fly." when `dropped` is not empty.

"Planned" is the finish of the untouched session with the view before marking. Fatigue on a lift is `perSet` x overlap for every set placed before it in this move that was after it in the old order, capped at `cap`. Leave the sentence out under 1%. Fatigue never changes a target weight.

## `stationFreed`

The first undone unit that needs the station goes to the front of the undone work. If the first undone unit is in progress (has a logged set and is not itself that unit), it goes right after it. Nothing else changes. If nothing needs the station, return the session as it was.

## `undo`

Returns `before`, plus anything logged since. For every set logged in `current`: if a set with that id is in `before`, copy `logged` onto it. If its block is not in `before`, put that block, with only its logged sets, in front of the first undone block. With nothing logged since, the result equals `before` exactly.

## Tests

Swift Testing. Reuse `load(_:_:)` and `repoRoot` from `ContractTests.swift`. Build sessions from `data/seed.json` with one small helper. One test per line here, named so a failure explains itself:

1. Both worked examples, to 0.01 minutes.
2. Halfway: bench with 2 of 4 sets logged, occupied. The logged sets are identical, 2 are left, same block id.
3. Halfway, broken, swapped: the old block has exactly 2 logged sets, the new one has 2 unlogged.
4. Two lifts need the station: both move. Broken: both are swapped, to different lifts.
5. A lift that needs dumbbells and an adjustable bench is blocked when either is taken.
6. Superset, occupied: the pair stays together. Queue: split comes first. Broken: only the blocked half changes and the pair stays a pair.
7. Last lift: a swap or finish is offered for each reason.
8. Everything blocked: `wait` is offered and the list is not empty. Everything broken with an empty catalog: `finish`.
9. A swap with no history has nil weight. A swap with history has that weight.
10. Avoid tags: nothing with that pattern is swapped in or left as unlogged work, and it is named in `dropped`.
11. Time limit: isolation goes first, from the end, and the names are in `dropped`. Compound work and logged sets stay.
12. `stationFreed` from the front, and behind a lift in progress.
13. Undo with nothing logged equals the old session exactly. Undo after logging a set on a swapped-in lift keeps that set.
14. A live free time of 4 minutes beats the 10 minute guess for `occupied`.
15. `GymView(state:)`: count of 2 with one user is free. My own use is free to me. Held for me, and held for someone else. A past `freeAt`.
16. The station is taken but only needed in 30 minutes: "Keep the order" and the same order.
17. **Fuzz.** 2,000 random sessions with a seeded generator, so failures repeat. Print the seed on failure. Random blocks, logged sets, supersets, avoid tags, limits, gym views and all three reasons. For every move returned: every logged set is still there and unchanged; no slot in its timeline starts before all its stations are free; no unlogged work has an avoided pattern or a `.gone` station; set ids are unique; move ids are unique; the list has 1 to 4 moves; calling it twice gives the same ids and order.

Write the fuzz test early. It will find more than the others.

## Acceptance checks

1. `cd Packages/SessionCore && swift build 2>&1 | grep -c warning` gives 0.
2. `swift test`: all pass. Give the count and the time. The fuzz test must finish in under 20 seconds.
3. A timing test: `moves` for all three reasons on the Push session with the full catalog. Give the median. It should be well under 5 ms.
4. In your report, paste the titles and `when` texts for Push with bench taken, for all three reasons. The orchestrator will read them as a gym-goer would.

## Out of scope

UI, SwiftData, the server, Prism calls, plates, next picks, tub maths.
