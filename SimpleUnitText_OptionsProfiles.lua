local _, ns = ...

-- Profiles and Import / Export pages. Kept deliberately thin: every action is a
-- direct ns.DB:* / ns.Export:* call so the profile layer can be reworked
-- without touching the rest of the options window.

local Widgets = ns.ui.Widgets
local ConfigWindow = ns.ui.ConfigWindow

local scopeEntries = {
  { key = ns.PROFILE_SCOPE_GLOBAL, label = "Global" },
  { key = ns.PROFILE_SCOPE_CHARACTER, label = "Character" },
}

local function Report(message)
  print("SimpleUnitText: " .. tostring(message))
end

local function ActiveScope()
  return ns.DB:GetActiveScope()
end

local function OtherScope()
  return ActiveScope() == ns.PROFILE_SCOPE_GLOBAL and ns.PROFILE_SCOPE_CHARACTER or ns.PROFILE_SCOPE_GLOBAL
end

local function ScopeLabel(scope)
  return scope == ns.PROFILE_SCOPE_CHARACTER and "Character" or "Global"
end

local function ActiveProfileEntries()
  local entries = {}
  for _, name in ipairs(ns.DB:GetProfileNames(ActiveScope())) do
    entries[#entries + 1] = { key = name, label = name }
  end
  return entries
end

--------------------------------------------------------------------------------
-- Profiles
--------------------------------------------------------------------------------

ConfigWindow:RegisterPage({
  key = "profiles",
  label = "Profiles",
  hint = "Choose, create and copy profiles.",
  icon = "Interface\\Icons\\INV_Misc_Book_09",
  order = 50,
  build = function(page)
    local content = page.content
    local nameGrid

    local function PendingName()
      local entry = nameGrid and nameGrid.entries[1]
      return entry and ns.TrimString(entry.input:GetText()) or ""
    end

    local function ClearPendingName()
      local entry = nameGrid and nameGrid.entries[1]
      if entry then
        entry.input:SetText("")
        entry.input:ClearFocus()
      end
    end

    local activeGrid = Widgets.CreateSettingsGrid(content, "Active Profile", {
      {
        kind = "segment",
        label = "Profile Scope",
        entries = scopeEntries,
        width = 96,
        get = ActiveScope,
        set = function(scope) ns.DB:SetActiveScope(scope) end,
      },
      {
        kind = "dropdown",
        label = "Active Profile",
        width = 190,
        entries = ActiveProfileEntries,
        get = function() return ns.DB:GetActiveProfileName() end,
        set = function(name) ns.DB:SetActiveProfile(ActiveScope(), name) end,
      },
    })

    nameGrid = Widgets.CreateSettingsGrid(content, "Manage Profiles", {
      -- No getter/setter: the name is typed text consumed by the actions below.
      { kind = "input", label = "Profile Name", width = 200 },
      {
        kind = "actions",
        buttons = {
          {
            text = "Create",
            style = "success",
            width = 96,
            onClick = function()
              local name = PendingName()
              if name == "" then
                return
              end
              local _, err = ns.DB:CreateProfile(ActiveScope(), name, nil)
              if err then
                Report(err)
                return
              end
              ns.DB:SetActiveProfile(ActiveScope(), name)
              ClearPendingName()
              Widgets.NotifyChanged()
            end,
          },
          {
            text = "Copy Active",
            width = 110,
            onClick = function()
              local name = PendingName()
              if name == "" then
                return
              end
              local source = ns.DB:GetProfileCopy(ActiveScope(), ns.DB:GetActiveProfileName())
              local _, err = ns.DB:CreateProfile(ActiveScope(), name, source)
              if err then
                Report(err)
                return
              end
              ns.DB:SetActiveProfile(ActiveScope(), name)
              ClearPendingName()
              Widgets.NotifyChanged()
            end,
          },
          {
            text = function()
              return "Copy to " .. (ActiveScope() == ns.PROFILE_SCOPE_GLOBAL and "Characters" or "Global")
            end,
            width = 150,
            onClick = function()
              local name = PendingName()
              if name == "" then
                name = ns.DB:GetActiveProfileName()
              end
              local source = ns.DB:GetProfileCopy(ActiveScope(), ns.DB:GetActiveProfileName())
              local target = OtherScope()
              local _, err = ns.DB:CreateProfile(target, name, source)
              if err then
                Report(err)
                return
              end
              Report(string.format("copied '%s' to %s.", name, target))
              Widgets.NotifyChanged()
            end,
          },
        },
      },
      {
        kind = "actions",
        buttons = {
          {
            text = "Reset Active",
            width = 110,
            onClick = function()
              local name = ns.DB:GetActiveProfileName()
              Widgets.ShowConfirmation({
                title = "Reset Profile",
                message = string.format("Reset '%s' to default settings?", tostring(name)),
                acceptText = "Reset",
                onAccept = function()
                  ns.DB:ResetProfile(ActiveScope(), name)
                  Widgets.NotifyChanged()
                end,
              })
            end,
          },
          {
            text = "Delete Active",
            style = "danger",
            width = 110,
            onClick = function()
              local name = ns.DB:GetActiveProfileName()
              Widgets.ShowConfirmation({
                title = "Delete Profile",
                message = string.format("Delete the %s profile '%s'? This cannot be undone.", ScopeLabel(ActiveScope()):lower(), tostring(name)),
                acceptText = "Delete",
                onAccept = function()
                  local ok, err = ns.DB:DeleteProfile(ActiveScope(), name)
                  if not ok then
                    Report(err)
                    return
                  end
                  Widgets.NotifyChanged()
                end,
              })
            end,
          },
        },
      },
    }, {
      hint = function()
        return string.format("Active: %s - %s", ScopeLabel(ActiveScope()), tostring(ns.DB:GetActiveProfileName()))
      end,
    })

    local ProfilesUI = ns.ProfilesUI
    local function PlayerClassName()
      return ProfilesUI.GetClassDisplayName(ns.DB:GetPlayerClassToken())
    end

    local classGrid = Widgets.CreateSettingsGrid(content, "Class Settings", {
      {
        kind = "toggle",
        label = "Share secondary resource settings by class",
        full = true,
        get = function() return ns.DB:IsClassLayerEnabled() end,
        set = function(enabled) ns.DB:SetClassLayerEnabled(enabled) end,
      },
      {
        kind = "actions",
        buttons = {
          {
            text = function() return string.format("Reset %s Settings", PlayerClassName()) end,
            style = "danger",
            width = 170,
            onClick = function()
              local classToken = ns.DB:GetPlayerClassToken()
              if not classToken or not ns.DB:IsClassLayerEnabled() then
                return
              end
              Widgets.ShowConfirmation({
                title = "Reset Class Settings",
                message = string.format("Reset the %s class settings for all your %s characters?", PlayerClassName(), PlayerClassName()),
                acceptText = "Reset",
                onAccept = function()
                  if ns.DB:ResetClassProfile(classToken) then
                    Widgets.NotifyChanged()
                  end
                end,
              })
            end,
          },
          {
            text = "Use Account Profile Values",
            width = 200,
            onClick = function()
              local classToken = ns.DB:GetPlayerClassToken()
              if not classToken or not ns.DB:IsClassLayerEnabled() then
                return
              end
              local accountProfile = ns.DB:GetProfile(ns.PROFILE_SCOPE_GLOBAL, ns.DB:GetActiveProfileName(ns.PROFILE_SCOPE_GLOBAL))
              if ns.DB:WriteClassSections(classToken, accountProfile) then
                Report(string.format("copied the account profile's class settings into %s class settings.", PlayerClassName()))
                Widgets.NotifyChanged()
              end
            end,
          },
        },
      },
    }, {
      hint = function()
        return "Secondary resource settings (combo points, holy power, chi, ...) are saved per class and apply to every character of that class.\n" .. ProfilesUI.DescribeActiveLayers()
      end,
    })

    page.body = Widgets.CreateStack(content, { activeGrid, nameGrid, classGrid })
  end,
})

--------------------------------------------------------------------------------
-- Import / Export
--------------------------------------------------------------------------------

local function CreateTransferSection(parent, description, areaHeight)
  local section = CreateFrame("Frame", nil, parent)
  section.header = Widgets.CreateSectionHeader(section, description.title)
  section.header:SetPoint("TOPLEFT")
  section.header:SetPoint("TOPRIGHT")

  section.text = Widgets.CreateLabel(section, description.text, "bodySmall", "textMuted")
  section.text:SetPoint("TOPLEFT", 4, -40)
  section.text:SetPoint("TOPRIGHT", -4, -40)

  section.area, section.editBox = Widgets.CreateTextArea(section, areaHeight)
  section.area:SetPoint("TOPLEFT", 0, -62)
  section.area:SetPoint("TOPRIGHT", 0, -62)
  section:SetHeight(62 + areaHeight)
  return section
end

ConfigWindow:RegisterPage({
  key = "import_export",
  label = "Import / Export",
  hint = "Share profile settings as text.",
  icon = "Interface\\Icons\\INV_Misc_Note_06",
  order = 60,
  build = function(page)
    local content = page.content

    -- Export -------------------------------------------------------------
    local exportSection = CreateTransferSection(content, {
      title = "Export",
      text = "Generate a copyable string with the active profile's settings.",
    }, 300)

    local exportActions = Widgets.CreateSettingsGrid(content, nil, {
      {
        kind = "actions",
        buttons = {
          {
            text = "Export Active Profile",
            style = "primary",
            width = 170,
            onClick = function()
              local encoded = ns.Export:EncodeProfile(ActiveScope(), ns.DB:GetActiveProfileName())
              exportSection.editBox:SetText(encoded)
              exportSection.editBox:SetFocus()
              exportSection.editBox:HighlightText()
            end,
          },
        },
      },
    }, {
      hint = function()
        return string.format("Exports %s - %s.", ScopeLabel(ActiveScope()), tostring(ns.DB:GetActiveProfileName()))
      end,
    })

    -- Import -------------------------------------------------------------
    local importSection = CreateTransferSection(content, {
      title = "Import",
      text = "Paste an exported string, then import it as a new profile or replace the active profile.",
    }, 240)

    local function UIState()
      return ns.DB:GetCharacterRoot().ui
    end

    local importOptions = Widgets.CreateSettingsGrid(content, "Import Options", {
      {
        kind = "segment",
        label = "Import Scope",
        entries = scopeEntries,
        width = 96,
        get = function() return UIState().importTargetScope end,
        set = function(value) UIState().importTargetScope = value end,
      },
      {
        kind = "input",
        label = "New Profile Name",
        width = 170,
        get = function() return UIState().importProfileName or "Imported" end,
        set = function(text) UIState().importProfileName = ns.TrimString(text) end,
      },
      {
        kind = "actions",
        buttons = {
          {
            text = "Import As New",
            style = "success",
            width = 130,
            onClick = function()
              local result, err = ns.Export:Import(
                importSection.editBox:GetText(),
                UIState().importTargetScope,
                UIState().importProfileName,
                false
              )
              if not result then
                Report(err)
                return
              end
              Report(string.format("imported '%s' into %s scope.", result.profileName, result.scope))
              Widgets.NotifyChanged()
            end,
          },
          {
            text = "Replace Current",
            style = "danger",
            width = 130,
            onClick = function()
              local text = importSection.editBox:GetText()
              Widgets.ShowConfirmation({
                title = "Replace Profile",
                message = string.format("Replace '%s' with the imported settings?", tostring(ns.DB:GetActiveProfileName())),
                acceptText = "Replace",
                onAccept = function()
                  local result, err = ns.Export:Import(text, ActiveScope(), nil, true)
                  if not result then
                    Report(err)
                    return
                  end
                  Report(string.format("replaced current profile '%s'.", result.profileName))
                  Widgets.NotifyChanged()
                end,
              })
            end,
          },
        },
      },
    })

    page.sections = {
      { key = "export", label = "Export", body = Widgets.CreateStack(content, { exportSection, exportActions }, 10) },
      { key = "import", label = "Import", body = Widgets.CreateStack(content, { importSection, importOptions }) },
    }
  end,
})
