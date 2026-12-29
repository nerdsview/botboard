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

1. **Put the add-on in its place:** `<Documents>\BotBoard\addon`, with this file directly in `addon`, not one folder deeper.
   `<Documents>` is the person's real Documents folder: `[Environment]::GetFolderPath('MyDocuments')` in PowerShell gives it (often
   inside OneDrive, not `C:\Users\<name>\Documents`).
   - **You were given a zip, or a web address for one:** download it to their Downloads folder if needed, only from the address they
     gave you. Zips on the computer: the name starts with `BotBoard_addon`; if there are more, use the newest. Unzip it there. `addon`
     was there before? Then this is an update: unzip over it.
   - **It's unzipped already** (you are reading this inside `addon`): in the right place, leave it; anywhere else, copy it there and use that one.
   - Never touch anything else in `<Documents>\BotBoard`: it holds the person's own settings.
   - **Then, both ways, run this** (it takes away files an older version left in `addon`, and does nothing on a new install). Fill in only
     the two paths. No zip to be found any more? Skip it.

     ```powershell
     $zip = '<the zip>'; $addon = '<the addon folder>'
     Add-Type -AssemblyName System.IO.Compression.FileSystem
     $r = [IO.Compression.ZipFile]::OpenRead($zip); $keep = @($r.Entries | ForEach-Object { $_.FullName.Replace('/', '\') }); $r.Dispose()
     $root = (Get-Item -LiteralPath $addon).FullName.TrimEnd('\')
     if ((Split-Path $root -Leaf) -ne 'addon') { 'STOP: that is not the addon folder; nothing was removed' }
     elseif ($keep -contains 'INSTALL_FOR_CLAUDE.md' -and (Test-Path -LiteralPath "$root\INSTALL_FOR_CLAUDE.md")) {
       Get-ChildItem -LiteralPath $root -Recurse -File -Force | Where-Object { $keep -notcontains $_.FullName.Substring($root.Length + 1) } | ForEach-Object { "removed $($_.Name)"; Remove-Item -LiteralPath $_.FullName -Force }
     }
     'addon is tidy'
     ```
2. **Find the `claude` command.** Try `claude --version`. If that fails, use the newest `claude.exe` under
   `%LOCALAPPDATA%\Claude*\**\claude-code\` (the desktop app's own copy). If neither works, skip to step 4's fallback.
3. **Add and install** (use the full path of the `addon` folder, in quotes):
   - `claude plugin marketplace add "<Documents>\BotBoard\addon"`
     - If it says `botboard-local` already exists: `claude plugin marketplace update botboard-local`.
   - `claude plugin install botboard-setup@botboard-local`
     - If it says already installed, this is an update: `claude plugin marketplace update botboard-local`, then
       `claude plugin update botboard-setup@botboard-local`. (Projects run the full add-on straight from `addon`, so step 1 updated them.)
   - If `claude plugin marketplace list` shows `botboard-local` coming from GitHub, Claude fetches BotBoard by itself: skip
     step 1, run `claude plugin marketplace update botboard-local`, then `claude plugin update botboard-setup@botboard-local`.
4. **Check:** `claude plugin list` shows `botboard-setup@botboard-local`, with the version that
   `<addon>\botboard-setup\.claude-plugin\plugin.json` gives, and it is not disabled. If it is disabled:
   `claude plugin enable botboard-setup@botboard-local`.
   - **Fallback** (step 2 or 3 failed): say "One step needs you. Type these two lines into this chat, one at a
     time:" and give `/plugin marketplace add "<the addon path>"` and `/plugin install botboard-setup@botboard-local`,
     each in its own box. Say briefly what failed. Then go on to step 5; it works without this.
5. **Now set up their project, in this same chat.** Installing puts nothing in the project folder, and the person expects it to.
   So don't stop at "installed", and don't send them to a new chat for this. `<here>` is the folder this chat is open in.
   - **New install, first say where things are**, before the question, so the question comes last: "BotBoard is installed. The BotBoard
     folder in your Documents is the program itself, like any installed app. Your project stays in its own folder, and its Bot Board goes inside that."
   - **`<here>\BotBoard\START_PAGE.md` exists:** it's set up already. Say "BotBoard is updated. New chats in your projects use it, and bring the project's pages up to date;
     nothing to set up again," and stop.
   - **`<here>` can't be a project** (a whole drive, the person's own user folder, Desktop, Documents or Downloads itself, a
     temporary folder, or `<Documents>\BotBoard` and anything in it): for an update, say the sentence above and stop. For a new
     install, ask: "Where's your project? Point me at the folder, or say 'new'."
   - **Any other folder, also an empty one:** ask: "Next, your project. Shall I set it up in this folder,
     **<the folder's name>**? (Yes / another folder / not now)" On an update, put "BotBoard is updated." in front.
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
