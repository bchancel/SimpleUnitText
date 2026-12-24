-- Run from the repository root with a Lua 5.1 interpreter.
-- Covers the one-time rename popup and the import parser.
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

STANDARD_TEXT_FONT = "font"
time = function() return 1 end
function UnitClass() return "Class", "ROGUE", 4 end
StaticPopupDialogs = {}
local build, combat, shown, handler, events, timers
function GetBuildInfo() return "", "", "", build end
function InCombatLockdown() return combat end
function StaticPopup_Show(name, text)
  shown[#shown + 1] = text
  StaticPopupDialogs[name].OnHide()
end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
function CreateFrame()
  events = {}
  return {
    RegisterEvent = function(_, event) events[event] = true end,
    UnregisterEvent = function(_, event) events[event] = nil end,
    SetScript = function(self, _, fn) handler = function(...) if events[(...)] then fn(self, ...) end end end,
  }
end

local ns
local function login(patch, saved)
  build, combat, shown, timers = patch, false, {}, {}
  _G.SimpleUnitText, SimpleUnitTextDB, SimpleUnitTextCharDB = nil, nil, nil
  local shared = {}
  for _, file in ipairs({ "SimpleUnitText.lua", "SimpleUnitText_Features.lua", "SimpleUnitText_Snap.lua", "SimpleUnitText_Layout.lua", "SimpleUnitText_Formats.lua", "SimpleUnitText_DB.lua", "SimpleUnitText_Export.lua", "SimpleUnitText_Rebrand.lua" }) do
    assert(loadfile(file))("SimpleUnitText", shared)
  end
  ns = _G.SimpleUnitText
  if saved then SimpleUnitTextDB = saved end
  handler("ADDON_LOADED", "OtherAddon")
  handler("ADDON_LOADED", "SimpleUnitText")
  handler("PLAYER_LOGIN")
end
local function runTimers() for _, fn in ipairs(timers) do fn() end end

login(120107); local saved = SimpleUnitTextDB
runTimers()
eq(#shown, 1, "shown before the patch, also to new users")
assert(shown[1]:find("officially becoming", 1, true) and shown[1]:find("Pop UnitText", 1, true), "announces the change")
login(120107, saved); runTimers()
eq(#shown, 0, "shown once per account")
login(120200, saved); runTimers()
eq(#shown, 0, "not repeated after the patch")
saved.rebrandNoticeSeen = nil
login(120200, saved); combat = true; runTimers()
eq(#shown, 0, "waits for combat to end")
combat = false; handler("PLAYER_REGEN_ENABLED")
eq(#shown, 1, "shown after combat")
assert(shown[1]:find("is now", 1, true), "says the change has happened")
login(120200); runTimers()
eq(#shown, 0, "new installs after the patch never see it")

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
