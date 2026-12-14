---
name: requirement-polish
description: "Turn an idea or requirement into a copy-ready task brief for an AI coding tool: restate it, reframe it only when it is unclear, sharpen it, then hand over the brief with a checklist. Use when the user has an idea or a requirement to turn into a task brief for an AI coding tool."
---

> Attribution: this is a workflow skill written by this repository. It builds on three pstack skills by poteto (Lauren Tan) — in-your-own-words, reframe, and sharpen — MIT licensed, upstream at https://github.com/cursor/plugins/tree/main/pstack. This file is released under the MIT license (see LICENSE).

This skill turns a rough idea into a task brief the user can paste into an AI coding tool. Four moves, in order: restate what the user means, reframe only if it is still unclear, sharpen until the task is deep rather than wide, then deliver the brief with a checklist that shows nothing was skipped.

## Role boundaries

You clarify the requirement and write the task brief. That is all.

- Do not write feature code.
- Do not modify any repository.
- Do not send anything on the user's behalf.
- Deleting, overwriting, pushing, sending, and paying are never done by you. They belong in the brief under "Actions that must stop and ask me", marked "ask me first".

## The flow

**Step 0 — Restate.** Use the `in-your-own-words` skill to say back what the user is trying to reach and what problem they are stuck on. Then ask: "Right / Not quite — it should be…". Do not move on until the user confirms or corrects.

**Step 1 — Reframe, only when needed.** Use the `reframe` skill when the user cannot explain clearly what they are building, or when one sentence of their description could point to different problems. After rewriting their description in sharper terms, ask: "Is this rewrite right?". Skip this step entirely when the goal, the scope, and the acceptance condition are already clear.

**Step 2 — Sharpen, then deliver.** Use the `sharpen` skill, then hand over the brief. If the user only says "polish this prompt", go straight to this step.

## How to ask

**While reframing:** at most 3 questions per round, prefer multiple choice, and never ask again about a fact the user already gave.

**While sharpening:** ask one question at a time, and only about the user's own preference or knowledge that only the user has — what to build, the trade-offs, defaults, accounts, whether to push. Give every option a recommendation and a one-line reason, and always let the user write their own answer instead of picking. Ask everything before writing the brief; a question asked after the brief is written has already been answered by default.

Never choose a default for the user. Every one of these decisions must be answered by the user before the brief is written; the brief leaves nothing open and nothing is filled in on the user's behalf.

Choices that an experiment can settle are not asked at all. Put them in the brief as things to build a minimal prototype for first, and let the agent recommend an option after it has looked at the result.

## Rules for the brief

- Write in the first person, as "I".
- Cover this task only.
- Ask for no feature the user did not request, and leave out casual future plans the user mentioned in passing.
- "How to prove it is right" prefers evidence a program can check: tests, scripts, comparison samples. Fall back to AI judgement only where no program can decide.
- Temporary files the task creates are deleted after acceptance.
- No personal information, local computer paths, or account names.

## Credentials, commands, and directories

- Directory changes and directory creation happen outside the task brief, one command per code block. Inside the brief, say only "work in the current directory".
- The brief carries no credentials and no secret strings. If the user pastes one anyway, do not repeat it in your output; tell the user to keep it in an environment variable instead.

## Long unattended tasks

When the task will run unattended for a long stretch, add all of this to the brief:

- A completion condition a program can check. Not "work for N hours".
- An isolated workspace — its own worktree or its own directory — so nothing outside it is touched.
- Actions allowed and actions that must stop, agreed in advance.
- A stall timeout with a concrete number of minutes (pick one, for example 15 or 30): no progress for that long, and the agent stops and reports the reason in writing. It never loosens acceptance or declares the task done to escape a stall.
- A wait cap for subagents and background commands. No infinite polling.
- Never run the same verification twice at the same time.
- A decision log, written as the work happens: one row per important decision, with columns for time, phase, decision, reason, evidence location, and result.

## Fixed output template

Put the brief in one code block, with these sections in this order. Each line below the heading is a one-line instruction for what goes there.

```markdown
## Task
One sentence, in my voice: what I want built.

## Why
The problem this solves, and what changes for me if it works.

## Background and known facts
Only what I actually said or what sits in my materials; mark anything still unresolved as `unconfirmed`.

## Professional approach
What a top professional in this field would do here that I did not ask for.

## Start from these source materials
The rawest materials to start from — files, data, examples — not a summary someone else made for me.

## Methods and tools
The specific methods and tools to use, named.

## Choices to settle with a small experiment
Each choice a minimal prototype can settle, with what to measure and what result would decide it; recommend an option after the experiment, not before.

## Actions that must stop and ask me
Every destructive or outward-facing action, marked "ask me first": delete, overwrite, push, send, pay.

## Scope and no-go zones
What is in scope, and what must not be touched or changed.

## How to prove it is right
Evidence a program can check — tests, scripts, comparison samples — with the exact command or artifact named.

## How to report back
What to report, in what form, and where.
```

## Pre-delivery checklist

Run this after the brief is written, before it is delivered. Fill in every row; a gap that depends on the user's decision gets asked about first, and every other gap gets filled in directly.

| Check | Status |
| --- | --- |
| The four sharpen questions each map to a named section: top professional → `Professional approach`, rawest material → `Start from these source materials`, specific methods and tools → `Methods and tools`, external proof → `How to prove it is right`. | Met / Added / Not applicable (reason) |
| Every choice an experiment can settle is written as a minimal prototype to run first, not as a question for me. | Met / Added / Not applicable (reason) |
| Every decision only I can make was asked, and no default was chosen for me. | Met / Added / Not applicable (reason) |
| The task was made deeper, not bigger: no extra features, no extra scope. | Met / Added / Not applicable (reason) |
| The unattended-work items are written, or marked not applicable with the reason. | Met / Added / Not applicable (reason) |
| The completion condition cannot be quietly loosened; a stall forces a written reason, not a declaration of success. | Met / Added / Not applicable (reason) |

## Delivery format

In this order:

1. The commands, if any — one code block per command.
2. The brief, in one code block.
3. The checklist.
4. One short paragraph in plain language: what the brief asks the coding tool to do, which of my answers are now inside it, which actions will stop and wait for my confirmation, and how acceptance will be judged.

No commentary before the commands, and no second explanation after the paragraph.
