---
name: botboard
description: Starts BotBoard in a project. Use when the person says "Set up my project", "Set up BotBoard", "Turn on BotBoard here", "Turn off BotBoard here" or "Remove the BotBoard add-on"; and, in any chat, "Check my setup", "Is BotBoard working?", "Fix BotBoard", "Is there a newer BotBoard?", "Update BotBoard" or "How do I link ChatGPT to my project?" (or Gemini). If this chat began with a "BotBoard found" note, BotBoard is already on here, so use BotBoard's own "setup" skill for setup questions (but this one for "Check my setup").
---

# Start BotBoard in a project

BotBoard is switched on for one project at a time, so chats in other folders aren't slowed down. The person is smart but
not technical: plain words, one short line per step, no commands shown unless they ask.

**The add-on's folder** (`<addon>` below): run this in PowerShell exactly as it is, never guess the path:

`$b = if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' }; $c = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }; $a = @((Join-Path $b 'addon'), (Join-Path $c 'plugins\marketplaces\botboard-local')) | Where-Object { Test-Path "$_\botboard\scripts\turn_on_v1.ps1" } | Select-Object -First 1; if ($a) { $a } else { 'False' }`

If it says False: say "BotBoard's files are missing. Please install it again from the start page," and stop.
**No PowerShell, or this chat runs online** (not on the person's own PC)? Don't act as if it worked. Say: "BotBoard can't start in this chat, because it
runs online and can't reach your project's folder. On your PC, open the Claude app, go to the Code tab, start a chat in that folder and say it again there." Then stop.

## "Set up my project" or "Turn on BotBoard here"

1. Ask, unless they already said: "Where's your project? This folder (<name>), another one, or a new one?"
   For a new one, suggest `Documents\<name>` and create it after they confirm. Never a whole drive, the Documents or
   Desktop folder itself, or the add-on's own folder (`Documents\BotBoard`).
   **Do they have projects already?** `turn_on_v1.ps1 -List` (in `<addon>\botboard\scripts`) shows the folders; leave out ones it calls "not there now". This folder isn't on
   it? Ask, in the same question: "You already use BotBoard for **Pottery** and **Book**. Is this 1. a new project, with its own Bot Board, or 2. part of one of
   those?" With 2: never a second Bot Board for the same project. Say: "Then keep working in that project's folder (`<its folder>`): every chat and every AI
   opened there shares the same Bot Board." Offer to copy this folder's files there (only with a yes, never over a file with the same name), and stop.
2. Switch it on: `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\turn_on_v1.ps1" -Project "<folder>"`.
   If it prints PROBLEM, say what it says in plain words and stop. (It names a folder above this one that has a Bot Board? Suggest opening the chat
   there. Only if this really is a separate project: run it again with `-Separate` added.)
   **If it prints ALREADY SET UP, stop here:** "Your Bot Board is on again, with everything in it. Open a new chat in this folder and say: Catch me up."
   Never set it up again or copy pages over it: that would wipe their notes.
3. Read `<addon>\botboard\skills\setup\SKILL.md` and follow it from section 0; section 1 is already answered.
4. This chat started before BotBoard was on, so its safety check and chat saving are not running here yet. Do setup
   only. Its summary (section 5) ends by asking for a new chat in this folder; add nothing after that.

## "Check my setup" or "Is there a newer BotBoard?"

1. Run `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\check_v1.ps1" -Project "<this chat's folder>"`. Add
   `-Online` only when they asked about a newer version: it looks at BotBoard's public download page and sends nothing about them.
2. Each FIX line says what to do after its arrow. Do the ones you can, one at a time, then run the check again. Ask first before
   turning BotBoard on in a folder, or changing a page of theirs. Never fix by deleting.
3. Tell them in at most five short lines, no commands: what works, what you fixed, what is left for them and exactly how. All fine?
   > **BotBoard is working here.** Your notes load in new chats, your chats are being saved, and the newest backup is from today and opens.
4. Pass on a NOTE only if it matters to them. Never call something fixed until the second check says OK.
5. A newer version is out: say so and offer to update now.

## "Update BotBoard"

Run `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\install_v1.ps1" -Update`: it gets the newest version from BotBoard's own
download page, puts it in place and checks it. (No such file? This one is older: use the install line that "Is there a newer BotBoard?" prints.) Two OK lines:
"BotBoard is updated to <version>. New chats use it, and bring your projects' pages up to date." Do they use a Claude Project? Add: "In that Project, say: Give my
Project its newest BotBoard instructions." A PROBLEM line: do what stands after its arrow, or say it in plain words.

## "How do I link ChatGPT to my project?" (or Gemini, or a chat that answered NOT LINKED)

Ask which project, unless they said or this folder has a `BotBoard` folder. Then follow part 5c of `<addon>\botboard\skills\setup\SKILL.md`.

## "Turn off BotBoard here"

Run the same script with `-Off` added. Say that the Bot Board folder and its files stay, and that new chats there no
longer get the safety check, saving or backups. If it prints STILL THERE, say: "Two pages in your project folder still tell
every AI to use the Bot Board. Take them out too?" With a yes, do what it says. Turning BotBoard on again puts them back.

## "Remove the BotBoard add-on"

Follow "Removing" in `<addon>\INSTALL_FOR_CLAUDE.md`.
