---
name: find
description: BotBoard search. Use when the person asks "did we already try this?", "have we done this before?", "why did we decide X?", "find ...", "what did we say about ...", or before starting any job in a project with a Bot Board (a BotBoard folder), to find old decisions, dropped ideas, lessons, processes and saved chats.
---

# Find

The search step is `..\..\scripts\find_v1.ps1` (relative to this file). Run it with PowerShell:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "<that script>" -Project "<project folder>" -Words "<a few key words>"
```

Options: `-Tag <tag>` (only entries with that tag; to list everything with a tag, leave out `-Words`), `-Top <n>` (default 8), `-NoChats` (skip saved chats),
`-Index` (rebuild `BotBoard\INDEX.md`, a list of every entry and its tags).

1. Pick 2-5 key words, and the owner's own names for things. If the first search finds nothing, try other words
   once (a synonym, a tag from the start page).
2. Read **only** the entries it lists (it gives file and line), not whole files.
3. Answer in one line first: "Searched: <words>. Found: <what>." Or "Found nothing." Never guess an old
   decision you didn't find.
4. A hit in a saved chat is what was **said**, not what was decided. Only `DECISIONS.md` holds decisions.
