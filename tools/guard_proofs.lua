-- Guard proofs (CLAUDE.md: "Guards are proved, not assumed"). For each guard: change the guarded
-- line once in the addon file, run its suite, record which checks went red, put the line back and
-- confirm the file is byte-identical again. From the repo root: lua5.1 tools/guard_proofs.lua
-- Prints a markdown table for the round's report. Exits non-zero if any removal turned nothing red
-- or any file failed to restore.
local T = "DeadTired/tests/"
local GUARDS = {
  -- Task 11's list
  { "guild gate", "DeadTired/Guild.lua", "return want ~= nil and have == want", "return want ~= nil", "test_guild" },
  { "lockdown hold (R-1)", "DeadTired/Comms.lua", "    if lockdown() then                                                     -- guard: lockdown hold (R-1)", "    if false then", "test_comms" },
  { "AUD-10 success test", "DeadTired/Comms.lua", "if not (didSend == true or didSend == 0) then item.failed = true end", "if false then item.failed = true end", "test_comms" },
  { "3-refusal limit (AUD-10)", "DeadTired/Comms.lua", "  if item.tries >= MAX_TRIES then", "  if false then", "test_comms" },
  { "payload-key name match", "DeadTired/Comms.lua", "return DT.fullName(kn):lower() == sn:lower()", "return true", "test_comms" },
  { "self-exclusion in Who (R-P6: own entry never doubled)", "DeadTired/Who.lua", "    if isMe(key) then return end                                           -- guard: self never listed", "", "test_who" },
  { "settings verb-or-noVerb rule", "DeadTired/Core.lua", 'if not DT.typed(s) and not (type(s.noVerb) == "string" and s.noVerb:match("%S")) then', "if false then", "test_settings" },
  { "bar stand-back", "DeadTired/Bar.lua", "  return DT.displayAddon() == nil", "  return true", "test_bar" },
  { "borrow-only LibDataBroker", "DeadTired/Bar.lua", '  if type(lib) ~= "table" then return nil end', "", "test_bar" },
  { "bar intro once only", "DeadTired/Bar.lua", "if db.barIntroSaid or not (bar and bar:IsShown()) then return end", "if not (bar and bar:IsShown()) then return end", "test_bar" },
  { "taint scan (rc3's line inserted)", "DeadTired/Core.lua", 'SLASH_DEADTIRED2 = "/deadtired"', 'SLASH_DEADTIRED2 = "/deadtired"\nSlashCmdList = SlashCmdList or {}', "test_taint" },
  -- the other guards marked in the code
  { "guild gate: DT.out", "DeadTired/Core.lua", "  if not (DT.isMember and DT.isMember()) then return false end", "", "test_guild" },
  { "guild gate: DT.send", "DeadTired/Comms.lua", "  if not DT.isMember() then return false end                              -- guard: guild gate (send)", "", "test_guild" },
  { "guild gate: inbound", "DeadTired/Comms.lua", "  if not DT.isMember() then return end                                    -- guard: guild gate (inbound)", "", "test_guild" },
  { "disabled module registers nothing", "DeadTired/Core.lua", "  if on then                                                               -- guard: disabled registers nothing", "  if true then", "test_core" },
  { "handler error count", "DeadTired/Core.lua", "      DT.fail(def.id, ev, err)                                              -- guard: handler error count", "", "test_core" },
  { "legacy move", "DeadTired/Core.lua", "    if next(db) ~= nil then                                               -- guard: legacy move", "    if false then", "test_core" },
  { "protocol version", "DeadTired/Comms.lua", 'if tonumber(pv) ~= PROTOCOL then return "unknown" end', "", "test_comms" },
  { "held line once per hold", "DeadTired/Comms.lua", "if holding and DT.inCommand and not heldSaid then", "if holding and DT.inCommand then", "test_comms" },
  { "held line for typed commands only", "DeadTired/Comms.lua", "if holding and DT.inCommand and not heldSaid then", "if holding and not heldSaid then", "test_comms" },
  { "realm normalise (AUD-06)", "DeadTired/Keys.lua", 'realm = realm:gsub("[%s%-]", "")', 'realm = realm', "test_keys" },
  { "full name for my key", "DeadTired/Keys.lua", 'return DT.fullName(str((try(GetUnitName, "player", true)))) or DT.fullName(str((try(UnitName, "player"))))', 'return DT.fullName(str((try(UnitName, "player"))))', "test_keys" },
  { "list filter", "DeadTired/UI.lua", 'if q == "" or hay:find(q, 1, true) then out[#out + 1] = r end', "out[#out + 1] = r", "test_ui" },
  { "toast gate", "DeadTired/UI.lua", "  if DT.get(id, key) ~= true then return false end", "", "test_ui" },
  { "skin base fallback", "DeadTired/Skins.lua", "  if v == nil then v = look(DT.skins[BASE]) end", "", "test_skins" },
  { "Who ask rate limit", "DeadTired/Who.lua", "if not lastAsk or t - lastAsk >= ASK_GAP then", "if true then", "test_who" },
  { "Who hello rate limit", "DeadTired/Who.lua", "if lastHello and t - lastHello < HELLO_GAP then return false end", "", "test_who" },
  -- Port 1 (COWORK_BRIEF_dt_port1.md, Task 7)
  { "recruit officer check (A1)", "DeadTired/Recruit.lua", "  if not isOfficer() then                                             -- guard: officer gate (A1)", "  if false then", "test_recruit" },
  { "recruit cooldown", "DeadTired/Recruit.lua", "  if wait > 0 then                                                    -- guard: cooldown", "  if false then", "test_recruit" },
  { "recruit click-only post (R1, R-P1)", "DeadTired/Recruit.lua", "  if not (DT.inCommand or clicking) then", "  if false then", "test_recruit" },
  { "recruit General only (A1)", "DeadTired/Recruit.lua", 'return name == CHANNEL or name:sub(1, #CHANNEL + 3) == CHANNEL .. " - "', "return true", "test_recruit" },
  { "death share opt-in (A2)", "DeadTired/Crypt.lua", 'if DT.get("crypt", "share") == true then', "if true then", "test_crypt" },
  { "battleground rule", "DeadTired/Crypt.lua", 'if itype == "pvp" or itype == "arena" then hc = false end', "", "test_crypt" },
  { "hardcore line once only", "DeadTired/Crypt.lua", "if not me or c.hcTold[me] then return end", "if not me then return end", "test_crypt" },
  { "prep officers-only acceptance", "DeadTired/Prep.lua", "  if not senderIsOfficer(from) then", "  if false then", "test_prep" },
  { "prep verdict only (no names or counts)", "DeadTired/Prep.lua", "short = tostring(math.min(#short, MAX_SHORT)) })", "short = tostring(math.min(#short, MAX_SHORT)), items = short[1] and short[1].e.name or nil })", "test_prep" },
  { "prep officers set the list", "DeadTired/Prep.lua", "  if not isOfficer() then return DT.out(OFFICERS) end                 -- guard: officers set the list\n  local item", "  local item", "test_prep" },
  { "migration runs once", "DeadTired/Migrate.lua", "  if M.port1 then return false end", "", "test_migrate" },
  { "short->full merge: exactly one", "DeadTired/Migrate.lua", "if hits == 1 then map[k] = hit", "if hits >= 1 then map[k] = hit", "test_migrate" },
  { "R-P5 collision rule", "DeadTired/Keys.lua", "if e and e.n > 1 then", "if false then", "test_keys" },
  { "bar: others unticked by default (R-P4)", "DeadTired/Bar.lua", "b.on[name] = own and not offByDefault or false", "b.on[name] = true", "test_bar" },
  { "bar: colour codes pass", "DeadTired/Bar.lua", "if colour then out[#out + 1] = colour; i = i + #colour; open = true", "if false then", "test_bar" },
  -- (fix round 4: R-F4-1 retires 0.3.0's "list rows fit their text" (rows grew with wrapped text);
  -- its place is taken by the opposite rule, every row one height, proved below.)
  { "every row one height (R-F4-1; replaces 'list rows fit their text')", "DeadTired/UI.lua", "        b:SetHeight(self.rowH)                                             -- guard: every row one height", "        b:SetHeight(#b.cut > 0 and self.rowH * 2 or self.rowH)", "test_ui" },
  { "settings content follows the scroll", "DeadTired/SettingsView.lua", "  if scroll > maxS then scroll = maxS end\n  place()", "  if scroll > maxS then scroll = maxS end", "test_settingsview" },
  -- Port 2 (COWORK_BRIEF_dt_port2.md, Task 5)
  { "gank reads the target only on the verb (R1)", "DeadTired/Gank.lua", "  if not DT.inCommand then return false end                            -- guard: target read only on /dt gank (R1)", "", "test_gank" },
  { "stash shares only unbound items (A4)", "DeadTired/Stash.lua", "          if bound == false then                                                 -- guard: only known unbound listed (A4)", "          if true then", "test_stash" },
  { "stash shares only known-unbound (unknown not listed)", "DeadTired/Stash.lua", "          if bound == false then                                                 -- guard: only known unbound listed (A4)", "          if bound ~= true then", "test_stash" },
  { "stash opt-in: answering", "DeadTired/Stash.lua", "  if not sharing() then return end                                               -- guard: share gate on answering (opt-in)", "", "test_stash" },
  { "stash opt-in: scanning", "DeadTired/Stash.lua", "  if not sharing() then return false end                                         -- guard: share gate on scanning", "", "test_stash" },
  { "stash list deleted when sharing off", "DeadTired/Stash.lua", "  else store().chars = {} end                                                    -- guard: list deleted when sharing off", "  end", "test_stash" },
  { "played shares only after /dt played (R-P2-1)", "DeadTired/Played.lua", "  if not at or DT.now() - at >= ASKED_WINDOW then return end           -- guard: only after /dt played (R-P2-1)", "", "test_played" },
  { "played: one report per /dt played (R-P2-1)", "DeadTired/Played.lua", "  askedAt = nil                                                        -- guard: one report per /dt played", "", "test_played" },
  { "played: share gate on sending", "DeadTired/Played.lua", "  if not sharing() then return end                                     -- guard: share gate on sending", "", "test_played" },
  { "played withdrawn when sharing off (F9)", "DeadTired/Played.lua", '  DT.send("PLAYED", { off = "1" })                                     -- guard: withdrawn when sharing off (F9)', "", "test_played" },
  { "played: the 30-day drop (F9)", "DeadTired/Played.lua", "    if type(e) ~= \"table\" or type(e.t) ~= \"number\" or now - e.t > MAX_AGE then b[key] = nil end   -- guard: 30-day drop (F9)", "    if type(e) ~= \"table\" then b[key] = nil end", "test_played" },
  { "played: no hook (a hooksecurefunc on /played inserted)", "DeadTired/Played.lua", "local SEND_WINDOW = 60", "local SEND_WINDOW = 60\nhooksecurefunc(SlashCmdList, \"PLAYED\", function() end)", "test_taint" },
  { "events print only once switched on (R4)", "DeadTired/Events.lua", '  if DT.get("events", "remind") ~= true then return end                 -- guard: reminders only once switched on (R4)', "", "test_events" },
  { "logs never switch a log off: combat (only an OFF log armed)", "DeadTired/Logs.lua", '  local c = (combatOn == false) and "/combatlog" or nil                     -- guard: unknown not armed (F10)', '  local c = (combatOn ~= nil) and "/combatlog" or nil', "test_logs" },
  { "logs never switch a log off: chat", "DeadTired/Logs.lua", '  local h = (chatOn == false) and "/chatlog" or nil', '  local h = "/chatlog"', "test_logs" },
  { "logs only read the state (no argument to LoggingCombat/LoggingChat)", "DeadTired/Logs.lua", "  if v == nil then v = clean((try(_G[legacyName]))) end", "  if v == nil then v = clean((try(_G[legacyName], true))) end", "test_logs" },
  { "logs one prompt at a time: login covers a dungeon (F12)", "DeadTired/Logs.lua", '  if shown(dialogs.login) or (pendingShow and pendingShow.kind == "login") then   -- guard: login prompt covers (F12)', "  if false then", "test_logs" },
  { "logs one prompt at a time: instance hidden for login (F12)", "DeadTired/Logs.lua", "  if shown(dialogs.instance) then dialogs.instance:Hide() end              -- guard: instance hidden for login (F12)", "", "test_logs" },
  { "logs one prompt at a time: a click hides the others (F13)", "DeadTired/Logs.lua", "      if d ~= dlg and d:IsShown() then d:Hide() end                       -- guard: hide the others (F13)", "", "test_logs" },
  { "logs never in a battleground or arena", "DeadTired/Logs.lua", '  if kind ~= "party" and kind ~= "raid" then return kind, nil end        -- guard: dungeons and raids only (R1)', '  if kind == "none" then return kind, nil end', "test_logs" },
  { "logs never in the open world", "DeadTired/Logs.lua", '  if kind ~= "party" and kind ~= "raid" then return kind, nil end        -- guard: dungeons and raids only (R1)', '  if kind == "pvp" or kind == "arena" then return kind, nil end', "test_logs" },
  { "nudge re-armed on 'nudge on' (Port 1 defect 1)", "DeadTired/Recruit.lua", "    schedule(at, wait)                                                -- guard: nudge re-armed (Port 2)", "", "test_recruit" },
  { "nudge once per post", "DeadTired/Recruit.lua", "    if store().at ~= at or nudged == at then return end               -- guard: once per post (nudge)", "    if store().at ~= at then return end", "test_recruit" },
  { "UISpecialFrames insert only (R-P2-2)", "DeadTired/UI.lua", "  table.insert(UISpecialFrames, name)                                      -- guard: insert only (R-P2-2)", "  table.insert(UISpecialFrames, 1, name)", "test_taint" },
  { "UISpecialFrames: never a removal (R-P2-2)", "DeadTired/UI.lua", "  escaped[name] = true\n  return true", "  escaped[name] = true\n  table.remove(UISpecialFrames, 1)\n  return true", "test_taint" },
  { "UISpecialFrames: DT's own names, once each (R-P2-2)", "DeadTired/UI.lua", '  if type(name) ~= "string" or not name:match("^DeadTired") or escaped[name] then return false end  -- guard: DT\'s own names only', '  if type(name) ~= "string" then return false end', "test_ui" },
  { "Escape registration at creation (R-P2-2)", "DeadTired/UI.lua", "  if not o.sticky then DT.closeOnEscape(name) end", "", "test_ui" },
  { "bar list shows names, not live text (Port 1 defect 2)", "DeadTired/Bar.lua", '  local l = type(e.obj.label) == "string" and DT.trim(plain(e.obj.label)) or ""', '  local l = DT.trim(plain(e.obj.label or e.obj.text or "")) or ""', "test_bar" },
  { "graveyard date on one line (Port 1 defect 4)", "DeadTired/Crypt.lua", "rows[#rows + 1] = { key = e.who, day = short,", "rows[#rows + 1] = { key = e.who, day = DT.safe(day, 20),", "test_crypt" },
  { "Port 2 migration runs once", "DeadTired/Migrate.lua", "  if M.port2 then return false end                                       -- guard: Port 2 migration runs once", "", "test_migrate" },
  -- Fix round 4 (COWORK_BRIEF_dt_fixes4.md, Task 10)
  { "fitLine cuts to the width", "DeadTired/UI.lua", "  if not w or w <= width then return text, false end                       -- guard: fitLine cuts to the width", "  if true then return text, false end", "test_ui" },
  { "fitLine: the UTF-8 boundary", "DeadTired/UI.lua", "    while j < n and (text:byte(j + 1) or 0) >= 128 and (text:byte(j + 1) or 0) < 192 do j = j + 1 end  -- guard: whole characters only", "", "test_ui" },
  { "the cut row's tooltip text", "DeadTired/UI.lua", "        for _, full in ipairs(b.cut) do tt:AddLine(full, 1, 1, 1, true) end    -- guard: a cut cell's full text in the tooltip", "", "test_ui" },
  { "fixed columns measured from the widest value", "DeadTired/UI.lua", "          if w > widest then widest = w end                                -- guard: fixed column from its widest value", "", "test_ui" },
  { "exactly one flex column", "DeadTired/UI.lua", '  if flexes ~= 1 then error("DT.list: exactly one flex column (" .. flexes .. " given)", 2) end   -- guard: exactly one flex column', "", "test_ui" },
  { "the footer insets the body by its measured height", "DeadTired/UI.lua", '    vp.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -pad, pad + math.ceil(h))   -- guard: footer insets the body', '    vp.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -pad, pad + 16)', "test_ui" },
  { "a measure failure is counted (ui:measure)", "DeadTired/UI.lua", '    DT.fail("ui:measure", role, "width " .. tostring(w or raw))', "", "test_ui" },
  { "static suite: the CreateFontString rule (a raw call inserted)", "DeadTired/Crypt.lua", "local ICON = [[Interface\\Icons\\Spell_Shadow_RaiseDead]]", "local ICON = [[Interface\\Icons\\Spell_Shadow_RaiseDead]]\nlocal function raw(f) return f:CreateFontString() end", "test_textfit" },
  { "static suite: the numeric-footer rule (a pixel footer put back)", "DeadTired/Crypt.lua", "width = 440, height = 400, footer = CLOSING,", "width = 440, height = 400, footer = 16,", "test_textfit" },
  { "/dt debug fit restores the skin", "DeadTired/UI.lua", "  DT.fitSkin = nil                                                         -- guard: debug fit restores the skin", "", "test_debug" },
  { "/dt debug fit never saves the skin", "DeadTired/UI.lua", "    DT.fitSkin = name\n", '    DT.fitSkin = name; DT.set("core", "skin", name)\n', "test_debug" },
  { "realm line absent from the slowest board's tooltip", "DeadTired/Played.lua", "    tip = function(row, tt) tt:AddLine(DT.safe(DT.nameOf(row.key), 48)) end,", "    tip = function(row, tt) tt:AddLine(DT.safe(DT.nameOf(row.key), 48)); tt:AddLine(DT.realmLabel(row.key), 1, 1, 1) end,", "test_played" },
  { "realm line absent from the graveyard's tooltip", "DeadTired/Crypt.lua", "      tt:AddLine(DT.safe(DT.nameOf(row.key), 48))\n      tt:AddLine(row.full", "      tt:AddLine(DT.safe(DT.nameOf(row.key), 48)); tt:AddLine(DT.realmLabel(row.key), 1, 1, 1)\n      tt:AddLine(row.full", "test_crypt" },
  { "nudge: re-armed on a /reload (R-F4-6)", "DeadTired/Recruit.lua", "      if isReload == true then rearm() end                            -- guard: re-armed on a /reload (R-F4-6)", "", "test_recruit" },
  { "nudge: no re-arm on a first login", "DeadTired/Recruit.lua", "      if isReload == true then rearm() end", "      rearm()", "test_recruit" },
  { "nudge: no re-arm once the cooldown has ended", "DeadTired/Recruit.lua", '  if wait and wait > 0 and type(at) == "number" then', '  if type(at) == "number" then', "test_recruit" },
  { "the hint only when sharing is off (R-F4-7)", "DeadTired/Played.lua", "        if not sharing() then DT.out(HINT) end                         -- guard: the hint only when sharing is off", "        DT.out(HINT)", "test_played" },
  { "gank off: ignores inbound", "DeadTired/Gank.lua", '  if not DT.enabled("gank") then return end                                           -- guard: off ignores inbound (gank)', "", "test_gank" },
  { "gank off: /dt gank sends nothing, does nothing else", "DeadTired/Gank.lua", '        if not DT.enabled("gank") then return DT.out(OFF) end                         -- guard: off verbs do nothing else (gank)', "", "test_gank" },
  { "gank off: /dt ganks does nothing else", "DeadTired/Gank.lua", '        if not DT.enabled("gank") then return DT.out(OFF) end                         -- guard: off verbs do nothing else (ganks)', "", "test_gank" },
  { "played off: ignores inbound", "DeadTired/Played.lua", '  if not DT.enabled("played") then return end                          -- guard: off ignores inbound (played)', "", "test_played" },
  { "the sharing toggle withdraws even while Played is off (Tim, 12 Nov)", "DeadTired/Played.lua", "  if on then return end                                               -- (Tim, 12 Nov: withdraws even while Played is off)", '  if on then return end\n  if not DT.enabled("played") then return end', "test_played" },
  { "played off: /dt slowest does nothing else", "DeadTired/Played.lua", '  if not DT.enabled("played") then return DT.out(OFF) end              -- guard: off verbs do nothing else (slowest)', "", "test_played" },
  { "played off: /dt played does nothing else (the client not asked)", "DeadTired/Played.lua", '        if not DT.enabled("played") then return DT.out(OFF) end        -- guard: off verbs do nothing else (played)', "", "test_played" },
  { "stash off: ignores inbound searches", "DeadTired/Stash.lua", '  if not DT.enabled("stash") then return end                                     -- guard: off ignores inbound (stash)', "", "test_stash" },
  { "stash off: ignores inbound answers", "DeadTired/Stash.lua", '  if not DT.enabled("stash") then return end                                     -- guard: off ignores answers (stash)', "", "test_stash" },
  { "stash off: sends nothing (a waiting answer)", "DeadTired/Stash.lua", '    if not DT.enabled("stash") then return end                                   -- guard: off sends nothing (stash)', "", "test_stash" },
  { "stash off: /dt stash does nothing else", "DeadTired/Stash.lua", '  if not DT.enabled("stash") then return DT.out("stash.enabled = off") end       -- guard: off verbs do nothing else (stash)', "", "test_stash" },
  { "events off: prints nothing unasked (the ticker stops)", "DeadTired/Events.lua", '  if not DT.enabled("events") then looping = false return end          -- guard: off, the reminder ticker stops (events)', "", "test_events" },
  { "events off: /dt events does nothing else", "DeadTired/Events.lua", '  if not DT.enabled("events") then return DT.out("events.enabled = off") end   -- guard: off verbs do nothing else (events)', "", "test_events" },
  { "logs off: no prompt (the member signal)", "DeadTired/Logs.lua", '  if not DT.enabled("logs") then return end                                 -- guard: off, no prompt (logs)', "", "test_logs" },
  { "logs off: /dt logs does nothing else", "DeadTired/Logs.lua", '  if not DT.enabled("logs") then return DT.out("logs.enabled = off") end    -- guard: off verbs do nothing else (logs)', "", "test_logs" },
  { "a log dialog sized from its text", "DeadTired/Logs.lua", "  dlg:SetSize(w, L.dialogHeight(DT.textHeight(dlg.title, tw), DT.textHeight(dlg.status, tw)))   -- guard: dialog sized from its text", "  dlg:SetSize(w, 104)", "test_logs" },
  { "the skin move runs once (R-F4-4)", "DeadTired/Migrate.lua", "  if M.skin031 then return false end                                     -- guard: the skin move runs once", "", "test_migrate" },
  { "the skin move leaves forever alone", "DeadTired/Migrate.lua", '  if cur == nil or cur == "deadtired" then                               -- guard: forever left alone', '  if cur ~= "clean" then', "test_migrate" },
  -- Fix round 5 (COWORK_BRIEF_dt_fixes5.md, Task 6)
  { "the detail line is cut to its width (R-F5-1)", "DeadTired/UI.lua", "        DT.setWidth(b.detail, self.detailW)                                -- guard: the detail line is cut to its width", "        DT.setWidth(b.detail, 100000)", "test_ui" },
  { "a cut detail's text reaches the tooltip (R-F5-1)", "DeadTired/UI.lua", "        if DT.setText(b.detail, full) and not covers[self.detail.key] then b.cut[#b.cut + 1] = full end   -- guard: a cut detail's text reaches the tooltip", "        DT.setText(b.detail, full)", "test_ui" },
  { "a detail list's rows are one height (R-F5-1)", "DeadTired/UI.lua", "        b:SetHeight(self.rowH)                                             -- guard: every row one height", "        b:SetHeight(self.rowH + (b.detail and #b.cut or 0))", "test_ui" },
  { "count keeps the last row inside the body (R-F5-1)", "DeadTired/UI.lua", "    count = math.max(1, math.min(frames, math.floor(self.bodyH / self.rowH)))   -- guard: count keeps the last row inside the body", "    count = frames", "test_ui" },
  { "tipCovers suppresses the repeat (R-F5-1)", "DeadTired/UI.lua", "        if DT.setText(b.cells[c], full) and not covers[col.key] then b.cut[#b.cut + 1] = full end   -- guard: tipCovers suppresses the repeat", "        if DT.setText(b.cells[c], full) then b.cut[#b.cut + 1] = full end", "test_ui" },
  { "a list without detail is unchanged (R-F5-1)", "DeadTired/UI.lua", "  if opts.detail then rh = detailRowHeight() end                           -- guard: a list without detail is unchanged", "  rh = detailRowHeight()", "test_ui" },
  { "fonts set at load for every skin (R-F5-5)", "DeadTired/UI.lua", 'DT.listen("loaded", function() DT.preloadFonts() end)               -- guard: fonts set at load for every skin', "", "test_skins" },
  { "the second repaint is scheduled on a skin change (R-F5-5)", "DeadTired/Skins.lua", "    DT.after(0, DT.restyle)                                                -- guard: the second repaint is scheduled", "", "test_skins" },
  { "a false from SetFont is counted (fontTo) (R-F5-5)", "DeadTired/Skins.lua", '    if ok == false then DT.fail("ui:font", role, "SetFont refused " .. tostring(p)) end   -- guard: a false from SetFont is counted', "", "test_skins" },
  { "a false from SetFont is counted (the preload) (R-F5-5)", "DeadTired/UI.lua", '        if ok == false then DT.fail("ui:font", role, "SetFont refused " .. tostring(p)) end   -- guard: preload counts a false SetFont', "", "test_skins" },
  -- dt_classcolours (0.3.3), Task 7
  { "colorStr is 8 hex digits (R-F6-5)", "DeadTired/Guild.lua", 'if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x%x%x$") then return nil end', 'if type(hex) ~= "string" then return nil end', "test_guild" },
  { "r/g/b in range (R-F6-5)", "DeadTired/Guild.lua", "  if not (unit(r) and unit(g) and unit(b)) then return nil end             -- guard: r/g/b in range", "", "test_guild" },
  { "realm match (R-F6-3)", "DeadTired/Guild.lua", "  if e.realm and e.realm:lower() ~= realm:lower() then return nil end      -- guard: realm match", "", "test_guild" },
  { "plain fallback: not on the roster (R-F6-5)", "DeadTired/Guild.lua", "  if not e then return nil end                                             -- guard: not on the roster, plain", '  if not e then e = { token = "SHAMAN" } end', "test_crypt" },
  { "a reused row's colour is reset (rgb)", "DeadTired/UI.lua", 'else b.cells[c]:SetTextColor(DT.colour(col.colour or "text")) end   -- guard: a reused row\'s colour is reset', "end", "test_ui" },
  { "the colour after a skin change (rgb)", "DeadTired/UI.lua", "    L:layout()\n    L:widths()\n    L:refresh()\n  end)", "    L:layout()\n    L:widths()\n  end)", "test_ui" },
  { "one roster walk per graveyard build", "DeadTired/Crypt.lua", "  local roster = DT.rosterClasses()                                        -- guard: one roster walk per build", "  local roster = nil", "test_crypt" },
  { "debug rip records nothing (R-F6-6; a record inserted)", "DeadTired/Debug.lua", '  DT.out(DT.noticeLine(key, 30, "Duskwood", true, roster))', '  DT.out(DT.noticeLine(key, 30, "Duskwood", true, roster))\n  local dd = DT.crypt().deaths; dd[#dd + 1] = { who = key, lvl = 30, zone = "Duskwood", hc = false, at = "x" }', "test_debug" },
  { "debug rip uses the key a real DEATH would carry (walk fix, 21 Nov)", "DeadTired/Debug.lua", '  key = key or (realm and (realm .. "-" .. e.name))                     -- guard: a real key, never "?"', '  key = (e.realm or mine or "?") .. "-" .. e.name', "test_debug" },
  { "debug rip sends nothing (R-F6-6; a send inserted)", "DeadTired/Debug.lua", '  DT.out(DT.noticeLine(key, 30, "Duskwood", true, roster))', '  DT.out(DT.noticeLine(key, 30, "Duskwood", true, roster))\n  DT.send("DEATH", { lvl = "30", zone = "Duskwood", hc = "0" })', "test_debug" },
  -- dt_realmless (0.3.4), Task 7
  { "R-F7-1 (2): the character's realm", "DeadTired/Keys.lua", '  if c and not c:match("^S%d+$") then source = "character" return c end   -- (2) guard: the character\'s realm', "", "test_keys" },
  { "R-F7-1 (2): a saved S<id> is worse than the server's realm", "DeadTired/Keys.lua", '  if c and not c:match("^S%d+$") then source = "character" return c end   -- (2) guard: the character\'s realm', '  if c then source = "character" return c end', "test_keys" },
  { "R-F7-1 (3): the server's realm", "DeadTired/Keys.lua", "  if v then                                                                 -- (3) guard: the server's realm", "  if false then", "test_keys" },
  { "R-F7-1 (4): S<id> saved, so it stays", "DeadTired/Keys.lua", '  remember(s.byChar, me, "S" .. sid)                                       -- (4) guard: saved, so it stays', "", "test_keys" },
  { "R-F7-2: the game's realm remembered", "DeadTired/Keys.lua", "      if me then remember(s.byChar, me, game) end                          -- R-F7-2: remembered", "", "test_keys" },
  { "realms store cap", "DeadTired/Keys.lua", "    if n >= REALM_CAP then return end                                      -- guard: realms store cap", "", "test_keys" },
  { "GUID pattern", "DeadTired/Keys.lua", '  return g:match("^Player%-(%d+)%-")                                       -- guard: GUID pattern', '  return g:match("%-(%d+)%-")', "test_keys" },
  { "R-F7-3: own characters only", "DeadTired/Migrate.lua", "    if type(e) == \"table\" and e.mine == true then                         -- guard: own characters only", "    if type(e) == \"table\" then", "test_migrate" },
  { "R-F7-3: a name on two realms left out", "DeadTired/Migrate.lua", '    if count == 1 and (cur == nil or tostring(cur):match("^S%d+$")) then  -- guard: two realms, left out', '    if (cur == nil or tostring(cur):match("^S%d+$")) then', "test_migrate" },
  { "R-F7-3: the seed runs once", "DeadTired/Migrate.lua", "  if M.realm034 then return false end                                    -- guard: the realm seed runs once", "", "test_migrate" },
  { "R-F7-4: the repair touches mine only", "DeadTired/Crypt.lua", '    if type(e) == "table" and e.who == "?" and e.mine == true then e.who = me end   -- guard: mine only', '    if type(e) == "table" and e.who == "?" then e.who = me end', "test_crypt" },
  { "R-F7-5: empty rn not sent", "DeadTired/Who.lua", '  if type(rn) ~= "string" or not rn:match("%S") then return nil end      -- guard: empty rn not sent', '  if type(rn) ~= "string" then return nil end', "test_who" },
  { "R-F7-5: empty rn not stored", "DeadTired/Who.lua", '  local rn = type(d.rn) == "string" and d.rn:match("%S") and DT.safe(d.rn, 40) or nil   -- guard: empty rn not stored', '  local rn = type(d.rn) == "string" and DT.safe(d.rn, 40) or nil', "test_who" },
  -- dt_selftest (COWORK_BRIEF_dt_selftest.md, Task 7)
  { "S1 version can fail", "DeadTired/Selftest.lua", "  if v ~= DT.VERSION then                                                  -- guard: S1", "  if false then", "test_selftest" },
  { "S3 key can fail", "DeadTired/Selftest.lua", "  if not key then return false, \"no key (realm from \" .. tostring(rec.source or \"nowhere\") .. \")\" end  -- guard: S3", "", "test_selftest" },
  { "S4 apis can fail", "DeadTired/Selftest.lua", "    if type(lookup(name)) ~= \"function\" then missing[#missing + 1] = name end  -- guard: S4", "", "test_selftest" },
  { "S5 modules can fail", "DeadTired/Selftest.lua", "    if not m.loaded or session.init[m.id] then bad[#bad + 1] = m.id end      -- guard: S5", "", "test_selftest" },
  { "S6 errors can fail", "DeadTired/Selftest.lua", '  if #ids > 0 then return false, table.concat(ids, ", ") .. note end      -- guard: S6', "", "test_selftest" },
  { "S7 windows can fail", "DeadTired/Selftest.lua", "  if tonumber(over) ~= 0 or tonumber(fails) ~= 0 then                     -- guard: S7", "  if false then", "test_selftest" },
  { "S8 switches: a print is caught", "DeadTired/Selftest.lua", "      if #outs > before then loud[#loud + 1] = s[1] .. \" printed\" end      -- guard: S8 (out)", "", "test_selftest" },
  { "S8 switches: a send is caught", "DeadTired/Selftest.lua", "      if #sends > 0 then loud[#loud + 1] = s[1] .. \" sent \" .. table.concat(sends, \"/\") end  -- guard: S8 (send)", "", "test_selftest" },
  { "S9 saved: flags", "DeadTired/Selftest.lua", "    if M[f] ~= true then bad[#bad + 1] = \"migrated.\" .. f .. \" not set\" end  -- guard: S9 (flags)", "", "test_selftest" },
  { "S9 saved: caps", "DeadTired/Selftest.lua", "      if n > c[3] then bad[#bad + 1] = c[1] .. \".\" .. c[2] .. \" \" .. n .. \"/\" .. c[3] end  -- guard: S9 (caps)", "", "test_selftest" },
  { "S10 wire can fail", "DeadTired/Selftest.lua", "    if res ~= \"ok\" or p.k ~= s[1] or p.f ~= DT.GHOST.key or not same(p.d, s[2]) then  -- guard: S10", "    if false then", "test_selftest" },
  { "S11 loopback: never heard", "DeadTired/Selftest.lua", "  if not heard then return false, \"the ghost's HELLO never reached Who\" end  -- guard: S11 (heard)", "", "test_selftest" },
  { "S11 loopback: not purged", "DeadTired/Selftest.lua", "  if listed() then return false, \"the ghost was still listed after the purge\" end  -- guard: S11 (purged)", "", "test_selftest" },
  { "self-test: switches restored", "DeadTired/Selftest.lua", "  DT.enabled, DT.out = realEnabled, realOut                                -- guard: switches restored", "", "test_selftest" },
  { "self-test: the last run only", "DeadTired/Selftest.lua", "  DT.db().selftest = rec                                                   -- guard: the last run only", "  local db = DT.db(); db.selftestRuns = db.selftestRuns or {}; table.insert(db.selftestRuns, rec); db.selftest = rec", "test_selftest" },
  { "self-test: guild gate", "DeadTired/Selftest.lua", "  if not DT.isMember() then return end                                     -- guard: guild gate (selftest)", "", "test_selftest" },
  { "purge: only entries naming DTGHOST", "DeadTired/Ghost.lua", "      if has(k) or has(v) then                                            -- guard: only entries naming DTGHOST", "      if true then", "test_ghost" },
  { "ghost: never makes DT send", "DeadTired/Ghost.lua", "  DT.send = function(k) sends[#sends + 1] = tostring(k); return false end -- guard: a ghost never makes DT send", "", "test_ghost" },
  { "ghost: inbound only, never AceComm", "DeadTired/Ghost.lua", "  local ok, err = pcall(C.inbound, C.PREFIX, wire, \"GUILD\", SENDER)        -- guard: inbound only, never AceComm", "  local ok, err = pcall(C.inbound, C.PREFIX, wire, \"GUILD\", SENDER); realSend(kind, data)", "test_ghost" },
  { "ghost: comms counters left alone", "DeadTired/Ghost.lua", "  for k, v in pairs(keep) do if k ~= \"mismatches\" then s[k] = v end end   -- guard: comms counters left alone", "", "test_ghost" },
  { "ghost: guild gate", "DeadTired/Ghost.lua", "  if not DT.isMember() then return false, {}, \"not in the guild\" end      -- guard: guild gate (ghost)", "", "test_ghost" },
  { "ghost: on kept in memory", "DeadTired/Ghost.lua", "    on = true                                                             -- guard: memory only, never saved", "    on = true; local st = DT.db().settings; st.ghost = st.ghost or {}; st.ghost.on = true", "test_ghost" },
  { "ghost: answers only while on (the check at answer time; the early return above it is redundant)", "DeadTired/Ghost.lua", "    if on and DT.enabled(\"ghost\") then say(ANSWERS[kind]) end", "    if DT.enabled(\"ghost\") then say(ANSWERS[kind]) end", "test_ghost" },
  { "purge site: ghost off", "DeadTired/Ghost.lua", "    on = false\n    DT.ghostPurge()\n", "    on = false\n", "test_ghost" },
  { "purge site: PLAYER_LOGOUT", "DeadTired/Ghost.lua", "  events = { PLAYER_LOGOUT = function() DT.ghostPurge() end },", "  events = { PLAYER_LOGOUT = function() end },", "test_ghost" },
  { "purge site: every load (Migrate)", "DeadTired/Migrate.lua", "run3(); if DT.ghostPurge then DT.ghostPurge() end end,", "run3() end,", "test_ghost" },
  { "the sent signal (R-F8-4)", "DeadTired/Comms.lua", "  DT.signal(\"sent\", kind, data)", "", "test_ghost" },
  -- dt_fontinfo (COWORK_BRIEF_dt_fontinfo.md, Task 3)
  { "R-F10-1: ui:font is information", "DeadTired/Selftest.lua", '    if KNOWN[id] then known[#known + 1] = id .. " " .. n .. " (known, not counted)"  -- guard: known ids are information', '    if false then known[#known + 1] = id .. " " .. n .. " (known, not counted)"', "test_selftest" },
  { "R-F10-1: other ids still fail", "DeadTired/Selftest.lua", '    else ids[#ids + 1] = id .. " " .. n end', '    else known[#known + 1] = id .. " " .. n end', "test_selftest" },
  { "R-F10-2: a run's own errors don't count", "DeadTired/Selftest.lua", '  if not session.running then                                              -- guard: a run\'s own errors don\'t count', '  if true then', "test_selftest" },
  -- dt_fontprobe (COWORK_BRIEF_dt_fontprobe.md, Task 6)
  { "R-F11-2: the probe records only while on", "DeadTired/UI.lua", '  if probe.on then                                                         -- guard: the probe records only while on', '  if true then', "test_ui" },
  { "R-F11-2: the probe keeps the last 300", "DeadTired/UI.lua", '    while #calls >= PROBE_CAP do table.remove(calls, 1) end                -- guard: the probe keeps the last 300', '', "test_ui" },
  { "R-F11-2: on kept in memory", "DeadTired/UI.lua", '  probe.on = true\n  local fp = probeStore()', '  probe.on = true\n  local fp = probeStore(); fp.on = true', "test_ui" },
  { "R-F11-1: the static check sees a raw :SetFont( (fontTo bypassing the door)", "DeadTired/Skins.lua", '    local ok = DT.fontCall(fs, p, size, flags, "fontTo", role)', '    local ok = fs:SetFont(p, size, flags)', "test_textfit" },
  -- dt_deathboard (0.4.0, COWORK_BRIEF_dt_deathboard.md, Task 7)
  { "deathboard: share gate on sending (L1)", "DeadTired/DeathBoard.lua", "if not sharing() then return false end                                   -- guard: share gate", "", "test_deathboard" },
  { "deathboard: share off withdraws (L1)", "DeadTired/DeathBoard.lua", "DT.send(\"TALLY\", { off = \"1\" })                                          -- guard: withdrawn when sharing off", "", "test_deathboard" },
  { "deathboard: the withdraw even while off (L1)", "DeadTired/DeathBoard.lua", "if v == false then withdraw()                                          -- guard: withdraws even while off", "if v == false then if DT.enabled(\"deathboard\") then withdraw() end", "test_deathboard" },
  { "deathboard: receivers delete on off=1", "DeadTired/DeathBoard.lua", "board()[from] = nil                                                  -- guard: delete on off=1", "", "test_deathboard" },
  { "deathboard: TALLY validation", "DeadTired/DeathBoard.lua", "if not v then bad() return end                                           -- guard: TALLY validation", "v = v or { n = 1, w = 0, we = 0, hc = false }", "test_deathboard" },
  { "deathboard: w never over n", "DeadTired/DeathBoard.lua", "if w > n or n > MAXN then return nil end", "if n > MAXN then return nil end", "test_deathboard" },
  { "deathboard: board cap 200", "DeadTired/DeathBoard.lua", "if b[from] == nil then makeRoom(b) end                                   -- guard: board cap", "", "test_deathboard" },
  { "deathboard: 30-day drop", "DeadTired/DeathBoard.lua", "if type(e) ~= \"table\" or type(e.t) ~= \"number\" or now - e.t > MAX_AGE then b[key] = nil end   -- guard: 30-day drop", "", "test_deathboard" },
  { "deathboard: week zeroing, own (L3)", "DeadTired/DeathBoard.lua", "if t.we > 0 and now and now >= t.we then                                 -- guard: week zeroing (own)", "if false then", "test_deathboard" },
  { "deathboard: week zeroing, received (L3)", "DeadTired/DeathBoard.lua", "if type(e.we) == \"number\" and e.we > 0 and now and now >= e.we then return 0 end   -- guard: week zeroing (received)", "", "test_deathboard" },
  { "deathboard: we 0 is never zeroed (L3)", "DeadTired/DeathBoard.lua", "if type(e.we) == \"number\" and e.we > 0 and now and now >= e.we then return 0 end   -- guard: week zeroing (received)", "if type(e.we) == \"number\" and now and now >= e.we then return 0 end", "test_deathboard" },
  { "deathboard: seed once per character (L2)", "DeadTired/DeathBoard.lua", "if type(m[me]) ~= \"table\" then m[me] = seed(me) end                      -- guard: seed once per character", "m[me] = seed(me)", "test_deathboard" },
  { "deathboard: seed counts own deaths only (L2)", "DeadTired/DeathBoard.lua", "if type(e) == \"table\" and e.mine == true and e.who == me then            -- guard: own deaths only (L2)", "if type(e) == \"table\" then", "test_deathboard" },
  { "deathboard: off ignores inbound", "DeadTired/DeathBoard.lua", "if not DT.enabled(\"deathboard\") then return end                          -- guard: off ignores inbound (deathboard)", "", "test_deathboard" },
  { "deathboard: off sends nothing", "DeadTired/DeathBoard.lua", "if not DT.enabled(\"deathboard\") or not DT.enabled(\"crypt\") then return false end   -- guard: module switch (send)", "", "test_deathboard" },
  { "deathboard: off verb does nothing else", "DeadTired/DeathBoard.lua", "if not DT.enabled(\"deathboard\") then return DT.out(OFF) end        -- guard: off verbs do nothing else (deaths)", "", "test_deathboard" },
  { "deathboard: guild gate, send", "DeadTired/DeathBoard.lua", "  if not DT.isMember() then return false end", "", "test_deathboard" },
  { "deathboard: guild gate, inbound", "DeadTired/Comms.lua", "  if not DT.isMember() then return end                                    -- guard: guild gate (inbound)", "", "test_deathboard" },
  { "deathboard: Crypt's mydeath signal", "DeadTired/Crypt.lua", "  DT.signal(\"mydeath\")", "", "test_deathboard" },
  { "deathboard: the raw column only where declared (UI)", "DeadTired/UI.lua", "if raw then return tostring(r[key] or \"\") end                            -- guard: raw only where declared", "", "test_deathboard" },
  -- dt_waypointer (0.5.0, COWORK_BRIEF_dt_waypointer.md, Task 7)
  { "way: coordinate range (W1)", "DeadTired/Way.lua", "if x < 0 or x > 100 or y < 0 or y > 100 then return nil end              -- guard: coordinate range", "", "test_way" },
  { "way: ambiguous zone refused (W1)", "DeadTired/Way.lua", "if n > 1 then return nil, \"many\" end                                     -- guard: ambiguous zone refused", "", "test_way" },
  { "way: CanSetUserWaypointOnMap (W2)", "DeadTired/Way.lua", "if can ~= true then DT.out(NO_PIN) return false end                     -- guard: CanSetUserWaypointOnMap", "", "test_way" },
  { "way: clear only DT's own pin (W2)", "DeadTired/Way.lua", "if not ours(w) then return false end                                     -- guard: clear only ours", "", "test_way" },
  { "way: a secret or missing read hides the needle (W3)", "DeadTired/Way.lua", "if not pc then return nil, nil, \"lost\" end                               -- guard: a secret or missing read hides the needle", "", "test_way" },
  { "way: arrival radius (W5)", "DeadTired/Way.lua", "if dist <= ARRIVE then                                                 -- guard: arrival radius", "if dist <= ARRIVE + 2 then", "test_way" },
  { "way: OnUpdate throttle (W3)", "DeadTired/Way.lua", "if acc < TICK then return end                                          -- guard: OnUpdate throttle", "", "test_way" },
  { "way: hidden does nothing (W3)", "DeadTired/Way.lua", "if not arrow:IsShown() or not current() then return end                -- guard: hidden does nothing", "", "test_way" },
  { "way: store cap (W6)", "DeadTired/Way.lua", "while n > CAP do                                                         -- guard: store cap", "while false do", "test_way" },
  { "way: guild gate (set)", "DeadTired/Way.lua", "if not DT.isMember() or not DT.enabled(\"way\") then return false end    -- guard: guild gate and module switch (set)", "if not DT.enabled(\"way\") then return false end", "test_way" },
  { "way: module switch (set)", "DeadTired/Way.lua", "if not DT.isMember() or not DT.enabled(\"way\") then return false end    -- guard: guild gate and module switch (set)", "if not DT.isMember() then return false end", "test_way" },
  { "way: off verbs do nothing else", "DeadTired/Way.lua", "if not DT.enabled(\"way\") then return DT.out(OFF) end                     -- guard: off verbs do nothing else (way)", "", "test_way" },
  -- dt_raidkit (COWORK_BRIEF_dt_raidkit.md, Task 8)
  { "kit: never in combat or lockdown (K4)", "DeadTired/Kit.lua", "  if inCombat() or lockdown() then pending = true return end             -- guard: never in combat or lockdown (K4)", "  pending = pending", "test_kit" },
  { "kit: share gate on sending (K5)", "DeadTired/Kit.lua", "  if not sharing() then return snap end                                  -- guard: share gate on sending (K5)", "", "test_kit" },
  { "kit: unchanged inside 30 min (K5)", "DeadTired/Kit.lua", "  if lastSent == d and lastSentAt and now - lastSentAt < window then return snap end   -- guard: unchanged inside 30 min (K5)", "", "test_kit" },
  { "kit: asked until answered, then never (K13)", "DeadTired/Kit.lua", "  if not me or store().asked[me] then return end                         -- guard: asked until answered, then never (K13)", "  if not me then return end", "test_kit" },
  { "kit: an answer is final (K13)", "DeadTired/Kit.lua", "  if me then store().asked[me] = yes and \"yes\" or \"no\" end              -- guard: an answer is final (K13)", "", "test_kit" },
  { "kit: a card or typed choice is the answer (K13)", "DeadTired/Kit.lua", "  if me then store().asked[me] = on and \"yes\" or \"no\" end                -- a choice on the card or typed counts as the answer (K13)", "", "test_kit" },
  { "kit: withdrawal sent (K6)", "DeadTired/Kit.lua", "  DT.send(\"KIT\", { off = \"1\" })                                          -- guard: withdrawn when sharing off (K6)", "", "test_kit" },
  { "kit: 60 senders (K7)", "DeadTired/Kit.lua", "    if n >= MAX_SENDERS and oldestKey then k.got[oldestKey] = nil end   -- guard: 60 senders (K7)", "", "test_kit" },
  { "kit: one per date (K7)", "DeadTired/Kit.lua", "  if listFor[1] and listFor[1].date == entry.date then table.remove(listFor, 1) end   -- guard: one per date (K7)", "", "test_kit" },
  { "kit: 8 per sender (K7)", "DeadTired/Kit.lua", "  while #listFor > MAX_PER do table.remove(listFor) end                 -- guard: 8 per sender (K7)", "", "test_kit" },
  { "kit: off ignores inbound", "DeadTired/Kit.lua", "  if not DT.enabled(\"kit\") then return end                               -- guard: off ignores inbound (kit)", "", "test_kit" },
  { "kit: delete on withdrawal (K6)", "DeadTired/Kit.lua", "      store().got[from] = nil                                            -- guard: delete on withdrawal (K6)", "", "test_kit" },
  { "kit: KIT validation (K8)", "DeadTired/Kit.lua", "  if not valid(f) then bad() return end                                  -- guard: KIT validation (K8)", "  if false then bad() return end", "test_kit" },
  { "kit: officers keep (K7)", "DeadTired/Kit.lua", "  if not amOfficer() then local k = store(); k.dropped = k.dropped + 1 return end   -- guard: officers keep (K7)", "", "test_kit" },
  { "kit: the list officers only (K11)", "DeadTired/Kit.lua", "  if not amOfficer() then return DT.out(OFFICERS_ONLY) end              -- guard: the list is officers only (K11)", "", "test_kit" },
  { "kit: off verbs do nothing else", "DeadTired/Kit.lua", "  if not DT.enabled(\"kit\") then return DT.out(OFF) end                 -- guard: off verbs do nothing else (kit)", "", "test_kit" },
  { "kit K8: v is 1", "DeadTired/Kit.lua", "  if f.v ~= \"1\" then return false end", "", "test_kit" },
  { "kit K8: lvl 1-70", "DeadTired/Kit.lua", "  if not lvl or lvl < 1 or lvl > 70 then return false end", "", "test_kit" },
  { "kit K8: a class", "DeadTired/Kit.lua", "  if type(f.cls) ~= \"string\" or not CLASSES[f.cls] then return false end", "", "test_kit" },
  { "kit K8: pts digits", "DeadTired/Kit.lua", "  if f.pts ~= nil and (type(f.pts) ~= \"string\" or not f.pts:match(\"^%d%d?%d?$\")) then return false end", "", "test_kit" },
  { "kit K8: list caps", "DeadTired/Kit.lua", "    if n > max or not item(part) then return false end", "if not item(part) then return false end", "test_kit" },
  { "kit K8: st range", "DeadTired/Kit.lua", "    return key and #key <= 8 and v and v >= -1000 and v <= 100000", "return key and v", "test_kit" },
  { "kit K8: gear slot and size", "DeadTired/Kit.lua", "    return slot and tonumber(slot) >= 1 and tonumber(slot) <= 19 and #item <= 32 and item:match(\"^%d+:%d*:%-?%d*$\")", "return slot and item:match(\"^%d+:%d*:%-?%d*$\")", "test_kit" },
  { "kit K8: miss shape", "DeadTired/Kit.lua", "  if not list(f.miss, 60, function(x) return #x <= 8 and x:match(\"^[a-z][a-z0-9]*$\") end) then return false end", "", "test_kit" },
  -- dt_discord (COWORK_BRIEF_dt_discord.md, K14)
  { "kit K14: /dt discord off does nothing else", "DeadTired/Kit.lua", "  if not DT.enabled(\"kit\") then return DT.out(OFF) end                 -- guard: off verbs do nothing else (discord)", "", "test_kit" },
  { "kit K14: a Discord username's shape", "DeadTired/Kit.lua", "  return type(s) == \"string\" and #s >= 2 and #s <= 32 and s:match(\"^[a-z0-9_%.]+$\") ~= nil and not s:find(\"..\", 1, true)", "  return type(s) == \"string\"", "test_kit" },
  { "kit K14/K8: dc validated inbound", "DeadTired/Kit.lua", "  if f.dc ~= nil and not DT._kitDiscordOk(f.dc) then return false end    -- K14: a Discord username's shape", "", "test_kit" },
  { "kit K14: the kit carries only your own name", "DeadTired/Kit.lua", "  snap.dc = me and store().discord[me] or nil                           -- K14: your own Discord name, only yours", "", "test_kit" },
  { "kit K2: a secret stat goes to miss", "DeadTired/Kit.lua", "  local function put(key, v) v = num(v); if v then st[#st + 1] = key .. \"=\" .. fmt(v) else miss[#miss + 1] = key end end", "local function put(key, v) if v ~= nil then st[#st + 1] = key .. \"=\" .. tostring(v) else miss[#miss + 1] = key end end", "test_kit" },
}

local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
local function write(p, s) local f = assert(io.open(p, "wb")); f:write(s); f:close() end
local function count(s, needle)
  local n, i = 0, 1
  while true do
    local a, b = s:find(needle, i, true)
    if not a then return n end
    n, i = n + 1, b + 1
  end
end

local bad = 0
print("| Guard | File | Change | Suite | Went red |")
print("|---|---|---|---|---|")
for _, g in ipairs(GUARDS) do
  local name, file, old, new, suite = g[1], g[2], g[3], g[4], g[5]
  local orig = read(file)
  local n = count(orig, old)
  local red, fails = false, {}
  if n ~= 1 then
    fails = { "guarded text found " .. n .. " times" }
    bad = bad + 1
  else
    local a = orig:find(old, 1, true)
    write(file, orig:sub(1, a - 1) .. new .. orig:sub(a + #old))
    local ok, err = pcall(function()
      local p = io.popen("lua5.1 " .. T .. suite .. ".lua 2>&1; echo EXIT=$?")
      local out = p:read("*a")
      p:close()
      local code = tonumber(out:match("EXIT=(%d+)")) or -1
      for l in out:gmatch("[^\n]+") do
        local f = l:match("^FAIL (.*)$")
        if f then fails[#fails + 1] = f end
      end
      if #fails == 0 and code ~= 0 then fails[1] = "suite crashed: " .. (out:match("lua5%.1: ([^\n]*)") or "?") end
      red = code ~= 0 and #fails > 0
    end)
    write(file, orig)
    if read(file) ~= orig then print("RESTORE FAILED: " .. file); bad = bad + 1 end
    if not ok then fails = { "runner error: " .. tostring(err) } end
    if not red then bad = bad + 1 end
  end
  local shown = {}
  for i = 1, math.min(3, #fails) do shown[i] = fails[i] end
  local more = #fails > 3 and (" (+" .. (#fails - 3) .. " more)") or ""
  local change = new == "" and "line removed" or ("`" .. new:gsub("\n", " ⏎ "):gsub("^%s+", "") .. "`")
  print(string.format("| %s | `%s` | %s | %s | %s |", name, file:match("[^/]+$"), change, suite,
    (red and "**red**: " or "**NOT RED**: ") .. table.concat(shown, "; ") .. more))
end
print("")
print(bad == 0 and "every guard proved; every file restored" or (bad .. " guard(s) not proved"))
os.exit(bad == 0 and 0 or 1)
