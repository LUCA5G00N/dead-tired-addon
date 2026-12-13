# Cowork report: link your character to Discord (`dt_discord`, 0.8.1)

Built in the raid reports thread session on `claude/dt-discord` from `main` `85b7d3e` (0.8.0). PR to `main`, not stacked.

## What landed
- `Kit.lua`: `kit.discord[key]`, `/dt discord <name>|off` (alone: what is saved), `discordOk` (2-32 of a-z 0-9 _ .,
  no `..`), `dc` in the snapshot, the digest, the KIT message, validation (K8) and the officer's kept entry; a
  **Discord** row in `/dt kit`. Copied nothing from `reference/`.
- Version 0.8.1 (`.toc`, `DT.VERSION`, the three tests that name it). `docs/RELEASE_0.8.1.md`; no zip committed
  (the Release workflow builds it). `docs/FEATURES.md` gains the ruling.

## Checks
- `test_kit.lua`: **118 passed** (101 before; 17 new K14 checks, and the worst-valid KIT now carries a 32-letter name:
  1320 bytes on the wire, under `MAX_WIRE` 2048).
- `run_all.sh`: **ALL GREEN**, 33 suites, 2111 checks.

## Guard proofs (`lua5.1 tools/guard_proofs.lua`: every guard proved, every file restored)
| Guard | File | Change | Suite | Went red |
|---|---|---|---|---|
| kit K14: /dt discord off does nothing else | `Kit.lua` | line removed | test_kit | **red**: K14 module off: /dt discord answers off, saves nothing |
| kit K14: a Discord username's shape | `Kit.lua` | `return type(s) == "string"` | test_kit | **red**: K14 a name that isn't a Discord username is refused, nothing saved; K14 two dots running is refused; K8 a bad dc is rejected (+1 more) |
| kit K14/K8: dc validated inbound | `Kit.lua` | line removed | test_kit | **red**: K8 a bad dc is rejected; K8 an inbound bad dc is counted, not kept |
| kit K14: the kit carries only your own name | `Kit.lua` | line removed | test_kit | **red**: K14 the kit carries the Discord name; K14 the officer keeps it with the kit; K14 a new name is sent at once (inside the 30 min window) (+1 more) |

All earlier guards still prove (the full run ended "every guard proved; every file restored").

## Not done here
- The bot side (reading `dc`, linking on `/raidreport`) is its own PR in `dead-tired-bot`.
- Walking the sheet is Tim's (`docs/UAT_dt_discord.md`).
