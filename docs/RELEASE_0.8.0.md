# Dead Tired 0.8.0: the raid kit

Zip: `dist/DeadTired-0.8.0.zip`.

The guild addon for <DEAD TIRED>. Still optional, still quiet, now slightly nosier about your own gear, and only if you let it.

## New
- **Raid kit.** The combat log knows how hard you hit. It doesn't know your talents, your gear or your spell hit. Your own Dead Tired does. Switch on `/dt kit share on` and it sends your talents, equipped items and character-sheet stats to guild officers when you walk into a raid. The raid reports in #dt-raid-reports can then check your hit, enchants and talents, not just guess them.
- **What's shared, plainly:** your level, class, talents, the items you're wearing (with enchants) and the numbers on your character sheet. Nothing about anyone else, nothing from a fight, no bags. Type `/dt kit` to see exactly what goes.
- **Who sees it:** officers running Dead Tired keep the last eight raid nights. Nobody else's addon keeps a thing.
- **It asks first.** Once, after you log in, a small window asks whether you're happy to share: **Share** or **No thanks**. Nothing is sent until you press Share. Answer either way and it never asks again.
- **Changed your mind?** `/dt kit share off` takes it back from the officers' copies too; `/dt kit share on` turns it back on.
- **Officers:** `/dt kit list` shows who has shared and when.

## Install
1. Quit WoW. Back up `WTF\Account\<you>\SavedVariables\DeadTired.lua`.
2. Delete the old `Interface\AddOns\DeadTired` folder.
3. Unzip `DeadTired-0.8.0.zip` into `Interface\AddOns\`.
4. Log in. Everything comes with you.

---
**#dt-crypt-workshop post (draft):**
> 🪦 **Dead Tired 0.8.0: the raid kit.** Raid reports are coming to #dt-raid-reports, and they're better if they know your talents and hit. Your addon will ask once whether it can tell the officers (only them). `/dt kit` shows exactly what's sent; `/dt kit share off` takes it back. Rest in Pieces.
