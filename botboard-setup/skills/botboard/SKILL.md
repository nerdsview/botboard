---
name: botboard
description: Starts BotBoard in a project. Use when the person says "Set up my project", "Set up BotBoard", "Turn on BotBoard here", "Turn off BotBoard here" or "Remove the BotBoard add-on". If this chat began with a "BotBoard found" note, BotBoard is already on here, so use the nerdsview setup skill for setup questions.
---

# Start BotBoard in a project

BotBoard is switched on for one project at a time, so chats in other folders aren't slowed down. The person is smart but
not technical: plain words, one short line per step, no commands shown unless they ask.

**The add-on's folder** (`<addon>` below): run this in PowerShell exactly as it is, never guess the path:

`$b = if ($env:NERDSVIEW_HOME) { $env:NERDSVIEW_HOME } else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'BotBoard' }; $c = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }; $a = @((Join-Path $b 'addon'), (Join-Path $c 'plugins\marketplaces\botboard-local')) | Where-Object { Test-Path "$_\botboard\scripts\turn_on_v1.ps1" } | Select-Object -First 1; if ($a) { $a } else { 'False' }`

If it says False: say "BotBoard's files are missing. Please install it again from the start page," and stop.

## "Set up my project" or "Turn on BotBoard here"

1. Ask, unless they already said: "Where's your project? This folder (<name>), another one, or a new one?"
   For a new one, suggest `Documents\<name>` and create it after they confirm. Never a whole drive, the Documents
   folder itself, or the add-on's own folder.
2. Switch it on: `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\turn_on_v1.ps1" -Project "<folder>"`.
   If it prints PROBLEM, say what it says in plain words and stop.
3. Read `<addon>\botboard\skills\setup\SKILL.md` and follow it from section 0; section 1 is already answered.
4. This chat started before BotBoard was on, so its safety check and chat saving are not running here yet. Do setup
   only, and end with: "Open a new chat in this folder to start working. BotBoard is on from that chat."

## "Turn off BotBoard here"

Run the same script with `-Off` added. Say that the Bot Board folder and its files stay, and that new chats there no
longer get the safety check, saving or backups. If it prints STILL THERE, say: "Two pages in your project folder still tell
every AI to use the Bot Board. Take them out too?" With a yes, do what it says. Turning BotBoard on again puts them back.

## "Remove the BotBoard add-on"

Follow "Removing" in `<addon>\INSTALL_FOR_CLAUDE.md`.
