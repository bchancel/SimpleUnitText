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
  for _, file in ipairs({ "SimpleUnitText.lua", "SimpleUnitText_DB.lua", "SimpleUnitText_Export.lua", "SimpleUnitText_ProfilesUI.lua" }) do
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
eq(SimpleUnitTextDB.version, 3, "fresh global root version")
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
view.mainFrame = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", x = 5, y = 6 }
DB:NormalizeActiveProfile()
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 77, "secondary edit stored in rogue layer")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, 0, "account secondary untouched by class edit")
eq(SimpleUnitTextDB.globalProfiles.Default.player.hpText.size, 51, "font edit stored in account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.mainFrame.x, 5, "reassigned section synced to account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.mainFrame.width, 520, "reassigned section normalized")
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
eq(view.secondary.x, 0, "mage seeded from the account profile, not the rogue layer")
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
eq(DB:GetActiveProfile().secondary.x, 0, "reset class layer to defaults")
eq(DB:GetActiveProfile().secondary.resourceMode, "AUTO", "reset class layer resource mode")
eq(SimpleUnitTextDB.globalProfiles.Default.player.hpText.size, 60, "class reset keeps account settings")
DB:GetActiveProfile().secondary.x = 12
DB:DeleteClassProfile("ROGUE")
eq(SimpleUnitTextDB.classProfiles.ROGUE, nil, "class layer deleted")
eq(DB:GetActiveProfile().secondary.x, 0, "deleted class layer reseeds from account profile")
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
  assert(({ version = true, exportedAt = true, sourceScope = true, sourceProfileName = true, profile = true })[key], "unexpected payload key " .. tostring(key))
end
local copy = DB:GetProfileCopy()
eq(copy.secondary ~= DB:GetActiveProfile().secondary, true, "profile copy does not share class tables")
eq(copy.player ~= DB:GetActiveProfile().player, true, "profile copy does not share account tables")
savedGlobal = logout()

ns = login("PALADIN", savedGlobal, nil)
DB = ns.DB
eq(DB:GetActiveProfile().secondary.x, 0, "paladin starts from account profile")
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
eq(SimpleUnitTextDB.version, 3, "global root migrated")
eq(SimpleUnitTextCharDB.version, 3, "character root migrated")
eq(view.secondary.x, 20, "migrated rogue keeps the secondary it saw (Raid)")
eq(view.player.hpText.size, 45, "migrated rogue keeps account settings")
eq(SimpleUnitTextDB.classProfiles.ROGUE.secondary.x, 20, "rogue layer seeded from Raid")
eq(SimpleUnitTextDB.globalProfiles.Raid.secondary.x, 20, "account profile secondary retained")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, 10, "other account profiles retained")
eq(SimpleUnitTextCharDB.charProfiles.Alt.secondary.x, 31, "character profiles retained")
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
eq(view.secondary.x, 20, "second migrated rogue uses the shared rogue layer")
eq(view.player.hpText.size, 40, "second migrated rogue keeps its account profile")
eq(SimpleUnitTextDB.globalProfiles.Default.secondary.x, 10, "second rogue's account secondary retained")

-- A v2 character in character scope keeps its character profile and does
-- not seed a class layer.
local charScopeV2 = persist(v2Char)
charScopeV2.scope = "character"
charScopeV2.charProfile = "Alt"
ns = login("WARLOCK", persist(v2Global), charScopeV2)
view = ns.DB:GetActiveProfile()
eq(view.secondary.x, 31, "character-scope migration keeps character profile")
eq(SimpleUnitTextDB.classProfiles.WARLOCK, nil, "character-scope migration does not seed class layer")

-- Legacy (pre-v2) flat layout still migrates and gains a class layer.
ns = login("DRUID", { frameX = 12, frameY = 34, fontPHp = 30, activeProfile = "Default" }, nil)
view = ns.DB:GetActiveProfile()
eq(view.mainFrame.x, 12, "legacy layout migrated")
eq(view.player.hpText.size, 30, "legacy fonts migrated")
eq(type(SimpleUnitTextDB.classProfiles.DRUID), "table", "legacy migration gets class layer")
eq(SimpleUnitTextDB.version, 3, "legacy migration version")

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

print("PASS: profile layers, class auto-assignment, migration, edit routing, export/import")
