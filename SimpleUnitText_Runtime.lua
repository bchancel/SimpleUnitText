local _, ns = ...

ns.Addon = ns.Addon or {}
local Addon = ns.Addon

local resourceEntries = {
  { key = "AUTO", label = "Auto Detect" },
  { key = "COMBO_POINTS", label = "Combo Points" },
  { key = "HOLY_POWER", label = "Holy Power" },
  { key = "CHI", label = "Chi" },
  { key = "SOUL_FRAGMENTS", label = "Soul Fragments" },
  { key = "SOUL_SHARDS", label = "Soul Shards" },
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
}

ns.secondaryResourceEntries = resourceEntries

local parent = CreateFrame("Frame", "SimpleUnitTextFrame", UIParent)
parent:SetClampedToScreen(false)
parent:SetMovable(true)

local secondaryFrame = CreateFrame("Frame", "SimpleUnitTextSecondaryFrame", UIParent)
secondaryFrame:SetClampedToScreen(false)
secondaryFrame:SetMovable(true)

local playerBlock = CreateFrame("Frame", nil, parent)
local targetBlock = CreateFrame("Frame", nil, parent)
playerBlock:EnableMouse(false)
targetBlock:EnableMouse(false)

parent.bg = parent:CreateTexture(nil, "BACKGROUND")
parent.bg:SetAllPoints(true)
parent.bg:SetColorTexture(0, 0, 0, 0)

secondaryFrame.bg = secondaryFrame:CreateTexture(nil, "BACKGROUND")
secondaryFrame.bg:SetAllPoints(true)
secondaryFrame.bg:SetColorTexture(0, 0, 0, 0)

local function CreatePlacementOutline(frame, labelText)
  local outline = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  outline:SetAllPoints(true)
  outline:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Buttons\\WHITE8x8",
    edgeSize = 2,
  })
  outline:SetBackdropColor(0, 0, 0, 0)
  outline:SetBackdropBorderColor(0.34, 0.86, 0.56, 0.95)
  outline:SetFrameLevel(frame:GetFrameLevel() + 20)

  outline.label = outline:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  outline.label:SetPoint("TOPLEFT", 7, -6)
  outline.label:SetText(labelText)
  outline.label:SetTextColor(0.34, 0.86, 0.56, 1)
  outline:Hide()
  return outline
end

parent.placementOutline = CreatePlacementOutline(parent, "MAIN HUD - DRAG")
secondaryFrame.placementOutline = CreatePlacementOutline(secondaryFrame, "SECONDARY - DRAG")

local pHP = playerBlock:CreateFontString(nil, "OVERLAY")
local pPow = playerBlock:CreateFontString(nil, "OVERLAY")
local tHP = targetBlock:CreateFontString(nil, "OVERLAY")
local tPow = targetBlock:CreateFontString(nil, "OVERLAY")

local secondaryLabel = secondaryFrame:CreateFontString(nil, "OVERLAY")
local secondaryValue = secondaryFrame:CreateFontString(nil, "OVERLAY")

Addon.frame = parent
Addon.secondaryFrame = secondaryFrame
Addon.playerBlock = playerBlock
Addon.targetBlock = targetBlock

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
}

local DEFAULT_SECONDARY_MAX_VALUE = 5

local function ApplyTextStyle(fontString, style)
  if not fontString or type(style) ~= "table" then
    return
  end

  fontString:SetFont(style.fontFile or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", tonumber(style.size) or 12, style.flags or "")
  fontString:SetShadowOffset(0, 0)
  fontString:SetShadowColor(0, 0, 0, 0)
end

local function SetMovableState(frame, locked, anchorTable)
  if locked then
    frame:RegisterForDrag()
    frame:SetScript("OnDragStart", nil)
    frame:SetScript("OnDragStop", nil)
    frame:EnableMouse(false)
    return
  end

  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if InCombatLockdown and InCombatLockdown() then
      return
    end
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.Anchors.SaveToScreenCenter(self, anchorTable)
  end)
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

  local specOverride = GetActiveSpecOverride(profile.secondary.colorSpecOverrides, resourceMode, GetPlayerSpecializationID())
  if specOverride then
    return specOverride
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
  local specID = GetPlayerSpecializationID()
  local override = GetActiveSecondaryColorOverride(profile, resourceMode)
  if override then
    return (
      override.colorMode or secondary.colorMode or "POWER"
    ), (
      override.fixedColor or secondary.fixedColor
    ), (
      GetCompiledSpecCurve(compiledState.secondaryColorSpecOverrideCurves, resourceMode, specID)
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

local function SetHealthPercentText(fontString, unit)
  if not UnitHealthPercent then
    fontString:SetText("??")
    return
  end

  local scaleTo100 = GetScaleTo100()
  if scaleTo100 then
    ns.SafeSetFormattedText(fontString, "%.0f", UnitHealthPercent(unit, false, scaleTo100))
    return
  end

  ns.SafeSetFormattedText(fontString, "%.0f", UnitHealthPercent(unit, false))
end

local function SetPowerText(fontString, unit)
  if not UnitExists(unit) then
    fontString:SetText("")
    return
  end

  local powerType, powerToken = UnitPowerType(unit)
  if unit ~= "player" and UnitPowerPercent then
    local scaleTo100 = GetScaleTo100()
    if scaleTo100 then
      ns.SafeSetFormattedText(fontString, "%.0f", UnitPowerPercent(unit, powerType, false, scaleTo100))
      return
    end
    ns.SafeSetFormattedText(fontString, "%.0f", UnitPowerPercent(unit, powerType, false))
    return
  end

  if powerToken == "MANA" and UnitPowerPercent then
    local scaleTo100 = GetScaleTo100()
    if scaleTo100 then
      ns.SafeSetFormattedText(fontString, "%.0f", UnitPowerPercent(unit, powerType, false, scaleTo100))
      return
    end
    ns.SafeSetFormattedText(fontString, "%.0f", UnitPowerPercent(unit, powerType, false))
    return
  end

  ns.SafeSetFormattedText(fontString, "%.0f", UnitPower(unit, powerType, false))
end

local function ResolveAutoResource()
  local playerClass = select(2, UnitClass("player"))
  local specID = GetPlayerSpecializationID()
  if playerClass == "ROGUE" or playerClass == "DRUID" then
    return "COMBO_POINTS"
  elseif playerClass == "PALADIN" then
    return "HOLY_POWER"
  elseif playerClass == "MONK" then
    if specID == 269 then
      return "CHI"
    end
  elseif playerClass == "DEMONHUNTER" then
    if specID == 581 or specID == 1480 then
      return "SOUL_FRAGMENTS"
    end
  elseif playerClass == "WARLOCK" then
    return "SOUL_SHARDS"
  end
  return nil
end

local function ResolveSecondaryResource(profile)
  local mode = profile.secondary.resourceMode or "AUTO"
  if mode == "AUTO" then
    mode = ResolveAutoResource()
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
    return powerToken == "ENERGY"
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

  if not IsSecondaryResourceRelevant(profile, resourceDefinition, mode) then
    return false, resourceDefinition, mode
  end

  return true, resourceDefinition, mode
end

local function SetSecondaryValueText(profile)
  local shouldShow = compiledState.showSecondary
  local resourceDefinition = compiledState.secondaryResourceDefinition
  if not shouldShow or not resourceDefinition then
    secondaryValue:SetText("")
    return
  end

  local current, max = GetSecondaryResourceValue(resourceDefinition)
  if current ~= nil then
    local value = EvaluateDiscreteCurveValue(compiledState.secondaryValueCurve, current)
    if value == nil then
      value = current
    end
    ns.SafeSetFormattedText(secondaryValue, "%.0f", value)
    return
  end

  local powerType = Enum and Enum.PowerType and Enum.PowerType[resourceDefinition.enumKey]
  if not powerType then
    secondaryValue:SetText("")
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

  ns.SafeSetFormattedText(secondaryValue, "%.0f", value)
end

-- Each channel reads live resource data only when an event invalidates it.
-- Cached presentation contains settings and public metadata, never resource values.
function Addon:UpdatePlayerHealth(refreshColor)
  local profile = compiledState.profile
  if not profile.visibility.showPlayerHP then
    pHP:SetText("")
    return
  end
  SetHealthPercentText(pHP, "player")
  if profile.player.hpColorMode == "CURVE" and compiledState.playerHpCurve then
    SafeSetColorFromCurve(pHP, compiledState.playerHpCurve, UnitHealthPercent, "player", false, compiledState.playerHpCurve)
  elseif refreshColor then
    if profile.player.hpColorMode == "FIXED" then
      local color = profile.player.hpFixedColor
      ns.SafeSetTextColor(pHP, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    else
      ns.SafeSetTextColor(pHP, GetClassRGB("player"))
    end
  end
end

function Addon:UpdatePlayerPower(refreshColor)
  local profile = compiledState.profile
  if not profile.visibility.showPlayerPower then
    pPow:SetText("")
    return
  end
  SetPowerText(pPow, "player")
  local mode = compiledState.playerPowerColorMode
  local curve = compiledState.activePlayerPowerCurve
  if mode == "CURVE" and curve then
    SafeSetColorFromCurve(pPow, curve, UnitPowerPercent, "player", UnitPowerType("player"), false, curve)
  elseif refreshColor then
    if mode == "FIXED" then
      local color = compiledState.playerPowerFixedColor or profile.player.powerFixedColor
      ns.SafeSetTextColor(pPow, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    else
      ns.SafeSetTextColor(pPow, GetPowerRGBForUnit("player"))
    end
  end
end

function Addon:UpdateTargetHealth(refreshColor)
  local profile = compiledState.profile
  if not profile.visibility.showTargetHP or not UnitExists("target") then
    tHP:SetText("")
    return
  end
  SetHealthPercentText(tHP, "target")
  if profile.target.hpColorMode == "CURVE" and compiledState.targetHpCurve then
    SafeSetColorFromCurve(tHP, compiledState.targetHpCurve, UnitHealthPercent, "target", false, compiledState.targetHpCurve)
  elseif refreshColor then
    if profile.target.hpColorMode == "FIXED" then
      local color = profile.target.hpFixedColor
      ns.SafeSetTextColor(tHP, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    else
      SetTargetHPFallbackColor(tHP)
    end
  end
end

function Addon:UpdateTargetPower(refreshColor)
  local profile = compiledState.profile
  if not profile.visibility.showTargetPower or not UnitExists("target") then
    tPow:SetText("")
    return
  end
  SetPowerText(tPow, "target")
  if profile.target.powerColorMode == "CURVE" and compiledState.targetPowerCurve then
    SafeSetColorFromCurve(tPow, compiledState.targetPowerCurve, UnitPowerPercent, "target", UnitPowerType("target"), false, compiledState.targetPowerCurve)
  elseif refreshColor then
    if profile.target.powerColorMode == "FIXED" then
      local color = profile.target.powerFixedColor
      ns.SafeSetTextColor(tPow, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    else
      SetTargetPowerFallbackColor(tPow)
    end
  end
end

function Addon:UpdateSecondary(refreshColor)
  local profile = compiledState.profile
  if not compiledState.showSecondary then
    secondaryValue:SetText(compiledState.previewSecondary and "Secondary" or "")
    if compiledState.previewSecondary then
      if compiledState.secondaryColorMode == "FIXED" then
        local color = compiledState.secondaryFixedColor or profile.secondary.fixedColor
        ns.SafeSetTextColor(secondaryValue, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
      elseif compiledState.secondaryResourceDefinition then
        ns.SafeSetTextColor(secondaryValue, GetPowerRGBForToken(compiledState.secondaryResourceDefinition.powerToken))
      end
    end
    return
  end
  SetSecondaryValueText(profile)
  local resourceDefinition = compiledState.secondaryResourceDefinition
  local mode = compiledState.secondaryColorMode
  local curve = compiledState.activeSecondaryColorCurve
  if mode == "CURVE" and curve then
    local appliedCurveColor = false
    local current = GetSecondaryResourceValue(resourceDefinition)
    if current ~= nil then
      appliedCurveColor = SafeSetColorFromCurrentMax(secondaryValue, curve, compiledState.secondaryRatioCurve, current)
    else
      local powerType = Enum and Enum.PowerType and resourceDefinition.enumKey and Enum.PowerType[resourceDefinition.enumKey]
      if powerType then
        appliedCurveColor = SafeSetColorFromCurve(secondaryValue, curve, UnitPowerPercent, "player", powerType, false, curve)
      end
    end
    if not appliedCurveColor then
      ns.SafeSetTextColor(secondaryValue, GetPowerRGBForToken(resourceDefinition.powerToken))
    end
  elseif refreshColor then
    if mode == "FIXED" then
      local color = compiledState.secondaryFixedColor or profile.secondary.fixedColor
      ns.SafeSetTextColor(secondaryValue, color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    else
      ns.SafeSetTextColor(secondaryValue, GetPowerRGBForToken(resourceDefinition.powerToken))
    end
  end
end

function Addon:UpdateDisplay()
  if not compiledState.profile then
    return
  end
  self:UpdatePlayerHealth(true)
  self:UpdatePlayerPower(true)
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

  local showSecondary, resourceDefinition, resourceMode = ShouldShowSecondary(profile)
  compiledState.showSecondary = showSecondary
  compiledState.secondaryResourceDefinition = resourceDefinition
  compiledState.secondaryColorMode, compiledState.secondaryFixedColor, compiledState.activeSecondaryColorCurve = GetSecondaryColorPresentation(profile, resourceMode)
  if resourceDefinition then
    local displayMax = GetSecondaryDisplayMax(profile, resourceDefinition)
    if resourceDefinition.powerToken == "SOUL_FRAGMENTS" then
      compiledState.secondaryValueCurve = ns.Curves.GetAbsoluteDiscreteValueCurve(displayMax)
      compiledState.secondaryRatioCurve = ns.Curves.GetAbsoluteRatioCurve(displayMax)
    else
      compiledState.secondaryValueCurve = ns.Curves.GetDiscreteValueCurve(displayMax)
      compiledState.secondaryRatioCurve = nil
    end
  else
    compiledState.secondaryValueCurve = nil
    compiledState.secondaryRatioCurve = nil
  end

  compiledState.previewSecondary = IsConfigWindowOpen() and profile.secondary.locked ~= true
  secondaryLabel:SetText(showSecondary and profile.secondary.showLabel and resourceDefinition.label or "")
  ns.SafeSetTextColor(secondaryLabel, 1, 1, 1, 1)
  ns.SafeSetTextColor(secondaryValue, 1, 1, 1, 1)
  secondaryFrame:SetShown(showSecondary or compiledState.previewSecondary)
  if ns.Events then
    ns.Events:Configure(profile, showSecondary, resourceDefinition)
  end
  self:UpdateDisplay()
end

function Addon:ApplySettings()
  local profile = ns.DB:NormalizeActiveProfile()
  compiledState.profile = profile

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

  parent:SetSize(profile.mainFrame.width or 520, profile.mainFrame.height or 160)
  ns.Anchors.Apply(parent, profile.mainFrame)
  local configOpen = IsConfigWindowOpen()
  local mainBackgroundAlpha = profile.mainFrame.bgAlpha or 0
  local showMainPlacement = configOpen and profile.mainFrame.locked ~= true
  if showMainPlacement then
    mainBackgroundAlpha = math.max(mainBackgroundAlpha, 0.24)
  end
  parent.bg:SetColorTexture(0, 0, 0, mainBackgroundAlpha)
  parent.placementOutline:SetShown(showMainPlacement)
  SetMovableState(parent, profile.mainFrame.locked == true, profile.mainFrame)

  secondaryFrame:SetSize(profile.secondary.width or 180, profile.secondary.height or 78)
  ns.Anchors.Apply(secondaryFrame, profile.secondary)
  local secondaryBackgroundAlpha = profile.secondary.bgAlpha or 0
  local showSecondaryPlacement = configOpen and profile.secondary.locked ~= true
  if showSecondaryPlacement then
    secondaryBackgroundAlpha = math.max(secondaryBackgroundAlpha, 0.24)
  end
  secondaryFrame.bg:SetColorTexture(0, 0, 0, secondaryBackgroundAlpha)
  secondaryFrame.placementOutline:SetShown(showSecondaryPlacement)
  SetMovableState(secondaryFrame, profile.secondary.locked == true, profile.secondary)

  ApplyTextStyle(pHP, profile.player.hpText)
  ApplyTextStyle(tHP, profile.target.hpText)
  ApplyTextStyle(tPow, profile.target.powerText)
  ApplyTextStyle(secondaryLabel, profile.secondary.labelStyle)
  ApplyTextStyle(secondaryValue, profile.secondary.valueStyle)

  pHP:SetJustifyH("RIGHT")
  pPow:SetJustifyH(profile.layout.playerPowerJustify == "LEFT" and "LEFT" or "RIGHT")
  tHP:SetJustifyH("LEFT")
  tPow:SetJustifyH(profile.layout.targetPowerJustify == "RIGHT" and "RIGHT" or "LEFT")
  secondaryLabel:SetJustifyH("CENTER")
  secondaryValue:SetJustifyH("CENTER")

  pHP:ClearAllPoints()
  pHP:SetPoint("TOPRIGHT", playerBlock, "TOPRIGHT", 0, 0)

  pPow:ClearAllPoints()
  pPow:SetPoint("TOPRIGHT", pHP, "BOTTOMRIGHT", 0, -((profile.layout.pLineGap or 10) - 6))

  tHP:ClearAllPoints()
  tHP:SetPoint("TOPLEFT", targetBlock, "TOPLEFT", 0, 0)

  tPow:ClearAllPoints()
  if profile.layout.targetPowerJustify == "RIGHT" then
    tPow:SetPoint("TOPRIGHT", tHP, "BOTTOMRIGHT", 0, -(profile.layout.tLineGap or 0))
  else
    tPow:SetPoint("TOPLEFT", tHP, "BOTTOMLEFT", 0, -(profile.layout.tLineGap or 0))
  end

  secondaryLabel:ClearAllPoints()
  if profile.secondary.showLabel then
    secondaryLabel:SetPoint("TOP", secondaryFrame, "TOP", 0, -8)
    secondaryValue:ClearAllPoints()
    secondaryValue:SetPoint("TOP", secondaryLabel, "BOTTOM", 0, -4)
  else
    secondaryValue:ClearAllPoints()
    secondaryValue:SetPoint("CENTER", secondaryFrame, "CENTER", 0, 0)
  end

  playerBlock:SetSize(240, 140)
  targetBlock:SetSize(240, 140)

  local gap = profile.layout.gap or 8
  local halfGap = math.floor(gap / 2)

  playerBlock:ClearAllPoints()
  playerBlock:SetPoint("TOPRIGHT", parent, "TOP", -halfGap, -18)

  targetBlock:ClearAllPoints()
  targetBlock:SetPoint(
    "TOPLEFT",
    playerBlock,
    "TOPRIGHT",
    gap + (profile.layout.targetOffsetX or 0),
    profile.layout.targetOffsetY or 0
  )

  self:RefreshPresentation()
end

function Addon:ResetPositions()
  local profile = ns.DB:GetActiveProfile()
  local defaults = ns.DB:NewDefaultProfile()
  profile.mainFrame = ns.DeepCopy(defaults.mainFrame)
  profile.secondary.point = defaults.secondary.point
  profile.secondary.relativeTo = defaults.secondary.relativeTo
  profile.secondary.customRelativeTo = defaults.secondary.customRelativeTo
  profile.secondary.relativePoint = defaults.secondary.relativePoint
  profile.secondary.x = defaults.secondary.x
  profile.secondary.y = defaults.secondary.y
  profile.secondary.width = defaults.secondary.width
  profile.secondary.height = defaults.secondary.height
  self:ApplySettings()
end

function Addon:OpenConfig(pageKey)
  local window = ns.ui and ns.ui.ConfigWindow
  if window and window.Open then
    window:Open(pageKey)
  end
end

SLASH_SIMPLEUNITTEXT1 = "/sut"
SlashCmdList.SIMPLEUNITTEXT = function(message)
  message = ns.TrimString((message or ""):lower())

  if message == "reset" then
    Addon:ResetPositions()
    print("SimpleUnitText: positions reset.")
    return
  end

  if message == "export" then
    Addon:OpenConfig("import_export")
    return
  end

  if message == "" or message == "config" or message == "options" or message == "import" then
    Addon:OpenConfig(message == "import" and "import_export" or nil)
    return
  end

  print("SimpleUnitText: /sut | /sut export | /sut reset")
end

function SimpleUnitText_ApplySettings()
  Addon:ApplySettings()
end

ns.RefreshAddon = function()
  Addon:ApplySettings()
end
