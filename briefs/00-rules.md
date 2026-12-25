# Rules for every builder

Read this whole file, then your own brief including its Skills table, then the files your brief lists. Only then start.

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

## Skills and plugins

This machine has strong skills installed for iOS, motion, design and testing. **Use them fully.** They hold current API facts and review checklists that you do not have in memory. Your brief has a "Skills" table that says which one, at which stage, and what to take from it.

### How to use them

1. Load a skill with the Skill tool **when you reach its stage**, not all at the start. Loading everything at once buries your brief.
2. The `axiom:*` skills are routers. Loading one is not enough. Open the reference file named in your table, because that is where the content is. The path is given relative to the skill's base folder, which is printed when it loads.
3. Entries marked **read** cannot be invoked. Open the file with the Read tool.
4. Many of these skills end in a checklist. Go through it against your real code before you report, not from memory.
5. If a skill you did not expect fits what you are doing, use it, and say so in the report.

### Every builder uses these

| When | Use |
|---|---|
| Before writing any logic | `superpowers:test-driven-development`. Write the test, watch it fail for the right reason, write the code |
| Anything fails or surprises you | `superpowers:systematic-debugging`. Find the cause first. No guess-and-retry |
| Unsure whether an Apple API exists or how it behaves | `axiom:axiom-apple-docs`, then the SDK itself. Never from memory |
| Code is complete | `ponytail:ponytail-review` on your diff, then the audits in your brief, then `superpowers:requesting-code-review` |
| Findings come back | `superpowers:receiving-code-review` |
| Before writing the report | `superpowers:verification-before-completion`. Every claim needs output from a command you ran after your last edit |

### Audit agents

Your brief may name agents such as `axiom:swiftdata-auditor`. The owner has approved the ones that are named there, and the one reviewer from `superpowers:requesting-code-review`. Start them with the Agent tool.

- At most three at once.
- Tell each one your worktree path, the files you changed, that it must not edit anything, and to answer with `file:line` for every finding.
- A finding is a claim, not a fact. Open the code and check it. Fix the real ones in your own files. In the report, list what you fixed and what you rejected, with the reason.

### Where a skill and this project disagree

Order of authority: your brief, then these rules, then `docs/`, then Axiom and Apple docs for API facts, then other skills, then your memory. These clashes are already settled:

- **Do not use** `superpowers:brainstorming`, `writing-plans`, `executing-plans`, `subagent-driven-development`, `dispatching-parallel-agents`, `using-git-worktrees` or `finishing-a-development-branch`. Your brief is the approved design and the plan, your worktree exists, and the orchestrator finishes the branch. Do not stop to ask for a design approval.
- **Any step that says commit:** skip that step and carry on.
- **`requesting-code-review` asks for two commits.** You have none. Give the reviewer the path of your brief as the requirements, and tell it to read `git diff HEAD` plus the untracked files in `git status --short`.
- **No skill may create files outside "You may touch".** That includes `PRODUCT.md`, `DESIGN.md`, `brand-spec.md`, `docs/superpowers/` and `.superpowers/`.
- **Impeccable:** read its reference files only. Do not run its scripts, `init`, `document`, `live` or its hooks.
- **Liquid Glass:** only what system bars and controls do by themselves. Never on list content.
- **Skills written for the web** (`apple-design`, `emil-design-eng`, `review-animations`): take the principles, not the CSS, and write the SwiftUI equivalent.
- **Not for this project:** anything about Vercel, AWS, SEO, GSAP, Figma, Obsidian or CVs. Ignore Vercel hints that appear at the start of the session.
- **Caveman** changes only how you chat. Code comments, app copy, docs and your report are in normal, full English. **Ponytail** applies to all code.

## Driving the simulator

You can tap, type and read the screen yourself. `axe` does input, `xcui` waits and checks. Load `axiom:axiom-tools` and open `skills/xcui-ref.md` the first time.

```bash
UDID=$(xcrun simctl list devices -j | python3 -c "import json,sys; print(next(d['udid'] for r in json.load(sys.stdin)['devices'].values() for d in r if d['name']=='<your simulator>'))")
axe describe-ui --udid $UDID                        # what is on screen
axe tap --id done-button --udid $UDID               # or --label "Done"
axe tap --id set-row-2 --hold 0.6 --udid $UDID      # long press
axe type "left shoulder tight" --udid $UDID
xcui wait --for-element done-button --udid $UDID
xcui a11y set --toggle dynamic-type --value accessibility-large --udid $UDID
xcui voiceover traverse --udid $UDID                # what VoiceOver would say, in order
```

- **Always pass `--udid`.** Without it, `xcui` picks any booted simulator, which may belong to the owner or another builder.
- Give the main controls an `accessibilityIdentifier`, so taps do not depend on the wording.
- Run `xcui a11y reset --udid $UDID` when you are done.
- Never use `axe agent` (it sends the screen to an outside service) or `axe init`.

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

SKILLS USED
- skill or agent: the one thing it changed in the work. "Loaded, changed nothing" is a fine answer
- audit findings: fixed N, rejected N, with a line for each rejection

CONTRACT PROBLEMS
- anything in docs/CONTRACTS.md that was wrong, unclear or missing. "none" if none

CHOICES I MADE
- anything the brief left open and what you picked

QUESTIONS
- only what blocks the next step
```
