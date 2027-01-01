local _, ns = ...

-- Per-element HUD windows: one small frame per text element, positioned from
-- the profile's element anchors. Handles placement mode (outline + label),
-- dragging with edge snapping, group moves and detaching. Positions are only
-- applied at settings time; the only OnUpdate runs while a drag is active.

local Layout = ns.Layout
local Snap = ns.Snap

local ElementFrames = {}
ns.ElementFrames = ElementFrames

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local Theme = ns.ui.Theme
local OUTLINE_COLOR = Theme.GetColor("accentBright")
local SNAP_COLOR = { 1.00, 0.82, 0.25 }
local shortLabels = {
  playerHealth = "HP", playerPower = "Power", playerAbsorb = "Shield",
  targetHealth = "T HP", targetPower = "T Pow", targetName = "Name", secondary = "Res",
}
local DRAG_POLL_INTERVAL = 0.05

-- Scales every element window; also the parent that visibility rules fade.
local holder = CreateFrame("Frame", "SimpleUnitTextHUD", UIParent)
holder:SetAllPoints(UIParent)
holder:EnableMouse(false)
ElementFrames.holder = holder

local frames = {}
ElementFrames.frames = frames

local function CreatePlacementOutline(frame, labelText)
  local outline = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  outline:SetAllPoints(true)
  if outline.SetBackdrop then
    outline:SetBackdrop({
      bgFile = WHITE_TEXTURE,
      edgeFile = WHITE_TEXTURE,
      edgeSize = 1,
    })
  end
  outline:SetFrameLevel(frame:GetFrameLevel() + 20)

  outline.label = outline:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  outline.label:SetPoint("BOTTOMLEFT", outline, "TOPLEFT", 1, 2)
  Theme.ApplyTypography(outline.label, "caption")
  outline.label:SetWordWrap(false)
  outline.label:SetText(labelText)
  outline:Hide()
  return outline
end

local function SetOutlineColor(outline, color, strong)
  if outline.SetBackdropColor then
    if outline.arranging then
      local bg = Theme.GetColor(strong and "accentSoft" or "canvasAlt")
      outline:SetBackdropColor(bg[1], bg[2], bg[3], 0.96)
    else
      outline:SetBackdropColor(color[1], color[2], color[3], strong and 0.16 or 0.06)
    end
    outline:SetBackdropBorderColor(color[1], color[2], color[3], (strong or outline.arranging) and 1 or 0.55)
  end
  Theme.SetText(outline.label, outline.arranging and not strong and "text" or color)
end

for _, definition in ipairs(Layout.ELEMENTS) do
  local frame = CreateFrame("Frame", definition.frameName, holder)
  frame:SetClampedToScreen(false)
  frame:SetMovable(true)
  frame:EnableMouse(false)
  if frame.SetDontSavePosition then
    frame:SetDontSavePosition(true)
  end
  frame.elementKey = definition.key

  frame.bg = frame:CreateTexture(nil, "BACKGROUND")
  frame.bg:SetAllPoints(true)
  frame.bg:SetColorTexture(0, 0, 0, 0)

  frame.outline = CreatePlacementOutline(frame, definition.label)
  SetOutlineColor(frame.outline, OUTLINE_COLOR, false)

  if definition.kind == "secondary" then
    frame.label = frame:CreateFontString(nil, "OVERLAY")
    frame.value = frame:CreateFontString(nil, "OVERLAY")
  else
    frame.fs = frame:CreateFontString(nil, "OVERLAY")
  end
  frames[definition.key] = frame
end

--------------------------------------------------------------------------------
-- Geometry helpers
--------------------------------------------------------------------------------

-- Rect of a region expressed in the coordinate space of a frame whose
-- effective scale is refScale (so offsets can be used with SetPoint on it).
local function GetRect(region, refScale)
  if not (region and region.GetLeft) then
    return nil
  end
  local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
  if not (left and right and top and bottom) then
    return nil
  end
  local ratio = 1
  if refScale and refScale > 0 and region.GetEffectiveScale then
    ratio = (region:GetEffectiveScale() or refScale) / refScale
  end
  return { left = left * ratio, right = right * ratio, top = top * ratio, bottom = bottom * ratio }
end
ElementFrames.GetRect = GetRect

local function ResolveRelative(anchor, frame)
  local relativeTo = anchor and anchor.relativeTo or "UIParent"
  local target
  if Layout.IsElementKey(relativeTo) then
    target = frames[relativeTo]
  else
    target = ns.Anchors.Resolve(relativeTo, anchor and anchor.customRelativeTo)
  end
  if target == nil or target == frame then
    target = UIParent
  end
  return target
end
ElementFrames.ResolveRelative = ResolveRelative

local function GetFontSize(style, fallback)
  return math.max(6, tonumber(type(style) == "table" and style.size) or fallback or 12)
end

-- Window size for an element: explicit width/height for the secondary
-- window, otherwise derived from the font size and the chosen preset.
function ElementFrames.ComputeSize(profile, key)
  local definition = Layout.GetElement(key)
  local anchor = Layout.GetAnchor(profile, key) or {}
  if key == "secondary" then
    return math.max(20, tonumber(anchor.width) or 180), math.max(16, tonumber(anchor.height) or 78)
  end

  local section = profile[definition.styleSection] or {}
  local size = GetFontSize(section[definition.styleKey], 14)
  local height = math.floor(size + 0.5)
  local width = tonumber(anchor.width) or 0
  if key == "targetName" then
    width = math.max(40, tonumber(anchor.maxWidth) or 180)
  elseif width <= 0 then
    local chars = ns.Formats.EstimateChars(anchor.format)
    if key == "playerAbsorb" and anchor.showHealAbsorb then
      chars = chars * 2 + 1
    end
    width = math.ceil(size * 0.62 * chars) + 4
  end
  return width, height
end

local JUSTIFY_POINTS = { LEFT = "TOPLEFT", CENTER = "TOP", RIGHT = "TOPRIGHT" }

local function AnchorText(frame, key, anchor)
  if key == "secondary" then
    return
  end
  local fs = frame.fs
  local justify = JUSTIFY_POINTS[anchor.justify] and anchor.justify or "LEFT"
  fs:ClearAllPoints()
  fs:SetJustifyH(justify)
  if key == "targetName" then
    -- Fixed width so the FontString truncates long (possibly Secret) names
    -- itself; no Lua string handling of the name.
    fs:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    fs:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    if fs.SetWordWrap then
      fs:SetWordWrap(false)
    end
    if fs.SetMaxLines then
      fs:SetMaxLines(1)
    end
  else
    local point = JUSTIFY_POINTS[justify]
    fs:SetPoint(point, frame, point, 0, 0)
  end
end

--------------------------------------------------------------------------------
-- Settings-time layout
--------------------------------------------------------------------------------

local dragState
local editing = false

local function IsUnlocked()
  local profile = ns.DB:GetActiveProfile()
  return profile.hud.locked ~= true
end

local function OnEnter(frame)
  if not editing and IsUnlocked() then
    frame.outline:Show()
  end
end

local function OnLeave(frame)
  if not editing and not (dragState and dragState.frame == frame) then
    frame.outline:Hide()
  end
end

local OnDragStart, OnDragStop

-- options: { editing = bool (config window open and HUD unlocked) }.
-- shownByKey: which element windows the runtime currently shows.
function ElementFrames.ApplyLayout(profile, options, shownByKey)
  options = options or {}
  editing = options.editing == true
  local unlocked = editing or profile.hud.locked ~= true

  holder:SetScale(ns.Clamp(profile.hud.scale or 1, 0.5, 2))
  Layout.RepairCycles(profile)

  for _, definition in ipairs(Layout.ELEMENTS) do
    local key = definition.key
    local frame = frames[key]
    local anchor = Layout.GetAnchor(profile, key) or {}
    local width, height = ElementFrames.ComputeSize(profile, key)
    frame:SetSize(width, height)

    frame:ClearAllPoints()
    frame:SetPoint(
      Snap.IsValidPoint(anchor.point) and anchor.point or "CENTER",
      ResolveRelative(anchor, frame),
      Snap.IsValidPoint(anchor.relativePoint) and anchor.relativePoint or (Snap.IsValidPoint(anchor.point) and anchor.point or "CENTER"),
      tonumber(anchor.x) or 0,
      tonumber(anchor.y) or 0
    )
    AnchorText(frame, key, anchor)

    local shown = shownByKey == nil or shownByKey[key] == true
    local background = ns.Clamp(anchor.bgAlpha or 0, 0, 1)
    if editing and shown then
      background = math.max(background, 0.18)
    end
    frame.bg:SetColorTexture(0, 0, 0, background)
    local outline = frame.outline
    outline.arranging = options.arranging
    outline.label:SetText(options.arranging and width < 74 and shortLabels[key] or definition.label)
    outline.label:ClearAllPoints()
    if options.arranging then
      outline.label:SetPoint("CENTER")
      outline.label:SetWidth(math.max(1, width - 4))
    else
      outline.label:SetWidth(0)
      outline.label:SetPoint("BOTTOMLEFT", outline, "TOPLEFT", 1, 2)
    end
    SetOutlineColor(outline, OUTLINE_COLOR, false)
    frame.outline:SetShown(editing and shown)

    if unlocked and shown then
      frame:EnableMouse(true)
      frame:RegisterForDrag("LeftButton")
      frame:SetScript("OnDragStart", OnDragStart)
      frame:SetScript("OnDragStop", OnDragStop)
      frame:SetScript("OnEnter", OnEnter)
      frame:SetScript("OnLeave", OnLeave)
    else
      frame:RegisterForDrag()
      frame:SetScript("OnDragStart", nil)
      frame:SetScript("OnDragStop", nil)
      frame:SetScript("OnEnter", nil)
      frame:SetScript("OnLeave", nil)
      frame:EnableMouse(false)
    end
  end
end

--------------------------------------------------------------------------------
-- Dragging, snapping, grouping
--------------------------------------------------------------------------------

local function Notify()
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
  local window = ns.ui and ns.ui.ConfigWindow
  if window and window.IsOpen and window:IsOpen() and window.Refresh then
    window:Refresh()
  end
end

-- Snap targets: every visible element outside the moving element's subtree
-- (attaching to its own descendant would create a loop).
local function CollectCandidates(profile, movingKey, refScale)
  local anchors = Layout.GetAnchorMap(profile)
  local excluded = Snap.GetDescendants(anchors, movingKey)
  local candidates = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    local key = definition.key
    local frame = frames[key]
    if not excluded[key] and frame:IsShown() then
      local rect = GetRect(frame, refScale)
      if rect then
        candidates[#candidates + 1] = { key = key, rect = rect }
      end
    end
  end
  return candidates
end

local function ClearSnapHighlight()
  for _, frame in pairs(frames) do
    SetOutlineColor(frame.outline, OUTLINE_COLOR, false)
    if not editing and not (dragState and dragState.frame == frame) then
      frame.outline:Hide()
    end
  end
end

local function DragUpdate(frame, elapsed)
  local state = dragState
  if not state then
    frame:SetScript("OnUpdate", nil)
    return
  end
  state.elapsed = state.elapsed + (elapsed or 0)
  if state.elapsed < DRAG_POLL_INTERVAL then
    return
  end
  state.elapsed = 0

  local target
  if state.snap and not (IsShiftKeyDown and IsShiftKeyDown()) then
    local rect = GetRect(state.frame, state.refScale)
    local snap = rect and Snap.FindSnap(rect, state.candidates, state.distance)
    target = snap and frames[snap.key] or nil
  end
  if target ~= state.highlight then
    if state.highlight then
      SetOutlineColor(state.highlight.outline, OUTLINE_COLOR, false)
      if not editing then
        state.highlight.outline:Hide()
      end
    end
    if target then
      target.outline:Show()
      SetOutlineColor(target.outline, SNAP_COLOR, true)
    end
    state.highlight = target
  end
end

-- Re-anchors `frame` to the screen at its current position, so detaching an
-- attached element does not make it jump.
local function PinToScreen(frame)
  local refScale = frame:GetEffectiveScale()
  local rect = GetRect(frame, refScale)
  local screen = GetRect(UIParent, refScale)
  if not (rect and screen) then
    return
  end
  local x, y = Snap.AnchorOffset(rect, "CENTER", screen, "CENTER")
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

function OnDragStart(frame)
  if InCombatLockdown and InCombatLockdown() then
    return
  end
  local profile = ns.DB:GetActiveProfile()
  if profile.hud.locked == true and not editing then
    return
  end

  local anchors = Layout.GetAnchorMap(profile)
  local moveKey = frame.elementKey
  -- Ctrl-drag on any member moves the whole group from its root.
  if IsControlKeyDown and IsControlKeyDown() then
    moveKey = Snap.GetRoot(anchors, moveKey)
  end
  local mover = frames[moveKey]
  local attached = Snap.GetParent(anchors, moveKey) ~= nil
  if attached then
    PinToScreen(mover)
  end

  local refScale = mover:GetEffectiveScale()
  dragState = {
    key = moveKey,
    frame = mover,
    attached = attached,
    refScale = refScale,
    snap = profile.hud.snap ~= false,
    distance = tonumber(profile.hud.snapDistance) or Snap.DEFAULT_DISTANCE,
    candidates = CollectCandidates(profile, moveKey, refScale),
    elapsed = 0,
  }
  mover.outline:Show()
  mover:StartMoving()
  mover:SetScript("OnUpdate", DragUpdate)
end

-- Stores the dropped position of element `key`: attached to a snap target
-- when one is in range (and snapping is allowed), otherwise free. A free
-- group root keeps its anchor target (screen, Blizzard frame, custom frame);
-- a dragged member is detached onto the screen.
function ElementFrames.CommitDrop(key, noSnap, wasAttached)
  local profile = ns.DB:GetActiveProfile()
  local anchor = Layout.GetAnchor(profile, key)
  local frame = frames[key]
  if not (anchor and frame) then
    return false
  end
  local refScale = frame:GetEffectiveScale()
  local rect = GetRect(frame, refScale)
  if not rect then
    return false
  end

  if not noSnap and profile.hud.snap ~= false then
    local snap = Snap.FindSnap(rect, CollectCandidates(profile, key, refScale), profile.hud.snapDistance)
    if snap and not Snap.WouldCreateCycle(Layout.GetAnchorMap(profile), key, snap.key) then
      anchor.point = snap.point
      anchor.relativeTo = snap.key
      anchor.customRelativeTo = ""
      anchor.relativePoint = snap.relativePoint
      anchor.x = snap.x
      anchor.y = snap.y
      return true, snap.key
    end
  end

  if wasAttached or Layout.IsElementKey(anchor.relativeTo) then
    anchor.relativeTo = "UIParent"
    anchor.customRelativeTo = ""
    anchor.relativePoint = "CENTER"
  end
  if not Snap.IsValidPoint(anchor.point) then
    anchor.point = "CENTER"
  end
  if not Snap.IsValidPoint(anchor.relativePoint) then
    anchor.relativePoint = anchor.point
  end
  local targetRect = GetRect(ResolveRelative(anchor, frame), refScale)
  if targetRect then
    anchor.x, anchor.y = Snap.AnchorOffset(rect, anchor.point, targetRect, anchor.relativePoint)
  end
  return true, nil
end

function OnDragStop()
  local state = dragState
  if not state then
    return
  end
  state.frame:SetScript("OnUpdate", nil)
  state.frame:StopMovingOrSizing()
  if state.frame.SetUserPlaced then
    state.frame:SetUserPlaced(false)
  end
  dragState = nil
  ClearSnapHighlight()
  ElementFrames.CommitDrop(state.key, IsShiftKeyDown and IsShiftKeyDown(), state.attached)
  Notify()
end

-- Options "Detach": keep the element where it is, anchored to the screen.
function ElementFrames.Detach(key)
  local profile = ns.DB:GetActiveProfile()
  local anchor = Layout.GetAnchor(profile, key)
  local frame = frames[key]
  if not (anchor and Layout.IsElementKey(anchor.relativeTo)) then
    return false
  end
  local refScale = frame:GetEffectiveScale()
  local rect = GetRect(frame, refScale)
  local screen = GetRect(UIParent, refScale)
  anchor.relativeTo = "UIParent"
  anchor.customRelativeTo = ""
  anchor.relativePoint = "CENTER"
  if not Snap.IsValidPoint(anchor.point) then
    anchor.point = "CENTER"
  end
  if rect and screen then
    anchor.x, anchor.y = Snap.AnchorOffset(rect, anchor.point, screen, "CENTER")
  end
  return true
end

function ElementFrames.IsDragging()
  return dragState ~= nil
end
