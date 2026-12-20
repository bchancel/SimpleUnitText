-- Run from the repository root with a Lua 5.1 interpreter: lua tests/profiles.lua
-- Covers the account/class/character profile layers: resolution order,
-- automatic class assignment, migration of older SavedVariables, edit routing
-- and settings-only export/import. Models SavedVariables persistence between
-- logins (tables are serialized by value, shared references are not kept).
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

STANDARD_TEXT_FONT = "font"
local currentClass = "ROGUE"
function UnitClass(unit)
  if unit ~= "player" then return nil end
  return "Class", currentClass, 4
end
time = function() return 123456 end

-- WoW writes SavedVariables by value: every table reference becomes its own
-- copy. Reproduce that to catch accidental sharing between stored layers.
local function persist(value)
  if type(value) ~= "table" then return value end
  local copy = {}
  for key, nested in pairs(value) do copy[key] = persist(nested) end
  return copy
end

local function serialize(value)
  if type(value) ~= "table" then return tostring(value) end
  local keys = {}
  for key in pairs(value) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, key in ipairs(keys) do parts[#parts + 1] = tostring(key) .. "=" .. serialize(value[key]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- Simulates a login: addon files run first (SavedVariables still nil), then
-- the client assigns the saved tables, then the addon reads settings.
local function login(class, savedGlobal, savedChar)
  currentClass = class
  _G.SimpleUnitText = nil
  SimpleUnitTextDB, SimpleUnitTextCharDB = nil, nil
  local ns = {}
  for _, file in ipairs({ "SimpleUnitText.lua", "SimpleUnitText_Features.lua", "SimpleUnitText_Snap.lua", "SimpleUnitText_Layout.lua", "SimpleUnitText_Formats.lua", "SimpleUnitText_Visibility.lua", "SimpleUnitText_DB.lua", "SimpleUnitText_Export.lua", "SimpleUnitText_ProfilesUI.lua" }) do
    assert(loadfile(file))("SimpleUnitText", ns)
  end
  ns = _G.SimpleUnitText
  SimpleUnitTextDB = savedGlobal and persist(savedGlobal) or SimpleUnitTextDB
  SimpleUnitTextCharDB = savedChar and persist(savedChar) or SimpleUnitTextCharDB
  return ns
end

local function logout()
  return persist(SimpleUnitTextDB), persist(SimpleUnitTextCharDB)
end

---------------------------------------------------------------------------
-- 1. Fresh install: a rogue gets a class layer; edits route by section.
---------------------------------------------------------------------------
local ns = login("ROGUE")
local DB = ns.DB
local view = DB:GetActiveProfile()
-- Default secondary x. Pre-v4 secondary anchors were relative to the old main
-- frame; the v4 conversion re-anchors them to the player health element, which
-- shifts x by the same constant (half the old default gap).
local DSX = DB:NewDefaultProfile().secondary.x
eq(DSX, 4, "default secondary x")
eq(SimpleUnitTextDB.version, ns.DB_VERSION, "fresh global root version")
eq(type(SimpleUnitTextDB.classProfiles.ROGUE), "table", "rogue class layer auto-created")
eq(view.secondary, SimpleUnitTextDB.classProfiles.ROGUE.secondary, "secondary comes from the class layer")
eq(view.player, SimpleUnitTextDB.globalProfiles.Default.player, "player section comes from the account profile")
eq(DB:GetActiveProfile(), view, "resolved view is cached")
eq(DB:GetEditTarget("secondary").layer, "class", "secondary edits target the class layer")
eq(DB:GetEditTarget("secondary").classToken, "ROGUE", "class edit target names the class")
eq(DB:GetEditTarget("player").layer, "account", "player edits target the account profile")
eq(DB:GetEditTarget("player").profileName, "Default", "account edit target names the profile")

LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue" }
eq(ns.ProfilesUI.DescribeEditTarget("secondary"), "Rogue class settings - shared by all your Rogue characters", "UI describes class edit target")
eq(ns.ProfilesUI.DescribeEditTarget("player"), "Account profile 'Default' - shared by characters using it", "UI describes account edit target")
assert(ns.ProfilesUI.DescribeActiveLayers():find("Rogue", 1, true), "UI layer summary names the class")

view.secondary.enabled = true
view.secondary.resourceMode = "COMBO_POINTS"
view.secondary.x = 77
view.player.hpText.size = 51
-- Whole-section reassignment (as ResetPositions/options do) is routed too.
view.hud = { locked = true, scale = 9 }
DB:NormalizeActiveProfile()
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 77, "secondary edit stored in rogue layer")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, DSX, "account secondary untouched by class edit")
eq(SimpleUnitTextDB.globalProfiles.Default.player.hpText.size, 51, "font edit stored in account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.hud.locked, true, "reassigned section synced to account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.hud.scale, 2, "reassigned section normalized (scale clamped)")
eq(SimpleUnitTextDB.globalProfiles.Default.hud.snapDistance, 10, "reassigned section gains defaults")
eq(SimpleUnitTextDB.globalProfiles.Default.mainFrame, nil, "no legacy main frame in v4 profiles")
view.secondary = { enabled = true, resourceMode = "COMBO_POINTS", x = 88 }
DB:NormalizeActiveProfile()
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 88, "reassigned class section synced to class layer")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.maxValue, 5, "reassigned class section normalized")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.colorSpecOverrides ~= nil, true, "class layer spec overrides normalized")

---------------------------------------------------------------------------
-- 2. A second rogue (new character) automatically gets the rogue settings;
--    a mage gets its own layer but shares account-wide fonts.
---------------------------------------------------------------------------
local savedGlobal = logout()
ns = login("ROGUE", savedGlobal, nil)
DB = ns.DB
view = DB:GetActiveProfile()
eq(view.secondary.x, 88, "new rogue character inherits rogue class settings")
eq(view.secondary.resourceMode, "COMBO_POINTS", "new rogue gets combo point mode")
eq(view.player.hpText.size, 51, "new rogue shares account fonts")
view.secondary.y = -40
savedGlobal = logout()

ns = login("MAGE", savedGlobal, nil)
DB = ns.DB
view = DB:GetActiveProfile()
eq(view.player.hpText.size, 51, "mage shares account fonts")
eq(view.secondary.x, DSX, "mage seeded from the account profile, not the rogue layer")
eq(type(SimpleUnitTextDB.classProfiles.MAGE), "table", "mage class layer created")
view.secondary.x = 11
view.player.hpText.size = 60
savedGlobal = logout()

ns = login("ROGUE", savedGlobal, nil)
DB = ns.DB
view = DB:GetActiveProfile()
eq(view.secondary.x, 88, "mage edit does not affect rogues")
eq(view.secondary.y, -40, "second rogue's class edit applies to all rogues")
eq(view.player.hpText.size, 60, "account font change from mage applies to rogues")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary ~= SimpleUnitTextDB.globalProfiles.Default.secondary, true, "layers never share tables")

---------------------------------------------------------------------------
-- 3. Character override wins over class and account layers.
---------------------------------------------------------------------------
local charProfile = DB:CreateProfile("character", "Solo")
charProfile.secondary.x = 300
DB:SetActiveScope("character")
DB:SetActiveProfile("character", "Solo")
view = DB:GetActiveProfile()
eq(view, SimpleUnitTextCharDB.charProfiles.Solo, "character scope renders the character profile directly")
eq(view.secondary.x, 300, "character override wins")
eq(DB:GetEditTarget("secondary").layer, "character", "character scope edits the character profile")
eq(DB:IsClassLayerActive(), false, "class layer inactive in character scope")
eq(ns.ProfilesUI.DescribeEditTarget("secondary"), "Character profile 'Solo' - this character only", "UI describes character edit target")
view.secondary.x = 301
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 88, "character edit does not touch rogue layer")
DB:SetActiveScope("global")
eq(DB:GetActiveProfile().secondary.x, 88, "switching back resolves class layer again")

---------------------------------------------------------------------------
-- 4. Disabling the class layer falls back to the account profile.
---------------------------------------------------------------------------
DB:SetClassLayerEnabled(false)
view = DB:GetActiveProfile()
eq(view, SimpleUnitTextDB.globalProfiles.Default, "class layer disabled renders account profile")
eq(DB:GetEditTarget("secondary").layer, "account", "class layer disabled routes secondary to account")
DB:SetClassLayerEnabled(true)
eq(DB:GetActiveProfile().secondary.x, 88, "re-enabling class layer restores class settings")

---------------------------------------------------------------------------
-- 5. Class layer management.
---------------------------------------------------------------------------
DB:ResetClassProfile("ROGUE")
eq(DB:GetActiveProfile().secondary.x, DSX, "reset class layer to defaults")
eq(DB:GetActiveProfile().secondary.resourceMode, "AUTO", "reset class layer resource mode")
eq(SimpleUnitTextDB.globalProfiles.Default.player.hpText.size, 60, "class reset keeps account settings")
DB:GetActiveProfile().secondary.x = 12
DB:DeleteClassProfile("ROGUE")
eq(SimpleUnitTextDB.classProfiles.ROGUE, nil, "class layer deleted")
eq(DB:GetActiveProfile().secondary.x, DSX, "deleted class layer reseeds from account profile")
eq(#DB:GetClassProfileTokens(), 2, "two class layers known")
DB:GetActiveProfile().secondary.x = 88

---------------------------------------------------------------------------
-- 6. Export captures the visible view (settings only); import routes the
--    class sections into the importing character's class layer.
---------------------------------------------------------------------------
local encoded, payload = ns.Export:EncodeProfile()
eq(payload.profile.secondary.x, 88, "export includes class layer settings")
eq(payload.profile.player.hpText.size, 60, "export includes account settings")
for key in pairs(payload) do
  assert(({ version = true, layoutVersion = true, exportedAt = true, sourceScope = true, sourceProfileName = true, profile = true })[key], "unexpected payload key " .. tostring(key))
end
local copy = DB:GetProfileCopy()
eq(copy.secondary ~= DB:GetActiveProfile().secondary, true, "profile copy does not share class tables")
eq(copy.player ~= DB:GetActiveProfile().player, true, "profile copy does not share account tables")
savedGlobal = logout()

ns = login("PALADIN", savedGlobal, nil)
DB = ns.DB
eq(DB:GetActiveProfile().secondary.x, DSX, "paladin starts from account profile")
assert(ns.Export:Import(encoded, "global", "FromRogue", false))
view = DB:GetActiveProfile()
eq(DB:GetActiveProfileName(), "FromRogue", "import activates profile")
eq(view.secondary.x, 88, "import shows exported class settings")
eq(SimpleUnitTextDB.classProfiles.PALADIN.secondary.x, 88, "import wrote paladin class layer")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 88, "import left rogue layer alone")
eq(SimpleUnitTextDB.classProfiles.MAGE.secondary.x, 11, "import left mage layer alone")
assert(ns.Export:Import(encoded, "character", "Mine", false))
eq(DB:GetActiveScope(), "character", "character import switches scope")
eq(DB:GetActiveProfile().secondary.x, 88, "character import keeps class sections in character profile")

---------------------------------------------------------------------------
-- 7. Migration from the v2 layout (global + character named profiles).
---------------------------------------------------------------------------
local function v2Profile(secondaryX, hpSize)
  return {
    visibility = { showPlayerHP = true, showSecondary = true },
    player = { hpText = { size = hpSize } },
    secondary = { enabled = true, resourceMode = "COMBO_POINTS", x = secondaryX },
  }
end
local v2Global = {
  version = 2,
  globalProfiles = { Default = v2Profile(10, 40), Raid = v2Profile(20, 45) },
  exports = {},
}
local v2Char = {
  version = 2,
  scope = "global",
  globalProfile = "Raid",
  charProfile = "Default",
  charProfiles = { Default = v2Profile(30, 50), Alt = v2Profile(31, 51) },
  ui = { selectedPage = "secondary" },
}

ns = login("ROGUE", v2Global, v2Char)
DB = ns.DB
view = DB:GetActiveProfile()
eq(SimpleUnitTextDB.version, ns.DB_VERSION, "global root migrated")
eq(SimpleUnitTextCharDB.version, ns.DB_VERSION, "character root migrated")
eq(view.secondary.x, 20 + DSX, "migrated rogue keeps the secondary it saw (Raid)")
eq(view.secondary.relativeTo, "playerHealth", "migrated secondary re-anchored to player health")
eq(view.player.hpText.size, 45, "migrated rogue keeps account settings")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 20 + DSX, "rogue layer seeded from Raid")
eq(SimpleUnitTextDB.globalProfiles.Raid.secondary.x, 20 + DSX, "account profile secondary retained")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, 10 + DSX, "other account profiles retained")
eq(SimpleUnitTextCharDB.charProfiles.Alt.secondary.x, 31 + DSX, "character profiles retained")
eq(SimpleUnitTextCharDB.globalProfile, "Raid", "selected account profile retained")
eq(SimpleUnitTextCharDB.ui.selectedPage, "secondary", "character ui state retained")
eq(SimpleUnitTextDB.classLayerEnabled, true, "class layer enabled by migration")

-- Idempotent: a second login with the migrated data changes nothing.
local migratedGlobal, migratedChar = logout()
ns = login("ROGUE", migratedGlobal, migratedChar)
ns.DB:GetActiveProfile()
local againGlobal, againChar = logout()
eq(serialize(againGlobal), serialize(migratedGlobal), "global migration idempotent")
eq(serialize(againChar), serialize(migratedChar), "character migration idempotent")

-- Re-running the migration functions directly is also a no-op.
ns.DB:MigrateGlobalRoot(SimpleUnitTextDB)
ns.DB:MigrateCharacterRoot(SimpleUnitTextCharDB, SimpleUnitTextDB, "ROGUE")
eq(serialize(persist(SimpleUnitTextDB)), serialize(migratedGlobal), "explicit global migration rerun is a no-op")

-- Another v2 rogue that used a different account profile gets the shared
-- rogue layer; its own account profile is not modified.
local otherV2Char = persist(v2Char)
otherV2Char.globalProfile = "Default"
ns = login("ROGUE", migratedGlobal, otherV2Char)
view = ns.DB:GetActiveProfile()
eq(view.secondary.x, 20 + DSX, "second migrated rogue uses the shared rogue layer")
eq(view.player.hpText.size, 40, "second migrated rogue keeps its account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, 10 + DSX, "second rogue's account secondary retained")

-- A v2 character in character scope keeps its character profile and does
-- not seed a class layer.
local charScopeV2 = persist(v2Char)
charScopeV2.scope = "character"
charScopeV2.charProfile = "Alt"
ns = login("WARLOCK", persist(v2Global), charScopeV2)
view = ns.DB:GetActiveProfile()
eq(view.secondary.x, 31 + DSX, "character-scope migration keeps character profile")
eq(SimpleUnitTextDB.classProfiles.WARLOCK, nil, "character-scope migration does not seed class layer")

-- Legacy (pre-v2) flat layout still migrates and gains a class layer.
ns = login("DRUID", { frameX = 12, frameY = 34, fontPHp = 30, activeProfile = "Default" }, nil)
view = ns.DB:GetActiveProfile()
-- Old frame CENTER (12, 34), 520x160, gap 8: the health text's top-right
-- corner sat at the frame's top center - (4, 18) => (8, 34 + 80 - 18).
eq(view.elements.playerHealth.relativeTo, "UIParent", "legacy layout migrated to element root")
eq(view.elements.playerHealth.point, "TOPRIGHT", "legacy root point")
eq(view.elements.playerHealth.x, 8, "legacy layout migrated x")
eq(view.elements.playerHealth.y, 96, "legacy layout migrated y")
eq(view.player.hpText.size, 30, "legacy fonts migrated")
eq(type(SimpleUnitTextDB.classProfiles.DRUID), "table", "legacy migration gets class layer")
eq(SimpleUnitTextDB.version, ns.DB_VERSION, "legacy migration version")

---------------------------------------------------------------------------
-- 8. Class unknown (too early in login) falls back to account, uncached.
---------------------------------------------------------------------------
ns = login("ROGUE", migratedGlobal, migratedChar)
currentClass = nil
view = ns.DB:GetActiveProfile()
eq(view, SimpleUnitTextDB.globalProfiles.Raid, "unknown class renders account profile")
currentClass = "ROGUE"
view = ns.DB:GetActiveProfile()
eq(view.secondary, SimpleUnitTextDB.classProfiles.ROGUE.secondary, "class resolved once known")

---------------------------------------------------------------------------
-- 9. v3 -> v4: the single-frame layout becomes per-element anchors that
--    reproduce the old look, grouped under player health. Idempotent, with a
--    backup of the old layout fields.
---------------------------------------------------------------------------
local function v3Profile(x, y)
  return {
    visibility = { showPlayerHP = true, showPlayerPower = true, showTargetHP = true, showTargetPower = true, showSecondary = true },
    mainFrame = { point = "BOTTOM", relativeTo = "UIParent", customRelativeTo = "", relativePoint = "BOTTOM", x = x, y = y, width = 400, height = 120, locked = true, bgAlpha = 0.3 },
    layout = { gap = 20, pLineGap = 14, tLineGap = 2, targetOffsetX = 5, targetOffsetY = -3, playerPowerJustify = "RIGHT", targetPowerJustify = "RIGHT" },
    player = { hpText = { size = 33 } },
    secondary = { enabled = true, resourceMode = "COMBO_POINTS", point = "TOP", relativeTo = "SimpleUnitTextFrame", customRelativeTo = "", relativePoint = "BOTTOM", x = 0, y = -16, width = 180, height = 78, locked = true },
  }
end
local v3Global = {
  version = 3,
  classLayerEnabled = true,
  globalProfiles = { Default = v3Profile(0, 300), Raid = v3Profile(50, 250) },
  classProfiles = {
    ROGUE = { secondary = { enabled = true, resourceMode = "COMBO_POINTS", point = "TOP", relativeTo = "SimpleUnitTextFrame", customRelativeTo = "", relativePoint = "BOTTOM", x = 10, y = -20, width = 180, height = 78, locked = false } },
  },
  exports = {},
}
local v3Char = { version = 3, scope = "global", globalProfile = "Default", charProfile = "Default", charProfiles = { Default = v3Profile(-100, 100) }, ui = {} }

ns = login("ROGUE", v3Global, v3Char)
DB = ns.DB
view = DB:GetActiveProfile()
eq(SimpleUnitTextDB.version, ns.DB_VERSION, "v3 global root migrated")
eq(SimpleUnitTextCharDB.version, ns.DB_VERSION, "v3 character root migrated")
local account = SimpleUnitTextDB.globalProfiles.Default
eq(account.mainFrame, nil, "old main frame removed after conversion")
eq(account.layout, nil, "old layout removed after conversion")
eq(account.hud.locked, true, "lock carried over")
eq(account.player.hpText.size, 33, "unrelated settings kept")
-- Old frame BOTTOM (0, 300) 400x120: health text top-right at the frame's
-- top center - (gap/2, 18) => (-10, 300 + 120 - 18).
local e = account.elements
eq(e.playerHealth.relativeTo, "UIParent", "health is the group root on the screen")
eq(e.playerHealth.point, "TOPRIGHT", "root point")
eq(e.playerHealth.relativePoint, "BOTTOM", "root keeps the old relative point")
eq(e.playerHealth.x, -10, "root x")
eq(e.playerHealth.y, 402, "root y")
eq(e.playerHealth.bgAlpha, 0.3, "background carried to each line")
eq(e.playerPower.relativeTo, "playerHealth", "power attached to health")
eq(e.playerPower.y, -8, "player line gap (14 - 6)")
eq(e.targetHealth.relativeTo, "playerHealth", "target health attached to health")
eq(e.targetHealth.point, "TOPLEFT", "target health point")
eq(e.targetHealth.relativePoint, "TOPRIGHT", "target health relative point")
eq(e.targetHealth.x, 25, "gap + target offset x")
eq(e.targetHealth.y, -3, "target offset y")
eq(e.targetPower.relativeTo, "targetHealth", "target power attached")
eq(e.targetPower.point, "TOPRIGHT", "right-justified target power keeps its right edge")
eq(e.targetPower.y, -2, "target line gap")
eq(e.targetPower.justify, "RIGHT", "target power justify")
eq(view.visibility.showPlayerAbsorb, false, "new elements start disabled")
eq(view.visibility.showTargetName, false, "new name line starts disabled")
local raid = SimpleUnitTextDB.globalProfiles.Raid.elements.playerHealth
eq(raid.x, 40, "every account profile converted (Raid)")
eq(SimpleUnitTextCharDB.charProfiles.Default.elements.playerHealth.x, -110, "character profiles converted")
-- Class-layer secondary was relative to the old frame's BOTTOM; it now hangs
-- off player health's TOPRIGHT at the same screen spot.
local classSecondary = SimpleUnitTextDB.classProfiles.ROGUE.secondary
eq(classSecondary.relativeTo, "playerHealth", "class secondary re-anchored")
eq(classSecondary.relativePoint, "TOPRIGHT", "class secondary relative point")
eq(classSecondary.x, 20, "class secondary x (10 + gap/2)")
eq(classSecondary.y, -122, "class secondary y (-20 - 120 + 18)")
eq(classSecondary.locked, nil, "per-window lock folded into hud.locked")
eq(view.secondary.x, 20, "view uses converted class secondary")
-- Backup of the old fields.
local backup = SimpleUnitTextDB.layoutBackupV3
assert(backup and backup.profiles.Default and backup.profiles.Raid, "account layout backup kept")
eq(backup.profiles.Default.mainFrame.y, 300, "backup holds the old main frame")
eq(backup.profiles.Default.layout.gap, 20, "backup holds the old layout")
eq(backup.classSecondary.ROGUE.x, 10, "backup holds the old class secondary anchor")
assert(SimpleUnitTextCharDB.layoutBackupV3.profiles.Default, "character layout backup kept")

-- Idempotent: logging in again (any class) changes nothing.
local v4Global, v4Char = logout()
ns = login("ROGUE", v4Global, v4Char)
ns.DB:GetActiveProfile()
local g2, c2 = logout()
eq(serialize(g2), serialize(v4Global), "v4 global migration idempotent")
eq(serialize(c2), serialize(v4Char), "v4 character migration idempotent")
ns.DB:MigrateLegacyLayout(SimpleUnitTextDB.globalProfiles.Default)
eq(serialize(persist(SimpleUnitTextDB)), serialize(v4Global), "explicit layout migration rerun is a no-op")

-- An old (pre-v4) export string converts on import.
ns = login("ROGUE", v4Global, v4Char)
local oldPayload = { version = 1, exportedAt = 1, sourceScope = "global", sourceProfileName = "Old", profile = {
  mainFrame = { x = 30, y = -200 },
  layout = { gap = 8 },
  secondary = { x = 0 },
} }
local realBuild = ns.Export.BuildPayload
ns.Export.BuildPayload = function() return oldPayload end
local encodedOld = ns.Export:EncodeProfile("global", "Default")
ns.Export.BuildPayload = realBuild
assert(ns.Export:Import(encodedOld, "global", "OldImport", false))
local imported = SimpleUnitTextDB.globalProfiles.OldImport
eq(imported.mainFrame, nil, "old export converted on import")
eq(imported.elements.playerHealth.x, 26, "old export position converted (30 - gap/2)")
eq(imported.elements.playerHealth.y, -138, "old export y converted (-200 + 80 - 18)")

---------------------------------------------------------------------------
-- 10. v4 -> v5: Auto Detect secondaries switch to the actual count (a druid
--     class layer seeded with a monk's max of 6 showed 5 combo points as 6).
--     An explicitly chosen resource keeps its scaling. Idempotent.
---------------------------------------------------------------------------
ns = login("DRUID", v4Global, v4Char)
local v5Global = persist(SimpleUnitTextDB)
v5Global.version = 4
v5Global.classProfiles = v5Global.classProfiles or {}
v5Global.classProfiles.DRUID = { secondary = { resourceMode = "AUTO", maxValue = 6, valueMode = "SCALED" } }
v5Global.classProfiles.PALADIN = { secondary = { resourceMode = "HOLY_POWER", maxValue = 10, valueMode = "SCALED" } }
v5Global.globalProfiles.Default.secondary.resourceMode = "AUTO"
v5Global.globalProfiles.Default.secondary.valueMode = "SCALED"
v5Global.globalProfiles.Raid = { secondary = { resourceMode = "CHI", maxValue = 6 } }
local v5Char = persist(SimpleUnitTextCharDB)
v5Char.version = 4
v5Char.charProfiles.Default.secondary.resourceMode = "AUTO"
v5Char.charProfiles.Default.secondary.valueMode = "SCALED"
ns = login("DRUID", v5Global, v5Char)
DB = ns.DB
DB:EnsureInitialized()
eq(SimpleUnitTextDB.classProfiles.DRUID.secondary.valueMode, "ACTUAL", "auto-detect class layer switched to actual count")
eq(SimpleUnitTextDB.classProfiles.DRUID.secondary.maxValue, 6, "stored max kept")
eq(SimpleUnitTextDB.classProfiles.PALADIN.secondary.valueMode, "SCALED", "explicit resource keeps scaling")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.valueMode, "ACTUAL", "auto-detect account profile switched")
eq(SimpleUnitTextDB.globalProfiles.Raid.secondary.valueMode, "SCALED", "explicit resource without stored mode stays scaled")
eq(SimpleUnitTextCharDB.charProfiles.Default.secondary.valueMode, "ACTUAL", "auto-detect character profile switched")
eq(DB:GetActiveProfile().secondary.valueMode, "ACTUAL", "druid view uses actual count")
eq(SimpleUnitTextDB.version, ns.DB_VERSION, "v4 root migrated to v5")
SimpleUnitTextDB.classProfiles.DRUID.secondary.valueMode = "SCALED"
local afterChoice = persist(SimpleUnitTextDB)
ns = login("DRUID", afterChoice, persist(SimpleUnitTextCharDB))
ns.DB:EnsureInitialized()
eq(SimpleUnitTextDB.classProfiles.DRUID.secondary.valueMode, "SCALED", "a later manual choice of Scaled is kept")
eq(ns.DB:NewDefaultProfile().secondary.valueMode, "ACTUAL", "new profiles default to actual count")

print("PASS: profile layers, class auto-assignment, migration, edit routing, export/import")
