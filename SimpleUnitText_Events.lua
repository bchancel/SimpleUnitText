local _, ns = ...
local Addon = ns.Addon
local Events = {}
ns.Events = Events

local frame = CreateFrame("Frame")
local dirty = {}
local pending = false
local configured = false
local visibility
local showSecondary = false
local secondaryToken
local playerPowerToken
local fragmentTicker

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
  if visibility.showTargetHP then
    Queue("UpdateTargetHealth", refreshColor)
  end
  if visibility.showTargetPower then
    Queue("UpdateTargetPower", refreshColor)
  end
end

local function QueueSecondary()
  if showSecondary then
    Queue("UpdateSecondary")
  end
end

local function PollFragments()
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

function Events:Configure(profile, secondaryEnabled, resourceDefinition)
  visibility = profile.visibility
  showSecondary = secondaryEnabled
  secondaryToken = resourceDefinition and resourceDefinition.powerToken
  local _
  _, playerPowerToken = UnitPowerType("player")
  configured = true

  -- The caller immediately renders a complete refresh with the new settings.
  for method in pairs(dirty) do
    dirty[method] = nil
  end
  frame:SetScript("OnUpdate", nil)
  pending = false

  RegisterUnits("UNIT_HEALTH", visibility.showPlayerHP, visibility.showTargetHP)
  RegisterUnits("UNIT_MAXHEALTH", visibility.showPlayerHP, visibility.showTargetHP)
  RegisterUnits("UNIT_POWER_UPDATE", visibility.showPlayerPower or showSecondary, visibility.showTargetPower)
  RegisterUnits("UNIT_POWER_FREQUENT", visibility.showPlayerPower or showSecondary, visibility.showTargetPower)
  RegisterUnits("UNIT_MAXPOWER", visibility.showPlayerPower or showSecondary, visibility.showTargetPower)
  RegisterUnits("UNIT_POWER_POINT_CHARGE", showSecondary, false)
  RegisterUnits("UNIT_DISPLAYPOWER", true, visibility.showTargetPower)
  RegisterUnits("UNIT_FACTION", false, visibility.showTargetHP)
  RegisterUnits("UNIT_NAME_UPDATE", false, visibility.showTargetHP or visibility.showTargetPower)
  RegisterUnits("UNIT_FLAGS", visibility.showPlayerHP, visibility.showTargetHP)
  RegisterUnits("UNIT_CONNECTION", visibility.showPlayerHP or visibility.showPlayerPower, visibility.showTargetHP or visibility.showTargetPower)

  -- Preserve the existing fragment fallback cadence. It never refreshes the
  -- main HUD and is cancelled as soon as this secondary display is disabled.
  local needsFragmentTicker = showSecondary and secondaryToken == "SOUL_FRAGMENTS"
  if needsFragmentTicker and not fragmentTicker then
    fragmentTicker = C_Timer.NewTicker(0.25, PollFragments)
  elseif not needsFragmentTicker and fragmentTicker then
    fragmentTicker:Cancel()
    fragmentTicker = nil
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
  elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
    Addon:RefreshPresentation()
  elseif event == "UNIT_POWER_POINT_CHARGE" then
    -- Unit-scoped registration already selects player; do not inspect this
    -- event's potentially restricted payload.
    QueueSecondary()
  elseif event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
    QueueTarget(true)
  elseif event == "UNIT_DISPLAYPOWER" then
    if visibility.showTargetPower then
      Queue("UpdateTargetPower", true)
    end
  elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_FLAGS" then
    if unit == "player" and visibility.showPlayerHP then
      Queue("UpdatePlayerHealth")
    elseif unit == "target" and visibility.showTargetHP then
      Queue("UpdateTargetHealth", event == "UNIT_FLAGS")
    end
    if secondaryToken == "SOUL_FRAGMENTS" then
      QueueSecondary()
    end
  elseif event == "UNIT_CONNECTION" then
    if unit == "target" then
      QueueTarget(true)
    else
      if visibility.showPlayerHP then Queue("UpdatePlayerHealth", true) end
      if visibility.showPlayerPower then Queue("UpdatePlayerPower", true) end
    end
  elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
    if unit == "player" then
      -- powerToken is public event metadata, not the numeric power value.
      if visibility.showPlayerPower and (not powerToken or powerToken == playerPowerToken) then
        Queue("UpdatePlayerPower")
      end
      if not powerToken or powerToken == secondaryToken or secondaryToken == "SOUL_FRAGMENTS" then
        QueueSecondary()
      end
    elseif unit == "target" then
      if visibility.showTargetPower then Queue("UpdateTargetPower") end
      if secondaryToken == "SOUL_FRAGMENTS" then QueueSecondary() end
    end
  end
end)
