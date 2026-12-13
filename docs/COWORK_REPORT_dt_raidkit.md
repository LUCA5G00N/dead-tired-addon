# Cowork report: raid kit (`dt_raidkit`, 0.8.0)

Built in a project thread session (not a separate Cowork session), on `claude/dt-raidkit` from `main` `804710d`
(0.7.0, carrying the brief). PR #48 to `main`, not stacked.

## Baseline (Task 1)
- `main` `804710d`, 0.7.0. `run_all.sh` ALL GREEN before any change (32 suites).
- "Read first" names re-checked: `DT.send`, `DT.on`, `MAX_WIRE` (2048), `DT.rankOf` (Prep.lua), `try`/`clean`/`secret`,
  Played's share pattern: all as the brief describes.
- **K12 version: 0.8.0**, the next minor above `main`. Open PR #44 (guild quests) also claims 0.8.0 and PR #45 claims
  0.7.1; whichever merges second re-bumps. This is the brief's rule applied literally; Tim may prefer otherwise.

## The probe (Task 2)
Commit `e391e9f`, installed on Tim's PC 13 Dec 14:02 (backup `probe_backups\2026-12-13_0.7.0-before-kitprobe`),
run on Stromham (Paladin 60) at 14:09-14:10 UK. Tim's screenshots, transcribed:
- **64 lines, 0 secret, 4 missing, 0 errors.** Missing: `GetNumTalentTabs`, `UnitCharacterPoints`,
  `GetUnspentTalentPoints`, `UnitDefense`.
- Secrecy: `ShouldUnitHealthMaxBeSecret` false, `ShouldUnitPowerBeSecret` **true** (yet `UnitPowerMax` returned 3407
  unsecret), `ShouldUnitStatsBeSecret` false, `HasSecretRestrictions` true.
- Talents: classic globals absent (0 talents). `C_SpecializationInfo.GetActiveSpecGroup` 1;
  `C_ClassTalents.GetActiveConfigID` 417314; `C_Traits.GetConfigInfo` treeIDs 1100; tree 1100: 51 nodes, 51 ranks bought.
- Gear: 19 slots, 7 enchanted. Stats: health 6186, mana 3407, armour 7421, UnitStat 1-5, dodge 10.68, parry 8.08,
  block 8.08, hit 3, spell hit 3, crit 21.80, ranged crit 20.84, spell crit 22.42 (all schools), spell damage 129 (all
  schools), healing 129, mana regen 20.80/2.80, combat ratings 6/7/8 = 8 (0.8), 9/10/11 = 7 (0.5), AP 598+158.
- **Talent source chosen: C_Traits** (no stop condition tripped). **Defense:** read from the skill lines
  (`GetSkillLineInfo`, "Defense", rank + temp + modifier); not probed in game yet, so G7 is its first test.

## What landed (Tasks 3-9)
- `DeadTired/Kit.lua` (module `kit`, title Raid kit, On by default), `DeadTired/tests/test_kit.lua` (86 checks).
- `.toc` (Kit.lua after Logs.lua), `Core.lua` (0.8.0), `Selftest.lua` (a `KIT` sample; `kit.got` cap 60 in S9),
  test version lines (`test_core`, `test_selftest`, `test_who`; `test_core`'s module order; `test_selftest`'s kind count
  19 -> 20), `CLAUDE.md` (K13's exception line), `docs/FEATURES.md` (*Ruled 13 Dec*), `docs/RELEASE_0.8.0.md`,
  `tools/guard_proofs.lua` (23 kit guards).
- Nothing copied from `reference/`.

## Amendment K13 (Tim, 13 Dec 14:44, after the walk)
"for our actual release version we going to default it to on with a 1st time message for people to accept and confirm
they are happy to share". Read as: a one-time **ask**, with **Share** as the default button, and nothing sent until it is
pressed. K10's raid-entry line is gone. The window appears 10 s after login, out of combat, until answered; an answer,
or a choice made on the card or typed, ends it. `kit.asked[key]` now holds "yes" or "no". K13's tests and 3 guards
replace K10's. Not yet walked in game (G6 and H2 as amended).

## In-game walk so far (Tim, 13 Dec 14:34-14:43, before K13)
G5 (probe) pass; G7 window pass, with Defense under Not readable; G8 Vespera Grimm (Warlock 60) listed; member gets
"Officers only." per Tim; G9 withdrawal pass ("No kits kept yet"); G10 SavedVariables read 14:44: `kit.mine` complete
but `def`, `got` empty, `badKit` 0, `dropped` 0. Results are Tim's to record; this is not a results log.

## The brief against what landed (field by field)
| K | Drafted | Landed |
|---|---|---|
| K2 `tal` | points per tree, `tree.index=rank` | **`spellID=rank`** per C_Traits node (`n<nodeID>=rank` when no spell); `pts` total only. Forever has one trait tree (1100), so per-tree points aren't readable. |
| K2 `st` | named stats | keys `hp mp arm def str agi sta int spi dodge parry block hit shit crit rcrit sc2-sc7 sd2-sd7 heal mp5 mp5c ap rap`, numbers to 2 decimals. Combat ratings are not sent (the probe shows `GetHitModifier` already includes them). |
| K2 shape | tables | all strings (`slot=id:enchant:suffix`, `key=value`, comma lists), so K8 checks them with patterns. |
| K4 | raid entry, ready check, gear/talent change, `/dt kit` | as drafted; talent change is `TRAIT_CONFIG_UPDATED`. Raid entry uses `PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA`. |
| K5 | send on change or after 30 min | as drafted, plus **share on sends at once** (so G8 needs no wait). |
| K7 date | server date | the client's `date()` (no calendar call); a raid crossing midnight lands on two dates. |
| K8 | as drafted | as drafted; `tal` pairs also allow `n<id>`; `st` keys at most 8 characters. |
| K9 | window | a viewport with a two-column list (label, value) and the footer; search off. |

## Size on the wire
- A full kit in the harness (51 talents, 17 slots, every stat): **459 bytes** on the wire.
- The worst the validator accepts (120 six-digit talents, 19 enchanted six-digit items with suffixes, 60 stats; 2,222
  bytes raw): **1,311 bytes** on the wire, under `MAX_WIRE` (2048).

## Tests
- `run_all.sh`: **ALL GREEN, 33 suites, 2,094 checks** (kit 101).

## Guard proofs (Task 8)
Each guard removed once, its suite run, the file restored byte-identical (`lua5.1 tools/guard_proofs.lua`, kit rows):

| Guard | File | Change | Suite | Went red |
|---|---|---|---|---|
| kit: never in combat or lockdown (K4) | `Kit.lua` | `pending = pending` | test_kit | **red**: K4 in combat: nothing taken or sent; K4 in lockdown: nothing taken or sent |
| kit: share gate on sending (K5) | `Kit.lua` | line removed | test_kit | **red**: K5 sharing off: nothing sent; K5 share on sends your kit at once; K5 unchanged inside 30 min: not re-sent (+2 more) |
| kit: unchanged inside 30 min (K5) | `Kit.lua` | line removed | test_kit | **red**: K5 unchanged inside 30 min: not re-sent; K5 changed: sent again; K4 a gear change waits for the debounce |
| kit: asked until answered, then never (K13) | `Kit.lua` | `if not me then return end` | test_kit | **red**: K13 declined: never asked again; K13 a choice on the card or typed counts as the answer |
| kit: an answer is final (K13) | `Kit.lua` | line removed | test_kit | **red**: K13 No thanks: sharing stays off, nothing sent, recorded; K13 declined: never asked again |
| kit: a card or typed choice is the answer (K13) | `Kit.lua` | line removed | test_kit | **red**: K13 a choice on the card or typed counts as the answer |
| kit: withdrawal sent (K6) | `Kit.lua` | line removed | test_kit | **red**: K6 switching sharing off sends KIT{off=1}, also with the module off; K6 the officer deletes that sender |
| kit: 60 senders (K7) | `Kit.lua` | line removed | test_kit | **red**: K7 at most 60 senders; the stalest goes first |
| kit: one per date (K7) | `Kit.lua` | line removed | test_kit | **red**: K7 one per date: a second the same date replaces it |
| kit: 8 per sender (K7) | `Kit.lua` | line removed | test_kit | **red**: K7 at most 8 per sender, newest first; K7 one per date: a second the same date replaces it |
| kit: off ignores inbound | `Kit.lua` | line removed | test_kit | **red**: off: an officer's client keeps nothing inbound |
| kit: delete on withdrawal (K6) | `Kit.lua` | line removed | test_kit | **red**: K6 the officer deletes that sender |
| kit: KIT validation (K8) | `Kit.lua` | `if false then bad() return end` | test_kit | **red**: K8 rejected and counted: v must be 1; K8 rejected and counted: lvl 1-70; K8 rejected and counted: lvl digits (+12 more) |
| kit: officers keep (K7) | `Kit.lua` | line removed | test_kit | **red**: K7 a member's client keeps nothing (counted as dropped) |
| kit: the list officers only (K11) | `Kit.lua` | line removed | test_kit | **red**: K11 a member: Officers only. |
| kit: off verbs do nothing else | `Kit.lua` | line removed | test_kit | **red**: off: /dt kit answers kit.enabled = off, saves nothing; off: the verb answers off |
| kit K8: v is 1 | `Kit.lua` | line removed | test_kit | **red**: K8 rejected and counted: v must be 1; K8 rejected and counted: lvl 1-70; K8 rejected and counted: lvl digits (+12 more) |
| kit K8: lvl 1-70 | `Kit.lua` | line removed | test_kit | **red**: K8 rejected and counted: lvl 1-70; K8 rejected and counted: lvl digits; K8 rejected and counted: cls a class (+11 more) |
| kit K8: a class | `Kit.lua` | line removed | test_kit | **red**: K8 rejected and counted: cls a class; K8 rejected and counted: pts digits; K8 rejected and counted: tal pairs (+9 more) |
| kit K8: pts digits | `Kit.lua` | line removed | test_kit | **red**: K8 rejected and counted: pts digits; K8 rejected and counted: tal pairs; K8 rejected and counted: tal at most 120 (+8 more) |
| kit K8: list caps | `Kit.lua` | `if not item(part) then return false end` | test_kit | **red**: K8 rejected and counted: tal at most 120; K8 rejected and counted: gear slot 1-19; K8 rejected and counted: gear item shape (+6 more) |
| kit K8: st range | `Kit.lua` | `return key and v` | test_kit | **red**: K8 rejected and counted: st range; K8 rejected and counted: miss shape; K8 rejected and counted: off with other fields (+1 more) |
| kit K8: gear slot and size | `Kit.lua` | `return slot and item:match("^%d+:%d*:%-?%d*$")` | test_kit | **red**: K8 rejected and counted: gear slot 1-19; K8 rejected and counted: gear item shape; K8 rejected and counted: gear at most 32 characters (+5 more) |
| kit K8: miss shape | `Kit.lua` | line removed | test_kit | **red**: K8 rejected and counted: miss shape; K8 rejected and counted: off with other fields; K8 rejected and counted: lvl missing |
| kit K2: a secret stat goes to miss | `Kit.lua` | `local function put(key, v) if v ~= nil then st[#st + 1] = key .. "=" .. tostring(v) else miss[#miss + 1] = key end end` | test_kit | **red**: K2 a secret second return (armour) lands in miss |

every guard proved; every file restored

Two guards first failed to turn red: "off ignores inbound" (no test sent a kit to an officer with the module off) and
"a secret stat goes to miss" (`try` already drops a secret first return). Both tests were strengthened, test file only:
an inbound kit to a switched-off officer, and a secret second return from `UnitArmor`. Both then went red.
The K8 rows show cascades because one sender is reused; each row's first named check is the one that guard owns.

## New player-facing text (verbatim)
- K13's window, title `Raid reports`: `Raid reports in #dt-raid-reports work best when they know your talents, gear and stats. Share them with guild officers? Only your own character, never anything from a fight. /dt kit shows what goes; /dt kit share off stops it.` Buttons `Share`, `No thanks`.
- `sharing your raid kit with guild officers. /dt kit share off stops it.` / `not sharing your raid kit. /dt kit share on if you change your mind.`
- `sharing your raid kit with guild officers.` / `not sharing your raid kit. Officers' copies are being withdrawn.`
- `sharing your raid kit is on|off. /dt kit share on/off`
- `Shared with guild officers for raid reports. Sharing is off: /dt kit share on` (footer; `on: /dt kit share off`)
- `No kit yet. Out of combat, type /dt kit.` / `In combat. Showing your last kit; it refreshes after the fight.`
- `Officers only.` / `No kits kept yet. Only guildies running the addon who share their kit.`
- `<Name>: <date>, level <n> <Class>` (`/dt kit list`)
- `kit: resend window 10 s until /reload.` (`/dt debug kit`)
- `kit.enabled = off`; card "Share my raid kit" with its description; the On card's description.

## Zip
`dist/DeadTired-0.8.0.zip`, 230736 bytes, sha256 `f01e222f59beb5590e30f28b08cc307c4d6735312008677c706a03999a3469e6`, `diff -r` clean against the tree.

## What the brief got wrong; questions
1. K2's per-tree talents: Forever's trait tree is one tree; points per classic tree would need a node-to-tree map.
2. K12 collides with PR #44's 0.8.0. Whichever merges second needs a bump.
3. **Defense: not readable on Forever** (Tim, 14:38: `GetNumSkillLines()` dumps nothing and `GetSkillLineInfo(1)` is
   "attempt to call a nil value"; `/dt kit` lists `def` under Not readable, as designed). The report generator works
   Defense out from gear and talents. The skill-line fallback stays (harmless, guarded) in case a client adds it.
4. `ShouldUnitPowerBeSecret` reads true while `UnitPowerMax` comes back clean. The kit records what comes back and
   relies on `secret()`, not on that flag.
5. The window lists items as names, but an item the client hasn't cached shows `item <id>` the first time.
