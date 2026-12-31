-- Run from the repository root with a Lua 5.1 interpreter.
-- Covers the one-time rename popup and the import parser.
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

STANDARD_TEXT_FONT = "font"
time = function() return 1 end
function UnitClass() return "Class", "ROGUE", 4 end
StaticPopupDialogs = {}
local combat, shown, frames, timers
function InCombatLockdown() return combat end
function StaticPopup_Show(name, text)
  shown[#shown + 1] = text
  StaticPopupDialogs[name].OnHide()
end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
C_AddOns = {
  IsAddOnLoaded = function() return false end,
  EnableAddOn = function() end,
  LoadAddOn = function() return true end, -- no old data
}
function CreateFrame()
  local frame = { events = {} }
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterEvent(event) self.events[event] = nil end
  function frame:SetScript(_, fn) self.fn = fn end
  frames[#frames + 1] = frame
  return frame
end
local function handler(event, ...)
  for _, frame in ipairs(frames) do if frame.events[event] then frame:fn(event, ...) end end
end

local ns
local function login(saved)
  combat, shown, timers, frames = false, {}, {}, {}
  _G.PopUnitText, PopUnitTextDB, PopUnitTextCharDB = nil, nil, nil
  local shared = {}
  for _, file in ipairs({ "PopUnitText.lua", "PopUnitText_Features.lua", "PopUnitText_Snap.lua", "PopUnitText_Layout.lua", "PopUnitText_Formats.lua", "PopUnitText_DB.lua", "PopUnitText_Migration.lua", "PopUnitText_Export.lua", "PopUnitText_Rebrand.lua" }) do
    assert(loadfile(file))("PopUnitText", shared)
  end
  ns = _G.PopUnitText
  if saved then PopUnitTextDB = saved end
  handler("ADDON_LOADED", "OtherAddon")
  handler("ADDON_LOADED", "PopUnitText")
  handler("PLAYER_LOGIN")
end
local function runTimers() for _, fn in ipairs(timers) do fn() end end

login(); runTimers()
eq(#shown, 0, "new installs never see it")
local saved = PopUnitTextDB
login(saved); runTimers()
eq(#shown, 0, "and don't on later logins")
saved.renameNoticeSeen, saved.rebrandNoticeSeen = nil, true
login(saved); combat = true; runTimers()
eq(#shown, 0, "waits for combat to end")
combat = false; handler("PLAYER_REGEN_ENABLED")
eq(#shown, 1, "shown after combat, also to players who closed the earlier popup")
assert(shown[1]:find("is now", 1, true) and shown[1]:find("PopUnitText", 1, true), "says the change has happened")
login(saved); runTimers()
eq(#shown, 0, "shown once per account")

-- Import parser: round trip, and shared strings can never run code.
local Export = ns.Export
local profile = ns.DB:GetActiveProfile()
profile.player.hpText.fontFile = 'Odd "name"\\path\n\r\0' .. "1\200"
profile.secondary.x = -12.5e-7
profile.secondary.graphics.style = "ARC"
local text = Export:EncodeProfile()
local payload = assert(Export:Decode(text))
eq(payload.profile.player.hpText.fontFile, profile.player.hpText.fontFile, "strings survive")
eq(payload.profile.secondary.x, profile.secondary.x, "numbers survive")
eq(payload.profile.secondary.graphics.style, "ARC", "graphics are exported")

local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function encode(raw)
  while #raw % 3 ~= 0 do raw = raw .. " " end
  return "SUT1:" .. raw:gsub("...", function(chunk)
    local a, b, c = chunk:byte(1, 3)
    local n, out = a * 65536 + b * 256 + c, ""
    for _, shift in ipairs({ 262144, 4096, 64, 1 }) do
      local i = math.floor(n / shift) % 64 + 1
      out = out .. alphabet:sub(i, i)
    end
    return out
  end)
end
assert(Export:Decode(encode('return {["version"]=1,["profile"]={},}')), "plain data accepted")
for _, code in ipairs({
  'return (function() HACKED = true return {version=1,profile={}} end)()',
  'HACKED = true return {["version"]=1,["profile"]={}}',
  'return {["version"]=1,["profile"]={}} , rawset(_G, "HACKED", true)',
  'return {["version"]=1,["profile"]=setmetatable({}, {})}',
  'return {["version"]=1,["profile"]={["x"]="unfinished}}',
  'return ' .. ("{[1]="):rep(500),
  'return {[nil]=1}', 'return', '',
}) do
  local result, err = Export:Decode(encode(code))
  eq(result, nil, "rejected: " .. code:sub(1, 40))
  assert(type(err) == "string", "explains the failure")
end
eq(HACKED, nil, "no code ran")

print("PASS: rename popup and import parser")
