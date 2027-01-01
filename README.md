# BotBoard 0.2 by NerdsView

**A Bot Board for your project that every AI chat works from.** It keeps your decisions, the ideas you dropped, lessons,
notes between chats and every chat itself, so a new chat picks up where the last one stopped. It keeps a copy
before files change, and doesn't stop you with permission boxes of its own.

It's free, and made for people who aren't programmers.

**You need:** a Windows PC, the Claude desktop app and a paid Claude plan. Nothing else to install: no Python, Git or Node. This is an early version: start with a project
you have a copy of, on your own computer rather than a work or school one.

## Install (about 2 minutes)

1. Open the **Claude desktop app**, go to the **Code** tab and start a chat **in your project's folder**. Starting something new?
   Make an empty folder for it and start the chat there.
2. **Copy this line, paste it into the chat and press Enter:**

   ```
   Install BotBoard: download https://github.com/nerdsview/botboard/releases/latest/download/BotBoard_addon.zip to my Downloads folder, unzip it to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it. If this chat can't save files on my own PC, and can't start Claude Code there, don't pretend to do it: tell me this chat can't install BotBoard, and that I need to open the Claude desktop app on my Windows PC, go to the Code tab, start a chat in my project's folder and paste this line there.
   ```

3. Click **Allow** when Claude asks. Once it's installed, it asks to set up your project in that folder: say **yes** and answer a
   few short questions.
4. When it says it's done, open a **new chat in the same folder** and get going.

For another project later, open a chat in its folder and say: **Set up my project.**

Want Claude to look before it installs? Paste this first: `Read the files at https://github.com/nerdsview/botboard and tell me in
plain words what BotBoard would do on my computer.`

## What it puts on your computer

- The add-on itself, in `Documents\BotBoard\addon`, like any installed program. Your projects stay in their own folders, and it is
  on only in the ones you set up.
- A `BotBoard` folder in each project you set up: plain text pages you can open and read, your saved chats (Claude's, and
  Codex's from the same folder), and copies of files from before they were changed.
- Three small files in each project you set up: `AGENTS.md` and `CLAUDE.md`, which tell every AI to use the Bot Board, and
  `.claude\settings.local.json`, which switches the add-on on there.
- `About you.md`, in `Documents\BotBoard`: how you like to work. Chats add what you tell them, and say so.
- Backups of those projects, in `Documents\BotBoard backups`: one on each day you use it, one before a long chat is condensed, and
  one when a chat ends with new work in it (if the last one is over three hours old). It
  keeps one a day for a week and one a week for a month; big files that didn't change are kept once. If your Documents folder is in OneDrive, these sync there too.

It works through small PowerShell scripts that run when a chat starts, when you send a message, before Claude changes a
file or runs a command, and when a chat ends. They're all here to read, in [`botboard/scripts`](botboard/scripts).

**Privacy:** BotBoard itself sends nothing anywhere. Only when you ask if there's a newer version, or for the update itself, does it use its public
download page. Your chats still go to Claude to be answered, the same as without it. A saved
chat keeps everything that chat read, passwords too, so take care when you share or sync a project folder. If you use Git, BotBoard
leaves the saved chats out.

**Its limits:** BotBoard knows the common ways to change or delete files, not every possible one. It doesn't copy files outside your
project, and it doesn't watch a web browser. What Claude may do is decided by Claude's own permission setting, which is yours to choose.

## Good things to say

- **"Catch me up."**
- **"Build it."** It plans with you first and builds when you say so.
- **"Did we already try this?"** It searches your saved chats, decisions and dropped ideas.
- **"Leave a note for the next chat."**
- **"Use this website as a source."** Every chat then looks things up in the same places, and writes down what it found.
- **"What's waiting for me?"** and **"This week."**
- **"Be the Manager."** Or the Admin, or the Reviewer, for a second opinion.
- **"Make that a rule from now on."**
- **"Put it back."** It undoes a change it made to a file.
- **"Check my setup."** It finds what isn't working and fixes what it can.

**ChatGPT or Gemini too?** They work on the same project by opening the same folder. Say "How do I add ChatGPT?" in a Claude chat in your
project's folder.

**Not working?** It's nearly always the kind of chat: websites and phone chats can't reach your project's folder. The reasons and fixes are in
[START_HERE.md](START_HERE.md#not-working-why-and-how-to-fix-it).

**In a Claude Project?** Setup offers to add BotBoard's part to the Project's instructions, so its online chats follow the same main rules.

More in [START_HERE.md](START_HERE.md). Stuck? Write to us at [nerdsview.com/contact](https://nerdsview.com/contact/).

## Update, turn off, remove

- **Update:** say "Update BotBoard" in a Code chat (on 0.2.1 or older, paste the install line again). Projects you set up are brought up to date at their next chat; what you changed stays yours.
- **Turn it off for one project:** say "Turn off BotBoard here."
- **Remove it:** say "Remove the BotBoard add-on." Your Bot Board folders, saved chats and backups stay.

## If you use Claude Code commands

This also works, and needs [Git for Windows](https://git-scm.com/downloads/win):

```
/plugin marketplace add nerdsview/botboard
/plugin install botboard-setup@botboard-local
```

Install only `botboard-setup`. It switches the full add-on on for each project you set up, so your other chats stay fast.

---

BotBoard is made by [NerdsView](https://nerdsview.com). It works with Claude but isn't made or endorsed by Anthropic, the
company behind Claude.

**Licence:** PolyForm Shield 1.0.0. BotBoard is free to use, also at work. You may change it and share it, but not use it to make a
competing product. The full terms are in [LICENSE](LICENSE).
