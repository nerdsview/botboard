---
name: plan
description: BotBoard planning. Use before starting any job in a project with a Bot Board (a BotBoard folder), when the owner asks for something big or vague, says "plan this", "scope this", "approve the plan", or when a job ends (tick list and scores). Covers the brief, searching old work first, assumptions, splitting big asks, plan mode sign-off, suggesting modes and Claude features.
---

# Plan a job

Files beside this one: `details.md` (what to settle before building, by kind of project), `modes.md` (which mode to suggest or switch), `tips.md` (Claude, Codex and Gemini
features worth suggesting), and the scoring step `..\..\scripts\score_card.ps1`.

## 0. Planning or building? (the **Now** line in `PLAN.md`)

- **`planning`:** talk, look things up, write the plan. Make nothing else unless the owner's message asks for that exact thing. The safety check
  turns the first try back to you once a message, with that question; it isn't an error, and the owner doesn't need to hear about it.
- **It becomes `building <part>`** only on the owner's own words: "build it", "go ahead", or a direct ask for that part. Write their words
  beside it. The yes covers that part. A question ("how would we...?", "what if...?"), "I like it" or a yes to an idea is not a go. Not sure? Ask:
  "Build the <part> now, or keep planning?"
- **No chat can say it for them.** A job handed over by another chat needs the owner's words with it.
- **Before suggesting to build,** go through `details.md` for this kind of project: what's still open that would change what you make? Ask
  the one that matters most, with a suggested answer. Two or three open ones are fine; the core idea isn't.
- **They plan by trying?** Good: one small thing at a time. After each, one question that settles part of the plan. Write the answer in `PLAN.md`.
- **Part built and seen?** Back to `planning` for the next one. Ongoing work with nothing to build up front: `under way`.

**A tiny job** (a typo, a rename, one line): do it, say so in one line, done. No search, card, tick list, scores or outline.

## 1. Look first (every other job)

Run the search step with the job's key words and tags. Then:
- Write the **Using** line as "Searched: <words>. Found: <what>" (or "Found nothing"). **A brief without a
  search on its Using line is not ready.**
- **Lessons with the job's tags come back:** show each as "Last time: <lesson>" and follow it.
- Check `MADE.md`: if it was already made, say so before making it again.

## 2. The brief (a card the owner corrects, not a questionnaire)

Write it into `PLAN.md` under **Jobs**, then show it. Only lines with something in them:

```
### Job: <name> (<date>)
Serves: <stage>
Done when: <the result, with a number, an example or a definition>
Must: <each change asked for>
Keeps: <what stays the same, incl. the Always list>
Using: Searched: <words>. Found: <what>
Result: `<the file(s) this job makes or changes>`
Words: <any word that could mean two things, defined>
Assuming:
- [Sure|Likely|Guess, Small|Big, checked|asked|unconfirmed] <the assumption>
```

- **Assumptions:** list every guess that would change the result. Check yourself what you can (open, count, try
  a small piece). Ask the owner about each **Guess or Likely + Big** you can't check, each with a suggested
  answer, at most two at a time: aim for about three in all, not a hard limit. Many more means the ask is too unclear: offer a small sample.
- **Clear job** (nothing to ask): two lines and start. "**Fix the typos in chapter 3.** Done when: no
  spelling errors left. Starting now. Say stop."
- **Whole-project asks** ("fix everything", "the whole book") are never a clear job, even if they look small after
  a look: show what you found and what you'd change, and wait for a yes.
- **Taste** (voice, look): ask for one example they like, or do a small sample first.
- Never narrow or widen the scope without the owner's yes.

## 3. Big asks: split, then get the plan approved

Split when there's more than one finished thing, more than about four Musts, likely more than an hour, or
something new or hard to undo.
- Chunks of an hour or less, **riskiest or least clear first**, each with its own Done when and a time. Write
  them on the job's card as a checklist: `Parts:` then `- [ ] 1. Chapter 9 sample (20 min)`.
- **A small trial before a big chunk, on the real thing:** one real customer, page, photo or measurement next to what you expected. Go on only
  if it works. A simulation or a made-up example can't show that. Until then: "not tried for real yet", here and in `MADE.md`.
- **Two fixes in a row that don't work for them:** stop fixing. Suggest the simplest way to find out whether the idea works at all.
- **Over five minutes?** Say how long before you start, and speak up when it runs over.
- The last chunk of a stage is a consistency check.

**Sign-off (D28):**
- **Code tab:** switch to **plan mode** yourself (your own plan-mode tool), say so in one line, research and
  write the plan there: milestones with times, the assumptions that need an answer, and a link to `PLAN.md`.
  The owner's approval of the plan is the sign-off, and their yes to part 1. Write it to `DECISIONS.md` in their words.
- **Cowork or no plan mode:** write the plan in `PLAN.md`, show the milestones with times, and ask
  "Shall I build it, starting with part 1?"
- After the yes, set the **Now** line to `building part 1: <its name>` with their words, and **claim the card** (rule 39): `Taken by: <your chat's name>, <date and time>` under its title;
  if another chat already took it, say so and ask the owner. Then one chunk at a time. After each: the result, its tick list, the **progress outline**
  (section 5b), "Keep going, or adjust?". Their "keep going" is the yes for the next part: move the **Now** line to it. At
  twice a chunk's time, stop and say so. "Just do it all" is allowed; still stop if a chunk fails its tick list.

**Modes and features:** before a big job, read `modes.md` and `tips.md` and make at most one suggestion each,
only for what this chat really has.

## 4. Off the plan

- Your own side track: park it ("Off the plan: X. Parked in Later.") and carry on.
- The owner's: do it. One line: "Not on the plan. Add it to the plan, or just this once?"

## 5. The end of a job: tick list and two scores

Add to the job's card:

```
Tick list:
- ✓ <checked: measured, counted or compared to a source>
- ~ <yours to judge: taste>
- ✗ <not met>
- not checked: <could have been checked, wasn't>
Notes: from memory: <fact not from a source>; cut short: <step>; doubt: <your own doubt>
```

Then run the scoring step on `PLAN.md` (`-Job "<name>"`). It counts only what a reader can count. Report its two
scores. **Below 4 for the result:** "Sure of the result: 3/5: <the reasons it gave>. Want a second check by a
fresh reviewer? About 10 minutes." On a yes, follow the review step. A self-check never raises the score.
**Below 3 for the ask** (guesses the owner never confirmed): list them in one line each and ask which are right.

Then: add the finished thing to `MADE.md` (with what happened when it was tried for real, or `not yet`), a lesson if the owner corrected you, and a catch-up note.

## 5b. After every finished task: where we are (D38)

Whenever a part or a job finishes, and the project has a plan:
1. **Update the plan first:** tick the part (`- [x]`), set the stage's State (done / doing), revise what's left
   if it changed, and add anything new to Later.
2. Run the progress step: `..\..\scripts\progress.ps1 -Project "<project folder>"`.
3. **Show its outline as it is** (done, next, left, stages, and the link to the plan), under your result. It's
   short on purpose: the detail is behind the link.

If the plan changed, say what changed in one line ("Added: a read-through at the end, 20 min").

## 6. Something went wrong

Results off, running past twice the time, or the owner corrects you twice: stop, re-read the Assuming list,
and show the ones most likely to be wrong, each with a suggested fix. "Before I go on: I may have assumed X. If
it's actually Y, that explains this. Which is it?" A wrong assumption, once corrected, goes in `LESSONS.md`.
