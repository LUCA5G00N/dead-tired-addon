# Cowork brief: link your character to Discord from the game (`dt_discord`, 0.8.1)

Draft status: written and built in the same thread session, 13 Dec 2026 17:15 UK, against `main` at `85b7d3e` (0.8.0,
PR #48 merged). Nothing is likely to have moved.

## Origin
- **Tim, 13 Dec 17:09:** "I had to give the warlock crypt keeper role to get it working for him (the linking command for
  example) - can we take care of the linking via the addon as we should have access to the character names there and
  the discord account is them obviously."
- **Tim's choice on the decision card, 17:11** (repeated 17:18, "we're going with option A"): `/dt discord <name>` in
  game. Being logged in as the character is the proof it is theirs; the name rides the raid kit to the officers and on
  to the bot.

## Precondition
`main` at `85b7d3e` or later (0.8.0 with K13); `run_all.sh` ALL GREEN.

## Rulings in force (cited, not restated)
`CLAUDE.md` (*Opt-in for anything personal*, *What every module must do*); `docs/COWORK_BRIEF_dt_raidkit.md` K5-K8
(share gate, withdrawal, keeping, validation) and K13.

## Deliverable
**K14.** `/dt discord <name>` saves a Discord username for the current character, and it is sent only inside that
character's KIT message, only while kit sharing is on; an officer's client keeps it with the kit. Testable: with
sharing on, `/dt discord vespera` makes the next KIT carry `dc = "vespera"`, and the officer's `kit.got` entry has it.

## Tasks
1. `Kit.lua`: `kit.discord[key]` (saved, per character); `/dt discord <name>|off`, alone says what is saved. The name is
   lower-cased, a leading `@` dropped, and must be a Discord username (2-32 of `a-z 0-9 _ .`, no `..`).
2. The snapshot carries `dc`; a changed name is sent at once (the 30-minute window does not hold it back).
3. Validation (K8): an inbound `dc` of the wrong shape rejects the KIT and is counted (`badKit`). Kept with the entry.
4. `/dt kit` window shows a **Discord** row when set. `/dt help` lists `/dt discord`.
5. Tests in `test_kit.lua`; guards below in `tools/guard_proofs.lua`. Version 0.8.1, `docs/RELEASE_0.8.1.md`.
6. Bot side (separate PR in `dead-tired-bot`): the build reads `dc` and `/raidreport` links that member on first use.

## Out of scope
- Sending the Discord name on its own message, or without kit sharing on.
- Anything the addon reads about Discord: the addon never checks the name is real. The bot decides.
- Linking alts: one Discord member, one character (the bot's rule), the newest claim wins.

## Stop conditions
- The KIT with a 32-letter name exceeds `MAX_WIRE` → stop.
- Any K1-K13 check goes red → stop.

## Guards (each removed once, a check must go red)
- `/dt discord` with the module off does nothing else.
- A Discord username's shape (`discordOk`).
- `dc` validated inbound.
- The kit carries only your own name (`snap.dc`).

## Reporting
`docs/COWORK_REPORT_dt_discord.md`: checks and guard proofs. Walk-sheet `docs/UAT_dt_discord.md`.
