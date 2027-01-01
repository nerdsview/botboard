# BotBoard 0.2: start here

**What it is:** a Bot Board for your project. Every AI chat works from it: it keeps your decisions, the ideas you
dropped, lessons, notes between chats and every chat itself, and keeps a copy before files change.

**It doesn't stop you with permission boxes.** Before a command that does more than look, BotBoard copies the project files that aren't in your last
backup yet, and carries on. (A very large batch, over 500 files or 200 MB: Claude is told to make a backup first.) When Claude is about to delete something there's no copy of, change one of your originals, or send something out, BotBoard sends it back once, to
Claude and not to you: do it a safer way, or go on if you asked for it. What a chat removes, it moves to `BotBoard\deleted`, so "Put it back" still works. It knows the common ways to do these, not every possible one.
Something you decided got lost from the Bot Board? The chat puts it back from a copy, or tells you in one line.

**What decides the rest is Claude's own permission setting.** Click the mode name under the message box: on **Auto**, Claude checks risky steps by itself
instead of asking you, and the app remembers that for the folder. BotBoard never changes that setting; it's your click. Files outside your project and clicks in
a web browser aren't copied or checked by BotBoard. Want its boxes back before steps that can't be undone? Say "Ask me more often."

**You need:** the Claude desktop app (Windows for now) and a paid Claude plan. **Nothing else to install:** no Python, Git or Node. BotBoard uses what's
already in Windows, and setup makes every page it needs. This is an early version: start with a project
you have a copy of, on your own computer rather than a work or school one.

**Stuck, or something looks wrong?** Write to us at https://nerdsview.com/contact/ (or reply to your
welcome email, if you got one) and say what you see. A screenshot helps.

## Install (about 2 minutes)

1. Open the **Claude desktop app**, go to the **Code** tab, and start a chat **in your project's folder**. Starting something
   new? Make an empty folder for it and start the chat there.
2. **Copy this line, paste it into the chat and press Enter:**

   > Install BotBoard: download https://github.com/nerdsview/botboard/releases/latest/download/BotBoard_addon.zip to my Downloads folder, unzip it to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it. If this chat can't save files on my own PC, and can't start Claude Code there, don't pretend to do it: tell me this chat can't install BotBoard, and that I need to open the Claude desktop app on my Windows PC, go to the Code tab, start a chat in my project's folder and paste this line there.

3. Click **Allow** when Claude asks. (Fewer clicks: first choose **Auto** under the message box.) Once it's installed, it asks to set up your
   project in that folder: say **yes** and answer a few short questions.
4. When it says it's done, open a **new chat in the same folder** and get going. BotBoard is on from that chat.

**Where things go:** `Documents\BotBoard` is the program itself, like any installed app. Your project stays in its own folder,
and its Bot Board goes inside that.

Already downloaded the zip yourself? Leave it in your Downloads folder and say: "Install BotBoard from the zip in my Downloads folder:
unzip it to Documents\BotBoard\addon, then follow INSTALL_FOR_CLAUDE.md inside it."

## Another project

Open a chat in that project's folder and say: **Set up my project.** It asks a few short questions and builds a
Bot Board inside that folder. After that, any new chat there starts from it. Say **Catch me up** any time.
Installing twice does no harm: it sees the projects you have, and asks if this folder is a new one or part of one of those.

**On a second computer?** If the project's folder syncs there (OneDrive, for example), open a chat in it and paste the install line. It finds the Bot Board and
switches BotBoard on; nothing is set up twice.

BotBoard is on only in the projects you set up. There it adds about a second to each message, command and file change; chats
in your other folders aren't slowed down. **Always open chats in the project's main folder:** in one opened in a subfolder,
the safety check and chat saving are off.

**Useful words:**
- **To stop:** press the app's **Stop** button (or Esc), then say "Stop" and it tells you what's half-done.
- **"Put it back"** undoes a change it made to a file.
- **"Find ..."** searches everything the project has saved.
- **"What's waiting for me?"** lists the few questions only you can answer, each with a suggested answer.
- **"This week"** gives a short summary of what got done, what was decided and what's stuck.
- **"Check my setup"** finds what isn't working and fixes what it can.

**Tips:**
- **It plans first, and builds when you say so.** Say "build it" (or ask for one thing) when you're ready. Say "keep planning" any time.
- **Ask a question and you get an answer;** nothing is changed for it. Ask for a change and it's made. If it isn't clear which one you mean, it asks.
- **"Did we already try this?"** It searches every saved chat (Claude's and Codex's), your decisions and dropped ideas, and
  tells you what was tried, when, and how it went.
- **"Make that a rule from now on."** It goes on your list of rules, and every new chat is handed that list.
- **"Add that to lessons."** The mistake and its fix are written down; chats read lessons before similar work.
- **"Use this website as a source."** It goes on your project's list of outside sources. When something needs looking up, every chat
  starts with the same ones, and writes down what it found so it isn't looked up twice.
- **"Be the Manager."** Every project has three helpers. Open a new chat and call on one: the **Manager** keeps the plan and says what's next, the
  **Admin** keeps the Bot Board tidy, the **Reviewer** gives a second opinion with fresh eyes.
- **"Make me a helper for X."** You get a job card (say, a Fact-checker) any chat can take on: "Be the Fact-checker."
- **"More."** Answers are short; this gets you the details.
- **"How sure: 3/5"** ends the answer to a hard question, with why and what would raise it. It counts what was checked, not how sure the AI
  feels. Low, or a big choice? It offers a second opinion.

**Chats working together:**
- **"Leave a note for the next chat."** Every chat reads the newest note first.
- **"Pick up where the last chat stopped."** It reads that note and the last saved chat, then carries on.
- **"Message the other chat: tell it X."** Code-tab chats on one computer can message each other. Anything worth
  remembering also goes on the Bot Board.
- Each chat writes its name on a job before starting it, so two chats don't do the same job.

## Add ChatGPT or Gemini

They work on the same project by opening **the same folder**. A page BotBoard put there (`AGENTS.md`) sends them to your Bot Board, so
they start with your plan, decisions and notes.

**In a Claude chat in your project's folder, say "How do I add ChatGPT?"** (or Gemini). It opens the ChatGPT app on your folder with a
message typed in, or gives you the message to paste. Press send, and look at the first line of the answer to that message:
- **LINKED**, with your project's name and the date of your newest note: it's reading your Bot Board.
- **NOT LINKED:** that chat can't open your folder. It says why, and what to do.
- **Neither?** Don't trust what it says about your project. It may be guessing from an older chat.

Later chats there don't say LINKED again: they open with your project's name, the last step and the next one.

You need that AI's own app and account; nothing else. By hand (then paste the message from that Claude chat): in the **ChatGPT** app, choose **Codex**, click Add new project and pick your project's folder. For Gemini, use the **Google Antigravity**
app (it has a free plan): Create New Project, then Add Folder.
- Websites and phone apps can't open the folder. Save what you made there in `BotBoard\Drop here`, and the next chat reads it.
- They follow the same written rules, but the safety check works in Claude only. Give a job to one AI at a time.

## Not working? Why, and how to fix it

| What you see | Why | Fix |
|---|---|---|
| You paste the install line and Claude says it can't, or only talks about it | That chat is online (a website, a phone, or the app's normal chat), so it can't reach your PC | On your PC, open the Claude app, go to the **Code** tab, start a chat in your project's folder and paste it there |
| "Set up my project" gets a general answer about projects | BotBoard isn't installed yet, or it's the same kind of online chat | The same: the **Code** tab on your PC. Not installed yet? Paste the install line there first |
| A chat doesn't know your project | It was started in another folder, or online | Start a new chat in the project's main folder, and say "Check my setup" |
| You pasted the linking message into ChatGPT or Gemini, and its first line isn't LINKED | It can't open the folder, and may be guessing | Say "How do I add ChatGPT?" in a Claude chat in the folder, and use a **new** chat in the app it names. An old chat can't be switched over |
| It installs, but new chats don't mention BotBoard, on a work or school PC | Some of them block the small programs it runs on | Use your own PC, or ask whoever looks after that one |
| You're asked for permission all the time | Those boxes are Claude's own. BotBoard shows none (from version 0.2.3; a box that starts with "BotBoard:" means you have an older one) | Say "Update BotBoard". Then click the mode name under the message box and choose **Auto**: Claude then checks risky steps by itself, and the app remembers it for that folder. Grayed out? Choose "Accept edits" |
| You're on your phone | Phone chats can't open the folder by themselves | Do this part at your PC, or use a Claude Project with BotBoard's instructions in it, while your PC is on |

## In a Claude Project

Set BotBoard up in the folder the Project works in. A Project's online chats only see the Project's own instructions, so setup offers
to add BotBoard's part to them. Say yes, and they follow the same main rules. Forgot it? Say "Give my Project its
BotBoard instructions."

## Update or remove

- **Update:** in a Code chat, say "Update BotBoard" (on version 0.2.1 or older, paste the install line again). Your projects are brought up to date at their next chat: pages you never changed get the new
  version (a copy of the old one is kept), and what you changed stays yours. Not sure you need to? Ask "Is there a newer BotBoard?"
  In a Claude Project, say there afterwards: "Give my Project its newest BotBoard instructions."
- **Turn it off for one project:** say "Turn off BotBoard here." It also offers to take out the two pages it added to
  the project folder (`AGENTS.md` and `CLAUDE.md`), which tell every AI to use the Bot Board.
- **Remove:** in a Code chat, say "Remove the BotBoard add-on." Your Bot Board folders, saved chats and backups stay.

## Privacy

BotBoard keeps its files on this computer: in your project folder, in `Documents\BotBoard` (how you like to work) and in
`Documents\BotBoard backups`. While a chat is open, small notes about it, with your latest messages, are in Windows' own folder for temporary files. A backup is made on each day you use it, before a long chat is condensed, and when a chat ends with new work in it (if the last one is over three hours
old), with your saved chats in it.
It keeps one a day for a week and one a week for a month, and skips one, with a message, if the drive is nearly full. Big files that
didn't change (5 MB and up) are kept once instead of in every backup; "Put it back" finds them.
Want one zip with everything in it, to keep somewhere else? Say "Make a full backup."
If your Documents folder is in OneDrive, those copies sync to OneDrive too.

**Copies.** `BotBoard\copies` holds the older versions of your project's files. They stay until you clear them; after 90 days BotBoard offers to.
Files from outside your project are never copied into it by the safety check.

**Saved chats can hold private things.** A saved chat keeps everything the chat read, so if Claude opened a file with a password in
it, the password is in the saved chat. They're in your project's `BotBoard\saved_chats` folder: if the project folder syncs or you
share it, they go along. If you use Git, BotBoard leaves them out. Codex chats from the same folder are saved too.

BotBoard itself sends nothing anywhere. Only when you ask if there's a newer version, or for the update itself, does it use its public download page, and
it sends nothing about you or your project. Your chats still go to Claude (or Codex) to be answered, the same as without BotBoard:
what a chat reads from your project, the AI company receives.

## Licence

BotBoard is free to use, also at work. You may change it and share it, but not use it to make a competing product. The full
terms are in the `LICENSE` file (PolyForm Shield 1.0.0).

BotBoard is made by NerdsView. It works with Claude but isn't made or endorsed by Anthropic, the company behind Claude.
