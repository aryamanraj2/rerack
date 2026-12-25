# Rules for every builder

Read this whole file, then your own brief, then the files your brief lists. Only then start.

You are one builder on ReRack, an iPhone gym logger for the Sarvam AI Year-End Hackathon. An orchestrator wrote your brief and will check your work by reading every line and running it. You have no memory of earlier talks, so everything you need is in the repo. If something is missing, say so in your report. Do not invent it.

## Read first

1. `docs/PRODUCT.md`: what the app does and how it must feel.
2. `docs/CONTRACTS.md`: types, function signatures, data models, server routes.
3. `docs/DECISIONS.md`: small choices already made. Do not reopen them.

## Where you work

- You work in your own git worktree. Your brief gives its path. Never touch files outside it.
- Touch only the files under "You may touch". If you believe another file must change, stop that part and put it in the report.
- Files marked **contract** are read only: `docs/CONTRACTS.md`, `data/enums.json`, `data/config.json`, and in `Packages/SessionCore/Sources/SessionCore`: `Enums.swift`, `Session.swift`, `Gym.swift`, `Config.swift`.
- **Git is read only for you.** `git status`, `git diff` and `git log` are fine. Never commit, push, branch, merge, rebase, stash, reset, restore or open a pull request. Leave your work uncommitted. The orchestrator commits it.
- Never delete or overwrite something you did not create without looking at it first.

## Simulators and builds

- Use only the simulator named in your brief. Create it if it does not exist. Do not use, erase or shut down any other simulator.
- Always pass `-derivedDataPath .derived`. It is ignored by git.
- Put screenshots in `shots/`. It is ignored by git.
- Machine: macOS 27, Xcode 27.3, Swift 6.4, iOS 27.3 simulators. The app's deployment target is iOS 18.0, so anything newer needs `if #available` and a fallback that looks right.
- Your training may not know these versions. Trust the installed SDK and compiler over memory.

## Secrets

- The Sarvam key lives in `.env` in the main repo folder, as `SARVAM_API_KEY`. Never print it, log it, copy it, put it in a file, or put it in your report.
- Never search the machine for keys. If it is missing, write "key missing" in the report and carry on with everything else.
- Every Sarvam call costs money from a small balance. Use recorded responses in tests. Make real calls only where the brief says so. If the API answers `402`, stop calling at once and report it.

## Code

- Swift 6 language mode, no data-race warnings, no other warnings. SwiftUI, SwiftData, Observation. No third-party Swift packages.
- Boring and small wins. No protocol with one implementation, no wrapper around one call, no settings for things that never change, no dead code, no commented-out code, no TODOs.
- Reuse what is there. Search before writing a helper.
- Comments only where the reason is not obvious from the code. One line.
- Errors are handled or shown. Never `try!`, never `fatalError` on something a user can reach, never an empty `catch`.
- Never fake a result, stub a feature quietly or weaken a test to make it pass. If something does not work, the report says so. That is fine. Hiding it is not.

## Words

- App copy is short and plain. "Bench", not "equipment". Sentence case.
- No em dashes anywhere: app, docs, comments. No emoji.
- Any simulated gym member is labelled "Simulated" wherever the name appears.

## Checking your own work

Before you write the report:

1. Run every command under "Acceptance checks" and read the output.
2. For UI, take the screenshots, open each one and look at it properly. Check clipped text, bad contrast, wrong spacing, and light and dark. Fix what you see, then take them again.
3. Read your whole diff once as if someone else wrote it. Remove anything the brief did not ask for.

## Report

Finish with exactly this, as plain text, so it can be pasted back:

```
REPORT <brief id>
STATUS: done | partly done | blocked

WHAT I BUILT
- one line per piece

FILES
- path: new or changed, and why

CHECKS
- command: result, with real numbers (tests passed, warnings, times)
- screenshots: full paths, and what each one shows

NOT DONE OR NOT WORKING
- plainly. Write "none" only if that is true

CONTRACT PROBLEMS
- anything in docs/CONTRACTS.md that was wrong, unclear or missing. "none" if none

CHOICES I MADE
- anything the brief left open and what you picked

QUESTIONS
- only what blocks the next step
```
