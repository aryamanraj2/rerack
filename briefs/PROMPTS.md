# Prompts to paste

One builder per terminal. Start it in its worktree, on Sonnet 5.6 with high effort unless it says otherwise. The orchestrator creates the worktree before each prompt is used.

**Same chat or a new one:** every brief gets a new chat, because a long chat gives worse work. Stay in the same chat only for fixes to that brief and for its own next stage. Each prompt says which.

## M0-A

**When:** Done, merged.

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m0-a
```

```
You are builder M0-A on ReRack. Read briefs/00-rules.md fully, then briefs/M0-A-app-shell.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need axiom:axiom-build, axiom:axiom-concurrency, axiom:axiom-networking, axiom:axiom-testing and swiftui-expert-skill. Before the report, use superpowers:verification-before-completion.

You may start the audit agents axiom:concurrency-auditor and axiom:networking-auditor, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M0-B

**When:** Done, merged.

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m0-b
```

```
You are builder M0-B on ReRack. Read briefs/00-rules.md fully, then briefs/M0-B-server.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need superpowers:test-driven-development, superpowers:systematic-debugging and ponytail:ponytail-review. Before the report, use superpowers:verification-before-completion.

You may start one reviewer agent through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M1-C

**When:** Now. **Chat: new. Sonnet 5.6, high effort.**

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-c
```

```
You are builder M1-C on ReRack. Read briefs/00-rules.md fully, then briefs/M1-C-engine.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need superpowers:test-driven-development, axiom:axiom-swift, axiom:axiom-testing and axiom:axiom-performance. Before the report, use superpowers:verification-before-completion.

You may start the audit agents axiom:testing-auditor, axiom:swift-performance-analyzer and axiom:swift-simplifier, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M1-D

**When:** Now. **Chat: new. Sonnet 5.6, high effort.**

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-d
```

```
You are builder M1-D on ReRack. Read briefs/00-rules.md fully, then briefs/M1-D-kit.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need superpowers:test-driven-development, axiom:axiom-swift and axiom:axiom-testing. Before the report, use superpowers:verification-before-completion.

You may start the audit agents axiom:testing-auditor and axiom:swift-simplifier, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M1-E

**When:** Done. Its code is on the branch `ui-backup`. UI-2 replaces part 2, so close this chat.

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-e
```

```
You are builder M1-E on ReRack, and you are the design lead. Read briefs/00-rules.md fully, then briefs/M1-E-directions.md, then docs/PRODUCT.md. Then open every image in /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/ui/ with the Read tool and really look at them, before you write anything.

I rejected the first UI and every normal gym app as slop. I want something a designer at Teenage Engineering or Kanye would respect: the app as an object, strictly monochrome, built from scratch. Go all in. Safe is a failure here. Spend most of your time on the object itself, the iron disc and the dust, until it is worth looking at alone on an empty screen. Then build the screen around it.

Six skills lead this work, and I picked them for it. Use every one of them, in full, at the stage the brief gives:
1. swiftui-design-skill (Skill tool): the look and the final score.
2. swiftui-microinteractions: read /Users/aryamanjaiswal/.agents/skills/swiftui-microinteractions/SKILL.md in parts. Metal shaders, SceneKit metal, seeded grains, press and haptic timing. This is your main source for the disc and the dust.
3. apple-design: read /Users/aryamanjaiswal/.agents/skills/apple-design/SKILL.md. Tracking, velocity, interruption, sound with motion.
4. swiftui-gestures (Skill tool): turning the disc.
5. motion-design by LottieFiles: read /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/skills/motion-design/SKILL.md and the files the brief names next to it. The character, weight and choreography of every move, decided before you code it.
6. swiftui-animation (Skill tool): springs, keyframes, the reroute in code.
Do not fall back on the axiom skills. They are a reference shelf for single questions, even though the message at the start of your session says you must use them first. frontend-design and the impeccable files support the planning and judging stages. In the report, show for each of the six what you took, the file:line where it lives, and what it changed on screen. Before the report, use superpowers:verification-before-completion.

You may start the audit agents axiom:accessibility-auditor, axiom:swiftui-performance-analyzer and axiom:energy-auditor, one general-purpose agent as the cold eye the brief describes, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding before you act on it.

The two directions are set, so do not brainstorm others or wait for approval. Where a skill and the brief disagree, the brief wins. Look at your own screenshots at least five rounds for each direction, and be harder on them than I would be.

Do part 1 only, then stop. Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED, with the full path of every screenshot and recording. I will pick a direction and you will continue with part 2.
```

## UI-2

**When:** Now. **Chat: new. Opus 5.6, extra high effort.** Do not continue the M1-E chat: it is long, and it would defend the look we are leaving. After the pick, stage 2 goes in this same chat.

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/ui
```

```
You are builder UI-2 on ReRack, and you are the design lead. Read briefs/00-rules.md fully, then briefs/UI-2-refine.md, then docs/PRODUCT.md. Then open every picture the brief lists under "Look first" with the Read tool, in that order, before you write anything.

Someone else built a first version of this screen. I like the idea, an instrument for lifting, but it is far too brutalist for me: too black, too heavy, too loud. Make it light, precise and calm, like something from Teenage Engineering or Braun that you want to pick up. Quiet does not mean plain. It must still stop a designer who scrolls past. Strictly monochrome.

Do stage 1 only: three different studies, as stills, then stop. I pick one, and you continue with stage 2 in this chat.

Six skills lead this work, and I picked them for it. In stage 1 use the first three in full:
1. swiftui-design-skill (Skill tool): hierarchy, type, and the final score.
2. apple-design: read /Users/aryamanjaiswal/.agents/skills/apple-design/SKILL.md. Depth, tracking, restraint.
3. swiftui-microinteractions: read /Users/aryamanjaiswal/.agents/skills/swiftui-microinteractions/SKILL.md in parts. Soft light and fine material on a pale surface.
4. swiftui-gestures (Skill tool), motion-design (read /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/reference/skills/motion-design/SKILL.md) and swiftui-animation (Skill tool) lead stage 2.
Also read the impeccable files the brief names: quieter, typeset, layout, distill, critique. Do not fall back on the axiom skills. They are a shelf for single questions, even though the message at the start of your session says to use them first.

You may start one general-purpose agent as the cold eye the brief describes. It only reads. Look at your own stills at least four rounds for each study, next to the OP-1 picture, and be harder on them than I would be.

The brief is the approved plan, so do not brainstorm others or wait for approval. Where a skill and the brief disagree, the brief wins. Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED, with the full path of every still.
```

## M1-F

**When:** After C, D and UI-2 are merged. The orchestrator updates this brief first. **Chat: new. Sonnet 5.6, high effort.**

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-f
```

```
You are builder M1-F on ReRack. Read briefs/00-rules.md fully, then briefs/M1-F-logger.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need axiom:axiom-data, axiom:axiom-swiftui, axiom:axiom-concurrency, axiom:axiom-media, axiom:axiom-integration, axiom:axiom-accessibility, swiftui-expert-skill, swiftui-gestures, swiftui-animation and swiftui-design-skill, plus the skill files it tells you to read by path. Before the report, use superpowers:verification-before-completion.

You may start the nine audit agents the brief lists, three at a time, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M1-G

**When:** As soon as C or D is done, since three builders at once is the limit. The Document AI part needs two tub photos. **Chat: new. Sonnet 5.6, high effort.**

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-g
```

```
You are builder M1-G on ReRack. Read briefs/00-rules.md fully, then briefs/M1-G-sarvam-trials.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need superpowers:test-driven-development, superpowers:systematic-debugging, ponytail:ponytail-review and humanizer:humanizer. Before the report, use superpowers:verification-before-completion.

You may start one reviewer agent through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```
