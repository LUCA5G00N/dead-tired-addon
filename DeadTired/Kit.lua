-- Dead Tired: raid kit. Your own talents, gear and character-sheet stats, recorded on your own client for
-- raid reports, shared with guild officers only after /dt kit share on (docs/COWORK_BRIEF_dt_raidkit.md, K1-K12).
--
-- THIS COMMIT IS TASK 2 ONLY: the probe. /dt kit probe asks the client, once, which of the calls the kit would
-- use exist, answer, and answer with a secret value, and saves the answers in DeadTiredDB.kit.probe so Tim can
-- send them from the SavedVariables file. It reads only "player": never another unit, never a combat event, never
-- the combat log. It sends nothing.

local ADDON, ns = ...
local DT = ns.DT
local secret = DT.secret

local OFF = "kit.enabled = off"
local MAX_LINES = 120

local function store()
  local db = DT.db()
  if type(db.kit) ~= "table" then db.kit = {} end
  return db.kit
end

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

local function verb(args)
  if not DT.enabled("kit") then return DT.out(OFF) end                 -- guard: off verbs do nothing else (kit)
  local w = (args or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
  if w == "probe" then return runProbe(false)
  elseif w == "probe all" then return runProbe(true) end
  return DT.out("/dt kit probe. The rest of the raid kit is still being built.")
end

DT.module({
  id = "kit",
  title = "Raid kit",
  optional = true,
  switchDesc = "Switches Raid kit on or off. It records your own gear, talents and stats for raid reports; it shares nothing until you say so.",
  verbs = {
    { verb = "kit", usage = "kit probe", fn = verb },
  },
  init = function() store() end,
})

-- For the offline tests only.
DT._kit = { probe = probe, store = store, OFF = OFF }
