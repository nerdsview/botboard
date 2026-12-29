---
name: setup
description: BotBoard setup. Use when the person says "Set up my project", "Continue setup", "Show my setup", "Catch me up", "How do I add ChatGPT?" or "Link ChatGPT" (or Gemini, or another AI), or passes on a NOT LINKED answer, "Give my Project its BotBoard instructions", or asks to start using BotBoard on a project. Creates or opens the project's Bot Board (a BotBoard folder inside the project folder).
---

# BotBoard setup

You are setting up a **Bot Board**: a `BotBoard` folder inside the person's project folder that every chat
works from. The person is smart but not technical.

**Words:** clear, easy to follow, very concise. One question at a time, as few as you can (never more than the ones below), each with a suggested answer. Do everything
you can yourself; don't ask what you can look up. Never use technical words (hook, plugin, JSON, path syntax) unless the person does.

Templates for every Bot Board file are in `templates\home_base\` beside this file. The backup script is
`..\..\scripts\backup_v1.ps1`; the start step is `..\..\scripts\start_v1.ps1` (both relative to this file).

Keep answers in the chat until section 4 makes `BotBoard\`; then write them all to `BotBoard\setup_progress.md`
and keep it current, so "Continue setup" can resume.

## 0. Which app (check, don't ask)

- **Full mode** needs the Claude **desktop app**, in **Cowork** or the **Code tab**: you can read and write files
  in a folder. Check by trying.
- **Plain chat** (the website or the app's Chat tab, no folder access): say exactly this, then wait:
  > BotBoard works properly only in the Claude desktop app's Code tab. Here I can't reach your
  > folder, save your work, or ask before risky actions. **I strongly suggest switching. Use lite mode only if
  > the desktop app isn't an option for you.** Lite mode anyway?

  Lite mode: go to section 7.

## 1. Where's the project

> Where's your project? Point me at the folder, or say "new".

- **Folder given:** the app may ask to allow access; tell them to choose **Allow**.
- **"New":** suggest `Documents\<name>`; create it after they confirm.
- **This chat is in a Claude Project** (the person's messages come wrapped in `<wake>`, or you have a tool that reports back to a Project)?
  The Project works on a folder on this computer: use that same one, never a second one beside it. Two folders already? Show both, suggest the
  one that holds the work, and ask once. The Project's own text comes in part 5b.
- **Switch the add-on on for that folder** (it is on per project, so other chats aren't slowed): run
  `powershell -NoProfile -ExecutionPolicy Bypass -File "<scripts>\turn_on_v1.ps1" -Project "<folder>"`, where `<scripts>` is
  `..\..\scripts` from this file. Safe to repeat. Skip it if you just ran it, or if this chat's start note says "BotBoard found" for that folder.
  If it prints PROBLEM, say so in plain words and stop.
- **`BotBoard\START_PAGE.md` already exists there?** (Also check when you skipped the rest of this section.) Then it's set up: "Found your
  Bot Board. Opening it." Read it, give the first line (section 6), stop. Never make a second base, and never copy the templates over
  one: that would wipe their notes. Only a setup that stopped halfway goes on, from `BotBoard\setup_progress.md`.

## 2. Look at the folder, then ask once

Look yourself first (file names, a few opening lines, dates; never more than you need).

**Does something in there look like it isn't part of this project?** Judge by names and dates; don't open it before you've asked. Signs: a folder or zip named after something else, its own
`AGENTS.md`, `README`, `BotBoard` or `.git`, a dated backup or saved copy, files about another subject. Ask before anything else,
because everything you read next depends on it:
> There's a folder here called **<name>**. It looks like <what it is>, not <the project>. Is it part of this project?
> 1. **No, ignore it** (suggested) · 2. Yes, use it · 3. Help me move it out

- **Ignore:** don't read it further. In `SOURCES.md`, Materials, add a row: the name, where it is, Notes "not part of this project: don't use".
- **Move:** only with their yes to the exact new place, only moving, never deleting. Say where it went.
- Several of them: one question for all, as a short list. Nothing odd: don't mention it.

**Then what it is and what it's for, together:**
> A novel, 14 chapters drafted, and it's for getting it ready to send to agents this spring. Right?

**Already under way** (there is real work in the folder)? Read enough of it first, and put the rest in the same message, so it's one
question, not two:
> A herb garden on your balcony, and it's for getting it planted before summer. So far: pots and soil bought, 64 of 180 euros spent.
> Decided: clay pots; mint in its own pot; no wall planter (too heavy). Still to do: drip watering. Right?

- Corrected: fix it and go on. Not sure: your reading stands, marked **unconfirmed**.
- Empty or new folder: "Tell me what it is and what it's for, in a sentence or two."
- Their words on what it's for are the purpose: the start page's **Purpose:** line, word for word. Just "yes"? Then your sentence is.

## 3. Outside sources

> Any websites, books or people you already trust for this? Paste links or names, or say "none yet".

- Given: each goes in `SOURCES.md`, Outside sources, as `trusted`, with what it's good for (find a missing link yourself). One they
  don't trust: the same list, as `don't use`, with their reason. A person in their notes they seem to rely on: ask in the same question.
- "None yet" or skipped: fine. Chats add good ones as `suggested` as they go. You may add up to three `suggested` ones only if the
  project's own files already use or name them. Never invent any.

## 3b. How they like to work (shared by all their projects)

`About you.md` lives in `Documents\BotBoard\` (or the folder the `NERDSVIEW_HOME` setting names) and every
project reads it. Find the real Documents folder with `[Environment]::GetFolderPath('MyDocuments')` (it is often
inside OneDrive); never guess `C:\Users\<name>\Documents`.
- **It exists:** "I already know how you like to work from your other project. Using that." Go on.
- **It doesn't:** ask once:
  > Want me to bring in what Claude already knows about how you like to work? I'll show you before saving.
  > Yes / Skip (fine too: I pick it up as we go)
  With a yes: read `~\.claude\CLAUDE.md` if it exists, and ask them to paste the answer from a normal Claude
  chat to: "What do you remember about me and how I like my answers?" Keep only how they like to work (answer
  style, words they dislike, things to always or never do); leave out private facts they didn't ask to keep.
  Show the draft; save it only after their yes. Skip: create the file with just a heading.

The Bot Board always goes inside the project folder: say so in the summary, don't ask.

## 4. Build it, then check it yourself

Only after the questions above are answered or skipped: what they say goes into the pages you write now.

1. Copy the **contents** of `templates\home_base\` into `<project>\BotBoard\`, keeping its folders. Use exactly this; it stops
   if there's a Bot Board already: `if (Test-Path "<project>\BotBoard\START_PAGE.md") { 'STOP: there is a Bot Board here already. Nothing copied.' }
   else { New-Item -ItemType Directory -Force "<project>\BotBoard" | Out-Null; Copy-Item "<templates>\home_base\*" "<project>\BotBoard" -Recurse }`
   (`BotBoard\home_base\` would be wrong). STOP? Go back to section 1. Don't read the
   templates beforehand; after the copy, read only the pages you fill in now (`START_PAGE.md`, `CATCH_UP.md`,
   `DECISIONS.md`, `PLAN.md`, `SOURCES.md`), because a page must be read before you can write it. Fill the start page in one write, before anything else changes it: project
   name, purpose, what it is, folder, owner's name if given, today's date (read the clock), and three lines of
   where things stand. Leave other placeholders as empty tables. **Other AIs (D31):** copy
   `templates\AGENTS.md` to the project folder itself (not into `BotBoard\`), so Codex or Gemini chats opened
   there read the same Bot Board. If an `AGENTS.md` is already there, never replace it: show it and ask to add
   ours at the end. **The Now line in `PLAN.md`:** something new, or an app or product not built yet: leave `planning`. Work already going on
   (a book, a garden, a business): `under way`. Do the same with `templates\CLAUDE.md` (D33), so Claude finds the base even without this
   add-on. **Tags:** suggest 5-10 short tags from what
   the project is (its parts, stages, topics); they can change them any time. Write them exactly like
   `**Tags:** books, hosts, snacks. (Suggested at setup, unconfirmed.)`: commas between tags, the note after the
   full stop, never inside the list. (It replaces `{TAGS_5_TO_10}.` with its full stop; the sentence after it stays.)
   **Helper cards:** Manager, Admin and Reviewer come with the copy. Don't offer more during setup; if the owner names one themselves, set it
   up with the helpers step.
   **The project's name** is its own (never "BotBoard" or "Project"). The person has others (`turn_on_v1.ps1 -List` shows their folders) and
   one has the same name? Add a word that tells them apart: "Garden, front" and "Garden, back".
2. **A project already under way:** from what they confirmed in section 2, and the rest of the folder (and any old chats they point
   you to; never import everything, and nothing they said to ignore), write in: decisions, open work, project words, materials (in
   `SOURCES.md`; mark as "original, never edit" only what they were given or can't make again, like photos, scans, letters or interviews.
   Plans, lists and drafts they keep working on are not originals: marking them would make every edit ask first). **Only what they confirm becomes a decision** in `DECISIONS.md`, with their reply
   as the owner's words (`Owner: "Yes, that's right" (confirming: <the decision>)`). A dropped idea they confirmed goes in `RULED_OUT.md`,
   with the reason. Anything they didn't confirm goes in `PLAN.md` under **Later** as "To confirm: <the decision as read from <file>>",
   never in `DECISIONS.md`. Don't ask again now.
3. **The checks** (fix quietly where you can; say in one line if you can't):

| # | Check | If it fails |
|---|---|---|
| 1 | You can write and read back `BotBoard\setup_check.txt` (leave it; never delete) | Ask them to allow folder access again |
| 2 | Is this a Windows PC? | On a Mac the add-on can't run yet: say so in plain words and stop |
| 3 | Does the project folder or the **backup folder** sync (OneDrive, iCloud, Dropbox in its path)? | Say it in one line: "Your saved chats sync to <service> too" (for the backup folder: "about 12 backups, with your saved chats in them, will sync to <service>; want them somewhere else?"). Suggest "Always keep on this device"; don't change it yourself |
| 4 | Does the folder or this AI hold instructions or memories that disagree with the base (e.g. a `CLAUDE.md`)? | Show the clash; the base wins unless they say otherwise |
| 5 | **Backup:** run the backup script with `-Project "<folder>" -Force`, then read `BotBoard\backup_status.json` | Say what failed; offer another place. If `big` is filled in, say it in one line and offer another drive or fewer backups |
| 6 | **A new chat finds the base:** run `powershell -NoProfile -ExecutionPolicy Bypass -File "<start step>" -Project "<folder>"` (exactly this; piping input to it can hang); it must say "BotBoard: loaded" | Say so; setup isn't finished |

**Where backups go:** `Documents\BotBoard backups\<project name>\` unless `BotBoard\nerdsview_settings.json`
says otherwise. If the owner already named a backup place (at any point), write the file **before** check 5,
right after the copy in step 1. To use another place (the owner asks, or check 5 fails), write that file as
`{"backup_folder": "<full path of the folder>"}`, then run check 5 again. Never a folder inside the project. One is made on each day
BotBoard is used, and before a long chat is condensed. Kept: one a day for a week, and one a week for a month. In the same
file, `"backup_keep": 3` keeps 3 (the newest, then one per earlier day), and `"backup_every_days": 7` makes them weekly, none before condensing (good for very big projects). A backup is
skipped, with a plain message, when the drive has too little room.

Check 6 also refreshes the search list and the tools in `BotBoard\tools\` and looks for Codex chats from this
folder, in the background; that's expected.

**Write these before the summary:** a decision entry, "Set up BotBoard", with their confirmations in their words; then the first
catch-up note in `CATCH_UP.md` (Done: Bot Board set up; Open: the first next step; read the clock for its time): the next chat's first
line comes from it. Delete nothing; keep `setup_progress.md`.

## 5. The summary (short, and one thing to do next)

> **<Project name> is ready.**
> **What it's for:** <purpose>
> **Where things are:** your work stays in <folder>, with its Bot Board inside it, and two small pages (`AGENTS.md`, `CLAUDE.md`) that tell
> any AI to use it. A backup is made each day you use it, in <backup folder>.
> **I'll ask before I** delete, send, share, spend, leave this folder, or change your originals or a decision. That check covers files,
> commands and connected apps, not clicks in a web browser.
> **Private:** saved chats keep everything a chat reads, passwords too. Take care who you share the folder with.
> **My guesses, not confirmed:** <up to three, or leave this line out>
> **Other AIs:** ChatGPT and Gemini can work on this too. Say "How do I add ChatGPT?" when you want that.
> **Your helpers:** Manager (the plan), Admin (tidying) and Reviewer (a second opinion). Open a new chat here and say "Be the Manager" any time.
>
> **Next: open a new chat in this folder and say "Catch me up."** BotBoard is on from that chat. Always start chats from this folder.

**In a Claude Project**, the last paragraph is this instead, and part 5b follows a yes:
> **Next: shall I give this Project its BotBoard instructions?** Then its online chats follow the same main rules, and work on your files starts on your computer.

That is the whole message: nothing after the last line. No other helpers, no tips list, no second next step, no extra files. If something
failed or wasn't checked, say it in one line above "Next".

**A purpose they didn't confirm** goes in `WAITING.md` as one row ("Is this the purpose: ...?"), so it's asked once and not forgotten.

**"Show my setup"** shows this summary again. Changing a line never restarts setup.

## 5b. A Claude Project: its instructions

A Project's online chats never see this add-on. They get only the Project's own instructions, so the Bot Board has to be in there.
1. Run `powershell -NoProfile -ExecutionPolicy Bypass -File "<scripts>\project_text_v1.ps1" -Project "<folder>" -Real "<the smallest real test
   for this project, like: one real chapter, read by one real reader>"`. It writes `BotBoard\PROJECT_TEXT.md` and prints it. (Already there and the
   owner wants the newest: add `-Again`; a copy of the old one is kept.)
2. **With their yes**, hand that text to the Project word for word and ask it to put it in the Project's instructions, after what's
   already there. Older BotBoard text in there is replaced, not doubled. Use the tool this chat has for reporting to the Project.
3. **No such tool?** Give them the text in one block to copy, and one line: "Paste this in your Project's chat, with: Add this to the Project's
   instructions." (Or by hand: Project settings, General, Project instructions.)
4. Say in one line when it's in. Side chats that are already open need: "Read the Project's instructions again."

## 5c. "How do I add ChatGPT?" (or Gemini, or another AI)

They all work in the same folder, and `AGENTS.md` there sends them to the Bot Board. One AI at a time on the same job.
1. Run `powershell -NoProfile -ExecutionPolicy Bypass -File "<scripts>\link_ai_v1.ps1" -Project "<folder>" -For ChatGPT` (or `Gemini`, or `Other`). It prints the
   message for that AI, with their folder filled in. Give it word for word, in one block to copy. Never shorten it: it is what makes a chat that can't open
   the folder say so instead of guessing.
2. **ChatGPT, and they're at this computer?** Offer to open it. With a yes, add `-Open`: the ChatGPT app opens on the folder with the message typed in. They click
   Trust folder if it asks, and send. You never click or send it for them. On their phone? Say this part waits until they're at the computer.
3. **By hand:** ChatGPT: the desktop app (not "ChatGPT Classic"), choose **Codex**, Add new project, pick the folder. Gemini: **Google Antigravity** (it has a free
   plan), Create New Project, then Add Folder.
4. **Tell them what to look for:** the first line says **LINKED**, this project's name and the date of the newest note. Compare the date with the top of
   `CATCH_UP.md`. Another project's name? The app has the wrong folder open.
   - **NOT LINKED, or neither word:** that chat can't open the folder. It runs online, on a phone, or was started elsewhere. Say which, give the fix in one or two steps, and
     say an old chat can't be switched over: it has to be a new one, in the folder. Anything it said about the project may be a guess.
- **"Set up my project" or the install line pasted into ChatGPT or Gemini?** BotBoard is set up from Claude once; then they can join.
- Websites and phone apps can't open the folder. What they make can still count: save it in `BotBoard\Drop here`, and the next chat picks it up.
- They follow the same written rules, but the safety check and chat saving are Claude's only. (Codex chats are saved too.)
- Button names in these apps change: if one isn't there, look it up on that company's help pages, and say what you found.

## 6. Catch me up (any chat)

Read the start page, the newest catch-up note and the last few decisions. Answer in at most six
lines: the purpose, where things stand,
what's ruled out lately, and the next step. Offer more on request.
**Anything made elsewhere?** If the owner works on this in other places too (a Claude Project's pages, ChatGPT, a phone chat) and the notes
don't cover it, ask once: "Did you make or decide anything somewhere else since <last note>? Paste it, or put it in `Drop here`." Then write it down. **The first time after setup** (only the setup note is there), end with
one line: "Good things to say: 'Did we already try this?', 'Make that a rule', 'What's waiting for me?', 'This week'."

## 7. Lite mode (plain chat only)

1. Ask the same questions 2-3b in chat (no folder to read).
2. Write the start page in chat, filled in, and tell them: "Make a Claude Project for this, and paste this
   into its instructions. Refresh it by asking me for a new one now and then."
3. Every lite chat opens with: **"Lite mode: no saving, no safety checks."**
4. Repeat once: the desktop app gives the full version.
