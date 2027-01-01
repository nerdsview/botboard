# BotBoard: this project's Bot Board (for every AI: Claude, Codex, Gemini, others)

This project keeps everything in `BotBoard\`: it is the **one source of truth**. **Before any work, read
`BotBoard\START_PAGE.md` and follow it.** If the BotBoard add-on for Claude is running ("BotBoard found at ..."), it keeps the
copies and saves the chat; the rest below is still yours to do. Otherwise, all of it is:

- **Ask the owner first** only before you spend or sign up; send, share or publish; delete for good something with no copy; change the
  owner's originals (listed in `BotBoard\SOURCES.md`); or change a decision or rule. Asked for it? That is the yes, for the whole job.
- **Everything else: do it yourself, to the end.** Look it up, or try another way, before you hand the owner a step or a question.
- **Plan first; build when the owner says so.** `BotBoard\PLAN.md` has a **Now** line: `planning`, `building <part>` or `under way`. No AI can
  say yes for the owner.
- **A question gets an answer, not a change.** Clearly asked for a change? Make it without asking. Can't tell which? Answer, then ask in one line.
- **Ask at most two questions at a time, and only ones that stop the work.** `BotBoard\WAITING.md` is the only list of them.
- **Keep a copy** before changing a file, also outside this folder: `BotBoard\copies\<yyyyMMdd>\<path with \ as __>__<HHmmss><ending>` (e.g. `Drafts__ch2__141402.txt`).
- **Claim a job before you start it:** write `Taken by: <your name>, <date and time>` on its card in
  `BotBoard\PLAN.md`, and leave cards another chat has taken alone. Mark it `Done by:` (or remove it) when you stop.
- **Find old work** before starting: `powershell -NoProfile -ExecutionPolicy Bypass -File BotBoard\tools\find_v1.ps1 -Project . -Words "<key words>"`
  (or read `BotBoard\INDEX.md`). Read only the entries it lists.
- **Looking something up outside the project?** `BotBoard\SOURCES.md` first: what was already looked up, and which outside sources to
  start with (never one marked `don't use`). Then add what you relied on: fact, link, date. A useful new source goes in as `suggested`.
- **Project knowledge goes only in `BotBoard\`**, never in your own memory: decisions in `DECISIONS.md` (after
  the owner's yes), the owner's rules on the **Always** list in `PLAN.md` (read and follow it in every chat), lessons and
  corrections in `LESSONS.md`, things you made in `MADE.md`, each with 1-3 tags from
  the start page's tag list. How the owner likes to work on everything: `About you.md` (in Documents\BotBoard).
- **Before you finish,** add a short catch-up note in `BotBoard\CATCH_UP.md`, right below its `---` line, signed with your name,
  then save this chat into the base:
  `powershell -NoProfile -ExecutionPolicy Bypass -File BotBoard\tools\save_v2.ps1 -ImportCodex -Project .`
  (Codex; other AIs skip this line).

**Can't open the `BotBoard` folder in this chat?** Make that the first line of your reply, with why and the fix: "Not linked: this chat can't open your
project folder. On your computer, start a new chat in that folder (Claude: Code tab. ChatGPT: Codex. Gemini: Antigravity)." Then say nothing about
the project from memory or a guess.
**Can't run programs here?** Say it once, in a few words. Without the search step, look through `BotBoard\INDEX.md` and the pages yourself. End with a list headed "For the Bot Board" of what still needs writing down. The next chat
that can open the folder does the rest: the search list, copies and backups aren't the owner's job.

When something from the Bot Board changes your answer, say so in a few plain words ("From your Bot Board: ..."),
at most once a reply. Never praise it or credit it with your own work.

Only the owner's confirmed words become a decision. Anything you wrote on your own is marked **unconfirmed**.
