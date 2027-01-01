---
name: put-it-back
description: BotBoard undo. Use when the owner says "put it back", "undo that", "restore", "make a full backup", or wants an earlier version of a file in a project with a Bot Board (a BotBoard folder).
---

# Put it back

BotBoard keeps a copy of a file before it changes it, in `BotBoard\copies\<date>\`. Each copy is named after
the file's path (`\` replaced by `__`), then the time it was taken, then its own ending
(`Drafts__chapter10__141402.txt`). Very long names are shortened to the file name, a short code and the time. `BotBoard\guard_log.txt` lists
every copy ("copy kept: <file> -> <copy>", or "safety copy: ..." for a file that a command might have changed without naming it).

1. **Find it.** If the owner named a file, find its newest copy. If not, take the most recent "copy kept" line
   in `guard_log.txt` that isn't about a `BotBoard\` page (those are notes) and whose copy differs from the file as it is now. **One change can cover many files:** if a line "one change, 13 files (their copies follow)" stands above it,
   those 13 copies belong together, and "put it back" means all of them. Read the clock. **A copy's time is in its name** (`__141402` = 2:14:02 PM) and its date
   is the folder's name (`20261219`); the file's own date is the original's, so ignore it. A `_2` after the
   time means two copies in the same second; `_2` is the later one.
2. **Say what you found, in one line, and ask:** "The copy of `Drafts\chapter10.txt` from 2:14 PM today (before
   my last change). Put it back?" For a change to many files, ask once: "At 2:14 PM I changed 13 files in `Drafts`. Put all 13 back?"
   (compare each with its copy first and leave out the ones that didn't change). If several copies fit, list up to three with times; aim for the one before
   the change the owner means.
3. **On a yes:** first keep a copy of the file as it is now (same folder and naming), then copy the old version
   over it. If the file was deleted, restore it to its old place.
   BotBoard often keeps a copy without asking, so look in the log even if there was no question. No "copy kept" line for the file? Look for its newest "safety copy" line. A deleted folder comes back from the daily backup, plus the safety copies of what was newer.
4. **Say what you did:** "Put back `Drafts\chapter10.txt` as it was at 2:14 PM. Today's version is kept too."
5. Add a catch-up note. Never delete copies.

**Something a chat took away instead of deleting it** is in `BotBoard\deleted\<date>\`, under its old path. Look there first for a deleted file or folder, and move it back.

## From a backup (no copy, a deleted folder, "everything as it was on Tuesday")

No copy? Say so plainly, and look in the backups. Always use the restore step, never unzip by hand: big files that didn't change are in an
earlier zip than the one you open, and the step brings those along. It only fills a new folder; the project isn't touched.
1. `powershell -NoProfile -ExecutionPolicy Bypass -File "<..\..\scripts\restore_v1.ps1 from this file>" -Project "<project folder>" -List`
   shows the backups, newest first (the project's folder was renamed or moved? The older ones are under its old name in `<Documents>\BotBoard backups`:
   use `-Folder "<that folder>"` instead of `-Project`); the date and time are in the name (`_2026-12-26_0914` = 9:14 AM that day).
2. Get one file (`-File "Drafts\chapter10.txt"`, a `*` stands for anything) or everything (leave `-File` out) into a new folder, like
   `<Documents>\BotBoard restored\<project> 2026-12-26`: the same command with `-To "<that folder>" -Zip "<name>"` instead of `-List`.
   It says how many files came out, and which didn't: pass that on as it is.
3. Show the owner what's there and ask what goes back. For each file that does: keep a copy of today's version first (as above), then copy
   the old one over it. Never replace the whole project folder in one go.
4. **One zip with everything in it** (to keep elsewhere, or to move to another computer): run `backup_v1.ps1` in the same scripts folder with
   `-Project "<project folder>" -Force -Full`. It prints nothing: `BotBoard\backup_status.json` says if it worked (`ok`) and where the zip is (`file`).
   Tell the owner both.
