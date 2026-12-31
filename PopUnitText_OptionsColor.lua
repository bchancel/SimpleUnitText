local _, ns = ...

-- Color editing for the options window: color-mode grid plus the color-curve
-- stop editor. Curves are stored as settings only (Linear / Percent points) and
-- are compiled into Blizzard color curves by the runtime.

local Theme = ns.ui.Theme
local Widgets = ns.ui.Widgets
local Layout = Theme.layout

local ColorOptions = {}
ns.ui.ColorOptions = ColorOptions

local MAX_STOPS = 5
local MIN_STOPS = 2
local PREVIEW_SEGMENTS = 48
local STOP_ROW_HEIGHT = 40
local EDITOR_PADDING = 14

local function FormatStopValue(value)
  value = tonumber(value) or 0
  local rounded = math.floor(value + 0.5)
  if math.abs(value - rounded) < 0.001 then
    return tostring(rounded)
  end
  local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
  return text
end

local function ColorToHex(color)
  local r = math.floor(((color and color.r) or 1) * 255 + 0.5)
  local g = math.floor(((color and color.g) or 1) * 255 + 0.5)
  local b = math.floor(((color and color.b) or 1) * 255 + 0.5)
  return string.format("#%02X%02X%02X", r, g, b)
end

local function SortPoints(points)
  table.sort(points, function(left, right)
    return (tonumber(left.value) or 0) < (tonumber(right.value) or 0)
  end)
end

-- getDefinition returns the saved curve table that should be edited in place.
function ColorOptions.CreateCurveEditor(parent, getDefinition)
  local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  box:SetHeight(200)
  Theme.StyleSurface(box, "control", "border")
  box.segments = {}
  box.markers = {}
  box.rows = {}

  local function StoreDefinition(definition)
    local target = getDefinition()
    target.curveType = "Linear"
    target.inputMode = "PERCENT"
    target.valueRangeMax = 100
    target.points = definition.points
  end

  local function GetDefinition()
    local definition = ns.Curves.NormalizeFixedDefinition(getDefinition())
    StoreDefinition(definition)
    return definition
  end

  box.title = Widgets.CreateLabel(box, "CURVE STOPS", "controlSmall", "groupAccent")
  box.title:SetPoint("TOPLEFT", EDITOR_PADDING, -12)

  box.addButton = Widgets.CreateButton(box, "+ Add Stop", 100, 24, function()
    local definition = GetDefinition()
    if #definition.points >= MAX_STOPS then
      return
    end
    local insertValue = 50
    local sourceColor = ns.MakeColor(1, 1, 1, 1)
    local largestGap = -1
    for index = 1, #definition.points - 1 do
      local left = definition.points[index]
      local right = definition.points[index + 1]
      local gap = (tonumber(right.value) or 100) - (tonumber(left.value) or 0)
      if gap > largestGap then
        largestGap = gap
        insertValue = ((tonumber(left.value) or 0) + (tonumber(right.value) or 100)) / 2
        sourceColor = ns.CopyColor(left.color)
      end
    end
    definition.points[#definition.points + 1] = { value = insertValue, color = sourceColor }
    SortPoints(definition.points)
    StoreDefinition(definition)
    Widgets.NotifyChanged()
  end, "primary")
  box.addButton:SetPoint("TOPRIGHT", -EDITOR_PADDING, -8)

  box.preview = CreateFrame("Frame", nil, box, "BackdropTemplate")
  box.preview:SetPoint("TOPLEFT", EDITOR_PADDING, -42)
  box.preview:SetPoint("TOPRIGHT", -EDITOR_PADDING, -42)
  box.preview:SetHeight(22)
  Theme.SetBackdrop(box.preview, "control", "border")

  for index = 1, PREVIEW_SEGMENTS do
    box.segments[index] = box.preview:CreateTexture(nil, "ARTWORK")
  end

  for index = 1, MAX_STOPS do
    local marker = CreateFrame("Frame", nil, box.preview, "BackdropTemplate")
    marker:SetSize(10, 28)
    marker:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    marker:SetBackdropBorderColor(0.95, 0.98, 1, 1)
    marker:SetFrameLevel(box.preview:GetFrameLevel() + 3)
    box.markers[index] = marker

    local row = CreateFrame("Frame", nil, box)
    row:SetHeight(STOP_ROW_HEIGHT)
    row.band = row:CreateTexture(nil, "BACKGROUND")
    row.band:SetAllPoints()
    row.band:SetTexture("Interface\\Buttons\\WHITE8x8")
    Theme.SetTexture(row.band, index % 2 == 0 and "rowEven" or "rowOdd")

    row.label = Widgets.CreateLabel(row, "Stop " .. index, "control", "textSecondary")
    row.label:SetPoint("LEFT", 12, 0)

    row.value = Widgets.CreateInput(row, 60, 24)
    row.value:SetPoint("LEFT", 96, 0)
    local function Commit(self)
      local text = self:GetText()
      if text == self._sutCommittedText then
        return
      end
      local definition = GetDefinition()
      local point = definition.points[index]
      if point then
        point.value = ns.Clamp(tonumber(text) or point.value or 0, 0, 100)
        SortPoints(definition.points)
        StoreDefinition(definition)
        self._sutCommittedText = text
        Widgets.NotifyChanged()
      end
    end
    row.value:SetScript("OnEnterPressed", function(self)
      Commit(self)
      self:ClearFocus()
    end)
    row.value:HookScript("OnEditFocusLost", Commit)
    row.value:SetScript("OnEscapePressed", function(self)
      self:SetText(self._sutCommittedText or "")
      self:ClearFocus()
    end)

    row.percent = Widgets.CreateLabel(row, "%", "control", "textMuted")
    row.percent:SetPoint("LEFT", row.value, "RIGHT", 6, 0)

    row.color = CreateFrame("Button", nil, row, "BackdropTemplate")
    row.color:SetSize(132, 26)
    row.color:SetPoint("LEFT", 196, 0)
    Theme.StyleSurface(row.color, "surface", "border")
    row.color.swatch = row.color:CreateTexture(nil, "ARTWORK")
    row.color.swatch:SetPoint("TOPLEFT", 4, -4)
    row.color.swatch:SetPoint("BOTTOMLEFT", 4, 4)
    row.color.swatch:SetWidth(20)
    row.color.hex = Widgets.CreateLabel(row.color, "", "mono", "textSecondary")
    row.color.hex:SetPoint("LEFT", row.color.swatch, "RIGHT", 10, 0)
    row.color:SetScript("OnEnter", function(self)
      Theme.SetBackdrop(self, "surfaceHover", "borderFocus")
    end)
    row.color:SetScript("OnLeave", function(self)
      Theme.SetBackdrop(self, "surface", "border")
    end)
    row.color:SetScript("OnClick", function()
      local point = GetDefinition().points[index]
      if not point then
        return
      end
      Widgets.OpenColorPicker(point.color, function(color)
        local definition = GetDefinition()
        local current = definition.points[index]
        if current then
          current.color = ns.CopyColor(color)
          StoreDefinition(definition)
        end
        Widgets.NotifyChanged()
      end)
    end)

    row.remove = Widgets.CreateButton(row, "x", 26, 24, function()
      local definition = GetDefinition()
      if #definition.points <= MIN_STOPS then
        return
      end
      table.remove(definition.points, index)
      StoreDefinition(definition)
      Widgets.NotifyChanged()
    end, "ghostDanger")
    row.remove:SetPoint("RIGHT", -10, 0)

    box.rows[index] = row
  end

  box.helpText = Widgets.CreateLabel(box, "Stops blend linearly from 0% to 100% of the resource.", "bodySmall", "textMuted")

  function box:LayoutPreview(definition)
    local width = self.preview:GetWidth() or 0
    if width < 10 then
      return
    end
    local segmentWidth = width / PREVIEW_SEGMENTS
    for index, texture in ipairs(self.segments) do
      texture:ClearAllPoints()
      texture:SetPoint("TOPLEFT", self.preview, "TOPLEFT", (index - 1) * segmentWidth, 0)
      texture:SetSize(segmentWidth + 0.5, 22)
      local ratio = (index - 1) / math.max(1, PREVIEW_SEGMENTS - 1)
      local color = ns.Curves.EvaluatePreview(definition, ratio)
      texture:SetColorTexture(color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    end
    for index, marker in ipairs(self.markers) do
      local point = definition.points[index]
      if point then
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", self.preview, "LEFT", ns.Clamp((tonumber(point.value) or 0) / 100, 0, 1) * width, 0)
        marker:SetBackdropColor(point.color.r or 1, point.color.g or 1, point.color.b or 1, 1)
        marker:Show()
      else
        marker:Hide()
      end
    end
  end

  function box:Refresh()
    local definition = GetDefinition()
    local count = #definition.points
    local visibleCount = math.min(MAX_STOPS, count)
    local rowsTop = 78

    for index, row in ipairs(self.rows) do
      local point = definition.points[index]
      if point then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self, "TOPLEFT", EDITOR_PADDING, -(rowsTop + (index - 1) * (STOP_ROW_HEIGHT + 2)))
        row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -EDITOR_PADDING, -(rowsTop + (index - 1) * (STOP_ROW_HEIGHT + 2)))
        row:Show()
        if not row.value:HasFocus() then
          local valueText = FormatStopValue(point.value)
          row.value:SetText(valueText)
          row.value._sutCommittedText = valueText
        end
        row.color.swatch:SetColorTexture(point.color.r or 1, point.color.g or 1, point.color.b or 1, 1)
        row.color.hex:SetText(ColorToHex(point.color))
        row.remove:SetShown(count > MIN_STOPS)
      else
        row:Hide()
      end
    end

    local canAdd = count < MAX_STOPS
    self.addButton:SetEnabled(canAdd)
    self.addButton:SetAlpha(canAdd and 1 or 0.42)

    local rowsBottom = rowsTop + visibleCount * (STOP_ROW_HEIGHT + 2)
    self.helpText:ClearAllPoints()
    self.helpText:SetPoint("TOPLEFT", self, "TOPLEFT", EDITOR_PADDING, -(rowsBottom + 10))
    self:LayoutPreview(definition)
    local height = rowsBottom + 38
    if math.abs((self:GetHeight() or 0) - height) > 0.5 then
      self:SetHeight(height)
    end
  end

  box.preview:SetScript("OnSizeChanged", function()
    box:LayoutPreview(GetDefinition())
  end)
  return box
end

-- Builds a "Color" section: mode dropdown, fixed color swatch and curve editor.
-- getSection() returns the table holding modeKey / colorKey / curveKey.
function ColorOptions.CreateColorSection(parent, title, modeEntries, getSection, modeKey, colorKey, curveKey)
  local function Mode()
    return getSection()[modeKey]
  end

  local grid = Widgets.CreateSettingsGrid(parent, title or "Color", {
    {
      kind = "dropdown",
      label = "Color Mode",
      entries = modeEntries,
      get = Mode,
      set = function(value)
        getSection()[modeKey] = value
      end,
    },
    {
      kind = "color",
      label = "Fixed Color",
      shown = function()
        return Mode() == "FIXED"
      end,
      get = function()
        return getSection()[colorKey]
      end,
      set = function(color)
        getSection()[colorKey] = ns.CopyColor(color)
      end,
    },
  })

  local curve = ColorOptions.CreateCurveEditor(parent, function()
    return getSection()[curveKey]
  end)
  curve.shownFn = function()
    return Mode() == "CURVE"
  end

  return Widgets.CreateStack(parent, { grid, curve }, 10)
end
