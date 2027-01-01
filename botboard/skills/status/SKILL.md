---
name: status
description: BotBoard status answers. Use when the owner says "What's waiting for me?", "What do you need from me?", "This week", "What happened this week?", "What got done?" or "Give me a summary", or leaves something open ("let's decide later", "leave that open"), in a project with a Bot Board (a BotBoard folder).
---

# What's waiting, and what happened

## "What's waiting for me?"

1. Read `BotBoard\WAITING.md` (rows not marked answered) and the follow-ups that are due in `FOLLOW_UPS.md`. First settle what you can yourself: look it
   up, try it, or go with the suggested answer when it can be changed later (State: `went with it: <answer>`).
2. Show at most five, the one holding up the most work first, each with its suggested answer, numbered so they can answer "1 yes, 2 no":
   > 1. **Which cover?** I'd go with the blue one: it reads better small.
3. Nothing waiting: "Nothing. Next up: <the plan's next step>."
4. A row that `DECISIONS.md` or a newer note already answers, or that no longer matters: don't show it. Set its State to `no longer needed: <why>`.
5. For each answer: set the row's State to `answered`, record a decision in `DECISIONS.md` in their words, and carry on with the work if this chat can.

**Adding a row** (any chat): only for what the owner alone can answer and that stops or changes the work. One line, with your suggested answer; `open, stops work`
if nothing can go on without it. The owner skipped a question? Go with your suggestion if it can be changed later; else it goes here once. Don't ask it again in chat.

## "This week"

1. Run `powershell -NoProfile -ExecutionPolicy Bypass -File "<..\..\scripts\week_v1.ps1 from this file>" -Project "<project folder>"`
   (`-Days 30` for a month). It lists what the Bot Board recorded.
2. Write it in at most eight short lines, plain words, no file names:
   > **This week on <project>**
   > **Done:** ...
   > **Decided:** ...
   > **Stuck, or waiting for you:** ...
   > **Next:** ...
3. Only what the list shows. A quiet week is a quiet week: say so. Something looks missing (files changed but nothing was written down)? Say that too.
4. Offer more on request; make no file unless asked.
