# Walk-sheet: link your character to Discord (`dt_discord`, 0.8.1)

Brief: `docs/COWORK_BRIEF_dt_discord.md`. **2 [G] offline, 4 [G] in game, 1 [H].** Back up first.

## Offline [G]
- [ ] G1 `run_all.sh` ALL GREEN; the K14 checks in `test_kit.lua` pass.
- [ ] G2 Each K14 guard removed once turns a check red (the report's table).

## In game [G]
- [ ] G3 `/dt discord Not A Name!` says "that isn't a Discord username" and saves nothing.
- [ ] G4 `/dt discord <your Discord username>` says "Discord name saved", and `/dt kit` shows a **Discord** row.
- [ ] G5 `/dt discord` alone says "your Discord name here: ...". `/dt discord off` says "Discord name forgotten." and the
      row goes.
- [ ] G6 A raider (not an officer) sets their name with sharing on. After Tim's next logout and the knight's build, the
      raider runs `/raidreport` with nothing filled in and gets their own page, no Crypt Keeper role needed.

## [H]
- [ ] H1 Was one command in game easier for the raiders than picking their character in Discord?
