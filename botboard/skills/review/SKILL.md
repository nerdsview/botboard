---
name: review
description: BotBoard fresh review. Use when the owner says "check this", "review this", "second opinion", when a job's "sure of the result" score is below 4 and the owner says yes to a second check, at the end of a stage, and before anything leaves the project folder (sent, shared, published). A fresh reviewer sees only the brief and the result.
---

# A fresh review (chunk 10)

**Why fresh:** the chat that did the work shares its own blind spots. The reviewer gets only the brief and the
result, not the reasoning.

## Steps

1. The job needs a card in `PLAN.md` (the plan step). Make sure it names the result's files and the sources in
   backticks, e.g. `Result: \`Drafts\chapter09.txt\``. If there's no card, write a short one first.
2. Make the packet: `..\..\scripts\review_packet.ps1 -Project "<project folder>" -Job "<job name>"`. It prints the
   packet's path (in `BotBoard\reviews\`).
3. **Start a fresh reviewer**, given only this, word for word:
   "Read `<packet path>` and follow it. Read only files it names or that are in the project folder. Change nothing."
   **Nothing made yet** (the owner asked to review a plan): add, word for word, "This is a plan; nothing is made
   yet. Judge the plan, not the result: is "done when" checkable, are the guesses and risks listed, is anything
   missing? Score the plan; never mark missing output as not met." (Live test 12-20: a plan review scored 1/5 for
   files that weren't due yet.)
   - **Code tab:** start a helper agent (your own agent or task tool) with that text, and nothing else from this chat.
   - **No helper agents here** (plain chat, some other AIs): say "For a fresh check, open a new chat in this
     folder and say: **Be the Reviewer. Read BotBoard\reviews\<file>.**" Or recheck yourself with lookups and
     say plainly that a self-check can't raise the score.
4. Show the owner its report as is (met / not met / can't tell / unwritten assumptions / score), then what you'll
   do about each "not met". Fix only with the owner's yes when the fix changes the result's meaning.
5. Add to the job's card: `Review: <date>, <score>/5, <one line>`. An unwritten assumption it found goes on the
   card's Assuming list; if it was wrong, also in `LESSONS.md`.

## When

- **Always:** before anything leaves the folder, and at the end of each stage (the stage's consistency check).
- **Offered:** when "sure of the result" is below 4. "Want a second check? About 10 minutes."
- **On request:** "check this".
- Don't review trivial jobs (typos, renames).
