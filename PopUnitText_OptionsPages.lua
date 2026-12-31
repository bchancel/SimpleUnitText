local _, ns = ...

-- HUD settings pages: General, Player, Target and Secondary. Every getter and
-- setter reads/writes the active profile; page-level selectors (power type,
-- spec) only choose which saved override is being edited.

local Widgets = ns.ui.Widgets
local ColorOptions = ns.ui.ColorOptions
local ConfigWindow = ns.ui.ConfigWindow

local ALL_SPECS_KEY = "ALL"

local fontEntries = {
  { key = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", label = "Standard" },
  { key = "Fonts\\FRIZQT__.TTF", label = "Friz Quadrata" },
  { key = "Fonts\\ARIALN.TTF", label = "Arial Narrow" },
  { key = "Fonts\\MORPHEUS.TTF", label = "Morpheus" },
  { key = "Fonts\\skurri.ttf", label = "Skurri" },
}

local flagEntries = {
  { key = "", label = "None" },
  { key = "OUTLINE", label = "Outline" },
  { key = "THICKOUTLINE", label = "Thick Outline" },
  { key = "MONOCHROME", label = "Monochrome" },
  { key = "OUTLINE,MONOCHROME", label = "Outline + Mono" },
  { key = "THICKOUTLINE,MONOCHROME", label = "Thick + Mono" },
}

local playerHpColorEntries = {
  { key = "CLASS", label = "Class Color" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local targetHpColorEntries = {
  { key = "REACTION", label = "Reaction / Class" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local powerColorEntries = {
  { key = "POWER", label = "Power Color" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local nameColorEntries = {
  { key = "REACTION", label = "Reaction / Class" },
  { key = "FIXED", label = "Fixed Color" },
}

local secondaryValueModeEntries = {
  { key = "SCALED", label = "Scaled to Display Max" },
  { key = "ACTUAL", label = "Actual Count" },
}

local secondaryColorConfigEntries = {
  { key = "DEFAULT", label = "Default" },
  { key = "COMBO_POINTS", label = "Combo Points" },
  { key = "HOLY_POWER", label = "Holy Power" },
  { key = "CHI", label = "Chi" },
  { key = "SOUL_FRAGMENTS", label = "Soul Fragments" },
  { key = "SOUL_SHARDS", label = "Soul Shards" },
  { key = "ARCANE_CHARGES", label = "Arcane Charges" },
  { key = "ESSENCE", label = "Essence" },
  { key = "STAGGER", label = "Stagger" },
}

local playerPowerConfigEntries = {
  { key = "DEFAULT", label = "Default" },
  { key = "MANA", label = "Mana" },
  { key = "RAGE", label = "Rage" },
  { key = "ENERGY", label = "Energy" },
  { key = "FOCUS", label = "Focus" },
  { key = "RUNIC_POWER", label = "Runic Power" },
  { key = "LUNAR_POWER", label = "Astral Power" },
  { key = "MAELSTROM", label = "Maelstrom" },
  { key = "INSANITY", label = "Insanity" },
  { key = "FURY", label = "Fury" },
  { key = "PAIN", label = "Pain" },
}

local function GetProfile()
  return ns.DB:GetActiveProfile()
end

local function GetPlayerSpecEntries()
  local entries = {
    { key = ALL_SPECS_KEY, label = "All Specs" },
  }
  local _, _, classID = UnitClass("player")
  if classID and GetNumSpecializationsForClassID and GetSpecializationInfoForClassID then
    local specCount = GetNumSpecializationsForClassID(classID) or 0
    for specIndex = 1, specCount do
      local specID, name = GetSpecializationInfoForClassID(classID, specIndex)
      if specID and name then
        entries[#entries + 1] = { key = tostring(specID), label = name }
      end
    end
  else
    local currentSpecIndex = GetSpecialization and GetSpecialization()
    local specID, name
    if currentSpecIndex and GetSpecializationInfo then
      specID, name = GetSpecializationInfo(currentSpecIndex)
    end
    if specID and name then
      entries[#entries + 1] = { key = tostring(specID), label = name }
    end
  end
  return entries
end

local function GetSecondarySuggestedMaxValue(resourceMode)
  if resourceMode == "SOUL_FRAGMENTS" then
    local specIndex = GetSpecialization and GetSpecialization()
    local specID = specIndex and GetSpecializationInfo and GetSpecializationInfo(specIndex) or nil
    if specID == 1480 then
      local hasSoulGlutton = C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(1247534)
      return hasSoulGlutton and 35 or 50
    end
    return 6
  end
  local definitions = {
    COMBO_POINTS = 5,
    HOLY_POWER = 5,
    CHI = 6,
    SOUL_SHARDS = 5,
    ARCANE_CHARGES = 4,
    ESSENCE = 5,
  }
  return definitions[resourceMode]
end

local function NumberOr(text, fallback)
  return tonumber(text) or fallback
end

--------------------------------------------------------------------------------
-- Shared section builders
--------------------------------------------------------------------------------

local function CreateTextGrid(parent, title, getStyle)
  return Widgets.CreateSettingsGrid(parent, title, {
    {
      kind = "dropdown",
      label = "Font",
      entries = fontEntries,
      get = function() return getStyle().fontFile end,
      set = function(value) getStyle().fontFile = value end,
    },
    {
      kind = "range",
      label = "Size",
      min = 6,
      max = 96,
      step = 1,
      get = function() return getStyle().size end,
      set = function(text) getStyle().size = math.max(6, NumberOr(text, getStyle().size or 12)) end,
    },
    {
      kind = "dropdown",
      label = "Outline",
      entries = flagEntries,
      get = function() return getStyle().flags end,
      set = function(value) getStyle().flags = value end,
    },
  })
end

-- Text format preset + optional fade for one element (profile.elements).
local function CreateFormatGrid(parent, title, elementKey, listKey, withFade)
  local function Element()
    return GetProfile().elements[elementKey]
  end
  local entries = {
    {
      kind = "dropdown",
      label = "Text Format",
      width = 230,
      entries = function() return ns.Formats.GetPresetEntries(listKey) end,
      get = function() return Element().format end,
      set = function(value) Element().format = value end,
    },
  }
  if withFade then
    entries[#entries + 1] = {
      kind = "toggle",
      label = "Hide at Full Health",
      get = function() return Element().fadeAtFull end,
      set = function(checked) Element().fadeAtFull = checked end,
    }
  end
  return Widgets.CreateSettingsGrid(parent, title, entries, {
    hint = function()
      if Element().format == "MISSING" then
        return "Missing shows nothing while the unit is at full."
      end
      return ""
    end,
  })
end

-- Override editor helpers shared by player power types and secondary resources.
-- state holds the page-local selection (which saved override is being edited).
local function CreateOverrideAccess(state, getContainer, overridesKey, specOverridesKey, createFromBase)
  local access = {}

  function access.IsDefault()
    return state.configKey == "DEFAULT"
  end

  function access.Get(createIfMissing)
    if access.IsDefault() then
      return nil
    end
    local container = getContainer()
    if state.specKey ~= ALL_SPECS_KEY then
      container[specOverridesKey] = container[specOverridesKey] or {}
      container[specOverridesKey][state.configKey] = container[specOverridesKey][state.configKey] or {}
      local override = container[specOverridesKey][state.configKey][state.specKey]
      if type(override) ~= "table" and createIfMissing == true then
        local generic = container[overridesKey] and container[overridesKey][state.configKey] or nil
        override = type(generic) == "table" and ns.DeepCopy(generic) or createFromBase()
        container[specOverridesKey][state.configKey][state.specKey] = override
      end
      return override
    end

    container[overridesKey] = container[overridesKey] or {}
    local override = container[overridesKey][state.configKey]
    if type(override) ~= "table" and createIfMissing == true then
      override = createFromBase()
      container[overridesKey][state.configKey] = override
    end
    return override
  end

  return access
end

local function CreateOverrideSelectorGrid(parent, title, selectorLabel, state, configEntries, access, defaultNote)
  return Widgets.CreateSettingsGrid(parent, title, {
    {
      kind = "dropdown",
      label = selectorLabel,
      entries = configEntries,
      get = function() return state.configKey end,
      set = function(value) state.configKey = value or "DEFAULT" end,
    },
    {
      kind = "dropdown",
      label = "Spec",
      entries = GetPlayerSpecEntries,
      shown = function() return not access.IsDefault() end,
      get = function() return state.specKey end,
      set = function(value) state.specKey = value or ALL_SPECS_KEY end,
    },
    {
      kind = "toggle",
      label = "Use Override",
      shown = function() return not access.IsDefault() end,
      get = function()
        local override = access.Get(false)
        return override and override.enabled == true or false
      end,
      set = function(checked)
        local override = access.Get(true)
        if override then
          override.enabled = checked
        end
      end,
    },
  }, {
    hint = function()
      if access.IsDefault() then
        return defaultNote
      end
      local specLabel = state.specKey == ALL_SPECS_KEY and "All Specs" or Widgets.GetEntryLabel(GetPlayerSpecEntries, state.specKey)
      return "Editing " .. Widgets.GetEntryLabel(configEntries, state.configKey) .. " - " .. specLabel .. "."
    end,
  })
end

local function CreateColorProxy(state, access, getBase, baseKeys)
  return setmetatable({}, {
    __index = function(_, key)
      if state.configKey == "DEFAULT" then
        local baseKey = baseKeys[key]
        return baseKey and getBase()[baseKey] or nil
      end
      local override = access.Get(true)
      return override and override[key] or nil
    end,
    __newindex = function(_, key, value)
      if state.configKey == "DEFAULT" then
        local baseKey = baseKeys[key]
        if baseKey then
          getBase()[baseKey] = value
        end
        return
      end
      local override = access.Get(true)
      if override then
        override[key] = value
      end
    end,
  })
end

--------------------------------------------------------------------------------
-- General
--------------------------------------------------------------------------------

local function IsSecondaryEnabled()
  return ns.Layout.IsEnabled(GetProfile(), "secondary")
end

local function SetSecondaryEnabled(checked)
  ns.Layout.SetEnabled(GetProfile(), "secondary", checked)
end

local function VisibilityToggle(label, key)
  return {
    kind = "toggle",
    label = label,
    get = function() return GetProfile().visibility[key] end,
    set = function(checked) GetProfile().visibility[key] = checked end,
  }
end

local function AlphaRange(label, key)
  return {
    kind = "range",
    label = label,
    min = 0,
    max = 100,
    step = 5,
    get = function() return math.floor((GetProfile().visibility[key] or 1) * 100 + 0.5) end,
    set = function(text) GetProfile().visibility[key] = ns.Clamp(NumberOr(text, 100) / 100, 0, 1) end,
  }
end

local function Hud()
  return GetProfile().hud
end

ConfigWindow:RegisterPage({
  key = "general",
  label = "General",
  hint = "Which elements are shown, fade rules and text style.",
  icon = "Interface\\Icons\\INV_Misc_Gear_01",
  order = 10,
  build = function(page)
    local content = page.content

    local elements = Widgets.CreateSettingsGrid(content, "Elements", {
      VisibilityToggle("Show Player Health", "showPlayerHP"),
      VisibilityToggle("Show Player Power", "showPlayerPower"),
      VisibilityToggle("Show Player Shields", "showPlayerAbsorb"),
      VisibilityToggle("Show Target Name", "showTargetName"),
      VisibilityToggle("Show Target Health", "showTargetHP"),
      VisibilityToggle("Show Target Power", "showTargetPower"),
      { kind = "toggle", label = "Show Secondary Resource", get = IsSecondaryEnabled, set = SetSecondaryEnabled },
    })

    local fade = Widgets.CreateSettingsGrid(content, "Fade & Hide", {
      AlphaRange("In Combat %", "combatAlpha"),
      AlphaRange("Out of Combat %", "oocAlpha"),
      AlphaRange("Out of Combat, No Target %", "oocNoTargetAlpha"),
      VisibilityToggle("Hide in Vehicles", "hideInVehicle"),
      VisibilityToggle("Hide in Pet Battles", "hideInPetBattle"),
    }, {
      hint = "Applies to the whole HUD; the options window shows it at full opacity while unlocked. Health text can hide at full health (Player / Target > Health).",
    })

    local textStyle = Widgets.CreateSettingsGrid(content, "Text Style", {
      {
        kind = "toggle",
        label = "Font Shadow",
        get = function() return Hud().fontShadow end,
        set = function(checked) Hud().fontShadow = checked end,
      },
      {
        kind = "range",
        label = "Shadow Opacity %",
        min = 0,
        max = 100,
        step = 5,
        shown = function() return Hud().fontShadow == true end,
        get = function() return math.floor((Hud().shadowAlpha or 1) * 100 + 0.5) end,
        set = function(text) Hud().shadowAlpha = ns.Clamp(NumberOr(text, 100) / 100, 0, 1) end,
      },
      {
        kind = "input",
        label = "Shadow Offset X",
        width = 80,
        shown = function() return Hud().fontShadow == true end,
        get = function() return Hud().shadowOffsetX end,
        set = function(text) Hud().shadowOffsetX = ns.Clamp(NumberOr(text, 1), -5, 5) end,
      },
      {
        kind = "input",
        label = "Shadow Offset Y",
        width = 80,
        shown = function() return Hud().fontShadow == true end,
        get = function() return Hud().shadowOffsetY end,
        set = function(text) Hud().shadowOffsetY = ns.Clamp(NumberOr(text, -1), -5, 5) end,
      },
    })

    local status = Widgets.CreateSettingsGrid(content, "Status Text", {
      {
        kind = "toggle",
        label = "Dead / Ghost / Offline",
        get = function() return Hud().statusText end,
        set = function(checked) Hud().statusText = checked end,
      },
      {
        kind = "color",
        label = "Status Color",
        shown = function() return Hud().statusText == true end,
        get = function() return Hud().statusColor end,
        set = function(color) Hud().statusColor = color end,
      },
    }, {
      hint = "Replaces the health number with DEAD, GHOST or OFFLINE instead of a misleading 0.",
    })

    page.sections = {
      { key = "visibility", label = "Visibility", body = Widgets.CreateStack(content, { elements, fade }) },
      { key = "style", label = "Style", body = Widgets.CreateStack(content, { textStyle, status }) },
    }
  end,
})

--------------------------------------------------------------------------------
-- Player
--------------------------------------------------------------------------------

ConfigWindow:RegisterPage({
  key = "player",
  label = "Player",
  hint = "Player health and power text.",
  icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
  order = 20,
  build = function(page)
    local content = page.content
    local state = { configKey = "DEFAULT", specKey = ALL_SPECS_KEY }
    page.powerSelection = state

    local function Player()
      return GetProfile().player
    end

    local access = CreateOverrideAccess(state, Player, "powerOverrides", "powerSpecOverrides", function()
      local player = Player()
      local override = ns.DB:NewPlayerPowerOverrideConfig()
      override.textStyle = ns.DeepCopy(player.powerText)
      override.colorMode = player.powerColorMode
      override.fixedColor = ns.CopyColor(player.powerFixedColor)
      override.colorCurve = ns.DeepCopy(player.powerCurve)
      return override
    end)

    local colorProxy = CreateColorProxy(state, access, Player, {
      colorMode = "powerColorMode",
      fixedColor = "powerFixedColor",
      colorCurve = "powerCurve",
    })

    local healthBody = Widgets.CreateStack(content, {
      CreateFormatGrid(content, "Health Format", "playerHealth", "health", true),
      CreateTextGrid(content, "Health Text", function() return Player().hpText end),
      ColorOptions.CreateColorSection(content, "Health Color", playerHpColorEntries, Player, "hpColorMode", "hpFixedColor", "hpCurve"),
    })

    local powerBody = Widgets.CreateStack(content, {
      CreateFormatGrid(content, "Power Format", "playerPower", "playerPower", false),
      CreateOverrideSelectorGrid(content, "Edit Power Type", "Power Type", state, playerPowerConfigEntries, access, "Base settings for all power types."),
      CreateTextGrid(content, "Power Text", function()
        if access.IsDefault() then
          return Player().powerText
        end
        return access.Get(true).textStyle
      end),
      ColorOptions.CreateColorSection(content, "Power Color", powerColorEntries, function() return colorProxy end, "colorMode", "fixedColor", "colorCurve"),
    })

    local function Shields()
      return GetProfile().elements.playerAbsorb
    end
    local function ShieldsEnabled()
      return GetProfile().visibility.showPlayerAbsorb == true
    end
    local shieldGrid = Widgets.CreateSettingsGrid(content, "Shields", {
      VisibilityToggle("Show Shields", "showPlayerAbsorb"),
      {
        kind = "dropdown",
        label = "Text Format",
        width = 200,
        shown = ShieldsEnabled,
        entries = function() return ns.Formats.GetPresetEntries("absorb") end,
        get = function() return Shields().format end,
        set = function(value) Shields().format = value end,
      },
      {
        kind = "toggle",
        label = "Show Heal Absorbs",
        shown = ShieldsEnabled,
        get = function() return Shields().showHealAbsorb end,
        set = function(checked) Shields().showHealAbsorb = checked end,
      },
      {
        kind = "color",
        label = "Shield Color",
        shown = ShieldsEnabled,
        get = function() return Player().absorbColor end,
        set = function(color) Player().absorbColor = color end,
      },
      {
        kind = "color",
        label = "Heal Absorb Color",
        shown = function() return ShieldsEnabled() and Shields().showHealAbsorb == true end,
        get = function() return Player().healAbsorbColor end,
        set = function(color) Player().healAbsorbColor = color end,
      },
    }, {
      hint = "Damage absorbs as +amount, heal absorbs as -amount; empty while there is no shield.",
    })
    local shieldText = CreateTextGrid(content, "Shield Text", function() return Player().absorbText end)
    shieldText.shownFn = ShieldsEnabled

    page.sections = {
      { key = "health", label = "Health", body = healthBody },
      { key = "power", label = "Power", body = powerBody },
      { key = "shields", label = "Shields", body = Widgets.CreateStack(content, { shieldGrid, shieldText }) },
    }
  end,
})

--------------------------------------------------------------------------------
-- Target
--------------------------------------------------------------------------------

ConfigWindow:RegisterPage({
  key = "target",
  label = "Target",
  hint = "Target health and power text.",
  icon = "Interface\\Icons\\Ability_Hunter_SniperShot",
  order = 30,
  build = function(page)
    local content = page.content
    local function Target()
      return GetProfile().target
    end
    local function NameElement()
      return GetProfile().elements.targetName
    end

    page.sections = {
      {
        key = "health",
        label = "Health",
        body = Widgets.CreateStack(content, {
          CreateFormatGrid(content, "Health Format", "targetHealth", "health", true),
          CreateTextGrid(content, "Health Text", function() return Target().hpText end),
          ColorOptions.CreateColorSection(content, "Health Color", targetHpColorEntries, Target, "hpColorMode", "hpFixedColor", "hpCurve"),
        }),
      },
      {
        key = "power",
        label = "Power",
        body = Widgets.CreateStack(content, {
          CreateFormatGrid(content, "Power Format", "targetPower", "targetPower", false),
          CreateTextGrid(content, "Power Text", function() return Target().powerText end),
          ColorOptions.CreateColorSection(content, "Power Color", powerColorEntries, Target, "powerColorMode", "powerFixedColor", "powerCurve"),
        }),
      },
      {
        key = "name",
        label = "Name",
        body = Widgets.CreateStack(content, {
          Widgets.CreateSettingsGrid(content, "Name Line", {
            VisibilityToggle("Show Target Name", "showTargetName"),
            {
              kind = "range",
              label = "Max Width",
              min = 40,
              max = 600,
              step = 1,
              get = function() return NameElement().maxWidth end,
              set = function(text) NameElement().maxWidth = math.max(40, NumberOr(text, NameElement().maxWidth or 180)) end,
            },
            {
              kind = "toggle",
              label = "Show Level",
              get = function() return NameElement().showLevel end,
              set = function(checked) NameElement().showLevel = checked end,
            },
            {
              kind = "toggle",
              label = "Elite / Rare / Boss Marker",
              get = function() return NameElement().showClassification end,
              set = function(checked) NameElement().showClassification = checked end,
            },
            {
              kind = "dropdown",
              label = "Name Color",
              entries = nameColorEntries,
              get = function() return Target().nameColorMode end,
              set = function(value) Target().nameColorMode = value end,
            },
            {
              kind = "color",
              label = "Fixed Color",
              shown = function() return Target().nameColorMode == "FIXED" end,
              get = function() return Target().nameFixedColor end,
              set = function(color) Target().nameFixedColor = color end,
            },
          }, {
            hint = "Level first, then the name; long names are cut off at the max width. Markers: + elite, R rare, R+ rare elite, B boss.",
          }),
          CreateTextGrid(content, "Name Text", function() return Target().nameText end),
        }),
      },
    }
  end,
})

--------------------------------------------------------------------------------
-- Secondary resource
--------------------------------------------------------------------------------

ConfigWindow:RegisterPage({
  key = "secondary",
  label = "Secondary",
  hint = "Combo points, holy power, chi, soul shards and fragments, arcane charges, essence, stagger.",
  icon = "Interface\\Icons\\INV_Misc_Gem_Pearl_05",
  order = 40,
  build = function(page)
    local content = page.content
    local state = { configKey = "DEFAULT", specKey = ALL_SPECS_KEY }
    page.colorSelection = state

    local function Secondary()
      return GetProfile().secondary
    end

    local access = CreateOverrideAccess(state, Secondary, "colorOverrides", "colorSpecOverrides", function()
      local secondary = Secondary()
      local override = ns.DB:NewSecondaryColorOverrideConfig()
      override.colorMode = secondary.colorMode
      override.fixedColor = ns.CopyColor(secondary.fixedColor)
      override.colorCurve = ns.DeepCopy(secondary.colorCurve)
      return override
    end)

    local colorProxy = CreateColorProxy(state, access, Secondary, {
      colorMode = "colorMode",
      fixedColor = "fixedColor",
      colorCurve = "colorCurve",
    })

    -- General tab ----------------------------------------------------------
    local enableGrid = Widgets.CreateSettingsGrid(content, "Secondary Resource", {
      { kind = "toggle", label = "Show Secondary Resource", get = IsSecondaryEnabled, set = SetSecondaryEnabled },
    }, {
      hint = function()
        return IsSecondaryEnabled() and "" or "Enable the secondary resource to configure its display, color and text."
      end,
    })

    local displayGrid = Widgets.CreateSettingsGrid(content, "Display", {
      {
        kind = "dropdown",
        label = "Resource Display",
        width = 190,
        entries = function() return ns.secondaryResourceEntries end,
        get = function() return Secondary().resourceMode end,
        set = function(value)
          Secondary().resourceMode = value
          local suggestedMax = GetSecondarySuggestedMaxValue(value)
          if suggestedMax then
            Secondary().maxValue = suggestedMax
          end
        end,
      },
      {
        kind = "dropdown",
        label = "Value Mode",
        width = 190,
        shown = function() return Secondary().resourceMode ~= "STAGGER" end,
        entries = secondaryValueModeEntries,
        get = function() return Secondary().valueMode end,
        set = function(value) Secondary().valueMode = value end,
      },
      {
        kind = "input",
        label = "Display Max",
        width = 70,
        shown = function() return Secondary().valueMode ~= "ACTUAL" end,
        get = function() return Secondary().maxValue end,
        set = function(text) Secondary().maxValue = math.max(1, NumberOr(text, Secondary().maxValue or 5)) end,
      },
      {
        kind = "toggle",
        label = "Show \" / Max\"",
        shown = function() return Secondary().resourceMode ~= "STAGGER" end,
        get = function() return Secondary().showMax end,
        set = function(checked) Secondary().showMax = checked end,
      },
      {
        kind = "toggle",
        label = "Hide When Inactive / Wrong Form",
        get = function() return Secondary().hideWhenInactive end,
        set = function(checked) Secondary().hideWhenInactive = checked end,
      },
      {
        kind = "toggle",
        label = "Show Label",
        get = function() return Secondary().showLabel end,
        set = function(checked) Secondary().showLabel = checked end,
      },
    })
    displayGrid.shownFn = IsSecondaryEnabled
    displayGrid.hintText = function()
      if Secondary().valueMode == "ACTUAL" then
        return "Shows the real count. Position, size and background are on the Layout page."
      end
      return "Scaled maps the resource onto 0 - Display Max (pre-v4 behavior). Position, size and background are on the Layout page."
    end
    if not displayGrid.hint then
      displayGrid.hint = Widgets.CreateLabel(displayGrid, "", "bodySmall", "textMuted")
      displayGrid.hint:SetJustifyV("TOP")
    end

    -- Graphics tab ---------------------------------------------------------
    local function Art()
      return Secondary().graphics
    end
    local function StyleIs(...)
      for index = 1, select("#", ...) do
        if Art().style == select(index, ...) then
          return true
        end
      end
      return false
    end
    local function HasGraphics()
      return IsSecondaryEnabled() and ns.SecondaryGraphics.GetStyle(Art()) ~= nil
    end
    local function ArtNumber(label, key, min, max, step, shown)
      return {
        kind = "range", label = label, min = min, max = max, step = step, shown = shown,
        get = function() return Art()[key] end,
        set = function(text) Art()[key] = ns.Clamp(NumberOr(text, Art()[key]), min, max) end,
      }
    end
    local function ArtColor(label, key, shown)
      return {
        kind = "color", label = label, shown = shown,
        get = function() return Art()[key] end,
        set = function(color) Art()[key] = color end,
      }
    end
    local function ArtToggle(label, key, shown)
      return {
        kind = "toggle", label = label, shown = shown,
        get = function() return Art()[key] end,
        set = function(checked) Art()[key] = checked end,
      }
    end
    local function HasFillColors() return Art().fillColorMode ~= "BASE" end

    local styleGrid = Widgets.CreateSettingsGrid(content, "Style", {
      {
        kind = "dropdown",
        label = "Style",
        width = 190,
        entries = ns.SecondaryGraphics.STYLE_ENTRIES,
        get = function() return Art().style end,
        set = function(value) Art().style = value end,
      },
      {
        kind = "button",
        label = "Preview",
        shown = HasGraphics,
        text = function() return ns.Addon:IsSecondaryTestRunning() and "Stop Test" or "Test Fill" end,
        onClick = function()
          ns.Addon:SetSecondaryTest(not ns.Addon:IsSecondaryTestRunning())
          page:Refresh()
        end,
      },
    }, {
      hint = function()
        return HasGraphics() and "Test Fill counts up and holds at full until you stop it or close this window."
          or "Choose a style to draw a shape for each point instead of a number."
      end,
    })
    local shapeGrid = Widgets.CreateSettingsGrid(content, "Shape", {
      ArtNumber("Size", "size", 8, 80, 1),
      ArtNumber("Spacing", "spacing", 0, 40, 1, function() return not StyleIs("BAR") end),
      ArtNumber("Width %", "width", 30, 300, 5, function() return StyleIs("BLOCKS", "SLANTED", "BAR", "PIPS") end),
      ArtNumber("Arc Radius", "arcRadius", 40, 400, 5, function() return StyleIs("ARC") end),
      {
        kind = "dropdown",
        label = "Rotation",
        width = 170,
        entries = ns.SecondaryGraphics.ROTATION_ENTRIES,
        get = function() return Art().rotation end,
        set = function(value) Art().rotation = value end,
      },
      ArtToggle("Show Number", "showNumber", function() return not StyleIs("PIPS") end),
      ArtColor("Empty Color", "emptyColor"),
    }, { shown = HasGraphics })
    local fillGrid = Widgets.CreateSettingsGrid(content, "Color As It Fills", {
      {
        kind = "dropdown",
        label = "Change Color",
        width = 190,
        entries = ns.SecondaryGraphics.FILL_COLOR_ENTRIES,
        get = function() return Art().fillColorMode end,
        set = function(value) Art().fillColorMode = value end,
      },
      ArtColor("First Point", "lowColor", HasFillColors),
      ArtColor("Halfway", "midColor", HasFillColors),
      ArtColor("Last Point", "highColor", HasFillColors),
    }, { shown = HasGraphics })
    local fullGrid = Widgets.CreateSettingsGrid(content, "When Full", {
      ArtToggle("Flash When Full", "flashFull"),
      ArtColor("Flash Color", "flashColor", function() return Art().flashFull == true end),
      ArtNumber("Pulse Seconds", "flashSpeed", 0.1, 2, 0.05, function() return Art().flashFull == true end),
      ArtToggle("Recolor When Full", "recolorFull"),
      ArtColor("Full Color", "fullColor", function() return Art().recolorFull == true end),
    }, { shown = HasGraphics })

    -- Color tab ------------------------------------------------------------
    local colorBody = Widgets.CreateStack(content, {
      CreateOverrideSelectorGrid(content, "Edit Type", "Resource", state, secondaryColorConfigEntries, access, "Base settings for all secondary resources."),
      ColorOptions.CreateColorSection(content, "Color", {
        { key = "POWER", label = "Power Color" },
        { key = "FIXED", label = "Fixed Color" },
        { key = "CURVE", label = "Color Curve" },
      }, function() return colorProxy end, "colorMode", "fixedColor", "colorCurve"),
    })

    -- Text tab -------------------------------------------------------------
    local labelGrid = CreateTextGrid(content, "Label Text", function() return Secondary().labelStyle end)
    labelGrid.shownFn = function()
      return Secondary().showLabel == true
    end
    local valueGrid = CreateTextGrid(content, "Value Text", function() return Secondary().valueStyle end)

    page.sections = {
      { key = "general", label = "General", body = Widgets.CreateStack(content, { enableGrid, displayGrid }) },
      { key = "graphics", label = "Graphics", enabled = IsSecondaryEnabled, body = Widgets.CreateStack(content, { styleGrid, shapeGrid, fillGrid, fullGrid }) },
      { key = "color", label = "Color", enabled = IsSecondaryEnabled, body = colorBody },
      { key = "text", label = "Text", enabled = IsSecondaryEnabled, body = Widgets.CreateStack(content, { labelGrid, valueGrid }) },
    }
  end,
})
