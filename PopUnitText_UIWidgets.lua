local _, ns = ...

-- Shared options-window widget factories. Every control reads its value from a
-- getter and writes through a setter that targets the DB/profile layer; the
-- widgets never keep their own copy of a setting.

local Theme = ns.ui.Theme
local Layout = Theme.layout

local Widgets = {}
ns.ui.Widgets = Widgets

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8x8"

function Widgets.NotifyChanged()
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
  local window = ns.ui.ConfigWindow
  if window and window.Refresh then
    window:Refresh()
  end
end

function Widgets.ResolveEntries(entries)
  if type(entries) == "function" then
    entries = entries()
  end
  return type(entries) == "table" and entries or {}
end

function Widgets.GetEntryLabel(entries, key)
  for _, entry in ipairs(Widgets.ResolveEntries(entries)) do
    if entry.key == key then
      return entry.label
    end
  end
  return tostring(key or "")
end

local function Call(fn, ...)
  if type(fn) == "function" then
    return fn(...)
  end
  return fn
end

--------------------------------------------------------------------------------
-- Basic controls
--------------------------------------------------------------------------------

function Widgets.CreateLabel(parent, text, role, color)
  local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetJustifyH("LEFT")
  Theme.ApplyTypography(label, role or "control")
  Theme.SetText(label, color or "text")
  label:SetText(text or "")
  return label
end

function Widgets.CreateButton(parent, text, width, height, onClick, style)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(width or 120, height or Layout.controlHeight)
  button.Text = button:CreateFontString(nil, "OVERLAY")
  button.Text:SetPoint("CENTER")
  Theme.ApplyTypography(button.Text, "control")
  button.Text:SetJustifyH("CENTER")
  function button:SetText(value)
    self.Text:SetText(value or "")
  end
  function button:GetFontString()
    return self.Text
  end
  button:SetText(text)
  if onClick then
    button:SetScript("OnClick", onClick)
  end
  local styleKey = type(style) == "string" and style or (style == true and "primary" or "secondary")
  Theme.StyleButton(button, styleKey)
  return button
end

function Widgets.CreateInput(parent, width, height)
  local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  input:SetAutoFocus(false)
  input:SetSize(width or Layout.inputWidth, height or Layout.controlHeight)
  input:SetTextInsets(6, 6, 0, 0)
  Theme.ApplyTypography(input, "control")
  Theme.StyleEditBox(input)
  return input
end

function Widgets.AddTooltip(button, title)
  button:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title)
    GameTooltip:Show()
  end)
  button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function Widgets.CreateIconButton(parent, icon, title, size, onClick, danger)
  local button = Widgets.CreateButton(parent, "", size, size, onClick, danger and "ghostDanger" or "ghost")
  button.Icon = button:CreateTexture(nil, "ARTWORK")
  button.Icon:SetTexture(Theme.media .. icon)
  button.Icon:SetPoint("CENTER")
  button.Icon:SetSize(16, 16)
  button._sutIconColor = danger and "dangerBorder" or "textSecondary"
  Theme.ApplyButtonState(button, "normal")
  Widgets.AddTooltip(button, title)
  return button
end

function Widgets.CreateToggle(parent, onClick)
  local toggle = CreateFrame("CheckButton", nil, parent)
  toggle:SetSize(42, 28)
  if onClick then
    toggle:SetScript("OnClick", onClick)
  end
  Theme.StyleToggle(toggle)
  return toggle
end

-- entries: list (or function returning list) of { key, label }.
function Widgets.CreateDropdown(parent, width, entries, getter, setter)
  local dropdown = CreateFrame("Frame", nil, parent, "UIDropDownMenuTemplate")
  UIDropDownMenu_SetWidth(dropdown, width or Layout.dropdownWidth)
  dropdown.entries = entries
  dropdown.getter = getter
  dropdown.setter = setter

  UIDropDownMenu_Initialize(dropdown, function(_, level)
    local current = dropdown.getter and dropdown.getter() or nil
    for _, entry in ipairs(Widgets.ResolveEntries(dropdown.entries)) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = entry.label
      info.value = entry.key
      info.checked = entry.key == current
      info.func = function()
        if dropdown.setter then
          dropdown.setter(entry.key)
        end
        Widgets.NotifyChanged()
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  Theme.StyleDropdown(dropdown)

  function dropdown:refresh()
    local value = self.getter and self.getter() or nil
    UIDropDownMenu_SetSelectedValue(self, value)
    UIDropDownMenu_SetText(self, Widgets.GetEntryLabel(self.entries, value))
  end
  return dropdown
end

-- Compact slider with a round thumb.
function Widgets.CreateCompactSlider(parent, minimum, maximum, step)
  local slider = CreateFrame("Slider", nil, parent)
  slider:SetOrientation("HORIZONTAL")
  slider:SetMinMaxValues(minimum or 0, maximum or 100)
  slider:SetValueStep(step or 1)
  if slider.SetObeyStepOnDrag then
    slider:SetObeyStepOnDrag(true)
  end
  slider:SetSize(Layout.sliderWidth, 22)
  slider:EnableMouse(true)

  slider.track = slider:CreateTexture(nil, "BACKGROUND")
  slider.track:SetTexture(WHITE_TEXTURE)
  slider.track:SetPoint("LEFT")
  slider.track:SetPoint("RIGHT")
  slider.track:SetHeight(4)
  Theme.SetTexture(slider.track, "border")

  slider.fill = slider:CreateTexture(nil, "ARTWORK")
  slider.fill:SetTexture(WHITE_TEXTURE)
  slider.fill:SetPoint("LEFT", slider.track, "LEFT")
  slider.fill:SetHeight(4)
  Theme.SetTexture(slider.fill, "accent")

  slider.thumb = slider:CreateTexture(nil, "OVERLAY")
  slider.thumb:SetTexture(Theme.media .. "Knob")
  slider.thumb:SetSize(14, 14)
  Theme.SetTexture(slider.thumb, "toggleKnobOn")
  slider:SetThumbTexture(slider.thumb)

  slider:HookScript("OnValueChanged", function(self)
    self.fill:ClearAllPoints()
    self.fill:SetPoint("LEFT", self.track, "LEFT")
    self.fill:SetPoint("RIGHT", self.thumb, "CENTER")
  end)
  return slider
end

function Widgets.CreateColorSwatch(parent)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(28, 28)
  Theme.SetBackdrop(button, "control", "border")
  button.swatch = button:CreateTexture(nil, "ARTWORK")
  button.swatch:SetPoint("TOPLEFT", 4, -4)
  button.swatch:SetPoint("BOTTOMRIGHT", -4, 4)
  button.swatch:SetTexture(WHITE_TEXTURE)
  button:SetScript("OnEnter", function(self)
    Theme.SetBackdrop(self, "surfaceHover", "borderFocus")
  end)
  button:SetScript("OnLeave", function(self)
    Theme.SetBackdrop(self, "control", "border")
  end)
  function button:SetColor(color)
    color = color or {}
    self.swatch:SetVertexColor(color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
  end
  return button
end

function Widgets.CreateSectionHeader(parent, title)
  local header = CreateFrame("Frame", nil, parent)
  header:SetHeight(Layout.sectionHeaderHeight)
  header.title = Widgets.CreateLabel(header, string.upper(title or ""), "controlSmall", "navigation")
  header.title:SetPoint("LEFT", 4, 0)
  header.divider = Theme.CreateAccentLine(header, 1, "border")
  header.divider:SetPoint("BOTTOMLEFT", 0, 0)
  header.divider:SetPoint("BOTTOMRIGHT", 0, 0)
  return header
end

--------------------------------------------------------------------------------
-- Color picker (one shared wrapper; always exposes opacity)
--------------------------------------------------------------------------------

function Widgets.OpenColorPicker(initialColor, onChanged)
  local color = ns.CopyColor(initialColor)
  local frame = ColorPickerFrame
  if not frame then
    return
  end
  local picker = frame.Content and frame.Content.ColorPicker or nil

  local function GetCurrentPickerRGB()
    if type(frame.GetColorRGB) == "function" then
      return frame:GetColorRGB()
    end
    if picker and type(picker.GetColorRGB) == "function" then
      return picker:GetColorRGB()
    end
    return color.r, color.g, color.b
  end

  local function GetCurrentPickerAlpha()
    if type(frame.GetColorAlpha) == "function" then
      local alpha = frame:GetColorAlpha()
      if type(alpha) == "number" then
        return alpha
      end
    end
    if OpacitySliderFrame and type(OpacitySliderFrame.GetValue) == "function" then
      local opacity = OpacitySliderFrame:GetValue()
      if type(opacity) == "number" then
        return 1 - opacity
      end
    end
    return color.a == nil and 1 or color.a
  end

  local function ApplyPickerColor()
    local r, g, b = GetCurrentPickerRGB()
    onChanged(ns.MakeColor(r, g, b, GetCurrentPickerAlpha()))
  end

  if type(frame.SetupColorPickerAndShow) == "function" then
    frame:SetupColorPickerAndShow({
      r = color.r,
      g = color.g,
      b = color.b,
      opacity = color.a == nil and 1 or color.a,
      hasOpacity = true,
      swatchFunc = ApplyPickerColor,
      opacityFunc = ApplyPickerColor,
      cancelFunc = function(previous)
        if previous then
          onChanged(ns.MakeColor(
            previous.r or color.r,
            previous.g or color.g,
            previous.b or color.b,
            previous.opacity or previous.a or color.a
          ))
        end
      end,
    })
    return
  end

  frame.hasOpacity = true
  frame.opacity = 1 - (color.a == nil and 1 or color.a)
  frame.previousValues = { r = color.r, g = color.g, b = color.b, a = color.a }
  if picker and type(picker.SetColorRGB) == "function" then
    picker:SetColorRGB(color.r, color.g, color.b)
  elseif type(frame.SetColorRGB) == "function" then
    frame:SetColorRGB(color.r, color.g, color.b)
  end
  frame.func = ApplyPickerColor
  frame.opacityFunc = ApplyPickerColor
  frame.cancelFunc = function(previous)
    if previous then
      onChanged(ns.MakeColor(previous.r, previous.g, previous.b, previous.a or color.a))
    end
  end
  frame:Show()
end

--------------------------------------------------------------------------------
-- Vertical stacks: position children by their real heights.
--------------------------------------------------------------------------------

local function NotifyParentStack(frame)
  local parentStack = frame and frame._sutParentStack
  if parentStack and parentStack.Restack then
    parentStack:Restack()
  end
end

-- items: frames that may define .shownFn() and :Refresh().
function Widgets.CreateStack(parent, items, gap)
  local stack = CreateFrame("Frame", nil, parent)
  stack:SetHeight(1)
  stack.items = {}
  stack.gap = gap or Layout.sectionGap

  function stack:Add(item)
    item:SetParent(self)
    item._sutParentStack = self
    self.items[#self.items + 1] = item
    return item
  end

  function stack:Restack()
    local y = 0
    local visibleCount = 0
    for _, item in ipairs(self.items) do
      if item:IsShown() then
        if visibleCount > 0 then
          y = y + self.gap
        end
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        item:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -y)
        y = y + (item:GetHeight() or 0)
        visibleCount = visibleCount + 1
      end
    end
    local height = math.max(1, y)
    if math.abs((self:GetHeight() or 0) - height) > 0.5 then
      self:SetHeight(height)
      if self.onHeightChanged then
        self:onHeightChanged(height)
      end
      NotifyParentStack(self)
    end
  end

  function stack:Refresh()
    for _, item in ipairs(self.items) do
      local shown = item.shownFn == nil or item.shownFn() == true
      item:SetShown(shown)
      if shown and item.Refresh then
        item:Refresh()
      end
    end
    self:Restack()
  end

  for _, item in ipairs(items or {}) do
    stack:Add(item)
  end
  return stack
end

--------------------------------------------------------------------------------
-- Settings grid: PopAuras-style two-column cells, label left, control right.
--
-- Entry definition fields:
--   kind      toggle | dropdown | input | range | color | button | segment | info | actions
--   label     cell label
--   get/set   value accessors (DB/profile layer)
--   shown     optional function; hidden entries collapse out of the grid
--   full      span both columns
--   width     control width (dropdown / input / button)
--   entries   dropdown / segment entries (list or function)
--   min/max/step  range limits (slider only; the input accepts any value)
--   text, style, onClick  button entries; buttons = {...} for actions rows
--------------------------------------------------------------------------------

local builders = {}

local function CommitInput(entry)
  local input = entry.input
  local text = input:GetText()
  if entry.def.set and text ~= input._sutCommittedText then
    input._sutCommittedText = text
    entry.def.set(text)
    Widgets.NotifyChanged()
  end
end

local function SetupCommitInput(entry, input)
  entry.input = input
  input:SetScript("OnEnterPressed", function(self)
    CommitInput(entry)
    self:ClearFocus()
  end)
  -- Hooked (not set) so the themed focus border still resets on focus loss.
  input:HookScript("OnEditFocusLost", function()
    CommitInput(entry)
  end)
  input:SetScript("OnEscapePressed", function(self)
    self:SetText(self._sutCommittedText or "")
    self:ClearFocus()
  end)
end

local function RefreshInputText(input, value)
  if input:HasFocus() then
    return
  end
  local text = tostring(value == nil and "" or value)
  input:SetText(text)
  input._sutCommittedText = text
end

function builders.toggle(grid, entry)
  local toggle = Widgets.CreateToggle(grid, function(self)
    if entry.def.set then
      entry.def.set(self:GetChecked() == true)
    end
    Widgets.NotifyChanged()
  end)
  entry.control = toggle
  entry.controlWidth = 42
  entry.refresh = function()
    toggle:SetChecked(entry.def.get and entry.def.get() == true or false)
    Theme.UpdateToggle(toggle)
  end
end

function builders.dropdown(grid, entry)
  local width = entry.def.width or Layout.dropdownWidth
  local dropdown = Widgets.CreateDropdown(grid, width, entry.def.entries, entry.def.get, entry.def.set)
  entry.control = dropdown
  -- UIDropDownMenu frames carry ~16px of invisible padding on each side.
  entry.controlWidth = width + 34
  entry.rightInset = 2
  entry.refresh = function()
    dropdown:refresh()
  end
end

function builders.font(grid, entry)
  entry.control = Widgets.CreateFontPicker(grid, entry.def)
  entry.controlWidth = 220
  entry.refresh = function() entry.control:RefreshFont() end
end

function builders.input(grid, entry)
  local input = Widgets.CreateInput(grid, entry.def.width or Layout.inputWidth)
  SetupCommitInput(entry, input)
  entry.control = input
  entry.controlWidth = entry.def.width or Layout.inputWidth
  entry.refresh = function()
    if entry.def.get then
      RefreshInputText(input, entry.def.get())
    end
  end
end

local function FormatRangeValue(value, step)
  value = tonumber(value) or 0
  if (step or 1) >= 1 then
    return tostring(math.floor(value + 0.5))
  end
  local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
  return text
end

function builders.range(grid, entry)
  local def = entry.def
  local holder = CreateFrame("Frame", nil, grid)
  holder:SetSize(Layout.sliderWidth + 66, Layout.controlHeight)

  local input = Widgets.CreateInput(holder, 54)
  input:SetPoint("RIGHT")
  SetupCommitInput(entry, input)

  local slider = Widgets.CreateCompactSlider(holder, def.min or 0, def.max or 100, def.step or 1)
  slider:SetPoint("RIGHT", input, "LEFT", -12, 0)
  slider:SetScript("OnValueChanged", function(self, value, userInput)
    self.fill:ClearAllPoints()
    self.fill:SetPoint("LEFT", self.track, "LEFT")
    self.fill:SetPoint("RIGHT", self.thumb, "CENTER")
    if not userInput or self._sutRefreshing then
      return
    end
    local text = FormatRangeValue(value, def.step)
    input:SetText(text)
    input._sutCommittedText = text
    if def.set then
      def.set(text)
    end
    -- Repaint only the preview while dragging so controls keep focus.
    ns.ui.ConfigWindow.frame.editor.preview:Refresh()
    if ns.RefreshAddon then
      ns.RefreshAddon()
    end
  end)
  slider:SetScript("OnMouseUp", function()
    Widgets.NotifyChanged()
  end)

  entry.slider = slider
  entry.control = holder
  entry.controlWidth = Layout.sliderWidth + 66
  entry.refresh = function()
    local value = def.get and tonumber(def.get()) or def.min or 0
    slider._sutRefreshing = true
    slider:SetValue(ns.Clamp(value, def.min or 0, def.max or 100))
    slider._sutRefreshing = false
    RefreshInputText(input, FormatRangeValue(value, def.step))
  end
end

function builders.color(grid, entry)
  local swatch = Widgets.CreateColorSwatch(grid)
  swatch:SetScript("OnClick", function()
    Widgets.OpenColorPicker(entry.def.get and entry.def.get() or ns.MakeColor(1, 1, 1, 1), function(color)
      if entry.def.set then
        entry.def.set(ns.CopyColor(color))
      end
      Widgets.NotifyChanged()
    end)
  end)
  entry.control = swatch
  entry.controlWidth = 28
  entry.refresh = function()
    swatch:SetColor(entry.def.get and entry.def.get() or nil)
  end
end

function builders.button(grid, entry)
  local def = entry.def
  local button = Widgets.CreateButton(grid, Call(def.text) or def.label, def.width or 150, Layout.controlHeight, function()
    if def.onClick then
      def.onClick()
    end
  end, def.style or "secondary")
  entry.control = button
  entry.controlWidth = def.width or 150
  entry.refresh = function()
    if type(def.text) == "function" then
      button:SetText(def.text())
    end
  end
end

function builders.segment(grid, entry)
  local def = entry.def
  local holder = CreateFrame("Frame", nil, grid)
  local segmentWidth = def.width or 92
  local options = Widgets.ResolveEntries(def.entries)
  holder:SetSize(#options * segmentWidth + math.max(0, #options - 1) * 2, Layout.controlHeight)
  holder.buttons = {}
  for index, option in ipairs(options) do
    local key = option.key
    local button = Widgets.CreateButton(holder, option.label, segmentWidth, Layout.controlHeight, function()
      if def.set then
        def.set(key)
      end
      Widgets.NotifyChanged()
    end)
    button:SetPoint("LEFT", (index - 1) * (segmentWidth + 2), 0)
    button._sutKey = key
    holder.buttons[index] = button
  end
  entry.control = holder
  entry.controlWidth = holder:GetWidth()
  entry.refresh = function()
    local value = def.get and def.get() or nil
    for _, button in ipairs(holder.buttons) do
      Theme.StyleButton(button, button._sutKey == value and "primary" or "secondary")
    end
  end
end

function builders.info(grid, entry)
  local text = Widgets.CreateLabel(grid, "", "control", "textSecondary")
  text:SetJustifyH("RIGHT")
  entry.control = text
  entry.controlWidth = entry.def.width or 220
  text:SetWidth(entry.controlWidth)
  entry.refresh = function()
    text:SetText(Call(entry.def.text) or "")
  end
end

function builders.actions(grid, entry)
  local holder = CreateFrame("Frame", nil, grid)
  holder:SetHeight(Layout.controlHeight)
  holder.buttons = {}
  local x = 0
  for index, buttonDef in ipairs(entry.def.buttons or {}) do
    local width = buttonDef.width or 110
    local button = Widgets.CreateButton(holder, Call(buttonDef.text), width, Layout.controlHeight, function()
      if buttonDef.onClick then
        buttonDef.onClick()
      end
    end, buttonDef.style or "secondary")
    button:SetPoint("LEFT", x, 0)
    button._sutDef = buttonDef
    holder.buttons[index] = button
    x = x + width + 8
  end
  holder:SetWidth(math.max(1, x - 8))
  entry.control = holder
  entry.controlWidth = holder:GetWidth()
  entry.alignLeft = entry.def.label == nil
  entry.refresh = function()
    for _, button in ipairs(holder.buttons) do
      local buttonDef = button._sutDef
      if type(buttonDef.text) == "function" then
        button:SetText(buttonDef.text())
      end
      local enabled = buttonDef.enabled == nil or Call(buttonDef.enabled) == true
      button:SetEnabled(enabled)
      button:SetAlpha(enabled and 1 or 0.42)
    end
  end
end

local function PlaceEntry(entry, x, y, width)
  local cell = entry.cell
  cell:ClearAllPoints()
  cell:SetPoint("TOPLEFT", entry.grid, "TOPLEFT", x, -y)
  cell:SetSize(width, Layout.gridCellHeight)
  cell:Show()

  local inset = Layout.gridInset
  local control = entry.control
  -- Reserve space for two lines of label at the smallest window size.
  local available = width - inset * 3 - 94
  if entry.slider then
    entry.controlWidth = math.min(Layout.sliderWidth + 66, available)
    control:SetWidth(entry.controlWidth)
    entry.slider:SetWidth(entry.controlWidth - 66)
  elseif entry.def.kind == "dropdown" then
    local requested = entry.def.width or Layout.dropdownWidth
    local menuWidth = math.min(requested, available - 34)
    if entry.menuWidth ~= menuWidth then
      UIDropDownMenu_SetWidth(control, menuWidth)
      entry.menuWidth = menuWidth
    end
    entry.controlWidth = menuWidth + 34
  elseif entry.def.kind == "input" or entry.def.kind == "info" or entry.def.kind == "font" then
    entry.naturalWidth = entry.naturalWidth or entry.controlWidth
    entry.controlWidth = math.min(entry.naturalWidth, available)
    control:SetWidth(entry.controlWidth)
  end
  control:ClearAllPoints()
  if entry.alignLeft then
    control:SetPoint("LEFT", cell, "LEFT", inset, 0)
  else
    control:SetPoint("RIGHT", cell, "RIGHT", -(entry.rightInset or inset), 0)
  end
  control:Show()

  if entry.label then
    entry.label:ClearAllPoints()
    entry.label:SetPoint("LEFT", cell, "LEFT", inset, 0)
    entry.label:SetWidth(math.max(60, width - (entry.controlWidth or 0) - (inset * 3)))
    entry.label:Show()
  end
end

local function HideEntry(entry)
  entry.cell:Hide()
  entry.divider:Hide()
  entry.control:Hide()
  if entry.label then
    entry.label:Hide()
  end
end

function Widgets.CreateSettingsGrid(parent, title, definitions, options)
  options = options or {}
  local grid = CreateFrame("Frame", nil, parent)
  grid:SetHeight(1)
  grid.entries = {}
  grid.columns = options.columns
  grid.shownFn = options.shown

  if title then
    grid.header = Widgets.CreateSectionHeader(grid, title)
    grid.header:SetPoint("TOPLEFT")
    grid.header:SetPoint("TOPRIGHT")
  end

  if options.hint then
    grid.hint = Widgets.CreateLabel(grid, "", "bodySmall", "textMuted")
    grid.hint:SetJustifyV("TOP")
    grid.hintText = options.hint
  end

  function grid:AddEntry(def)
    local builder = builders[def.kind]
    if not builder then
      error("PopUnitText: unknown settings entry kind " .. tostring(def.kind))
    end
    local entry = { def = def, grid = self }
    entry.cell = self:CreateTexture(nil, "BACKGROUND", nil, -2)
    entry.cell:SetTexture(WHITE_TEXTURE)
    entry.divider = Theme.CreateAccentLine(self, Layout.gridCellHeight - 16, "border")
    entry.divider:SetPoint("LEFT", entry.cell, "LEFT")
    entry.divider:SetWidth(1)
    if def.label then
      entry.label = Widgets.CreateLabel(self, def.label, "control", "text")
      if entry.label.SetWordWrap then
        entry.label:SetWordWrap(true)
        entry.label:SetHeight(Layout.gridCellHeight - 4)
      end
    end
    builder(self, entry)
    entry.full = def.full == true or def.kind == "actions"
    self.entries[#self.entries + 1] = entry
    return entry
  end

  function grid:Layout()
    -- Prefer the width the page measured from the window size: anchored
    -- frames report 0 or a stale width until their rects are resolved.
    local width = self._sutLayoutWidth or self:GetWidth() or 0
    if width < 10 then
      return
    end
    local gap = Layout.gridCellGap
    local columns = self.columns or (width >= 1080 and 3 or 2)
    local top = self.header and Layout.gridHeaderHeight or 0
    -- Keep controls on the same column boundaries as conditional entries
    -- appear and disappear. Only actions and explicit full rows span the grid.
    local step = (width + gap) / columns
    local row, column = 0, 0
    for _, entry in ipairs(self.entries) do
      if entry.visible then
        if entry.full and column > 0 then
          row, column = row + 1, 0
        end
        local x = math.floor(column * step)
        local cellWidth = entry.full and width or math.floor((column + 1) * step) - gap - x
        Theme.SetTexture(entry.cell, row % 2 == 0 and "rowOdd" or "rowEven")
        entry.divider:SetShown(column > 0)
        PlaceEntry(entry, x, top + row * Layout.gridRowHeight, cellWidth)
        column = column + 1
        if entry.full or column == columns then
          row, column = row + 1, 0
        end
      else
        HideEntry(entry)
      end
    end
    if column > 0 then row = row + 1 end

    local height = top + row * Layout.gridRowHeight
    if self.hint then
      local hintText = Call(self.hintText) or ""
      self.hint:SetText(hintText)
      self.hint:SetShown(hintText ~= "")
      if hintText ~= "" then
        self.hint:ClearAllPoints()
        self.hint:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -(height + 4))
        self.hint:SetPoint("TOPRIGHT", self, "TOPRIGHT", -4, -(height + 4))
        self.hint:SetWidth(width - 8)
        height = height + math.max(14, self.hint:GetStringHeight() or 14) + 6
      end
    end

    height = math.max(1, height)
    if math.abs((self:GetHeight() or 0) - height) > 0.5 then
      self:SetHeight(height)
      NotifyParentStack(self)
    end
  end

  function grid:Refresh()
    for _, entry in ipairs(self.entries) do
      entry.visible = entry.def.shown == nil or entry.def.shown() == true
      if entry.visible and entry.refresh then
        entry.refresh()
      end
    end
    self:Layout()
  end

  for _, def in ipairs(definitions or {}) do
    grid:AddEntry(def)
  end
  grid:SetScript("OnSizeChanged", function(self)
    self:Layout()
  end)
  return grid
end

-- Pushes the page's content width down a stack/grid tree so two-column grids
-- lay out correctly before the client has resolved anchored sizes.
function Widgets.SetLayoutWidth(item, width)
  if not item then
    return
  end
  item._sutLayoutWidth = width
  for _, child in ipairs(item.items or {}) do
    Widgets.SetLayoutWidth(child, width)
  end
end

-- Re-runs grid layout and stacking for a tree (window resize).
function Widgets.RelayoutTree(item)
  if not item then
    return
  end
  for _, child in ipairs(item.items or {}) do
    Widgets.RelayoutTree(child)
  end
  if item.entries and item.Layout then
    item:Layout()
  end
  if item.Restack then
    item:Restack()
  end
end

--------------------------------------------------------------------------------
-- Bordered multi-line text area (import / export payloads).
--------------------------------------------------------------------------------

function Widgets.CreateTextArea(parent, height)
  local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  holder:SetHeight(height or 300)
  Theme.StyleSurface(holder, "control", "border")

  local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8)
  scroll:SetPoint("BOTTOMRIGHT", -30, 8)
  Theme.StyleScrollFrame(scroll)

  local editBox = CreateFrame("EditBox", nil, scroll)
  editBox:SetMultiLine(true)
  editBox:SetAutoFocus(false)
  editBox:SetPoint("TOPLEFT")
  editBox:SetWidth(400)
  editBox:SetHeight(height or 300)
  editBox:SetFontObject(ChatFontNormal)
  Theme.ApplyTypography(editBox, "mono")
  editBox:SetJustifyH("LEFT")
  editBox:SetTextInsets(6, 6, 6, 6)
  Theme.SetText(editBox, "text")
  editBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  editBox:SetScript("OnTextChanged", function(self)
    local lineCount = 1
    for _ in self:GetText():gmatch("\n") do
      lineCount = lineCount + 1
    end
    self:SetHeight(math.max((height or 300) - 20, lineCount * 16 + 32))
  end)
  scroll:SetScrollChild(editBox)

  holder:EnableMouse(true)
  holder:SetScript("OnMouseDown", function()
    editBox:SetFocus()
  end)
  holder:SetScript("OnSizeChanged", function(_, width)
    editBox:SetWidth(math.max(100, (tonumber(width) or 0) - 44))
  end)

  holder.editBox = editBox
  return holder, editBox
end

--------------------------------------------------------------------------------
-- Confirmation dialog for destructive actions.
--------------------------------------------------------------------------------

local function AddSpecialFrame(frameName)
  if not UISpecialFrames or not frameName then
    return
  end
  for _, existing in ipairs(UISpecialFrames) do
    if existing == frameName then
      return
    end
  end
  UISpecialFrames[#UISpecialFrames + 1] = frameName
end

local function GetConfirmationDialog()
  if Widgets.confirmation then
    return Widgets.confirmation
  end

  local overlay = CreateFrame("Frame", "SimpleUnitTextConfirmationOverlay", UIParent)
  overlay:SetAllPoints(UIParent)
  overlay:SetFrameStrata("FULLSCREEN_DIALOG")
  overlay:EnableMouse(true)
  overlay:Hide()

  overlay.dim = overlay:CreateTexture(nil, "BACKGROUND")
  overlay.dim:SetAllPoints()
  overlay.dim:SetTexture(WHITE_TEXTURE)
  overlay.dim:SetVertexColor(0, 0, 0, 0.45)

  local dialog = CreateFrame("Frame", nil, overlay, "BackdropTemplate")
  dialog:SetSize(440, 190)
  dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  Theme.StyleSurface(dialog, "canvasAlt", "borderStrong")

  dialog.accent = Theme.CreateAccentLine(dialog, 2, "accent")
  dialog.accent:SetPoint("TOPLEFT", 1, -1)
  dialog.accent:SetPoint("TOPRIGHT", -1, -1)

  dialog.title = Widgets.CreateLabel(dialog, "Confirm", "sectionTitle", "text")
  dialog.title:SetPoint("TOPLEFT", 20, -20)
  dialog.title:SetPoint("TOPRIGHT", -20, -20)
  dialog.title:SetJustifyH("CENTER")

  dialog.message = Widgets.CreateLabel(dialog, "", "body", "textSecondary")
  dialog.message:SetPoint("TOPLEFT", 24, -56)
  dialog.message:SetPoint("TOPRIGHT", -24, -56)
  dialog.message:SetHeight(64)
  dialog.message:SetJustifyH("CENTER")
  dialog.message:SetJustifyV("MIDDLE")

  dialog.cancelButton = Widgets.CreateButton(dialog, "Cancel", 128, 30, function()
    overlay:Hide()
  end)
  dialog.cancelButton:SetPoint("BOTTOMLEFT", 74, 20)

  dialog.acceptButton = Widgets.CreateButton(dialog, "Confirm", 128, 30, function()
    local onAccept = overlay.onAccept
    overlay.onAccept = nil
    overlay:Hide()
    if onAccept then
      onAccept()
    end
  end, "danger")
  dialog.acceptButton:SetPoint("BOTTOMRIGHT", -74, 20)

  overlay:SetScript("OnHide", function(self)
    self.onAccept = nil
  end)
  overlay.dialog = dialog
  AddSpecialFrame(overlay:GetName())
  Widgets.confirmation = overlay
  return overlay
end

function Widgets.ShowConfirmation(options)
  options = options or {}
  local overlay = GetConfirmationDialog()
  local dialog = overlay.dialog
  dialog.title:SetText(options.title or "Confirm")
  dialog.message:SetText(options.message or "Are you sure?")
  dialog.acceptButton:SetText(options.acceptText or "Confirm")
  dialog.cancelButton:SetText(options.cancelText or "Cancel")
  Theme.StyleButton(dialog.acceptButton, options.acceptStyle or "danger")
  overlay.onAccept = options.onAccept
  overlay:Show()
  overlay:Raise()
end
