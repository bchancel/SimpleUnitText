local _, ns = ...

ns.Addon = ns.Addon or {}
local Addon = ns.Addon
local Formats = ns.Formats
local Layout = ns.Layout
local ElementFrames = ns.ElementFrames
local Graphics = ns.SecondaryGraphics

local resourceEntries = {
  { key = "AUTO", label = "Auto Detect" },
  { key = "COMBO_POINTS", label = "Combo Points" },
  { key = "HOLY_POWER", label = "Holy Power" },
  { key = "CHI", label = "Chi" },
  { key = "SOUL_FRAGMENTS", label = "Soul Fragments" },
  { key = "SOUL_SHARDS", label = "Soul Shards" },
  { key = "ARCANE_CHARGES", label = "Arcane Charges" },
  { key = "ESSENCE", label = "Essence" },
  { key = "STAGGER", label = "Stagger" },
}

local resourceDefinitions = {
  COMBO_POINTS = {
    label = "Combo Points",
    enumKey = "ComboPoints",
    powerToken = "COMBO_POINTS",
    defaultMax = 5,
    allowedClasses = {
      ROGUE = true,
      DRUID = true,
    },
  },
  HOLY_POWER = {
    label = "Holy Power",
    enumKey = "HolyPower",
    powerToken = "HOLY_POWER",
    defaultMax = 5,
    allowedClasses = {
      PALADIN = true,
    },
  },
  CHI = {
    label = "Chi",
    enumKey = "Chi",
    powerToken = "CHI",
    defaultMax = 6,
    allowedClasses = {
      MONK = true,
    },
    allowedSpecIDs = {
      [269] = true,
    },
  },
  SOUL_FRAGMENTS = {
    label = "Soul Fragments",
    powerToken = "SOUL_FRAGMENTS",
    defaultMax = 6,
    allowedClasses = {
      DEMONHUNTER = true,
    },
    allowedSpecIDs = {
      [581] = true,
      [1480] = true,
    },
    useLiveAutoMax = true,
    -- No reliable event coverage: refreshed by a scoped 0.25 s ticker.
    needsTicker = true,
  },
  SOUL_SHARDS = {
    label = "Soul Shards",
    enumKey = "SoulShards",
    powerToken = "SOUL_SHARDS",
    defaultMax = 5,
    allowedClasses = {
      WARLOCK = true,
    },
  },
  ARCANE_CHARGES = {
    label = "Arcane Charges",
    enumKey = "ArcaneCharges",
    powerToken = "ARCANE_CHARGES",
    defaultMax = 4,
    allowedClasses = {
      MAGE = true,
    },
    allowedSpecIDs = {
      [62] = true,
    },
  },
  ESSENCE = {
    label = "Essence",
    enumKey = "Essence",
    powerToken = "ESSENCE",
    defaultMax = 5,
    allowedClasses = {
      EVOKER = true,
    },
  },
  STAGGER = {
    label = "Stagger",
    powerToken = "STAGGER",
    -- Stagger is an amount of damage, not a count: always shown through the
    -- number formatter (UnitStagger is Quantity-tagged), never scaled and
    -- without a "/ max" suffix (there is no matching max value).
    amount = true,
    allowedClasses = {
      MONK = true,
    },
    allowedSpecIDs = {
      [268] = true,
    },
    -- Stagger changes every tick without a unit event; scoped ticker.
    needsTicker = true,
    fallbackColor = { 0.52, 1.00, 0.52 },
  },
}

ns.secondaryResourceEntries = resourceEntries
ns.secondaryResourceDefinitions = resourceDefinitions

local frames = ElementFrames.frames
local holder = ElementFrames.holder
local pHP = frames.playerHealth.fs
local pPow = frames.playerPower.fs
local pAbsorb = frames.playerAbsorb.fs
local tName = frames.targetName.fs
local tHP = frames.targetHealth.fs
local tPow = frames.targetPower.fs
local secondaryFrame = frames.secondary
local secondaryLabel = secondaryFrame.label
local secondaryValue = secondaryFrame.value

Addon.frames = frames
Addon.holder = holder
Addon.secondaryFrame = secondaryFrame

local compiledState = {
  playerHpCurve = nil,
  playerPowerCurve = nil,
  playerPowerOverrideCurves = {},
  playerPowerSpecOverrideCurves = {},
  targetHpCurve = nil,
  targetPowerCurve = nil,
  classColorCurve = nil,
  reactionColorCurve = nil,
  powerTypeColorCurve = nil,
  secondaryValueCurve = nil,
  secondaryRatioCurve = nil,
  secondaryColorCurve = nil,
  secondaryColorOverrideCurves = {},
  secondaryColorSpecOverrideCurves = {},
  -- Per element: settings-time choices (preset, format string, formatter,
  -- curves) plus plain booleans; never resource values.
  elements = {},
}
Addon.compiledState = compiledState

local DEFAULT_SECONDARY_MAX_VALUE = 5

-- Color sinks for the SafeSet* helpers: the secondary color goes to the
-- number and, unless the graphics have their own fill colors, to the points.
local secondaryColorTarget = {}
function secondaryColorTarget:SetTextColor(r, g, b, a)
  secondaryValue:SetTextColor(r, g, b, a)
  local graphics = compiledState.secondaryGraphics
  if graphics and graphics.fillColorMode == "BASE" then
    Graphics.SetFillColor(r, g, b, a)
  end
end
local graphicsColorTarget = {}
function graphicsColorTarget:SetTextColor(r, g, b, a)
  Graphics.SetFillColor(r, g, b, a)
end

local function ApplyTextStyle(fontString, style)
  if not fontString or type(style) ~= "table" then
    return
  end

  ns.Fonts.ApplyStyle(fontString, style, compiledState.profile.hud)
end

-- SetFormattedText accepts Secret arguments (AllowedWhenTainted); the values
-- are never inspected here.
local function SetFormatted(fontString, formatText, ...)
  if pcall(fontString.SetFormattedText, fontString, formatText, ...) then
    return true
  end
  fontString:SetText("")
  return false
end

local function IsConfigWindowOpen()
  local configWindow = ns.ui and ns.ui.ConfigWindow
  return configWindow ~= nil and configWindow.IsOpen ~= nil and configWindow:IsOpen() == true
end

local function GetScaleTo100()
  return CurveConstants and CurveConstants.ScaleTo100 or nil
end

local function GetPlayerSpecializationID()
  if not GetSpecialization or not GetSpecializationInfo then
    return nil
  end

  local specializationIndex = GetSpecialization()
  if not specializationIndex then
    return nil
  end

  return GetSpecializationInfo(specializationIndex)
end

local function GetSpecKey(specID)
  if specID == nil then
    return nil
  end

  return tostring(specID)
end

local function GetClassRGB(unit)
  local _, classToken = UnitClass(unit)
  local classColor = classToken and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken]
  if classColor then
    return classColor.r, classColor.g, classColor.b
  end
  return 1, 1, 1
end

local function ExtractColorChannels(color)
  if type(color) ~= "table" then
    return nil
  end

  if type(color.GetRGBA) == "function" then
    local ok, r, g, b, a = pcall(color.GetRGBA, color)
    if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
      return r, g, b, a
    end
  end

  if type(color.GetRGB) == "function" then
    local ok, r, g, b = pcall(color.GetRGB, color)
    if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
      return r, g, b, 1
    end
  end

  if type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
    return color.r, color.g, color.b, color.a
  end

  for _, nestedColor in pairs(color) do
    local r, g, b, a = ExtractColorChannels(nestedColor)
    if r and g and b then
      return r, g, b, a
    end
  end

  return nil
end

local function GetPowerRGBForToken(powerToken, fallbackR, fallbackG, fallbackB)
  local color = powerToken and PowerBarColor and PowerBarColor[powerToken]
  if color then
    local r, g, b = ExtractColorChannels(color)
    if r and g and b then
      return r, g, b
    end
  end
  if fallbackR ~= nil and fallbackG ~= nil and fallbackB ~= nil then
    return fallbackR, fallbackG, fallbackB
  end
  return 0.12, 0.62, 1.00
end

local function GetPowerRGBForUnit(unit)
  local ok, _, powerToken, r, g, b = pcall(UnitPowerType, unit)
  if ok then
    return GetPowerRGBForToken(powerToken, r, g, b)
  end
  return 0.12, 0.62, 1.00
end

local function BuildClassColorCurve()
  if not (GetNumClasses and GetClassInfo and RAID_CLASS_COLORS) then
    return nil
  end

  local points = {}
  for classIndex = 1, GetNumClasses() do
    local _, classToken, classID = GetClassInfo(classIndex)
    local color = classToken and RAID_CLASS_COLORS[classToken]
    if classID and color then
      points[#points + 1] = { value = classID, color = color }
    end
  end

  return ns.Curves.BuildDiscreteColorCurve(points)
end

local function BuildReactionColorCurve()
  local points = {}
  for reaction = 1, 8 do
    local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
    if color then
      points[#points + 1] = { value = reaction, color = color }
    end
  end

  return ns.Curves.BuildDiscreteColorCurve(points)
end

local function BuildPowerTypeColorCurve()
  local points = {}
  for powerType, color in pairs(PowerBarColor or {}) do
    if type(powerType) == "number" and type(color) == "table"
      and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number"
    then
      points[#points + 1] = { value = powerType, color = color }
    end
  end

  return ns.Curves.BuildDiscreteColorCurve(points)
end

local function GetSoulFragmentsVengeanceValue()
  if not (C_Spell and C_Spell.GetSpellCastCount) then
    return nil, nil
  end

  return C_Spell.GetSpellCastCount(228477) or 0, 6
end

local function GetSoulFragmentsDevourerValue()
  if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
    return nil, nil
  end

  local auraData = C_UnitAuras.GetPlayerAuraBySpellID(1225789) or C_UnitAuras.GetPlayerAuraBySpellID(1227702)
  local current = auraData and auraData.applications or 0
  local hasSoulGlutton = C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(1247534)
  local max = hasSoulGlutton and 35 or 50
  return current, max
end

local function GetSecondaryResourceValue(resourceDefinition)
  if not resourceDefinition then
    return nil, nil
  end

  if resourceDefinition.powerToken ~= "SOUL_FRAGMENTS" then
    return nil, nil
  end

  if compiledState.secondaryReader then
    return compiledState.secondaryReader()
  end

  return nil, nil
end

local function EvaluateDiscreteCurveValue(curve, current)
  if not (curve and curve.Evaluate and current ~= nil) then
    return nil
  end

  local ok, value = pcall(curve.Evaluate, curve, current)
  if ok then
    return value
  end

  return nil
end

local function SafeSetColorFromCurrentMax(fontString, colorCurve, ratioCurve, current)
  if not (colorCurve and colorCurve.Evaluate and ratioCurve and ratioCurve.Evaluate and current ~= nil) then
    return false
  end

  local ok, color = pcall(function()
    local ratio = ratioCurve.Evaluate(ratioCurve, current)
    return colorCurve.Evaluate(colorCurve, ratio)
  end)
  if not ok or not color or not color.GetRGBA then
    return false
  end

  local r, g, b, a = color:GetRGBA()
  ns.SafeSetTextColor(fontString, r, g, b, a)
  return true
end

local function SafeSetColorFromCurveValue(fontString, curve, value)
  if not (curve and curve.Evaluate) then
    return false
  end

  local ok, color = pcall(curve.Evaluate, curve, value)
  if not ok or not color or not color.GetRGBA then
    return false
  end

  local r, g, b, a = color:GetRGBA()
  return ns.SafeSetTextColor(fontString, r, g, b, a)
end

local function SetTargetHPFallbackColor(fontString)
  if UnitIsPlayer("target") then
    local _, _, classID = UnitClass("target")
    if not SafeSetColorFromCurveValue(fontString, compiledState.classColorCurve, classID) then
      ns.SafeSetTextColor(fontString, 1, 1, 1, 1)
    end
    return
  end

  local reaction = UnitReaction("target", "player")
  if not SafeSetColorFromCurveValue(fontString, compiledState.reactionColorCurve, reaction) then
    ns.SafeSetTextColor(fontString, 1, 0, 0, 1)
  end
end

local function SetTargetPowerFallbackColor(fontString)
  local ok, powerType, _, r, g, b = pcall(UnitPowerType, "target")
  if ok and SafeSetColorFromCurveValue(fontString, compiledState.powerTypeColorCurve, powerType) then
    return
  end

  if ok and ns.SafeSetTextColor(fontString, r, g, b, 1) then
    return
  end

  ns.SafeSetTextColor(fontString, 0.12, 0.62, 1.00, 1)
end

local function GetActiveSpecOverride(overridesByToken, token, specID)
  if type(overridesByToken) ~= "table" or type(token) ~= "string" then
    return nil
  end

  local overridesBySpec = overridesByToken[token]
  if type(overridesBySpec) ~= "table" then
    return nil
  end

  local specKey = GetSpecKey(specID)
  if not specKey then
    return nil
  end

  local override = overridesBySpec[specKey] or overridesBySpec[specID]
  if type(override) == "table" and override.enabled == true then
    return override
  end

  return nil
end

local function GetCompiledSpecCurve(curvesByToken, token, specID)
  if type(curvesByToken) ~= "table" or type(token) ~= "string" then
    return nil
  end

  local overridesBySpec = curvesByToken[token]
  if type(overridesBySpec) ~= "table" then
    return nil
  end

  local specKey = GetSpecKey(specID)
  if not specKey then
    return nil
  end

  return overridesBySpec[specKey] or overridesBySpec[specID]
end

local function GetActivePlayerPowerOverride(profile, powerToken)
  if type(profile) ~= "table" or type(profile.player) ~= "table" then
    return nil
  end

  local specOverride = GetActiveSpecOverride(profile.player.powerSpecOverrides, powerToken, GetPlayerSpecializationID())
  if specOverride then
    return specOverride
  end

  local overrides = profile.player.powerOverrides
  if type(overrides) ~= "table" or type(powerToken) ~= "string" then
    return nil
  end

  local override = overrides[powerToken]
  if type(override) == "table" and override.enabled == true then
    return override
  end

  return nil
end

local function GetPlayerPowerPresentation(profile, powerToken)
  local player = profile.player or {}
  local specID = GetPlayerSpecializationID()
  local override = GetActivePlayerPowerOverride(profile, powerToken)
  if override then
    return (
      override.textStyle or player.powerText
    ), (
      override.colorMode or player.powerColorMode or "POWER"
    ), (
      override.fixedColor or player.powerFixedColor
    ), (
      GetCompiledSpecCurve(compiledState.playerPowerSpecOverrideCurves, powerToken, specID)
        or compiledState.playerPowerOverrideCurves[powerToken]
        or compiledState.playerPowerCurve
    )
  end

  return (
    player.powerText
  ), (
    player.powerColorMode or "POWER"
  ), (
    player.powerFixedColor
  ), (
    compiledState.playerPowerCurve
  )
end

local function GetActiveSecondaryColorOverride(profile, resourceMode)
  if type(profile) ~= "table" or type(profile.secondary) ~= "table" then
    return nil
  end

  local bySpec = profile.secondary.colorSpecOverrides
  local specID = GetPlayerSpecializationID()
  local specOverride = GetActiveSpecOverride(bySpec, resourceMode, specID)
  if specOverride then
    return specOverride, specID
  end
  if resourceMode == "COMBO_POINTS" then
    local _, class = UnitClass("player")
    local classOverride = GetActiveSpecOverride(bySpec, resourceMode, class)
    if classOverride then
      return classOverride, class
    end
  end

  local overrides = profile.secondary.colorOverrides
  if type(overrides) ~= "table" or type(resourceMode) ~= "string" then
    return nil
  end

  local override = overrides[resourceMode]
  if type(override) == "table" and override.enabled == true then
    return override
  end

  return nil
end

local function GetSecondaryColorPresentation(profile, resourceMode)
  local secondary = profile.secondary or {}
  local override, overrideKey = GetActiveSecondaryColorOverride(profile, resourceMode)
  compiledState.secondaryColors = override or secondary
  if override then
    return (
      override.colorMode or secondary.colorMode or "POWER"
    ), (
      override.fixedColor or secondary.fixedColor
    ), (
      GetCompiledSpecCurve(compiledState.secondaryColorSpecOverrideCurves, resourceMode, overrideKey)
        or compiledState.secondaryColorOverrideCurves[resourceMode]
        or compiledState.secondaryColorCurve
    )
  end

  return (
    secondary.colorMode or "POWER"
  ), (
    secondary.fixedColor
  ), (
    compiledState.secondaryColorCurve
  )
end

local function SafeSetColorFromCurve(fontString, curve, evaluator, ...)
  if not curve or not evaluator then
    return false
  end

  local ok, color = pcall(evaluator, ...)
  if not ok or not color or not color.GetRGBA then
    return false
  end

  local r, g, b, a = color:GetRGBA()
  ns.SafeSetTextColor(fontString, r, g, b, a)
  return true
end

--------------------------------------------------------------------------------
-- Value renderers. One function per preset, chosen at settings time; each
-- hands the (possibly Secret) values straight to Blizzard's formatter and
-- FontString setters.
--------------------------------------------------------------------------------

local function HealthPercent(unit)
  local scaleTo100 = GetScaleTo100()
  if scaleTo100 then
    return UnitHealthPercent(unit, false, scaleTo100)
  end
  return UnitHealthPercent(unit, false)
end

local function PowerPercent(unit, powerType)
  local scaleTo100 = GetScaleTo100()
  if scaleTo100 then
    return UnitPowerPercent(unit, powerType, false, scaleTo100)
  end
  return UnitPowerPercent(unit, powerType, false)
end

local function Formatted(el, value)
  local formatter = el.formatter
  if formatter then
    return formatter:FormatNumber(value)
  end
  return value
end

local healthRenderers = {}

function healthRenderers.PERCENT(fs, el, unit)
  fs:SetFormattedText(el.fmt, HealthPercent(unit))
end
healthRenderers.PERCENT_SIGN = healthRenderers.PERCENT

function healthRenderers.CURRENT(fs, el, unit)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitHealth(unit, false)))
end

function healthRenderers.CURRENT_MAX(fs, el, unit)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitHealth(unit, false)), Formatted(el, UnitHealthMax(unit)))
end

function healthRenderers.PERCENT_CURRENT(fs, el, unit)
  fs:SetFormattedText(el.fmt, HealthPercent(unit), Formatted(el, UnitHealth(unit, false)))
end

function healthRenderers.MISSING(fs, el, unit)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitHealthMissing(unit, false)))
end

function healthRenderers.CURRENT_FULL(fs, el, unit)
  fs:SetFormattedText(el.fmt, UnitHealth(unit, false))
end

local powerRenderers = {}

-- Pre-preset behavior: percent for mana and for every non-player unit, the
-- raw value for other player power types.
function powerRenderers.AUTO(fs, el, unit, powerType, powerToken)
  if UnitPowerPercent and (unit ~= "player" or powerToken == "MANA") then
    fs:SetFormattedText("%.0f", PowerPercent(unit, powerType))
    return
  end
  fs:SetFormattedText("%.0f", UnitPower(unit, powerType, false))
end

function powerRenderers.PERCENT(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, PowerPercent(unit, powerType))
end
powerRenderers.PERCENT_SIGN = powerRenderers.PERCENT

function powerRenderers.CURRENT(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitPower(unit, powerType, false)))
end

function powerRenderers.CURRENT_MAX(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitPower(unit, powerType, false)), Formatted(el, UnitPowerMax(unit, powerType, false)))
end

function powerRenderers.PERCENT_CURRENT(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, PowerPercent(unit, powerType), Formatted(el, UnitPower(unit, powerType, false)))
end

function powerRenderers.MISSING(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, Formatted(el, UnitPowerMissing(unit, powerType, false)))
end

function powerRenderers.CURRENT_FULL(fs, el, unit, powerType)
  fs:SetFormattedText(el.fmt, UnitPower(unit, powerType, false))
end

-- Fade lane: the alpha decision happens inside a Blizzard curve evaluated on
-- the percentage; FontString:SetAlpha accepts the Secret result.
local function ApplyHealthAlpha(fs, unit, curve)
  fs:SetAlpha(UnitHealthPercent(unit, false, curve))
end

local function ApplyPowerAlpha(fs, unit, curve, powerType)
  fs:SetAlpha(UnitPowerPercent(unit, powerType, false, curve))
end

-- Compiles an element's preset into renderer, format string and formatter.
local function CompileValueElement(el, kind, preset)
  local renderers = kind == "health" and healthRenderers or powerRenderers
  if not Formats.IsPresetSupported(kind, preset) or not renderers[preset] then
    preset = (el.key == "playerPower") and "AUTO" or "PERCENT"
  end
  el.preset = preset
  el.renderer = renderers[preset]
  el.formatter = nil
  el.alphaCurve = nil

  if preset == "CURRENT" or preset == "CURRENT_MAX" or preset == "PERCENT_CURRENT" then
    el.formatter = Formats.GetFormatter("short")
  elseif preset == "MISSING" then
    local formatter, emptiesAtZero, includesPrefix = Formats.GetFormatter("missing")
    el.formatter = formatter
    if formatter and not includesPrefix then
      el.fmt = "-%s"
    end
    if not emptiesAtZero then
      -- The formatter cannot blank a zero; hide the text at 100% through
      -- the alpha curve instead of comparing the value in Lua.
      el.alphaCurve = ns.Curves.GetFullHideAlphaCurve()
    end
  end
  if el.fmt == nil then
    el.fmt = Formats.GetFormatString(preset, el.formatter ~= nil)
  end
  if el.fadeAtFull and kind == "health" then
    el.alphaCurve = ns.Curves.GetFullHideAlphaCurve()
  end
end

local function CompileElements(profile, editing)
  local elements = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    local settings = Layout.GetAnchor(profile, definition.key) or {}
    local previous = compiledState.elements[definition.key]
    local el = {
      key = definition.key,
      enabled = Layout.IsEnabled(profile, definition.key),
      -- Status flag survives recompiles so the status color is restored.
      statusShown = previous and previous.statusShown or false,
      fadeAtFull = settings.fadeAtFull == true,
    }
    if definition.kind == "health" or definition.kind == "power" then
      CompileValueElement(el, definition.kind, Formats.NormalizePreset(definition.presetList, settings.format))
    elseif definition.kind == "absorb" then
      local preset = Formats.NormalizePreset("absorb", settings.format)
      el.preset = preset
      el.showHealAbsorb = settings.showHealAbsorb == true
      local stringUtil = C_StringUtil
      el.canTruncate = stringUtil ~= nil and type(stringUtil.TruncateWhenZero) == "function" and type(stringUtil.WrapString) == "function"
      if preset == "SHORT" then
        local formatter, emptiesAtZero, includesPrefix = Formats.GetFormatter("absorb")
        if formatter and emptiesAtZero and includesPrefix then
          el.shieldFormatter = formatter
          local healFormatter, healEmpty, healPrefix = Formats.GetFormatter("healAbsorb")
          if healFormatter and healEmpty and healPrefix then
            el.healFormatter = healFormatter
          end
        end
      end
      if not el.canTruncate then
        -- Without TruncateWhenZero the fallback must use rule formatters for
        -- both parts or none.
        if not (el.shieldFormatter and el.healFormatter) then
          el.shieldFormatter, el.healFormatter = nil, nil
        end
      end
      local healColor = profile.player.healAbsorbColor or {}
      el.fmt = "%s  " .. Formats.ColorCode(healColor.r, healColor.g, healColor.b) .. "%s|r"
    elseif definition.kind == "name" then
      el.nameOptions = {
        showLevel = settings.showLevel ~= false,
        showClassification = settings.showClassification ~= false,
      }
    end
    if not el.alphaCurve and definition.kind ~= "secondary" then
      frames[definition.key].fs:SetAlpha(1)
    end
    elements[definition.key] = el
  end
  compiledState.elements = elements
  compiledState.editing = editing
end

local function SetStatusColor(fs)
  local color = compiledState.statusColor or {}
  ns.SafeSetTextColor(fs, color.r or 0.62, color.g or 0.62, color.b or 0.62, color.a == nil and 1 or color.a)
end

-- Dead / ghost / offline replace the health number when enabled. The unit
-- state APIs are not Secret, so this is ordinary branching.
local function ShowStatusIfNeeded(fs, el, unit, refreshColor)
  if not compiledState.statusEnabled then
    return false, refreshColor
  end
  local status = Formats.GetUnitStatus(unit)
  if status then
    fs:SetText(Formats.STATUS_LABELS[status])
    if refreshColor or not el.statusShown then
      SetStatusColor(fs)
      fs:SetAlpha(1)
    end
    el.statusShown = true
    return true, refreshColor
  end
  if el.statusShown then
    el.statusShown = false
    refreshColor = true
  end
  return false, refreshColor
end

local function ApplyFixedColor(fs, color)
  color = color or {}
  ns.SafeSetTextColor(fs, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
end

--------------------------------------------------------------------------------
-- Secondary resource
--------------------------------------------------------------------------------

function Addon:ResolveAutoResource()
  local playerClass = select(2, UnitClass("player"))
  local specID = GetPlayerSpecializationID()
  if playerClass == "ROGUE" or playerClass == "DRUID" then
    return "COMBO_POINTS"
  elseif playerClass == "PALADIN" then
    return "HOLY_POWER"
  elseif playerClass == "MONK" then
    if specID == 269 then
      return "CHI"
    elseif specID == 268 then
      return "STAGGER"
    end
  elseif playerClass == "DEMONHUNTER" then
    if specID == 581 or specID == 1480 then
      return "SOUL_FRAGMENTS"
    end
  elseif playerClass == "WARLOCK" then
    return "SOUL_SHARDS"
  elseif playerClass == "MAGE" then
    if specID == 62 then
      return "ARCANE_CHARGES"
    end
  elseif playerClass == "EVOKER" then
    return "ESSENCE"
  end
  return nil
end

local function ResolveSecondaryResource(profile)
  local mode = profile.secondary.resourceMode or "AUTO"
  if mode == "AUTO" then
    mode = Addon:ResolveAutoResource()
  end
  if not mode then
    return nil
  end
  return resourceDefinitions[mode], mode
end

local function IsSecondaryResourceSpecAllowed(resourceDefinition)
  local allowedSpecIDs = resourceDefinition and resourceDefinition.allowedSpecIDs
  if not allowedSpecIDs then
    return true
  end

  local specID = GetPlayerSpecializationID()
  if not specID then
    return false
  end

  return allowedSpecIDs[specID] == true
end

local function GetSecondaryDisplayMax(profile, resourceDefinition)
  local configuredMax = tonumber(profile.secondary.maxValue)
  if profile.secondary.resourceMode == "AUTO" and resourceDefinition then
    if resourceDefinition.useLiveAutoMax == true then
      local _, liveMax = GetSecondaryResourceValue(resourceDefinition)
      if liveMax and liveMax > 0 then
        return liveMax
      end
    end

    if configuredMax == nil or configuredMax == DEFAULT_SECONDARY_MAX_VALUE or configuredMax == tonumber(resourceDefinition.defaultMax) then
      return tonumber(resourceDefinition.defaultMax) or DEFAULT_SECONDARY_MAX_VALUE
    end
  end

  return configuredMax or tonumber(resourceDefinition and resourceDefinition.defaultMax) or DEFAULT_SECONDARY_MAX_VALUE
end

local function IsSecondaryResourceRelevant(profile, resourceDefinition, mode)
  if not resourceDefinition then
    return false
  end

  if profile.secondary.hideWhenInactive ~= true then
    return true
  end

  local playerClass = select(2, UnitClass("player"))
  local allowedClasses = resourceDefinition.allowedClasses
  if allowedClasses and not allowedClasses[playerClass] then
    return false
  end

  if not IsSecondaryResourceSpecAllowed(resourceDefinition) then
    return false
  end

  if mode == "COMBO_POINTS" and playerClass == "DRUID" then
    local _, powerToken = UnitPowerType("player")
    if powerToken == "ENERGY" then return true end
    if profile.secondary.showUnspentComboPoints and UnitPowerPercent
      and Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
      local curve = ns.Curves.GetUnspentComboAlphaCurve()
      return curve ~= nil, curve
    end
    return false
  end

  return true
end

local function ShouldShowSecondary(profile)
  if not (profile.visibility.showSecondary and profile.secondary.enabled) then
    return false, nil, nil
  end

  local resourceDefinition, mode = ResolveSecondaryResource(profile)
  if not resourceDefinition then
    return false, nil, nil
  end

  local relevant, alphaCurve = IsSecondaryResourceRelevant(profile, resourceDefinition, mode)
  return relevant, resourceDefinition, mode, alphaCurve
end

local function GetSecondaryFallbackRGB(resourceDefinition)
  local fallback = resourceDefinition and resourceDefinition.fallbackColor
  if fallback then
    return fallback[1], fallback[2], fallback[3]
  end
  return GetPowerRGBForToken(resourceDefinition and resourceDefinition.powerToken)
end

local function RenderStagger()
  local formatter = compiledState.staggerFormatter
  if formatter then
    secondaryValue:SetText(formatter:FormatNumber(UnitStagger("player")))
  else
    secondaryValue:SetFormattedText("%.0f", UnitStagger("player"))
  end
end

-- The real maximum of a point resource, or nil when it may not be read. The
-- player's own maximum is public (SecretWhenUnitPowerMaxRestricted only covers
-- units that are not player-controlled); this still checks before using it as
-- an ordinary number. Runs at settings time and on UNIT_MAXPOWER only.
local function ReadPublicPowerMax(powerType)
  if not (powerType and UnitPowerMax) then
    return nil
  end
  if C_Secrets and C_Secrets.ShouldUnitPowerMaxBeSecret and C_Secrets.ShouldUnitPowerMaxBeSecret("player", powerType) then
    return nil
  end
  local value = UnitPowerMax("player", powerType, false)
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, value)
    if not ok or secret then
      return nil
    end
  end
  return type(value) == "number" and value > 0 and value or nil
end

local function GetGraphicsMax(resourceDefinition)
  local max
  if resourceDefinition.powerToken == "SOUL_FRAGMENTS" then
    local _
    _, max = GetSecondaryResourceValue(resourceDefinition)
  else
    max = ReadPublicPowerMax(Enum and Enum.PowerType and Enum.PowerType[resourceDefinition.enumKey])
  end
  return max or resourceDefinition.defaultMax or DEFAULT_SECONDARY_MAX_VALUE
end

-- Options only. Never use the live point count to build the editor scale.
function Addon:GetComboPointMax()
  return ReadPublicPowerMax(Enum and Enum.PowerType and Enum.PowerType.ComboPoints)
end

-- Builds the graphics for the active resource and arranges label, number and
-- graphics as one centered column. Text only keeps the original layout.
local function LayoutSecondary(profile)
  local secondary = profile.secondary
  local resourceDefinition = compiledState.secondaryResourceDefinition
  local layoutKey, maxValue = "TEXT", nil
  if compiledState.showSecondary and resourceDefinition and Graphics.GetStyle(secondary.graphics) then
    maxValue = resourceDefinition.amount and 1 or GetGraphicsMax(resourceDefinition)
    layoutKey = resourceDefinition.powerToken .. ":" .. maxValue
  end
  -- Spell and form updates are frequent: only rebuild (and restart the flash)
  -- when the resource or its maximum changed. ApplySettings clears the key.
  if layoutKey == compiledState.secondaryLayoutKey then
    return
  end
  compiledState.secondaryLayoutKey = layoutKey

  local graphics = nil
  if maxValue then
    graphics = Graphics.Configure(secondaryFrame, secondary.graphics, {
      max = maxValue,
      colors = compiledState.secondaryColors,
      curve = compiledState.activeSecondaryColorCurve,
      amount = resourceDefinition.amount == true,
    })
  else
    Graphics.Hide()
  end
  compiledState.secondaryGraphics = graphics
  compiledState.graphicsCountCurve = graphics and graphics.fillColorMode == "COUNT"
    and Graphics.BuildCountCurve(compiledState.secondaryColors.breakpoints or secondary.graphics, graphics.max) or nil

  local width, height = ElementFrames.ComputeSize(profile, "secondary")
  secondaryLabel:ClearAllPoints()
  secondaryValue:ClearAllPoints()
  if not graphics then
    secondaryFrame:SetSize(width, height)
    if secondary.showLabel then
      secondaryLabel:SetPoint("TOP", secondaryFrame, "TOP", 0, -8)
      secondaryValue:SetPoint("TOP", secondaryLabel, "BOTTOM", 0, -4)
    else
      secondaryValue:SetPoint("CENTER", secondaryFrame, "CENTER", 0, 0)
    end
    return
  end

  local graphicsHeight = graphics.layout.extentHeight
  local top = graphicsHeight / 2
  local above = 0
  if graphics.showNumber then
    above = above + (tonumber(secondary.valueStyle.size) or 28) + 4
  end
  if secondary.showLabel then
    above = above + (tonumber(secondary.labelStyle.size) or 12) + 4
  end
  local offset = -above / 2
  Graphics.SetOffset(secondaryFrame, 0, offset)
  secondaryValue:SetPoint("BOTTOM", secondaryFrame, "CENTER", 0, offset + top + 4)
  if graphics.showNumber then
    secondaryLabel:SetPoint("BOTTOM", secondaryValue, "TOP", 0, 4)
  else
    secondaryLabel:SetPoint("BOTTOM", secondaryFrame, "CENTER", 0, offset + top + 4)
  end
  -- Grow the window so dragging and snapping use what is drawn.
  secondaryFrame:SetSize(
    math.max(width, math.ceil(graphics.layout.extentWidth) + 4),
    math.max(height, math.ceil(graphicsHeight + above) + 4)
  )
end

local function SetSecondaryValueText()
  local resourceDefinition = compiledState.secondaryResourceDefinition
  if not compiledState.showSecondary or not resourceDefinition then
    secondaryValue:SetText("")
    return
  end

  if resourceDefinition.amount then
    if not (UnitStagger and pcall(RenderStagger)) then
      secondaryValue:SetText("")
    end
    return
  end

  local formatText = compiledState.secondaryFormat
  local current = GetSecondaryResourceValue(resourceDefinition)
  if current ~= nil then
    if compiledState.secondaryActual then
      SetFormatted(secondaryValue, formatText, current)
      return
    end
    local value = EvaluateDiscreteCurveValue(compiledState.secondaryValueCurve, current)
    if value == nil then
      value = current
    end
    SetFormatted(secondaryValue, formatText, value)
    return
  end

  local powerType = Enum and Enum.PowerType and Enum.PowerType[resourceDefinition.enumKey]
  if not powerType then
    secondaryValue:SetText("")
    return
  end

  if compiledState.secondaryActual then
    if compiledState.secondaryShowMax and UnitPowerMax then
      SetFormatted(secondaryValue, "%.0f / %.0f", UnitPower("player", powerType, false), UnitPowerMax("player", powerType, false))
    else
      SetFormatted(secondaryValue, "%.0f", UnitPower("player", powerType, false))
    end
    return
  end

  local value = nil
  if UnitPowerPercent and compiledState.secondaryValueCurve then
    local ok, result = pcall(UnitPowerPercent, "player", powerType, false, compiledState.secondaryValueCurve)
    if ok then
      value = result
    end
  end

  if value == nil and UnitPower then
    local ok, result = pcall(UnitPower, "player", powerType, false)
    if ok then
      value = result
    end
  end

  if value == nil then
    secondaryValue:SetText("")
    return
  end
  SetFormatted(secondaryValue, formatText, value)
end

local function RenderStaggerGraphics()
  Graphics.SetAmount(UnitStagger("player"), UnitHealthMax("player"))
end

-- Hands the count to the point bars; the client works out which are filled.
local function SetSecondaryGraphicsValue()
  local resourceDefinition = compiledState.secondaryResourceDefinition
  if resourceDefinition.amount then
    if UnitStagger then
      pcall(RenderStaggerGraphics)
    end
    return
  end
  local current = GetSecondaryResourceValue(resourceDefinition)
  if current == nil then
    local powerType = Enum and Enum.PowerType and Enum.PowerType[resourceDefinition.enumKey]
    if not powerType then
      return
    end
    current = UnitPower("player", powerType, false)
  end
  Graphics.SetValue(current)
end

--------------------------------------------------------------------------------
-- Element updates. Each reads live resource data only when an event
-- invalidates it. Cached presentation contains settings and public metadata,
-- never resource values.
--------------------------------------------------------------------------------

local function UpdateHealthElement(key, fs, unit, section, colorCurve, refreshColor)
  local el = compiledState.elements[key]
  if not el.enabled or (unit ~= "player" and not UnitExists(unit)) then
    fs:SetText("")
    return
  end
  local showingStatus
  showingStatus, refreshColor = ShowStatusIfNeeded(fs, el, unit, refreshColor)
  if showingStatus then
    return
  end

  if not pcall(el.renderer, fs, el, unit) then
    fs:SetText("")
  end
  if el.alphaCurve then
    pcall(ApplyHealthAlpha, fs, unit, el.alphaCurve)
  end

  if section.hpColorMode == "CURVE" and colorCurve then
    SafeSetColorFromCurve(fs, colorCurve, UnitHealthPercent, unit, false, colorCurve)
  elseif refreshColor then
    if section.hpColorMode == "FIXED" then
      ApplyFixedColor(fs, section.hpFixedColor)
    elseif unit == "player" then
      ns.SafeSetTextColor(fs, GetClassRGB("player"))
    else
      SetTargetHPFallbackColor(fs)
    end
  end
end

local function RenderPowerElement(fs, el, unit)
  local powerType, powerToken = UnitPowerType(unit)
  if not pcall(el.renderer, fs, el, unit, powerType, powerToken) then
    fs:SetText("")
  end
  if el.alphaCurve then
    pcall(ApplyPowerAlpha, fs, unit, el.alphaCurve, powerType)
  end
  return powerType
end

function Addon:UpdatePlayerHealth(refreshColor)
  local profile = compiledState.profile
  UpdateHealthElement("playerHealth", pHP, "player", profile.player, compiledState.playerHpCurve, refreshColor)
end

function Addon:UpdateTargetHealth(refreshColor)
  local profile = compiledState.profile
  UpdateHealthElement("targetHealth", tHP, "target", profile.target, compiledState.targetHpCurve, refreshColor)
end

function Addon:UpdatePlayerPower(refreshColor)
  local profile = compiledState.profile
  local el = compiledState.elements.playerPower
  if not el.enabled then
    pPow:SetText("")
    return
  end
  local powerType = RenderPowerElement(pPow, el, "player")
  local mode = compiledState.playerPowerColorMode
  local curve = compiledState.activePlayerPowerCurve
  if mode == "CURVE" and curve then
    SafeSetColorFromCurve(pPow, curve, UnitPowerPercent, "player", powerType, false, curve)
  elseif refreshColor then
    if mode == "FIXED" then
      ApplyFixedColor(pPow, compiledState.playerPowerFixedColor or profile.player.powerFixedColor)
    else
      ns.SafeSetTextColor(pPow, GetPowerRGBForUnit("player"))
    end
  end
end

function Addon:UpdateTargetPower(refreshColor)
  local profile = compiledState.profile
  local el = compiledState.elements.targetPower
  if not el.enabled or not UnitExists("target") then
    tPow:SetText("")
    return
  end
  local powerType = RenderPowerElement(tPow, el, "target")
  if profile.target.powerColorMode == "CURVE" and compiledState.targetPowerCurve then
    SafeSetColorFromCurve(tPow, compiledState.targetPowerCurve, UnitPowerPercent, "target", powerType, false, compiledState.targetPowerCurve)
  elseif refreshColor then
    if profile.target.powerColorMode == "FIXED" then
      ApplyFixedColor(tPow, profile.target.powerFixedColor)
    else
      SetTargetPowerFallbackColor(tPow)
    end
  end
end

-- Shield text: the rule formatter (or TruncateWhenZero + WrapString)
-- returns "" for a zero amount, so no Lua comparison on the Secret value.
local function AbsorbText(formatter, value, prefix)
  if formatter then
    return formatter:FormatNumber(value)
  end
  return C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(value), prefix)
end

local function RenderAbsorb(fs, el)
  local shield = AbsorbText(el.shieldFormatter, UnitGetTotalAbsorbs("player"), "+")
  if el.showHealAbsorb and UnitGetTotalHealAbsorbs then
    local heal = AbsorbText(el.healFormatter, UnitGetTotalHealAbsorbs("player"), "-")
    fs:SetFormattedText(el.fmt, shield, heal)
  else
    fs:SetText(shield)
  end
end

function Addon:UpdatePlayerAbsorb(refreshColor)
  local el = compiledState.elements.playerAbsorb
  if not el.enabled or not UnitGetTotalAbsorbs then
    pAbsorb:SetText("")
    return
  end
  if el.shieldFormatter or el.canTruncate then
    if not pcall(RenderAbsorb, pAbsorb, el) then
      pAbsorb:SetText("")
    end
  else
    -- Client without the string helpers: plain redisplay.
    SetFormatted(pAbsorb, "+%.0f", UnitGetTotalAbsorbs("player"))
  end
  if refreshColor then
    ApplyFixedColor(pAbsorb, compiledState.profile.player.absorbColor)
  end
end

local function GetLevelColor(level)
  if type(GetCreatureDifficultyColor) == "function" and type(level) == "number" and level > 0 then
    local ok, color = pcall(GetCreatureDifficultyColor, level)
    if ok and type(color) == "table" then
      return color
    end
  end
  return nil
end

-- The name may be Secret in restricted content: it only ever reaches
-- SetFormattedText, and the fixed-width FontString truncates it. Level and
-- classification are public metadata baked into the format string.
function Addon:UpdateTargetName(refreshColor)
  local el = compiledState.elements.targetName
  if not el.enabled or not UnitExists("target") then
    tName:SetText("")
    return
  end
  local level = UnitLevel and UnitLevel("target") or nil
  local options = el.nameOptions
  options.levelColor = GetLevelColor(level)
  local formatText = Formats.BuildNameFormat(
    level,
    UnitClassification and UnitClassification("target") or nil,
    UnitIsBossMob and UnitIsBossMob("target") or false,
    options
  )
  SetFormatted(tName, formatText, (UnitName("target")))
  if refreshColor then
    local target = compiledState.profile.target
    if target.nameColorMode == "FIXED" then
      ApplyFixedColor(tName, target.nameFixedColor)
    else
      SetTargetHPFallbackColor(tName)
    end
  end
end

local function ApplySecondaryCurve(target, curve, resourceDefinition)
  local applied = false
  local test = compiledState.secondaryGraphics and compiledState.secondaryTest
  if test then
    applied = SafeSetColorFromCurveValue(target, curve, test.ratio)
  else
    local current = GetSecondaryResourceValue(resourceDefinition)
    if current ~= nil then
      applied = SafeSetColorFromCurrentMax(target, curve, compiledState.secondaryRatioCurve, current)
    else
      local powerType = Enum and Enum.PowerType and resourceDefinition.enumKey and Enum.PowerType[resourceDefinition.enumKey]
      if powerType then
        applied = SafeSetColorFromCurve(target, curve, UnitPowerPercent, "player", powerType, false, curve)
      end
    end
  end
  if not applied then
    ns.SafeSetTextColor(target, GetSecondaryFallbackRGB(resourceDefinition))
  end
end

-- Test counts are made up, so ordinary math is fine here.
local function ShowSecondaryTest(graphics, test)
  if compiledState.secondaryResourceDefinition.amount then
    Graphics.SetAmount(test.ratio, 1)
  else
    Graphics.SetValue(test.ratio * graphics.max)
  end
  if graphics.showNumber then
    secondaryValue:SetFormattedText("%.0f", test.ratio * graphics.max)
  else
    secondaryValue:SetText("")
  end
end

function Addon:UpdateSecondary(refreshColor)
  local profile = compiledState.profile
  if not compiledState.showSecondary then
    secondaryValue:SetText(compiledState.previewSecondary and "Secondary" or "")
    if compiledState.previewSecondary then
      if compiledState.secondaryColorMode == "FIXED" then
        ApplyFixedColor(secondaryValue, compiledState.secondaryFixedColor or profile.secondary.fixedColor)
      elseif compiledState.secondaryResourceDefinition then
        ns.SafeSetTextColor(secondaryValue, GetSecondaryFallbackRGB(compiledState.secondaryResourceDefinition))
      end
    end
    return
  end
  local graphics = compiledState.secondaryGraphics
  local test = compiledState.secondaryTest
  -- Keep power events subscribed even at zero. Never branch on the count
  -- or the resulting alpha. Placement and synthetic tests stay visible.
  local alphaCurve = compiledState.secondaryAlphaCurve
  if alphaCurve then
    if compiledState.previewSecondary or (graphics and test) then
      secondaryFrame:SetAlpha(1)
    else
      secondaryFrame:SetAlpha(UnitPowerPercent("player", Enum.PowerType.ComboPoints, false, alphaCurve).a)
    end
  end
  if graphics and test then
    ShowSecondaryTest(graphics, test)
  else
    if graphics and not graphics.showNumber then
      secondaryValue:SetText("")
    else
      SetSecondaryValueText()
    end
    if graphics then
      SetSecondaryGraphicsValue()
    end
  end

  local resourceDefinition = compiledState.secondaryResourceDefinition
  local mode = compiledState.secondaryColorMode
  local curve = compiledState.activeSecondaryColorCurve
  if mode == "CURVE" and curve and not resourceDefinition.amount then
    ApplySecondaryCurve(secondaryColorTarget, curve, resourceDefinition)
  elseif refreshColor then
    if mode == "FIXED" then
      ApplyFixedColor(secondaryColorTarget, compiledState.secondaryFixedColor or profile.secondary.fixedColor)
    else
      -- Stagger has no curve input (it is an amount); CURVE falls back here.
      ns.SafeSetTextColor(secondaryColorTarget, GetSecondaryFallbackRGB(resourceDefinition))
    end
  end
  if graphics and graphics.fillColorMode == "COUNT" then
    ApplySecondaryCurve(graphicsColorTarget, compiledState.graphicsCountCurve, resourceDefinition)
  end
end

-- The maximum changed (talents, level): rebuild the points, not the profile.
function Addon:RefreshSecondaryMax()
  local graphics = compiledState.secondaryGraphics
  if not graphics then
    return
  end
  if GetGraphicsMax(compiledState.secondaryResourceDefinition) ~= graphics.max then
    LayoutSecondary(compiledState.profile)
    self:UpdateSecondary(true)
  end
end

--------------------------------------------------------------------------------
-- Options "Test Fill": counts up and holds at full so colors and the flash can
-- be seen without a target. Session only; ends with the options window.
--------------------------------------------------------------------------------

local TEST_INTERVAL = 0.5
local TEST_HOLD_TICKS = 6
local TEST_STEPS = 5
local testTicker, testTick

local function AdvanceSecondaryTest()
  local graphics = compiledState.secondaryGraphics
  local steps = graphics and not graphics.layout.continuous and graphics.count or TEST_STEPS
  testTick = (testTick + 1) % (steps + TEST_HOLD_TICKS)
  compiledState.secondaryTest = { ratio = math.min(testTick, steps) / steps }
  Addon:UpdateSecondary(true)
  local window = ns.ui.ConfigWindow
  if window and window.RefreshSecondaryTest then window:RefreshSecondaryTest() end
end

-- Only the synthetic timer fraction and the public layout maximum cross
-- into the preview. No live resource values are read by the editor.
function Addon:GetSecondaryTestProgress(token)
  local test = compiledState.secondaryTest
  if not test then return nil end
  local definition, graphics = compiledState.secondaryResourceDefinition, compiledState.secondaryGraphics
  if graphics and definition and definition.powerToken == token then
    return test.ratio, graphics.max
  end
  return test.ratio
end

function Addon:IsSecondaryTestRunning()
  return testTicker ~= nil
end

function Addon:SetSecondaryTest(enabled)
  if testTicker then
    testTicker:Cancel()
    testTicker = nil
  end
  compiledState.secondaryTest = nil
  if enabled then
    testTick = 0
    compiledState.secondaryTest = { ratio = 0 }
    testTicker = C_Timer.NewTicker(TEST_INTERVAL, AdvanceSecondaryTest)
  end
  if compiledState.profile then
    self:UpdateSecondary(true)
  end
end

-- HUD-wide fade/hide from public state; inCombat may be passed by the
-- combat events (the flag lags behind PLAYER_REGEN_DISABLED).
function Addon:UpdateVisibility(inCombat)
  local profile = compiledState.profile
  if not profile then
    return
  end
  local alpha, hidden = ns.Visibility.Resolve(profile.visibility, ns.Visibility.ReadState(compiledState.editing, inCombat))
  holder:SetAlpha(alpha)
  holder:SetShown(not hidden)
end

-- Queued form (the event flush passes a color flag, not a combat state).
function Addon:RefreshVisibility()
  self:UpdateVisibility(nil)
end

function Addon:UpdateDisplay()
  if not compiledState.profile then
    return
  end
  self:UpdatePlayerHealth(true)
  self:UpdatePlayerPower(true)
  self:UpdatePlayerAbsorb(true)
  self:UpdateTargetName(true)
  self:UpdateTargetHealth(true)
  self:UpdateTargetPower(true)
  self:UpdateSecondary(true)
end

-- Re-resolve settings choices on spec/form/power changes without rebuilding
-- every color curve, moving frames, or normalizing the profile again.
function Addon:RefreshPresentation()
  local profile = compiledState.profile
  if not profile then
    self:ApplySettings()
    return
  end
  local specID = GetPlayerSpecializationID()
  compiledState.secondaryReader = specID == 581 and GetSoulFragmentsVengeanceValue
    or specID == 1480 and GetSoulFragmentsDevourerValue or nil

  local _, powerToken = UnitPowerType("player")
  local textStyle, colorMode, fixedColor, curve = GetPlayerPowerPresentation(profile, powerToken)
  compiledState.playerPowerColorMode = colorMode
  compiledState.playerPowerFixedColor = fixedColor
  compiledState.activePlayerPowerCurve = curve
  ApplyTextStyle(pPow, textStyle or profile.player.powerText)

  local showSecondary, resourceDefinition, resourceMode, alphaCurve = ShouldShowSecondary(profile)
  compiledState.secondaryAlphaCurve = alphaCurve
  secondaryFrame:SetAlpha(1)
  compiledState.showSecondary = showSecondary
  compiledState.secondaryResourceDefinition = resourceDefinition
  compiledState.secondaryColorMode, compiledState.secondaryFixedColor, compiledState.activeSecondaryColorCurve = GetSecondaryColorPresentation(profile, resourceMode)
  compiledState.secondaryActual = profile.secondary.valueMode == "ACTUAL"
  compiledState.secondaryShowMax = profile.secondary.showMax == true
  compiledState.secondaryFormat = "%.0f"
  compiledState.staggerFormatter = nil
  if resourceDefinition and resourceDefinition.amount then
    compiledState.staggerFormatter = Formats.GetFormatter("short")
    compiledState.secondaryValueCurve = nil
    compiledState.secondaryRatioCurve = nil
  elseif resourceDefinition then
    local displayMax = GetSecondaryDisplayMax(profile, resourceDefinition)
    if resourceDefinition.powerToken == "SOUL_FRAGMENTS" then
      compiledState.secondaryValueCurve = ns.Curves.GetAbsoluteDiscreteValueCurve(displayMax)
      compiledState.secondaryRatioCurve = ns.Curves.GetAbsoluteRatioCurve(displayMax)
    else
      compiledState.secondaryValueCurve = ns.Curves.GetDiscreteValueCurve(displayMax)
      compiledState.secondaryRatioCurve = nil
    end
    if compiledState.secondaryShowMax then
      -- displayMax is a settings/constant number, never a resource value.
      compiledState.secondaryFormat = "%.0f / " .. tostring(math.floor(tonumber(displayMax) or 0))
    end
  else
    compiledState.secondaryValueCurve = nil
    compiledState.secondaryRatioCurve = nil
  end

  LayoutSecondary(profile)
  -- Graphics always count real points, so their number does too.
  compiledState.secondaryActual = compiledState.secondaryActual or compiledState.secondaryGraphics ~= nil

  compiledState.previewSecondary = compiledState.editing == true
  secondaryLabel:SetText(showSecondary and profile.secondary.showLabel and resourceDefinition.label or "")
  ns.SafeSetTextColor(secondaryLabel, 1, 1, 1, 1)
  ns.SafeSetTextColor(secondaryValue, 1, 1, 1, 1)
  secondaryFrame:SetShown(showSecondary or (compiledState.previewSecondary and Layout.IsEnabled(profile, "secondary")))
  if ns.Events then
    ns.Events:Configure(profile, {
      showSecondary = showSecondary,
      resourceDefinition = resourceDefinition,
      statusText = compiledState.statusEnabled,
      secondaryGraphics = compiledState.secondaryGraphics ~= nil,
    })
  end
  self:UpdateDisplay()
  self:UpdateVisibility()
end

function Addon:ApplySettings()
  local profile = ns.DB:NormalizeActiveProfile()
  compiledState.profile = profile
  local hud = profile.hud
  local window = ns.ui.ConfigWindow
  local arranging = window and window.IsArranging and window:IsArranging()
  local editing = arranging or (IsConfigWindowOpen() and hud.locked ~= true)
  if self:IsSecondaryTestRunning() and (not IsConfigWindowOpen()
      or not Layout.IsEnabled(profile, "secondary") or not Graphics.GetStyle(profile.secondary.graphics)) then
    self:SetSecondaryTest(false)
  end

  compiledState.statusEnabled = hud.statusText == true
  compiledState.statusColor = hud.statusColor

  compiledState.playerHpCurve = ns.Curves.BuildColorCurve(profile.player.hpCurve)
  compiledState.playerPowerCurve = ns.Curves.BuildColorCurve(profile.player.powerCurve)
  compiledState.playerPowerOverrideCurves = {}
  compiledState.playerPowerSpecOverrideCurves = {}
  for powerToken, override in pairs(profile.player.powerOverrides or {}) do
    if type(override) == "table" then
      compiledState.playerPowerOverrideCurves[powerToken] = ns.Curves.BuildColorCurve(override.colorCurve)
    end
  end
  for powerToken, overridesBySpec in pairs(profile.player.powerSpecOverrides or {}) do
    if type(overridesBySpec) == "table" then
      compiledState.playerPowerSpecOverrideCurves[powerToken] = {}
      for specID, override in pairs(overridesBySpec) do
        if type(override) == "table" then
          compiledState.playerPowerSpecOverrideCurves[powerToken][GetSpecKey(specID) or specID] = ns.Curves.BuildColorCurve(override.colorCurve)
        end
      end
    end
  end
  compiledState.targetHpCurve = ns.Curves.BuildColorCurve(profile.target.hpCurve)
  compiledState.targetPowerCurve = ns.Curves.BuildColorCurve(profile.target.powerCurve)
  compiledState.classColorCurve = BuildClassColorCurve()
  compiledState.reactionColorCurve = BuildReactionColorCurve()
  compiledState.powerTypeColorCurve = BuildPowerTypeColorCurve()
  compiledState.secondaryColorCurve = ns.Curves.BuildColorCurve(profile.secondary.colorCurve)
  compiledState.secondaryColorOverrideCurves = {}
  compiledState.secondaryColorSpecOverrideCurves = {}
  for resourceMode, override in pairs(profile.secondary.colorOverrides or {}) do
    if type(override) == "table" then
      compiledState.secondaryColorOverrideCurves[resourceMode] = ns.Curves.BuildColorCurve(override.colorCurve)
    end
  end
  for resourceMode, overridesBySpec in pairs(profile.secondary.colorSpecOverrides or {}) do
    if type(overridesBySpec) == "table" then
      compiledState.secondaryColorSpecOverrideCurves[resourceMode] = {}
      for specID, override in pairs(overridesBySpec) do
        if type(override) == "table" then
          local specKey = GetSpecKey(specID) or specID
          compiledState.secondaryColorSpecOverrideCurves[resourceMode][specKey] = ns.Curves.BuildColorCurve(override.colorCurve)
        end
      end
    end
  end

  CompileElements(profile, editing)

  local shownByKey = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    local key = definition.key
    local enabled = compiledState.elements[key].enabled
    shownByKey[key] = enabled
    if key ~= "secondary" then
      frames[key]:SetShown(enabled)
    end
  end
  ElementFrames.ApplyLayout(profile, { editing = editing, arranging = arranging }, shownByKey)

  ApplyTextStyle(pHP, profile.player.hpText)
  ApplyTextStyle(pAbsorb, profile.player.absorbText)
  ApplyTextStyle(tName, profile.target.nameText)
  ApplyTextStyle(tHP, profile.target.hpText)
  ApplyTextStyle(tPow, profile.target.powerText)
  ApplyTextStyle(secondaryLabel, profile.secondary.labelStyle)
  ApplyTextStyle(secondaryValue, profile.secondary.valueStyle)

  secondaryLabel:SetJustifyH("CENTER")
  secondaryValue:SetJustifyH("CENTER")
  compiledState.secondaryLayoutKey = nil

  self:RefreshPresentation()
end

-- Resets every element (and the secondary window) to the default positions;
-- display options (formats, fonts, colors) are kept.
function Addon:ResetPositions()
  local profile = ns.DB:GetActiveProfile()
  local defaults = ns.DB:NewDefaultProfile()
  for _, definition in ipairs(Layout.ELEMENTS) do
    local anchor = Layout.GetAnchor(profile, definition.key)
    local defaultAnchor = Layout.GetAnchor(defaults, definition.key)
    if anchor and defaultAnchor then
      for _, field in ipairs(Layout.ANCHOR_FIELDS) do
        anchor[field] = defaultAnchor[field]
      end
    end
  end
  profile.secondary.width = defaults.secondary.width
  profile.secondary.height = defaults.secondary.height
  self:ApplySettings()
end

function Addon:DetachElement(key)
  local changed = ElementFrames.Detach(key)
  if changed then
    self:ApplySettings()
  end
  return changed
end

function Addon:ResetElementPosition(key)
  local changed = Layout.ResetAnchor(ns.DB:GetActiveProfile(), key)
  if changed then
    self:ApplySettings()
  end
  return changed
end

function Addon:OpenConfig(pageKey)
  local window = ns.ui and ns.ui.ConfigWindow
  if window and window.Open then
    window:Open(pageKey)
  end
end

SLASH_SIMPLEUNITTEXT1 = "/sut"
SLASH_SIMPLEUNITTEXT2 = "/put"
SlashCmdList.SIMPLEUNITTEXT = function(message)
  message = ns.TrimString((message or ""):lower())

  if message == "reset" then
    Addon:ResetPositions()
    print(ns.title .. ": positions reset.")
    return
  end

  if message == "export" then
    Addon:OpenConfig("import_export")
    return
  end

  if message == "layout" then
    Addon:OpenConfig("layout")
    return
  end

  if message == "features" then
    for _, line in ipairs(ns.Features.Describe()) do
      print(ns.title .. ": " .. line)
    end
    return
  end

  if message == "rebrand" then
    ns.Rebrand:Show() -- see the one-time popup again
    return
  end

  if message == "" or message == "config" or message == "options" or message == "import" then
    Addon:OpenConfig(message == "import" and "import_export" or nil)
    return
  end

  print(ns.title .. ": /put | /put layout | /put export | /put reset | /put features (/sut works too)")
end

function SimpleUnitText_ApplySettings()
  Addon:ApplySettings()
end

ns.RefreshAddon = function()
  Addon:ApplySettings()
end
