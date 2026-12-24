local _, ns = ...
local Addon = ns.Addon
local Events = {}
ns.Events = Events

local frame = CreateFrame("Frame")
local dirty = {}
local pending = false
local configured = false
local visibility
local show = {}
local showSecondary = false
local secondaryToken
local playerPowerToken
local secondaryTicker
local visibilityRules = false
local statusText = false
local secondaryGraphics = false

local function Flush()
  frame:SetScript("OnUpdate", nil)
  pending = false
  -- These flags describe work, never values returned by resource APIs.
  for method, refreshColor in pairs(dirty) do
    dirty[method] = nil
    Addon[method](Addon, refreshColor == 2)
  end
end

local function Queue(method, refreshColor)
  dirty[method] = refreshColor and 2 or dirty[method] or 1
  if not pending then
    pending = true
    frame:SetScript("OnUpdate", Flush)
  end
end

local function QueueTarget(refreshColor)
  if show.targetHealth then
    Queue("UpdateTargetHealth", refreshColor)
  end
  if show.targetPower then
    Queue("UpdateTargetPower", refreshColor)
  end
  if show.targetName then
    Queue("UpdateTargetName", refreshColor)
  end
end

local function QueueSecondary()
  if showSecondary then
    Queue("UpdateSecondary")
  end
end

local function PollSecondary()
  QueueSecondary()
end

local function RegisterUnits(event, player, target)
  frame:UnregisterEvent(event)
  if player and target then
    frame:RegisterUnitEvent(event, "player", "target")
  elseif player then
    frame:RegisterUnitEvent(event, "player")
  elseif target then
    frame:RegisterUnitEvent(event, "target")
  end
end

local function RegisterGlobal(event, enabled)
  if enabled then
    frame:RegisterEvent(event)
  else
    frame:UnregisterEvent(event)
  end
end

-- options: { showSecondary, resourceDefinition, statusText, secondaryGraphics }
function Events:Configure(profile, options)
  options = options or {}
  visibility = profile.visibility
  local Layout = ns.Layout
  show.playerHealth = Layout.IsEnabled(profile, "playerHealth")
  show.playerPower = Layout.IsEnabled(profile, "playerPower")
  show.playerAbsorb = Layout.IsEnabled(profile, "playerAbsorb")
  show.targetName = Layout.IsEnabled(profile, "targetName")
  show.targetHealth = Layout.IsEnabled(profile, "targetHealth")
  show.targetPower = Layout.IsEnabled(profile, "targetPower")
  showSecondary = options.showSecondary == true
  local resourceDefinition = options.resourceDefinition
  secondaryToken = resourceDefinition and resourceDefinition.powerToken
  statusText = options.statusText == true
  secondaryGraphics = options.secondaryGraphics == true
  visibilityRules = ns.Visibility.HasRules(visibility)
  local _
  _, playerPowerToken = UnitPowerType("player")
  configured = true

  -- The caller immediately renders a complete refresh with the new settings.
  for method in pairs(dirty) do
    dirty[method] = nil
  end
  frame:SetScript("OnUpdate", nil)
  pending = false

  local targetAny = show.targetHealth or show.targetPower or show.targetName
  RegisterUnits("UNIT_HEALTH", show.playerHealth, show.targetHealth)
  RegisterUnits("UNIT_MAXHEALTH", show.playerHealth, show.targetHealth)
  RegisterUnits("UNIT_POWER_UPDATE", show.playerPower or showSecondary, show.targetPower)
  RegisterUnits("UNIT_POWER_FREQUENT", show.playerPower or showSecondary, show.targetPower)
  RegisterUnits("UNIT_MAXPOWER", show.playerPower or showSecondary, show.targetPower)
  RegisterUnits("UNIT_POWER_POINT_CHARGE", showSecondary, false)
  RegisterUnits("UNIT_DISPLAYPOWER", true, show.targetPower)
  RegisterUnits("UNIT_FACTION", false, show.targetHealth or show.targetName)
  RegisterUnits("UNIT_NAME_UPDATE", false, targetAny)
  RegisterUnits("UNIT_FLAGS", show.playerHealth, show.targetHealth)
  RegisterUnits("UNIT_CONNECTION", show.playerHealth or show.playerPower, targetAny)
  RegisterUnits("UNIT_ABSORB_AMOUNT_CHANGED", show.playerAbsorb, false)
  RegisterUnits("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", show.playerAbsorb, false)
  RegisterUnits("UNIT_LEVEL", false, show.targetName)
  RegisterUnits("UNIT_CLASSIFICATION_CHANGED", false, show.targetName)
  RegisterUnits("UNIT_ENTERED_VEHICLE", visibilityRules, false)
  RegisterUnits("UNIT_EXITED_VEHICLE", visibilityRules, false)
  RegisterGlobal("PLAYER_REGEN_DISABLED", visibilityRules)
  RegisterGlobal("PLAYER_REGEN_ENABLED", visibilityRules)
  RegisterGlobal("PET_BATTLE_OPENING_START", visibilityRules)
  RegisterGlobal("PET_BATTLE_CLOSE", visibilityRules)
  RegisterGlobal("PLAYER_DEAD", statusText and show.playerHealth)

  -- Fallback cadence for resources without reliable event coverage (Soul
  -- Fragments, Stagger). It never refreshes the other elements and is
  -- cancelled as soon as that secondary display is disabled.
  local needsTicker = showSecondary and resourceDefinition ~= nil and resourceDefinition.needsTicker == true
  if needsTicker and not secondaryTicker then
    secondaryTicker = C_Timer.NewTicker(0.25, PollSecondary)
  elseif not needsTicker and secondaryTicker then
    secondaryTicker:Cancel()
    secondaryTicker = nil
  end
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterEvent("SPELLS_CHANGED")
frame:RegisterEvent("PLAYER_ALIVE")
frame:RegisterEvent("PLAYER_UNGHOST")

frame:SetScript("OnEvent", function(_, event, unit, powerToken)
  if event == "PLAYER_ENTERING_WORLD" or not configured then
    Addon:ApplySettings()
    return
  end
  if event == "SPELLS_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM"
    or (event == "PLAYER_SPECIALIZATION_CHANGED" and unit == "player")
    or (event == "UNIT_DISPLAYPOWER" and unit == "player")
  then
    Addon:RefreshPresentation()
    return
  end
  if event == "PLAYER_SPECIALIZATION_CHANGED" then
    return
  end
  if event == "PLAYER_TARGET_CHANGED" then
    QueueTarget(true)
    QueueSecondary()
    if visibilityRules then
      Queue("RefreshVisibility")
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- InCombatLockdown() can still be false while this event runs.
    Addon:UpdateVisibility(true)
  elseif event == "PLAYER_REGEN_ENABLED" then
    Addon:UpdateVisibility(false)
  elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE"
    or event == "PET_BATTLE_OPENING_START" or event == "PET_BATTLE_CLOSE"
  then
    Queue("RefreshVisibility")
  elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
    Addon:RefreshPresentation()
  elseif event == "PLAYER_DEAD" then
    Queue("UpdatePlayerHealth", true)
  elseif event == "UNIT_POWER_POINT_CHARGE" then
    -- Unit-scoped registration already selects player; do not inspect this
    -- event's potentially restricted payload.
    QueueSecondary()
  elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" or event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" then
    Queue("UpdatePlayerAbsorb")
  elseif event == "UNIT_LEVEL" or event == "UNIT_CLASSIFICATION_CHANGED" then
    if show.targetName then
      Queue("UpdateTargetName", true)
    end
  elseif event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
    QueueTarget(true)
  elseif event == "UNIT_DISPLAYPOWER" then
    if show.targetPower then
      Queue("UpdateTargetPower", true)
    end
  elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_FLAGS" then
    if unit == "player" and show.playerHealth then
      Queue("UpdatePlayerHealth", event == "UNIT_FLAGS" and statusText)
    elseif unit == "target" and show.targetHealth then
      Queue("UpdateTargetHealth", event == "UNIT_FLAGS")
    end
    if secondaryToken == "SOUL_FRAGMENTS" then
      QueueSecondary()
    end
  elseif event == "UNIT_CONNECTION" then
    if unit == "target" then
      QueueTarget(true)
    else
      if show.playerHealth then Queue("UpdatePlayerHealth", true) end
      if show.playerPower then Queue("UpdatePlayerPower", true) end
    end
  elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
    if unit == "player" then
      -- powerToken is public event metadata, not the numeric power value.
      if show.playerPower and (not powerToken or powerToken == playerPowerToken) then
        Queue("UpdatePlayerPower")
      end
      if not powerToken or powerToken == secondaryToken or secondaryToken == "SOUL_FRAGMENTS" then
        QueueSecondary()
        if event == "UNIT_MAXPOWER" and showSecondary and secondaryGraphics then
          Queue("RefreshSecondaryMax")
        end
      end
    elseif unit == "target" then
      if show.targetPower then Queue("UpdateTargetPower") end
      if secondaryToken == "SOUL_FRAGMENTS" then QueueSecondary() end
    end
  end
end)
