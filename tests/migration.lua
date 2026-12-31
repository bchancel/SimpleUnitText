-- Run from the repository root with a Lua 5.1 interpreter.
-- Covers bringing SimpleUnitText's account and per-character data over.
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function persist(value)
  if type(value) ~= "table" then return value end
  local copy = {}
  for key, nested in pairs(value) do copy[key] = persist(nested) end
  return copy
end

STANDARD_TEXT_FONT = "font"
time = function() return 1 end
function UnitClass() return "Class", "ROGUE", 4 end
local realPrint = print

-- One login to logout. disk: { account, chars = {}, oldAccount, oldChars = {} }, updated at logout.
local function session(disk, char, broken, play)
  local frames, loads, printed = {}, 0, 0
  function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(_, fn) self.fn = fn end
    frames[#frames + 1] = frame
    return frame
  end
  local function fire(event, ...)
    for _, frame in ipairs(frames) do if frame.events[event] then frame:fn(event, ...) end end
  end
  local enabled = false
  C_AddOns = {
    IsAddOnLoaded = function() return false end,
    EnableAddOn = function(name) eq(name, "SimpleUnitText", "enables the old addon"); enabled = true end,
    LoadAddOn = function(name)
      assert(enabled and name == "SimpleUnitText")
      loads = loads + 1
      if broken then return false, broken end
      SimpleUnitTextDB, SimpleUnitTextCharDB = persist(disk.oldAccount), persist(disk.oldChars[char])
      fire("ADDON_LOADED", name)
      return true
    end,
  }
  print = function() printed = printed + 1 end
  _G.PopUnitText, PopUnitTextDB, PopUnitTextCharDB, SimpleUnitTextDB, SimpleUnitTextCharDB = nil, nil, nil, nil, nil
  local shared = {}
  for _, file in ipairs({ "PopUnitText.lua", "PopUnitText_Features.lua", "PopUnitText_Snap.lua", "PopUnitText_Layout.lua", "PopUnitText_Formats.lua", "PopUnitText_DB.lua", "PopUnitText_Migration.lua" }) do
    assert(loadfile(file))("PopUnitText", shared)
  end
  local ns = _G.PopUnitText
  if disk.account then PopUnitTextDB = persist(disk.account) end
  if disk.chars[char] then PopUnitTextCharDB = persist(disk.chars[char]) end
  fire("ADDON_LOADED", "PopUnitText")
  fire("PLAYER_LOGIN")
  local profile = ns.DB:GetActiveProfile()
  if play then play(ns, profile) end
  fire("PLAYER_LOGOUT")
  disk.account, disk.chars[char] = persist(PopUnitTextDB), persist(PopUnitTextCharDB)
  print = realPrint
  return { ns = ns, profile = profile, loads = loads, printed = printed }
end

-- Make real old data: an account profile, and two characters with their own.
local source = { chars = {}, oldChars = {} }
session(source, "Main", nil, function(ns, profile)
  profile.player.hpText.size = 44
  ns.DB:SetActiveScope(ns.PROFILE_SCOPE_CHARACTER)
  ns.DB:GetActiveProfile().player.hpText.size = 51
end)
session(source, "Alt", nil, function(ns)
  ns.DB:SetActiveScope(ns.PROFILE_SCOPE_CHARACTER)
  ns.DB:GetActiveProfile().player.hpText.size = 33
end)
local disk = { chars = {}, oldAccount = source.account, oldChars = source.chars }

local main = session(disk, "Main")
eq(main.profile.player.hpText.size, 51, "character settings come over")
eq(disk.account.globalProfiles.Default.player.hpText.size, 44, "account settings come over")
eq(main.ns.freshInstall, nil, "an upgrade is not a new install")
eq(main.printed, 0, "no warning")
eq(session(disk, "Main").loads, 0, "the old addon isn't loaded again")

-- An alt that logs in later still gets its own data, without undoing newer account changes.
disk.account.globalProfiles.Default.player.hpText.size = 60
local alt = session(disk, "Alt")
eq(alt.loads, 1, "loaded for this character")
eq(alt.profile.player.hpText.size, 33, "alt settings come over")
eq(disk.account.globalProfiles.Default.player.hpText.size, 60, "account changes made since are kept")
eq(session(disk, "Newbie").ns.freshInstall, nil, "a new character is not a new install")
eq(session(disk, "Newbie").loads, 0, "and is only checked once")

local fresh = session({ chars = {}, oldChars = {} }, "Main")
eq(fresh.ns.freshInstall, true, "new install")
eq(fresh.printed, 0, "no warning for new installs")

-- The old addon can't load: warn, save nothing, retry next login.
local broken = { chars = {}, oldAccount = source.account, oldChars = source.chars }
eq(session(broken, "Main", "MISSING").printed, 1, "warns")
eq(broken.account, nil, "account defaults aren't saved over the old data")
eq(broken.chars.Main, nil, "nor character defaults")
eq(session(broken, "Main").profile.player.hpText.size, 51, "retried")
eq(session(broken, "Alt", "MISSING").printed, 1, "warns for a character")
assert(broken.account, "migrated account data is still saved")
eq(broken.chars.Alt, nil, "character defaults aren't saved")
eq(session(broken, "Alt").profile.player.hpText.size, 33, "character retried")

print("PASS: SimpleUnitText data comes over")
