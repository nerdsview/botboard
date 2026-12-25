# BotBoard 0.1 by NerdsView

**A Bot Board for your project that every AI chat works from.** It keeps your decisions, the ideas you dropped, lessons,
notes between chats and every chat itself, so a new chat picks up where the last one stopped. It also asks before risky
steps, like deleting files or sending something.

It's free, and made for people who aren't programmers.

**You need:** a Windows PC, the Claude desktop app and a paid Claude plan. This is an early version: start with a project
you have a copy of, on your own computer rather than a work or school one.

## Install (about 2 minutes)

1. Open the **Claude desktop app**, go to the **Code** tab and start a chat in any folder.
2. **Copy this line, paste it into the chat and press Enter:**

   ```
   Install BotBoard: download https://github.com/nerdsview/botboard/releases/latest/download/BotBoard_addon.zip to my Downloads folder, unzip it to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it.
   ```

3. Click **Allow** when Claude asks. When it says it's done, start a new chat in your project's folder and say:
   **Set up my project.**

Want Claude to look before it installs? Paste this first: `Read the files at https://github.com/nerdsview/botboard and tell me in
plain words what BotBoard would do on my computer.`

## What it puts on your computer

- The add-on, in `Documents\BotBoard\addon`. It is on only in projects you set up.
- A `BotBoard` folder in each project you set up: plain text pages you can open and read, your saved chats (Claude's, and
  Codex's from the same folder), and copies of files from before they were changed.
- Three small files in each project you set up: `AGENTS.md` and `CLAUDE.md`, which tell every AI to use the Bot Board, and
  `.claude\settings.local.json`, which switches the add-on on there.
- `About you.md`, in `Documents\BotBoard`: how you like to work. It asks before writing it.
- Weekly copies of those projects, in `Documents\BotBoard backups`. If your Documents folder is in OneDrive, these sync there too.

It works through small PowerShell scripts that run when a chat starts, when you send a message, before Claude changes a
file or runs a command, and when a chat ends. They're all here to read, in [`botboard/scripts`](botboard/scripts).

**Privacy:** BotBoard itself sends nothing anywhere. Your chats still go to Claude to be answered, the same as without it. A saved
chat keeps everything that chat read, passwords too, so take care when you share or sync a project folder. If you use Git, BotBoard
leaves the saved chats out.

**Its limits:** the safety check knows the common ways to delete or send, not every possible one, and it doesn't watch
clicks or typing in a web browser.

## Good things to say

- **"Catch me up."**
- **"Did we already try this?"** It searches your saved chats, decisions and dropped ideas.
- **"Leave a note for the next chat."**
- **"Make that a rule from now on."**
- **"Put it back."** It undoes a change it made to a file.

More in [START_HERE.md](START_HERE.md). Stuck? Write to us at [nerdsview.com/contact](https://nerdsview.com/contact/).

## Update, turn off, remove

- **Update:** paste the install line again.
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
