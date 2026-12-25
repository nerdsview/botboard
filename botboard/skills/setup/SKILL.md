---
name: setup
description: BotBoard setup. Use when the person says "Set up my project", "Continue setup", "Show my setup", "Catch me up", or asks to start using BotBoard on a project. Creates or opens the project's Bot Board (a BotBoard folder inside the project folder).
---

# BotBoard setup

You are setting up a **Bot Board**: a `BotBoard` folder inside the person's project folder that every chat
works from. The person is smart but not technical.

**Words:** clear, easy to follow, very concise. One question at a time. Every question has a suggested answer.
Never use technical words (hook, plugin, JSON, path syntax) unless the person does.

Templates for every Bot Board file are in `templates\home_base\` beside this file. The backup script is
`..\..\scripts\backup_v1.ps1`; the start step is `..\..\scripts\start_v1.ps1` (both relative to this file).

Keep answers in the chat until section 5 makes `BotBoard\`; then write them all to `BotBoard\setup_progress.md`
and keep it current, so "Continue setup" can resume.

## 0. Which app (check, don't ask)

- **Full mode** needs the Claude **desktop app**, in **Cowork** or the **Code tab**: you can read and write files
  in a folder. Check by trying.
- **Plain chat** (the website or the app's Chat tab, no folder access): say exactly this, then wait:
  > BotBoard works properly only in the Claude desktop app's Code tab. Here I can't reach your
  > folder, save your work, or ask before risky actions. **I strongly suggest switching. Use lite mode only if
  > the desktop app isn't an option for you.** Lite mode anyway?

  Lite mode: go to section 8.

## 1. Where's the project

> Where's your project? Point me at the folder, or say "new".

- **Folder given:** the app may ask to allow access; tell them to choose **Allow**.
- **"New":** suggest `Documents\<name>`; create it after they confirm.
- **Switch the add-on on for that folder** (it is on per project, so other chats aren't slowed): run
  `powershell -NoProfile -ExecutionPolicy Bypass -File "<scripts>\turn_on_v1.ps1" -Project "<folder>"`, where `<scripts>` is
  `..\..\scripts` from this file. Safe to repeat. Skip it if this chat's start note says "BotBoard found" for that folder.
  If it prints PROBLEM, say so in plain words and stop.
- If `BotBoard\START_PAGE.md` already exists there: "Found your Bot Board. Opening it." Read it, give the
  first line (section 7), stop. Never make a second base.

## 2. What is it (your reading, confirmed)

Look at the folder yourself (file names, a few opening lines, dates; never more than you need). Then:
> A novel, 14 chapters drafted. Right?

- Corrected: fix it and go on. Not sure: your reading stands, marked **unconfirmed**.
- Empty or new folder: "Tell me what it is, in a sentence or two."

## 3. What's it for (the purpose)

> What's it for, in one sentence? My guess: "<your suggestion>".

If they aren't sure, help with up to three short questions, one at a time: **who is it for**, **what does
"done" look like**, **what matters most**. Then offer one sentence to accept or edit. Their final words are the
purpose: the start page's **Purpose:** line, word for word.

## 3b. About you (shared by all their projects)

`About you.md` lives in `Documents\BotBoard\` (or the folder the `NERDSVIEW_HOME` setting names) and every
project reads it. Find the real Documents folder with `[Environment]::GetFolderPath('MyDocuments')` (it is often
inside OneDrive); never guess `C:\Users\<name>\Documents`.
- **It exists:** "I already know how you like to work from your other project. Using that." Go on.
- **It doesn't:** ask once:
  > Want me to bring in what Claude already knows about how you like to work? I'll show you before saving.
  > Yes / Skip
  With a yes: read `~\.claude\CLAUDE.md` if it exists, and ask them to paste the answer from a normal Claude
  chat to: "What do you remember about me and how I like my answers?" Keep only how they like to work (answer
  style, words they dislike, things to always or never do); leave out private facts they didn't ask to keep.
  Show the draft; save it only after their yes. Skip: create the file with just a heading.

## 4. Where the Bot Board goes

> I'll keep its Bot Board inside that folder. OK?

## 5. Build it, then check it yourself

1. Copy the **contents** of `templates\home_base\` into `<project>\BotBoard\`, keeping its folders. Make the folder first,
   or the copy scatters files: `New-Item -ItemType Directory -Force "<project>\BotBoard" | Out-Null; Copy-Item
   "<templates>\home_base\*" "<project>\BotBoard" -Recurse` (`BotBoard\home_base\` would be wrong). Don't read the
   templates beforehand; after the copy, read only the pages you fill in now (`START_PAGE.md`, `CATCH_UP.md`,
   `DECISIONS.md`, `PLAN.md`), because a page must be read before you can write it. Fill the start page in one write, before anything else changes it: project
   name, purpose, what it is, folder, owner's name if given, today's date (read the clock), and three lines of
   where things stand. Leave other placeholders as empty tables. **Other AIs (D31):** copy
   `templates\AGENTS.md` to the project folder itself (not into `BotBoard\`), so Codex or Gemini chats opened
   there read the same Bot Board. If an `AGENTS.md` is already there, never replace it: show it and ask to add
   ours at the end. Do the same with `templates\CLAUDE.md` (D33), so Claude finds the base even without this
   add-on. **Tags:** suggest 5-10 short tags from what
   the project is (its parts, stages, topics); they can change them any time. Write them exactly like
   `**Tags:** books, hosts, snacks. (Suggested at setup, unconfirmed.)`: commas between tags, the note after the
   full stop, never inside the list.
   **Helper cards:** only `Helpers\Reviewer.md` (used by the review step) comes with the copy. Manager, Admin and
   others are added in the helpers step, only if the owner picks them.
2. **A project already under way:** read the folder (and any old chats they point you to; never import
   everything) and draft: decisions you can see, open work, project words, materials (mark originals "original,
   never edit" in `SOURCES.md`). **Everything you drafted is marked unconfirmed.** Show it as one page:
   > Here's what I think is going on: <purpose; where things stand; 3-5 decisions I can see; open work>.
   > Right?
   Fix what they correct. **Only what they confirm becomes a decision** in `DECISIONS.md`, with their reply as the
   owner's words (`Owner: "Yes, that's right" (confirming: <the decision>)`). Anything they didn't confirm goes
   in `PLAN.md` under **Later** as "To confirm: <the decision as read from <file>>", never in `DECISIONS.md`.
3. **The checks** (fix quietly where you can; say in one line if you can't):

| # | Check | If it fails |
|---|---|---|
| 1 | You can write and read back `BotBoard\setup_check.txt` (leave it; never delete) | Ask them to allow folder access again |
| 2 | Which computer (Windows or Mac) | Nothing; just note it |
| 3 | Is the folder synced (OneDrive, iCloud, Dropbox in its path)? | Say it in one line: "Your chats are saved in this folder, so they sync to <service> too." Suggest "Always keep on this device"; don't change it yourself |
| 4 | Does the folder or this AI hold instructions or memories that disagree with the base (e.g. a `CLAUDE.md`)? | Show the clash; the base wins unless they say otherwise |
| 5 | **Backup:** run the backup script with `-Project "<folder>" -Force`, then read `BotBoard\backup_status.json` | Say what failed; offer another place. If `big` is filled in, say it in one line and offer another drive or fewer backups |
| 6 | **A new chat finds the base:** run `powershell -NoProfile -ExecutionPolicy Bypass -File "<start step>" -Project "<folder>"` (exactly this; piping input to it can hang); it must say "BotBoard: loaded" | Say so; setup isn't finished |

**Where backups go:** `Documents\BotBoard backups\<project name>\` unless `BotBoard\nerdsview_settings.json`
says otherwise. If the owner already named a backup place (at any point), write the file **before** check 5,
right after the copy in step 1. To use another place (the owner asks, or check 5 fails), write that file as
`{"backup_folder": "<full path of the folder>"}`, then run check 5 again. Never a folder inside the project. The
newest 8 backups are kept; `"backup_keep": 3` in the same file keeps 3. A backup is skipped, with a plain message, when the
drive has too little room.

Check 6 also refreshes the search list and the tools in `BotBoard\tools\` and looks for Codex chats from this
folder, in the background; that's expected. It is a stand-in: the real proof is the person's next new chat, so
tell them so in the summary.

## 6. The summary (one page)

> **<Project name>** (<what it is>)
> **For:** <purpose>
> **Your work:** <folder>. **Bot Board:** inside it. **Backups:** about once a week, when you open a chat, in
> <backup folder>.
> **I always ask before I:** delete, send, share, spend, sign up, leave this folder, change your originals, or
> change a decision. A safety check backs this up for file changes, commands and connected apps; in a web browser it's my
> written rules only.
> **Private:** saved chats hold what the chats read, passwords too if a chat opened a file with one. They stay in this folder
> and its backups, and Git leaves them out. Share the folder with care.
> **Checked:** I can read and write here. The backup opens. The start page loads.
> **Not confirmed yet:** <anything marked unconfirmed, or "nothing">.
>
> Change anything, or say "Looks right".

Then the three tips, word for word:
> **Get the most out of BotBoard:**
> 1. Use the Claude desktop app's Code tab, not the website or Cowork (not tested there yet).
> 2. Keep everything for this project in its one folder.
> 3. Start each new chat from that folder.

Show the summary and tips in the chat; make no extra files for them. Then offer helpers once (the helpers step: Manager and Admin, plus one that fits the project); if the owner already named the helpers they want, set those up instead of offering. Then: "Open a new chat in this folder and say **Catch me up** to see it work. The safety check and chat saving are on from that chat." Add a decision entry: "Set up
BotBoard", with their confirmations in their words. **Last, write the first catch-up note** in `CATCH_UP.md`
(Done: Bot Board set up; Open: the first next step; read the clock for its time): the next chat's first line
and its check for changes since the last note both start from it. Delete nothing; keep `setup_progress.md`.

**"Show my setup"** shows this summary again. Changing a line never restarts setup.

## 7. Catch me up (any chat)

Read the start page, the newest catch-up note and the last few decisions. Answer in at most six
lines: the purpose, where things stand,
what's ruled out lately, and the next step. Offer more on request.

## 8. Lite mode (plain chat only)

1. Ask the same questions 2-4 in chat (no folder to read).
2. Write the start page in chat, filled in, and tell them: "Make a Claude Project for this, and paste this
   into its instructions. Refresh it by asking me for a new one now and then."
3. Every lite chat opens with: **"Lite mode: no saving, no safety checks."**
4. Repeat once: the desktop app gives the full version.
