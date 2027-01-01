local _, ns = ...

ns.DB = ns.DB or {}
local DB = ns.DB

local DEFAULT_PROFILE_NAME = "Default"

ns.DEFAULT_PROFILE_NAME = DEFAULT_PROFILE_NAME
ns.PROFILE_SCOPE_GLOBAL = "global"
ns.PROFILE_SCOPE_CHARACTER = "character"

-- Profile layers. In the global (account) scope the active view is composed
-- from the selected account profile plus the account-wide class layer for the
-- logged-in class. The character scope is an explicit, full per-character
-- override and ignores the class layer.
ns.PROFILE_LAYER_ACCOUNT = "account"
ns.PROFILE_LAYER_CLASS = "class"
ns.PROFILE_LAYER_CHARACTER = "character"

-- Top-level profile sections owned by the class layer. Everything else
-- (fonts, anchors, health/power text, visibility) comes from the account
-- profile. Keep this list to whole top-level sections so edit routing stays a
-- simple table-identity check.
local CLASS_PROFILE_SECTIONS = { "secondary" }
local CLASS_SECTION_SET = {}
for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
  CLASS_SECTION_SET[sectionKey] = true
end

local DB_VERSION = 5
ns.DB_VERSION = DB_VERSION

local function NewTextStyle(size, fontFile, flags)
  return {
    fontFile = fontFile,
    size = size or 12,
    flags = flags or "OUTLINE",
  }
end

local function NewCurveDefinition(points, curveType, inputMode, valueRangeMax)
  return {
    curveType = curveType or "Linear",
    inputMode = inputMode == "VALUE" and "VALUE" or "PERCENT",
    valueRangeMax = math.max(1, tonumber(valueRangeMax) or 100),
    points = ns.DeepCopy(points or {}),
  }
end

local defaultHealthCurvePoints = {
  { value = 0, color = ns.MakeColor(0.92, 0.14, 0.14, 1) },
  { value = 35, color = ns.MakeColor(0.95, 0.80, 0.18, 1) },
  { value = 70, color = ns.MakeColor(0.20, 0.92, 0.36, 1) },
  { value = 100, color = ns.MakeColor(0.12, 1.00, 0.18, 1) },
}

local defaultManaCurvePoints = {
  { value = 0, color = ns.MakeColor(0.12, 0.34, 0.85, 1) },
  { value = 40, color = ns.MakeColor(0.10, 0.62, 1.00, 1) },
  { value = 80, color = ns.MakeColor(0.42, 0.86, 1.00, 1) },
  { value = 100, color = ns.MakeColor(0.86, 0.96, 1.00, 1) },
}

-- style TEXT keeps the plain number; the other styles draw one shape per
-- point. Legacy fillColorMode seeds useBreakpoints and pointBehavior when
-- a resource or specialization has not selected them explicitly.
local function NewSecondaryGraphics()
  return {
    style = "TEXT",
    size = 24,
    width = 100, -- percent, stretchable styles only
    spacing = 5,
    arcRadius = 130,
    rotation = 0, -- clockwise: 0, 90, 180 or 270
    showNumber = false,
    emptyColor = ns.MakeColor(0.12, 0.13, 0.15, 0.8),
    fillColorMode = "BASE",
    lowColor = ns.MakeColor(0.25, 0.85, 0.45, 1),
    midColor = ns.MakeColor(1.00, 0.82, 0.20, 1),
    highColor = ns.MakeColor(1.00, 0.30, 0.20, 1),
    recolorFull = false,
    fullColor = ns.MakeColor(1.00, 0.60, 0.24, 1),
    flashFull = false,
    flashColor = ns.MakeColor(1, 1, 1, 1),
    flashSpeed = 0.5, -- seconds per pulse
  }
end

function DB:NewPlayerPowerOverrideConfig()
  return {
    enabled = false,
    textStyle = NewTextStyle(34, nil, "OUTLINE"),
    colorMode = "POWER",
    fixedColor = ns.MakeColor(0.12, 0.62, 1.00, 1),
    colorCurve = NewCurveDefinition(defaultManaCurvePoints, "Linear"),
  }
end

function DB:NewSecondaryColorOverrideConfig()
  return {
    enabled = false,
    colorMode = "POWER",
    fixedColor = ns.MakeColor(1, 1, 1, 1),
    colorCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
  }
end

function DB:NewHudConfig()
  return {
    locked = false,
    scale = 1,
    snap = true,
    snapDistance = 10,
    fontFile = "STANDARD",
    fontShadow = false,
    shadowOffsetX = 1,
    shadowOffsetY = -1,
    shadowAlpha = 1,
    statusText = false,
    statusColor = ns.MakeColor(0.62, 0.62, 0.62, 1),
  }
end

function DB:NewDefaultProfile()
  local secondaryAnchor = ns.Layout.NewDefaultSecondaryAnchor()
  return {
    visibility = {
      showPlayerHP = true,
      showPlayerPower = true,
      showPlayerAbsorb = false,
      showTargetName = false,
      showTargetHP = true,
      showTargetPower = true,
      showSecondary = false,
      -- Fade rules (1 = fully visible). Public game state only.
      combatAlpha = 1,
      oocAlpha = 1,
      oocNoTargetAlpha = 1,
      hideInVehicle = false,
      hideInPetBattle = false,
    },
    -- Account-wide HUD settings: one lock for every element window, snapping,
    -- global scale, font shadow and dead/ghost/offline status text.
    hud = self:NewHudConfig(),
    -- Per-element window anchors and display options (see PopUnitText_Layout.lua).
    elements = ns.Layout.NewDefaultElements(),
    secondary = {
      enabled = false,
      point = secondaryAnchor.point,
      relativeTo = secondaryAnchor.relativeTo,
      customRelativeTo = secondaryAnchor.customRelativeTo,
      relativePoint = secondaryAnchor.relativePoint,
      x = secondaryAnchor.x,
      y = secondaryAnchor.y,
      width = 180,
      height = 78,
      bgAlpha = 0.0,
      resourceMode = "AUTO",
      maxValue = 5,
      -- ACTUAL shows the real count; SCALED remaps onto 0..maxValue (the
      -- pre-v5 default, kept as an opt-in). showMax appends " / max".
      valueMode = "ACTUAL",
      showMax = false,
      hideWhenInactive = false,
      showUnspentComboPoints = false,
      showLabel = true,
      colorMode = "POWER",
      fixedColor = ns.MakeColor(1, 1, 1, 1),
      colorCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      colorOverrides = {},
      colorSpecOverrides = {},
      -- Orbs, blocks, ... (PopUnitText_SecondaryGraphics.lua).
      graphics = NewSecondaryGraphics(),
      labelStyle = NewTextStyle(12, nil, "OUTLINE"),
      valueStyle = NewTextStyle(28, nil, "OUTLINE"),
    },
    player = {
      hpText = NewTextStyle(44, nil, "OUTLINE"),
      powerText = NewTextStyle(34, nil, "OUTLINE"),
      absorbText = NewTextStyle(15, nil, "OUTLINE"),
      hpColorMode = "CLASS",
      hpFixedColor = ns.MakeColor(1, 1, 1, 1),
      hpCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      powerColorMode = "POWER",
      powerFixedColor = ns.MakeColor(0.12, 0.62, 1.00, 1),
      powerCurve = NewCurveDefinition(defaultManaCurvePoints, "Linear"),
      powerOverrides = {},
      powerSpecOverrides = {},
      absorbColor = ns.MakeColor(1.00, 0.86, 0.40, 1),
      healAbsorbColor = ns.MakeColor(0.95, 0.32, 0.32, 1),
    },
    target = {
      hpText = NewTextStyle(22, nil, "OUTLINE"),
      powerText = NewTextStyle(16, nil, "OUTLINE"),
      nameText = NewTextStyle(14, nil, "OUTLINE"),
      hpColorMode = "REACTION",
      hpFixedColor = ns.MakeColor(1, 0, 0, 1),
      hpCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      powerColorMode = "POWER",
      powerFixedColor = ns.MakeColor(0.12, 0.62, 1.00, 1),
      powerCurve = NewCurveDefinition(defaultManaCurvePoints, "Linear"),
      nameColorMode = "REACTION",
      nameFixedColor = ns.MakeColor(1, 1, 1, 1),
    },
  }
end

function DB:NewGlobalRoot()
  return {
    version = DB_VERSION,
    globalProfiles = {
      [DEFAULT_PROFILE_NAME] = self:NewDefaultProfile(),
    },
    -- Account-wide class layer, keyed by class file token (ROGUE, MAGE, ...).
    -- Each entry holds only CLASS_PROFILE_SECTIONS.
    classProfiles = {},
    classLayerEnabled = true,
    exports = {},
  }
end

function DB:NewCharacterRoot()
  return {
    version = DB_VERSION,
    scope = ns.PROFILE_SCOPE_GLOBAL,
    globalProfile = DEFAULT_PROFILE_NAME,
    charProfile = DEFAULT_PROFILE_NAME,
    charProfiles = {
      [DEFAULT_PROFILE_NAME] = self:NewDefaultProfile(),
    },
    ui = {
      configWindow = {
        point = "CENTER",
        relativeTo = "UIParent",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = 1000,
        height = 590,
        scale = 1,
      },
      selectedPage = "general",
      importTargetScope = ns.PROFILE_SCOPE_CHARACTER,
      importProfileName = "Imported",
    },
  }
end

local function ApplyStyleMigration(size, fontFile)
  return NewTextStyle(size, fontFile or "Fonts\\FRIZQT__.TTF", "OUTLINE")
end

local function MigratePowerSection(section)
  if type(section) ~= "table" then
    return
  end

  if section.powerColorMode == nil then
    section.powerColorMode = section.manaColorMode or "POWER"
  end
  if type(section.powerFixedColor) ~= "table" then
    section.powerFixedColor = ns.CopyColor(section.manaFixedColor or ns.MakeColor(0.12, 0.62, 1.00, 1))
  end
  if type(section.powerCurve) ~= "table" then
    section.powerCurve = ns.DeepCopy(section.manaCurve or NewCurveDefinition(defaultManaCurvePoints, "Linear"))
  end

  section.manaColorMode = nil
  section.manaFixedColor = nil
  section.manaCurve = nil
end

local function NormalizePlayerPowerOverrides(profile)
  if type(profile) ~= "table" or type(profile.player) ~= "table" then
    return
  end

  profile.player.powerOverrides = profile.player.powerOverrides or {}
  for token, override in pairs(profile.player.powerOverrides) do
    if type(token) ~= "string" then
      profile.player.powerOverrides[token] = nil
    elseif type(override) ~= "table" then
      profile.player.powerOverrides[token] = DB:NewPlayerPowerOverrideConfig()
    else
      ns.MergeDefaults(override, DB:NewPlayerPowerOverrideConfig())
    end
  end
end

local function NormalizeSpecOverrides(specOverrides, factory)
  if type(specOverrides) ~= "table" then
    return
  end

  for token, overridesBySpec in pairs(specOverrides) do
    if type(token) ~= "string" or type(overridesBySpec) ~= "table" then
      specOverrides[token] = nil
    else
      local normalizedBySpec = {}
      for specID, override in pairs(overridesBySpec) do
        local normalizedSpecID = tostring(tonumber(specID) or ns.TrimString(specID))
        if normalizedSpecID ~= "" then
          if type(override) ~= "table" then
            normalizedBySpec[normalizedSpecID] = factory()
          else
            ns.MergeDefaults(override, factory())
            normalizedBySpec[normalizedSpecID] = override
          end
        end
      end
      specOverrides[token] = normalizedBySpec
    end
  end
end

local function NormalizePlayerPowerSpecOverrides(profile)
  if type(profile) ~= "table" or type(profile.player) ~= "table" then
    return
  end

  profile.player.powerSpecOverrides = profile.player.powerSpecOverrides or {}
  NormalizeSpecOverrides(profile.player.powerSpecOverrides, function()
    return DB:NewPlayerPowerOverrideConfig()
  end)
end

local function NormalizeSecondaryColorOverrides(profile)
  if type(profile) ~= "table" or type(profile.secondary) ~= "table" then
    return
  end

  profile.secondary.colorOverrides = profile.secondary.colorOverrides or {}
  for token, override in pairs(profile.secondary.colorOverrides) do
    if type(token) ~= "string" then
      profile.secondary.colorOverrides[token] = nil
    elseif type(override) ~= "table" then
      profile.secondary.colorOverrides[token] = DB:NewSecondaryColorOverrideConfig()
    else
      ns.MergeDefaults(override, DB:NewSecondaryColorOverrideConfig())
    end
  end
end

local function NormalizeSecondaryColorSpecOverrides(profile)
  if type(profile) ~= "table" or type(profile.secondary) ~= "table" then
    return
  end

  profile.secondary.colorSpecOverrides = profile.secondary.colorSpecOverrides or {}
  NormalizeSpecOverrides(profile.secondary.colorSpecOverrides, function()
    return DB:NewSecondaryColorOverrideConfig()
  end)
end

local VALID_JUSTIFY = { LEFT = true, CENTER = true, RIGHT = true }

local function NormalizeElements(profile)
  for _, definition in ipairs(ns.Layout.ELEMENTS) do
    local element = definition.key ~= "secondary" and profile.elements[definition.key] or nil
    if type(element) == "table" then
      if definition.presetList then
        element.format = ns.Formats.NormalizePreset(definition.presetList, element.format)
      end
      if not VALID_JUSTIFY[element.justify] then
        element.justify = ns.Layout.NewElementSettings(definition.key).justify
      end
      element.width = math.max(0, tonumber(element.width) or 0)
      element.x = tonumber(element.x) or 0
      element.y = tonumber(element.y) or 0
    end
  end
  if profile.secondary.valueMode ~= "SCALED" then
    profile.secondary.valueMode = "ACTUAL"
  end
  profile.hud.scale = ns.Clamp(profile.hud.scale or 1, 0.5, 2)
  profile.hud.snapDistance = ns.Clamp(profile.hud.snapDistance or 10, 0, 40)
end

-- v3 -> v4: converts the single main-frame layout (main frame anchor, gaps,
-- line gaps, target offset, justify, Blizzard-frame anchoring) into
-- per-element anchors that reproduce the old on-screen positions, grouped
-- under the player health element. A profile without an `elements` section
-- is pre-v4; afterwards the section exists, so this is idempotent. Missing
-- legacy fields (export strings omit defaults) use the old defaults.
function DB:MigrateLegacyLayout(profile)
  if type(profile) ~= "table" or type(profile.elements) == "table" then
    return false
  end

  local mainFrame = type(profile.mainFrame) == "table" and profile.mainFrame or {}
  local layout = type(profile.layout) == "table" and profile.layout or {}
  local elements, geometry = ns.Layout.BuildElementsFromLegacy(mainFrame, layout)
  profile.elements = elements

  if type(profile.hud) ~= "table" then
    profile.hud = {}
  end
  if profile.hud.locked == nil then
    -- One Lock HUD toggle now covers every element; the old toggle wrote the
    -- main frame and the secondary window together.
    profile.hud.locked = mainFrame.locked == true
  end

  if type(profile.secondary) ~= "table" then
    profile.secondary = {}
  end
  ns.Layout.ConvertLegacySecondaryAnchor(profile.secondary, geometry, true)

  profile.mainFrame = nil
  profile.layout = nil
  return true
end

local function NormalizeProfile(profile)
  if type(profile) ~= "table" then
    profile = DB:NewDefaultProfile()
  end

  DB:MigrateLegacyLayout(profile)
  ns.MergeDefaults(profile, DB:NewDefaultProfile())
  NormalizeElements(profile)
  MigratePowerSection(profile.player)
  MigratePowerSection(profile.target)
  NormalizePlayerPowerOverrides(profile)
  NormalizePlayerPowerSpecOverrides(profile)
  NormalizeSecondaryColorOverrides(profile)
  NormalizeSecondaryColorSpecOverrides(profile)
  return profile
end

-- A class layer is a partial profile holding only CLASS_PROFILE_SECTIONS.
local function NormalizeClassLayer(layer, defaults)
  defaults = defaults or DB:NewDefaultProfile()
  for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
    if type(layer[sectionKey]) ~= "table" then
      layer[sectionKey] = ns.DeepCopy(defaults[sectionKey])
    else
      ns.MergeDefaults(layer[sectionKey], defaults[sectionKey])
    end
  end
  NormalizeSecondaryColorOverrides(layer)
  NormalizeSecondaryColorSpecOverrides(layer)
  return layer
end

function DB:ImportLegacyProfile(legacyProfile)
  local profile = self:NewDefaultProfile()
  local legacy = type(legacyProfile) == "table" and legacyProfile or {}

  profile.visibility.showPlayerHP = legacy.showPlayerHP ~= false
  profile.visibility.showPlayerPower = legacy.showPlayerPower ~= false
  profile.visibility.showTargetHP = legacy.showTargetHP ~= false
  profile.visibility.showTargetPower = legacy.showTargetPower ~= false
  profile.visibility.showSecondary = false

  -- Rebuild the pre-v4 layout fields, then convert them like any v3 profile.
  local mainFrame = ns.DeepCopy(ns.Layout.LEGACY_MAIN_FRAME)
  local layout = ns.DeepCopy(ns.Layout.LEGACY_LAYOUT)
  layout.gap = tonumber(legacy.gap) or layout.gap
  layout.pLineGap = tonumber(legacy.pLineGap) or layout.pLineGap
  layout.tLineGap = tonumber(legacy.tLineGap) or layout.tLineGap
  layout.targetOffsetX = tonumber(legacy.targetOffsetX) or layout.targetOffsetX
  layout.targetOffsetY = tonumber(legacy.targetOffsetY) or layout.targetOffsetY
  layout.playerPowerJustify = legacy.playerPowerJustify == "LEFT" and "LEFT" or "RIGHT"
  layout.targetPowerJustify = legacy.targetPowerJustify == "RIGHT" and "RIGHT" or "LEFT"

  mainFrame.x = tonumber(legacy.frameX) or mainFrame.x
  mainFrame.y = tonumber(legacy.frameY) or mainFrame.y
  mainFrame.locked = legacy.lockFrame == true
  mainFrame.bgAlpha = tonumber(legacy.bgAlpha) or mainFrame.bgAlpha

  profile.elements = nil
  profile.hud.locked = nil
  profile.mainFrame = mainFrame
  profile.layout = layout
  for field, value in pairs(ns.Layout.LEGACY_SECONDARY_ANCHOR) do
    profile.secondary[field] = value
  end
  self:MigrateLegacyLayout(profile)

  profile.player.hpText = ApplyStyleMigration(tonumber(legacy.fontPHp) or profile.player.hpText.size, legacy.fontPathPHp)
  profile.player.powerText = ApplyStyleMigration(tonumber(legacy.fontPPow) or profile.player.powerText.size, legacy.fontPathPPow)
  profile.target.hpText = ApplyStyleMigration(tonumber(legacy.fontTHp) or profile.target.hpText.size, legacy.fontPathTHp)
  profile.target.powerText = ApplyStyleMigration(tonumber(legacy.fontTPow) or profile.target.powerText.size, legacy.fontPathTPow)

  if legacy.useClassColor == false then
    profile.player.hpColorMode = "FIXED"
  else
    profile.player.hpColorMode = "CLASS"
  end

  profile.player.hpFixedColor = ns.CopyColor(legacy.playerHpColor)
  return profile
end

local function LooksLikeLegacyRoot(root)
  if type(root) ~= "table" then
    return false
  end
  if (tonumber(root.version) or 0) >= 2 and type(root.globalProfiles) == "table" then
    return false
  end
  return root.frameX ~= nil
    or root.frameY ~= nil
    or root.lockFrame ~= nil
    or root.fontPHp ~= nil
    or type(root.profiles) == "table"
end

local function NormalizeProfileName(name)
  name = ns.TrimString(name)
  if name == "" then
    return nil
  end
  return name
end

local function GetPlayerClassToken()
  if type(UnitClass) ~= "function" then
    return nil
  end
  local _, classToken = UnitClass("player")
  if type(classToken) ~= "string" or classToken == "" then
    return nil
  end
  return classToken
end

-- Cached composite view of the active profile. Built at settings/login/scope
-- change time only; ordinary reads return the cached table. Never stored in
-- SavedVariables (it shares section tables with the stored layers).
local resolved = nil

-- Writes top-level section reassignments made on the composite view (for
-- example `profile.mainFrame = DeepCopy(defaults.mainFrame)`) back to the
-- layer that owns that section. Nested edits already land in the owning layer
-- because the view shares section tables by reference.
local function SyncResolved()
  local state = resolved
  if not (state and state.classLayer) then
    return
  end

  for sectionKey, value in pairs(state.profile) do
    if CLASS_SECTION_SET[sectionKey] then
      if state.classLayer[sectionKey] ~= value then
        state.classLayer[sectionKey] = value
      end
    elseif state.account[sectionKey] ~= value then
      state.account[sectionKey] = value
    end
  end
end

local function InvalidateResolved()
  SyncResolved()
  resolved = nil
end

-- Creates the class layer for classToken if it does not exist yet, seeded
-- from the given account profile (the "account default" fallback) so a new
-- class starts from exactly what the account profile showed before.
local function SeedClassLayer(globalRoot, classToken, seedProfile)
  globalRoot.classProfiles = type(globalRoot.classProfiles) == "table" and globalRoot.classProfiles or {}
  local layer = globalRoot.classProfiles[classToken]
  if type(layer) == "table" then
    return layer, false
  end

  local defaults = DB:NewDefaultProfile()
  layer = {}
  for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
    local source = type(seedProfile) == "table" and seedProfile[sectionKey] or nil
    layer[sectionKey] = ns.DeepCopy(type(source) == "table" and source or defaults[sectionKey])
  end
  NormalizeClassLayer(layer, defaults)
  globalRoot.classProfiles[classToken] = layer
  return layer, true
end

local LAYOUT_V4 = 4
local SECONDARY_ACTUAL_V5 = 5

-- v4 -> v5: with Auto Detect, one display max is shared by whatever resource
-- the class uses, so a seeded max from another resource (e.g. 6 Chi copied to
-- a druid) stretched 5 combo points onto 0..6. Auto-detected resources now
-- show the actual count. An explicitly chosen resource keeps SCALED, since its
-- display max was set for that resource on purpose. Stored values only, no
-- resource values are read. Idempotent.
function DB:MigrateSecondaryValueMode(secondary)
  if type(secondary) ~= "table" then
    return
  end
  local autoDetect = secondary.resourceMode == nil or secondary.resourceMode == "AUTO"
  if autoDetect then
    secondary.valueMode = "ACTUAL"
  elseif secondary.valueMode == nil then
    secondary.valueMode = "SCALED"
  end
end

-- Keeps a copy of every pre-v4 layout (main frame + gaps, class secondary
-- anchors) in the SavedVariables root, never in profiles or exports, so the
-- v4 conversion loses nothing even if the addon is rolled back.
local function BackupLegacyLayouts(root, containerKey, classProfiles)
  if type(root) ~= "table" or type(root.layoutBackupV3) == "table" then
    return
  end
  local backup = { profiles = {}, classSecondary = {} }
  local any = false
  for name, profile in pairs(type(root[containerKey]) == "table" and root[containerKey] or {}) do
    if type(profile) == "table" and type(profile.elements) ~= "table"
      and (type(profile.mainFrame) == "table" or type(profile.layout) == "table")
    then
      local secondaryAnchor = {}
      if type(profile.secondary) == "table" then
        for _, field in ipairs(ns.Layout.ANCHOR_FIELDS) do
          secondaryAnchor[field] = profile.secondary[field]
        end
        secondaryAnchor.locked = profile.secondary.locked
      end
      backup.profiles[name] = {
        mainFrame = ns.DeepCopy(profile.mainFrame),
        layout = ns.DeepCopy(profile.layout),
        secondary = secondaryAnchor,
      }
      any = true
    end
  end
  for classToken, layer in pairs(classProfiles or {}) do
    if type(layer) == "table" and type(layer.secondary) == "table" and layer.secondary.relativeTo == "SimpleUnitTextFrame" then
      local secondaryAnchor = {}
      for _, field in ipairs(ns.Layout.ANCHOR_FIELDS) do
        secondaryAnchor[field] = layer.secondary[field]
      end
      backup.classSecondary[classToken] = secondaryAnchor
      any = true
    end
  end
  if any then
    root.layoutBackupV3 = backup
  end
end

-- v3 -> v4 for the class layers: their secondary anchor may reference the
-- old main frame. Class layers are shared by every account profile, so the
-- conversion uses the account profile this (first upgraded) character uses
-- as the geometry reference. Idempotent: converted anchors no longer
-- reference the old frame.
function DB:MigrateClassLayersToV4(globalRoot, referenceProfile)
  local reference = type(referenceProfile) == "table" and referenceProfile or {}
  local geometry = ns.Layout.LegacyGeometry(reference.mainFrame, reference.layout)
  for _, classToken in ipairs(ns.SortedKeys(globalRoot.classProfiles or {})) do
    local layer = globalRoot.classProfiles[classToken]
    if type(layer) == "table" and type(layer.secondary) == "table" then
      ns.Layout.ConvertLegacySecondaryAnchor(layer.secondary, geometry, false)
    end
  end
end

-- v2 -> v3: add the account-wide class layer. Existing global and character
-- profiles are left untouched (their class-owned sections stay stored and act
-- as the seed for classes that have no class layer yet). Idempotent.
function DB:MigrateGlobalRoot(globalRoot)
  if type(globalRoot.classProfiles) ~= "table" then
    globalRoot.classProfiles = {}
  end
  if globalRoot.classLayerEnabled == nil then
    globalRoot.classLayerEnabled = true
  end

  local defaults = nil
  for _, classToken in ipairs(ns.SortedKeys(globalRoot.classProfiles)) do
    local layer = globalRoot.classProfiles[classToken]
    if type(classToken) ~= "string" or classToken == "" or type(layer) ~= "table" then
      globalRoot.classProfiles[classToken] = nil
    else
      defaults = defaults or self:NewDefaultProfile()
      NormalizeClassLayer(layer, defaults)
    end
  end

  if (tonumber(globalRoot.version) or 0) < DB_VERSION then
    globalRoot.version = DB_VERSION
  end
end

-- Per character: the first login after the upgrade seeds this character's
-- class layer from the account profile it was using, so the HUD looks exactly
-- as it did before. A class layer that already exists (another character of
-- the class migrated first) is never overwritten. Idempotent.
function DB:MigrateCharacterRoot(charRoot, globalRoot, classToken)
  if (tonumber(charRoot.version) or 0) >= DB_VERSION then
    return
  end

  if classToken and charRoot.scope ~= ns.PROFILE_SCOPE_CHARACTER and globalRoot.classLayerEnabled ~= false then
    SeedClassLayer(globalRoot, classToken, globalRoot.globalProfiles[charRoot.globalProfile])
  end
  charRoot.version = DB_VERSION
end

function DB:Initialize()
  resolved = nil
  PopUnitTextDB = PopUnitTextDB or {}
  PopUnitTextCharDB = PopUnitTextCharDB or {}

  if LooksLikeLegacyRoot(PopUnitTextDB) then
    local legacyRoot = PopUnitTextDB
    local migrated = self:NewGlobalRoot()

    if type(legacyRoot.profiles) == "table" then
      migrated.globalProfiles = {}
      for profileName, legacyProfile in pairs(legacyRoot.profiles) do
        local normalizedName = NormalizeProfileName(profileName) or DEFAULT_PROFILE_NAME
        migrated.globalProfiles[normalizedName] = self:ImportLegacyProfile(legacyProfile)
      end
      if next(migrated.globalProfiles) == nil then
        migrated.globalProfiles[DEFAULT_PROFILE_NAME] = self:NewDefaultProfile()
      end
    else
      migrated.globalProfiles[DEFAULT_PROFILE_NAME] = self:ImportLegacyProfile(legacyRoot)
    end

    PopUnitTextDB = migrated

    local migratedCharacterRoot = self:NewCharacterRoot()
    local activeProfile = NormalizeProfileName(legacyRoot.activeProfile) or DEFAULT_PROFILE_NAME
    if migrated.globalProfiles[activeProfile] then
      migratedCharacterRoot.globalProfile = activeProfile
    end
    PopUnitTextCharDB = migratedCharacterRoot
  end

  if type(PopUnitTextDB.globalProfiles) ~= "table" then
    PopUnitTextDB = self:NewGlobalRoot()
  end

  if type(PopUnitTextCharDB.charProfiles) ~= "table" then
    -- A brand-new character root has nothing to migrate; its class layer is
    -- resolved (and seeded if needed) on first use.
    PopUnitTextCharDB = self:NewCharacterRoot()
  end

  -- v3 -> v4 layout conversion. Must run before the root MergeDefaults
  -- below: the root defaults contain a default "Default" profile, and merging
  -- it first would give a stored v3 "Default" profile v4 element defaults and
  -- skip its conversion. Backup and class layers first (they read the old
  -- main frame), then every stored profile's own layout.
  if (tonumber(PopUnitTextDB.version) or 0) < LAYOUT_V4 then
    BackupLegacyLayouts(PopUnitTextDB, "globalProfiles", PopUnitTextDB.classProfiles)
    local profiles = PopUnitTextDB.globalProfiles
    if type(PopUnitTextDB.classProfiles) == "table" then
      self:MigrateClassLayersToV4(PopUnitTextDB, profiles[PopUnitTextCharDB.globalProfile] or profiles[DEFAULT_PROFILE_NAME])
    end
  end
  if (tonumber(PopUnitTextCharDB.version) or 0) < LAYOUT_V4 then
    BackupLegacyLayouts(PopUnitTextCharDB, "charProfiles", nil)
  end
  for _, profile in pairs(PopUnitTextDB.globalProfiles) do
    self:MigrateLegacyLayout(profile)
  end
  for _, profile in pairs(PopUnitTextCharDB.charProfiles) do
    self:MigrateLegacyLayout(profile)
  end

  -- v4 -> v5 secondary value mode, before MergeDefaults fills in the new
  -- ACTUAL default (an explicit resource without a stored mode stays SCALED).
  if (tonumber(PopUnitTextDB.version) or 0) < SECONDARY_ACTUAL_V5 then
    for _, profile in pairs(PopUnitTextDB.globalProfiles) do
      self:MigrateSecondaryValueMode(type(profile) == "table" and profile.secondary)
    end
    for _, layer in pairs(type(PopUnitTextDB.classProfiles) == "table" and PopUnitTextDB.classProfiles or {}) do
      self:MigrateSecondaryValueMode(type(layer) == "table" and layer.secondary)
    end
  end
  if (tonumber(PopUnitTextCharDB.version) or 0) < SECONDARY_ACTUAL_V5 then
    for _, profile in pairs(PopUnitTextCharDB.charProfiles) do
      self:MigrateSecondaryValueMode(type(profile) == "table" and profile.secondary)
    end
  end

  -- MergeDefaults never overwrites an existing `version`, so the explicit
  -- migrations below still see where stored roots came from.
  ns.MergeDefaults(PopUnitTextDB, self:NewGlobalRoot())
  ns.MergeDefaults(PopUnitTextCharDB, self:NewCharacterRoot())

  for _, profileName in ipairs(ns.SortedKeys(PopUnitTextDB.globalProfiles)) do
    NormalizeProfile(PopUnitTextDB.globalProfiles[profileName])
  end

  for _, profileName in ipairs(ns.SortedKeys(PopUnitTextCharDB.charProfiles)) do
    NormalizeProfile(PopUnitTextCharDB.charProfiles[profileName])
  end

  local globalProfileName = PopUnitTextCharDB.globalProfile
  if type(PopUnitTextDB.globalProfiles[globalProfileName]) ~= "table" then
    PopUnitTextCharDB.globalProfile = DEFAULT_PROFILE_NAME
  end

  local charProfileName = PopUnitTextCharDB.charProfile
  if type(PopUnitTextCharDB.charProfiles[charProfileName]) ~= "table" then
    PopUnitTextCharDB.charProfile = DEFAULT_PROFILE_NAME
  end

  if PopUnitTextCharDB.scope ~= ns.PROFILE_SCOPE_CHARACTER then
    PopUnitTextCharDB.scope = ns.PROFILE_SCOPE_GLOBAL
  end

  if type(PopUnitTextDB.globalProfiles[PopUnitTextCharDB.globalProfile]) ~= "table" then
    PopUnitTextDB.globalProfiles[PopUnitTextCharDB.globalProfile] = self:NewDefaultProfile()
  end

  self:MigrateGlobalRoot(PopUnitTextDB)
  self:MigrateCharacterRoot(PopUnitTextCharDB, PopUnitTextDB, GetPlayerClassToken())
end

function DB:EnsureInitialized()
  local defaultCharacterRoot = nil
  local needsGlobal = type(PopUnitTextDB) ~= "table" or type(PopUnitTextDB.globalProfiles) ~= "table"
  local needsCharacter = type(PopUnitTextCharDB) ~= "table" or type(PopUnitTextCharDB.charProfiles) ~= "table"

  -- SavedVariables are assigned after this file runs, so an older stored
  -- layout is detected (and migrated once) on first access.
  if needsGlobal or needsCharacter
    or (tonumber(PopUnitTextDB.version) or 0) < DB_VERSION
    or (tonumber(PopUnitTextCharDB.version) or 0) < DB_VERSION
  then
    self:Initialize()
  end

  if type(PopUnitTextDB.globalProfiles) ~= "table" then
    PopUnitTextDB.globalProfiles = self:NewGlobalRoot().globalProfiles
  end

  if type(PopUnitTextDB.classProfiles) ~= "table" then
    PopUnitTextDB.classProfiles = {}
  end

  if type(PopUnitTextCharDB.charProfiles) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    PopUnitTextCharDB.charProfiles = defaultCharacterRoot.charProfiles
  end

  if type(PopUnitTextCharDB.ui) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    PopUnitTextCharDB.ui = defaultCharacterRoot.ui
  end

  if type(PopUnitTextCharDB.ui.configWindow) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    PopUnitTextCharDB.ui.configWindow = defaultCharacterRoot.ui.configWindow
  end

  if type(PopUnitTextCharDB.ui.selectedPage) ~= "string" then
    PopUnitTextCharDB.ui.selectedPage = "general"
  end

  if type(PopUnitTextCharDB.ui.importTargetScope) ~= "string" then
    PopUnitTextCharDB.ui.importTargetScope = ns.PROFILE_SCOPE_CHARACTER
  end

  if type(PopUnitTextCharDB.ui.importProfileName) ~= "string" then
    PopUnitTextCharDB.ui.importProfileName = "Imported"
  end

  if type(PopUnitTextCharDB.globalProfile) ~= "string" then
    PopUnitTextCharDB.globalProfile = DEFAULT_PROFILE_NAME
  end

  if type(PopUnitTextCharDB.charProfile) ~= "string" then
    PopUnitTextCharDB.charProfile = DEFAULT_PROFILE_NAME
  end
end

function DB:GetGlobalRoot()
  self:EnsureInitialized()
  return PopUnitTextDB
end

function DB:GetCharacterRoot()
  self:EnsureInitialized()
  return PopUnitTextCharDB
end

function DB:GetConfigWindowState()
  return self:GetCharacterRoot().ui.configWindow
end

function DB:GetProfileContainer(scope)
  self:EnsureInitialized()
  if scope == ns.PROFILE_SCOPE_CHARACTER then
    local charRoot = self:GetCharacterRoot()
    charRoot.charProfiles = charRoot.charProfiles or self:NewCharacterRoot().charProfiles
    return charRoot.charProfiles
  end
  local globalRoot = self:GetGlobalRoot()
  globalRoot.globalProfiles = globalRoot.globalProfiles or self:NewGlobalRoot().globalProfiles
  return globalRoot.globalProfiles
end

function DB:GetActiveScope()
  return self:GetCharacterRoot().scope or ns.PROFILE_SCOPE_GLOBAL
end

function DB:SetActiveScope(scope)
  local charRoot = self:GetCharacterRoot()
  InvalidateResolved()
  charRoot.scope = scope == ns.PROFILE_SCOPE_CHARACTER and ns.PROFILE_SCOPE_CHARACTER or ns.PROFILE_SCOPE_GLOBAL
end

function DB:GetActiveProfileName(scope)
  local charRoot = self:GetCharacterRoot()
  scope = scope or self:GetActiveScope()
  if scope == ns.PROFILE_SCOPE_CHARACTER then
    return charRoot.charProfile
  end
  return charRoot.globalProfile
end

function DB:SetActiveProfile(scope, profileName)
  profileName = NormalizeProfileName(profileName)
  if not profileName then
    return false
  end

  scope = scope or self:GetActiveScope()
  if type(self:GetProfileContainer(scope)[profileName]) ~= "table" then
    return false
  end

  InvalidateResolved()
  local charRoot = self:GetCharacterRoot()
  if scope == ns.PROFILE_SCOPE_CHARACTER then
    charRoot.charProfile = profileName
  else
    charRoot.globalProfile = profileName
  end
  return true
end

-- Raw stored profile (storage level). In the global scope this is the account
-- profile only; use GetActiveProfile() for the composed view the HUD renders.
function DB:GetProfile(scope, profileName)
  scope = scope or self:GetActiveScope()
  profileName = profileName or self:GetActiveProfileName(scope)
  local container = self:GetProfileContainer(scope)
  if type(container[profileName]) ~= "table" then
    container[profileName] = self:NewDefaultProfile()
  end
  return container[profileName]
end

-- ---------------------------------------------------------------------------
-- Class layer
-- ---------------------------------------------------------------------------

function DB:GetPlayerClassToken()
  return GetPlayerClassToken()
end

function DB:GetClassProfileSections()
  local sections = {}
  for index, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
    sections[index] = sectionKey
  end
  return sections
end

function DB:IsClassSection(sectionKey)
  return CLASS_SECTION_SET[sectionKey] == true
end

function DB:IsClassLayerEnabled()
  return self:GetGlobalRoot().classLayerEnabled ~= false
end

function DB:SetClassLayerEnabled(enabled)
  local globalRoot = self:GetGlobalRoot()
  InvalidateResolved()
  globalRoot.classLayerEnabled = enabled ~= false
end

-- True when the HUD on this character currently reads class-owned sections
-- from the class layer.
function DB:IsClassLayerActive()
  return self:GetActiveScope() ~= ns.PROFILE_SCOPE_CHARACTER
    and self:IsClassLayerEnabled()
    and GetPlayerClassToken() ~= nil
end

function DB:GetClassProfile(classToken)
  local layer = self:GetGlobalRoot().classProfiles[classToken or GetPlayerClassToken() or ""]
  return type(layer) == "table" and layer or nil
end

-- Returns the class layer, creating it from the account profile this
-- character uses (or seedProfile) when it does not exist yet.
function DB:EnsureClassProfile(classToken, seedProfile)
  classToken = classToken or GetPlayerClassToken()
  if not classToken then
    return nil
  end
  local globalRoot = self:GetGlobalRoot()
  if type(globalRoot.classProfiles[classToken]) ~= "table" then
    seedProfile = seedProfile or self:GetProfile(ns.PROFILE_SCOPE_GLOBAL, self:GetCharacterRoot().globalProfile)
  end
  return (SeedClassLayer(globalRoot, classToken, seedProfile))
end

function DB:GetClassProfileTokens()
  return ns.SortedKeys(self:GetGlobalRoot().classProfiles)
end

-- Copies the class-owned sections of sourceProfile into the class layer.
function DB:WriteClassSections(classToken, sourceProfile)
  classToken = classToken or GetPlayerClassToken()
  if not classToken or type(sourceProfile) ~= "table" then
    return nil
  end
  InvalidateResolved()
  local layer = self:EnsureClassProfile(classToken, sourceProfile)
  for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
    if type(sourceProfile[sectionKey]) == "table" then
      layer[sectionKey] = ns.DeepCopy(sourceProfile[sectionKey])
    end
  end
  NormalizeClassLayer(layer)
  return layer
end

function DB:ResetClassProfile(classToken)
  classToken = classToken or GetPlayerClassToken()
  if not classToken then
    return nil
  end
  return self:WriteClassSections(classToken, self:NewDefaultProfile())
end

-- Removes a class layer; the next login of that class re-seeds it from its
-- account profile.
function DB:DeleteClassProfile(classToken)
  classToken = classToken or GetPlayerClassToken()
  if not classToken then
    return false
  end
  InvalidateResolved()
  self:GetGlobalRoot().classProfiles[classToken] = nil
  return true
end

-- ---------------------------------------------------------------------------
-- Active (resolved) profile
-- ---------------------------------------------------------------------------

local function BuildResolved(self)
  local globalRoot = PopUnitTextDB
  local charRoot = PopUnitTextCharDB
  local state = { globalRoot = globalRoot, charRoot = charRoot, cacheable = true }

  if charRoot.scope == ns.PROFILE_SCOPE_CHARACTER then
    state.layer = ns.PROFILE_LAYER_CHARACTER
    state.profile = self:GetProfile(ns.PROFILE_SCOPE_CHARACTER, charRoot.charProfile)
    return state
  end

  local account = self:GetProfile(ns.PROFILE_SCOPE_GLOBAL, charRoot.globalProfile)
  state.layer = ns.PROFILE_LAYER_ACCOUNT
  state.account = account

  local classToken = GetPlayerClassToken()
  if globalRoot.classLayerEnabled == false then
    state.profile = account
    return state
  end
  if not classToken then
    -- Too early to know the class; render the account profile but resolve
    -- again on the next settings apply.
    state.profile = account
    state.cacheable = false
    return state
  end

  local classLayer = SeedClassLayer(globalRoot, classToken, account)
  local view = {}
  for sectionKey, value in pairs(account) do
    if not CLASS_SECTION_SET[sectionKey] then
      view[sectionKey] = value
    end
  end
  for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
    view[sectionKey] = classLayer[sectionKey]
  end

  state.classToken = classToken
  state.classLayer = classLayer
  state.profile = view
  return state
end

-- The settings view the HUD renders and the options UI edits. Nested edits
-- land directly in the owning layer (account profile, class layer or
-- character profile). Cheap after the first call: resolution happens only
-- after a scope/profile/class-layer change.
function DB:GetActiveProfile()
  self:EnsureInitialized()
  local state = resolved
  if state and state.globalRoot == PopUnitTextDB and state.charRoot == PopUnitTextCharDB then
    return state.profile
  end

  state = BuildResolved(self)
  resolved = state.cacheable and state or nil
  return state.profile
end

-- Combo-point colors can target another class. Browsing the selector must
-- not seed that class's account layer before its first login or edit.
function DB:GetSecondaryForClass(classToken, create)
  local profile = self:GetActiveProfile()
  if not classToken or classToken == GetPlayerClassToken() or not self:IsClassLayerActive() then
    return profile.secondary
  end
  local layer = self:GetClassProfile(classToken)
  if not layer and create then
    layer = self:EnsureClassProfile(classToken)
  end
  return (layer or self:GetProfile(ns.PROFILE_SCOPE_GLOBAL, self:GetCharacterRoot().globalProfile)).secondary
end

-- Drops the cached view so the next GetActiveProfile() re-resolves it.
function DB:InvalidateActiveProfile()
  InvalidateResolved()
end

-- Options edit the authoritative profile in place. Validate at apply time,
-- never during health/power rendering or ordinary settings reads.
function DB:NormalizeActiveProfile()
  SyncResolved()
  local profile = self:GetActiveProfile()
  NormalizeProfile(profile)
  -- Normalization may have added missing sections to the view.
  SyncResolved()
  return profile
end

-- Describes which stored layer an edit to sectionKey of the active profile
-- lands in. layer is one of ns.PROFILE_LAYER_*.
function DB:GetEditTarget(sectionKey)
  local charRoot = self:GetCharacterRoot()
  if charRoot.scope == ns.PROFILE_SCOPE_CHARACTER then
    return {
      layer = ns.PROFILE_LAYER_CHARACTER,
      scope = ns.PROFILE_SCOPE_CHARACTER,
      profileName = charRoot.charProfile,
    }
  end

  if CLASS_SECTION_SET[sectionKey] and self:IsClassLayerActive() then
    return {
      layer = ns.PROFILE_LAYER_CLASS,
      scope = ns.PROFILE_SCOPE_GLOBAL,
      classToken = GetPlayerClassToken(),
      profileName = charRoot.globalProfile,
    }
  end

  return {
    layer = ns.PROFILE_LAYER_ACCOUNT,
    scope = ns.PROFILE_SCOPE_GLOBAL,
    profileName = charRoot.globalProfile,
  }
end

-- Summary of what the active view is built from, for the options UI.
function DB:DescribeActiveProfile()
  local charRoot = self:GetCharacterRoot()
  local classActive = self:IsClassLayerActive()
  return {
    scope = charRoot.scope,
    profileName = self:GetActiveProfileName(),
    classToken = GetPlayerClassToken(),
    classLayerEnabled = self:IsClassLayerEnabled(),
    classLayerActive = classActive,
    classSections = classActive and self:GetClassProfileSections() or {},
  }
end

function DB:GetProfileNames(scope)
  return ns.SortedKeys(self:GetProfileContainer(scope or self:GetActiveScope()))
end

function DB:CreateProfile(scope, profileName, sourceProfile)
  scope = scope or self:GetActiveScope()
  profileName = NormalizeProfileName(profileName)
  if not profileName then
    return nil, "Profile name is required."
  end

  local container = self:GetProfileContainer(scope)
  if container[profileName] then
    return nil, "A profile with that name already exists."
  end

  if type(sourceProfile) == "table" then
    container[profileName] = ns.DeepCopy(sourceProfile)
  else
    container[profileName] = self:NewDefaultProfile()
  end

  NormalizeProfile(container[profileName])
  return container[profileName]
end

function DB:SetProfile(scope, profileName, profile)
  scope = scope or self:GetActiveScope()
  profileName = NormalizeProfileName(profileName)
  if not profileName then
    return nil, "Profile name is required."
  end

  InvalidateResolved()
  local container = self:GetProfileContainer(scope)
  container[profileName] = ns.DeepCopy(profile or self:NewDefaultProfile())
  NormalizeProfile(container[profileName])
  return container[profileName]
end

-- Stores an imported profile and makes it active. Importing into the account
-- scope also writes the class-owned sections into this character's class
-- layer, so the HUD shows exactly what was exported.
function DB:ImportProfile(scope, profileName, profile)
  scope = scope == ns.PROFILE_SCOPE_CHARACTER and ns.PROFILE_SCOPE_CHARACTER or ns.PROFILE_SCOPE_GLOBAL
  local stored, err = self:SetProfile(scope, profileName, profile)
  if not stored then
    return nil, err
  end

  self:SetActiveScope(scope)
  self:SetActiveProfile(scope, profileName)
  if scope == ns.PROFILE_SCOPE_GLOBAL and self:IsClassLayerEnabled() then
    self:WriteClassSections(nil, stored)
  end
  return stored
end

function DB:DeleteProfile(scope, profileName)
  scope = scope or self:GetActiveScope()
  profileName = NormalizeProfileName(profileName)
  if not profileName then
    return false, "Profile name is required."
  end
  if profileName == DEFAULT_PROFILE_NAME then
    return false, "The default profile cannot be deleted."
  end

  local container = self:GetProfileContainer(scope)
  if not container[profileName] then
    return false, "That profile does not exist."
  end

  InvalidateResolved()
  container[profileName] = nil
  if self:GetActiveProfileName(scope) == profileName then
    self:SetActiveProfile(scope, DEFAULT_PROFILE_NAME)
  end
  return true
end

-- Resets the stored profile only. In the account scope the class layer is
-- left alone; use ResetClassProfile() for that.
function DB:ResetProfile(scope, profileName)
  scope = scope or self:GetActiveScope()
  profileName = profileName or self:GetActiveProfileName(scope)
  return self:SetProfile(scope, profileName, self:NewDefaultProfile())
end

-- Plain settings copy of a profile as this character sees it: account
-- profiles are overlaid with this character's class layer (when active), so
-- export and "copy" capture what is on screen. Safe to serialize.
function DB:GetProfileCopy(scope, profileName)
  scope = scope or self:GetActiveScope()
  SyncResolved()
  local copy = ns.DeepCopy(self:GetProfile(scope, profileName))
  if scope ~= ns.PROFILE_SCOPE_CHARACTER and self:IsClassLayerEnabled() then
    local layer = self:EnsureClassProfile()
    if layer then
      for _, sectionKey in ipairs(CLASS_PROFILE_SECTIONS) do
        copy[sectionKey] = ns.DeepCopy(layer[sectionKey])
      end
    end
  end
  return copy
end

DB:Initialize()
