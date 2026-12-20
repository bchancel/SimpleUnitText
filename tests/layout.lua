-- Run from the repository root with a Lua 5.1 interpreter: lua tests/layout.lua
-- Pure tests for snapping, the element anchor graph, the v3 layout geometry
-- conversion, format presets, the name line and visibility rules. No widget
-- mocks: these modules do not touch the WoW API at load time.
local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local ns = {}
for _, file in ipairs({ "SimpleUnitText_Features.lua", "SimpleUnitText_Snap.lua", "SimpleUnitText_Layout.lua", "SimpleUnitText_Formats.lua", "SimpleUnitText_Visibility.lua" }) do
  assert(loadfile(file))("SimpleUnitText", ns)
end
local Snap, Layout, Formats, Visibility = ns.Snap, ns.Layout, ns.Formats, ns.Visibility

---------------------------------------------------------------------------
-- Snapping
---------------------------------------------------------------------------
local target = Snap.MakeRect(100, 100, 60, 20) -- left 100, right 160, bottom 100, top 120
local candidates = { { key = "playerHealth", rect = target } }

-- Dropped 6px right of the target, tops 3px apart: attach to the right edge,
-- tops aligned.
local snap = Snap.FindSnap(Snap.MakeRect(166, 97, 40, 20), candidates, 10)
assert(snap, "snaps within distance")
eq(snap.key, "playerHealth", "snap target")
eq(snap.point, "TOPLEFT", "side attach point")
eq(snap.relativePoint, "TOPRIGHT", "side attach relative point")
eq(snap.x, 0, "flush against the edge")
eq(snap.y, 0, "tops aligned")

-- Dropped below, left edges 4px apart: stack under the target.
snap = Snap.FindSnap(Snap.MakeRect(104, 75, 40, 20), candidates, 10)
eq(snap.point, "TOPLEFT", "stack point")
eq(snap.relativePoint, "BOTTOMLEFT", "stack relative point")
eq(snap.x, 0, "left edges aligned")

-- Below but horizontally offset beyond the distance: keep the offset.
snap = Snap.FindSnap(Snap.MakeRect(130, 75, 80, 20), candidates, 10)
eq(snap.point, "TOPLEFT", "stack keeps left reference")
eq(snap.x, 30, "horizontal offset kept")

-- Right edges aligned under the target.
snap = Snap.FindSnap(Snap.MakeRect(140, 75, 20, 20), candidates, 5)
eq(snap.point, "TOPRIGHT", "right aligned stack")
eq(snap.relativePoint, "BOTTOMRIGHT", "right aligned stack relative point")

-- Too far away: no snap. Distance 0 disables snapping.
eq(Snap.FindSnap(Snap.MakeRect(200, 100, 20, 20), candidates, 10), nil, "no snap beyond distance")
eq(Snap.FindSnap(Snap.MakeRect(166, 100, 20, 20), candidates, 0), nil, "zero distance disables snapping")

-- The closest of several candidates wins.
snap = Snap.FindSnap(Snap.MakeRect(163, 100, 20, 20), {
  { key = "far", rect = Snap.MakeRect(100, 100, 55, 20) },
  { key = "near", rect = target },
}, 10)
eq(snap.key, "near", "closest candidate wins")

-- Anchor offset math.
local x, y = Snap.AnchorOffset(Snap.MakeRect(10, 10, 10, 10), "TOPLEFT", Snap.MakeRect(0, 0, 100, 100), "CENTER")
eq(x, -40, "anchor offset x")
eq(y, -30, "anchor offset y")

---------------------------------------------------------------------------
-- Anchor graph: groups and cycles
---------------------------------------------------------------------------
local anchors = {
  playerHealth = "UIParent",
  playerPower = "playerHealth",
  targetHealth = "playerHealth",
  targetPower = "targetHealth",
  secondary = "PlayerFrame",
}
eq(Snap.GetRoot(anchors, "targetPower"), "playerHealth", "root of a chain")
eq(Snap.GetRoot(anchors, "secondary"), "secondary", "blizzard-anchored element is its own root")
local members, root = Snap.GetGroupMembers(anchors, "targetPower")
eq(root, "playerHealth", "group root")
eq(table.concat(members, ","), "playerHealth,playerPower,targetHealth,targetPower", "group members")
local descendants = Snap.GetDescendants(anchors, "targetHealth")
assert(descendants.targetHealth and descendants.targetPower and not descendants.playerHealth, "descendants of a member")

eq(Snap.WouldCreateCycle(anchors, "playerHealth", "targetPower"), true, "attaching root to its descendant is a cycle")
eq(Snap.WouldCreateCycle(anchors, "playerHealth", "playerHealth"), true, "self attach is a cycle")
eq(Snap.WouldCreateCycle(anchors, "targetPower", "playerPower"), false, "attaching across the group is fine")
eq(Snap.WouldCreateCycle(anchors, "secondary", "targetPower"), false, "attaching another root is fine")

local broken = { a = "b", b = "c", c = "a", d = "a", e = "UIParent", f = "f" }
local breaks = Snap.FindCycleBreaks(broken)
eq(#breaks, 2, "one break per loop")
for _, key in ipairs(breaks) do broken[key] = "UIParent" end
eq(#Snap.FindCycleBreaks(broken), 0, "breaking the reported keys removes all loops")
eq(broken.d, "a", "elements outside loops are untouched")

-- Layout.RepairCycles on a profile.
local profile = { elements = Layout.NewDefaultElements(), secondary = Layout.NewDefaultSecondaryAnchor() }
profile.elements.playerHealth.relativeTo = "targetPower"
local repaired = Layout.RepairCycles(profile)
eq(#repaired, 1, "one element detached")
eq(Snap.FindCycleBreaks(Layout.GetAnchorMap(profile))[1], nil, "profile graph acyclic after repair")

-- ResetAnchor avoids recreating a loop with the default parent.
profile = { elements = Layout.NewDefaultElements(), secondary = Layout.NewDefaultSecondaryAnchor() }
profile.elements.playerHealth.relativeTo = "UIParent"
profile.elements.playerHealth.relativeTo = "playerPower"
profile.elements.playerPower.relativeTo = "UIParent"
Layout.ResetAnchor(profile, "playerPower")
eq(profile.elements.playerPower.relativeTo, "UIParent", "reset does not attach to its own child")
eq(#Snap.FindCycleBreaks(Layout.GetAnchorMap(profile)), 0, "no loop after reset")

---------------------------------------------------------------------------
-- v3 geometry: the migrated root lands where the old health text was.
---------------------------------------------------------------------------
local screen = Snap.MakeRect(0, 0, 1920, 1080)
local function Place(point, relativePoint, px, py, width, height)
  -- Rect of a frame anchored to the screen (like the old main frame).
  local rx, ry = Snap.PointInRect(screen, relativePoint)
  local ox, oy = Snap.PointInSize(point, width, height)
  return Snap.MakeRect(rx + px - ox, ry + py - oy, width, height)
end
for _, case in ipairs({
  { point = "CENTER", relativePoint = "CENTER", x = 0, y = -200, width = 520, height = 160, gap = 8 },
  { point = "BOTTOM", relativePoint = "BOTTOM", x = 37, y = 210, width = 400, height = 120, gap = 21 },
  { point = "TOPLEFT", relativePoint = "LEFT", x = 15, y = 40, width = 300, height = 90, gap = 0 },
}) do
  local mainFrame = { point = case.point, relativeTo = "UIParent", relativePoint = case.relativePoint, x = case.x, y = case.y, width = case.width, height = case.height }
  local old = Place(case.point, case.relativePoint, case.x, case.y, case.width, case.height)
  local topX, topY = Snap.PointInRect(old, "TOP")
  local oldHealthX, oldHealthY = topX - math.floor(case.gap / 2), topY - 18

  local rootAnchor = Layout.LegacyGeometry(mainFrame, { gap = case.gap }).root
  local ax, ay = Snap.PointInRect(screen, rootAnchor.relativePoint)
  eq(rootAnchor.point, "TOPRIGHT", "root anchors the health text's top-right corner")
  eq(ax + rootAnchor.x, oldHealthX, case.point .. " root x reproduces old position")
  eq(ay + rootAnchor.y, oldHealthY, case.point .. " root y reproduces old position")
end

-- The default layout is the converted pre-v4 default.
local defaults = Layout.NewDefaultElements()
eq(defaults.playerHealth.relativeTo, "UIParent", "default root on screen")
eq(defaults.playerHealth.x, -4, "default root x")
eq(defaults.playerHealth.y, -138, "default root y")
eq(defaults.playerPower.relativeTo, "playerHealth", "default power attached")
eq(defaults.targetHealth.x, 8, "default target gap")
eq(defaults.playerAbsorb.relativeTo, "playerPower", "new shields line attached to the group")
eq(defaults.targetName.relativeTo, "targetHealth", "new name line attached to the group")

---------------------------------------------------------------------------
-- Presets
---------------------------------------------------------------------------
eq(Formats.GetDefaultPreset("health"), "PERCENT", "health default keeps the old display")
eq(Formats.GetDefaultPreset("playerPower"), "AUTO", "player power default keeps the old display")
eq(Formats.GetDefaultPreset("targetPower"), "PERCENT", "target power default keeps the old display")
eq(#Formats.GetPresetEntries("health"), 7, "seven value presets")
eq(Formats.NormalizePreset("health", "AUTO"), "PERCENT", "AUTO is player-power only")
eq(Formats.NormalizePreset("absorb", "PERCENT"), "SHORT", "absorb offers no percent preset")
eq(Formats.GetFormatString("CURRENT_MAX", true), "%s / %s", "formatter slots")
eq(Formats.GetFormatString("CURRENT_MAX", false), "%.0f / %.0f", "raw number slots")
eq(Formats.GetFormatString("PERCENT_SIGN", true), "%.0f%%", "percent sign escaped")
UnitHealthMissing = nil
eq(Formats.IsPresetSupported("health", "MISSING"), false, "preset needing a missing API is unsupported")
UnitHealthMissing = function() end
eq(Formats.IsPresetSupported("health", "MISSING"), true, "supported when the API exists")
local rules = Formats.BuildRuleBreakpoints("-", true)
eq(rules[1].threshold, 0, "zero rule first")
eq(rules[1].format, "", "zero renders empty")

---------------------------------------------------------------------------
-- Status and name line
---------------------------------------------------------------------------
UnitIsConnected = function() return false end
eq(Formats.GetUnitStatus("target"), "OFFLINE", "offline status")
UnitIsConnected = function() return true end
UnitIsGhost = function() return true end
UnitIsDeadOrGhost = function() return true end
eq(Formats.GetUnitStatus("player"), "GHOST", "ghost wins over dead")
UnitIsGhost = function() return false end
eq(Formats.GetUnitStatus("player"), "DEAD", "dead status")
UnitIsDeadOrGhost = function() return false end
eq(Formats.GetUnitStatus("player"), nil, "alive")

eq(Formats.BuildNameFormat(70, "elite", false, {}), "70+ %s", "level + elite")
eq(Formats.BuildNameFormat(-1, "normal", true, {}), "??B %s", "boss of unknown level")
eq(Formats.BuildNameFormat(70, "rare", false, { showLevel = false }), "R %s", "level hidden")
eq(Formats.BuildNameFormat(70, "rareelite", false, { showClassification = false }), "70 %s", "classification hidden")
eq(Formats.BuildNameFormat(nil, nil, false, { showClassification = false }), "%s", "name only")
local colored = Formats.BuildNameFormat(10, nil, false, { levelColor = { r = 1, g = 0, b = 0 } })
eq(colored, "|cffff000010|r %s", "level colored")

---------------------------------------------------------------------------
-- Visibility rules
---------------------------------------------------------------------------
local vis = { combatAlpha = 1, oocAlpha = 0.6, oocNoTargetAlpha = 0.3, hideInVehicle = true, hideInPetBattle = true }
local alpha, hidden = Visibility.Resolve(vis, { inCombat = true })
eq(alpha, 1, "combat alpha")
alpha = Visibility.Resolve(vis, { hasTarget = true })
eq(alpha, 0.6, "ooc with target")
alpha = Visibility.Resolve(vis, {})
eq(alpha, 0.3, "ooc without target")
alpha, hidden = Visibility.Resolve(vis, { inVehicle = true, inCombat = true })
eq(hidden, true, "hidden in vehicle even in combat")
alpha, hidden = Visibility.Resolve(vis, { inPetBattle = true })
eq(hidden, true, "hidden in pet battle")
alpha, hidden = Visibility.Resolve(vis, { inPetBattle = true, editing = true })
eq(alpha, 1, "placement mode overrides")
eq(hidden, false, "placement mode never hides")
alpha, hidden = Visibility.Resolve({ oocNoTargetAlpha = 0 }, {})
eq(hidden, true, "zero alpha hides")
eq(Visibility.HasRules({ combatAlpha = 1, oocAlpha = 1, oocNoTargetAlpha = 1 }), false, "default rules need no events")
eq(Visibility.HasRules(vis), true, "custom rules need events")

print("PASS: snapping, anchor graph, v3 geometry, presets, status, name line, visibility")
