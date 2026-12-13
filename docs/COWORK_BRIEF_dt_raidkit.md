# Cowork brief: raid kit, your own gear, talents and stats for raid reports (next minor version)

You are in `LUCA5G00N/dead-tired-addon`, building in a cloud session; Tim walks the result in game.
Read first, in order:
1. `CLAUDE.md` on `main` (the client's limits, the guild's rules, *What every module must do*, the merge gate),
   and `docs/DECISIONS.md` 0001 and 0002.
2. This brief and its walk-sheet, `docs/UAT_dt_raidkit.md`.
3. `DeadTired/Played.lua` and `DeadTired/tests/test_played.lua`: the opt-in share pattern this module copies
   (the `share` card, the withdrawal on switching it off, the share gate on sending, inbound `valid`).
4. `DeadTired/Comms.lua`: `DT.send`, `DT.on`, `MAX_WIRE` (2048), lockdown queueing.
5. `DeadTired/Prep.lua`: `DT.rankOf` and `DT._senderIsOfficer` (ranks up to `Config.OFFICER_MAX_RANK`).
6. `DeadTired/Core.lua`: `try`, `clean`, `secret`.
7. `reference/SPEC_forever_namespaces.md`: every `C_*` call this module makes must be listed there.

**Draft status: written 13 Dec 2026, 14:30 UK, against `main` at `bf431f4` (0.7.0).** Three PRs were open then
(#44 guild quests 0.8.0, #45 the bell 0.7.1, #46 the nudge brief) and a ledger round (0.9.0) was planned, so the
tree will have moved by the build. **Task 1 re-reads every name above against the tree**, and the version is
decided then (K12).

> **Amended 13 Dec 14:44 (Tim):** "for our actual release version we going to default it to on with a 1st time message
> for people to accept and confirm they are happy to share". **K13** replaces K10: a one-time window, Share (default) or
> No thanks; nothing is sent before Share. The walk-sheet's G6, G8 and H2 follow.

## Origin
- **Tim, 13 Dec 13:42:** "connect between our guild addon and the information you need to get everything into one
  easy to skim place (thinking to add a channel in discord so people can interact to get a Raid report for
  themselves)."
- **The raid review of 12 Dec** (project notes 56 and 57): the Forever combat log has damage, healing, buffs,
  deaths and spell power for everyone, but **no COMBATANT_INFO**. Talents, gear, spell hit and crit were
  guesses for everyone but Tim (Vespera's hit was estimated from his misses).
- **The design** (project note 59): each raider's own client reports its own kit, opted in. Officers' clients
  keep it. Tim's exit hook carries `DeadTired.lua` to a report generator, and the bot serves `/raidreport` in
  Discord. **This round is only the addon part.** The generator, the PC-to-knight copy and the bot are rounds in
  `dead-tired-bot`.

## Precondition
`main` at `bf431f4` or later, carrying this brief and its walk-sheet; `run_all.sh` ALL GREEN.

## Rulings in force (cited, not restated)
- `CLAUDE.md`: *The client, and what that rules out* (no combat data; secret values; lockdown), *The guild's
  rules for the addon*, *What every module must do* 1–14, the guarded-read pattern, no hooks.
- R-F4-1 text fit; R-F4-5 the On card; the 12 Nov ruling that a sharing toggle always withdraws (`Played.lua`'s
  header).
- Played's F9: switching sharing off sends a withdrawal and receivers delete the sender's entry.

## Ratify before code
**K10** (the first-raid ask) is a new prints-unasked exception and needs Tim's yes. **If Tim's merge of this
brief carries a note striking K10, build without it:** the kit is then opt-in through the card and the typed
verb only. Every other K rule is ratified by the merge.

## Rulings for this round (K1–K12; proposed, ratified by Tim's merge of this brief)
- **K1 The module.** A new module, `kit` (`Kit.lua`), title **Raid kit**, registered through `DT.module`. Its On
  card defaults **on** (it does nothing but record your own kit locally until you share). It never reads a combat
  event, the combat log, or anything about another player.
- **K2 What is recorded (your own character only).** One snapshot table:
  - `v` (snapshot format, 1), `t` (`time()`), `lvl`, `cls` (class file name);
  - `tal`: points spent per talent tree, and the talents taken as `tree.index=rank` pairs;
  - `gear`: for slots 1–19, the item string from `GetInventoryItemLink("player", slot)` cut to
    `id:enchant:suffix` (empty slots omitted);
  - `st`: health and mana maximums; armour; Defense; dodge, parry and block %; melee and ranged hit bonus and
    crit %; spell hit bonus; spell crit % per school (2–7); spell damage per school (2–7); bonus healing; mp5
    while casting and not casting where the client gives it.
  Every read is guarded (`try`, `clean`). A read that fails, or comes back secret, is **left out** and its name
  added to `miss`, never guessed.
- **K3 Talent source.** Task 2's probe decides which talent API answers on Forever. The SPEC lists `C_Traits`,
  `C_ClassTalents` and `C_SpecializationInfo`; the classic globals (`GetNumTalentTabs`, `GetTalentTabInfo`,
  `GetTalentInfo`) are not in it and are called only through `try`. The module uses whichever the probe shows
  returning the player's real talents, and records that in the report.
- **K4 When a snapshot is taken.** Out of combat only, never in lockdown:
  - on entering a raid instance (`IsInInstance()` type `"raid"`), after a 5-second settle;
  - on `READY_CHECK`;
  - after `PLAYER_EQUIPMENT_CHANGED` or a talent change, debounced to 10 seconds, only inside a raid instance;
  - on `/dt kit` (refresh and show).
  In combat, a due snapshot waits for `PLAYER_REGEN_ENABLED`.
- **K5 Sharing.** Setting `kit.share`, **default off**, a card ("Share my raid kit") typed as
  `/dt kit share on|off`. Only with sharing on is a snapshot sent: `DT.send("KIT", snapshot)`, on the GUILD channel
  as every DT message is. A send happens only when the snapshot differs from the last one sent, or the last send
  is over 30 minutes old (shortened for a walk by `/dt debug kit`, never saved).
- **K6 Withdrawal.** Switching sharing off, by card or verb, sends `KIT { off = 1 }` at once, even while the module
  is off (the 12 Nov ruling). Receivers delete every snapshot from that sender.
- **K7 Who keeps kits.** A client keeps received kits only if its own guild rank is at most
  `Config.OFFICER_MAX_RANK`. Everyone else drops them on arrival (counted, not saved). Kept kits live under
  `DeadTiredDB.kit.got[<sender key>]`, a list of up to **8** snapshots, newest first, **one per server date**
  (a later one the same date replaces it). At most **60** senders; past that, the sender with the oldest newest
  snapshot is dropped. A sender's own kit is also kept in `DeadTiredDB.kit.mine` (one, the latest).
- **K8 Inbound validation.** `KIT` is accepted only from a guild member whose key matches the sender (Comms
  already checks this); `v` must be 1; `lvl` 1–70; `cls` one of the client's class file names; at most 19 gear
  entries, each `%d+:%d*:%-?%d*` and at most 32 characters; at most 120 talent pairs; every `st` value a number
  within -1000 to 100000; unknown keys dropped. Anything else is counted as bad and the message dropped.
- **K9 `/dt kit`.** Refreshes your snapshot (out of combat) and opens a small window listing exactly what would be
  shared: level and class, talents per tree, each slot's item name (or id while uncached), and the stats, with
  `miss` named. The footer: `Shared with guild officers for raid reports. Sharing is <on|off>: /dt kit share on`.
  Escape closes it; place remembered; text fit under every skin.
- **K10 The first-raid ask (a new prints-unasked exception; see "Ratify before code").** The first time a
  character enters a raid instance with `kit.share` off and the module on, one line prints, once per character,
  ever: `Raid reports can check your gear and talents. /dt kit share on`. It is recorded as asked in
  `DeadTiredDB.kit.asked[<key>]` and never repeats.
- **K11 The officers' view.** `/dt kit list` (officers only; others get `Officers only.`) prints one line per kept
  sender: name, newest snapshot's date, level and class. Nothing else; the reading is done outside the game.
- **K12 Version.** The next minor version above whatever `main` carries when Task 1 runs (0.10.0 if 0.8.0 and
  0.9.0 have landed). The report records which.

## Deliverable
On `claude/dt-raidkit` from `main`, DeadTired at the K12 version, with a new module `kit` (`Kit.lua`), its test
`DeadTired/tests/test_kit.lua`, verbs `/dt kit`, `/dt kit share on|off`, `/dt kit list`, `/dt kit probe` and
`/dt debug kit`, and both cards in `/dt settings`.

In the harness it is done when each of these is shown:
- a snapshot holds every K2 field the stubs provide, and a failing or secret read lands in `miss`, not in `st`;
- nothing is sent with sharing off; one `KIT` is sent on raid entry with it on; an unchanged snapshot inside
  30 minutes is not re-sent;
- no snapshot or send happens in combat or lockdown; a due one happens after combat ends;
- switching sharing off sends `KIT {off=1}`, also while the module is off, and an officer receiver deletes that
  sender;
- a non-officer receiver saves nothing; an officer saves at most 8 per sender, one per date, at most 60 senders;
- every K8 rejection is counted and dropped;
- the K10 line prints once per character and never again;
- a `KIT` from a full snapshot, serialised and compressed by Comms, is under `MAX_WIRE`.

The round closes with `run_all.sh` ALL GREEN, every Task 8 guard proved red, and the zip `diff -r` clean.

## Working rules
- New files: `Kit.lua`, `tests/test_kit.lua`. Otherwise only: the `.toc` (after `Logs.lua`), `Core.lua` and the
  test version lines, `Selftest.lua` (a `KIT` sample and any new API in `DT.REQUIRED`), `Debug.lua` (the
  `kit` wait), `CLAUDE.md` (the K10 exception line, unless struck), `docs/FEATURES.md`, the release notes.
- Every global is read through `try` and `clean`. `GetInventoryItemLink` is only ever called with `"player"`; a
  static test checks no other unit string reaches it or any stat call.
- No new library; no new channel; no change to `Comms.lua`'s limits.

## Tasks
1. **Baseline.** Suites and counts. Re-verify the "Read first" names; record `main`'s head and version; fix the
   K12 version.
2. **Probe (K3).** `/dt kit probe` prints, for each candidate talent source and each K2 stat call, whether it
   exists, whether it returned a value, and whether that value was secret. Offline, the harness proves the probe
   never errors when every candidate is missing. **Tim runs it once in game before Task 4**: the build session
   posts the probe-only build to the PR as a commit, and asks in the report-in-progress what to paste back.
3. **Snapshot (K2, K4)** with its event wiring and combat deferral.
4. **Talents (K3)** from the source the probe chose.
5. **Sharing, withdrawal, keeping (K5–K8).**
6. **`/dt kit` window and `/dt kit list` (K9, K11)**, and **the first-raid ask (K10)** unless struck.
7. **Cards, help lines, debug wait.**
8. **Tests and guard proofs.**
   - **Tests:** every K rule; the harness cases in the deliverable; text fit for the window under every skin;
     the size of a full `KIT` on the wire.
   - **Guards** (each removed once, a named check turns red, restored): the share gate on sending; the combat and
     lockdown gate; the `"player"`-only reads; the officer gate on keeping; the 8-per-sender and 60-sender caps;
     the one-per-date replace; the withdrawal delete; each K8 check; the once-only K10 line.
9. **Docs:** `FEATURES.md`, a section *Ruled 13 Dec (for `dt_raidkit`)*; `CLAUDE.md`'s exception line for K10;
   `docs/RELEASE_<version>.md` in DT's voice, saying plainly what is shared, with whom and why.
10. **Version and zip;** report `docs/COWORK_REPORT_dt_raidkit.md`; PR to `main`, not stacked.

## Out of scope
- **Reading another player in any way**: inspect, `NotifyInspect`, target stats. Kits come only from the player's
  own client.
- **Anything from a fight**: encounter events, `ENCOUNTER_START`, the combat log, damage meters, buff tracking.
- **The report itself**: parsing logs, the generator, the exit hook, the knight, Discord. Those are
  `dead-tired-bot` rounds.
- An in-game raid report window, comparisons with other players, ranking anyone.
- Sending on the RAID or WHISPER channel, or any change to `Comms.lua`.
- Pets, bags, the bank, professions.

## The one deliberate widening
**K10 prints a line unasked**, once per character, on entering a raid with sharing off. It is bounded: one fixed
line, never repeated, only while the module is on, and it shares nothing. The sharing itself is not a widening:
it is opt-in, off by default, and withdraws on switching off, as house rule 5 requires.

## Stop conditions
- Baseline not ALL GREEN, or `lua5.1` unavailable → stop.
- The probe shows **no** talent source returning the player's talents → build without `tal`, add `tal` to
  `miss`, and report; don't invent a talent table → stop that task only.
- The probe shows the stats come back **secret** (`ShouldUnitStatsBeSecret` true, or `secret()` on the values) for
  the player out of combat → stop and report (Tim decides whether a kit of gear and talents alone is worth it).
- A full `KIT` doesn't fit under `MAX_WIRE` after Comms' compression → stop and report (Tim decides: split the
  message, or drop fields).
- Any part needs a hook, a Blizzard frame, another player's data or a combat event → stop.
- A guard removal turns nothing red: strengthen the test (test files only); if that needs addon code → stop.

## UAT: acceptance checks
`docs/UAT_dt_raidkit.md`: **4 [G] offline, 6 [G] in game, 2 [H].** The in-game checks need a second guildie on the
new version who is not an officer, and one raid instance (any; entering is enough).

## Reporting
`docs/COWORK_REPORT_dt_raidkit.md`:
- branch and heads; `main`'s head and the version chosen (K12); counts per suite;
- the probe's output as Tim pasted it, and the talent source chosen;
- every K2 field, and which ones landed in `miss` in Tim's probe;
- a full `KIT`'s size raw, serialised and on the wire;
- each guard proof;
- the new player-facing text, verbatim;
- zip name, size and sha256;
- what the brief got wrong; questions.

Never write a `_results.md` file.
