# Installing the BotBoard add-on (instructions for Claude)

The person asked you to install, update or remove BotBoard. Do the steps below yourself; the person only clicks **Allow**
and answers a few short questions. Talk to them in plain words, one short line per step. Show no commands unless they ask. Do nothing not listed.

**How it works:** a tiny part (`botboard-setup`) is there in every chat and does one thing: "Set up my project". The full
add-on (`nerdsview`) is switched on for each project by setup, never for every chat, because it adds about a second to
each step. So never install or enable `nerdsview` yourself.

## Installing or updating

**Is this chat running online** (a cloud chat, not on the person's own computer)? Then BotBoard can't get onto their PC from here. If you can start
Claude Code on their PC (a Claude Project often can), do the steps there. If not, say: "This chat can't install BotBoard, because it runs online and can't
reach your PC. On your PC, open the Claude desktop app, go to the Code tab, start a chat in your project's folder, and paste the line there." Then stop.

**Not Claude?** (ChatGPT, Codex, Gemini or another AI.) Install nothing. Say: "BotBoard is installed from Claude, because its safety check and chat saving
run there. On your PC, open the Claude desktop app, go to the Code tab, start a chat in your project's folder, and paste the line there. After that, this
app can work on the same project: say 'How do I add ChatGPT?' in that Claude chat." Then stop.

**On a Mac (or Linux)?** Check first. BotBoard's own steps are Windows programs, so stop before downloading or installing anything and say:
"BotBoard works on Windows PCs for now. A Mac version is planned. I haven't installed anything."

The person asked for this install and clicks **Allow** for every command, so use as few as you can: only what's below, no going through the add-on's
files or comparing versions first. Something looks wrong all the same? Say so.

1. **Put the add-on in its place:** `<Documents>\BotBoard\addon`, with this file directly in `addon`, not one folder deeper.
   `<Documents>` is the person's real Documents folder: `[Environment]::GetFolderPath('MyDocuments')` in PowerShell gives it (often
   inside OneDrive, not `C:\Users\<name>\Documents`).
   - **You were given a zip, or a web address for one:** download it to their Downloads folder if needed, only from the address they
     gave you, and unzip it there, in one command. On the computer already: `Downloads\BotBoard_addon*.zip`, the newest. `addon`
     was there before? Then this is an update: unzip over it. (It says a file is in use? Step 2 puts that right.)
   - **It's unzipped already** (you are reading this inside `addon`): in the right place, leave it; anywhere else, copy it there and use that one.
   - Never touch anything else in `<Documents>\BotBoard`: it holds the person's own settings.
2. **Run this one command.** It checks every file against the zip, takes away what an older version left in `addon`, adds the small part
   to Claude (or updates it), and checks the result. No zip to be found any more? Leave `-Zip` out.

     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\install_v1.ps1" -Zip "<the zip>"
     ```
   - Two **OK** lines: go on. The second says whether this was a new install or an update. A **PROBLEM** line: do what stands after its arrow. It says to
     run the command again? Then no step 3 before both lines say OK. Else say briefly what failed and go on to step 3; that works without it.
3. **Now set up their project, in this same chat.** Installing puts nothing in the project folder, and the person expects it to.
   So don't stop at "installed", and don't send them to a new chat for this. `<here>` is the folder this chat is open in.
   - **New install, first say where things are**, before the question, so the question comes last: "BotBoard is installed. The BotBoard
     folder in your Documents is the program itself, like any installed app. Your project stays in its own folder, and its Bot Board goes inside that."
   - **`<here>\BotBoard\START_PAGE.md` exists:** run `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\turn_on_v1.ps1" -Project "<here>"`
     (it switches BotBoard on for this folder if it wasn't, as on a second PC).
     - It prints **ALREADY SET UP**: say "BotBoard is up to date and on here. Open a new chat in this folder and say: Catch me up. (New chats bring the project's
       pages up to date; nothing to set up again.)" Is this a Claude Project's folder? Add: "Then say there: Give my Project its newest BotBoard instructions." Stop.
     - It says setup **stopped halfway**: go on as it says. **PROBLEM**: say it in plain words and stop.
   - **`<here>` can't be a project** (a whole drive, the person's own user folder, Desktop, Documents or Downloads itself, a
     temporary folder, or `<Documents>\BotBoard` and anything in it): for an update, say the sentence above and stop. For a new
     install, ask: "Where's your project? Point me at the folder, or say 'new'."
   - **Any other folder, also an empty one.** Which projects do they have already? `turn_on_v1.ps1 -List` shows the folders (leave out ones it calls "not there now"):
     - **None:** ask: "Next, your project. Shall I set it up in this folder, **<the folder's name>**? (Yes / another folder / not now)"
     - **They have some:** ask: "You already use BotBoard for **Pottery** and **Book**. This folder is **<its name>**. Is it: 1. a new project (it gets its
       own Bot Board) · 2. part of one of those · 3. not now?" On an update, put "BotBoard is updated." in front.
       1 = set it up here. 2 = never a second Bot Board for the same project: say "Then keep working in that project's folder: every chat and every AI
       opened there shares the same Bot Board. In the app: Code tab, new chat, folder `<its folder>`." Files in this folder? Offer to copy them there; only with a yes, never over a file
       with the same name.
   - **With a folder agreed:** follow `<addon>\botboard-setup\skills\botboard\SKILL.md`, "Set up my project", from its step 2.
   - **Not now:** "OK. Any time, open a chat in your project's folder and say: **Set up my project.**"

## Removing

1. Say what will happen: "This turns BotBoard off in every project and removes the add-on. Your Bot Board folders, saved
   chats and backups all stay. OK?" Wait for a yes.
2. List the projects: `powershell -NoProfile -ExecutionPolicy Bypass -File "<addon>\botboard\scripts\turn_on_v1.ps1" -List`.
   For each one, run the same script with `-Project "<folder>" -Off`. If it prints STILL THERE, tell the person those pages
   still send every AI to the Bot Board, and offer to take them out (it says how). A folder that's gone or on an unplugged drive:
   skip it and say so.
3. `claude plugin uninstall botboard-setup@botboard-local`, then `claude plugin marketplace remove botboard-local`.
4. Offer to delete the `addon` folder; only with a yes. Leave the rest of `<Documents>\BotBoard` (how they like to work)
   and `<Documents>\BotBoard backups` alone, and say where they are.

Never: upload the zip anywhere, change any other Claude setting, or turn off permission prompts.
