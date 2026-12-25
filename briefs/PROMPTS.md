# Prompts to paste

One builder per terminal. Start it in its worktree, on Sonnet 5.6 with high effort. The orchestrator creates the worktree before each prompt is used.

## M0-A

**When:** Now.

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

**When:** Now.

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

**When:** After the M0 gate.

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

**When:** After the M0 gate.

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

**When:** After the M0 gate.

```
cd /Users/aryamanjaiswal/Downloads/Github_pulls/Gym_app/worktrees/m1-e
```

```
You are builder M1-E on ReRack. Read briefs/00-rules.md fully, then briefs/M1-E-directions.md, then the docs they list, before you write anything.

Use the installed skills to the full. The Skills table in your brief says which one to load at each stage and what to take from it. Load them with the Skill tool when you reach that stage, and open the reference files it names. You will need swiftui-design-skill, swiftui-animation, swiftui-expert-skill, axiom:axiom-design, axiom:axiom-swiftui, axiom:axiom-media and axiom:axiom-accessibility, plus the skill files it tells you to read by path. Before the report, use superpowers:verification-before-completion.

You may start the audit agents axiom:accessibility-auditor, axiom:swiftui-layout-auditor and axiom:swiftui-performance-analyzer, and one reviewer through superpowers:requesting-code-review. They only read. Check every finding in the code before you act on it.

The brief is the approved design and plan, so do not brainstorm, write another plan, or wait for approval. Where a skill and the brief disagree, the brief wins. Do exactly this brief and nothing more.

Do not commit, push, branch or open a pull request. Finish with the report in the exact format from 00-rules.md, including SKILLS USED.
```

## M1-F

**When:** After C and D are merged and a direction is picked.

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

**When:** After M0-B is merged, with the key and two tub photos in place.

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
