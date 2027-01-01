local _, ns = ...

-- HUD settings pages: General, Player, Target and Secondary. Every getter and
-- setter reads/writes the active profile; page-level selectors (power type,
-- spec) only choose which saved override is being edited.

local Widgets = ns.ui.Widgets
local ColorOptions = ns.ui.ColorOptions
local ConfigWindow = ns.ui.ConfigWindow

local ALL_SPECS_KEY = "ALL"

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

local function ComboClass(state)
  if state.configKey == "COMBO_POINTS" and (state.specKey == "DRUID" or state.specKey == "ROGUE") then
    return state.specKey
  end
end

local function GetPlayerSpecEntries(combo)
  local entries = {
    { key = ALL_SPECS_KEY, label = "All Specs" },
  }
  if combo then
    entries[#entries + 1] = { key = "DRUID", label = "All Druid" }
    entries[#entries + 1] = { key = "ROGUE", label = "All Rogue" }
  end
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
      kind = "font",
      label = "Font",
      inherit = true,
      getStyle = getStyle,
      get = function() return ns.Fonts.Choice(getStyle()) end,
      set = function(value)
        local style = getStyle()
        style.fontFile = value ~= "DEFAULT" and value or nil
        style.fontPinned = value ~= "DEFAULT" or nil
      end,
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
    local container = getContainer(createIfMissing)
    if state.specKey ~= ALL_SPECS_KEY then
      local bySpec = container[specOverridesKey] and container[specOverridesKey][state.configKey]
      local override = bySpec and bySpec[state.specKey]
      if type(override) ~= "table" and createIfMissing == true then
        local generic = container[overridesKey] and container[overridesKey][state.configKey]
        if state.configKey == "COMBO_POINTS" and not ComboClass(state) then
          local _, class = UnitClass("player")
          local classOverride = bySpec and bySpec[class]
          if classOverride and classOverride.enabled then generic = classOverride end
        end
        override = type(generic) == "table" and ns.DeepCopy(generic) or createFromBase()
        if state.configKey == "COMBO_POINTS" then override.enabled = false end
        container[specOverridesKey] = container[specOverridesKey] or {}
        container[specOverridesKey][state.configKey] = bySpec or {}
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

local function OverrideEntries(selectorLabel, state, configEntries, access)
  return {
    {
      kind = "dropdown",
      label = selectorLabel,
      entries = configEntries,
      get = function() return state.configKey end,
      set = function(value)
        if ComboClass(state) and value ~= state.configKey then state.specKey = ALL_SPECS_KEY end
        state.configKey = value or "DEFAULT"
      end,
    },
    {
      kind = "dropdown",
      label = "Spec",
      entries = function() return GetPlayerSpecEntries(state.configKey == "COMBO_POINTS") end,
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
  }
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
  hint = "Choose what to show, when to fade it and how text looks.",
  icon = "General",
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
        kind = "font",
        label = "Global Font",
        get = function() return Hud().fontFile end,
        set = function(value) Hud().fontFile = value end,
      },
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
  icon = "Player",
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

    page.previewOverride = function() return access.Get(false) end
    local healthBody = Widgets.CreateStack(content, {
      CreateFormatGrid(content, "Health Format", "playerHealth", "health", true),
      CreateTextGrid(content, "Health Text", function() return Player().hpText end),
      ColorOptions.CreateColorSection(content, "Health Color", playerHpColorEntries, Player, "hpColorMode", "hpFixedColor", "hpCurve"),
    })

    local powerBody = Widgets.CreateStack(content, {
      CreateFormatGrid(content, "Power Format", "playerPower", "playerPower", false),
      Widgets.CreateSettingsGrid(content, "Edit Power Type", OverrideEntries("Power Type", state, playerPowerConfigEntries, access)),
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
  icon = "Target",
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
  hint = "Customize the resource display for your class and specialization.",
  icon = "Secondary",
  order = 40,
  build = function(page)
    local content = page.content
    local state = { configKey = "DEFAULT", specKey = ALL_SPECS_KEY }
    page.colorSelection = state

    local function Secondary()
      return GetProfile().secondary
    end

    local function ColorOwner(create)
      return ns.DB:GetSecondaryForClass(ComboClass(state), create)
    end
    local access = CreateOverrideAccess(state, ColorOwner, "colorOverrides", "colorSpecOverrides", function()
      local secondary = ColorOwner()
      local override = ns.DB:NewSecondaryColorOverrideConfig()
      override.colorMode = secondary.colorMode
      override.fixedColor = ns.CopyColor(secondary.fixedColor)
      override.colorCurve = ns.DeepCopy(secondary.colorCurve)
      override.useBreakpoints = secondary.useBreakpoints
      override.pointBehavior = secondary.pointBehavior
      if secondary.breakpoints then override.breakpoints = ns.DeepCopy(secondary.breakpoints) end
      return override
    end)

    local function Colors(edit)
      local override = access.Get(edit)
      if override then return override end
      local owner = ColorOwner()
      if state.specKey ~= ALL_SPECS_KEY then
        local bySpec = owner.colorSpecOverrides[state.configKey]
        local class = bySpec and bySpec[ns.DB:GetPlayerClassToken()]
        if not ComboClass(state) and class and class.enabled then return class end
        return owner.colorOverrides[state.configKey] or owner
      end
      return owner
    end
    page.previewOverride = function() return Colors(false) end
    page.previewFillDefaults = function() return ColorOwner().graphics end
    page.suggestedMax = function(token)
      if token == "COMBO_POINTS" then
        local _, class = UnitClass("player")
        local otherClass = page.activeSectionKey == "style" and ComboClass(state) and state.specKey ~= class
        local cap = not otherClass and ns.Addon.GetComboPointMax and ns.Addon:GetComboPointMax()
        if cap then return cap end
        return GetSecondarySuggestedMaxValue(token), true
      end
      return GetSecondarySuggestedMaxValue(token)
    end
    -- General tab ----------------------------------------------------------
    local enableGrid = Widgets.CreateSettingsGrid(content, "Secondary Resource", {
      { kind = "toggle", label = "Show Secondary Resource", get = IsSecondaryEnabled, set = SetSecondaryEnabled },
    }, {
      hint = function()
        return IsSecondaryEnabled() and "" or "Enable the secondary resource to configure its display, color and text."
      end,
    })

    local function CanShowUnspent()
      local mode = Secondary().resourceMode
      return Secondary().hideWhenInactive == true and select(2, UnitClass("player")) == "DRUID"
        and (mode == "AUTO" or mode == "COMBO_POINTS")
    end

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
        label = "Show Unspent Points Outside Cat Form",
        shown = CanShowUnspent,
        get = function() return Secondary().showUnspentComboPoints end,
        set = function(checked) Secondary().showUnspentComboPoints = checked end,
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
      if CanShowUnspent() then
        return "Enable Show Unspent Points to keep earned points visible in Bear Form and other forms until they run out. Cat Form is unchanged."
      end
      if Secondary().valueMode == "ACTUAL" then
        return "Shows the real count. Position, size and background are on the Layout page."
      end
      return "Scaled maps the resource onto 0 - Display Max (pre-v4 behavior). Position, size and background are on the Layout page."
    end
    if not displayGrid.hint then
      displayGrid.hint = Widgets.CreateLabel(displayGrid, "", "bodySmall", "textMuted")
      displayGrid.hint:SetJustifyV("TOP")
    end

    -- Style tab ---------------------------------------------------------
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

    local styleGrid = Widgets.CreateSettingsGrid(content, "Style", {
      {
        kind = "dropdown",
        label = "Style",
        width = 190,
        entries = ns.SecondaryGraphics.STYLE_ENTRIES,
        get = function() return Art().style end,
        set = function(value)
          Art().style = value
          if not HasGraphics() and ns.Addon:IsSecondaryTestRunning() then ns.Addon:SetSecondaryTest(false) end
        end,
      },
      {
        kind = "button",
        label = "Preview",
        shown = HasGraphics,
        text = function() return ns.Addon:IsSecondaryTestRunning() and "Stop Test" or "Test Fill" end,
        onClick = function()
          local start = not ns.Addon:IsSecondaryTestRunning()
          if start then ns.DB:GetConfigWindowState().previewCollapsed = false end
          ns.Addon:SetSecondaryTest(start)
          ConfigWindow:Refresh()
        end,
      },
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
    local fullGrid = Widgets.CreateSettingsGrid(content, "When Full", {
      ArtToggle("Flash When Full", "flashFull"),
      ArtColor("Flash Color", "flashColor", function() return Art().flashFull == true end),
      ArtNumber("Pulse Seconds", "flashSpeed", 0.1, 2, 0.05, function() return Art().flashFull == true end),
      ArtToggle("Recolor When Full", "recolorFull"),
      ArtColor("Full Color", "fullColor", function() return Art().recolorFull == true end),
    }, { shown = HasGraphics })

    -- Resource color ------------------------------------------------------------
    local graphics = ns.SecondaryGraphics
    local function ColorToken()
      local token = state.configKey
      if token == "DEFAULT" then token = Secondary().resourceMode end
      if token == "AUTO" and ns.Addon.ResolveAutoResource then token = ns.Addon:ResolveAutoResource() end
      return token
    end
    local function CanFill()
      return HasGraphics() and ColorToken() ~= "STAGGER"
    end
    local function Mode()
      if CanFill() and graphics.UsesBreakpoints(ColorOwner().graphics, Colors()) then return "BREAKPOINTS" end
      return Colors().colorMode
    end
    local function Breakpoint(label, key)
      return {
        kind = "color", label = label,
        shown = function() return Mode() == "BREAKPOINTS" end,
        get = function() return (Colors().breakpoints or ColorOwner().graphics)[key] end,
        set = function(color)
          local colors = Colors(true)
          if not colors.breakpoints then
            local art = ColorOwner().graphics
            colors.breakpoints = { lowColor = ns.CopyColor(art.lowColor), midColor = ns.CopyColor(art.midColor),
              highColor = ns.CopyColor(art.highColor) }
          end
          colors.breakpoints[key] = ns.CopyColor(color)
        end,
      }
    end
    local function Modes()
      local entries = {
        { key = "POWER", label = "Power Color" },
        { key = "FIXED", label = "Fixed Color" },
        { key = "CURVE", label = "Color Curve" },
      }
      if CanFill() then entries[#entries + 1] = { key = "BREAKPOINTS", label = "Fixed Breakpoints" } end
      return entries
    end
    local colorBody = ColorOptions.CreateColorSection(content, "Color", Modes, Colors, "colorMode", "fixedColor", "colorCurve",
      OverrideEntries("Resource", state, secondaryColorConfigEntries, access), {
        getMode = Mode,
        setMode = function(value)
          local colors = Colors(true)
          if CanFill() then colors.useBreakpoints = value == "BREAKPOINTS" end
          if value ~= "BREAKPOINTS" then colors.colorMode = value end
        end,
        entries = {
          {
            kind = "dropdown", label = "Change Color", width = 190,
            entries = graphics.FILL_COLOR_ENTRIES,
            shown = function() return CanFill() and (Mode() == "CURVE" or Mode() == "BREAKPOINTS") end,
            get = function() return graphics.PointBehavior(ColorOwner().graphics, Colors()) end,
            set = function(value) Colors(true).pointBehavior = value end,
          },
          Breakpoint("First Point", "lowColor"), Breakpoint("Halfway", "midColor"), Breakpoint("Last Point", "highColor"),
        },
        getCap = function()
          if ColorToken() == "COMBO_POINTS" then return page.suggestedMax("COMBO_POINTS") end
        end,
      })

    -- Text styles -------------------------------------------------------------
    local labelGrid = CreateTextGrid(content, "Label Text", function() return Secondary().labelStyle end)
    labelGrid.shownFn = function()
      return Secondary().showLabel == true
    end
    local valueGrid = CreateTextGrid(content, "Value Text", function() return Secondary().valueStyle end)
    valueGrid.shownFn = function()
      local style = ns.SecondaryGraphics.GetStyle(Art())
      return not style or style.number == true or Art().showNumber == true
    end

    page.sections = {
      { key = "general", label = "General", body = Widgets.CreateStack(content, { enableGrid, displayGrid }) },
      { key = "style", label = "Style", enabled = IsSecondaryEnabled,
        body = Widgets.CreateStack(content, {
          styleGrid, shapeGrid, labelGrid, valueGrid, colorBody, fullGrid,
        }) },
    }
  end,
})
