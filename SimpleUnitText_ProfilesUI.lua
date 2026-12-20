local _, ns = ...

-- Profile-layer UI helpers. Kept separate from SimpleUnitText_Options.lua so
-- the options window can be restyled independently: the window passes in its
-- own widget factories and this module only talks to the ns.DB profile API.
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

-- Builds the "Class Settings" section for the Profiles page.
-- widgets = {
--   CreateSectionBox, MakeFlatSection, CreateLabel, CreateButton, CreateToggle,
--   ApplyAndRefresh, width
-- }
function ProfilesUI:CreateClassSection(parent, x, y, widgets)
  local width = widgets.width or 724
  local box = widgets.CreateSectionBox(parent, "Class Settings", x, y, width, 200)
  if widgets.MakeFlatSection then
    box = widgets.MakeFlatSection(box, "Class Settings")
  end

  box.description = widgets.CreateLabel(
    box,
    "Secondary resource settings (combo points, holy power, chi, ...) are saved per class and apply automatically to every character of that class.",
    "GameFontHighlightSmall"
  )
  box.description:SetPoint("TOPLEFT", 12, -34)
  box.description:SetWidth(width - 24)

  box.enabledToggle = widgets.CreateToggle(
    box,
    "Share secondary resource settings by class (account-wide)",
    12,
    -64,
    function()
      return ns.DB:IsClassLayerEnabled()
    end,
    function(enabled)
      ns.DB:SetClassLayerEnabled(enabled)
    end
  )

  box.status = widgets.CreateLabel(box, "", "GameFontHighlightSmall")
  box.status:SetPoint("TOPLEFT", 12, -100)
  box.status:SetWidth(width - 24)

  local function Report(message)
    print("SimpleUnitText: " .. message)
    if widgets.ApplyAndRefresh then
      widgets.ApplyAndRefresh()
    end
  end

  box.resetButton = widgets.CreateButton(box, "Reset Class Settings", 160, 24, function()
    local classToken = ns.DB:GetPlayerClassToken()
    if ns.DB:ResetClassProfile(classToken) then
      Report(string.format("reset %s class settings.", ProfilesUI.GetClassDisplayName(classToken)))
    end
  end, "danger")
  box.resetButton:SetPoint("TOPLEFT", 12, -150)

  box.copyAccountButton = widgets.CreateButton(box, "Use Account Profile Values", 190, 24, function()
    local classToken = ns.DB:GetPlayerClassToken()
    local accountProfile = ns.DB:GetProfile(ns.PROFILE_SCOPE_GLOBAL, ns.DB:GetActiveProfileName(ns.PROFILE_SCOPE_GLOBAL))
    if ns.DB:WriteClassSections(classToken, accountProfile) then
      Report(string.format(
        "copied the account profile's %s settings into %s class settings.",
        ClassSectionList(),
        ProfilesUI.GetClassDisplayName(classToken)
      ))
    end
  end)
  box.copyAccountButton:SetPoint("LEFT", box.resetButton, "RIGHT", 10, 0)

  box.refresh = function(self)
    self.enabledToggle:refresh()
    self.status:SetText(ProfilesUI.DescribeActiveLayers())
    local classToken = ns.DB:GetPlayerClassToken()
    local className = ProfilesUI.GetClassDisplayName(classToken)
    local canEdit = classToken ~= nil and ns.DB:IsClassLayerEnabled()
    self.resetButton.Text:SetText(string.format("Reset %s Settings", className))
    self.resetButton:SetEnabled(canEdit)
    self.copyAccountButton:SetEnabled(canEdit)
  end

  return box
end
