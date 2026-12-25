# Installing the BotBoard add-on (instructions for Claude)

The person asked you to install, update or remove BotBoard. Do the steps below yourself; the person only clicks **Allow**
when asked. Talk to them in plain words, one short line per step. Show no commands unless they ask. Do nothing not listed.

**How it works:** a tiny part (`botboard-setup`) is there in every chat and does one thing: "Set up my project". The full
add-on (`nerdsview`) is switched on for each project by setup, never for every chat, because it adds about a second to
each step. So never install or enable `nerdsview` yourself.

## Installing or updating

1. **Unzip.** Already unzipped, and you are reading this inside `addon`? First check that `addon` is in the right place:
   `[Environment]::GetFolderPath('MyDocuments')` in PowerShell gives the person's Documents folder, which is often inside
   OneDrive, not `C:\Users\<name>\Documents`. If `addon` is anywhere else, copy it to `<Documents>\BotBoard\addon` and use that
   one from here on. Then go to the tidy step below. Otherwise: you were pointed at a zip whose name starts with
   `BotBoard_addon` (if more than one, use the newest), or at a web address for it: then download it to the person's
   Downloads folder first, only from the address they gave you. Unzip it to `<Documents>\BotBoard\addon`, so that this file
   sits directly in `addon`, not one folder deeper. `<Documents>` is the person's Documents folder (in PowerShell:
   `[Environment]::GetFolderPath('MyDocuments')`). If `addon` was there before, this is an update: unzip over it.
   Never touch anything else in `<Documents>\BotBoard`: it holds the person's own settings.
   - **Then always run this** (it takes away files an older version left in `addon`, and does nothing on a new install). Fill in
     only the two paths:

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
   `%LOCALAPPDATA%\Claude*\**\claude-code\` (the desktop app's own copy). If neither works, skip to step 5's fallback.
3. **Add and install** (use the full path of the `addon` folder, in quotes):
   - `claude plugin marketplace add "<Documents>\BotBoard\addon"`
     - If it says `botboard-local` already exists: `claude plugin marketplace update botboard-local`.
   - `claude plugin install botboard-setup@botboard-local`
     - If it says already installed: that's fine. Projects run the add-on straight from `addon`, so step 1 updated them.
   - If `claude plugin marketplace list` shows `botboard-local` coming from GitHub, Claude fetches BotBoard by itself: skip
     step 1, run `claude plugin marketplace update botboard-local`, then `claude plugin update botboard-setup@botboard-local`.
4. **Check:** `claude plugin list` shows `botboard-setup@botboard-local` and it is not disabled. If it is disabled:
   `claude plugin enable botboard-setup@botboard-local`.
5. **Tell the person.** New install: "BotBoard is installed. Start a new chat in your project's folder and say:
   **Set up my project.**" Update: "BotBoard is updated. New chats in your projects use it; nothing to set up again."
   - **Fallback** (step 2 or 3 failed): say "One last step needs you. Type these two lines into this chat, one at a
     time:" and give `/plugin marketplace add "<the addon path>"` and `/plugin install botboard-setup@botboard-local`,
     each in its own box, then the sentence above. Say briefly what failed.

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
