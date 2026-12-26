---
name: put-it-back
description: BotBoard undo. Use when the owner says "put it back", "undo that", "restore", or wants an earlier version of a file in a project with a Bot Board (a BotBoard folder).
---

# Put it back

BotBoard keeps a copy of a file before it changes it, in `BotBoard\copies\<date>\`. Each copy is named after
the file's path (`\` replaced by `__`), then the time it was taken, then its own ending
(`Drafts__chapter10__141402.txt`). Very long names are shortened to the file name, a short code and the time. `BotBoard\guard_log.txt` lists
every copy ("copy kept: <file> -> <copy>").

1. **Find it.** If the owner named a file, find its newest copy. If not, take the most recent "copy kept" line
   in `guard_log.txt`. **One change can cover many files:** if a line "one change, 13 files (their copies follow)" stands above it,
   those 13 copies belong together, and "put it back" means all of them. Read the clock. **A copy's time is in its name** (`__141402` = 2:14:02 PM) and its date
   is the folder's name (`20261219`); the file's own date is the original's, so ignore it. A `_2` after the
   time means two copies in the same second; `_2` is the later one.
2. **Say what you found, in one line, and ask:** "The copy of `Drafts\chapter10.txt` from 2:14 PM today (before
   my last change). Put it back?" For a change to many files, ask once: "At 2:14 PM I changed 13 files in `Drafts`. Put all 13 back?"
   (compare each with its copy first and leave out the ones that didn't change). If several copies fit, list up to three with times; aim for the one before
   the change the owner means.
3. **On a yes:** first keep a copy of the file as it is now (same folder and naming), then copy the old version
   over it. If the file was deleted, restore it to its old place.
   A copy exists only if the box said so at the time (files named one by one or by a wildcard like `*.txt`); a deleted folder comes back only from the daily backup.
4. **Say what you did:** "Put back `Drafts\chapter10.txt` as it was at 2:14 PM. Today's version is kept too."
5. Add a catch-up note. Never delete copies.

If no copy exists, say so plainly, and check the daily backups (`BotBoard\backup_status.json` names the newest; older ones sit beside it).
