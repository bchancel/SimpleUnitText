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

local justifyEntries = {
  { key = "LEFT", label = "Left" },
  { key = "RIGHT", label = "Right" },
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

local secondaryColorConfigEntries = {
  { key = "DEFAULT", label = "Default" },
  { key = "COMBO_POINTS", label = "Combo Points" },
  { key = "HOLY_POWER", label = "Holy Power" },
  { key = "CHI", label = "Chi" },
  { key = "SOUL_FRAGMENTS", label = "Soul Fragments" },
  { key = "SOUL_SHARDS", label = "Soul Shards" },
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

-- Position entries shared by the main HUD and the secondary window.
local function CreatePositionEntries(getAnchor, limits)
  return {
    {
      kind = "range",
      label = "Background %",
      min = 0,
      max = 100,
      step = 1,
      get = function() return math.floor((getAnchor().bgAlpha or 0) * 100 + 0.5) end,
      set = function(text) getAnchor().bgAlpha = ns.Clamp(NumberOr(text, 0) / 100, 0, 1) end,
    },
    {
      kind = "dropdown",
      label = "Anchor",
      entries = ns.Anchors.GetTargetList(),
      get = function() return getAnchor().relativeTo end,
      set = function(value) getAnchor().relativeTo = value end,
    },
    {
      kind = "input",
      label = "Custom Global",
      width = 170,
      shown = function() return getAnchor().relativeTo == "CUSTOM" end,
      get = function() return getAnchor().customRelativeTo or "" end,
      set = function(text) getAnchor().customRelativeTo = ns.TrimString(text) end,
    },
    {
      kind = "dropdown",
      label = "Anchor Point",
      entries = ns.Anchors.GetPointList(),
      get = function() return getAnchor().point end,
      set = function(value) getAnchor().point = value end,
    },
    {
      kind = "dropdown",
      label = "Relative Point",
      entries = ns.Anchors.GetPointList(),
      get = function() return getAnchor().relativePoint end,
      set = function(value) getAnchor().relativePoint = value end,
    },
    {
      kind = "input",
      label = "Offset X",
      width = 80,
      get = function() return getAnchor().x end,
      set = function(text) getAnchor().x = math.floor(NumberOr(text, getAnchor().x or 0)) end,
    },
    {
      kind = "input",
      label = "Offset Y",
      width = 80,
      get = function() return getAnchor().y end,
      set = function(text) getAnchor().y = math.floor(NumberOr(text, getAnchor().y or 0)) end,
    },
    {
      kind = "range",
      label = "Width",
      min = limits.minWidth,
      max = limits.maxWidth,
      step = 1,
      get = function() return getAnchor().width end,
      set = function(text) getAnchor().width = math.max(limits.minWidth, NumberOr(text, getAnchor().width or limits.defaultWidth)) end,
    },
    {
      kind = "range",
      label = "Height",
      min = limits.minHeight,
      max = limits.maxHeight,
      step = 1,
      get = function() return getAnchor().height end,
      set = function(text) getAnchor().height = math.max(limits.minHeight, NumberOr(text, getAnchor().height or limits.defaultHeight)) end,
    },
  }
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
  local profile = GetProfile()
  return profile.visibility.showSecondary == true and profile.secondary.enabled == true
end

local function SetSecondaryEnabled(checked)
  local profile = GetProfile()
  -- secondary.enabled is the per-class switch (class layer); keep the
  -- account-wide visibility flag on so other classes keep their choice.
  if checked then
    profile.visibility.showSecondary = true
  end
  profile.secondary.enabled = checked
end

local function VisibilityToggle(label, key)
  return {
    kind = "toggle",
    label = label,
    get = function() return GetProfile().visibility[key] end,
    set = function(checked) GetProfile().visibility[key] = checked end,
  }
end

ConfigWindow:RegisterPage({
  key = "general",
  label = "General",
  hint = "HUD visibility, position and spacing.",
  icon = "Interface\\Icons\\INV_Misc_Gear_01",
  order = 10,
  build = function(page)
    local content = page.content

    local visibility = Widgets.CreateSettingsGrid(content, "Visibility", {
      VisibilityToggle("Show Player Health", "showPlayerHP"),
      VisibilityToggle("Show Player Power", "showPlayerPower"),
      VisibilityToggle("Show Target Health", "showTargetHP"),
      VisibilityToggle("Show Target Power", "showTargetPower"),
      { kind = "toggle", label = "Show Secondary Resource", get = IsSecondaryEnabled, set = SetSecondaryEnabled },
    })

    local function MainFrame()
      return GetProfile().mainFrame
    end
    local frameEntries = CreatePositionEntries(MainFrame, {
      minWidth = 280, maxWidth = 1600, defaultWidth = 520,
      minHeight = 100, maxHeight = 800, defaultHeight = 160,
    })
    frameEntries[#frameEntries + 1] = {
      kind = "button",
      label = "Main HUD Position",
      text = "Reset Position",
      width = 130,
      onClick = function()
        local defaults = ns.DB:NewDefaultProfile()
        GetProfile().mainFrame = ns.DeepCopy(defaults.mainFrame)
        Widgets.NotifyChanged()
      end,
    }
    local frameGrid = Widgets.CreateSettingsGrid(content, "Frame", frameEntries)

    local function LayoutValue(key)
      return GetProfile().layout[key]
    end
    local spacingGrid = Widgets.CreateSettingsGrid(content, "Spacing & Alignment", {
      {
        kind = "range", label = "Player / Target Gap", min = 0, max = 200, step = 1,
        get = function() return LayoutValue("gap") end,
        set = function(text) GetProfile().layout.gap = math.max(0, NumberOr(text, LayoutValue("gap") or 8)) end,
      },
      {
        kind = "range", label = "Player Health to Power", min = 0, max = 100, step = 1,
        get = function() return LayoutValue("pLineGap") end,
        set = function(text) GetProfile().layout.pLineGap = math.max(0, NumberOr(text, LayoutValue("pLineGap") or 10)) end,
      },
      {
        kind = "range", label = "Target Health to Power", min = 0, max = 100, step = 1,
        get = function() return LayoutValue("tLineGap") end,
        set = function(text) GetProfile().layout.tLineGap = math.max(0, NumberOr(text, LayoutValue("tLineGap") or 0)) end,
      },
      {
        kind = "input", label = "Target Offset X", width = 80,
        get = function() return LayoutValue("targetOffsetX") end,
        set = function(text) GetProfile().layout.targetOffsetX = math.floor(NumberOr(text, LayoutValue("targetOffsetX") or 0)) end,
      },
      {
        kind = "input", label = "Target Offset Y", width = 80,
        get = function() return LayoutValue("targetOffsetY") end,
        set = function(text) GetProfile().layout.targetOffsetY = math.floor(NumberOr(text, LayoutValue("targetOffsetY") or 0)) end,
      },
      {
        kind = "dropdown", label = "Player Power Align", entries = justifyEntries,
        get = function() return LayoutValue("playerPowerJustify") end,
        set = function(value) GetProfile().layout.playerPowerJustify = value end,
      },
      {
        kind = "dropdown", label = "Target Power Align", entries = justifyEntries,
        get = function() return LayoutValue("targetPowerJustify") end,
        set = function(value) GetProfile().layout.targetPowerJustify = value end,
      },
    })

    page.sections = {
      { key = "visibility", label = "Visibility", body = Widgets.CreateStack(content, { visibility }) },
      { key = "layout", label = "Layout", body = Widgets.CreateStack(content, { frameGrid, spacingGrid }) },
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
      CreateTextGrid(content, "Health Text", function() return Player().hpText end),
      ColorOptions.CreateColorSection(content, "Health Color", playerHpColorEntries, Player, "hpColorMode", "hpFixedColor", "hpCurve"),
    })

    local powerBody = Widgets.CreateStack(content, {
      CreateOverrideSelectorGrid(content, "Edit Power Type", "Power Type", state, playerPowerConfigEntries, access, "Base settings for all power types."),
      CreateTextGrid(content, "Power Text", function()
        if access.IsDefault() then
          return Player().powerText
        end
        return access.Get(true).textStyle
      end),
      ColorOptions.CreateColorSection(content, "Power Color", powerColorEntries, function() return colorProxy end, "colorMode", "fixedColor", "colorCurve"),
    })

    page.sections = {
      { key = "health", label = "Health", body = healthBody },
      { key = "power", label = "Power", body = powerBody },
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

    page.sections = {
      {
        key = "health",
        label = "Health",
        body = Widgets.CreateStack(content, {
          CreateTextGrid(content, "Health Text", function() return Target().hpText end),
          ColorOptions.CreateColorSection(content, "Health Color", targetHpColorEntries, Target, "hpColorMode", "hpFixedColor", "hpCurve"),
        }),
      },
      {
        key = "power",
        label = "Power",
        body = Widgets.CreateStack(content, {
          CreateTextGrid(content, "Power Text", function() return Target().powerText end),
          ColorOptions.CreateColorSection(content, "Power Color", powerColorEntries, Target, "powerColorMode", "powerFixedColor", "powerCurve"),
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
  hint = "Combo points, holy power, chi, soul shards and fragments.",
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
        kind = "input",
        label = "Display Max",
        width = 70,
        get = function() return Secondary().maxValue end,
        set = function(text) Secondary().maxValue = math.max(1, NumberOr(text, Secondary().maxValue or 5)) end,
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

    local positionEntries = CreatePositionEntries(Secondary, {
      minWidth = 90, maxWidth = 800, defaultWidth = 180,
      minHeight = 40, maxHeight = 400, defaultHeight = 78,
    })
    positionEntries[#positionEntries + 1] = {
      kind = "button",
      label = "Secondary Position",
      text = "Reset Position",
      width = 130,
      onClick = function()
        local defaults = ns.DB:NewDefaultProfile()
        local current = Secondary()
        current.point = defaults.secondary.point
        current.relativeTo = defaults.secondary.relativeTo
        current.customRelativeTo = defaults.secondary.customRelativeTo
        current.relativePoint = defaults.secondary.relativePoint
        current.x = defaults.secondary.x
        current.y = defaults.secondary.y
        current.width = defaults.secondary.width
        current.height = defaults.secondary.height
        Widgets.NotifyChanged()
      end,
    }
    local positionGrid = Widgets.CreateSettingsGrid(content, "Position", positionEntries)
    positionGrid.shownFn = IsSecondaryEnabled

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
      { key = "general", label = "General", body = Widgets.CreateStack(content, { enableGrid, displayGrid, positionGrid }) },
      { key = "color", label = "Color", enabled = IsSecondaryEnabled, body = colorBody },
      { key = "text", label = "Text", enabled = IsSecondaryEnabled, body = Widgets.CreateStack(content, { labelGrid, valueGrid }) },
    }
  end,
})
