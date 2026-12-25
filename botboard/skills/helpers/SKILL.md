---
name: helpers
description: BotBoard helper roles. Use when the owner says "Set up helpers", "add a helper", "make a <name> helper", "make me a helper for <job>", "who are my helpers", or at the end of project setup to offer them. Helpers are chats with a job card (Manager, Admin, Reviewer, project-specific) that share work through the Bot Board.
---

# Helper roles (D23)

A helper is a chat with a short job card in `BotBoard\Helpers\<Name>.md`. The owner starts a chat in the project
folder and says **"Be the <Name>"**; the add-on hands that chat its card. Helpers
share work through the Bot Board, so nothing is lost when a chat closes. Chats open at the same time may message each other
about something needed now; anything worth remembering also goes on the Bot Board (the plan, catch-up notes signed with their name, lessons, the made list).

## Set up helpers

1. Show what's there (the files in `BotBoard\Helpers\`, except `README.md` and `_New helper.md`).
2. Suggest, in one short list, with a default:
   - **Manager** (keeps the plan, says what's next) and **Admin** (keeps the Bot Board tidy): suggested for every
     project.
   - **Reviewer:** suggested once the project has jobs worth checking.
   - **One or two project-specific helpers**, from what the project is and its tags. Examples: a novel ->
     **Editor**, **Continuity**; a business plan -> **Numbers**, **Researcher**; a house build -> **Budget**,
     **Schedule**; data that grows -> **Data**. Say why in a few words each.
   > "Want helpers? I suggest **Manager** and **Admin**, plus **Continuity** for your timeline. Say which, or
   > 'just those'."
3. For each one the owner picks: **Manager** or **Admin**: copy its ready card from
   `..\setup\templates\helper_cards\` (beside this skill's folder) into `BotBoard\Helpers\`. Any other: copy
   `_New helper.md` to `<Name>.md` and fill it in (job, reads first, does, doesn't). **Reviewer** is always
   there (the review step uses it). Add no card the owner didn't pick; adjust a card only if the owner asks.
4. Show each new card in 3-4 lines. Changes need the owner's yes.
5. Tell them how to use one, word for word:
   > "Open a new chat in this folder and say **Be the Manager**. Name the chat '<Project>: Manager' so you can
   > find it again."
6. Record it in `DECISIONS.md` ("Helpers: Manager, Admin, Continuity"), in the owner's words.

## "Be the <Name>"

Usually the add-on hands the chat its card. If it didn't (no card text came with the message): read
`BotBoard\Helpers\<Name>.md` yourself and work from it for the rest of the chat (its "Reads first" files now;
sign catch-up notes with the name). No such card: list the cards there and offer to make one.

## When two helpers work at the same time

Each signs its catch-up notes. Before changing a file another helper is working on (named in a recent catch-up
note), say so and ask. Two chats never edit the same file at once.

## Don't

- Don't offer more than four helpers at once: most projects need one or two.
- Don't invent a helper for a one-off job: that's just a job.
- A "no" goes in `About you.md`; don't offer again unless asked.
