local _, ns = ...

-- HUD-wide visibility and fade rules. Inputs are public game state only
-- (combat flag, target existence, vehicle UI, pet battle) - never resource
-- values - so plain Lua decisions are fine here. Health-based fading is
-- handled per element through a Blizzard curve in the runtime instead.

ns.Visibility = ns.Visibility or {}
local Visibility = ns.Visibility

local function Alpha(value)
  value = tonumber(value)
  if value == nil then
    return 1
  end
  if value < 0 then
    return 0
  end
  if value > 1 then
    return 1
  end
  return value
end

-- rules: profile.visibility; state: { inCombat, hasTarget, inVehicle,
-- inPetBattle, editing }. Returns alpha, hidden.
function Visibility.Resolve(rules, state)
  rules = rules or {}
  state = state or {}
  if state.editing then
    -- Placement mode always shows the HUD at full opacity.
    return 1, false
  end
  if rules.hideInPetBattle == true and state.inPetBattle then
    return 0, true
  end
  if rules.hideInVehicle == true and state.inVehicle then
    return 0, true
  end

  local alpha
  if state.inCombat then
    alpha = Alpha(rules.combatAlpha)
  elseif state.hasTarget then
    alpha = Alpha(rules.oocAlpha)
  else
    alpha = Alpha(rules.oocNoTargetAlpha)
  end
  return alpha, alpha <= 0
end

-- True when any rule differs from "always fully visible", i.e. the runtime
-- needs combat/vehicle/pet battle events at all.
function Visibility.HasRules(rules)
  rules = rules or {}
  return Alpha(rules.combatAlpha) < 1
    or Alpha(rules.oocAlpha) < 1
    or Alpha(rules.oocNoTargetAlpha) < 1
    or rules.hideInVehicle == true
    or rules.hideInPetBattle == true
end

function Visibility.ReadState(editing, combatOverride)
  local inCombat = combatOverride
  if inCombat == nil then
    inCombat = (type(UnitAffectingCombat) == "function" and UnitAffectingCombat("player"))
      or (type(InCombatLockdown) == "function" and InCombatLockdown())
      or false
  end
  return {
    editing = editing == true,
    inCombat = inCombat and true or false,
    hasTarget = type(UnitExists) == "function" and UnitExists("target") and true or false,
    inVehicle = type(UnitHasVehicleUI) == "function" and UnitHasVehicleUI("player") and true or false,
    inPetBattle = C_PetBattles and type(C_PetBattles.IsInBattle) == "function" and C_PetBattles.IsInBattle() and true or false,
  }
end
