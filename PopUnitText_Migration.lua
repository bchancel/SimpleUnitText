local _, ns = ...

-- TEMPORARY, from 12.2.2: brings SimpleUnitText's saved data over. Saved data is
-- stored per addon folder and only loads with that folder's addon, so a
-- load-on-demand SimpleUnitText addon (Legacy/SimpleUnitText) ships next to this one.
-- The account data comes over once, and each character's own data the first time
-- that character logs in: removing this loses the settings of characters that
-- haven't logged in since.
-- To remove: delete this file and its TOC line, Legacy/, move-folders in .pkgmeta
-- and tests/migration.lua, and set ns.freshInstall some other way for the popup.
local LEGACY = "SimpleUnitText"

-- PopUnitText_DB.lua creates default tables while loading. The client replaces
-- them when saved data exists, so the same table afterwards means there is none.
local accountAtLoad, characterAtLoad = PopUnitTextDB, PopUnitTextCharDB
local dropAccount, dropCharacter = false, false
local frame = CreateFrame("Frame")

local function Migrate()
  local needsAccount = PopUnitTextDB == accountAtLoad
  local needsCharacter = PopUnitTextCharDB == characterAtLoad
  if not needsAccount and not needsCharacter then
    return
  end

  if not C_AddOns.IsAddOnLoaded(LEGACY) then
    C_AddOns.EnableAddOn(LEGACY) -- it may have been switched off on this character
    local loaded, reason = C_AddOns.LoadAddOn(LEGACY)
    if not loaded then
      -- Keep what couldn't be migrated out of the saved file, so the next login
      -- tries again instead of starting over with defaults.
      ns.migrationProblem = tostring(reason or "unknown")
      dropAccount, dropCharacter = needsAccount, needsCharacter
      return
    end
  end

  -- Copies: the old files stay as they were, as a backup.
  if needsAccount then
    if type(SimpleUnitTextDB) == "table" then
      PopUnitTextDB = ns.DeepCopy(SimpleUnitTextDB)
    else
      ns.freshInstall = true
    end
  end
  if needsCharacter and type(SimpleUnitTextCharDB) == "table" then
    PopUnitTextCharDB = ns.DeepCopy(SimpleUnitTextCharDB)
  end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" then
    if name == ns.name then
      self:UnregisterEvent("ADDON_LOADED")
      Migrate()
    end
  elseif event == "PLAYER_LOGIN" then
    if ns.migrationProblem then
      print("|cffffd100" .. ns.title .. "|r: |cffff4040Couldn't load your SimpleUnitText data|r (" .. ns.migrationProblem
        .. "). It hasn't been deleted, but settings you change now may not be saved. Reinstall " .. ns.title
        .. " with its SimpleUnitText folder, then restart the game.")
    end
  elseif event == "PLAYER_LOGOUT" then
    if dropAccount then PopUnitTextDB = nil end
    if dropCharacter then PopUnitTextCharDB = nil end
  end
end)
