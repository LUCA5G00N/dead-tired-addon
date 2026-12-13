-- Dead Tired: raid kit. Your own talents, gear and character-sheet stats, recorded on your own client for
-- raid reports, shared with guild officers only after /dt kit share on (docs/COWORK_BRIEF_dt_raidkit.md, K1-K12).
--
-- What it reads: only "player". Never another unit, never a combat event, never the combat log (CLAUDE.md, *No combat
-- data, ever*). A snapshot is taken out of combat only, and never sent in lockdown (Comms queues anything sent then).
--
-- K3, from Tim's probe (13 Dec 14:10, Stromham): the classic talent globals are absent on Forever; C_Traits answers
-- (config 417314, tree 1100, 51 nodes, 51 ranks bought at level 60). Talents are read from C_Traits as spellID=rank.
-- UnitDefense is absent: Defense is read from the skill lines (GetSkillLineInfo) where they answer, else "def" is in miss.
-- No stat came back secret.
--
-- Saved: DeadTiredDB.kit = { mine = <snapshot>, got = { [senderKey] = { <snapshot>, ... newest first, <= 8 } },
--   asked = { [key] = "yes"|"no" } (K13), probe = { at, version, lines } (Task 2), badKit = n, dropped = n }
-- A snapshot (also the KIT message's data): all strings, so K8 can check them with patterns:
--   { v = "1", t, date, lvl, cls, pts, tal = "spell=rank,...", gear = "slot=id:enchant:suffix,...",
--     st = "key=value,...", miss = "key,...", dc = "discord name" }  (t and date are added by the keeper, never trusted)
-- K14 (Tim, 13 Dec 17:11, docs/COWORK_BRIEF_dt_discord.md): /dt discord <name> saves your Discord name per character
--   in DeadTiredDB.kit.discord[key]; it rides your kit (so only once you share it), and the bot links that Discord
--   member to this character. Being logged in as the character is the proof it is yours.

local ADDON, ns = ...
local DT = ns.DT
local try, clean, secret = DT.try, DT.clean, DT.secret

local OFF = "kit.enabled = off"
local MAX_LINES = 120
local SETTLE = 5               -- K4: seconds after entering a raid instance
local DEBOUNCE = 10            -- K4: after a gear or talent change
local RESEND = 30 * 60         -- K5: an unchanged snapshot is not re-sent inside this
local RESEND_DEBUG = 10        -- /dt debug kit (never saved)
local MAX_PER = 8              -- K7
local MAX_SENDERS = 60         -- K7
local ASK_TEXT = "Raid reports in #dt-raid-reports work best when they know your talents, gear and stats. Share them with "
  .. "guild officers? Only your own character, never anything from a fight. /dt kit shows what goes; /dt kit share off stops it."
local ASK_DELAY = 10           -- K13: seconds after login before the ask
local EMPTY = "No kit yet. Out of combat, type /dt kit."
local OFFICERS_ONLY = "Officers only."
local DISCORD_USAGE = "/dt discord <your Discord name>, /dt discord off"
local CLASSES = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1,
  DRUID = 1, DEATHKNIGHT = 1, MONK = 1, DEMONHUNTER = 1, EVOKER = 1 }

local function store()
  local db = DT.db()
  if type(db.kit) ~= "table" then db.kit = {} end
  local k = db.kit
  if type(k.got) ~= "table" then k.got = {} end
  if type(k.asked) ~= "table" then k.asked = {} end
  if type(k.discord) ~= "table" then k.discord = {} end
  if type(k.badKit) ~= "number" then k.badKit = 0 end
  if type(k.dropped) ~= "number" then k.dropped = 0 end
  return k
end
local function sharing() return DT.get("kit", "share") == true end
local vp, listW, model          -- the /dt kit window (K9)
local footer

-- ---------------------------------------------------------------- the probe (Task 2, K3)

-- One call, classified: "missing" (no such function), "error", "nil", "secret" (any return secret), or the
-- returns, each cut to 24 characters. Never raises.
local function short(v)
  local s = tostring(v)
  if #s > 24 then s = s:sub(1, 24) .. "~" end
  return s
end
local function classify(fn, ...)
  if type(fn) ~= "function" then return "missing" end
  local r = { pcall(fn, ...) }
  if not r[1] then return "error" end
  local n = table.maxn(r)
  if n < 2 then return "nil" end
  local out = {}
  for i = 2, math.min(n, 9) do
    if secret(r[i]) then return "secret" end
    out[#out + 1] = short(r[i])
  end
  if r[2] == nil and n == 2 then return "nil" end
  return table.concat(out, ", ")
end
DT._kitClassify = classify

local function probe()
  local lines = {}
  local function add(name, res) if #lines < MAX_LINES then lines[#lines + 1] = name .. ": " .. res end end
  local function call(label, fn, ...) local res = classify(fn, ...); add(label, res); return res end

  -- secrecy, as the client reports it
  call("C_Secrets.ShouldUnitHealthMaxBeSecret(player)", (C_Secrets and C_Secrets.ShouldUnitHealthMaxBeSecret), "player")
  call("C_Secrets.ShouldUnitPowerBeSecret(player)", (C_Secrets and C_Secrets.ShouldUnitPowerBeSecret), "player")
  call("C_Secrets.ShouldUnitStatsBeSecret(player)", (C_Secrets and C_Secrets.ShouldUnitStatsBeSecret), "player")
  call("C_Secrets.HasSecretRestrictions", (C_Secrets and C_Secrets.HasSecretRestrictions))

  -- talents: the classic globals
  local tabs = call("GetNumTalentTabs", GetNumTalentTabs)
  local nTabs = tonumber(tabs) or 0
  local picked, ranks = 0, 0
  for tab = 1, math.min(nTabs, 5) do
    call("GetTalentTabInfo(" .. tab .. ")", GetTalentTabInfo, tab)
    local n = tonumber(classify(GetNumTalents, tab)) or 0
    add("GetNumTalents(" .. tab .. ")", tostring(n))
    for i = 1, math.min(n, 40) do
      local ok, _, _, _, _, rank = pcall(GetTalentInfo or error, tab, i)
      if ok and not secret(rank) and type(rank) == "number" and rank > 0 then picked = picked + 1; ranks = ranks + rank end
    end
    if n > 0 then call("GetTalentInfo(" .. tab .. ",1)", GetTalentInfo, tab, 1) end
  end
  add("classic talents taken", picked .. " talents, " .. ranks .. " points")
  call("UnitCharacterPoints(player)", UnitCharacterPoints, "player")
  call("GetUnspentTalentPoints", GetUnspentTalentPoints)

  -- talents: the retail namespaces
  call("C_SpecializationInfo.GetActiveSpecGroup", (C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup))
  call("C_SpecializationInfo.CanPlayerUseTalentUI", (C_SpecializationInfo and C_SpecializationInfo.CanPlayerUseTalentUI))
  local cfg = call("C_ClassTalents.GetActiveConfigID", (C_ClassTalents and C_ClassTalents.GetActiveConfigID))
  local cfgID = tonumber(cfg)
  if cfgID then
    local gc = (C_Traits and C_Traits.GetConfigInfo)
    local ok, info = pcall(gc or error, cfgID)
    if ok and type(info) == "table" and type(info.treeIDs) == "table" then
      add("C_Traits.GetConfigInfo treeIDs", table.concat(info.treeIDs, ","))
      local tree = info.treeIDs[1]
      local okN, nodes = pcall((C_Traits and C_Traits.GetTreeNodes) or error, tree)
      if okN and type(nodes) == "table" then
        local bought = 0
        for _, node in ipairs(nodes) do
          local okI, ni = pcall((C_Traits and C_Traits.GetNodeInfo) or error, cfgID, node)
          if okI and type(ni) == "table" and type(ni.ranksPurchased) == "number" and not secret(ni.ranksPurchased) then
            bought = bought + ni.ranksPurchased
          end
        end
        add("C_Traits tree " .. tostring(tree), #nodes .. " nodes, " .. bought .. " ranks bought")
      else
        add("C_Traits.GetTreeNodes", okN and "nil" or "error")
      end
    else
      add("C_Traits.GetConfigInfo", ok and "no treeIDs" or "error")
    end
  end

  -- gear
  local slots, enchanted = 0, 0
  for slot = 1, 19 do
    local ok, link = pcall(GetInventoryItemLink or error, "player", slot)
    if ok and type(link) == "string" and not secret(link) then
      slots = slots + 1
      local ench = link:match("|Hitem:%d+:(%d*)")
      if ench and ench ~= "" and ench ~= "0" then enchanted = enchanted + 1 end
    end
  end
  add("GetInventoryItemLink(player, 1-19)", slots .. " slots, " .. enchanted .. " enchanted")
  call("GetInventoryItemLink(player,1)", GetInventoryItemLink, "player", 1)

  -- the character sheet
  call("UnitLevel(player)", UnitLevel, "player")
  call("UnitClass(player)", UnitClass, "player")
  call("UnitHealthMax(player)", UnitHealthMax, "player")
  call("UnitPowerMax(player,0)", UnitPowerMax, "player", 0)
  call("UnitArmor(player)", UnitArmor, "player")
  call("UnitDefense(player)", UnitDefense, "player")
  for i = 1, 5 do call("UnitStat(player," .. i .. ")", UnitStat, "player", i) end
  call("GetDodgeChance", GetDodgeChance)
  call("GetParryChance", GetParryChance)
  call("GetBlockChance", GetBlockChance)
  call("GetHitModifier", GetHitModifier)
  call("GetSpellHitModifier", GetSpellHitModifier)
  call("GetCritChance", GetCritChance)
  call("GetRangedCritChance", GetRangedCritChance)
  for school = 2, 7 do
    call("GetSpellCritChance(" .. school .. ")", GetSpellCritChance, school)
    call("GetSpellBonusDamage(" .. school .. ")", GetSpellBonusDamage, school)
  end
  call("GetSpellBonusHealing", GetSpellBonusHealing)
  call("GetManaRegen", GetManaRegen)
  for _, cr in ipairs({ 2, 6, 7, 8, 9, 10, 11 }) do
    call("GetCombatRating(" .. cr .. ")", GetCombatRating, cr)
    call("GetCombatRatingBonus(" .. cr .. ")", GetCombatRatingBonus, cr)
  end
  call("UnitAttackPower(player)", UnitAttackPower, "player")
  call("UnitRangedAttackPower(player)", UnitRangedAttackPower, "player")
  call("InCombatLockdown", InCombatLockdown)

  return lines
end

local function counts(lines)
  local secretN, missingN, errN = 0, 0, 0
  for _, l in ipairs(lines) do
    local res = l:match(": (.*)$") or ""
    if res == "secret" then secretN = secretN + 1
    elseif res == "missing" then missingN = missingN + 1
    elseif res == "error" then errN = errN + 1 end
  end
  return secretN, missingN, errN
end

local function runProbe(all)
  local lines = probe()
  local k = store()
  k.probe = { at = DT.stamp(), version = DT.VERSION, lines = lines }
  local s, m, e = counts(lines)
  DT.out("kit probe: " .. #lines .. " lines, " .. s .. " secret, " .. m .. " missing, " .. e .. " errors. Saved; log out to write it.")
  local wanted = { "classic talents taken", "C_Traits tree", "GetInventoryItemLink(player, 1-19)",
    "GetSpellHitModifier", "GetSpellCritChance(6)", "GetSpellBonusDamage(6)", "C_Secrets.ShouldUnitStatsBeSecret(player)" }
  for _, l in ipairs(lines) do
    local show = all
    if not show then for _, w in ipairs(wanted) do if l:sub(1, #w) == w then show = true break end end end
    if show then DT.out(l) end
  end
  if not all then DT.out("/dt kit probe all prints every line.") end
end

-- ---------------------------------------------------------------- the snapshot (K2, K3)

local function num(v)
  v = clean(v)
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return v
end
local function fmt(v)
  if v == math.floor(v) then return tostring(v) end
  return (string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", ""))
end

-- Talents from C_Traits: spellID=rank for every node with ranks bought (nodeID as n<id> when no spell is found).
local function readTalents()
  local cfg = num(try(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
  if not cfg then return nil end
  local info = try(C_Traits and C_Traits.GetConfigInfo, cfg)
  if type(info) ~= "table" or type(info.treeIDs) ~= "table" then return nil end
  local pairs_, pts = {}, 0
  for _, tree in ipairs(info.treeIDs) do
    local nodes = try(C_Traits and C_Traits.GetTreeNodes, tree)
    if type(nodes) == "table" then
      for _, node in ipairs(nodes) do
        local ni = try(C_Traits and C_Traits.GetNodeInfo, cfg, node)
        local r = type(ni) == "table" and num(ni.ranksPurchased)
        if r and r > 0 and #pairs_ < 120 then
          local id
          local entry = type(ni.activeEntry) == "table" and num(ni.activeEntry.entryID)
          local ei = entry and try(C_Traits and C_Traits.GetEntryInfo, cfg, entry)
          local def = type(ei) == "table" and num(ei.definitionID)
          local di = def and try(C_Traits and C_Traits.GetDefinitionInfo, def)
          local spell = type(di) == "table" and num(di.spellID)
          id = spell and tostring(math.floor(spell)) or ("n" .. math.floor(num(node) or 0))
          pairs_[#pairs_ + 1] = id .. "=" .. math.floor(r)
          pts = pts + r
        end
      end
    end
  end
  return table.concat(pairs_, ","), pts
end

-- Defense: UnitDefense where it exists (absent on Forever), else the Defense skill line (rank + modifier).
local function readDefense()
  local base, mod = try(UnitDefense, "player")
  base = num(base)
  if base then return base + (num(mod) or 0) end
  local n = num(try(GetNumSkillLines))
  if not n then return nil end
  for i = 1, math.min(n, 80) do
    local name, header, _, rank, temp, modifier = try(GetSkillLineInfo, i)
    if not clean(header) and clean(name) == "Defense" and num(rank) then
      return num(rank) + (num(temp) or 0) + (num(modifier) or 0)
    end
  end
  return nil
end

local function snapshot()
  local miss, st = {}, {}
  local function put(key, v) v = num(v); if v then st[#st + 1] = key .. "=" .. fmt(v) else miss[#miss + 1] = key end end
  local snap = { v = "1" }
  local lvl = num(try(UnitLevel, "player"))
  snap.lvl = lvl and tostring(math.floor(lvl)) or nil
  local _, cls = try(UnitClass, "player")
  cls = clean(cls)
  snap.cls = type(cls) == "string" and CLASSES[cls] and cls or nil
  if not snap.lvl then miss[#miss + 1] = "lvl" end
  if not snap.cls then miss[#miss + 1] = "cls" end
  local tal, pts = readTalents()
  if tal then snap.tal = tal; snap.pts = tostring(math.floor(pts)) else miss[#miss + 1] = "tal" end
  local gear = {}
  for slot = 1, 19 do
    local link = clean(try(GetInventoryItemLink, "player", slot))
    if type(link) == "string" then
      local id, ench, suffix = link:match("|Hitem:(%d+):(%d*):[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d*)")
      if not id then id, ench = link:match("|Hitem:(%d+):(%d*)") end
      if id then gear[#gear + 1] = slot .. "=" .. id .. ":" .. (ench or "") .. ":" .. (suffix or "") end
    end
  end
  snap.gear = table.concat(gear, ",")
  put("hp", try(UnitHealthMax, "player"))
  put("mp", try(UnitPowerMax, "player", 0))
  put("arm", (select(2, try(UnitArmor, "player"))))
  put("def", readDefense())
  local names = { "str", "agi", "sta", "int", "spi" }
  for i = 1, 5 do put(names[i], (select(2, try(UnitStat, "player", i)))) end
  put("dodge", try(GetDodgeChance)); put("parry", try(GetParryChance)); put("block", try(GetBlockChance))
  put("hit", try(GetHitModifier)); put("shit", try(GetSpellHitModifier))
  put("crit", try(GetCritChance)); put("rcrit", try(GetRangedCritChance))
  for school = 2, 7 do put("sc" .. school, try(GetSpellCritChance, school)) end
  for school = 2, 7 do put("sd" .. school, try(GetSpellBonusDamage, school)) end
  put("heal", try(GetSpellBonusHealing))
  local regen, casting = try(GetManaRegen)
  put("mp5", num(regen) and num(regen) * 5); put("mp5c", num(casting) and num(casting) * 5)
  local apBase, apPos, apNeg = try(UnitAttackPower, "player")
  put("ap", num(apBase) and (num(apBase) + (num(apPos) or 0) + (num(apNeg) or 0)))
  local rBase, rPos, rNeg = try(UnitRangedAttackPower, "player")
  put("rap", num(rBase) and (num(rBase) + (num(rPos) or 0) + (num(rNeg) or 0)))
  snap.st = table.concat(st, ",")
  snap.miss = table.concat(miss, ",")
  local me = DT.myKey()
  snap.dc = me and store().discord[me] or nil                           -- K14: your own Discord name, only yours
  return snap
end
DT._kitSnapshot = snapshot

-- ---------------------------------------------------------------- when (K4) and sending (K5, K6)

local pending = false          -- a snapshot is due once combat ends
local settling, debouncing = false, false
local lastSent, lastSentAt = nil, nil
local debugFast = false        -- /dt debug kit: the resend window is RESEND_DEBUG (this session only)

local function inCombat() return try(InCombatLockdown) == true or try(UnitAffectingCombat, "player") == true end
local function lockdown() return try(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) == true end
local function inRaid() local _, kind = try(IsInInstance); return clean(kind) == "raid" end

local function digest(s) return table.concat({ s.lvl or "", s.cls or "", s.pts or "", s.tal or "", s.gear or "", s.st or "", s.dc or "" }, "|") end

local function take(why)
  if not DT.enabled("kit") or not DT.isMember() then return end
  if inCombat() or lockdown() then pending = true return end             -- guard: never in combat or lockdown (K4)
  pending = false
  local snap = snapshot()
  local k = store()
  snap.t = DT.epoch(); snap.date = DT.stamp():sub(1, 10)
  k.mine = snap
  if not sharing() then return snap end                                  -- guard: share gate on sending (K5)
  local d = digest(snap)
  local window = debugFast and RESEND_DEBUG or RESEND
  local now = DT.now()
  if lastSent == d and lastSentAt and now - lastSentAt < window then return snap end   -- guard: unchanged inside 30 min (K5)
  lastSent, lastSentAt = d, now
  DT.send("KIT", { v = snap.v, lvl = snap.lvl, cls = snap.cls, pts = snap.pts, tal = snap.tal, gear = snap.gear,
    st = snap.st, miss = snap.miss, dc = snap.dc })
  return snap
end
DT._kitTake = take

-- K13 (Tim, 13 Dec 14:44, amending K5's default and replacing K10): "default it to on with a 1st time message for
-- people to accept and confirm they are happy to share". One window per character, after login, out of combat:
-- Share (switches kit.share on) or No thanks (stays off, never asked again). Closed without an answer: asked again
-- at the next login. Nothing is sent before Share. kit.asked[key] = "yes" | "no".
local askVp, askDue
local function answer(yes)
  local me = DT.myKey()
  if me then store().asked[me] = yes and "yes" or "no" end              -- guard: an answer is final (K13)
  if askVp then askVp:Hide() end
  if yes then
    DT.set("kit", "share", true)
    DT.out("sharing your raid kit with guild officers. /dt kit share off stops it.")
  else
    DT.out("not sharing your raid kit. /dt kit share on if you change your mind.")
  end
end
DT._kitAnswer = answer

local function buildAsk()
  if askVp then return end
  askVp = DT.viewport({ id = "kitask", title = "Raid reports", search = false, width = 380, height = 190 })
  local body = askVp.body
  local t = DT.text(body, "block", { width = body.dtWidth })
  t:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
  DT.setText(t, ASK_TEXT)
  local function size() t:SetHeight(DT.textHeight(t, body.dtWidth)) end   -- a block sized from its text (R-F4-1)
  size()
  DT.skin(size)
  askVp.text = t
  local yes = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
  yes:SetSize(140, 24); yes:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, 0); yes:SetText("Share")
  yes:SetScript("OnClick", function() answer(true) end)
  local no = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
  no:SetSize(140, 24); no:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0); no:SetText("No thanks")
  no:SetScript("OnClick", function() answer(false) end)
  askVp.yes, askVp.no = yes, no
end

local function ask()
  askDue = false
  if not DT.enabled("kit") or not DT.isMember() or sharing() then return end
  local me = DT.myKey()
  if not me or store().asked[me] then return end                         -- guard: asked until answered, then never (K13)
  if inCombat() then askDue = true return end
  buildAsk()
  askVp:Show()
end
DT._kitAsk = ask

local loginAsked = false
local function login()
  if loginAsked then return end
  loginAsked = true
  if not DT.after(ASK_DELAY, ask) then ask() end
end

local function zone()
  login()
  if not inRaid() then return end
  if settling then return end
  settling = true
  if not DT.after(SETTLE, function() settling = false; take("raid") end) then settling = false; take("raid") end
end

local function changed()
  if not inRaid() or debouncing then return end
  debouncing = true
  if not DT.after(DEBOUNCE, function() debouncing = false; take("change") end) then debouncing = false; take("change") end
end

local function regen()
  if pending then take("after combat") end
  if askDue then ask() end
end

local function shareChanged(on)
  lastSent, lastSentAt = nil, nil
  local me = DT.myKey()
  if me then store().asked[me] = on and "yes" or "no" end                -- a choice on the card or typed counts as the answer (K13)
  if vp and vp:IsShown() then vp:setFooter(footer()) end
  if on then take("share on") return end
  DT.send("KIT", { off = "1" })                                          -- guard: withdrawn when sharing off (K6)
end

-- ---------------------------------------------------------------- keeping (K7, K8)

local function amOfficer()
  local me = DT.myKey()
  local rank = me and DT.rankOf and DT.rankOf(me)
  return type(rank) == "number" and rank <= (tonumber(DT.Config.OFFICER_MAX_RANK) or 1)
end
DT._kitOfficer = amOfficer

local function list(s, max, item)
  if s == nil or s == "" then return true end
  if type(s) ~= "string" or #s > 2000 then return false end
  local n = 0
  for part in (s .. ","):gmatch("([^,]*),") do
    n = n + 1
    if n > max or not item(part) then return false end
  end
  return true
end

-- K14: a Discord username as Discord makes them now: 2-32 of a-z, 0-9, _ and . (no two dots running).
local function discordOk(s)
  return type(s) == "string" and #s >= 2 and #s <= 32 and s:match("^[a-z0-9_%.]+$") ~= nil and not s:find("..", 1, true)
end
DT._kitDiscordOk = discordOk

local function valid(f)
  if f.v ~= "1" then return false end
  local lvl = type(f.lvl) == "string" and f.lvl:match("^%d%d?$") and tonumber(f.lvl)
  if not lvl or lvl < 1 or lvl > 70 then return false end
  if type(f.cls) ~= "string" or not CLASSES[f.cls] then return false end
  if f.pts ~= nil and (type(f.pts) ~= "string" or not f.pts:match("^%d%d?%d?$")) then return false end
  if not list(f.tal, 120, function(x) return #x <= 24 and (x:match("^%d+=%d%d?$") or x:match("^n%d+=%d%d?$")) end) then return false end
  if not list(f.gear, 19, function(x)
    local slot, item = x:match("^(%d%d?)=(.+)$")
    return slot and tonumber(slot) >= 1 and tonumber(slot) <= 19 and #item <= 32 and item:match("^%d+:%d*:%-?%d*$")
  end) then return false end
  if not list(f.st, 60, function(x)
    local key, v = x:match("^([a-z][a-z0-9]*)=(%-?%d+%.?%d*)$")
    v = v and tonumber(v)
    return key and #key <= 8 and v and v >= -1000 and v <= 100000
  end) then return false end
  if not list(f.miss, 60, function(x) return #x <= 8 and x:match("^[a-z][a-z0-9]*$") end) then return false end
  if f.dc ~= nil and not DT._kitDiscordOk(f.dc) then return false end    -- K14: a Discord username's shape
  return true
end
DT._kitValid = valid

local function bad() local k = store(); k.badKit = k.badKit + 1 end

local function keep(from, f)
  local k = store()
  local entry = { v = f.v, lvl = f.lvl, cls = f.cls, pts = f.pts, tal = f.tal, gear = f.gear, st = f.st, miss = f.miss, dc = f.dc,
    t = DT.epoch(), date = DT.stamp():sub(1, 10) }                       -- unknown keys dropped (K8)
  local listFor = k.got[from]
  if type(listFor) ~= "table" then
    local n, oldestKey, oldestT = 0, nil, nil
    for key, l in pairs(k.got) do
      n = n + 1
      local t = type(l) == "table" and type(l[1]) == "table" and l[1].t or 0
      if not oldestT or t < oldestT then oldestKey, oldestT = key, t end
    end
    if n >= MAX_SENDERS and oldestKey then k.got[oldestKey] = nil end   -- guard: 60 senders (K7)
    listFor = {}
    k.got[from] = listFor
  end
  if listFor[1] and listFor[1].date == entry.date then table.remove(listFor, 1) end   -- guard: one per date (K7)
  table.insert(listFor, 1, entry)
  while #listFor > MAX_PER do table.remove(listFor) end                 -- guard: 8 per sender (K7)
end

DT.on("KIT", function(from, f)
  if not DT.enabled("kit") then return end                               -- guard: off ignores inbound (kit)
  if f.off ~= nil then
    if f.off == "1" and f.v == nil then
      store().got[from] = nil                                            -- guard: delete on withdrawal (K6)
    else
      bad()
    end
    return
  end
  if not valid(f) then bad() return end                                  -- guard: KIT validation (K8)
  if not amOfficer() then local k = store(); k.dropped = k.dropped + 1 return end   -- guard: officers keep (K7)
  keep(from, f)
end)

-- ---------------------------------------------------------------- the window (K9) and the officers' list (K11)

local SLOTS = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist", "Hands", "Finger",
  "Finger", "Trinket", "Trinket", "Back", "Main hand", "Off hand", "Ranged", "Tabard" }
local STAT_LABELS = {
  { "hp", "Health" }, { "mp", "Mana" }, { "arm", "Armour" }, { "def", "Defense" }, { "dodge", "Dodge %" },
  { "parry", "Parry %" }, { "block", "Block %" }, { "hit", "Hit %" }, { "crit", "Crit %" }, { "rcrit", "Ranged crit %" },
  { "shit", "Spell hit %" }, { "sc6", "Spell crit % (shadow)" }, { "sc3", "Spell crit % (fire)" }, { "sd6", "Spell damage (shadow)" },
  { "sd3", "Spell damage (fire)" }, { "sd5", "Spell damage (frost)" }, { "sd4", "Spell damage (nature)" },
  { "sd7", "Spell damage (arcane)" }, { "sd2", "Spell damage (holy)" }, { "heal", "Healing" }, { "mp5", "Mana per 5" },
  { "mp5c", "Mana per 5 (casting)" }, { "ap", "Attack power" }, { "rap", "Ranged attack power" },
  { "str", "Strength" }, { "agi", "Agility" }, { "sta", "Stamina" }, { "int", "Intellect" }, { "spi", "Spirit" },
}

local function parse(s)
  local t = {}
  for part in ((s or "") .. ","):gmatch("([^,]*),") do
    local key, v = part:match("^([^=]+)=(.+)$")
    if key then t[key] = v end
  end
  return t
end

local function itemName(id)
  local n = clean(try(C_Item and C_Item.GetItemNameByID, tonumber(id)))
  if type(n) == "string" and n ~= "" then return n end
  try(C_Item and C_Item.RequestLoadItemDataByID, tonumber(id))
  return "item " .. id
end

function DT.kitRows(snap)
  local rows = {}
  if type(snap) ~= "table" then return rows end
  local function row(label, value) rows[#rows + 1] = { label = label, value = value, search = label .. " " .. value } end
  local cls = snap.cls and (snap.cls:sub(1, 1) .. snap.cls:sub(2):lower()) or "?"
  row("Character", "level " .. (snap.lvl or "?") .. " " .. cls)
  local n = 0
  for _ in ((snap.tal or "") .. ","):gmatch("([^,]+),") do n = n + 1 end
  row("Talents", snap.tal and ((snap.pts or "?") .. " points, " .. n .. " talents") or "not readable")
  local gear = parse(snap.gear)
  for slot = 1, 19 do
    local g = gear[tostring(slot)]
    if g then
      local id, ench = g:match("^(%d+):(%d*)")
      row(SLOTS[slot], itemName(id) .. ((ench and ench ~= "" and ench ~= "0") and " (enchanted)" or ""))
    end
  end
  local st = parse(snap.st)
  for _, l in ipairs(STAT_LABELS) do if st[l[1]] then row(l[2], st[l[1]]) end end
  if snap.miss and snap.miss ~= "" then row("Not readable", snap.miss) end
  if snap.dc then row("Discord", snap.dc) end
  if snap.date then row("Taken", snap.date) end
  return rows
end

footer = function() return "Shared with guild officers for raid reports. Sharing is " .. (sharing() and "on" or "off")
  .. ": /dt kit share " .. (sharing() and "off" or "on") end
DT._kitFooter = footer

local function build()
  if vp then return end
  model = DT.listModel()
  vp = DT.viewport({ id = "kit", title = "Raid kit", search = false, width = 420, height = 380, footer = footer() })
  listW = DT.list(vp.body, model, { count = 16, tipCovers = { "value" },
    empty = function(m) if #m.rows == 0 then return EMPTY end end,
    tip = function(row, tt) tt:AddLine(DT.safe(row.label .. ": " .. row.value, 80)) end,
    columns = { { key = "label", fixed = true, colour = "muted" }, { key = "value", flex = true } } })
end

local function view()
  build()
  vp:setFooter(footer())
  model:set(DT.kitRows(store().mine))
  listW:refresh()
  vp:Show()
end
DT._kitView = function() return vp, listW end

local function officerList()
  if not amOfficer() then return DT.out(OFFICERS_ONLY) end              -- guard: the list is officers only (K11)
  local k = store()
  local keys = {}
  for key in pairs(k.got) do keys[#keys + 1] = key end
  if #keys == 0 then return DT.out("No kits kept yet. Only guildies running the addon who share their kit.") end
  local name = DT.namer(keys)
  table.sort(keys, function(a, b) return name(a):lower() < name(b):lower() end)
  for _, key in ipairs(keys) do
    local e = k.got[key][1]
    if type(e) == "table" then
      local cls = e.cls and (e.cls:sub(1, 1) .. e.cls:sub(2):lower()) or "?"
      DT.out(name(key) .. ": " .. (e.date or "?") .. ", level " .. (e.lvl or "?") .. " " .. cls)
    end
  end
end

-- ---------------------------------------------------------------- verbs

local function verb(args)
  if not DT.enabled("kit") then return DT.out(OFF) end                 -- guard: off verbs do nothing else (kit)
  local w = (args or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if w == "" then
    if inCombat() then DT.out("In combat. Showing your last kit; it refreshes after the fight.") pending = true
    else take("asked") end
    return view()
  elseif w == "probe" then return runProbe(false)
  elseif w == "probe all" then return runProbe(true)
  elseif w == "share on" then
    DT.set("kit", "share", true)
    return DT.out("sharing your raid kit with guild officers.")
  elseif w == "share off" then
    DT.set("kit", "share", false)
    return DT.out("not sharing your raid kit. Officers' copies are being withdrawn.")
  elseif w == "share" then
    return DT.out("sharing your raid kit is " .. (sharing() and "on" or "off") .. ". /dt kit share on/off")
  elseif w == "list" then return officerList()
  end
  return DT.out("/dt kit, /dt kit share on/off, /dt kit list, /dt kit probe")
end

-- K14: /dt discord <name> | off | (alone: what is saved). Saved per character; sent with your kit, never alone.
local function discordVerb(args)
  if not DT.enabled("kit") then return DT.out(OFF) end                 -- guard: off verbs do nothing else (discord)
  local me = DT.myKey()
  if not me then return end
  local d = store().discord
  local w = (args or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^@", "")
  if w == "" then
    if d[me] then return DT.out("your Discord name here: " .. d[me] .. ". " .. DISCORD_USAGE) end
    return DT.out("no Discord name saved. " .. DISCORD_USAGE)
  end
  if w == "off" then
    d[me] = nil
    DT.out("Discord name forgotten. A link the bot already made stays; a Crypt Keeper can move it.")
  elseif not discordOk(w) then
    return DT.out("that isn't a Discord username (2-32 of a-z, 0-9, _ and .). " .. DISCORD_USAGE)
  else
    d[me] = w
    if sharing() then
      DT.out("Discord name saved: " .. w .. ". It goes with your raid kit; /raidreport knows you after the next raid.")
    else
      DT.out("Discord name saved: " .. w .. ". It only goes with your raid kit, which you aren't sharing: /dt kit share on.")
    end
  end
  lastSent, lastSentAt = nil, nil                                        -- changed: send it with the next kit
  take("discord")
end
DT._kitDiscord = discordVerb

DT.keySource(function() return store().got end)

DT.module({
  id = "kit",
  title = "Raid kit",
  optional = true,
  switchDesc = "Switches Raid kit on or off. It records your own gear, talents and stats for raid reports; it shares nothing until you say so.",
  settings = {
    { key = "share", type = "bool", default = false, label = "Share my raid kit", verb = "kit share on|off",
      onChange = shareChanged,
      desc = "Sends your own gear, talents and character-sheet stats to guild officers running Dead Tired, for raid reports. Off until you switch it on; switching it off withdraws it." },
  },
  verbs = {
    { verb = "kit", usage = "kit [share on/off|list|probe]", fn = verb },
    { verb = "discord", usage = "discord <your Discord name>|off", fn = discordVerb },
    { verb = "debug kit", usage = "debug kit", fn = function()
        debugFast = true
        lastSent, lastSentAt = nil, nil
        return DT.out("kit: resend window " .. RESEND_DEBUG .. " s until /reload.")
      end },
  },
  init = function() store() end,
  fit = function() build(); model:set(DT.kitRows(store().mine)); listW:refresh(); buildAsk() end,
  events = {
    PLAYER_ENTERING_WORLD = zone,
    ZONE_CHANGED_NEW_AREA = zone,
    READY_CHECK = function() take("ready check") end,
    PLAYER_EQUIPMENT_CHANGED = changed,
    TRAIT_CONFIG_UPDATED = changed,
    PLAYER_REGEN_ENABLED = regen,
  },
})

-- For the offline tests only.
DT._kit = { probe = probe, store = store, OFF = OFF, ASK_TEXT = ASK_TEXT, askVp = function() return askVp end, EMPTY = EMPTY, OFFICERS_ONLY = OFFICERS_ONLY,
  MAX_PER = MAX_PER, MAX_SENDERS = MAX_SENDERS, pending = function() return pending end }
