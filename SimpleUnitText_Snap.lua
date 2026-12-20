local _, ns = ...

-- Pure layout math for the per-element HUD windows: anchor offsets from
-- rectangles, edge snapping and the element anchor graph (groups, cycles).
-- No WoW API calls here so the logic can be tested without a client.
--
-- A rect is { left, right, top, bottom } in one shared coordinate space
-- (y grows upward, as in WoW). An anchor map is { [elementKey] = relativeTo };
-- a relativeTo that is itself a key of the map attaches to that element,
-- anything else (UIParent, PlayerFrame, CUSTOM, ...) makes the element a
-- group root.

ns.Snap = ns.Snap or {}
local Snap = ns.Snap

local POINT_FRACTIONS = {
  CENTER = { 0.5, 0.5 },
  TOP = { 0.5, 1 },
  BOTTOM = { 0.5, 0 },
  LEFT = { 0, 0.5 },
  RIGHT = { 1, 0.5 },
  TOPLEFT = { 0, 1 },
  TOPRIGHT = { 1, 1 },
  BOTTOMLEFT = { 0, 0 },
  BOTTOMRIGHT = { 1, 0 },
}

Snap.DEFAULT_DISTANCE = 10

function Snap.IsValidPoint(point)
  return POINT_FRACTIONS[point] ~= nil
end

function Snap.PointFraction(point)
  local fraction = POINT_FRACTIONS[point] or POINT_FRACTIONS.CENTER
  return fraction[1], fraction[2]
end

-- Position of a named point inside a width x height box, measured from the
-- box's bottom-left corner.
function Snap.PointInSize(point, width, height)
  local fx, fy = Snap.PointFraction(point)
  return fx * (width or 0), fy * (height or 0)
end

function Snap.PointInRect(rect, point)
  local fx, fy = Snap.PointFraction(point)
  return rect.left + fx * (rect.right - rect.left), rect.bottom + fy * (rect.top - rect.bottom)
end

function Snap.Round(value)
  return math.floor((tonumber(value) or 0) + 0.5)
end

-- SetPoint offsets that place `rect` with `point` on `targetRect`'s
-- `relativePoint`.
function Snap.AnchorOffset(rect, point, targetRect, relativePoint)
  local x, y = Snap.PointInRect(rect, point)
  local tx, ty = Snap.PointInRect(targetRect, relativePoint)
  return Snap.Round(x - tx), Snap.Round(y - ty)
end

function Snap.MakeRect(left, bottom, width, height)
  return { left = left, right = left + width, bottom = bottom, top = bottom + height }
end

--------------------------------------------------------------------------------
-- Snapping
--------------------------------------------------------------------------------

local function Abs(value)
  return value < 0 and -value or value
end

-- Side-by-side attach: align top, bottom or centre when close, otherwise
-- keep the vertical offset between the tops.
local function AlignVertical(moving, target, distance)
  if Abs(moving.top - target.top) <= distance then
    return "TOP", 0
  end
  if Abs(moving.bottom - target.bottom) <= distance then
    return "BOTTOM", 0
  end
  local movingCenter = (moving.top + moving.bottom) / 2
  local targetCenter = (target.top + target.bottom) / 2
  if Abs(movingCenter - targetCenter) <= distance then
    return "", 0
  end
  return "TOP", Snap.Round(moving.top - target.top)
end

-- Stacked attach: align left, right or centre when close, otherwise keep the
-- horizontal offset between the left edges.
local function AlignHorizontal(moving, target, distance)
  if Abs(moving.left - target.left) <= distance then
    return "LEFT", 0
  end
  if Abs(moving.right - target.right) <= distance then
    return "RIGHT", 0
  end
  local movingCenter = (moving.left + moving.right) / 2
  local targetCenter = (target.left + target.right) / 2
  if Abs(movingCenter - targetCenter) <= distance then
    return "", 0
  end
  return "LEFT", Snap.Round(moving.left - target.left)
end

local function SidePoint(vertical, side)
  -- vertical is "TOP", "BOTTOM" or ""; side is "LEFT" or "RIGHT".
  return vertical .. side
end

local function StackPoint(edge, horizontal)
  -- edge is "TOP" or "BOTTOM"; horizontal is "LEFT", "RIGHT" or "".
  return edge .. horizontal
end

-- Returns the best attachment for `moving` among `candidates`
-- ({ { key = ..., rect = ... }, ... }) or nil when nothing is within
-- `distance`. The result positions the moving rect flush against the target
-- edge: { key, point, relativePoint, x, y, distance }.
function Snap.FindSnap(moving, candidates, distance)
  distance = tonumber(distance) or Snap.DEFAULT_DISTANCE
  if not moving or distance <= 0 then
    return nil
  end

  local best
  local function Consider(key, gap, point, relativePoint, x, y)
    if gap <= distance and (best == nil or gap < best.distance) then
      best = { key = key, point = point, relativePoint = relativePoint, x = x, y = y, distance = gap }
    end
  end

  for _, candidate in ipairs(candidates or {}) do
    local target = candidate.rect
    if target then
      local verticalOverlap = moving.bottom <= target.top + distance and moving.top >= target.bottom - distance
      local horizontalOverlap = moving.left <= target.right + distance and moving.right >= target.left - distance

      if verticalOverlap then
        local vertical, y = AlignVertical(moving, target, distance)
        -- Moving element to the right of the target.
        Consider(candidate.key, Abs(moving.left - target.right), SidePoint(vertical, "LEFT"), SidePoint(vertical, "RIGHT"), 0, y)
        -- Moving element to the left of the target.
        Consider(candidate.key, Abs(moving.right - target.left), SidePoint(vertical, "RIGHT"), SidePoint(vertical, "LEFT"), 0, y)
      end

      if horizontalOverlap then
        local horizontal, x = AlignHorizontal(moving, target, distance)
        -- Moving element below the target.
        Consider(candidate.key, Abs(moving.top - target.bottom), StackPoint("TOP", horizontal), StackPoint("BOTTOM", horizontal), x, 0)
        -- Moving element above the target.
        Consider(candidate.key, Abs(moving.bottom - target.top), StackPoint("BOTTOM", horizontal), StackPoint("TOP", horizontal), x, 0)
      end
    end
  end

  return best
end

--------------------------------------------------------------------------------
-- Anchor graph
--------------------------------------------------------------------------------

local MAX_DEPTH = 64

function Snap.IsElement(anchors, key)
  return key ~= nil and anchors[key] ~= nil
end

-- The element `key` is attached to, or nil for a group root.
function Snap.GetParent(anchors, key)
  local relativeTo = anchors[key]
  if Snap.IsElement(anchors, relativeTo) then
    return relativeTo
  end
  return nil
end

-- True when attaching `key` to `relativeTo` would make the anchor graph
-- circular (including attaching an element to itself).
function Snap.WouldCreateCycle(anchors, key, relativeTo)
  local current = relativeTo
  local depth = 0
  while Snap.IsElement(anchors, current) and depth < MAX_DEPTH do
    if current == key then
      return true
    end
    current = anchors[current]
    depth = depth + 1
  end
  return depth >= MAX_DEPTH
end

function Snap.GetRoot(anchors, key)
  local current = key
  local seen = {}
  while true do
    local parent = Snap.GetParent(anchors, current)
    if parent == nil or seen[parent] then
      return current
    end
    seen[current] = true
    current = parent
  end
end

-- Set of keys attached (directly or indirectly) to `key`, including `key`.
function Snap.GetDescendants(anchors, key)
  local result = { [key] = true }
  local changed = true
  while changed do
    changed = false
    for child in pairs(anchors) do
      if not result[child] then
        local parent = Snap.GetParent(anchors, child)
        if parent and result[parent] then
          result[child] = true
          changed = true
        end
      end
    end
  end
  return result
end

-- Every element that shares `key`'s group root, as a sorted list.
function Snap.GetGroupMembers(anchors, key)
  local root = Snap.GetRoot(anchors, key)
  local members = {}
  for member in pairs(Snap.GetDescendants(anchors, root)) do
    members[#members + 1] = member
  end
  table.sort(members)
  return members, root
end

-- Finds elements whose anchors form a loop. Returns a sorted list with one
-- key per loop; detaching those keys makes the graph acyclic. The input is
-- not modified.
function Snap.FindCycleBreaks(anchors)
  local keys = {}
  for key in pairs(anchors) do
    keys[#keys + 1] = key
  end
  table.sort(keys)

  local working = {}
  for key, relativeTo in pairs(anchors) do
    working[key] = relativeTo
  end

  local breaks = {}
  for _, start in ipairs(keys) do
    local path = {}
    local current = start
    while Snap.IsElement(working, current) do
      if path[current] then
        -- `current` closes the loop; detach it.
        breaks[#breaks + 1] = current
        working[current] = "UIParent"
        break
      end
      path[current] = true
      current = working[current]
    end
  end
  table.sort(breaks)
  return breaks
end
