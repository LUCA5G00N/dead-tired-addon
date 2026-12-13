# Walk-sheet: raid kit

Brief: `docs/COWORK_BRIEF_dt_raidkit.md`.
- **[G]** offline: the build session proves it in its report.
- **[G]** in game: Tim types, and what's on screen decides.
- **[H]**: Tim's judgement.

**4 [G] offline, 6 [G] in game, 2 [H].** Back up first, into `_dt_backups\<date>_before_<version>`. G7 to G10 need a
second guildie on the new version who is **not** an officer (rank 2 or lower). G6 and G10 need a raid instance;
walking in is enough.

## Offline [G]
- [ ] G1 `run_all.sh` is ALL GREEN, with counts. The zip is `diff -r` clean. `.toc` and `DT.VERSION` read the K12
      version.
- [ ] G2 The harness shows every deliverable case: the snapshot fields and `miss`; no send with sharing off; one
      send on raid entry; no re-send inside 30 minutes unchanged; nothing in combat or lockdown, then after it;
      the withdrawal, also with the module off; the officer gate and the caps; the K10 line once only.
- [ ] G3 A full `KIT` is under `MAX_WIRE` on the wire; the report gives its sizes. A static test shows only
      `"player"` reaches `GetInventoryItemLink` and the stat calls.
- [ ] G4 Every Task 8 guard was removed once, turned a named check red, and was restored.

## In game [G]
- [ ] G5 `/dt kit probe`: paste its output into the PR. At least one talent source reads your real talents, and
      no stat is secret out of combat.
- [ ] G6 (K13, amended 13 Dec 14:44) A guildie who has never shared logs in. About 10 s later a **Raid reports**
      window asks: **Share** or **No thanks**. They press **No thanks**: `/dt kit share` reads off, and after a `/reload`
      the window doesn't come back. (A second guildie pressing **Share** is G8's first step.)
- [ ] G7 `/dt kit`: the window lists your level, class, talents per tree, every equipped item and your stats. It
      fits under each skin (`/dt skin` through all three). Escape closes it. The footer says sharing is off.
- [ ] G8 The guildie presses **Share** on the ask (or types `/dt kit share on`), then `/dt debug kit`, then `/dt kit`. On your side, `/dt kit list`
      shows them with today's date, their level and class. The guildie types `/dt kit list`: `Officers only.`
- [ ] G9 The guildie types `/dt kit share off`. Your `/dt kit list` no longer shows them.
- [ ] G10 Log out. In `WTF\Account\<account>\SavedVariables\DeadTired.lua`, `kit.got` holds no entry for the
       guildie (G9 withdrew it) and `kit.mine` holds your own snapshot with the stats you saw in G7.

## In game [H]
- [ ] H1 Read the `/dt kit` window as a guildie would. Is it plain what is shared, with whom, and how to stop?
- [ ] H2 Is the ask (G6) one you'd be happy for every raider to see once? Does it read as respectful?
