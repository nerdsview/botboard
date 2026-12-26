---
name: research
description: BotBoard research. Use before looking anything up outside the project (a web search, an article, a price, a law, a product, a company's own pages), and when the owner says "research ...", "look up ...", "use this source", "add that to our sources", "what sources do we use?" or "don't use that site". Keeps every chat on the same outside sources and never looks the same thing up twice.
---

# Research with the project's own sources

Everything is in `BotBoard\SOURCES.md`: **Outside sources** (where to look) and **Facts** (what was already looked up). No "Outside
sources" part yet? Add it from `..\setup\templates\home_base\SOURCES.md` (beside this skill's folder), at the top.

## Look something up

1. **Already done?** Run the search step with the key words and check the Facts table. Found and still fresh: use it, and say "Checked on
   <date>, at <source>." Prices, news and rules age fast: when an old one matters, check it again and update its row.
2. **Start with the listed sources**, trusted ones first. Go wider only if they don't answer it, and say so in a few words. Never use
   one marked `don't use`.
3. **Two sources disagree?** Show both, say which one you'd go with and why.
4. **Answer first**, then the sources with links. Say what you couldn't confirm.
5. **Write down what the work relies on:** one row per fact in Facts (fact, source with link, checked, today's date). Not every page you opened.
6. **A good new source:** add it as `suggested` and say in one line: "New source added: <name>. Trust it from now on?" Only the owner's yes
   makes it `trusted`.

Never put the project's private text, names or numbers into a search or an outside service without the owner's yes.

## The owner names a source

- "Use this", "add that to our sources": add the row as `trusted`, with the link and what it's good for. No link? Find it, and check it's the right one.
- "Don't use that one": set Trust to `don't use`, with their reason. Facts that came from it: tell the owner which ones, and offer to check them again.
- "What sources do we use?": the list, trusted first, at most ten lines.
- A file, book or person counts too: write where it is or how to ask. Files stay where they are.
