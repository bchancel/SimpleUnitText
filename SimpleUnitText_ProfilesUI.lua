local _, ns = ...

-- Profile-layer UI helpers. Text helpers used by
-- SimpleUnitText_OptionsProfiles.lua; only talks to the ns.DB profile API.
local ProfilesUI = {}
ns.ProfilesUI = ProfilesUI

local SECTION_LABELS = {
  secondary = "secondary resource",
}

function ProfilesUI.GetClassDisplayName(classToken)
  if not classToken then
    return "Unknown Class"
  end
  local names = LOCALIZED_CLASS_NAMES_MALE
  return type(names) == "table" and names[classToken] or classToken
end

local function ClassSectionList()
  local labels = {}
  for _, sectionKey in ipairs(ns.DB:GetClassProfileSections()) do
    labels[#labels + 1] = SECTION_LABELS[sectionKey] or sectionKey
  end
  return table.concat(labels, ", ")
end

-- One-line description of where an edit to sectionKey is saved, e.g.
-- "Rogue class settings - shared by all your Rogue characters".
function ProfilesUI.DescribeEditTarget(sectionKey)
  local target = ns.DB:GetEditTarget(sectionKey)
  if target.layer == ns.PROFILE_LAYER_CHARACTER then
    return string.format("Character profile '%s' - this character only", target.profileName or "")
  elseif target.layer == ns.PROFILE_LAYER_CLASS then
    local className = ProfilesUI.GetClassDisplayName(target.classToken)
    return string.format("%s class settings - shared by all your %s characters", className, className)
  end
  return string.format("Account profile '%s' - shared by characters using it", target.profileName or "")
end

-- Multi-line summary of how the active settings are assembled.
function ProfilesUI.DescribeActiveLayers()
  local info = ns.DB:DescribeActiveProfile()
  if info.scope == ns.PROFILE_SCOPE_CHARACTER then
    return string.format(
      "This character uses its own profile '%s'. Account and class settings are not applied.",
      info.profileName or ""
    )
  end

  local lines = {
    string.format("General settings: account profile '%s'.", info.profileName or ""),
  }
  if info.classLayerActive then
    local className = ProfilesUI.GetClassDisplayName(info.classToken)
    lines[#lines + 1] = string.format(
      "Class settings (%s): %s profile, shared by all your %s characters.",
      ClassSectionList(),
      className,
      className
    )
  elseif not info.classLayerEnabled then
    lines[#lines + 1] = "Class settings are off: every class uses the account profile."
  end
  return table.concat(lines, "\n")
end
