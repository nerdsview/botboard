# BotBoard 0.1: start here

**What it is:** a Bot Board for your project. Every AI chat works from it: it keeps your decisions, the ideas you
dropped, lessons, notes between chats and every chat itself, and asks before risky steps.

**What the safety check covers:** file changes and commands on this computer, and sending through connected apps. It knows
the common ways to delete or send, not every possible one. It does **not** watch clicks or typing in a web browser; there,
the AI follows the same written rules only.

**You need:** the Claude desktop app (Windows for now) and a paid Claude plan. This is an early version: start with a project
you have a copy of, on your own computer rather than a work or school one.

**Stuck, or something looks wrong?** Reply to your welcome email and say what you see. A screenshot helps.

## Install (about 2 minutes)

1. **Download** the BotBoard zip (the link in your welcome email opens the download page). Leave it in your Downloads folder; no need to open it.
2. Open the **Claude desktop app**, go to the **Code** tab, and start a chat (any folder).
3. **Paste this and press Enter:**

   > Install BotBoard: unzip the BotBoard_addon zip in my Downloads folder to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it.

   Click **Allow** when Claude asks. When it says it's done, start a new chat.

## First use

Open a chat in your project's folder and say: **Set up my project.** It asks a few short questions and builds your
Bot Board inside that folder. After that, any new chat there starts from it. Say **Catch me up** any time.

BotBoard is on only in the projects you set up. There it adds about a second to each message, command and file change; chats
in your other folders aren't slowed down. **Always open chats in the project's main folder:** in one opened in a subfolder,
the safety check and chat saving are off.

**Useful words:**
- **To stop:** press the app's **Stop** button (or Esc), then say "Stop" and it tells you what's half-done.
- **"Put it back"** undoes a change it made to a file.
- **"Find ..."** searches everything the project has saved.

**Tips:**
- **"Did we already try this?"** It searches every saved chat (from any AI), your decisions and dropped ideas, and
  tells you what was tried, when, and how it went.
- **"Make that a rule from now on."** It goes on your list of rules, and every new chat is handed that list.
- **"Add that to lessons."** The mistake and its fix are written down; chats read lessons before similar work.
- **"Make me a helper for X."** You get a job card (say, a Fact-checker) any chat can take on: "Be the Fact-checker."

**Chats working together:**
- **"Leave a note for the next chat."** Every chat reads the newest note first.
- **"Pick up where the last chat stopped."** It reads that note and the last saved chat, then carries on.
- **"Message the other chat: tell it X."** Code-tab chats on one computer can message each other. Anything worth
  remembering also goes on the Bot Board.
- **"Have Codex work on this too."** Other AIs read the same Bot Board.
- Each chat writes its name on a job before starting it, so two chats never do the same job.

## Update or remove

- **Update:** download the new zip and paste the same install line again.
- **Turn it off for one project:** say "Turn off BotBoard here."
- **Remove:** in a Code chat, say "Remove the BotBoard add-on." Your Bot Board folders, saved chats and backups stay.

## Privacy

BotBoard keeps its files on this computer: in your project folder, in `Documents\BotBoard` (how you like to work) and in
`Documents\BotBoard backups` (weekly copies, which include your saved chats; the newest 8 are kept, and one is skipped, with a message, if the drive is nearly
full).
If your Documents folder is in OneDrive, those copies sync to OneDrive too. BotBoard
itself sends nothing anywhere. Your chats still go to Claude (or Codex) to be answered, the same as without BotBoard:
what a chat reads from your project, the AI company receives.

## Licence

BotBoard is free to use, also at work. You may change it and share it, but not use it to make a competing product. The full
terms are in the `LICENSE` file (PolyForm Shield 1.0.0).

BotBoard is made by NerdsView. It works with Claude but isn't made or endorsed by Anthropic, the company behind Claude.
