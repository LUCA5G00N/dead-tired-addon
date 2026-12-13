-- Offline checks for Kit.lua (dt_raidkit). This commit: Task 2, the probe.
--   lua5.1 DeadTired/tests/test_kit.lua
-- Stubs per client: the classic talent globals, C_ClassTalents / C_Traits, GetInventoryItemLink and the stat calls,
-- each recording the unit it was asked about in c.units.
local dir = (arg and arg[0] or ""):match("^(.*)[/\\][^/\\]+$") or "."
local H = dofile(dir .. "/harness.lua")
local check = H.check
local G = "DEAD TIRED"

local SECRET_HIT = {}   -- a value the client marks secret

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

H.finish("kit")
