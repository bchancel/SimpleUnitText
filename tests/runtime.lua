-- Run from the repository root with a Lua 5.1 interpreter.
-- Models event routing/widget calls, not WoW's Secret Value or taint engine.
local frames, tickers, counts = {}, {}, {}
local state = { class = "ROGUE", spec = 259, token = "ENERGY", target = true, fragments = 3, configOpen = false }
local function count(key) counts[key] = (counts[key] or 0) + 1 end
local function resetCounts() for key in pairs(counts) do counts[key] = nil end end
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local noop = function() end
local methods = {}
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:UnregisterEvent(event) self.events[event] = nil end
function methods:RegisterUnitEvent(event, ...)
  local units = {}
  for _, unit in ipairs({...}) do units[unit] = true end
  self.events[event] = units
end
function methods:SetText(text) self.text = text; count("text") end
function methods:SetFormattedText(format, value) self.text = string.format(format, value); count("formatted") end
function methods:SetTextColor(...) self.color = {...}; count("color") end
function methods:SetFont(...) self.font = {...}; count("font") end
function methods:SetPoint(...) count("anchor") end
function methods:GetFrameLevel() return 1 end
function methods:SetShown(shown) self.shown = shown end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsShown() return self.shown end
local function widget()
  return setmetatable({ scripts = {}, events = {}, fontStrings = {}, shown = true }, { __index = function(_, key) return methods[key] or noop end })
end
function methods:CreateTexture() return widget() end
function methods:CreateFontString()
  local font = widget()
  self.fontStrings[#self.fontStrings + 1] = font
  return font
end
function CreateFrame(_, name)
  local frame = widget()
  frames[#frames + 1] = frame
  if name then _G[name] = frame end
  return frame
end
UIParent = widget()
SlashCmdList = {}
STANDARD_TEXT_FONT = "font"
Enum = { LuaCurveType = { Linear = 1, Step = 2 }, PowerType = { Mana = 0, Energy = 3, ComboPoints = 4, HolyPower = 9, Chi = 12, SoulShards = 7 } }
function CreateColor(r, g, b, a)
  return { r = r, g = g, b = b, a = a or 1, GetRGBA = function(self) return self.r, self.g, self.b, self.a end }
end
local function makeCurve()
  count("curve")
  return {
    points = {}, SetType = noop,
    AddPoint = function(self, x, y) self.points[#self.points + 1] = { x, y } end,
    Evaluate = function(self, x)
      local result = self.points[1][2]
      for _, point in ipairs(self.points) do if x >= point[1] then result = point[2] end end
      return result
    end,
  }
end
C_CurveUtil = { CreateCurve = makeCurve, CreateColorCurve = makeCurve }
CurveConstants = { ScaleTo100 = { Evaluate = function(_, value) return value * 100 end } }
RAID_CLASS_COLORS = { ROGUE = CreateColor(1, 1, 0), DRUID = CreateColor(1, 0.5, 0), DEMONHUNTER = CreateColor(0.6, 0.2, 0.8) }
PowerBarColor = { ENERGY = CreateColor(1, 1, 0), MANA = CreateColor(0, 0, 1), COMBO_POINTS = CreateColor(1, 0.4, 0), SOUL_FRAGMENTS = CreateColor(0.5, 0.2, 0.8), [0] = CreateColor(0, 0, 1) }
FACTION_BAR_COLORS = { [1] = CreateColor(1, 0, 0), [5] = CreateColor(0, 1, 0) }
function GetNumClasses() return 1 end
function GetClassInfo() return "Rogue", "ROGUE", 4 end
function UnitClass(unit) return "Class", unit == "player" and state.class or "ROGUE", 4 end
function UnitIsPlayer() return false end
function UnitReaction() return state.reaction or 1 end
function UnitExists(unit) return unit == "player" or state.target end
function UnitPowerType(unit)
  if unit == "target" or state.token == "MANA" then return 0, "MANA", 0, 0, 1 end
  return 3, state.token, 1, 1, 0
end
function GetSpecialization() count("spec"); return 1 end
function GetSpecializationInfo() return state.spec end
function UnitHealthPercent(unit, _, curve)
  count("hp:" .. unit)
  return curve and curve:Evaluate(0.8) or 0.8
end
function UnitPowerPercent(unit, powerType, _, curve)
  count("power:" .. unit .. ":" .. powerType)
  return curve and curve:Evaluate(0.6) or 0.6
end
function UnitPower(unit, powerType) count("power:" .. unit .. ":" .. powerType); return 60 end
C_Spell = { GetSpellCastCount = function() count("fragments"); return state.fragments end }
C_UnitAuras = { GetPlayerAuraBySpellID = function() count("aura"); return { applications = state.fragments } end }
C_SpellBook = { IsSpellKnown = function() return false end }
C_Timer = { NewTicker = function(interval, callback)
  local ticker = { interval = interval, callback = callback, cancelled = false, Cancel = function(self) self.cancelled = true end }
  tickers[#tickers + 1] = ticker
  return ticker
end }
local function emit(event, unit, ...)
  for _, frame in ipairs(frames) do
    local registration = frame.events[event]
    if registration == true or (type(registration) == "table" and registration[unit]) then
      frame.scripts.OnEvent(frame, event, unit, ...)
    end
  end
end
local function step(delta)
  for _, frame in ipairs(frames) do
    if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, delta or 0.016) end
  end
end
local ns = {}
for _, file in ipairs({ "SimpleUnitText.lua", "SimpleUnitText_DB.lua", "SimpleUnitText_Curves.lua", "SimpleUnitText_Runtime.lua", "SimpleUnitText_Events.lua" }) do
  if file == "SimpleUnitText_Runtime.lua" then
    ns.Anchors = { Apply = function() count("anchor") end, SaveToScreenCenter = noop }
    ns.ui.ConfigWindow = { IsOpen = function() return state.configOpen end }
  end
  assert(loadfile(file))("SimpleUnitText", ns)
end
local newDefault = ns.DB.NewDefaultProfile
ns.DB.NewDefaultProfile = function(self) count("defaults"); return newDefault(self) end
emit("PLAYER_ENTERING_WORLD")
local profile = ns.DB:GetActiveProfile()
eq(profile.secondary, SimpleUnitTextDB.classProfiles.ROGUE.secondary, "runtime renders the rogue class layer")
local pHP, pPow = ns.Addon.playerBlock.fontStrings[1], ns.Addon.playerBlock.fontStrings[2]
local tHP, tPow = ns.Addon.targetBlock.fontStrings[1], ns.Addon.targetBlock.fontStrings[2]
local secondary = ns.Addon.secondaryFrame.fontStrings[2]
eq(pHP.text, "80", "health format")
eq(pPow.text, "60", "non-mana format")
eq(tPow.text, "60", "target percentage")

resetCounts()
for i = 1, 240 do step() end
eq(next(counts), nil, "idle has no recurring HUD work")
for i = 1, 100 do ns.DB:GetActiveProfile() end
eq(counts.defaults, nil, "settings reads never build defaults")

emit("UNIT_POWER_UPDATE", "player", "ENERGY")
emit("UNIT_POWER_FREQUENT", "player", "ENERGY")
emit("UNIT_POWER_FREQUENT", "raid1", "ENERGY")
step()
eq(counts["power:player:3"], 1, "power bursts coalesce")
eq(counts["hp:player"], nil, "power does not read health")
eq(counts["hp:target"], nil, "power does not read target")
eq(counts["power:target:0"], nil, "power does not read target power")
eq(counts.font, nil, "power does not change fonts")
eq(counts.defaults, nil, "power does not normalize settings")
eq(counts.spec, nil, "power does not resolve specialization")
eq(counts.color, nil, "static colors are not reapplied")
eq(counts.curve, nil, "power does not build curves")
eq(counts.anchor, nil, "power does not change layout")
resetCounts(); step(); eq(next(counts), nil, "flush removes its callback")

state.target = false
emit("PLAYER_TARGET_CHANGED"); step()
eq(tHP.text, "", "target loss clears health")
eq(tPow.text, "", "target loss clears power")
state.target = true
emit("PLAYER_TARGET_CHANGED"); step()
eq(tHP.text, "80", "target reacquisition")
state.reaction = 5
emit("UNIT_FACTION", "target"); step()
eq(tHP.color[2], 1, "same target reaction updates")

profile.player.hpColorMode = "CURVE"
ns.RefreshAddon(); resetCounts()
emit("UNIT_HEALTH", "player"); step()
eq(counts["hp:player"], 2, "dynamic health text and color update")
eq(counts.color, 1, "only affected color updates")
eq(counts.curve, nil, "dynamic color reuses curve")

profile.visibility.showPlayerHP = false
profile.visibility.showPlayerPower = false
profile.visibility.showTargetHP = false
profile.visibility.showTargetPower = false
ns.RefreshAddon(); resetCounts()
emit("UNIT_HEALTH", "player"); emit("UNIT_POWER_UPDATE", "target", "MANA"); step()
eq(next(counts), nil, "disabled channels do no resource work")

profile.visibility.showSecondary = true
profile.secondary.enabled = true
profile.secondary.resourceMode = "COMBO_POINTS"
profile.secondary.colorOverrides.COMBO_POINTS = { enabled = true, colorMode = "FIXED", fixedColor = ns.MakeColor(0.2, 0.3, 0.4, 1) }
ns.RefreshAddon()
eq(secondary.text, "3", "secondary remapping preserved")
eq(secondary.color[1], 0.2, "resource override selected")
profile.secondary.maxValue = 10
ns.RefreshAddon()
eq(secondary.text, "6", "custom secondary scaling preserved")
profile.secondary.maxValue = 5
profile.secondary.colorSpecOverrides.COMBO_POINTS = { ["259"] = { enabled = true, colorMode = "FIXED", fixedColor = ns.MakeColor(0.7, 0.8, 0.9, 1) } }
ns.RefreshAddon()
eq(secondary.color[1], 0.7, "spec override wins")
resetCounts()
emit("UNIT_POWER_UPDATE", "player", "ENERGY"); step()
eq(next(counts), nil, "unrelated power does not refresh secondary")
emit("UNIT_POWER_UPDATE", "player", "COMBO_POINTS"); step()
eq(counts["power:player:4"], 1, "secondary still updates with primary hidden")
resetCounts()
emit("UNIT_POWER_POINT_CHARGE", "player"); step()
eq(counts["power:player:4"], 1, "charged points event refreshes secondary")

state.class, state.spec = "DEMONHUNTER", 581
profile.secondary.resourceMode = "AUTO"
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
eq(secondary.text, "3", "Vengeance fragments")
eq(#tickers, 1, "fragment fallback created")
eq(tickers[1].interval, 0.25, "fallback cadence preserved")
resetCounts(); state.fragments = 4
tickers[1].callback(); step()
eq(secondary.text, "4", "fragment fallback refreshes count")
eq(counts["hp:player"], nil, "fragment fallback skips main HUD")
eq(counts.defaults, nil, "fragment fallback skips normalization")
eq(counts.font, nil, "fragment fallback skips font setup")
eq(counts.spec, nil, "fragment fallback uses resolved provider")
state.spec = 1480
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
eq(secondary.text, "4", "Devourer provider preserved")
eq(#tickers, 1, "metadata refresh reuses ticker")
profile.secondary.enabled = false
ns.RefreshAddon()
eq(tickers[1].cancelled, true, "disabling secondary cancels fallback")

state.configOpen = true
profile.secondary.colorMode = "FIXED"
profile.secondary.fixedColor = ns.MakeColor(0.3, 0.4, 0.5, 1)
ns.RefreshAddon()
eq(secondary.text, "Secondary", "placement preview preserved")
eq(secondary.color[1], 0.3, "placement preview retains configured color")
state.configOpen = false
ns.RefreshAddon()
eq(ns.Addon.secondaryFrame.shown, false, "closing config hides disabled secondary")

local other = ns.DB:CreateProfile("character", "Other")
other.player.hpColorMode = "FIXED"
other.player.hpFixedColor = ns.MakeColor(0.4, 0.5, 0.6, 1)
ns.DB:SetActiveScope("character"); ns.DB:SetActiveProfile("character", "Other"); ns.RefreshAddon()
eq(pHP.text, "80", "scope switch uses new visibility")
eq(pHP.color[1], 0.4, "scope switch uses new colors")
local replacement = ns.DB:NewDefaultProfile()
replacement.visibility.showPlayerHP = false
ns.DB:SetProfile("character", "Other", replacement); ns.RefreshAddon()
eq(pHP.text, "", "profile replacement invalidates runtime reference")
ns.DB:ResetProfile("character", "Other"); ns.RefreshAddon()
eq(pHP.text, "80", "reset restores default display")
state.token = "MANA"
resetCounts(); emit("UNIT_DISPLAYPOWER", "player")
eq(pPow.text, "60", "mana format after form/power change")
eq(counts.curve, nil, "metadata change does not rebuild color curves")
eq(counts.anchor, nil, "metadata change does not move frames")
eq(counts.defaults, nil, "metadata change does not normalize")

local currentProfile = ns.DB:GetActiveProfile()
currentProfile.visibility.showSecondary = true
currentProfile.secondary.enabled = true
currentProfile.secondary.hideWhenInactive = true
state.class, state.spec = "DRUID", 103
ns.RefreshAddon()
eq(ns.Addon.secondaryFrame.shown, false, "inactive druid resource hidden")
state.token = "ENERGY"
emit("UNIT_DISPLAYPOWER", "player")
eq(ns.Addon.secondaryFrame.shown, true, "form change restores secondary")
eq(secondary.text, "3", "form change restores resource text")

-- The actual import/export path must still invalidate replaced profiles and
-- contain settings only, independent of transient runtime updates.
time = function() return 123456 end
assert(loadfile("SimpleUnitText_Export.lua"))("SimpleUnitText", ns)
local encoded = ns.Export:EncodeProfile()
for i = 1, 10 do emit("UNIT_POWER_FREQUENT", "player", "ENERGY"); step() end
eq(ns.Export:EncodeProfile(), encoded, "resource updates do not mutate exported settings")
assert(ns.Export:Import(encoded, "global", "Imported", false))
ns.RefreshAddon()
eq(ns.DB:GetActiveScope(), "global", "import switches scope")
eq(ns.DB:GetActiveProfileName(), "Imported", "import switches profile")
eq(secondary.text, "3", "imported settings render")
assert(ns.Export:Import(encoded, "global", nil, true))
ns.RefreshAddon()
eq(secondary.text, "3", "import replacement refreshes runtime reference")

print("PASS: runtime routing, idle work, burst coalescing, presentation, profiles/imports, overrides, and resource fallback")
