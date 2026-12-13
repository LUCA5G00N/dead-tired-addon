-- Offline checks for Kit.lua (dt_raidkit). This commit: Task 2, the probe.
--   lua5.1 DeadTired/tests/test_kit.lua
-- Stubs per client: the classic talent globals, C_ClassTalents / C_Traits, GetInventoryItemLink and the stat calls,
-- each recording the unit it was asked about in c.units.
local dir = (arg and arg[0] or ""):match("^(.*)[/\\][^/\\]+$") or "."
local H = dofile(dir .. "/harness.lua")
local check = H.check
local G = "DEAD TIRED"

local SECRET_HIT = {}   -- a value the client marks secret
local SECRET_ARM = {}   -- a secret second return (try checks only the first)

local function stub(c)
  c.units = {}
  if c.opts.bare then return end
  local env = c.env
  local function E(k, v) rawset(env, k, v) end
  local function u(x) c.units[#c.units + 1] = x end
  E("GetNumTalentTabs", function() return 3 end)
  E("GetTalentTabInfo", function(t) return t, "Tree" .. t, "", 0, t == 1 and 31 or 0 end)
  E("GetNumTalents", function() return 4 end)
  E("GetTalentInfo", function(t, i) return "T" .. t .. i, 0, 1, i, (t == 1 and i <= 2) and 5 or 0, 5 end)
  E("C_ClassTalents", { GetActiveConfigID = function() return nil end })
  E("GetInventoryItemLink", function(unit, slot)
    u(unit)
    if slot == 1 then return "|cffa335ee|Hitem:16955:2543::::::::60:::::|h[Helm]|h|r" end
    if slot == 5 then return "|cffa335ee|Hitem:16966:0::::::::60:::::|h[Chest]|h|r" end
  end)
  E("UnitLevel", function(unit) u(unit) return 60 end)
  E("UnitHealthMax", function(unit) u(unit) return 5000 end)
  E("GetSpellHitModifier", function() if c.opts.secretHit then return SECRET_HIT end return 5 end)
  E("GetSpellCritChance", function(s) return 7.5 end)
  E("GetSpellBonusDamage", function(s) return 575 end)
  E("GetDodgeChance", function() error("boom") end)
  if c.opts.secretHit then c.secrets[SECRET_HIT] = true end
end

local function mk(w, o)
  if o.guild == nil then o.guild = G end
  local setup = o.setup
  o.setup = function(c) stub(c); if setup then setup(c) end end
  return w:client(o)
end

local function line(lines, prefix)
  for _, l in ipairs(lines) do if l:sub(1, #prefix + 1) == prefix .. ":" then return l:sub(#prefix + 3) end end
end

-- ---------------------------------------------------------------- the probe
do
  local w = H.world()
  local a = mk(w, { name = "Stromham", full = "Stromham Hamson" })
  a:login(); w:advance(5)
  local DT = a.DT
  local sentBefore = #a.sent
  check("module registered, On by default", DT.byId.kit ~= nil and DT.enabled("kit"))
  a:slash("kit probe")
  local p = a:db().kit.probe
  check("probe saved with its time and version", type(p) == "table" and p.version == DT.VERSION and type(p.at) == "string")
  local L = p.lines
  check("classic talents counted (2 talents, 10 points)", line(L, "classic talents taken") == "2 talents, 10 points")
  check("tree 1 shows its spent points", (line(L, "GetTalentTabInfo(1)") or ""):match("31") ~= nil)
  check("gear: 2 slots, 1 enchanted", line(L, "GetInventoryItemLink(player, 1-19)") == "2 slots, 1 enchanted")
  check("a stat that answers is shown", line(L, "GetSpellHitModifier") == "5" and line(L, "GetSpellBonusDamage(6)") == "575")
  check("a missing call is 'missing'", line(L, "GetParryChance") == "missing")
  check("a call that errors is 'error'", line(L, "GetDodgeChance") == "error")
  check("no active config: C_Traits not walked", line(L, "C_ClassTalents.GetActiveConfigID") == "nil"
    and line(L, "C_Traits.GetConfigInfo treeIDs") == nil)
  check("the summary line prints, with the counts", a:said("kit probe: ") and a:said("Saved; log out to write it."))
  check("the short form prints the key lines only", a:said("GetSpellHitModifier: 5") and not a:said("UnitStat(player,1)"))
  a:slash("kit probe all")
  check("probe all prints every line", a:said("UnitStat(player,1): missing"))
  local others = 0
  for _, x in ipairs(a.units) do if x ~= "player" then others = others + 1 end end
  check("only 'player' is ever asked about", #a.units > 0 and others == 0)
  w:advance(5)
  check("the probe sends nothing", #a.sent == sentBefore)
end

-- a secret value is reported as secret, never shown
do
  local w = H.world()
  local a = mk(w, { name = "Vespera", full = "Vespera Ash", secretHit = true })
  a:login(); w:advance(5)
  a:slash("kit probe")
  check("a secret answer reads 'secret'", line(a:db().kit.probe.lines, "GetSpellHitModifier") == "secret")
  check("the summary counts it", a:said("1 secret"))
end

-- every candidate missing: the probe still runs
do
  local w = H.world()
  local a = mk(w, { name = "Echo", full = "Echo Nightclaw", bare = true })
  a:login(); w:advance(5)
  local ok = pcall(a.slash, a, "kit probe")
  local L = a:db().kit and a:db().kit.probe and a:db().kit.probe.lines or {}
  check("with nothing there the probe doesn't error", ok and #L > 20 and #a.errors == 0)
  check("and says so", line(L, "GetNumTalentTabs") == "missing" and line(L, "classic talents taken") == "0 talents, 0 points")
end

-- off: the verb does nothing else
do
  local w = H.world()
  local a = mk(w, { name = "Stromham", full = "Stromham Hamson" })
  a:login(); w:advance(5)
  a.DT.set("kit", "enabled", false)
  a:slash("kit probe")
  check("off: /dt kit answers kit.enabled = off, saves nothing", a:said("kit.enabled = off") and a:db().kit.probe == nil)
end

-- static: Kit.lua passes only "player" to unit calls
do
  local f = assert(io.open(H.addonDir .. "/Kit.lua"))
  local src = f:read("*a"); f:close()
  local bad = 0
  for unit in src:gmatch('Unit%w+%(%s*"([^"]+)"') do if unit ~= "player" then bad = bad + 1 end end
  for unit in src:gmatch('GetInventoryItemLink[^,]*,%s*"([^"]+)"') do if unit ~= "player" then bad = bad + 1 end end
  check("static: no unit but 'player' in Kit.lua", bad == 0 and src:find('"player"') ~= nil)
  check("static: no combat-log call in Kit.lua", not src:find("CombatLog") and not src:find("ENCOUNTER_"))
end


-- ================================================================ the kit (Tasks 3-7)

local R2 = "CAMWOW EU4 Realm 2 PvP"
local K2 = "CAMWOWEU4Realm2PvP-"
local NAMES = { [16955] = "Judgement Crown", [16966] = "Judgement Breastplate" }

-- A fuller client: C_Traits with 51 talents, 19 slots, the stats, Defense from the skill lines, the instance and combat.
local function full(c)
  local env = c.env
  local function E(k, v) rawset(env, k, v) end
  c.inst, c.combat, c.gearBump = "none", false, 0
  c.dateStr = "2026-12-13 20:00:00"
  E("date", function(f) if f then return c.dateStr end return c.dateStr end)
  E("IsInInstance", function() return c.inst ~= "none", c.inst end)
  E("InCombatLockdown", function() return c.combat end)
  E("UnitClass", function(u) c.units[#c.units + 1] = u return "Paladin", "PALADIN", 2 end)
  E("UnitLevel", function(u) c.units[#c.units + 1] = u return 60 end)
  E("C_ClassTalents", { GetActiveConfigID = function() return 417314 end })
  local nodes = {}
  for n = 1, 60 do nodes[n] = 1000 + n end
  E("C_Traits", {
    GetConfigInfo = function(cfg) return { treeIDs = { 1100 } } end,
    GetTreeNodes = function(tree) return nodes end,
    GetNodeInfo = function(cfg, node)
      local i = node - 1000
      return { ranksPurchased = i <= 51 and 1 or 0, activeEntry = { entryID = 5000 + i } }
    end,
    GetEntryInfo = function(cfg, e) return { definitionID = 7000 + (e - 5000) } end,
    GetDefinitionInfo = function(d) local i = d - 7000; if i == 51 then return {} end return { spellID = 20000 + i } end,
  })
  E("GetInventoryItemLink", function(unit, slot)
    c.units[#c.units + 1] = unit
    if slot == 4 or slot == 19 then return nil end
    local id = slot == 1 and 16955 or slot == 5 and 16966 or (230000 + slot)
    return "|cffa335ee|Hitem:" .. id .. ":" .. (slot <= 3 and 2543 or 0) .. ":0:0:0:0:" .. (slot == 11 and -15 or 0)
      .. "::60:::::|h[x]|h|r" .. (c.gearBump > 0 and "" or "")
  end)
  E("UnitHealthMax", function(u) c.units[#c.units + 1] = u return 6186 + c.gearBump end)
  E("UnitPowerMax", function(u) c.units[#c.units + 1] = u return 3407 end)
  E("UnitArmor", function(u) c.units[#c.units + 1] = u if c.opts.secretHit then return 883, SECRET_ARM end return 883, 7421, 7421, 6538 end)
  E("GetNumSkillLines", function() return 3 end)
  E("GetSkillLineInfo", function(i)
    if i == 1 then return "Weapon Skills", true end
    if i == 2 then return "Defense", false, nil, 300, 0, 101 end
    return "Swords", false, nil, 300, 0, 0
  end)
  E("UnitStat", function(u, i) c.units[#c.units + 1] = u return 219, 219, 115, 0 end)
  E("GetDodgeChance", function() return 10.680643081665 end)
  E("GetParryChance", function() return 8.08 end)
  E("GetBlockChance", function() return 8.08 end)
  E("GetHitModifier", function() return 3 end)
  E("GetSpellHitModifier", function() if c.opts.secretHit then return SECRET_HIT end return 3 end)
  E("GetCritChance", function() return 21.804599761963 end)
  E("GetRangedCritChance", function() return 20.8 end)
  E("GetSpellCritChance", function() return 22.421499252319 end)
  E("GetSpellBonusDamage", function() return 129 end)
  E("GetSpellBonusHealing", function() return 129 end)
  E("GetManaRegen", function() return 20.8, 2.8 end)
  E("UnitAttackPower", function(u) c.units[#c.units + 1] = u return 598, 158, 0 end)
  E("UnitRangedAttackPower", function(u) c.units[#c.units + 1] = u return 0, 158, 0 end)
  E("GetNumGuildMembers", function() return #c.world.guildRoster end)
  E("GetGuildRosterInfo", function(i) local e = c.world.guildRoster[i]; if e then return e[1], "rank", e[2] end end)
  E("C_Item", { GetItemNameByID = function(id) return NAMES[id] end, RequestLoadItemDataByID = function() end })
  if c.opts.secretHit then c.secrets[SECRET_HIT] = true; c.secrets[SECRET_ARM] = true end
end

local function mk2(w, o)
  o.realm = o.realm or R2
  if o.guild == nil then o.guild = G end
  local setup = o.setup
  o.setup = function(c) c.units = {}; full(c); if setup then setup(c) end end
  local c = w:client(o)
  c.kitsSent = {}
  c.DT.listen("sent", function(kind, data)
    if kind == "KIT" then
      local wire = c.DT._comms.encode("KIT", data, c:key())
      c.kitsSent[#c.kitsSent + 1] = { d = data, len = #wire }
    end
  end)
  return c
end

local function kits(c) return c.kitsSent end
local function inject(c, from, d)
  c.DT._comms.inbound("DEADTIRED", c.DT._comms.encode("KIT", d, from), "GUILD", from:match("%-(.+)$"))
end
local function enterRaid(c, w) c.inst = "raid"; c:fire("ZONE_CHANGED_NEW_AREA"); w:advance(6) end

local function world()
  local w = H.world()
  w.guildRoster = {
    { "Stromham Hamson-CAMWOWEU4Realm2PvP", 0 },
    { "Vespera Ash-CAMWOWEU4Realm2PvP", 4 },
    { "Echo Nightclaw-CAMWOWEU4Realm2PvP", 4 },
  }
  return w
end

local function goodKit(over)
  local d = { v = "1", lvl = "60", cls = "WARLOCK", pts = "51", tal = "18288=1,17803=5,n1044=2",
    gear = "1=16955:2543:0,11=230011::-15", st = "hp=4200,shit=8,sd6=575", miss = "def" }
  for k, v in pairs(over or {}) do if v == false then d[k] = nil else d[k] = v end end
  return d
end

-- ---------------------------------------------------------------- K2, K3: the snapshot
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  a:login(); w:advance(5)
  a:slash("kit")
  local m = a:db().kit.mine
  check("K2 snapshot: level, class, version", m and m.v == "1" and m.lvl == "60" and m.cls == "PALADIN")
  check("K3 talents from C_Traits: 51 points, spellID=rank, a node without a spell as n<id>", m.pts == "51"
    and m.tal:match("^20001=1,20002=1") and m.tal:find("n1051=1", 1, true) and not m.tal:find("1052", 1, true))
  check("K2 gear: 17 slots as slot=id:enchant:suffix (empty slots left out)", select(2, m.gear:gsub("=", "")) == 17
    and m.gear:find("1=16955:2543:0", 1, true) and m.gear:find("11=230011:0:-15", 1, true) and not m.gear:find(",4=", 1, true))
  check("K2 stats: health, armour, spell hit, crit rounded", m.st:find("hp=6186", 1, true) and m.st:find("arm=7421", 1, true)
    and m.st:find("shit=3", 1, true) and m.st:find("crit=21.8", 1, true) and m.st:find("sd6=129", 1, true))
  check("K3 Defense from the skill line (UnitDefense absent): 300 + 101", m.st:find("def=401", 1, true) ~= nil)
  check("K2 mana regen as mp5", m.st:find("mp5=104", 1, true) and m.st:find("mp5c=14", 1, true))
  check("nothing missing on a full client", m.miss == "")
  local others = 0
  for _, x in ipairs(a.units) do if x ~= "player" then others = others + 1 end end
  check("only 'player' is asked about", others == 0)
end
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson", secretHit = true,
    setup = function(c) rawset(c.env, "C_ClassTalents", nil); rawset(c.env, "GetNumSkillLines", nil) end })
  a:login(); w:advance(5)
  a:slash("kit")
  local m = a:db().kit.mine
  check("K2 a secret stat lands in miss, not in st", m.miss:find("shit", 1, true) and not m.st:find("shit=", 1, true))
  check("K2 a secret second return (armour) lands in miss", m.miss:find("arm", 1, true) and not m.st:find("arm=", 1, true))
  check("K3 no talent source: tal in miss, no pts", m.tal == nil and m.pts == nil and m.miss:find("tal", 1, true))
  check("no Defense source: def in miss", m.miss:find("def", 1, true) ~= nil)
end

-- ---------------------------------------------------------------- K4, K5, K10: when, and the share gate
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  a:login(); v:login(); w:advance(30)
  local DT = v.DT
  check("K5 sharing off by default; the card has its typed path", DT.get("kit", "share") == false
    and DT.setting("kit", "share").verb == "kit share on|off")
  v.printed = {}
  enterRaid(v, w)
  check("K4 entering a raid takes a snapshot", v:db().kit.mine ~= nil)
  check("K5 sharing off: nothing sent", #kits(v) == 0)
  check("K10 is gone: no line on raid entry", not v:said("Raid reports can check"))
  v:slash("kit share on"); w:advance(1)
  check("K5 share on sends your kit at once", #kits(v) == 1 and v:said("sharing your raid kit with guild officers.") ~= nil)
  local keep = a:db().kit.got[K2 .. "Vespera Ash"]
  check("K7 the officer keeps it", keep and #keep == 1 and keep[1].cls == "PALADIN" and keep[1].pts == "51")
  v:fire("READY_CHECK"); w:advance(1)
  check("K5 unchanged inside 30 min: not re-sent", #kits(v) == 1)
  v.gearBump = 1
  v:fire("READY_CHECK"); w:advance(1)
  check("K5 changed: sent again", #kits(v) == 2)
  v:fire("PLAYER_EQUIPMENT_CHANGED"); w:advance(3)
  check("K4 a gear change waits for the debounce", #kits(v) == 2)
  w:advance(1801); v:fire("READY_CHECK"); w:advance(1)
  check("K5 unchanged after 30 min: sent again", #kits(v) >= 3)
  local n = #kits(v)
  v.combat = true
  v.gearBump = 2
  v:fire("READY_CHECK"); w:advance(1)
  check("K4 in combat: nothing taken or sent", #kits(v) == n and v.DT._kit.pending())
  v.combat = false
  v:fire("PLAYER_REGEN_ENABLED"); w:advance(1)
  check("K4 after combat: taken and sent", #kits(v) == n + 1 and not v.DT._kit.pending())
  v.lockdown = true; v.gearBump = 3
  v:fire("READY_CHECK"); w:advance(1)
  check("K4 in lockdown: nothing taken or sent", #kits(v) == n + 1)
  v.lockdown = false
  v:fire("PLAYER_REGEN_ENABLED"); w:advance(1)
  check("K4 after lockdown: sent", #kits(v) == n + 2)
  v:slash("debug kit")
  v:fire("READY_CHECK"); w:advance(11); v:fire("READY_CHECK"); w:advance(1)
  check("/dt debug kit: the resend window is 10 s", #kits(v) == n + 4 and v:said("kit: resend window 10 s until /reload.") ~= nil)
  -- the wire
  local biggest = 0
  for _, k in ipairs(kits(v)) do if k.len > biggest then biggest = k.len end end
  check("a full KIT (51 talents, 17 slots, every stat) is under MAX_WIRE", biggest > 0 and biggest < 2048)
  print(("  (KIT on the wire: %d bytes)"):format(biggest))
  -- the worst the validator lets through: 120 six-digit talents, 19 enchanted six-digit items with suffixes, 60 stats, a 32-letter Discord name (K14)
  local seed = 12345
  local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648 return seed % n end
  local tal, gear, st = {}, {}, {}
  for i = 1, 120 do tal[i] = (100000 + rnd(899999)) .. "=" .. (1 + rnd(5)) end
  for i = 1, 19 do gear[i] = i .. "=" .. (100000 + rnd(899999)) .. ":" .. (1000 + rnd(8999)) .. ":-" .. (1 + rnd(9999)) end
  for i = 1, 60 do st[i] = "s" .. i .. "=" .. rnd(99999) .. "." .. rnd(99) end
  local worst = { v = "1", lvl = "60", cls = "WARLOCK", pts = "120", tal = table.concat(tal, ","),
    gear = table.concat(gear, ","), st = table.concat(st, ","), miss = "def,tal", dc = string.rep("w", 32) }
  local wl = #v.DT._comms.encode("KIT", worst, v:key())
  check("the worst valid KIT is under MAX_WIRE", v.DT._kitValid(worst) and wl < 2048)
  print(("  (worst valid KIT on the wire: %d bytes; raw %d)"):format(wl, #worst.tal + #worst.gear + #worst.st))
  -- K6: withdrawal, also while the module is off
  v.DT.set("kit", "enabled", false)
  v:slash("kit share off")
  check("off: the verb answers off", v:said(DT._kit.OFF) ~= nil)
  v.DT.set("kit", "share", false); w:advance(1)
  local last = kits(v)[#kits(v)].d
  check("K6 switching sharing off sends KIT{off=1}, also with the module off", last.off == "1" and last.v == nil)
  check("K6 the officer deletes that sender", a:db().kit.got[K2 .. "Vespera Ash"] == nil)
end

-- ---------------------------------------------------------------- K7: who keeps, and the caps
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  local e = mk2(w, { name = "Echo", full = "Echo Nightclaw" })
  a:login(); e:login(); w:advance(30)
  inject(e, K2 .. "Vespera Ash", goodKit())
  check("K7 a member's client keeps nothing (counted as dropped)", next(e:db().kit.got) == nil and e:db().kit.dropped == 1)
  for d = 1, 9 do
    a.dateStr = ("2026-12-%02d 20:00:00"):format(d)
    inject(a, K2 .. "Vespera Ash", goodKit({ lvl = tostring(50 + d) }))
  end
  local l = a:db().kit.got[K2 .. "Vespera Ash"]
  check("K7 at most 8 per sender, newest first", #l == 8 and l[1].lvl == "59" and l[8].lvl == "52")
  inject(a, K2 .. "Vespera Ash", goodKit({ lvl = "60" }))
  check("K7 one per date: a second the same date replaces it", #l == 8 and l[1].lvl == "60" and l[2].lvl == "58")
  for i = 1, 60 do
    a.dateStr = "2026-12-13 20:00:00"
    w:advance(1)
    inject(a, K2 .. "Ghost " .. i, goodKit())
  end
  local n = 0
  for _ in pairs(a:db().kit.got) do n = n + 1 end
  check("K7 at most 60 senders; the stalest goes first", n == 60 and a:db().kit.got[K2 .. "Vespera Ash"] == nil
    and a:db().kit.got[K2 .. "Ghost 60"] ~= nil)
  check("K8 unknown keys are dropped", (function()
    inject(a, K2 .. "Ghost 1", goodKit({ junk = "x" })); return a:db().kit.got[K2 .. "Ghost 1"][1].junk == nil end)())
end

-- ---------------------------------------------------------------- K8: validation
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  a:login(); w:advance(30)
  local DT = a.DT
  local cases = {
    { "v must be 1", { v = "2" } }, { "lvl 1-70", { lvl = "71" } }, { "lvl digits", { lvl = "x" } },
    { "cls a class", { cls = "PIRATE" } }, { "pts digits", { pts = "5a" } },
    { "tal pairs", { tal = "abc=1" } }, { "tal at most 120", { tal = string.rep("1=1,", 120) .. "1=1" } },
    { "gear slot 1-19", { gear = "20=1:0:0" } }, { "gear item shape", { gear = "1=abc" } },
    { "gear at most 32 characters", { gear = "1=" .. string.rep("1", 30) .. ":0:0" } },
    { "st key=value", { st = "hp=lots" } }, { "st range", { st = "hp=100001" } },
    { "miss shape", { miss = "Def!" } }, { "off with other fields", { off = "1" } },
    { "lvl missing", { lvl = false } },
  }
  for i, cse in ipairs(cases) do
    local before = a:db().kit.badKit
    inject(a, K2 .. "Vespera Ash", goodKit(cse[2]))
    check("K8 rejected and counted: " .. cse[1], a:db().kit.badKit == before + 1 and a:db().kit.got[K2 .. "Vespera Ash"] == nil)
  end
  inject(a, K2 .. "Vespera Ash", goodKit({ tal = false, gear = false, st = false, miss = false, pts = false }))
  check("K8 a minimal kit (no talents or gear) is accepted", a:db().kit.got[K2 .. "Vespera Ash"] ~= nil)
  check("K8 the validator passes a good kit", DT._kitValid(goodKit()) == true)
  DT.set("kit", "enabled", false)
  inject(a, K2 .. "Echo Nightclaw", goodKit())
  check("off: an officer's client keeps nothing inbound", a:db().kit.got[K2 .. "Echo Nightclaw"] == nil)
end

-- ---------------------------------------------------------------- K9, K11: the window and the list
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  local e = mk2(w, { name = "Echo", full = "Echo Nightclaw" })
  a:login(); e:login(); w:advance(30)
  local DT = a.DT
  DT._kitView()
  a:slash("kit")
  local vp, L = DT._kitView()
  check("K9 /dt kit opens the window", vp and vp:IsShown())
  local rows = DT.kitRows(a:db().kit.mine)
  local labels = {}
  for _, r in ipairs(rows) do labels[r.label] = r.value end
  check("K9 the window lists level, class, talents, gear by name and stats", labels.Character == "level 60 Paladin"
    and labels.Talents == "51 points, 51 talents" and labels.Head == "Judgement Crown (enchanted)"
    and labels.Chest == "Judgement Breastplate" and labels.Defense == "401" and labels["Spell hit %"] == "3")
  check("K9 an uncached item shows its id", labels.Legs == "item 230007")
  check("K9 the footer names who sees it and how to share", DT._kitFooter()
    == "Shared with guild officers for raid reports. Sharing is off: /dt kit share on")
  check("K9 an empty kit shows the empty line", #DT.kitRows(nil) == 0 and DT._kit.EMPTY == "No kit yet. Out of combat, type /dt kit.")
  e:slash("kit list")
  check("K11 a member: Officers only.", e:said("Officers only.") ~= nil)
  a:slash("kit list")
  check("K11 an officer with nothing kept: the empty line", a:said("No kits kept yet.") ~= nil)
  e:slash("kit share on"); w:advance(1)
  a:slash("kit list")
  check("K11 an officer sees name, date, level and class", a:said("Echo Nightclaw: 2026-12-13, level 60 Paladin") ~= nil)
  check("help lists /dt kit", (function() a:slash("help"); return a:said("kit") ~= nil end)())
end

-- ---------------------------------------------------------------- K13: the first-time ask (Tim, 13 Dec 14:44)
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  a:login(); v:login()
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(5)
  local DT = v.DT
  check("K13 nothing asked in the first 10 s after login", not (DT._kit.askVp() and DT._kit.askVp():IsShown()))
  w:advance(6)
  local ask = DT._kit.askVp()
  check("K13 the ask shows after login", ask and ask:IsShown())
  check("K13 the text sits above the buttons", ask.text:GetHeight() + 24 <= ask.body.dtHeight)
  check("K13 its two buttons: Share and No thanks", ask.yes:GetText() == "Share" and ask.no:GetText() == "No thanks")
  check("K13 nothing sent before an answer", #kits(v) == 0 and DT.get("kit", "share") == false)
  ask:Hide()
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 closed without an answer: not asked again this session", not ask:IsShown())
  v = v:reload(); v.kitsSent = {}
  v.DT.listen("sent", function(kind, data) if kind == "KIT" then v.kitsSent[#v.kitsSent + 1] = { d = data, len = 0 } end end)
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  ask = v.DT._kit.askVp()
  check("K13 asked again at the next login", ask and ask:IsShown())
  ask.yes:GetScript("OnClick")(ask.yes); w:advance(1)
  check("K13 Share: sharing on, kit sent, window closed", v.DT.get("kit", "share") == true and #kits(v) == 1 and not ask:IsShown()
    and v:db().kit.asked[v:key()] == "yes")
  check("K13 the officer has it", a:db().kit.got[K2 .. "Vespera Ash"] ~= nil)
  v = v:reload()
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 answered: never asked again", not (v.DT._kit.askVp() and v.DT._kit.askVp():IsShown()))
end
do
  local w = world()
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  v:login()
  v.combat = true
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 in combat: the ask waits", not (v.DT._kit.askVp() and v.DT._kit.askVp():IsShown()))
  v.combat = false
  v:fire("PLAYER_REGEN_ENABLED"); w:advance(1)
  local ask = v.DT._kit.askVp()
  check("K13 after combat: the ask shows", ask and ask:IsShown())
  ask.no:GetScript("OnClick")(ask.no); w:advance(1)
  check("K13 No thanks: sharing stays off, nothing sent, recorded", v.DT.get("kit", "share") == false and #kits(v) == 0
    and v:db().kit.asked[v:key()] == "no")
  v = v:reload()
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 declined: never asked again", not (v.DT._kit.askVp() and v.DT._kit.askVp():IsShown()))
end
do
  local w = world()
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  v:login()
  v:slash("kit share on"); v:slash("kit share off")
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 a choice on the card or typed counts as the answer", v:db().kit.asked[v:key()] == "no"
    and not (v.DT._kit.askVp() and v.DT._kit.askVp():IsShown()))
end
do
  local w = world()
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  v:login()
  v.DT.set("kit", "enabled", false)
  v:fire("PLAYER_ENTERING_WORLD"); w:advance(11)
  check("K13 module off: no ask", not (v.DT._kit.askVp() and v.DT._kit.askVp():IsShown()))
end

-- ---------------------------------------------------------------- K14: /dt discord (Tim, 13 Dec 17:11)
do
  local w = world()
  local a = mk2(w, { name = "Stromham", full = "Stromham Hamson" })
  local v = mk2(w, { name = "Vespera", full = "Vespera Ash" })
  a:login(); v:login(); w:advance(30)
  local DT = v.DT
  v:slash("discord")
  check("K14 /dt discord alone: nothing saved yet, with the usage", v:said("no Discord name saved.") ~= nil)
  v:slash("discord Not A Name!")
  check("K14 a name that isn't a Discord username is refused, nothing saved",
    v:said("that isn't a Discord username") ~= nil and next(v:db().kit.discord) == nil)
  v:slash("discord a..b")
  check("K14 two dots running is refused", next(v:db().kit.discord) == nil)
  v:slash("discord @Vesp_Ash.99")
  check("K14 saved per character, lower case, the @ dropped", v:db().kit.discord[v:key()] == "vesp_ash.99")
  check("K14 sharing off: saved, nothing sent, and it says why", #kits(v) == 0
    and v:said("which you aren't sharing: /dt kit share on.") ~= nil)
  v:slash("kit share on"); w:advance(1)
  local last = kits(v)[#kits(v)]
  check("K14 the kit carries the Discord name", last and last.d.dc == "vesp_ash.99")
  local keep = a:db().kit.got[K2 .. "Vespera Ash"]
  check("K14 the officer keeps it with the kit", keep and keep[1].dc == "vesp_ash.99")
  local n = #kits(v)
  v:slash("discord vespera"); w:advance(1)
  check("K14 a new name is sent at once (inside the 30 min window)", #kits(v) == n + 1 and kits(v)[#kits(v)].d.dc == "vespera"
    and v:said("/raidreport knows you after the next raid.") ~= nil)
  check("K14 the window shows it", (function()
    for _, r in ipairs(DT.kitRows(v:db().kit.mine)) do if r.label == "Discord" and r.value == "vespera" then return true end end
  end)() == true)
  v:slash("discord")
  check("K14 /dt discord alone says what is saved", v:said("your Discord name here: vespera.") ~= nil)
  v:slash("discord off"); w:advance(1)
  check("K14 off: forgotten, and the next kit has none", v:db().kit.discord[v:key()] == nil and kits(v)[#kits(v)].d.dc == nil
    and v:said("Discord name forgotten.") ~= nil)
  check("K14 a kit without a name is still kept", a:db().kit.got[K2 .. "Vespera Ash"][1].dc == nil)
  check("K8 a bad dc is rejected", not DT._kitValid(goodKit({ dc = "Has Space" })) and not DT._kitValid(goodKit({ dc = "x" }))
    and not DT._kitValid(goodKit({ dc = string.rep("a", 33) })) and DT._kitValid(goodKit({ dc = "vesp_ash.99" })))
  local before = a:db().kit.badKit
  inject(a, K2 .. "Echo Nightclaw", goodKit({ dc = "<script>" }))
  check("K8 an inbound bad dc is counted, not kept", a:db().kit.badKit == before + 1 and a:db().kit.got[K2 .. "Echo Nightclaw"] == nil)
  local worst = goodKit({ dc = string.rep("a", 32) })
  check("K14 a kit with a 32-letter name still validates", DT._kitValid(worst))
  a:slash("help")
  check("help lists /dt discord", a:said("discord <your Discord name>") ~= nil)
  v.DT.set("kit", "enabled", false)
  v:slash("discord someone")
  check("K14 module off: /dt discord answers off, saves nothing", v:said(DT._kit.OFF) ~= nil and v:db().kit.discord[v:key()] == nil)
end

H.finish("kit")
