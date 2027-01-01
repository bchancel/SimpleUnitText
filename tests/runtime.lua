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
function methods:SetFormattedText(format, ...) self.text = string.format(format, ...); count("formatted") end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:GetAlpha() return rawget(self, "alpha") or 1 end
function methods:SetScale(scale) self.scale = scale end
function methods:GetEffectiveScale() return rawget(self, "scale") or 1 end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetTextColor(...) self.color = {...}; count("color") end
function methods:SetFont(file, ...)
  if file == "missing.ttf" then return false end
  self.font = {file, ...}
  count("font")
  return true
end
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
function CreateFrame(_, name, parent)
  local frame = widget()
  frame.parent = parent
  frames[#frames + 1] = frame
  if name then _G[name] = frame end
  return frame
end
UIParent = widget()
SlashCmdList = {}
STANDARD_TEXT_FONT = "font"
Enum = { SecretTag = { Quantity = 1 }, LuaCurveType = { Linear = 1, Step = 2 }, PowerType = { Mana = 0, Energy = 3, ComboPoints = 4, HolyPower = 9, Chi = 12, SoulShards = 7 } }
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
  local fraction = powerType == Enum.PowerType.ComboPoints and state.comboFraction or 0.6
  return curve and curve:Evaluate(fraction) or fraction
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
-- Lua model of Blizzard's numeric formatters (the real ones accept Secret
-- Quantity values; this model only checks the rules the addon configures).
local function newRuleFormatter()
  local formatter = { breakpoints = {} }
  function formatter:SetBreakpoints(breakpoints) self.breakpoints = breakpoints end
  function formatter:FormatNumber(value)
    count("formatNumber")
    local chosen
    for _, rule in ipairs(self.breakpoints) do
      if value >= rule.threshold then chosen = rule end
    end
    if not chosen or chosen.format == "" then return "" end
    local divided = value
    if chosen.components then divided = value / chosen.components[1].div end
    return string.format(chosen.format, divided)
  end
  return formatter
end
C_StringUtil = {
  CreateNumericRuleFormatter = newRuleFormatter,
  CreateAbbreviatedNumberFormatter = newRuleFormatter,
  TruncateWhenZero = function(value) return value == 0 and "" or tostring(value) end,
  WrapString = function(text, prefix) return text == "" and "" or (prefix or "") .. text end,
}
state.health, state.healthMax = 1840000, 2000000
state.absorb, state.healAbsorb = 0, 0
function UnitHealth(unit) count("hpValue:" .. unit); return state.health end
function UnitHealthMax() return state.healthMax end
function UnitHealthMissing() return state.healthMax - state.health end
function UnitPowerMax() return 100 end
function UnitPowerMissing() return 40 end
function UnitGetTotalAbsorbs() count("absorb"); return state.absorb end
function UnitGetTotalHealAbsorbs() return state.healAbsorb end
function UnitIsConnected() return not state.offline end
function UnitIsGhost(unit) return unit == "player" and state.ghost == true end
function UnitIsDeadOrGhost(unit) return unit == "player" and (state.dead == true or state.ghost == true) end
function UnitLevel() return state.level or 70 end
function UnitClassification() return state.classification or "normal" end
function UnitIsBossMob() return state.boss == true end
function UnitName() return state.name or "Target Dummy" end
function UnitStagger() count("stagger"); return state.stagger or 0 end
function UnitAffectingCombat() return state.combat == true end
function UnitHasVehicleUI() return state.vehicle == true end
C_PetBattles = { IsInBattle = function() return state.petBattle == true end }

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
for _, file in ipairs({
  "PopUnitText.lua", "PopUnitText_UITheme.lua", "PopUnitText_Fonts.lua", "PopUnitText_Features.lua", "PopUnitText_Snap.lua", "PopUnitText_Layout.lua", "PopUnitText_Formats.lua",
  "PopUnitText_Visibility.lua", "PopUnitText_DB.lua", "PopUnitText_Anchors.lua", "PopUnitText_Curves.lua",
  "PopUnitText_Elements.lua", "PopUnitText_SecondaryGraphics.lua", "PopUnitText_Runtime.lua", "PopUnitText_Events.lua",
}) do
  if file == "PopUnitText_Elements.lua" then
    ns.ui.ConfigWindow = { IsOpen = function() return state.configOpen end }
  end
  assert(loadfile(file))("PopUnitText", ns)
end
local newDefault = ns.DB.NewDefaultProfile
ns.DB.NewDefaultProfile = function(self) count("defaults"); return newDefault(self) end
emit("PLAYER_ENTERING_WORLD")
local profile = ns.DB:GetActiveProfile()
eq(profile.secondary, PopUnitTextDB.classProfiles.ROGUE.secondary, "runtime renders the rogue class layer")
local hudFrames = ns.Addon.frames
local pHP, pPow = hudFrames.playerHealth.fs, hudFrames.playerPower.fs
local tHP, tPow = hudFrames.targetHealth.fs, hudFrames.targetPower.fs
local secondary = ns.Addon.secondaryFrame.value
eq(pHP.text, "80", "health format")
eq(pPow.text, "60", "non-mana format")
eq(tPow.text, "60", "target percentage")

profile.hud.fontFile = "Shared.ttf"
profile.player.hpText.fontFile = "Fonts\\FRIZQT__.TTF"
profile.target.hpText.fontFile = "Custom.ttf"
profile.player.powerText.fontFile = "missing.ttf"
ns.RefreshAddon()
eq(pHP.font[1], "Shared.ttf", "legacy stock style inherits")
eq(tHP.font[1], "Custom.ttf", "legacy custom style preserved")
eq(secondary.font[1], "Shared.ttf", "class layer inherits account font")
eq(pPow.font[1], STANDARD_TEXT_FONT, "missing override falls back")
eq(profile.player.powerText.fontFile, "missing.ttf", "missing override retained")
profile.hud.fontFile = "STANDARD"
profile.player.hpText.fontFile = nil
profile.target.hpText.fontFile = nil
profile.player.powerText.fontFile = nil
ns.RefreshAddon()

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
profile.secondary.valueMode = "SCALED"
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
do
  local specs = profile.secondary.colorSpecOverrides.COMBO_POINTS
  specs.ROGUE = { enabled = true, colorMode = "FIXED", fixedColor = ns.MakeColor(0.5, 0.6, 0.7, 1) }
  ns.RefreshAddon()
  eq(secondary.color[1], 0.7, "individual spec wins over class")
  specs["259"].enabled = false
  ns.RefreshAddon()
  eq(secondary.color[1], 0.5, "all rogue wins over all specs")
  specs.ROGUE.enabled = false
  ns.RefreshAddon()
  eq(secondary.color[1], 0.2, "disabled class falls back to all specs")
  specs["259"].enabled = true
  ns.RefreshAddon()
end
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
state.spec, state.token, state.comboFraction = 104, "RAGE", 0
currentProfile.secondary.showUnspentComboPoints = true
ns.RefreshAddon()
local comboFrame = ns.Addon.secondaryFrame
eq(comboFrame.shown, true, "bear form stays subscribed")
eq(comboFrame.alpha, 0, "empty in bear form")
state.comboFraction = 1 / 7
emit("UNIT_POWER_UPDATE", "player", "COMBO_POINTS"); step()
eq(comboFrame.alpha, 1, "one retained point in bear form")
state.comboFraction = 0
emit("UNIT_POWER_UPDATE", "player", "COMBO_POINTS"); step()
eq(comboFrame.alpha, 0, "last point expired")
state.token = "ENERGY"
emit("UNIT_DISPLAYPOWER", "player")
eq(comboFrame.alpha, 1, "empty cat form remains visible")
state.token, state.comboFraction, state.spec = "MANA", nil, 103
currentProfile.secondary.showUnspentComboPoints = false
ns.RefreshAddon()
eq(comboFrame.shown, false, "disabling exception restores inactive rule")
state.token = "ENERGY"
emit("UNIT_DISPLAYPOWER", "player")
eq(ns.Addon.secondaryFrame.shown, true, "form change restores secondary")
eq(secondary.text, "60", "form change restores resource text (actual count of the mocked UnitPower)")

-- The actual import/export path must still invalidate replaced profiles and
-- contain settings only, independent of transient runtime updates.
time = function() return 123456 end
assert(loadfile("PopUnitText_Export.lua"))("PopUnitText", ns)
local fontProfile = ns.DB:GetActiveProfile()
fontProfile.hud.fontFile = "Shared.ttf"
fontProfile.player.hpText.fontFile = "missing.ttf"
fontProfile.target.hpText.fontFile = STANDARD_TEXT_FONT
fontProfile.target.hpText.fontPinned = true
local encoded = ns.Export:EncodeProfile()
for i = 1, 10 do emit("UNIT_POWER_FREQUENT", "player", "ENERGY"); step() end
eq(ns.Export:EncodeProfile(), encoded, "resource updates do not mutate exported settings")
assert(ns.Export:Import(encoded, "global", "Imported", false))
ns.RefreshAddon()
eq(ns.DB:GetActiveScope(), "global", "import switches scope")
eq(ns.DB:GetActiveProfileName(), "Imported", "import switches profile")
eq(secondary.text, "60", "imported settings render")
eq(secondary.font[1], "Shared.ttf", "imported global reaches class layer")
eq(pHP.font[1], STANDARD_TEXT_FONT, "missing imported font falls back")
eq(ns.DB:GetActiveProfile().player.hpText.fontFile, "missing.ttf", "missing imported choice retained")
eq(tHP.font[1], STANDARD_TEXT_FONT, "explicit stock font remains pinned after import")
assert(ns.Export:Import(encoded, "global", nil, true))
ns.RefreshAddon()
eq(secondary.text, "60", "import replacement refreshes runtime reference")

---------------------------------------------------------------------------
-- Element windows, presets and new features.
---------------------------------------------------------------------------
profile = ns.DB:GetActiveProfile()
local hudFrames2 = ns.Addon.frames
assert(hudFrames2.playerHealth and hudFrames2.targetName and hudFrames2.playerAbsorb, "one window per element")
eq(_G.SimpleUnitTextPlayerHealthFrame, hudFrames2.playerHealth, "element windows are named")

-- Presets: format strings chosen at settings time.
local function render(preset, unitKey)
  profile.elements[unitKey or "playerHealth"].format = preset
  ns.RefreshAddon()
  return (unitKey and hudFrames2[unitKey].fs or pHP).text
end
profile.visibility.showPlayerHP = true
profile.visibility.showTargetHP = true
profile.visibility.showTargetPower = true
profile.visibility.showPlayerPower = true
eq(render("PERCENT"), "80", "percent preset (default)")
eq(render("PERCENT_SIGN"), "80%", "percent sign preset")
eq(render("CURRENT"), "1.84M", "current preset abbreviated by formatter")
eq(render("CURRENT_MAX"), "1.84M / 2.00M", "current/max preset")
eq(render("PERCENT_CURRENT"), "80  1.84M", "percent + current preset")
eq(render("MISSING"), "-160k", "missing preset")
eq(render("CURRENT_FULL"), "1840000", "full number preset")
state.health = state.healthMax
eq(render("MISSING"), "", "missing preset empty at full via formatter rule")
state.health = 1840000
eq(render("BOGUS"), "80", "unknown preset falls back to default")
eq(profile.elements.playerHealth.format, "PERCENT", "unknown preset normalized in settings")
eq(render("CURRENT", "targetPower"), "60", "target power current")
eq(render("AUTO", "playerPower"), "60", "player power AUTO keeps old behavior")
eq(render("PERCENT_SIGN", "playerPower"), "60%", "player power percent sign")
profile.elements.targetPower.format = "PERCENT"

-- 12.1.x clients have no Enum.SecretTag.Quantity, so the abbreviatedNumbers
-- feature flag is off: no Blizzard number formatter is created (FormatNumber
-- rejects Secret values there) and the presets show full numbers through
-- SetFormattedText instead.
local savedSecretTag = Enum.SecretTag
local formattersMade = 0
local realRuleFormatter = C_StringUtil.CreateNumericRuleFormatter
local realAbbreviatedFormatter = C_StringUtil.CreateAbbreviatedNumberFormatter
C_StringUtil.CreateNumericRuleFormatter = function(...) formattersMade = formattersMade + 1; return realRuleFormatter(...) end
C_StringUtil.CreateAbbreviatedNumberFormatter = function(...) formattersMade = formattersMade + 1; return realAbbreviatedFormatter(...) end
Enum.SecretTag = nil
eq(ns.Features.IsEnabled("abbreviatedNumbers"), false, "flag off without the Quantity tag")
eq(render("CURRENT"), "1840000", "12.1: current shows the full number")
eq(render("CURRENT_MAX"), "1840000 / 2000000", "12.1: current/max full numbers")
eq(render("PERCENT_CURRENT"), "80  1840000", "12.1: percent + current full number")
eq(render("MISSING"), "-160000", "12.1: missing full number")
state.health = state.healthMax
local realHealthPercent = UnitHealthPercent
UnitHealthPercent = function(_, _, curve) return curve and curve:Evaluate(1) or 1 end
render("MISSING")
eq(pHP.alpha, 0, "12.1: missing at full health hidden by the alpha curve")
UnitHealthPercent = realHealthPercent
state.health = 1840000
render("MISSING")
eq(pHP.alpha, 1, "12.1: missing below full visible")
eq(render("PERCENT"), "80", "12.1: percent unchanged")
eq(formattersMade, 0, "12.1: no number formatter created")
assert(ns.Formats.GetPresetLabel("CURRENT"):find("1840212", 1, true), "12.1: preset label shows a full number")
assert(ns.Formats.EstimateChars("CURRENT_MAX") > 13, "12.1: wider auto width for full numbers")
Enum.SecretTag = savedSecretTag
eq(ns.Features.IsEnabled("abbreviatedNumbers"), true, "flag on with the Quantity tag")
eq(render("CURRENT"), "1.84M", "12.2: abbreviation back on")
eq(ns.Formats.GetPresetLabel("CURRENT"), "Current  (1.84M)", "12.2: abbreviated label")
C_StringUtil.CreateNumericRuleFormatter = realRuleFormatter
C_StringUtil.CreateAbbreviatedNumberFormatter = realAbbreviatedFormatter
profile.elements.playerHealth.format = "PERCENT"
ns.RefreshAddon()

-- Hot path: a health event reformats one element and builds nothing.
profile.elements.playerHealth.format = "CURRENT"
ns.RefreshAddon(); resetCounts()
emit("UNIT_HEALTH", "player"); step()
eq(counts["hpValue:player"], 1, "one health read per event")
eq(counts.curve, nil, "preset rendering builds no curves")
eq(counts.defaults, nil, "preset rendering does not normalize")
profile.elements.playerHealth.format = "PERCENT"

-- Fade at full health: alpha comes from a Blizzard curve, not Lua math.
profile.elements.playerHealth.fadeAtFull = true
ns.RefreshAddon()
eq(pHP.alpha, 1, "below full stays visible (curve evaluated)")
profile.elements.playerHealth.fadeAtFull = false
ns.RefreshAddon()

-- Status text replaces health for dead / ghost / offline units.
profile.hud.statusText = true
state.dead = true
ns.RefreshAddon()
eq(pHP.text, "DEAD", "dead status text")
state.dead, state.ghost = false, true
emit("UNIT_FLAGS", "player"); step()
eq(pHP.text, "GHOST", "ghost status text")
state.ghost = false
emit("PLAYER_UNGHOST"); step()
eq(pHP.text, "80", "status cleared on resurrection")
state.offline = true
emit("UNIT_CONNECTION", "target"); step()
eq(tHP.text, "OFFLINE", "offline target status")
state.offline = false
emit("UNIT_CONNECTION", "target"); step()
eq(tHP.text, "80", "target back online")
profile.hud.statusText = false
state.dead = true
ns.RefreshAddon()
eq(pHP.text, "80", "status text off by default keeps old display")
state.dead = false

-- Shields: empty at zero through the formatter, heal absorbs optional.
profile.visibility.showPlayerAbsorb = true
ns.RefreshAddon()
local absorbFs = hudFrames2.playerAbsorb.fs
eq(absorbFs.text, "", "no shield shows nothing")
state.absorb = 24100
emit("UNIT_ABSORB_AMOUNT_CHANGED", "player"); step()
eq(absorbFs.text, "+24.1k", "shield amount")
profile.elements.playerAbsorb.showHealAbsorb = true
state.healAbsorb = 5000
ns.RefreshAddon()
assert(absorbFs.text:find("+24.1k", 1, true) and absorbFs.text:find("-5.0k", 1, true), "heal absorb appended: " .. absorbFs.text)
profile.elements.playerAbsorb.format = "FULL"
ns.RefreshAddon()
assert(absorbFs.text:find("+24100", 1, true), "full shield number: " .. absorbFs.text)
profile.elements.playerAbsorb.format = "SHORT"
Enum.SecretTag = nil
ns.RefreshAddon()
assert(absorbFs.text:find("+24100", 1, true) and not absorbFs.text:find("24.1k", 1, true), "12.1: short shields fall back to full numbers: " .. absorbFs.text)
Enum.SecretTag = savedSecretTag
ns.RefreshAddon()
assert(absorbFs.text:find("+24.1k", 1, true), "12.2: short shields abbreviated again: " .. absorbFs.text)
profile.elements.playerAbsorb.format = "FULL"
ns.RefreshAddon()
resetCounts()
emit("UNIT_HEALTH", "player"); step()
eq(counts.absorb, nil, "health events do not read shields")
profile.visibility.showPlayerAbsorb = false
ns.RefreshAddon()
eq(absorbFs.text, "", "disabled shields clear")

-- Target name line: level + classification prefix, name via one %s.
profile.visibility.showTargetName = true
state.classification = "elite"
ns.RefreshAddon()
local nameFs = hudFrames2.targetName.fs
eq(nameFs.text, "70+ Target Dummy", "name line with level and elite marker")
state.boss, state.level = true, -1
emit("UNIT_CLASSIFICATION_CHANGED", "target"); step()
eq(nameFs.text, "??B Target Dummy", "boss of unknown level")
state.name = "100% Mob"
emit("UNIT_NAME_UPDATE", "target"); step()
eq(nameFs.text, "??B 100% Mob", "name is an argument, never part of the format")
state.boss, state.level, state.classification, state.name = false, nil, nil, nil
state.target = false
emit("PLAYER_TARGET_CHANGED"); step()
eq(nameFs.text, "", "name clears without target")
state.target = true
profile.visibility.showTargetName = false

-- Visibility: alpha rules and hiding, from public state only.
profile.visibility.combatAlpha = 1
profile.visibility.oocAlpha = 0.5
profile.visibility.oocNoTargetAlpha = 0.2
profile.visibility.hideInVehicle = true
ns.RefreshAddon()
local holder = ns.Addon.holder
eq(holder.alpha, 0.5, "out of combat with target")
emit("PLAYER_REGEN_DISABLED")
eq(holder.alpha, 1, "combat alpha applied on regen disabled")
emit("PLAYER_REGEN_ENABLED")
eq(holder.alpha, 0.5, "out of combat again")
state.target = false
emit("PLAYER_TARGET_CHANGED"); step()
eq(holder.alpha, 0.2, "no target alpha")
state.target = true
state.vehicle = true
emit("UNIT_ENTERED_VEHICLE", "player"); step()
eq(holder.shown, false, "hidden in vehicle")
state.vehicle = false
emit("UNIT_EXITED_VEHICLE", "player"); step()
eq(holder.shown, true, "shown after vehicle")
state.configOpen = true
ns.RefreshAddon()
eq(holder.alpha, 1, "placement mode shows the HUD fully")
state.configOpen = false
profile.visibility.oocAlpha, profile.visibility.oocNoTargetAlpha, profile.visibility.hideInVehicle = 1, 1, false
ns.RefreshAddon()
eq(ns.Events and true, true, "events module loaded")
eq(holder.alpha, 1, "default rules keep full alpha")

-- New secondary resources.
Enum.PowerType.ArcaneCharges = 16
Enum.PowerType.Essence = 19
profile.visibility.showSecondary = true
profile.secondary.enabled = true
profile.secondary.hideWhenInactive = false
profile.secondary.resourceMode = "AUTO"
profile.secondary.valueMode = "SCALED"
state.class, state.spec = "MAGE", 62
ns.RefreshAddon()
eq(ns.Addon.secondaryFrame.shown, true, "arcane charges shown for arcane mage")
eq(secondary.text, "2", "arcane charges scaled to max 4")
profile.secondary.valueMode = "ACTUAL"
ns.RefreshAddon()
eq(secondary.text, "60", "actual count mode redisplays the value")
profile.secondary.showMax = true
ns.RefreshAddon()
eq(secondary.text, "60 / 100", "actual count with max")
profile.secondary.valueMode = "SCALED"
ns.RefreshAddon()
eq(secondary.text, "2 / 4", "scaled with display max")
profile.secondary.showMax = false
state.class, state.spec = "EVOKER", 1467
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
eq(secondary.text, "3", "essence scaled to max 5")
state.class, state.spec = "MONK", 268
state.stagger = 15300
local tickerCount = #tickers
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
eq(secondary.text, "15.3k", "stagger amount abbreviated")
Enum.SecretTag = nil
ns.RefreshAddon()
eq(secondary.text, "15300", "12.1: stagger shows the full number")
Enum.SecretTag = savedSecretTag
ns.RefreshAddon()
eq(secondary.text, "15.3k", "12.2: stagger abbreviated again")
eq(#tickers, tickerCount + 1, "stagger uses the fallback ticker")
resetCounts(); state.stagger = 0
tickers[#tickers].callback(); step()
eq(secondary.text, "0", "stagger poll refreshes")
eq(counts["hp:player"], nil, "stagger poll skips the main HUD")
profile.secondary.enabled = false
ns.RefreshAddon()
eq(tickers[#tickers].cancelled, true, "stagger ticker cancelled with secondary")

-- Layout: anchors resolve to element frames, a cycle is repaired.
profile.elements.playerHealth.relativeTo = "targetHealth"
ns.RefreshAddon()
eq(profile.elements.playerHealth.relativeTo, "UIParent", "anchor loop detached at apply time")
ns.Addon:ResetPositions()
eq(profile.elements.playerPower.relativeTo, "playerHealth", "reset restores grouped defaults")

-- Drop handling: snap attaches, a far drop detaches onto the screen, a drop
-- onto the element's own descendant cannot attach (cycle).
function methods:GetLeft() return rawget(self, "rect") and self.rect.left end
function methods:GetRight() return rawget(self, "rect") and self.rect.right end
function methods:GetTop() return rawget(self, "rect") and self.rect.top end
function methods:GetBottom() return rawget(self, "rect") and self.rect.bottom end
local Snap = ns.Snap
UIParent.rect = Snap.MakeRect(0, 0, 1920, 1080)
for _, frame in pairs(hudFrames2) do frame.rect = Snap.MakeRect(0, 0, 1, 1); frame.shown = false end
hudFrames2.playerHealth.shown, hudFrames2.playerPower.shown, hudFrames2.targetHealth.shown = true, true, true
hudFrames2.playerHealth.rect = Snap.MakeRect(900, 500, 40, 20)
hudFrames2.targetHealth.rect = Snap.MakeRect(2000, 2000, 40, 20)
hudFrames2.playerPower.rect = Snap.MakeRect(945, 503, 40, 20)
local Elements = ns.ElementFrames
local ok, attachedTo = Elements.CommitDrop("playerPower", false, true)
eq(attachedTo, "playerHealth", "drop near health attaches")
eq(profile.elements.playerPower.point, "TOPLEFT", "attached to the right edge")
eq(profile.elements.playerPower.relativePoint, "TOPRIGHT", "relative to health's right edge")
eq(profile.elements.playerPower.x, 0, "flush")
hudFrames2.playerPower.rect = Snap.MakeRect(1200, 700, 40, 20)
ok, attachedTo = Elements.CommitDrop("playerPower", false, true)
eq(attachedTo, nil, "far drop does not attach")
eq(profile.elements.playerPower.relativeTo, "UIParent", "dragged member detached to the screen")
eq(profile.elements.playerPower.relativePoint, "CENTER", "screen anchor")
hudFrames2.playerPower.rect = Snap.MakeRect(945, 503, 40, 20)
ok, attachedTo = Elements.CommitDrop("playerPower", true, false)
eq(attachedTo, nil, "shift-drop never snaps")
-- Attach targetHealth under playerPower, then drop playerPower next to its
-- own descendant: no cycle.
profile.elements.targetHealth.relativeTo = "playerPower"
hudFrames2.targetHealth.rect = Snap.MakeRect(1300, 300, 40, 20)
hudFrames2.playerHealth.shown = false
hudFrames2.playerPower.rect = Snap.MakeRect(1345, 300, 40, 20)
ok, attachedTo = Elements.CommitDrop("playerPower", false, false)
eq(attachedTo, nil, "cannot attach to own descendant")
eq(#Snap.FindCycleBreaks(ns.Layout.GetAnchorMap(profile)), 0, "anchor graph stays acyclic")
eq(Elements.Detach("targetHealth"), true, "detach attached element")
eq(profile.elements.targetHealth.relativeTo, "UIParent", "detached onto the screen")
eq(profile.elements.targetHealth.x, 1300 - 960, "detach keeps the screen position (x)")
eq(Elements.Detach("targetHealth"), false, "detaching a root is a no-op")
ns.Addon:ResetPositions()

-- Arrangement temporarily permits dragging even with the HUD locked.
local locked = profile.hud.locked
profile.hud.locked = true
state.configOpen = true
ns.ui.ConfigWindow.IsArranging = function() return true end
ns.RefreshAddon()
eq(hudFrames2.playerHealth.outline:IsShown(), true, "arrange shows locked element")
assert(hudFrames2.playerHealth.scripts.OnDragStart, "arrange enables dragging")
ns.ui.ConfigWindow.IsArranging = nil
ns.RefreshAddon()
eq(hudFrames2.playerHealth.outline:IsShown(), false, "exit restores lock")
eq(hudFrames2.playerHealth.scripts.OnDragStart, nil, "locked again")
profile.hud.locked = locked
state.configOpen = false
ns.RefreshAddon()

-- Graphics: every point is a bar over (i - 1)..i fed the same raw count.
local G = ns.SecondaryGraphics
function methods:SetMinMaxValues(low, high) self.low, self.high = low, high end
function methods:SetValue(value) self.value = value; count("bar") end
function methods:SetStatusBarColor(r, g, b, a) self.barColor = { r, g, b, a } end
function methods:SetStatusBarTexture(path) self.barTexture = path end
function methods:CreateAnimationGroup()
  local group = widget()
  function group:Play() self.playing = true end
  function group:Stop() self.playing = false end
  function group:CreateAnimation() return widget() end
  state.flashGroup = group
  return group
end
local points, pointMax = 3, 5
function UnitPower(unit, powerType) count("power:" .. unit .. ":" .. powerType); return points end
function UnitPowerMax() return pointMax end
local function bars(field)
  local found = {}
  for _, frame in ipairs(frames) do
    local bar = rawget(frame, field)
    if bar and frame.shown then found[#found + 1] = bar end
  end
  return found
end
local function filled(field)
  local total = 0
  for _, bar in ipairs(bars(field)) do
    if bar.value and bar.shown and bar.value > bar.low then total = total + 1 end
  end
  return total
end

state.class, state.spec, state.token = "ROGUE", 259, "ENERGY"
profile = ns.DB:GetActiveProfile()
ns.RefreshAddon()
profile = ns.DB:GetActiveProfile()
profile.visibility.showSecondary, profile.secondary.enabled = true, true
profile.secondary.resourceMode, profile.secondary.colorMode = "AUTO", "POWER"
profile.secondary.colorOverrides, profile.secondary.colorSpecOverrides = {}, {}
local art = profile.secondary.graphics
eq(art.style, "TEXT", "text stays the default style")
ns.RefreshAddon()
eq(#bars("fill"), 0, "text style draws no points")
eq(secondary.text, "3", "text style shows the number")

for _, entry in ipairs(G.STYLE_ENTRIES) do
  if entry.key ~= "TEXT" then
    art.style = entry.key
    ns.RefreshAddon()
    eq(#bars("fill"), 5, entry.key .. " draws one shape per point")
    eq(filled("fill"), 3, entry.key .. " fills the current count")
    eq(secondary.text, entry.key == "PIPS" and "3" or "", entry.key .. " number")
  end
end
art.style = "ORBS"
ns.RefreshAddon()
eq(bars("fill")[1].barColor[2], 0.4, "points use the power color")
eq(state.flashGroup.playing, false, "no flash unless enabled")

resetCounts(); points = 5
emit("UNIT_POWER_UPDATE", "player", "COMBO_POINTS"); step()
eq(filled("fill"), 5, "points follow power events")
eq(counts["power:player:4"], 1, "one read feeds every point")
eq(counts.anchor, nil, "point changes do not move anything")

art.flashFull, art.recolorFull = true, true
ns.RefreshAddon()
eq(state.flashGroup.playing, true, "flash animates when enabled")
eq(filled("flash"), 5, "flash shows at full")
eq(filled("full"), 5, "full color shows at full")
points = 4
emit("UNIT_POWER_UPDATE", "player", "COMBO_POINTS"); step()
eq(filled("flash"), 0, "flash hidden below full")
eq(filled("full"), 0, "full color hidden below full")

pointMax, points = 7, 7
emit("UNIT_MAXPOWER", "player", "COMBO_POINTS"); step()
eq(#bars("fill"), 7, "a higher maximum adds points")
eq(ns.Addon:GetComboPointMax(), 7, "public cap for curve editor")
eq(filled("full"), 7, "full follows the new maximum")
pointMax = 5
emit("UNIT_MAXPOWER", "player", "COMBO_POINTS"); step()
eq(#bars("fill"), 5, "a lower maximum removes points")

-- A maximum the client reports as Secret is never used as a number.
C_Secrets = { ShouldUnitPowerMaxBeSecret = function() return true end }
pointMax = 9
ns.RefreshAddon()
eq(#bars("fill"), 5, "secret maximum falls back to the default")
eq(ns.Addon:GetComboPointMax(), nil, "editor never receives secret cap")
C_Secrets, pointMax = nil, 5

art.fillColorMode = "STEP"
ns.RefreshAddon()
eq(bars("fill")[1].barColor[1], art.lowColor.r, "first point has the first color")
eq(bars("fill")[3].barColor[1], art.midColor.r, "middle point has the halfway color")
eq(bars("fill")[5].barColor[1], art.highColor.r, "last point has the last color")
art.fillColorMode = "COUNT"
ns.RefreshAddon()
eq(bars("fill")[1].barColor[1], bars("fill")[5].barColor[1], "count colors change all points together")
eq(bars("fill")[1].barColor[1], art.midColor.r, "count color comes from the percent curve")
eq(secondary.color[2], 0.4, "count colors leave the number alone")

do
  local s = profile.secondary
  local old = s.colorMode
  s.colorMode, s.useBreakpoints, s.pointBehavior = "CURVE", false, "COUNT"
  ns.RefreshAddon()
  eq(bars("fill")[1].barColor[1], secondary.color[1], "all together follows color curve")
  eq(bars("fill")[5].barColor[1], secondary.color[1], "curve colors all slots together")
  s.pointBehavior = "STEP"
  ns.RefreshAddon()
  local curve = ns.Curves.BuildColorCurve(s.colorCurve)
  for i = 1, 5 do
    eq(bars("fill")[i].barColor[1], curve:Evaluate(i / 5).r, "per-slot color curve")
  end
  s.colorMode, s.useBreakpoints, s.pointBehavior = old, nil, nil
  ns.RefreshAddon()
end

-- Test Fill needs no resource and ends with the options window.
state.configOpen = true
local previewSteps = {}
ns.ui.ConfigWindow.RefreshSecondaryTest = function()
  local fraction, maximum = ns.Addon:GetSecondaryTestProgress("COMBO_POINTS")
  previewSteps[#previewSteps + 1] = fraction * maximum
end
ns.Addon:SetSecondaryTest(true)
eq(filled("fill"), 0, "test starts empty")
for i = 1, 5 do tickers[#tickers].callback() end
eq(filled("flash"), 5, "test reaches full")
for i = 1, 5 do eq(previewSteps[i], i, "preview and HUD share test steps") end
ns.ui.ConfigWindow.RefreshSecondaryTest = nil
state.configOpen = false
ns.RefreshAddon()
eq(ns.Addon:IsSecondaryTestRunning(), false, "test ends with the options window")
eq(tickers[#tickers].cancelled, true, "test ticker cancelled")

-- Large counts and amounts are one continuous bar.
state.class, state.spec = "DEMONHUNTER", 1480
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
profile = ns.DB:GetActiveProfile()
state.fragments = 20
profile.secondary.graphics.style = "ORBS"
profile.secondary.enabled, profile.secondary.resourceMode = true, "AUTO"
ns.RefreshAddon()
eq(#bars("fill"), 1, "50 fragments use one bar")
eq(bars("fill")[1].high, 50, "fragment bar range")
eq(bars("fill")[1].value, 20, "fragment bar value")
state.class, state.spec, state.stagger = "MONK", 268, 500000
profile.secondary.graphics.flashFull = true
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
eq(bars("fill")[1].high, state.healthMax, "stagger is measured against health")
eq(bars("fill")[1].value, 500000, "stagger bar value")
eq(state.flashGroup.playing, false, "stagger has no full state")

-- Layout math: centered, arc bends around the player.
local line = G.ComputeLayout({ style = "BLOCKS", size = 24, spacing = 5 }, 5)
eq(line.points[3].x, 0, "row is centered")
eq(line.points[1].x, -line.points[5].x, "row is symmetric")
local arc = G.ComputeLayout({ style = "ARC", size = 24, spacing = 5, arcRadius = 130 }, 5)
assert(arc.points[1].y > arc.points[3].y, "arc ends sit higher than its middle")
local function turned(style, rotation)
  return G.ComputeLayout({ style = style, size = 24, spacing = 5, rotation = rotation }, 5)
end
local down, back, up = turned("BLOCKS", 90), turned("BLOCKS", 180), turned("BLOCKS", 270)
assert(down.points[1].y > down.points[5].y, "90 fills top to bottom")
assert(back.points[1].x > back.points[5].x, "180 fills right to left")
assert(up.points[1].y < up.points[5].y, "270 fills bottom to top")
eq(down.width, line.height, "turned blocks swap width and height")
eq(down.extentHeight, line.extentWidth, "turned rows swap their extent")
assert(turned("ARC", 90).points[3].x < turned("ARC", 90).points[1].x, "90 arc curves around the left side")
eq(turned("ORBS", "junk").points[1].y, 0, "unknown rotation is ignored")
-- Every texture the renderer can ask for ships with the addon.
state.class, state.spec, state.token = "ROGUE", 259, "ENERGY"
profile = ns.DB:GetActiveProfile()
emit("PLAYER_SPECIALIZATION_CHANGED", "player")
ns.DB:InvalidateActiveProfile(); ns.RefreshAddon()
profile = ns.DB:GetActiveProfile()
for _, entry in ipairs(G.STYLE_ENTRIES) do
  for _, rotation in ipairs({ 0, 90, 180, 270 }) do
    if entry.key ~= "TEXT" then
      local graphics = profile.secondary.graphics
      graphics.style, graphics.rotation, graphics.flashFull = entry.key, rotation, true
      ns.RefreshAddon()
      eq(#bars("fill"), 5, entry.key .. " rotated " .. rotation)
      for _, field in ipairs({ "fill", "flash" }) do
        local name = bars(field)[1].barTexture:match("Media\\(.+)$")
        assert(io.open("Media/" .. name, "rb"), "missing texture " .. name):close()
        local art = io.open("Media/" .. name:gsub("Fill", "Frame"), "rb")
        assert(art or name:find("Block"), "missing frame for " .. name)
        if art then art:close() end
      end
    end
  end
end

print("PASS: runtime routing, idle work, burst coalescing, presentation, profiles/imports, overrides, and resource fallback")
