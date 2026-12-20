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

local DB_VERSION = 3
ns.DB_VERSION = DB_VERSION

local function NewTextStyle(size, fontFile, flags)
  return {
    fontFile = fontFile or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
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

function DB:NewPlayerPowerOverrideConfig()
  return {
    enabled = false,
    textStyle = NewTextStyle(34, "Fonts\\FRIZQT__.TTF", "OUTLINE"),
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

function DB:NewDefaultProfile()
  return {
    visibility = {
      showPlayerHP = true,
      showPlayerPower = true,
      showTargetHP = true,
      showTargetPower = true,
      showSecondary = false,
    },
    layout = {
      gap = 8,
      pLineGap = 10,
      tLineGap = 0,
      targetOffsetX = 0,
      targetOffsetY = 0,
      playerPowerJustify = "RIGHT",
      targetPowerJustify = "LEFT",
    },
    mainFrame = {
      point = "CENTER",
      relativeTo = "UIParent",
      customRelativeTo = "",
      relativePoint = "CENTER",
      x = 0,
      y = -200,
      width = 520,
      height = 160,
      locked = false,
      bgAlpha = 0.0,
    },
    secondary = {
      enabled = false,
      point = "TOP",
      relativeTo = "SimpleUnitTextFrame",
      customRelativeTo = "",
      relativePoint = "BOTTOM",
      x = 0,
      y = -16,
      width = 180,
      height = 78,
      locked = false,
      bgAlpha = 0.0,
      resourceMode = "AUTO",
      maxValue = 5,
      hideWhenInactive = false,
      showLabel = true,
      colorMode = "POWER",
      fixedColor = ns.MakeColor(1, 1, 1, 1),
      colorCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      colorOverrides = {},
      colorSpecOverrides = {},
      labelStyle = NewTextStyle(12, nil, "OUTLINE"),
      valueStyle = NewTextStyle(28, nil, "OUTLINE"),
    },
    player = {
      hpText = NewTextStyle(44, "Fonts\\FRIZQT__.TTF", "OUTLINE"),
      powerText = NewTextStyle(34, "Fonts\\FRIZQT__.TTF", "OUTLINE"),
      hpColorMode = "CLASS",
      hpFixedColor = ns.MakeColor(1, 1, 1, 1),
      hpCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      powerColorMode = "POWER",
      powerFixedColor = ns.MakeColor(0.12, 0.62, 1.00, 1),
      powerCurve = NewCurveDefinition(defaultManaCurvePoints, "Linear"),
      powerOverrides = {},
      powerSpecOverrides = {},
    },
    target = {
      hpText = NewTextStyle(22, "Fonts\\FRIZQT__.TTF", "OUTLINE"),
      powerText = NewTextStyle(16, "Fonts\\FRIZQT__.TTF", "OUTLINE"),
      hpColorMode = "REACTION",
      hpFixedColor = ns.MakeColor(1, 0, 0, 1),
      hpCurve = NewCurveDefinition(defaultHealthCurvePoints, "Linear"),
      powerColorMode = "POWER",
      powerFixedColor = ns.MakeColor(0.12, 0.62, 1.00, 1),
      powerCurve = NewCurveDefinition(defaultManaCurvePoints, "Linear"),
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
        width = 1100,
        height = 700,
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

local function NormalizeProfile(profile)
  if type(profile) ~= "table" then
    profile = DB:NewDefaultProfile()
  end

  ns.MergeDefaults(profile, DB:NewDefaultProfile())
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

  profile.layout.gap = tonumber(legacy.gap) or profile.layout.gap
  profile.layout.pLineGap = tonumber(legacy.pLineGap) or profile.layout.pLineGap
  profile.layout.tLineGap = tonumber(legacy.tLineGap) or profile.layout.tLineGap
  profile.layout.targetOffsetX = tonumber(legacy.targetOffsetX) or profile.layout.targetOffsetX
  profile.layout.targetOffsetY = tonumber(legacy.targetOffsetY) or profile.layout.targetOffsetY
  profile.layout.playerPowerJustify = legacy.playerPowerJustify == "LEFT" and "LEFT" or "RIGHT"
  profile.layout.targetPowerJustify = legacy.targetPowerJustify == "RIGHT" and "RIGHT" or "LEFT"

  profile.mainFrame.x = tonumber(legacy.frameX) or profile.mainFrame.x
  profile.mainFrame.y = tonumber(legacy.frameY) or profile.mainFrame.y
  profile.mainFrame.locked = legacy.lockFrame == true
  profile.mainFrame.bgAlpha = tonumber(legacy.bgAlpha) or profile.mainFrame.bgAlpha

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
  SimpleUnitTextDB = SimpleUnitTextDB or {}
  SimpleUnitTextCharDB = SimpleUnitTextCharDB or {}

  if LooksLikeLegacyRoot(SimpleUnitTextDB) then
    local legacyRoot = SimpleUnitTextDB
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

    SimpleUnitTextDB = migrated

    local migratedCharacterRoot = self:NewCharacterRoot()
    local activeProfile = NormalizeProfileName(legacyRoot.activeProfile) or DEFAULT_PROFILE_NAME
    if migrated.globalProfiles[activeProfile] then
      migratedCharacterRoot.globalProfile = activeProfile
    end
    SimpleUnitTextCharDB = migratedCharacterRoot
  end

  if type(SimpleUnitTextDB.globalProfiles) ~= "table" then
    SimpleUnitTextDB = self:NewGlobalRoot()
  end

  if type(SimpleUnitTextCharDB.charProfiles) ~= "table" then
    -- A brand-new character root has nothing to migrate; its class layer is
    -- resolved (and seeded if needed) on first use.
    SimpleUnitTextCharDB = self:NewCharacterRoot()
  end

  -- MergeDefaults never overwrites an existing `version`, so the explicit
  -- migrations below still see where stored roots came from.
  ns.MergeDefaults(SimpleUnitTextDB, self:NewGlobalRoot())
  ns.MergeDefaults(SimpleUnitTextCharDB, self:NewCharacterRoot())

  for _, profileName in ipairs(ns.SortedKeys(SimpleUnitTextDB.globalProfiles)) do
    NormalizeProfile(SimpleUnitTextDB.globalProfiles[profileName])
  end

  for _, profileName in ipairs(ns.SortedKeys(SimpleUnitTextCharDB.charProfiles)) do
    NormalizeProfile(SimpleUnitTextCharDB.charProfiles[profileName])
  end

  local globalProfileName = SimpleUnitTextCharDB.globalProfile
  if type(SimpleUnitTextDB.globalProfiles[globalProfileName]) ~= "table" then
    SimpleUnitTextCharDB.globalProfile = DEFAULT_PROFILE_NAME
  end

  local charProfileName = SimpleUnitTextCharDB.charProfile
  if type(SimpleUnitTextCharDB.charProfiles[charProfileName]) ~= "table" then
    SimpleUnitTextCharDB.charProfile = DEFAULT_PROFILE_NAME
  end

  if SimpleUnitTextCharDB.scope ~= ns.PROFILE_SCOPE_CHARACTER then
    SimpleUnitTextCharDB.scope = ns.PROFILE_SCOPE_GLOBAL
  end

  if type(SimpleUnitTextDB.globalProfiles[SimpleUnitTextCharDB.globalProfile]) ~= "table" then
    SimpleUnitTextDB.globalProfiles[SimpleUnitTextCharDB.globalProfile] = self:NewDefaultProfile()
  end

  self:MigrateGlobalRoot(SimpleUnitTextDB)
  self:MigrateCharacterRoot(SimpleUnitTextCharDB, SimpleUnitTextDB, GetPlayerClassToken())
end

function DB:EnsureInitialized()
  local defaultCharacterRoot = nil
  local needsGlobal = type(SimpleUnitTextDB) ~= "table" or type(SimpleUnitTextDB.globalProfiles) ~= "table"
  local needsCharacter = type(SimpleUnitTextCharDB) ~= "table" or type(SimpleUnitTextCharDB.charProfiles) ~= "table"

  -- SavedVariables are assigned after this file runs, so an older stored
  -- layout is detected (and migrated once) on first access.
  if needsGlobal or needsCharacter
    or (tonumber(SimpleUnitTextDB.version) or 0) < DB_VERSION
    or (tonumber(SimpleUnitTextCharDB.version) or 0) < DB_VERSION
  then
    self:Initialize()
  end

  if type(SimpleUnitTextDB.globalProfiles) ~= "table" then
    SimpleUnitTextDB.globalProfiles = self:NewGlobalRoot().globalProfiles
  end

  if type(SimpleUnitTextDB.classProfiles) ~= "table" then
    SimpleUnitTextDB.classProfiles = {}
  end

  if type(SimpleUnitTextCharDB.charProfiles) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    SimpleUnitTextCharDB.charProfiles = defaultCharacterRoot.charProfiles
  end

  if type(SimpleUnitTextCharDB.ui) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    SimpleUnitTextCharDB.ui = defaultCharacterRoot.ui
  end

  if type(SimpleUnitTextCharDB.ui.configWindow) ~= "table" then
    defaultCharacterRoot = defaultCharacterRoot or self:NewCharacterRoot()
    SimpleUnitTextCharDB.ui.configWindow = defaultCharacterRoot.ui.configWindow
  end

  if type(SimpleUnitTextCharDB.ui.selectedPage) ~= "string" then
    SimpleUnitTextCharDB.ui.selectedPage = "general"
  end

  if type(SimpleUnitTextCharDB.ui.importTargetScope) ~= "string" then
    SimpleUnitTextCharDB.ui.importTargetScope = ns.PROFILE_SCOPE_CHARACTER
  end

  if type(SimpleUnitTextCharDB.ui.importProfileName) ~= "string" then
    SimpleUnitTextCharDB.ui.importProfileName = "Imported"
  end

  if type(SimpleUnitTextCharDB.globalProfile) ~= "string" then
    SimpleUnitTextCharDB.globalProfile = DEFAULT_PROFILE_NAME
  end

  if type(SimpleUnitTextCharDB.charProfile) ~= "string" then
    SimpleUnitTextCharDB.charProfile = DEFAULT_PROFILE_NAME
  end
end

function DB:GetGlobalRoot()
  self:EnsureInitialized()
  return SimpleUnitTextDB
end

function DB:GetCharacterRoot()
  self:EnsureInitialized()
  return SimpleUnitTextCharDB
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
  local globalRoot = SimpleUnitTextDB
  local charRoot = SimpleUnitTextCharDB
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
  if state and state.globalRoot == SimpleUnitTextDB and state.charRoot == SimpleUnitTextCharDB then
    return state.profile
  end

  state = BuildResolved(self)
  resolved = state.cacheable and state or nil
  return state.profile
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
