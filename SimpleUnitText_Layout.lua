local _, ns = ...

-- Element registry for the per-element HUD windows, their default settings
-- and the conversion of the pre-v4 single-frame layout (main frame position,
-- gaps, line gaps, target offset, justify) into per-element anchors.
--
-- Element anchors live in the account profile (`profile.elements[key]`); the
-- secondary resource keeps its anchor in the class-owned `profile.secondary`
-- section. An anchor's relativeTo is either another element key (the element
-- is attached and moves with that element's group) or a frame reference
-- understood by ns.Anchors (UIParent, PlayerFrame, CUSTOM, ...), which makes
-- the element a group root.

ns.Layout = ns.Layout or {}
local Layout = ns.Layout
local Snap = ns.Snap

Layout.ELEMENTS = {
  { key = "playerHealth", label = "Player Health", frameName = "SimpleUnitTextPlayerHealthFrame", kind = "health", unit = "player", visibilityKey = "showPlayerHP", styleSection = "player", styleKey = "hpText", presetList = "health" },
  { key = "playerPower", label = "Player Power", frameName = "SimpleUnitTextPlayerPowerFrame", kind = "power", unit = "player", visibilityKey = "showPlayerPower", styleSection = "player", styleKey = "powerText", presetList = "playerPower" },
  { key = "playerAbsorb", label = "Player Shields", frameName = "SimpleUnitTextPlayerAbsorbFrame", kind = "absorb", unit = "player", visibilityKey = "showPlayerAbsorb", styleSection = "player", styleKey = "absorbText", presetList = "absorb" },
  { key = "targetName", label = "Target Name", frameName = "SimpleUnitTextTargetNameFrame", kind = "name", unit = "target", visibilityKey = "showTargetName", styleSection = "target", styleKey = "nameText" },
  { key = "targetHealth", label = "Target Health", frameName = "SimpleUnitTextTargetHealthFrame", kind = "health", unit = "target", visibilityKey = "showTargetHP", styleSection = "target", styleKey = "hpText", presetList = "health" },
  { key = "targetPower", label = "Target Power", frameName = "SimpleUnitTextTargetPowerFrame", kind = "power", unit = "target", visibilityKey = "showTargetPower", styleSection = "target", styleKey = "powerText", presetList = "targetPower" },
  { key = "secondary", label = "Secondary Resource", frameName = "SimpleUnitTextSecondaryFrame", kind = "secondary", unit = "player" },
}

local elementByKey = {}
for index, definition in ipairs(Layout.ELEMENTS) do
  definition.order = index
  elementByKey[definition.key] = definition
end

Layout.ANCHOR_FIELDS = { "point", "relativeTo", "customRelativeTo", "relativePoint", "x", "y" }

Layout.JUSTIFY_ENTRIES = {
  { key = "LEFT", label = "Left" },
  { key = "CENTER", label = "Center" },
  { key = "RIGHT", label = "Right" },
}

-- The single-frame layout every v3 profile was built on.
Layout.LEGACY_MAIN_FRAME = {
  point = "CENTER",
  relativeTo = "UIParent",
  customRelativeTo = "",
  relativePoint = "CENTER",
  x = 0,
  y = -200,
  width = 520,
  height = 160,
  locked = false,
  bgAlpha = 0,
}

Layout.LEGACY_LAYOUT = {
  gap = 8,
  pLineGap = 10,
  tLineGap = 0,
  targetOffsetX = 0,
  targetOffsetY = 0,
  playerPowerJustify = "RIGHT",
  targetPowerJustify = "LEFT",
}

Layout.LEGACY_SECONDARY_ANCHOR = {
  point = "TOP",
  relativeTo = "SimpleUnitTextFrame",
  customRelativeTo = "",
  relativePoint = "BOTTOM",
  x = 0,
  y = -16,
}

-- Inside the old main frame, the player block's top-right corner (where the
-- player health text was pinned) sat 18px below the frame's top centre,
-- shifted left by half the player/target gap.
local LEGACY_BLOCK_TOP_INSET = 18

function Layout.GetElement(key)
  return elementByKey[key]
end

function Layout.IsElementKey(key)
  return key ~= nil and elementByKey[key] ~= nil
end

function Layout.GetLabel(key)
  local definition = elementByKey[key]
  return definition and definition.label or tostring(key or "")
end

local function Num(tbl, key, default)
  local value = type(tbl) == "table" and tonumber(tbl[key]) or nil
  if value == nil then
    return default
  end
  return value
end

local function ValidPoint(value)
  if Snap.IsValidPoint(value) then
    return value
  end
  return nil
end

local function NewAnchor(point, relativeTo, relativePoint, x, y, customRelativeTo)
  return {
    point = point,
    relativeTo = relativeTo,
    customRelativeTo = customRelativeTo or "",
    relativePoint = relativePoint,
    x = x,
    y = y,
  }
end

-- Display settings stored next to each element's anchor.
function Layout.NewElementSettings(key)
  local settings = {
    justify = "LEFT",
    width = 0,
    bgAlpha = 0,
  }
  if key == "playerHealth" then
    settings.format = "PERCENT"
    settings.justify = "RIGHT"
    settings.fadeAtFull = false
  elseif key == "playerPower" then
    settings.format = "AUTO"
    settings.justify = "RIGHT"
  elseif key == "playerAbsorb" then
    settings.format = "SHORT"
    settings.justify = "RIGHT"
    settings.showHealAbsorb = false
  elseif key == "targetName" then
    settings.maxWidth = 180
    settings.showLevel = true
    settings.showClassification = true
  elseif key == "targetHealth" then
    settings.format = "PERCENT"
    settings.fadeAtFull = false
  elseif key == "targetPower" then
    settings.format = "PERCENT"
  end
  return settings
end

local function WithAnchor(settings, anchor)
  for _, field in ipairs(Layout.ANCHOR_FIELDS) do
    settings[field] = anchor[field]
  end
  return settings
end

-- Where the old layout put the player health text, plus the numbers needed to
-- convert other anchors that referenced the old main frame.
function Layout.LegacyGeometry(mainFrame, layout)
  mainFrame = type(mainFrame) == "table" and mainFrame or {}
  layout = type(layout) == "table" and layout or {}

  local width = math.max(1, Num(mainFrame, "width", Layout.LEGACY_MAIN_FRAME.width))
  local height = math.max(1, Num(mainFrame, "height", Layout.LEGACY_MAIN_FRAME.height))
  local gap = Num(layout, "gap", Layout.LEGACY_LAYOUT.gap)
  local halfGap = math.floor(gap / 2)
  local point = ValidPoint(mainFrame.point) or "CENTER"
  local relativePoint = ValidPoint(mainFrame.relativePoint) or point

  local relativeTo = mainFrame.relativeTo
  if relativeTo == nil or relativeTo == "" or relativeTo == "SimpleUnitTextFrame" then
    -- The old frame could not anchor to itself; Anchors.Apply used UIParent.
    relativeTo = "UIParent"
  elseif relativeTo == "SimpleUnitTextSecondaryFrame" then
    relativeTo = "secondary"
  end

  local pointX, pointY = Snap.PointInSize(point, width, height)
  local topX, topY = Snap.PointInSize("TOP", width, height)

  return {
    width = width,
    height = height,
    gap = gap,
    halfGap = halfGap,
    root = NewAnchor(
      "TOPRIGHT",
      relativeTo,
      relativePoint,
      Num(mainFrame, "x", Layout.LEGACY_MAIN_FRAME.x) + (topX - pointX) - halfGap,
      Num(mainFrame, "y", Layout.LEGACY_MAIN_FRAME.y) + (topY - pointY) - LEGACY_BLOCK_TOP_INSET,
      relativeTo == "CUSTOM" and (mainFrame.customRelativeTo or "") or ""
    ),
  }
end

-- Builds profile.elements reproducing the old single-frame look: player
-- health is the group root at the old frame position, the other lines are
-- attached with the old gaps as offsets.
function Layout.BuildElementsFromLegacy(mainFrame, layout)
  layout = type(layout) == "table" and layout or {}
  local geometry = Layout.LegacyGeometry(mainFrame, layout)
  local pLineGap = Num(layout, "pLineGap", Layout.LEGACY_LAYOUT.pLineGap)
  local tLineGap = Num(layout, "tLineGap", Layout.LEGACY_LAYOUT.tLineGap)
  local targetOffsetX = Num(layout, "targetOffsetX", Layout.LEGACY_LAYOUT.targetOffsetX)
  local targetOffsetY = Num(layout, "targetOffsetY", Layout.LEGACY_LAYOUT.targetOffsetY)
  local targetPowerRight = layout.targetPowerJustify == "RIGHT"
  local background = math.max(0, math.min(1, Num(mainFrame, "bgAlpha", 0)))

  local elements = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    if definition.key ~= "secondary" then
      elements[definition.key] = Layout.NewElementSettings(definition.key)
    end
  end

  WithAnchor(elements.playerHealth, geometry.root)
  -- The old player power line hung off the health text's bottom-right corner
  -- (its justify option never moved it), offset by pLineGap - 6.
  WithAnchor(elements.playerPower, NewAnchor("TOPRIGHT", "playerHealth", "BOTTOMRIGHT", 0, -(pLineGap - 6)))
  WithAnchor(elements.targetHealth, NewAnchor("TOPLEFT", "playerHealth", "TOPRIGHT", geometry.gap + targetOffsetX, targetOffsetY))
  if targetPowerRight then
    WithAnchor(elements.targetPower, NewAnchor("TOPRIGHT", "targetHealth", "BOTTOMRIGHT", 0, -tLineGap))
    elements.targetPower.justify = "RIGHT"
  else
    WithAnchor(elements.targetPower, NewAnchor("TOPLEFT", "targetHealth", "BOTTOMLEFT", 0, -tLineGap))
    elements.targetPower.justify = "LEFT"
  end
  -- New elements (disabled by default) start attached to the group.
  WithAnchor(elements.playerAbsorb, NewAnchor("TOPRIGHT", "playerPower", "BOTTOMRIGHT", 0, -4))
  WithAnchor(elements.targetName, NewAnchor("BOTTOMLEFT", "targetHealth", "TOPLEFT", 0, 4))

  -- The old frame background covered every line; give each migrated line the
  -- same backdrop opacity.
  for _, key in ipairs({ "playerHealth", "playerPower", "targetHealth", "targetPower" }) do
    elements[key].bgAlpha = background
  end

  return elements, geometry
end

-- Rewrites a secondary-resource anchor that referenced the old main frame so
-- it points at the player health element instead, at the same screen spot.
-- fillLegacyDefaults treats missing anchor fields as the pre-v4 defaults
-- (export strings omit default values).
function Layout.ConvertLegacySecondaryAnchor(secondary, geometry, fillLegacyDefaults)
  if type(secondary) ~= "table" then
    return secondary
  end
  geometry = geometry or Layout.LegacyGeometry(nil, nil)
  if fillLegacyDefaults then
    for field, value in pairs(Layout.LEGACY_SECONDARY_ANCHOR) do
      if secondary[field] == nil then
        secondary[field] = value
      end
    end
  end

  local relativeTo = secondary.relativeTo
  if relativeTo == "SimpleUnitTextFrame" then
    local relativePoint = ValidPoint(secondary.relativePoint) or ValidPoint(secondary.point) or "CENTER"
    local pointX, pointY = Snap.PointInSize(relativePoint, geometry.width, geometry.height)
    local topX, topY = Snap.PointInSize("TOP", geometry.width, geometry.height)
    secondary.relativeTo = "playerHealth"
    secondary.customRelativeTo = ""
    secondary.relativePoint = "TOPRIGHT"
    secondary.x = Num(secondary, "x", 0) + (pointX - topX) + geometry.halfGap
    secondary.y = Num(secondary, "y", 0) + (pointY - topY) + LEGACY_BLOCK_TOP_INSET
  elseif relativeTo == "SimpleUnitTextSecondaryFrame" then
    -- Self-anchors already fell back to the screen.
    secondary.relativeTo = "UIParent"
  end
  -- One Lock HUD toggle (profile.hud.locked) now covers every element.
  secondary.locked = nil
  return secondary
end

function Layout.NewDefaultElements()
  return (Layout.BuildElementsFromLegacy(Layout.LEGACY_MAIN_FRAME, Layout.LEGACY_LAYOUT))
end

function Layout.NewDefaultSecondaryAnchor()
  local anchor = {}
  for field, value in pairs(Layout.LEGACY_SECONDARY_ANCHOR) do
    anchor[field] = value
  end
  return Layout.ConvertLegacySecondaryAnchor(anchor, Layout.LegacyGeometry(Layout.LEGACY_MAIN_FRAME, Layout.LEGACY_LAYOUT), false)
end

function Layout.GetDefaultAnchor(key)
  if key == "secondary" then
    return Layout.NewDefaultSecondaryAnchor()
  end
  local elements = Layout.NewDefaultElements()
  local anchor = {}
  for _, field in ipairs(Layout.ANCHOR_FIELDS) do
    anchor[field] = elements[key] and elements[key][field]
  end
  return anchor
end

--------------------------------------------------------------------------------
-- Profile accessors (settings only)
--------------------------------------------------------------------------------

function Layout.GetAnchor(profile, key)
  if type(profile) ~= "table" then
    return nil
  end
  if key == "secondary" then
    return profile.secondary
  end
  return type(profile.elements) == "table" and profile.elements[key] or nil
end

function Layout.GetAnchorMap(profile)
  local anchors = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    local anchor = Layout.GetAnchor(profile, definition.key)
    anchors[definition.key] = anchor and anchor.relativeTo or "UIParent"
  end
  return anchors
end

function Layout.IsEnabled(profile, key)
  local visibility = type(profile) == "table" and profile.visibility or nil
  if type(visibility) ~= "table" then
    return false
  end
  if key == "secondary" then
    return visibility.showSecondary == true and type(profile.secondary) == "table" and profile.secondary.enabled == true
  end
  local definition = elementByKey[key]
  return definition ~= nil and visibility[definition.visibilityKey] == true
end

function Layout.SetEnabled(profile, key, enabled)
  enabled = enabled == true
  if key == "secondary" then
    -- secondary.enabled is the per-class switch (class layer); keep the
    -- account-wide visibility flag on so other classes keep their choice.
    if enabled then
      profile.visibility.showSecondary = true
    end
    profile.secondary.enabled = enabled
    return
  end
  local definition = elementByKey[key]
  if definition then
    profile.visibility[definition.visibilityKey] = enabled
  end
end

-- Copies only the anchor fields of the default position into the element.
function Layout.ResetAnchor(profile, key)
  local anchor = Layout.GetAnchor(profile, key)
  if not anchor then
    return false
  end
  local defaults = Layout.GetDefaultAnchor(key)
  local anchors = Layout.GetAnchorMap(profile)
  if Layout.IsElementKey(defaults.relativeTo) and Snap.WouldCreateCycle(anchors, key, defaults.relativeTo) then
    -- The default parent is now attached to this element; place it on the
    -- screen instead of creating a loop.
    defaults = NewAnchor("CENTER", "UIParent", "CENTER", 0, -150)
  end
  for _, field in ipairs(Layout.ANCHOR_FIELDS) do
    anchor[field] = defaults[field]
  end
  return true
end

-- Detaches the elements that close anchor loops (settings repair at apply
-- time; offsets are kept, the element is re-rooted on the screen).
function Layout.RepairCycles(profile)
  local breaks = Snap.FindCycleBreaks(Layout.GetAnchorMap(profile))
  for _, key in ipairs(breaks) do
    local anchor = Layout.GetAnchor(profile, key)
    if anchor then
      anchor.relativeTo = "UIParent"
      anchor.customRelativeTo = ""
    end
  end
  return breaks
end
