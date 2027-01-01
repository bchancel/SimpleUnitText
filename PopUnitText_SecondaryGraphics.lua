local _, ns = ...

-- Graphic styles for the secondary resource (orbs, blocks, ...).
--
-- Every point is its own StatusBar covering the range (i - 1)..i, and every
-- bar receives the same, possibly Secret, count. The client decides which
-- points are filled, so this file never compares or calculates with it.
-- "Full" works the same way: overlay bars covering (max - 1)..max only show
-- at the maximum. The flash animation simply keeps running on its overlay,
-- which is invisible until then.
--
-- The number of points must be public: the runtime passes a checked maximum.

local Graphics = {}
ns.SecondaryGraphics = Graphics

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\" .. ns.name .. "\\Media\\"
local MAX_SEGMENTS = 10
local GLOW_SCALE = 2 -- the shape fills the middle half of a Glow texture

Graphics.TEXT = "TEXT"
Graphics.STYLE_ENTRIES = {
  { key = "TEXT", label = "Text Only" },
  { key = "ORBS", label = "Orbs" },
  { key = "BLOCKS", label = "Blocks" },
  { key = "SLANTED", label = "Slanted Bars" },
  { key = "DIAMONDS", label = "Diamonds" },
  { key = "BAR", label = "Segmented Bar" },
  { key = "PIPS", label = "Number and Pips" },
  { key = "ARC", label = "Arc" },
}
Graphics.FILL_COLOR_ENTRIES = {
  { key = "COUNT", label = "All Points Together" },
  { key = "STEP", label = "Each Point Its Own" },
}

-- Old profiles used one selector for both decisions. Keep those defaults
-- until the user picks a source or behavior for this resource.
function Graphics.UsesBreakpoints(settings, colors)
  if colors.useBreakpoints ~= nil then return colors.useBreakpoints == true end
  return settings.fillColorMode == "COUNT" or settings.fillColorMode == "STEP"
end

function Graphics.PointBehavior(settings, colors)
  return colors.pointBehavior or (settings.fillColorMode == "STEP" and "STEP" or "COUNT")
end

Graphics.ROTATION_ENTRIES = {
  { key = 0, label = "None (Left to Right)" },
  { key = 90, label = "90 (Top to Bottom)" },
  { key = 180, label = "180 (Right to Left)" },
  { key = 270, label = "270 (Bottom to Top)" },
}

-- height: share of the Size setting; aspect: width / height; stretch: the
-- Width setting applies; nest: share of the width neighbours overlap, so
-- slanted edges sit parallel.
local STYLES = {
  ORBS = { shape = "Orb", height = 1, aspect = 1 },
  BLOCKS = { shape = "Block", height = 0.66, aspect = 1.9, stretch = true, border = true },
  SLANTED = { shape = "Slant", turnedArt = true, height = 1, aspect = 1.2, stretch = true, nest = 0.25 },
  DIAMONDS = { shape = "Diamond", height = 1.2, aspect = 1 },
  BAR = { shape = "Block", height = 0.6, aspect = 3.2, stretch = true, border = true, joined = true },
  PIPS = { shape = "Block", height = 0.26, aspect = 2.3, stretch = true, border = true, number = true },
  ARC = { shape = "Orb", height = 1, aspect = 1, arc = true },
}

function Graphics.GetStyle(settings)
  return type(settings) == "table" and STYLES[settings.style] or nil
end

--------------------------------------------------------------------------------
-- Pure layout and color math (settings and point counts only)
--------------------------------------------------------------------------------

local function Setting(settings, key, default, minValue, maxValue)
  return ns.Clamp(tonumber(settings[key]) or default, minValue, maxValue)
end

-- Turns a finished layout clockwise in quarter steps. Shapes stay upright;
-- the renderer picks the turned artwork where the shape is not symmetric.
local function Rotate(layout, rotation)
  layout.rotation = rotation
  layout.vertical = rotation == 90 or rotation == 270
  for _, point in ipairs(layout.points) do
    local x, y = point.x, point.y
    if rotation == 90 then
      point.x, point.y = y, -x
    elseif rotation == 180 then
      point.x, point.y = -x, -y
    elseif rotation == 270 then
      point.x, point.y = -y, x
    end
  end
  if layout.vertical then
    layout.width, layout.height = layout.height, layout.width
    layout.extentWidth, layout.extentHeight = layout.extentHeight, layout.extentWidth
  end
  return layout
end

local function GetRotation(settings)
  local rotation = tonumber(settings.rotation)
  return (rotation == 90 or rotation == 180 or rotation == 270) and rotation or 0
end

-- Returns { continuous, rotation, vertical, width, height, extentWidth, extentHeight,
-- points = { { x, y }, ... } } with offsets from the center.
function Graphics.ComputeLayout(settings, count, continuous)
  local style = Graphics.GetStyle(settings)
  local size = Setting(settings, "size", 24, 8, 80)
  local spacing = style.joined and 0 or Setting(settings, "spacing", 5, 0, 40)
  local stretch = style.stretch and Setting(settings, "width", 100, 30, 300) / 100 or 1
  local height = math.max(2, math.floor(size * style.height + 0.5))
  local width = math.max(2, math.floor(size * style.height * style.aspect * stretch + 0.5))
  local layout = { width = width, height = height, points = {}, continuous = continuous == true }

  if layout.continuous then
    -- Amounts and large counts: one bar as long as five points.
    layout.height = math.max(2, math.floor(size * (style.number and style.height or STYLES.BAR.height) + 0.5))
    layout.width = width * 5 + spacing * 4
    layout.points[1] = { x = 0, y = 0 }
    layout.extentWidth, layout.extentHeight = layout.width, layout.height
    return Rotate(layout, GetRotation(settings))
  end

  if style.arc then
    local radius = Setting(settings, "arcRadius", 130, 40, 400)
    local step = math.min((width + spacing) / radius, 2 * math.pi / count)
    local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
    for index = 1, count do
      local angle = (index - (count + 1) / 2) * step
      local x, y = radius * math.sin(angle), radius - radius * math.cos(angle)
      layout.points[index] = { x = x, y = y }
      minX, maxX = math.min(minX, x), math.max(maxX, x)
      minY, maxY = math.min(minY, y), math.max(maxY, y)
    end
    for _, point in ipairs(layout.points) do
      point.y = point.y - (minY + maxY) / 2
    end
    layout.extentWidth, layout.extentHeight = maxX - minX + width, maxY - minY + height
    return Rotate(layout, GetRotation(settings))
  end

  local step = width * (1 - (style.nest or 0)) + spacing
  for index = 1, count do
    layout.points[index] = { x = (index - (count + 1) / 2) * step, y = 0 }
  end
  layout.extentWidth, layout.extentHeight = step * (count - 1) + width, height
  return Rotate(layout, GetRotation(settings))
end

local function Mix(from, to, t)
  return ns.MakeColor(
    from.r + (to.r - from.r) * t,
    from.g + (to.g - from.g) * t,
    from.b + (to.b - from.b) * t,
    (from.a or 1) + ((to.a or 1) - (from.a or 1)) * t
  )
end

-- Color of one point when each point has its own color.
function Graphics.GetStepColor(settings, index, count)
  local t = count > 1 and (index - 1) / (count - 1) or 1
  if t <= 0.5 then
    return Mix(settings.lowColor, settings.midColor, t * 2)
  end
  return Mix(settings.midColor, settings.highColor, t * 2 - 1)
end

-- Percent curve for "all points together": low at one point, high at full.
function Graphics.BuildCountCurve(settings, maxValue)
  local first = 100 / math.max(1, maxValue)
  return ns.Curves.BuildColorCurve({
    points = {
      { value = first, color = settings.lowColor },
      { value = (first + 100) / 2, color = settings.midColor },
      { value = 100, color = settings.highColor },
    },
  })
end

--------------------------------------------------------------------------------
-- Frames
--------------------------------------------------------------------------------

-- The editor uses a separate renderer with synthetic values. Its bars,
-- animation and active layout never replace the ones on the HUD.
function Graphics.NewRenderer(renderer)
  renderer = renderer or {}
  local container, flashHolder, flashGroup, flashAnimation
  local segments = {}
  local active = nil -- the current Configure() result

  local function NewBar(parent, level)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetFrameLevel(level)
    bar:EnableMouse(false)
    bar:Hide()
    return bar
  end

  local function EnsureContainer(parent)
    if container then
      return
    end
    container = CreateFrame("Frame", nil, parent)
    container:SetFrameLevel(parent:GetFrameLevel() + 1)
    container:EnableMouse(false)
    flashHolder = CreateFrame("Frame", nil, container)
    flashHolder:SetAllPoints(container)
    flashHolder:EnableMouse(false)
    flashHolder:SetAlpha(0)
    flashGroup = flashHolder:CreateAnimationGroup()
    if flashGroup then
      flashGroup:SetLooping("BOUNCE")
      flashAnimation = flashGroup:CreateAnimation("Alpha")
      flashAnimation:SetFromAlpha(0)
      flashAnimation:SetToAlpha(0.85)
      flashAnimation:SetSmoothing("IN_OUT")
    end
  end

  local function EnsureSegment(index)
    local segment = segments[index]
    if segment then
      return segment
    end
    local level = container:GetFrameLevel()
    segment = CreateFrame("Frame", nil, container)
    segment:SetFrameLevel(level + 1)
    segment:EnableMouse(false)
    segment.empty = segment:CreateTexture(nil, "BACKGROUND")
    segment.empty:SetAllPoints(segment)
    segment.fill = NewBar(segment, level + 2)
    segment.fill:SetAllPoints(segment)
    segment.full = NewBar(segment, level + 3)
    segment.full:SetAllPoints(segment)

    segment.art = CreateFrame("Frame", nil, segment)
    segment.art:SetFrameLevel(level + 4)
    segment.art:SetAllPoints(segment)
    segment.art:EnableMouse(false)
    segment.frame = segment.art:CreateTexture(nil, "ARTWORK")
    segment.frame:SetAllPoints(segment.art)
    segment.edges = {}
    for edge = 1, 4 do
      local texture = segment.art:CreateTexture(nil, "ARTWORK")
      texture:SetTexture(WHITE_TEXTURE)
      texture:SetVertexColor(0.03, 0.03, 0.03, 1)
      segment.edges[edge] = texture
    end
    local top, bottom, left, right = segment.edges[1], segment.edges[2], segment.edges[3], segment.edges[4]
    top:SetPoint("BOTTOMLEFT", segment, "TOPLEFT", -1, -1)
    top:SetPoint("BOTTOMRIGHT", segment, "TOPRIGHT", 1, -1)
    top:SetHeight(2)
    bottom:SetPoint("TOPLEFT", segment, "BOTTOMLEFT", -1, 1)
    bottom:SetPoint("TOPRIGHT", segment, "BOTTOMRIGHT", 1, 1)
    bottom:SetHeight(2)
    left:SetPoint("TOPRIGHT", segment, "TOPLEFT", 1, 0)
    left:SetPoint("BOTTOMRIGHT", segment, "BOTTOMLEFT", 1, 0)
    left:SetWidth(2)
    right:SetPoint("TOPLEFT", segment, "TOPRIGHT", -1, 0)
    right:SetPoint("BOTTOMLEFT", segment, "BOTTOMRIGHT", -1, 0)
    right:SetWidth(2)

    segment.flash = NewBar(flashHolder, level + 5)
    segment.flash:SetPoint("CENTER", segment, "CENTER", 0, 0)
    segments[index] = segment
    return segment
  end

  local function SetBarColor(bar, color)
    bar:SetStatusBarColor(color.r, color.g, color.b, color.a == nil and 1 or color.a)
  end

  function renderer.Hide()
    active = nil
    if container then
      container:Hide()
      if flashGroup then
        flashGroup:Stop()
      end
    end
  end

  -- options: { max = public maximum, amount = bool (no meaningful maximum) }.
  -- Returns the layout, or nil when the style is text only.
  function renderer.Configure(parent, settings, options)
    local style = Graphics.GetStyle(settings)
    if not style then
      renderer.Hide()
      return nil
    end

    EnsureContainer(parent)
    local maxValue = math.max(1, math.floor(tonumber(options.max) or 5))
    local continuous = options.amount == true or maxValue > MAX_SEGMENTS
    local layout = Graphics.ComputeLayout(settings, maxValue, continuous)
    local shape = continuous and "Block" or style.shape
    local border = continuous or style.border == true
    local count = #layout.points
    local canFill = options.amount ~= true
    local recolor = canFill and settings.recolorFull == true
    local flash = canFill and settings.flashFull == true
    -- One bar has a single color, so per-point colors become count colors.
    local colors = options.colors or {}
    local defaults = options.fillDefaults or settings
    local separate = not continuous and Graphics.PointBehavior(defaults, colors) == "STEP"
    local fillColorMode = "BASE"
    local stepCurve
    if canFill and Graphics.UsesBreakpoints(defaults, colors) then
      fillColorMode = separate and "STEP" or "COUNT"
    elseif separate and colors.colorMode == "CURVE" and options.curve then
      fillColorMode = "STEP"
      stepCurve = options.curve
    end

    active = {
      layout = layout,
      max = maxValue,
      count = count,
      recolor = recolor,
      flash = flash,
      fillColorMode = fillColorMode,
      showNumber = style.number == true or settings.showNumber == true,
    }

    local suffix = layout.vertical and not continuous and style.turnedArt and "V.tga" or ".tga"
    local glowSuffix = layout.vertical and (style.turnedArt or shape == "Block") and "V.tga" or ".tga"
    local fillTexture = MEDIA .. shape .. "Fill" .. suffix
    -- Only the continuous bar is ever partly filled, so only it needs a direction.
    local orientation = continuous and layout.vertical and "VERTICAL" or "HORIZONTAL"
    local reverse = continuous and (layout.rotation == 90 or layout.rotation == 180)
    -- Joined points would show a seam where their halos overlap.
    local plainFlash = continuous or style.joined
    for index = 1, count do
      local segment = EnsureSegment(index)
      local point = layout.points[index]
      segment:SetSize(layout.width, layout.height)
      segment:ClearAllPoints()
      segment:SetPoint("CENTER", container, "CENTER", point.x, point.y)

      segment.empty:SetTexture(fillTexture)
      local empty = settings.emptyColor
      segment.empty:SetVertexColor(empty.r, empty.g, empty.b, empty.a)
      segment.frame:SetShown(not border)
      if not border then
        segment.frame:SetTexture(MEDIA .. shape .. "Frame" .. suffix)
      end
      for _, edge in ipairs(segment.edges) do
        edge:SetShown(border)
      end

      segment.fill:SetStatusBarTexture(fillTexture)
      segment.fill:SetOrientation(orientation)
      segment.fill:SetReverseFill(reverse)
      segment.fill:SetMinMaxValues(continuous and 0 or index - 1, continuous and maxValue or index)
      segment.fill:SetValue(0)
      segment.fill:Show()
      if fillColorMode == "STEP" then
        -- Only the static slot index is evaluated here, never live power.
        local color = stepCurve and stepCurve:Evaluate(index / count)
          or Graphics.GetStepColor(colors.breakpoints or defaults, index, count)
        SetBarColor(segment.fill, color)
      end

      segment.full:SetShown(recolor)
      if recolor then
        segment.full:SetStatusBarTexture(fillTexture)
        segment.full:SetMinMaxValues(maxValue - 1, maxValue)
        segment.full:SetValue(0)
        SetBarColor(segment.full, settings.fullColor)
      end

      segment.flash:SetShown(flash)
      if flash then
        local scale = plainFlash and 1 or GLOW_SCALE
        segment.flash:SetSize(layout.width * scale, layout.height * scale)
        segment.flash:SetStatusBarTexture(plainFlash and fillTexture or MEDIA .. shape .. "Glow" .. glowSuffix)
        local texture = segment.flash:GetStatusBarTexture()
        if texture then
          texture:SetBlendMode("ADD")
        end
        segment.flash:SetMinMaxValues(maxValue - 1, maxValue)
        segment.flash:SetValue(0)
        SetBarColor(segment.flash, settings.flashColor)
      end
      segment:Show()
    end
    for index = count + 1, #segments do
      segments[index]:Hide()
      segments[index].flash:Hide()
    end

    container:SetSize(layout.extentWidth, layout.extentHeight)
    container:Show()
    if flashGroup then
      flashGroup:Stop()
      if flash then
        flashAnimation:SetDuration(Setting(settings, "flashSpeed", 0.5, 0.1, 2))
        flashGroup:Play()
      end
    end
    return active
  end

  function renderer.SetOffset(parent, x, y)
    container:ClearAllPoints()
    container:SetPoint("CENTER", parent, "CENTER", x, y)
  end

  --------------------------------------------------------------------------------
  -- Render lane: arguments may be Secret and only go to widget setters.
  --------------------------------------------------------------------------------

  function renderer.SetValue(value)
    if not active then
      return
    end
    for index = 1, active.count do
      local segment = segments[index]
      segment.fill:SetValue(value)
      if active.recolor then
        segment.full:SetValue(value)
      end
      if active.flash then
        segment.flash:SetValue(value)
      end
    end
  end

  -- Amounts (Stagger) are measured against a value that is itself Secret.
  function renderer.SetAmount(value, maxValue)
    if active then
      segments[1].fill:SetMinMaxValues(0, maxValue)
      segments[1].fill:SetValue(value)
    end
  end

  function renderer.SetFillColor(r, g, b, a)
    if not active or active.fillColorMode == "STEP" then
      return
    end
    for index = 1, active.count do
      segments[index].fill:SetStatusBarColor(r, g, b, a)
    end
  end
  return renderer
end

Graphics.NewRenderer(Graphics)
