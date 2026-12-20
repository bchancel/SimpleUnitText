local _, ns = ...

local ConfigWindow = {}
ns.ui.ConfigWindow = ConfigWindow

local Theme = ns.ui.Theme

local fontEntries = {
  { key = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", label = "Standard" },
  { key = "Fonts\\FRIZQT__.TTF", label = "Friz Quadrata" },
  { key = "Fonts\\ARIALN.TTF", label = "Arial Narrow" },
  { key = "Fonts\\MORPHEUS.TTF", label = "Morpheus" },
  { key = "Fonts\\skurri.ttf", label = "Skurri" },
}

local flagEntries = {
  { key = "", label = "None" },
  { key = "OUTLINE", label = "Outline" },
  { key = "THICKOUTLINE", label = "Thick Outline" },
  { key = "MONOCHROME", label = "Monochrome" },
  { key = "OUTLINE,MONOCHROME", label = "Outline + Mono" },
  { key = "THICKOUTLINE,MONOCHROME", label = "Thick + Mono" },
}

local justifyEntries = {
  { key = "LEFT", label = "Left" },
  { key = "RIGHT", label = "Right" },
}

local scopeEntries = {
  { key = ns.PROFILE_SCOPE_GLOBAL, label = "Global" },
  { key = ns.PROFILE_SCOPE_CHARACTER, label = "Character" },
}

local playerHpColorEntries = {
  { key = "CLASS", label = "Class Color" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local targetHpColorEntries = {
  { key = "REACTION", label = "Reaction / Class" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local powerColorEntries = {
  { key = "POWER", label = "Power Color" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local secondaryColorEntries = {
  { key = "POWER", label = "Power Color" },
  { key = "FIXED", label = "Fixed Color" },
  { key = "CURVE", label = "Color Curve" },
}

local secondaryColorConfigEntries = {
  { key = "DEFAULT", label = "Default" },
  { key = "COMBO_POINTS", label = "Combo Points" },
  { key = "HOLY_POWER", label = "Holy Power" },
  { key = "CHI", label = "Chi" },
  { key = "SOUL_FRAGMENTS", label = "Soul Fragments" },
  { key = "SOUL_SHARDS", label = "Soul Shards" },
}

local playerPowerConfigEntries = {
  { key = "DEFAULT", label = "Default" },
  { key = "MANA", label = "Mana" },
  { key = "RAGE", label = "Rage" },
  { key = "ENERGY", label = "Energy" },
  { key = "FOCUS", label = "Focus" },
  { key = "RUNIC_POWER", label = "Runic Power" },
  { key = "LUNAR_POWER", label = "Astral Power" },
  { key = "MAELSTROM", label = "Maelstrom" },
  { key = "INSANITY", label = "Insanity" },
  { key = "FURY", label = "Fury" },
  { key = "PAIN", label = "Pain" },
}

local pageDefinitions = {
  { key = "general", label = "General", hint = "HUD visibility and layout.", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
  { key = "player", label = "Player", hint = "Player health and power.", icon = "Interface\\Icons\\INV_Misc_Head_Human_01" },
  { key = "target", label = "Target", hint = "Target health and power.", icon = "Interface\\Icons\\Ability_Hunter_SniperShot" },
  { key = "secondary", label = "Secondary", hint = "Secondary-resource display.", icon = "Interface\\Icons\\INV_Misc_Gem_Pearl_05" },
  { key = "profiles", label = "Profiles", hint = "Profile management.", icon = "Interface\\Icons\\INV_Misc_Book_09" },
  { key = "import_export", label = "Import / Export", hint = "Profile transfer.", icon = "Interface\\Icons\\INV_Misc_Note_06" },
}

local PAGE_SECTION_WIDTH = 724
local PAGE_CONTENT_WIDTH = 744
local SIDEBAR_WIDTH = 220
local SECTION_MENU_HEIGHT = 38
local CURVE_EDITOR_WIDTH = PAGE_SECTION_WIDTH - 24
local CURVE_PREVIEW_WIDTH = CURVE_EDITOR_WIDTH - 28
local IMPORT_BOX_WIDTH = PAGE_SECTION_WIDTH - 14
local IMPORT_EDIT_WIDTH = IMPORT_BOX_WIDTH - 50
local ALL_SPECS_KEY = "ALL"

local function GetEntryLabel(entries, key)
  for _, entry in ipairs(entries or {}) do
    if entry.key == key then
      return entry.label
    end
  end
  return tostring(key or "")
end

local function GetProfile()
  return ns.DB:GetActiveProfile()
end

local function GetPlayerSpecEntries()
  local entries = {
    { key = ALL_SPECS_KEY, label = "All Specs" },
  }

  local _, _, classID = UnitClass("player")
  if classID and GetNumSpecializationsForClassID and GetSpecializationInfoForClassID then
    local specCount = GetNumSpecializationsForClassID(classID) or 0
    for specIndex = 1, specCount do
      local specID, name = GetSpecializationInfoForClassID(classID, specIndex)
      if specID and name then
        entries[#entries + 1] = {
          key = tostring(specID),
          label = name,
        }
      end
    end
  else
    local currentSpecIndex = GetSpecialization and GetSpecialization()
    local specID, name = nil, nil
    if currentSpecIndex and GetSpecializationInfo then
      specID, name = GetSpecializationInfo(currentSpecIndex)
    end
    if specID and name then
      entries[#entries + 1] = {
        key = tostring(specID),
        label = name,
      }
    end
  end

  return entries
end

local function FormatCurveStopValue(value)
  value = tonumber(value) or 0
  local rounded = math.floor(value + 0.5)
  if math.abs(value - rounded) < 0.001 then
    return tostring(rounded)
  end

  local text = string.format("%.2f", value)
  text = text:gsub("0+$", ""):gsub("%.$", "")
  return text
end

local function GetSecondarySuggestedMaxValue(resourceMode)
  if resourceMode == "SOUL_FRAGMENTS" then
    local specIndex = GetSpecialization and GetSpecialization()
    local specID = specIndex and GetSpecializationInfo and GetSpecializationInfo(specIndex) or nil
    if specID == 1480 then
      local hasSoulGlutton = C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(1247534)
      return hasSoulGlutton and 35 or 50
    end
    return 6
  end

  local definitions = {
    COMBO_POINTS = 5,
    HOLY_POWER = 5,
    CHI = 6,
    SOUL_SHARDS = 5,
  }

  return definitions[resourceMode]
end

local function ColorToHex(color)
  local r = math.floor(((color and color.r) or 1) * 255 + 0.5)
  local g = math.floor(((color and color.g) or 1) * 255 + 0.5)
  local b = math.floor(((color and color.b) or 1) * 255 + 0.5)
  return string.format("#%02X%02X%02X", r, g, b)
end

local function ApplyAndRefresh()
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
  if ConfigWindow.Refresh then
    ConfigWindow:Refresh()
  end
end

local function CreateLabel(parent, text, template)
  template = template or "GameFontNormal"
  local label = parent:CreateFontString(nil, "OVERLAY", template)
  label:SetJustifyH("LEFT")
  label:SetText(text or "")
  if template:find("Disable", 1, true) then
    Theme.SetText(label, "textMuted")
  elseif template:find("Highlight", 1, true) then
    Theme.SetText(label, "textSecondary")
  else
    Theme.SetText(label, "text")
  end
  return label
end

local function CreateButton(parent, text, width, height, onClick, style)
  local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
  button:SetSize(width or 120, height or 22)
  button.Text = button:CreateFontString(nil, "OVERLAY")
  button.Text:SetPoint("CENTER")
  button.Text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
  button.Text:SetText(text or "")
  if onClick then
    button:SetScript("OnClick", onClick)
  end
  local styleKey = type(style) == "string" and style or (style == true and "primary" or "secondary")
  Theme.StyleButton(button, styleKey)
  return button
end

local function CreateInput(parent, width, height)
  local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  input:SetAutoFocus(false)
  input:SetSize(width or 80, height or 22)
  input:SetTextInsets(6, 6, 0, 0)
  input:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  Theme.StyleEditBox(input)
  return input
end

local function CreateToggle(parent, text, x, y, getter, setter)
  local toggle = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  toggle:SetSize(42, 22)
  toggle:SetPoint("TOPLEFT", x, y)
  if toggle.Text then
    toggle.Text:SetText("")
    toggle.Text:Hide()
  end

  toggle.label = CreateLabel(parent, text, "GameFontHighlight")
  toggle.label:SetPoint("LEFT", toggle, "RIGHT", 8, 0)
  Theme.SetText(toggle.label, "textSecondary")
  toggle.getter = getter
  toggle.setter = setter
  toggle:SetScript("OnClick", function(self)
    if self.setter then
      self.setter(self:GetChecked() == true)
      ApplyAndRefresh()
    end
  end)
  toggle:HookScript("OnShow", function(self)
    self.label:Show()
  end)
  toggle:HookScript("OnHide", function(self)
    self.label:Hide()
  end)
  toggle.refresh = function(self)
    self:SetChecked(self.getter and self.getter() == true or false)
    Theme.UpdateToggle(self)
  end
  Theme.StyleToggle(toggle)
  return toggle
end

local function SetToggleShown(toggle, shown)
  toggle:SetShown(shown)
  if toggle.label then
    toggle.label:SetShown(shown)
  end
end

local function CreateDropdown(parent, x, y, width, entries, getter, setter)
  local dropdown = CreateFrame("Frame", nil, parent, "UIDropDownMenuTemplate")
  dropdown:SetPoint("TOPLEFT", x, y)
  UIDropDownMenu_SetWidth(dropdown, width or 180)
  Theme.StyleDropdown(dropdown)
  dropdown.entries = entries
  dropdown.getter = getter
  dropdown.setter = setter

  UIDropDownMenu_Initialize(dropdown, function(self, level)
    for _, entry in ipairs(dropdown.entries or {}) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = entry.label
      info.value = entry.key
      info.func = function()
        if dropdown.setter then
          dropdown.setter(entry.key)
        end
        ApplyAndRefresh()
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)

  dropdown.refresh = function(self)
    local value = self.getter and self.getter() or nil
    UIDropDownMenu_SetSelectedValue(self, value)
    UIDropDownMenu_SetText(self, GetEntryLabel(self.entries, value))
  end
  return dropdown
end

local function CreateLabeledInput(parent, labelText, x, y, width, getter, setter)
  local label = CreateLabel(parent, labelText, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", x, y)

  local input = CreateInput(parent, width or 72, 22)
  input:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
  input.getter = getter
  input.setter = setter
  input.commit = function(self)
    local text = self:GetText()
    if self.setter and text ~= self._sutCommittedText then
      self.setter(text)
      self._sutCommittedText = text
      ApplyAndRefresh()
    end
  end
  input:SetScript("OnEnterPressed", function(self)
    self:commit()
    self:ClearFocus()
  end)
  input:SetScript("OnEditFocusLost", function(self)
    if self.commitOnFocusLost ~= false then
      self:commit()
    end
  end)
  input.refresh = function(self)
    local value = self.getter and self.getter() or ""
    local text = tostring(value or "")
    self:SetText(text)
    self._sutCommittedText = text
  end

  return {
    label = label,
    input = input,
    SetShown = function(self, shown)
      label:SetShown(shown)
      input:SetShown(shown)
    end,
    refresh = function(self)
      input:refresh()
    end,
  }
end

local function CreateLabeledDropdown(parent, labelText, x, y, width, entries, getter, setter)
  local label = CreateLabel(parent, labelText, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", x, y)

  local dropdown = CreateDropdown(parent, x - 16, y - 18, width or 180, entries, getter, setter)
  return {
    label = label,
    dropdown = dropdown,
    SetShown = function(self, shown)
      label:SetShown(shown)
      dropdown:SetShown(shown)
    end,
    refresh = function(self)
      dropdown:refresh()
    end,
  }
end

local function OpenColorPicker(initialColor, onChanged)
  local color = ns.CopyColor(initialColor)
  local frame = ColorPickerFrame
  local picker = frame and frame.Content and frame.Content.ColorPicker or nil

  if not frame then
    return
  end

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

  local function SetCurrentPickerRGB(r, g, b)
    if picker and type(picker.SetColorRGB) == "function" then
      picker:SetColorRGB(r, g, b)
      return true
    end

    if type(frame.SetColorRGB) == "function" then
      frame:SetColorRGB(r, g, b)
      return true
    end

    return false
  end

  if type(frame.SetupColorPickerAndShow) == "function" then
    local function ApplyPickerColor()
      local r, g, b = GetCurrentPickerRGB()
      onChanged(ns.MakeColor(r, g, b, GetCurrentPickerAlpha()))
    end
    local info = {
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
    }
    frame:SetupColorPickerAndShow(info)
    return
  end

  frame.hasOpacity = true
  frame.opacity = 1 - (color.a == nil and 1 or color.a)
  frame.previousValues = { r = color.r, g = color.g, b = color.b, a = color.a }
  SetCurrentPickerRGB(color.r, color.g, color.b)
  local function ApplyLegacyPickerColor()
    local r, g, b = GetCurrentPickerRGB()
    onChanged(ns.MakeColor(r, g, b, GetCurrentPickerAlpha()))
  end
  frame.func = ApplyLegacyPickerColor
  frame.opacityFunc = ApplyLegacyPickerColor
  frame.cancelFunc = function(previous)
    if previous then
      onChanged(ns.MakeColor(previous.r, previous.g, previous.b, previous.a or color.a))
    end
  end
  frame:Show()
end

local function CreateColorControl(parent, labelText, x, y, getter, setter)
  local label = CreateLabel(parent, labelText, "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", x, y)

  local swatch = CreateFrame("Button", nil, parent, "BackdropTemplate")
  swatch:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
  swatch:SetSize(24, 24)
  swatch:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Buttons\\WHITE8x8",
    edgeSize = 1,
  })
  Theme.SetBackdrop(swatch, "control", "border")
  swatch.texture = swatch:CreateTexture(nil, "BACKGROUND")
  swatch.texture:SetAllPoints(true)

  local button = CreateButton(parent, "Pick", 64, 22, function()
    OpenColorPicker(getter and getter() or ns.MakeColor(1, 1, 1, 1), function(newColor)
      if setter then
        setter(newColor)
      end
      ApplyAndRefresh()
    end)
  end)
  button:SetPoint("LEFT", swatch, "RIGHT", 10, 0)
  swatch:SetScript("OnClick", function()
    button:Click()
  end)

  return {
    label = label,
    swatch = swatch,
    button = button,
    SetShown = function(self, shown)
      label:SetShown(shown)
      swatch:SetShown(shown)
      button:SetShown(shown)
    end,
    refresh = function(self)
      local color = getter and getter() or ns.MakeColor(1, 1, 1, 1)
      swatch.texture:SetColorTexture(color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    end,
  }
end

local function CreateSectionBox(parent, title, x, y, width, height)
  local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  box:SetPoint("TOPLEFT", x, y)
  box:SetSize(width, height)
  Theme.StyleSurface(box, "surface", "border")

  box.header = CreateFrame("Frame", nil, box, "BackdropTemplate")
  box.header:SetPoint("TOPLEFT", 1, -1)
  box.header:SetPoint("TOPRIGHT", -1, -1)
  box.header:SetHeight(28)
  Theme.StyleSurface(box.header, "surfaceRaised", "border")

  box.title = CreateLabel(box.header, title, "GameFontNormal")
  box.title:SetPoint("LEFT", 10, 0)
  return box
end

local function MakeFlatSection(box, title)
  if not box or box._sutFlatSection then
    return box
  end

  box._sutFlatSection = true
  box.header:Hide()
  Theme.StyleSurface(box, "transparent", "transparent")

  box.flatTitle = CreateLabel(box, string.upper(title or ""), "GameFontNormal")
  box.flatTitle:SetPoint("TOPLEFT", 2, -4)
  Theme.SetText(box.flatTitle, "navigation")

  box.flatDivider = Theme.CreateAccentLine(box, 1, "border")
  box.flatDivider:SetPoint("BOTTOMLEFT", 0, 0)
  box.flatDivider:SetPoint("BOTTOMRIGHT", 0, 0)
  return box
end

local function RefreshControls(controls)
  for _, control in ipairs(controls or {}) do
    if control and control.refresh then
      control:refresh()
    end
  end
end

local function SetTopLeft(frame, x, y)
  if not frame then
    return
  end
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", x, y)
end

local function CreateSectionStack(parent, sections, gap)
  local stack = CreateFrame("Frame", nil, parent)
  stack:SetSize(PAGE_SECTION_WIDTH, 1)
  stack.sections = sections or {}
  stack.gap = gap or 18

  for _, section in ipairs(stack.sections) do
    section:SetParent(stack)
  end

  function stack:Layout()
    local y = 0
    for _, section in ipairs(self.sections) do
      section:Show()
      SetTopLeft(section, 0, y)
      y = y - section:GetHeight() - self.gap
    end
    self:SetHeight(math.max(1, math.abs(y) - self.gap))
  end

  stack:Layout()
  return stack
end

local function CreateTextStyleEditor(parent, title, x, y, getStyle)
  local editor = CreateFrame("Frame", nil, parent)
  editor:SetPoint("TOPLEFT", x, y)
  editor:SetSize(PAGE_SECTION_WIDTH, 104)

  editor.textBox = MakeFlatSection(CreateSectionBox(editor, title, 0, 0, PAGE_SECTION_WIDTH, 104), title)
  editor.textBox.controls = {}

  editor.textBox.font = CreateLabeledDropdown(
    editor.textBox,
    "Font",
    12,
    -36,
    190,
    fontEntries,
    function()
      return getStyle().fontFile
    end,
    function(value)
      getStyle().fontFile = value
    end
  )
  editor.textBox.controls[#editor.textBox.controls + 1] = editor.textBox.font

  editor.textBox.size = CreateLabeledInput(
    editor.textBox,
    "Size",
    230,
    -36,
    64,
    function()
      return getStyle().size
    end,
    function(text)
      getStyle().size = math.max(6, tonumber(text) or getStyle().size or 12)
    end
  )
  editor.textBox.controls[#editor.textBox.controls + 1] = editor.textBox.size

  editor.textBox.flags = CreateLabeledDropdown(
    editor.textBox,
    "Flags",
    330,
    -36,
    160,
    flagEntries,
    function()
      return getStyle().flags
    end,
    function(value)
      getStyle().flags = value
    end
  )
  editor.textBox.controls[#editor.textBox.controls + 1] = editor.textBox.flags

  editor.refresh = function(self)
    RefreshControls(self.textBox.controls)
    self:SetHeight(self.textBox:GetHeight())
  end

  editor:refresh()
  return editor
end

local function CreateCurveEditor(parent, title, x, y, getDefinition)
  local rowHeight = 48
  local box = MakeFlatSection(CreateSectionBox(parent, title, x, y, CURVE_EDITOR_WIDTH, 336), title)
  box.previewSegments = {}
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

  box.addButton = CreateButton(box, "+ Add Stop", 100, 24, function()
    local definition = GetDefinition()
    if #definition.points >= 5 then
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
    local newPoint = {
      value = insertValue,
      color = sourceColor,
    }
    definition.points[#definition.points + 1] = newPoint
    table.sort(definition.points, function(left, right)
      return (tonumber(left.value) or 0) < (tonumber(right.value) or 0)
    end)
    StoreDefinition(definition)
    ApplyAndRefresh()
  end)

  box.preview = CreateFrame("Frame", nil, box, "BackdropTemplate")
  box.preview:SetPoint("TOPLEFT", 14, -36)
  box.preview:SetSize(CURVE_PREVIEW_WIDTH, 24)
  box.preview:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Buttons\\WHITE8x8",
    edgeSize = 1,
  })
  Theme.SetBackdrop(box.preview, "control", "border")

  local segmentCount = 48
  local segmentWidth = CURVE_PREVIEW_WIDTH / segmentCount
  for index = 1, segmentCount do
    local tex = box.preview:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", box.preview, "TOPLEFT", (index - 1) * segmentWidth, 0)
    tex:SetSize(segmentWidth + 0.5, 24)
    box.previewSegments[index] = tex
  end

  for index = 1, 5 do
    local marker = CreateFrame("Frame", nil, box.preview, "BackdropTemplate")
    marker:SetSize(10, 26)
    marker:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8x8",
      edgeFile = "Interface\\Buttons\\WHITE8x8",
      edgeSize = 2,
    })
    marker:SetBackdropBorderColor(0.95, 0.98, 1, 1)
    marker:SetFrameLevel(box.preview:GetFrameLevel() + 3)
    box.markers[index] = marker

    local row = CreateFrame("Frame", nil, box, "BackdropTemplate")
    row:SetPoint("TOPLEFT", 14, -76 - ((index - 1) * rowHeight))
    row:SetSize(CURVE_PREVIEW_WIDTH, rowHeight)
    Theme.StyleSurface(row, "control", "border")

    row.drag = CreateLabel(row, "::", "GameFontHighlight")
    row.drag:SetPoint("LEFT", 12, 0)
    Theme.SetText(row.drag, "textMuted")

    row.swatch = row:CreateTexture(nil, "ARTWORK")
    row.swatch:SetSize(20, 20)
    row.swatch:SetPoint("LEFT", 38, 0)

    row.label = CreateLabel(row, "Stop " .. index, "GameFontNormalSmall")
    row.label:SetPoint("LEFT", 68, 0)

    row.value = CreateInput(row, 70, 24)
    row.value:SetPoint("LEFT", 190, 0)
    row.value.commit = function(self)
      local definition = GetDefinition()
      local point = definition.points[index]
      local text = self:GetText()
      if point and text ~= self._sutCommittedText then
        point.value = ns.Clamp(tonumber(text) or point.value or 0, 0, 100)
        table.sort(definition.points, function(left, right)
          return (tonumber(left.value) or 0) < (tonumber(right.value) or 0)
        end)
        StoreDefinition(definition)
        self._sutCommittedText = text
        ApplyAndRefresh()
      end
    end
    row.value:SetScript("OnEnterPressed", function(self)
      self:commit()
      self:ClearFocus()
    end)
    row.value:SetScript("OnEditFocusLost", function(self)
      self:commit()
    end)

    row.valueHint = CreateLabel(row, "%", "GameFontHighlightSmall")
    row.valueHint:SetPoint("LEFT", row.value, "RIGHT", 8, 0)

    row.color = CreateFrame("Button", nil, row, "BackdropTemplate")
    row.color:SetSize(142, 26)
    row.color:SetPoint("LEFT", 330, 0)
    Theme.StyleSurface(row.color, "surface", "border")
    row.color.swatch = row.color:CreateTexture(nil, "ARTWORK")
    row.color.swatch:SetPoint("TOPLEFT", 4, -4)
    row.color.swatch:SetPoint("BOTTOMLEFT", 4, 4)
    row.color.swatch:SetWidth(20)
    row.color.hex = CreateLabel(row.color, "", "GameFontHighlightSmall")
    row.color.hex:SetPoint("LEFT", row.color.swatch, "RIGHT", 10, 0)
    row.color:SetScript("OnEnter", function(self)
      Theme.SetBackdrop(self, "surfaceHover", "borderFocus")
    end)
    row.color:SetScript("OnLeave", function(self)
      Theme.SetBackdrop(self, "surface", "border")
    end)
    row.color:SetScript("OnClick", function()
      local definition = GetDefinition()
      local point = definition.points[index]
      if not point then
        return
      end
      OpenColorPicker(point.color, function(color)
        local currentDefinition = GetDefinition()
        local currentPoint = currentDefinition.points[index]
        if currentPoint then
          currentPoint.color = ns.CopyColor(color)
          StoreDefinition(currentDefinition)
        end
        ApplyAndRefresh()
      end)
    end)

    row.remove = CreateButton(row, "X", 22, 22, function()
      local definition = GetDefinition()
      if #definition.points <= 2 then
        return
      end
      table.remove(definition.points, index)
      StoreDefinition(definition)
      ApplyAndRefresh()
    end)
    row.remove:SetPoint("RIGHT", -12, 0)
    Theme.StyleButton(row.remove, "danger")

    box.rows[index] = row
  end

  box.helpText = CreateLabel(box, "Stops blend linearly between each point.", "GameFontHighlightSmall")
  box.helpText:SetWidth(CURVE_PREVIEW_WIDTH)
  box.helpText:SetJustifyH("LEFT")

  box.refresh = function(self)
    local definition = GetDefinition()
    local visibleCount = math.min(5, #definition.points)

    for index, texture in ipairs(self.previewSegments) do
      local ratio = (index - 1) / math.max(1, (#self.previewSegments - 1))
      local color = ns.Curves.EvaluatePreview(definition, ratio)
      texture:SetColorTexture(color.r or 1, color.g or 1, color.b or 1, color.a == nil and 1 or color.a)
    end

    for index, row in ipairs(self.rows) do
      local point = definition.points[index]
      if point then
        row:Show()
        local valueText = FormatCurveStopValue(point.value)
        row.value:SetText(valueText)
        row.value._sutCommittedText = valueText
        row.swatch:SetColorTexture(point.color.r or 1, point.color.g or 1, point.color.b or 1, 1)
        row.color.swatch:SetColorTexture(point.color.r or 1, point.color.g or 1, point.color.b or 1, 1)
        row.color.hex:SetText(ColorToHex(point.color))
        row.remove:SetShown(#definition.points > 2)
        local marker = self.markers[index]
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", self.preview, "LEFT", ns.Clamp((tonumber(point.value) or 0) / 100, 0, 1) * CURVE_PREVIEW_WIDTH, 0)
        marker:SetBackdropColor(point.color.r or 1, point.color.g or 1, point.color.b or 1, 1)
        marker:Show()
      else
        row:Hide()
        self.markers[index]:Hide()
      end
    end

    self.addButton:SetEnabled(#definition.points < 5)
    self.addButton:SetAlpha(#definition.points < 5 and 1 or 0.45)
    self.addButton:ClearAllPoints()
    self.addButton:SetPoint("TOPLEFT", 14, -(82 + (visibleCount * rowHeight)))
    self.helpText:ClearAllPoints()
    self.helpText:SetPoint("TOPLEFT", self.addButton, "BOTTOMLEFT", 0, -10)
    self:SetHeight(82 + (visibleCount * rowHeight) + 64)
  end

  box:refresh()
  return box
end

local function CreateColorSection(parent, title, x, y, modeEntries, getSection, modeKey, colorKey, curveKey)
  local box = MakeFlatSection(CreateSectionBox(parent, title, x, y, PAGE_SECTION_WIDTH, 344), title)
  box.controls = {}
  box.compactHeight = 104

  box.mode = CreateLabeledDropdown(
    box,
    "Color Mode",
    12,
    -36,
    180,
    modeEntries,
    function()
      return getSection()[modeKey]
    end,
    function(value)
      getSection()[modeKey] = value
    end
  )
  box.controls[#box.controls + 1] = box.mode

  box.fixedColor = CreateColorControl(
    box,
    "Fixed Color",
    240,
    -36,
    function()
      return getSection()[colorKey]
    end,
    function(color)
      getSection()[colorKey] = ns.CopyColor(color)
    end
  )
  box.controls[#box.controls + 1] = box.fixedColor

  box.curveEditor = CreateCurveEditor(
    box,
    "Curve Stops",
    12,
    -92,
    function()
      return getSection()[curveKey]
    end
  )
  box.curveHeight = 104 + box.curveEditor:GetHeight() + 20

  box.refresh = function(self)
    RefreshControls(self.controls)
    local mode = getSection()[modeKey]
    local showFixed = mode == "FIXED"
    local showCurve = mode == "CURVE"

    if self.fixedColor.SetShown then
      self.fixedColor:SetShown(showFixed)
    end

    if showCurve then
      self.curveEditor:Show()
      self.curveEditor:refresh()
      self.curveHeight = 104 + self.curveEditor:GetHeight() + 20
      self:SetHeight(self.curveHeight)
    else
      self.curveEditor:Hide()
      self:SetHeight(self.compactHeight)
    end
  end

  return box
end

local function CreatePageContainer(parent)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetAllPoints()

  frame.sectionMenu = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  frame.sectionMenu:SetPoint("TOPLEFT", 0, 0)
  frame.sectionMenu:SetPoint("TOPRIGHT", -28, 0)
  frame.sectionMenu:SetHeight(SECTION_MENU_HEIGHT)
  Theme.StyleSurface(frame.sectionMenu, "transparent", "transparent")
  frame.sectionMenu:Hide()

  local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", -40, 0)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local current = self:GetVerticalScroll() or 0
    local maximum = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(maximum, current - (delta * 42))))
  end)
  Theme.StyleScrollFrame(scroll)

  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(PAGE_CONTENT_WIDTH, 1000)
  scroll:SetScrollChild(content)

  frame.scroll = scroll
  frame.content = content
  frame.fixedHeaderHeight = 0
  frame.sectionEntries = nil
  frame.sectionButtons = {}

  function frame:LayoutChrome()
    local headerHeight = self.fixedHeaderHeight or 0
    if self.fixedHeader then
      self.fixedHeader:ClearAllPoints()
      self.fixedHeader:SetPoint("TOPLEFT", 0, 0)
      self.fixedHeader:SetPoint("TOPRIGHT", -28, 0)
      self.fixedHeader:SetHeight(headerHeight)
    end

    self.sectionMenu:ClearAllPoints()
    self.sectionMenu:SetPoint("TOPLEFT", 0, -headerHeight)
    self.sectionMenu:SetPoint("TOPRIGHT", -28, -headerHeight)

    self.scroll:ClearAllPoints()
    if self.sectionEntries then
      self.sectionMenu:Show()
      self.scroll:SetPoint("TOPLEFT", 0, -(headerHeight + SECTION_MENU_HEIGHT))
    else
      self.sectionMenu:Hide()
      self.scroll:SetPoint("TOPLEFT", 0, -headerHeight)
    end
    self.scroll:SetPoint("BOTTOMRIGHT", -40, 0)
  end

  function frame:SetFixedHeader(header, height)
    self.fixedHeader = header
    self.fixedHeaderHeight = math.max(0, tonumber(height) or 0)
    header:SetParent(self)
    self:LayoutChrome()
  end

  function frame:LayoutSectionButtons()
    if not self.sectionEntries then
      return
    end
    local width = math.max(1, self.sectionMenu:GetWidth() or PAGE_CONTENT_WIDTH)
    local tabWidth = math.max(88, math.floor(width / math.max(1, #self.sectionEntries)))
    local previous
    for _, entry in ipairs(self.sectionEntries) do
      local button = self.sectionButtons[entry.key]
      button:ClearAllPoints()
      button:SetSize(tabWidth, SECTION_MENU_HEIGHT)
      if previous then
        button:SetPoint("TOPLEFT", previous, "TOPRIGHT")
      else
        button:SetPoint("TOPLEFT")
      end
      previous = button
    end
  end

  function frame:RefreshSectionLayout()
    if not self.sectionEntries then
      return
    end
    local activeSection
    for _, entry in ipairs(self.sectionEntries) do
      local active = entry.key == self.activeSectionKey
      entry.section:SetShown(active)
      Theme.StyleTab(self.sectionButtons[entry.key], active)
      if active then
        activeSection = entry.section
        SetTopLeft(activeSection, 10, -10)
      end
    end
    local visibleHeight = self.scroll:GetHeight() or 1
    local sectionHeight = activeSection and activeSection:GetHeight() or 1
    self.content:SetHeight(math.max(visibleHeight, sectionHeight + 30))
    self:LayoutSectionButtons()
  end

  function frame:SetActiveSection(key)
    if not self.sectionEntries then
      return
    end
    local selected = nil
    for _, entry in ipairs(self.sectionEntries) do
      if entry.key == key then
        selected = entry.key
        break
      end
    end
    self.activeSectionKey = selected or self.sectionEntries[1].key
    self.scroll:SetVerticalScroll(0)
    self:RefreshSectionLayout()
    if self.refresh then
      self:refresh()
    end
  end

  function frame:SetSections(entries, defaultKey)
    self.sectionEntries = entries
    self.sectionButtons = {}
    for _, entry in ipairs(entries or {}) do
      if entry.hideHeader ~= false and entry.section.header then
        entry.section.header:Hide()
        Theme.StyleSurface(entry.section, "transparent", "transparent")
      end
      local sectionKey = entry.key
      local button = CreateButton(self.sectionMenu, entry.label, 100, SECTION_MENU_HEIGHT, function()
        self:SetActiveSection(sectionKey)
      end, "tab")
      Theme.StyleTab(button, false)
      self.sectionButtons[entry.key] = button
    end
    self.activeSectionKey = defaultKey or (entries[1] and entries[1].key)
    self:LayoutChrome()
    self:RefreshSectionLayout()
  end

  frame.sectionMenu:SetScript("OnSizeChanged", function()
    frame:LayoutSectionButtons()
  end)
  frame:SetScript("OnSizeChanged", function(_, width)
    content:SetWidth(math.max(PAGE_CONTENT_WIDTH, (tonumber(width) or frame:GetWidth() or 0) - 40))
    frame:RefreshSectionLayout()
  end)
  frame:LayoutChrome()
  return frame
end

local function GetAddonVersion()
  local getter = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  if type(getter) ~= "function" then
    return nil
  end
  local ok, version = pcall(getter, ns.name, "Version")
  if not ok or type(version) ~= "string" or version == "" then
    return nil
  end
  return version
end

function ConfigWindow:Create()
  if self.frame then
    return self.frame
  end

  local frame = CreateFrame("Frame", "SimpleUnitTextConfigWindow", UIParent, "BackdropTemplate")
  local windowState = ns.DB:GetConfigWindowState()
  frame:SetSize(
    math.max(1040, tonumber(windowState.width) or 1100),
    math.max(620, tonumber(windowState.height) or 700)
  )
  if frame.SetResizeBounds then
    frame:SetResizeBounds(1040, 620, 1700, 1050)
  end
  Theme.StyleSurface(frame, "canvas", "borderStrong")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetClampedToScreen(false)
  frame:SetScript("OnDragStart", function(selfFrame)
    if InCombatLockdown and InCombatLockdown() then
      return
    end
    selfFrame:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(selfFrame)
    selfFrame:StopMovingOrSizing()
    ns.Anchors.SaveToScreenCenter(selfFrame, windowState)
  end)
  ns.Anchors.Apply(frame, windowState)
  windowState.width = math.floor(frame:GetWidth() + 0.5)
  windowState.height = math.floor(frame:GetHeight() + 0.5)
  frame:SetScript("OnHide", function(selfFrame)
    selfFrame:StopMovingOrSizing()
    if ns.RefreshAddon then
      ns.RefreshAddon()
    end
  end)
  frame:Hide()

  frame.sidebar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  frame.sidebar:SetPoint("TOPLEFT", 1, -1)
  frame.sidebar:SetPoint("BOTTOMLEFT", 1, 1)
  frame.sidebar:SetWidth(SIDEBAR_WIDTH)
  Theme.StyleSurface(frame.sidebar, "canvasAlt", "border")

  frame.brandMark = CreateFrame("Frame", nil, frame.sidebar, "BackdropTemplate")
  frame.brandMark:SetSize(44, 38)
  frame.brandMark:SetPoint("TOPLEFT", 18, -18)
  Theme.StyleSurface(frame.brandMark, "accentSoft", "accent")
  frame.brandLetters = CreateLabel(frame.brandMark, "/SUT", "GameFontNormal")
  frame.brandLetters:SetPoint("CENTER", 0, 1)
  frame.brandLetters:SetJustifyH("CENTER")
  Theme.SetText(frame.brandLetters, "accentBright")

  frame.brandText = CreateLabel(frame.sidebar, "SimpleUnitText", "GameFontNormalLarge")
  frame.brandText:SetPoint("LEFT", frame.brandMark, "RIGHT", 10, 1)
  Theme.SetText(frame.brandText, "accentBright")

  frame.sidebarDivider = Theme.CreateAccentLine(frame.sidebar, 2, "accent")
  frame.sidebarDivider:SetPoint("TOPLEFT", 16, -72)
  frame.sidebarDivider:SetPoint("TOPRIGHT", -16, -72)

  frame.content = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  frame.content:SetPoint("TOPLEFT", frame.sidebar, "TOPRIGHT")
  frame.content:SetPoint("BOTTOMRIGHT", -1, 1)
  Theme.StyleSurface(frame.content, "canvas", "border")

  frame.pageTitle = CreateLabel(frame.content, "General", "GameFontNormalLarge")
  frame.pageTitle:SetPoint("TOPLEFT", 24, -18)
  Theme.SetText(frame.pageTitle, "text")

  frame.pageHint = CreateLabel(frame.content, pageDefinitions[1].hint, "GameFontHighlightSmall")
  frame.pageHint:SetPoint("TOPLEFT", frame.pageTitle, "BOTTOMLEFT", 0, -7)
  Theme.SetText(frame.pageHint, "textMuted")

  frame.closeButton = CreateButton(frame.content, "x", 28, 28, function()
    frame:Hide()
  end, "ghost")
  frame.closeButton:SetPoint("TOPRIGHT", -14, -14)

  frame.lockToggle = CreateFrame("CheckButton", nil, frame.content, "UICheckButtonTemplate")
  frame.lockToggle:SetSize(42, 22)
  frame.lockToggle:SetPoint("RIGHT", frame.closeButton, "LEFT", -22, 0)
  if frame.lockToggle.Text then
    frame.lockToggle.Text:SetText("")
    frame.lockToggle.Text:Hide()
  end
  frame.lockToggle:SetScript("OnClick", function(selfToggle)
    local locked = selfToggle:GetChecked() == true
    local profile = GetProfile()
    profile.mainFrame.locked = locked
    profile.secondary.locked = locked
    ApplyAndRefresh()
  end)
  Theme.StyleToggle(frame.lockToggle)

  frame.lockLabel = CreateLabel(frame.content, "Lock HUD", "GameFontHighlight")
  frame.lockLabel:SetPoint("RIGHT", frame.lockToggle, "LEFT", -8, 0)
  Theme.SetText(frame.lockLabel, "textSecondary")

  frame.editorDivider = Theme.CreateAccentLine(frame.content, 1, "borderStrong")
  frame.editorDivider:SetPoint("TOPLEFT", 0, -82)
  frame.editorDivider:SetPoint("TOPRIGHT", 0, -82)

  frame.pageHost = CreateFrame("Frame", nil, frame.content)
  frame.pageHost:SetPoint("TOPLEFT", 18, -90)
  frame.pageHost:SetPoint("BOTTOMRIGHT", -14, 14)

  self.frame = frame
  self.pages = {}
  self.pageButtons = {}

  for index, pageDefinition in ipairs(pageDefinitions) do
    local button = CreateButton(frame.sidebar, pageDefinition.label, SIDEBAR_WIDTH - 36, 36, function()
      ConfigWindow:ShowPage(pageDefinition.key)
    end, "navigation")
    button:SetPoint("TOPLEFT", 18, -90 - ((index - 1) * 42))
    button.Text:ClearAllPoints()
    button.Text:SetPoint("LEFT", 46, 0)
    button.Text:SetJustifyH("LEFT")

    button.Icon = button:CreateTexture(nil, "ARTWORK")
    button.Icon:SetSize(18, 18)
    button.Icon:SetPoint("LEFT", 18, 0)
    button.Icon:SetTexture(pageDefinition.icon)
    button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.Icon:SetDesaturated(true)
    Theme.StyleNavigationButton(button, false)
    self.pageButtons[pageDefinition.key] = button
  end

  frame.sidebarFooterLine = Theme.CreateAccentLine(frame.sidebar, 1, "border")
  frame.sidebarFooterLine:SetPoint("BOTTOMLEFT", 16, 44)
  frame.sidebarFooterLine:SetPoint("BOTTOMRIGHT", -16, 44)

  frame.sidebarVersion = CreateLabel(frame.sidebar, "", "GameFontHighlightSmall")
  frame.sidebarVersion:SetPoint("BOTTOMRIGHT", -18, 17)
  local version = GetAddonVersion()
  frame.sidebarVersion:SetText(version and ("v" .. version) or "")
  Theme.SetText(frame.sidebarVersion, "textSecondary")

  frame.resizeHandle = CreateButton(frame, "//", 24, 24, nil, "ghost")
  frame.resizeHandle:SetPoint("BOTTOMRIGHT", -2, 2)
  frame.resizeHandle:SetScript("OnMouseDown", function(_, mouseButton)
    if mouseButton == "LeftButton" and not (InCombatLockdown and InCombatLockdown()) then
      frame:StartSizing("BOTTOMRIGHT")
    end
  end)
  frame.resizeHandle:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    windowState.width = math.floor(frame:GetWidth() + 0.5)
    windowState.height = math.floor(frame:GetHeight() + 0.5)
    ns.Anchors.SaveToScreenCenter(frame, windowState)
  end)

  self:CreateGeneralPage()
  self:CreatePlayerPage()
  self:CreateTargetPage()
  self:CreateSecondaryPage()
  self:CreateProfilesPage()
  self:CreateImportExportPage()

  self:ShowPage(ns.DB:GetCharacterRoot().ui.selectedPage or "general")
  return frame
end

function ConfigWindow:ShowPage(pageKey)
  self:Create()

  self.activePageKey = pageKey or self.activePageKey or "general"
  ns.DB:GetCharacterRoot().ui.selectedPage = self.activePageKey

  for key, page in pairs(self.pages) do
    page:SetShown(key == self.activePageKey)
  end

  for key, button in pairs(self.pageButtons) do
    local active = key == self.activePageKey
    Theme.StyleNavigationButton(button, active)
  end

  self.frame.pageTitle:SetText(GetEntryLabel(pageDefinitions, self.activePageKey))
  for _, pageDefinition in ipairs(pageDefinitions) do
    if pageDefinition.key == self.activePageKey then
      self.frame.pageHint:SetText(pageDefinition.hint or "")
      break
    end
  end
  self:Refresh()
end

function ConfigWindow:Refresh()
  if not self.frame then
    return
  end

  local profile = GetProfile()
  local allLocked = profile.mainFrame.locked == true and profile.secondary.locked == true
  self.frame.lockToggle:SetChecked(allLocked)
  Theme.UpdateToggle(self.frame.lockToggle)

  local activePage = self.pages[self.activePageKey]
  if activePage and activePage.refresh then
    activePage:refresh()
  end
end

function ConfigWindow:Open(pageKey)
  self:Create()
  ns.Anchors.Apply(self.frame, ns.DB:GetConfigWindowState())
  self.frame:Show()
  self:ShowPage(pageKey or self.activePageKey or "general")
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
end

function ConfigWindow:IsOpen()
  return self.frame and self.frame:IsShown() == true or false
end

function ConfigWindow:CreateGeneralPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content
  page.controls = {}

  page.visibilityBox = CreateSectionBox(content, "Visibility", 10, -10, PAGE_SECTION_WIDTH, 274)
  page.visibilityBox.playerHP = CreateToggle(
    page.visibilityBox,
    "Show Player Health",
    12,
    -26,
    function()
      return GetProfile().visibility.showPlayerHP
    end,
    function(checked)
      GetProfile().visibility.showPlayerHP = checked
    end
  )
  page.visibilityBox.playerPower = CreateToggle(
    page.visibilityBox,
    "Show Player Power",
    12,
    -76,
    function()
      return GetProfile().visibility.showPlayerPower
    end,
    function(checked)
      GetProfile().visibility.showPlayerPower = checked
    end
  )
  page.visibilityBox.targetHP = CreateToggle(
    page.visibilityBox,
    "Show Target Health",
    12,
    -126,
    function()
      return GetProfile().visibility.showTargetHP
    end,
    function(checked)
      GetProfile().visibility.showTargetHP = checked
    end
  )
  page.visibilityBox.targetPower = CreateToggle(
    page.visibilityBox,
    "Show Target Power",
    12,
    -176,
    function()
      return GetProfile().visibility.showTargetPower
    end,
    function(checked)
      GetProfile().visibility.showTargetPower = checked
    end
  )
  page.visibilityBox.secondary = CreateToggle(
    page.visibilityBox,
    "Show Secondary Resource",
    12,
    -226,
    function()
      return GetProfile().visibility.showSecondary == true and GetProfile().secondary.enabled == true
    end,
    function(checked)
      -- secondary.enabled is the per-class switch (class layer); keep the
      -- account-wide visibility flag on so other classes keep their choice.
      if checked then
        GetProfile().visibility.showSecondary = true
      end
      GetProfile().secondary.enabled = checked
    end
  )

  page.mainBox = MakeFlatSection(CreateSectionBox(content, "Frame", 10, -142, PAGE_SECTION_WIDTH, 214), "Frame")
  page.mainBox.controls = {}
  page.mainBox.bgAlpha = CreateLabeledInput(
    page.mainBox,
    "Background %",
    12,
    -36,
    64,
    function()
      return math.floor((GetProfile().mainFrame.bgAlpha or 0) * 100 + 0.5)
    end,
    function(text)
      GetProfile().mainFrame.bgAlpha = ns.Clamp((tonumber(text) or 0) / 100, 0, 1)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.bgAlpha

  page.mainBox.point = CreateLabeledDropdown(
    page.mainBox,
    "Anchor Point",
    322,
    -36,
    140,
    ns.Anchors.GetPointList(),
    function()
      return GetProfile().mainFrame.point
    end,
    function(value)
      GetProfile().mainFrame.point = value
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.point

  page.mainBox.relativeTo = CreateLabeledDropdown(
    page.mainBox,
    "Anchor",
    112,
    -36,
    180,
    ns.Anchors.GetTargetList(),
    function()
      return GetProfile().mainFrame.relativeTo
    end,
    function(value)
      GetProfile().mainFrame.relativeTo = value
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.relativeTo

  page.mainBox.relativePoint = CreateLabeledDropdown(
    page.mainBox,
    "Relative Point",
    12,
    -106,
    140,
    ns.Anchors.GetPointList(),
    function()
      return GetProfile().mainFrame.relativePoint
    end,
    function(value)
      GetProfile().mainFrame.relativePoint = value
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.relativePoint

  page.mainBox.customRelativeTo = CreateLabeledInput(
    page.mainBox,
    "Custom Global",
    184,
    -106,
    160,
    function()
      return GetProfile().mainFrame.customRelativeTo or ""
    end,
    function(text)
      GetProfile().mainFrame.customRelativeTo = ns.TrimString(text)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.customRelativeTo

  page.mainBox.offsetX = CreateLabeledInput(
    page.mainBox,
    "Offset X",
    374,
    -106,
    72,
    function()
      return GetProfile().mainFrame.x
    end,
    function(text)
      GetProfile().mainFrame.x = math.floor(tonumber(text) or GetProfile().mainFrame.x or 0)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.offsetX

  page.mainBox.offsetY = CreateLabeledInput(
    page.mainBox,
    "Offset Y",
    472,
    -106,
    72,
    function()
      return GetProfile().mainFrame.y
    end,
    function(text)
      GetProfile().mainFrame.y = math.floor(tonumber(text) or GetProfile().mainFrame.y or 0)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.offsetY

  page.mainBox.width = CreateLabeledInput(
    page.mainBox,
    "Width",
    570,
    -106,
    64,
    function()
      return GetProfile().mainFrame.width
    end,
    function(text)
      GetProfile().mainFrame.width = math.max(280, tonumber(text) or GetProfile().mainFrame.width or 520)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.width

  page.mainBox.height = CreateLabeledInput(
    page.mainBox,
    "Height",
    650,
    -106,
    64,
    function()
      return GetProfile().mainFrame.height
    end,
    function(text)
      GetProfile().mainFrame.height = math.max(100, tonumber(text) or GetProfile().mainFrame.height or 160)
    end
  )
  page.mainBox.controls[#page.mainBox.controls + 1] = page.mainBox.height

  page.mainBox.resetButton = CreateButton(page.mainBox, "Reset Main Position", 148, 24, function()
    local defaults = ns.DB:NewDefaultProfile()
    GetProfile().mainFrame = ns.DeepCopy(defaults.mainFrame)
    ApplyAndRefresh()
  end, "secondary")
  page.mainBox.resetButton:SetPoint("BOTTOMRIGHT", -12, 12)

  page.mainBox.refresh = function(self)
    RefreshControls(self.controls)
    self.customRelativeTo:SetShown(GetProfile().mainFrame.relativeTo == "CUSTOM")
  end

  page.layoutBox = MakeFlatSection(CreateSectionBox(content, "Spacing & Alignment", 10, -372, PAGE_SECTION_WIDTH, 188), "Spacing & Alignment")
  page.layoutBox.controls = {}

  local function layoutValue(key)
    return GetProfile().layout[key]
  end

  page.layoutBox.gap = CreateLabeledInput(page.layoutBox, "Player / Target Gap", 12, -36, 72, function() return layoutValue("gap") end, function(text) GetProfile().layout.gap = math.max(0, tonumber(text) or layoutValue("gap") or 8) end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.gap
  page.layoutBox.pGap = CreateLabeledInput(page.layoutBox, "Player HP -> Power", 130, -36, 72, function() return layoutValue("pLineGap") end, function(text) GetProfile().layout.pLineGap = math.max(0, tonumber(text) or layoutValue("pLineGap") or 10) end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.pGap
  page.layoutBox.tGap = CreateLabeledInput(page.layoutBox, "Target HP -> Power", 260, -36, 72, function() return layoutValue("tLineGap") end, function(text) GetProfile().layout.tLineGap = math.max(0, tonumber(text) or layoutValue("tLineGap") or 0) end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.tGap
  page.layoutBox.offX = CreateLabeledInput(page.layoutBox, "Target Offset X", 392, -36, 72, function() return layoutValue("targetOffsetX") end, function(text) GetProfile().layout.targetOffsetX = math.floor(tonumber(text) or layoutValue("targetOffsetX") or 0) end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.offX
  page.layoutBox.offY = CreateLabeledInput(page.layoutBox, "Target Offset Y", 524, -36, 72, function() return layoutValue("targetOffsetY") end, function(text) GetProfile().layout.targetOffsetY = math.floor(tonumber(text) or layoutValue("targetOffsetY") or 0) end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.offY

  page.layoutBox.playerJustify = CreateLabeledDropdown(page.layoutBox, "Player Power Align", 12, -106, 150, justifyEntries, function() return layoutValue("playerPowerJustify") end, function(value) GetProfile().layout.playerPowerJustify = value end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.playerJustify
  page.layoutBox.targetJustify = CreateLabeledDropdown(page.layoutBox, "Target Power Align", 210, -106, 150, justifyEntries, function() return layoutValue("targetPowerJustify") end, function(value) GetProfile().layout.targetPowerJustify = value end)
  page.layoutBox.controls[#page.layoutBox.controls + 1] = page.layoutBox.targetJustify

  page.layoutBox.refresh = function(self)
    RefreshControls(self.controls)
  end

  page.layoutSection = CreateSectionStack(content, { page.mainBox, page.layoutBox })

  page.refresh = function(self)
    page.mainBox:refresh()
    page.layoutBox:refresh()
    page.visibilityBox.playerHP:refresh()
    page.visibilityBox.playerPower:refresh()
    page.visibilityBox.targetHP:refresh()
    page.visibilityBox.targetPower:refresh()
    page.visibilityBox.secondary:refresh()
    page.layoutSection:Layout()
    self:RefreshSectionLayout()
  end

  page:SetSections({
    { key = "visibility", label = "Visibility", section = page.visibilityBox },
    { key = "layout", label = "Layout", section = page.layoutSection },
  }, "visibility")
  self.pages.general = page
end

function ConfigWindow:CreatePlayerPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content
  page.selectedPowerConfigKey = "DEFAULT"
  page.selectedPowerSpecKey = ALL_SPECS_KEY

  page.hpStyle = CreateTextStyleEditor(content, "Text", 10, -10, function()
    return GetProfile().player.hpText
  end)
  page.hpColor = CreateColorSection(content, "Color", 10, -176, playerHpColorEntries, function()
    return GetProfile().player
  end, "hpColorMode", "hpFixedColor", "hpCurve")

  local function CreatePlayerPowerOverrideFromBase()
    local player = GetProfile().player
    local override = ns.DB:NewPlayerPowerOverrideConfig()
    override.textStyle = ns.DeepCopy(player.powerText)
    override.colorMode = player.powerColorMode
    override.fixedColor = ns.CopyColor(player.powerFixedColor)
    override.colorCurve = ns.DeepCopy(player.powerCurve)
    return override
  end

  local function GetSelectedPlayerPowerOverride(createIfMissing)
    if page.selectedPowerConfigKey == "DEFAULT" then
      return nil
    end

    local player = GetProfile().player
    if page.selectedPowerSpecKey ~= ALL_SPECS_KEY then
      player.powerSpecOverrides = player.powerSpecOverrides or {}
      player.powerSpecOverrides[page.selectedPowerConfigKey] = player.powerSpecOverrides[page.selectedPowerConfigKey] or {}

      local override = player.powerSpecOverrides[page.selectedPowerConfigKey][page.selectedPowerSpecKey]
      if type(override) ~= "table" and createIfMissing == true then
        local genericOverride = player.powerOverrides and player.powerOverrides[page.selectedPowerConfigKey] or nil
        override = type(genericOverride) == "table" and ns.DeepCopy(genericOverride) or CreatePlayerPowerOverrideFromBase()
        player.powerSpecOverrides[page.selectedPowerConfigKey][page.selectedPowerSpecKey] = override
      end
      return override
    end

    player.powerOverrides = player.powerOverrides or {}
    local override = player.powerOverrides[page.selectedPowerConfigKey]
    if type(override) ~= "table" and createIfMissing == true then
      override = CreatePlayerPowerOverrideFromBase()
      player.powerOverrides[page.selectedPowerConfigKey] = override
    end
    return override
  end

  local playerPowerColorProxy = setmetatable({}, {
    __index = function(_, key)
      if page.selectedPowerConfigKey == "DEFAULT" then
        local player = GetProfile().player
        if key == "colorMode" then
          return player.powerColorMode
        elseif key == "fixedColor" then
          return player.powerFixedColor
        elseif key == "colorCurve" then
          return player.powerCurve
        end
      end

      local override = GetSelectedPlayerPowerOverride(true)
      if override then
        return override[key]
      end
      return nil
    end,
    __newindex = function(_, key, value)
      if page.selectedPowerConfigKey == "DEFAULT" then
        local player = GetProfile().player
        if key == "colorMode" then
          player.powerColorMode = value
        elseif key == "fixedColor" then
          player.powerFixedColor = value
        elseif key == "colorCurve" then
          player.powerCurve = value
        end
        return
      end

      local override = GetSelectedPlayerPowerOverride(true)
      if override then
        override[key] = value
      end
    end,
  })

  page.powerConfigBox = MakeFlatSection(CreateSectionBox(content, "Edit Power Type", 10, -478, PAGE_SECTION_WIDTH, 104), "Edit Power Type")
  page.powerConfigBox.controls = {}
  page.powerConfigBox.profile = CreateLabeledDropdown(
    page.powerConfigBox,
    "Power Type",
    12,
    -36,
    220,
    playerPowerConfigEntries,
    function()
      return page.selectedPowerConfigKey
    end,
    function(value)
      page.selectedPowerConfigKey = value or "DEFAULT"
    end
  )
  page.powerConfigBox.controls[#page.powerConfigBox.controls + 1] = page.powerConfigBox.profile

  page.powerConfigBox.spec = CreateLabeledDropdown(
    page.powerConfigBox,
    "Spec",
    250,
    -36,
    180,
    GetPlayerSpecEntries(),
    function()
      return page.selectedPowerSpecKey
    end,
    function(value)
      page.selectedPowerSpecKey = value or ALL_SPECS_KEY
    end
  )
  page.powerConfigBox.controls[#page.powerConfigBox.controls + 1] = page.powerConfigBox.spec

  page.powerConfigBox.overrideToggle = CreateToggle(
    page.powerConfigBox,
    "Use Override",
    470,
    -42,
    function()
      local override = GetSelectedPlayerPowerOverride(false)
      return override and override.enabled == true or false
    end,
    function(checked)
      local override = GetSelectedPlayerPowerOverride(true)
      if override then
        override.enabled = checked
      end
    end
  )
  page.powerConfigBox.controls[#page.powerConfigBox.controls + 1] = page.powerConfigBox.overrideToggle

  page.powerConfigBox.note = CreateLabel(page.powerConfigBox, "", "GameFontHighlightSmall")
  page.powerConfigBox.note:SetPoint("TOPLEFT", 12, -78)
  page.powerConfigBox.note:SetWidth(PAGE_SECTION_WIDTH - 40)
  page.powerConfigBox.note:SetJustifyH("LEFT")
  page.powerConfigBox.note:SetJustifyV("TOP")

  page.powerConfigBox.refresh = function(self)
    self.spec.dropdown.entries = GetPlayerSpecEntries()
    RefreshControls(self.controls)

    local isDefault = page.selectedPowerConfigKey == "DEFAULT"
    SetToggleShown(self.overrideToggle, not isDefault)
    self.spec:SetShown(not isDefault)

    if isDefault then
      self.note:SetText("Base settings for all power types.")
    elseif page.selectedPowerSpecKey == ALL_SPECS_KEY then
      self.note:SetText(GetEntryLabel(playerPowerConfigEntries, page.selectedPowerConfigKey) .. " - All Specs")
    else
      self.note:SetText(GetEntryLabel(playerPowerConfigEntries, page.selectedPowerConfigKey) .. " - " .. GetEntryLabel(GetPlayerSpecEntries(), page.selectedPowerSpecKey))
    end
  end

  page.powerStyle = CreateTextStyleEditor(content, "Text", 10, -606, function()
    if page.selectedPowerConfigKey == "DEFAULT" then
      return GetProfile().player.powerText
    end

    local override = GetSelectedPlayerPowerOverride(true)
    return override.textStyle
  end)
  page.powerColor = CreateColorSection(content, "Color", 10, -772, powerColorEntries, function()
    return playerPowerColorProxy
  end, "colorMode", "fixedColor", "colorCurve")

  page.healthPanel = CreateSectionStack(content, { page.hpStyle, page.hpColor })
  page.powerPanel = CreateSectionStack(content, { page.powerConfigBox, page.powerStyle, page.powerColor })

  page.refresh = function(self)
    self.hpStyle:refresh()
    self.hpColor:refresh()
    self.powerConfigBox:refresh()
    self.powerStyle:refresh()
    self.powerColor:refresh()
    self.healthPanel:Layout()
    self.powerPanel:Layout()
    self:RefreshSectionLayout()
  end

  page:SetSections({
    { key = "health", label = "Health", section = page.healthPanel },
    { key = "power", label = "Power", section = page.powerPanel },
  }, "health")
  self.pages.player = page
end

function ConfigWindow:CreateTargetPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content

  page.hpStyle = CreateTextStyleEditor(content, "Text", 10, -10, function()
    return GetProfile().target.hpText
  end)
  page.hpColor = CreateColorSection(content, "Color", 10, -176, targetHpColorEntries, function()
    return GetProfile().target
  end, "hpColorMode", "hpFixedColor", "hpCurve")
  page.powerStyle = CreateTextStyleEditor(content, "Text", 10, -478, function()
    return GetProfile().target.powerText
  end)
  page.powerColor = CreateColorSection(content, "Color", 10, -644, powerColorEntries, function()
    return GetProfile().target
  end, "powerColorMode", "powerFixedColor", "powerCurve")

  page.healthPanel = CreateSectionStack(content, { page.hpStyle, page.hpColor })
  page.powerPanel = CreateSectionStack(content, { page.powerStyle, page.powerColor })

  page.refresh = function(self)
    self.hpStyle:refresh()
    self.hpColor:refresh()
    self.powerStyle:refresh()
    self.powerColor:refresh()
    self.healthPanel:Layout()
    self.powerPanel:Layout()
    self:RefreshSectionLayout()
  end

  page:SetSections({
    { key = "health", label = "Health", section = page.healthPanel },
    { key = "power", label = "Power", section = page.powerPanel },
  }, "health")
  self.pages.target = page
end

function ConfigWindow:CreateSecondaryPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content
  page.controls = {}
  page.selectedSecondaryColorKey = "DEFAULT"
  page.selectedSecondarySpecKey = ALL_SPECS_KEY

  local function CreateSecondaryColorOverrideFromBase()
    local secondary = GetProfile().secondary
    local override = ns.DB:NewSecondaryColorOverrideConfig()
    override.colorMode = secondary.colorMode
    override.fixedColor = ns.CopyColor(secondary.fixedColor)
    override.colorCurve = ns.DeepCopy(secondary.colorCurve)
    return override
  end

  local function GetSelectedSecondaryColorOverride(createIfMissing)
    if page.selectedSecondaryColorKey == "DEFAULT" then
      return nil
    end

    local secondary = GetProfile().secondary
    if page.selectedSecondarySpecKey ~= ALL_SPECS_KEY then
      secondary.colorSpecOverrides = secondary.colorSpecOverrides or {}
      secondary.colorSpecOverrides[page.selectedSecondaryColorKey] = secondary.colorSpecOverrides[page.selectedSecondaryColorKey] or {}

      local override = secondary.colorSpecOverrides[page.selectedSecondaryColorKey][page.selectedSecondarySpecKey]
      if type(override) ~= "table" and createIfMissing == true then
        local genericOverride = secondary.colorOverrides and secondary.colorOverrides[page.selectedSecondaryColorKey] or nil
        override = type(genericOverride) == "table" and ns.DeepCopy(genericOverride) or CreateSecondaryColorOverrideFromBase()
        secondary.colorSpecOverrides[page.selectedSecondaryColorKey][page.selectedSecondarySpecKey] = override
      end
      return override
    end

    secondary.colorOverrides = secondary.colorOverrides or {}
    local override = secondary.colorOverrides[page.selectedSecondaryColorKey]
    if type(override) ~= "table" and createIfMissing == true then
      override = CreateSecondaryColorOverrideFromBase()
      secondary.colorOverrides[page.selectedSecondaryColorKey] = override
    end
    return override
  end

  local secondaryColorProxy = setmetatable({}, {
    __index = function(_, key)
      if page.selectedSecondaryColorKey == "DEFAULT" then
        local secondary = GetProfile().secondary
        if key == "colorMode" then
          return secondary.colorMode
        elseif key == "fixedColor" then
          return secondary.fixedColor
        elseif key == "colorCurve" then
          return secondary.colorCurve
        end
      end

      local override = GetSelectedSecondaryColorOverride(true)
      if override then
        return override[key]
      end
      return nil
    end,
    __newindex = function(_, key, value)
      if page.selectedSecondaryColorKey == "DEFAULT" then
        local secondary = GetProfile().secondary
        if key == "colorMode" then
          secondary.colorMode = value
        elseif key == "fixedColor" then
          secondary.fixedColor = value
        elseif key == "colorCurve" then
          secondary.colorCurve = value
        end
        return
      end

      local override = GetSelectedSecondaryColorOverride(true)
      if override then
        override[key] = value
      end
    end,
  })

  page.settingsBox = MakeFlatSection(CreateSectionBox(content, "Display", 10, -10, PAGE_SECTION_WIDTH, 354), "Display")
  page.settingsBox.controls = {}

  page.settingsBox.hideWhenInactive = CreateToggle(
    page.settingsBox,
    "Hide When Inactive / Wrong Form",
    12,
    -38,
    function()
      return GetProfile().secondary.hideWhenInactive
    end,
    function(checked)
      GetProfile().secondary.hideWhenInactive = checked
    end
  )
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.hideWhenInactive

  page.settingsBox.mode = CreateLabeledDropdown(
    page.settingsBox,
    "Resource Display",
    180,
    -88,
    220,
    ns.secondaryResourceEntries,
    function()
      return GetProfile().secondary.resourceMode
    end,
    function(value)
      GetProfile().secondary.resourceMode = value
      local suggestedMax = GetSecondarySuggestedMaxValue(value)
      if suggestedMax then
        GetProfile().secondary.maxValue = suggestedMax
      end
    end
  )
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.mode

  page.settingsBox.maxValue = CreateLabeledInput(
    page.settingsBox,
    "Display Max",
    12,
    -88,
    64,
    function()
      return GetProfile().secondary.maxValue
    end,
    function(text)
      GetProfile().secondary.maxValue = math.max(1, tonumber(text) or GetProfile().secondary.maxValue or 5)
    end
  )
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.maxValue

  page.settingsBox.showLabel = CreateToggle(
    page.settingsBox,
    "Show Label",
    360,
    -38,
    function()
      return GetProfile().secondary.showLabel
    end,
    function(checked)
      GetProfile().secondary.showLabel = checked
    end
  )
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.showLabel

  page.colorConfigBox = MakeFlatSection(CreateSectionBox(content, "Edit Type", 10, -174, PAGE_SECTION_WIDTH, 112), "Edit Type")
  page.colorConfigBox.controls = {}
  page.colorConfigBox.profile = CreateLabeledDropdown(
    page.colorConfigBox,
    "Resource",
    12,
    -36,
    220,
    secondaryColorConfigEntries,
    function()
      return page.selectedSecondaryColorKey
    end,
    function(value)
      page.selectedSecondaryColorKey = value or "DEFAULT"
    end
  )
  page.colorConfigBox.controls[#page.colorConfigBox.controls + 1] = page.colorConfigBox.profile

  page.colorConfigBox.spec = CreateLabeledDropdown(
    page.colorConfigBox,
    "Spec",
    250,
    -36,
    180,
    GetPlayerSpecEntries(),
    function()
      return page.selectedSecondarySpecKey
    end,
    function(value)
      page.selectedSecondarySpecKey = value or ALL_SPECS_KEY
    end
  )
  page.colorConfigBox.controls[#page.colorConfigBox.controls + 1] = page.colorConfigBox.spec

  page.colorConfigBox.overrideToggle = CreateToggle(
    page.colorConfigBox,
    "Use Override",
    470,
    -42,
    function()
      local override = GetSelectedSecondaryColorOverride(false)
      return override and override.enabled == true or false
    end,
    function(checked)
      local override = GetSelectedSecondaryColorOverride(true)
      if override then
        override.enabled = checked
      end
    end
  )
  page.colorConfigBox.controls[#page.colorConfigBox.controls + 1] = page.colorConfigBox.overrideToggle

  page.colorConfigBox.note = CreateLabel(page.colorConfigBox, "", "GameFontHighlightSmall")
  page.colorConfigBox.note:SetPoint("TOPLEFT", 12, -78)
  page.colorConfigBox.note:SetWidth(PAGE_SECTION_WIDTH - 40)
  page.colorConfigBox.note:SetJustifyH("LEFT")
  page.colorConfigBox.note:SetJustifyV("TOP")

  page.colorConfigBox.refresh = function(self)
    self.spec.dropdown.entries = GetPlayerSpecEntries()
    RefreshControls(self.controls)

    local isDefault = page.selectedSecondaryColorKey == "DEFAULT"
    SetToggleShown(self.overrideToggle, not isDefault)
    self.spec:SetShown(not isDefault)

    if isDefault then
      self.note:SetText("Base settings for all secondary resources.")
    elseif page.selectedSecondarySpecKey == ALL_SPECS_KEY then
      self.note:SetText(GetEntryLabel(secondaryColorConfigEntries, page.selectedSecondaryColorKey) .. " - All Specs")
    else
      self.note:SetText(GetEntryLabel(secondaryColorConfigEntries, page.selectedSecondaryColorKey) .. " - " .. GetEntryLabel(GetPlayerSpecEntries(), page.selectedSecondarySpecKey))
    end
  end

  page.colorBox = CreateColorSection(content, "Color", 10, -302, secondaryColorEntries, function()
    return secondaryColorProxy
  end, "colorMode", "fixedColor", "colorCurve")

  page.labelStyle = CreateTextStyleEditor(content, "Label Text", 10, -362, function()
    return GetProfile().secondary.labelStyle
  end)
  page.valueStyle = CreateTextStyleEditor(content, "Value Text", 10, -528, function()
    return GetProfile().secondary.valueStyle
  end)

  page.textSection = CreateFrame("Frame", nil, content)
  page.textSection:SetSize(PAGE_SECTION_WIDTH, 332)
  page.labelStyle:SetParent(page.textSection)
  page.valueStyle:SetParent(page.textSection)

  page.LayoutTextSection = function(self)
    local gap = 18
    if GetProfile().secondary.showLabel then
      self.labelStyle:Show()
      SetTopLeft(self.labelStyle, 0, 0)
      SetTopLeft(self.valueStyle, 0, -(self.labelStyle:GetHeight() + gap))
      self.textSection:SetHeight(self.labelStyle:GetHeight() + gap + self.valueStyle:GetHeight())
    else
      self.labelStyle:Hide()
      SetTopLeft(self.valueStyle, 0, 0)
      self.textSection:SetHeight(self.valueStyle:GetHeight())
    end
  end

  page.settingsBox.positionHeading = CreateLabel(page.settingsBox, "Position", "GameFontNormal")
  page.settingsBox.positionHeading:SetPoint("TOPLEFT", 12, -150)
  Theme.SetText(page.settingsBox.positionHeading, "textAccent")
  page.settingsBox.positionLine = Theme.CreateAccentLine(page.settingsBox, 1, "borderStrong")
  page.settingsBox.positionLine:SetPoint("LEFT", page.settingsBox.positionHeading, "RIGHT", 10, 0)
  page.settingsBox.positionLine:SetPoint("RIGHT", -12, 0)

  page.settingsBox.bgAlpha = CreateLabeledInput(page.settingsBox, "Background %", 12, -176, 64, function() return math.floor((GetProfile().secondary.bgAlpha or 0) * 100 + 0.5) end, function(text) GetProfile().secondary.bgAlpha = ns.Clamp((tonumber(text) or 0) / 100, 0, 1) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.bgAlpha
  page.settingsBox.point = CreateLabeledDropdown(page.settingsBox, "Point", 112, -176, 140, ns.Anchors.GetPointList(), function() return GetProfile().secondary.point end, function(value) GetProfile().secondary.point = value end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.point
  page.settingsBox.relativeTo = CreateLabeledDropdown(page.settingsBox, "Relative To", 282, -176, 180, ns.Anchors.GetTargetList(), function() return GetProfile().secondary.relativeTo end, function(value) GetProfile().secondary.relativeTo = value end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.relativeTo
  page.settingsBox.relativePoint = CreateLabeledDropdown(page.settingsBox, "Relative Point", 12, -246, 140, ns.Anchors.GetPointList(), function() return GetProfile().secondary.relativePoint end, function(value) GetProfile().secondary.relativePoint = value end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.relativePoint
  page.settingsBox.customRelativeTo = CreateLabeledInput(page.settingsBox, "Custom Global", 184, -246, 160, function() return GetProfile().secondary.customRelativeTo or "" end, function(text) GetProfile().secondary.customRelativeTo = ns.TrimString(text) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.customRelativeTo
  page.settingsBox.offsetX = CreateLabeledInput(page.settingsBox, "Offset X", 374, -246, 72, function() return GetProfile().secondary.x end, function(text) GetProfile().secondary.x = math.floor(tonumber(text) or GetProfile().secondary.x or 0) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.offsetX
  page.settingsBox.offsetY = CreateLabeledInput(page.settingsBox, "Offset Y", 472, -246, 72, function() return GetProfile().secondary.y end, function(text) GetProfile().secondary.y = math.floor(tonumber(text) or GetProfile().secondary.y or 0) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.offsetY
  page.settingsBox.width = CreateLabeledInput(page.settingsBox, "Width", 570, -246, 64, function() return GetProfile().secondary.width end, function(text) GetProfile().secondary.width = math.max(90, tonumber(text) or GetProfile().secondary.width or 180) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.width
  page.settingsBox.height = CreateLabeledInput(page.settingsBox, "Height", 650, -246, 64, function() return GetProfile().secondary.height end, function(text) GetProfile().secondary.height = math.max(40, tonumber(text) or GetProfile().secondary.height or 78) end)
  page.settingsBox.controls[#page.settingsBox.controls + 1] = page.settingsBox.height
  page.settingsBox.resetButton = CreateButton(page.settingsBox, "Reset Secondary Position", 176, 24, function()
    local defaults = ns.DB:NewDefaultProfile()
    local current = GetProfile().secondary
    current.point = defaults.secondary.point
    current.relativeTo = defaults.secondary.relativeTo
    current.customRelativeTo = defaults.secondary.customRelativeTo
    current.relativePoint = defaults.secondary.relativePoint
    current.x = defaults.secondary.x
    current.y = defaults.secondary.y
    current.width = defaults.secondary.width
    current.height = defaults.secondary.height
    ApplyAndRefresh()
  end, "secondary")
  page.settingsBox.resetButton:SetPoint("BOTTOMRIGHT", -12, 12)

  page.settingsBox.refresh = function(self)
    RefreshControls(self.controls)
    SetToggleShown(self.hideWhenInactive, true)
    SetToggleShown(self.showLabel, true)
    self.customRelativeTo:SetShown(GetProfile().secondary.relativeTo == "CUSTOM")
    self:SetHeight(354)
  end

  page.generalSection = CreateFrame("Frame", nil, content)
  page.generalSection:SetSize(PAGE_SECTION_WIDTH, 1)
  page.colorConfigBox:SetParent(page.generalSection)
  page.settingsBox:SetParent(page.generalSection)

  page.LayoutGeneralSection = function(self, enabled)
    if enabled then
      self.colorConfigBox:Show()
      self.settingsBox:Show()
      SetTopLeft(self.colorConfigBox, 0, 0)
      SetTopLeft(self.settingsBox, 0, -(self.colorConfigBox:GetHeight() + 18))
      self.generalSection:SetHeight(self.colorConfigBox:GetHeight() + 18 + self.settingsBox:GetHeight())
    else
      self.colorConfigBox:Hide()
      self.settingsBox:Hide()
      self.generalSection:SetHeight(1)
    end
  end

  page.refresh = function(self)
    self.settingsBox:refresh()
    local enabled = GetProfile().visibility.showSecondary == true and GetProfile().secondary.enabled == true
    if not enabled then
      self.activeSectionKey = "general"
      self.scroll:SetVerticalScroll(0)
    end
    for _, key in ipairs({ "color", "text" }) do
      local button = self.sectionButtons[key]
      if button then
        button:SetEnabled(enabled)
        button:SetAlpha(enabled and 1 or 0.38)
      end
    end
    self.colorConfigBox:refresh()
    self:LayoutGeneralSection(enabled)
    self.colorBox:refresh()
    self.labelStyle:refresh()
    self.valueStyle:refresh()
    self:LayoutTextSection()
    self:RefreshSectionLayout()
  end

  page:LayoutTextSection()
  page:LayoutGeneralSection(GetProfile().visibility.showSecondary == true and GetProfile().secondary.enabled == true)
  page:SetSections({
    { key = "general", label = "General", section = page.generalSection },
    { key = "color", label = "Color", section = page.colorBox },
    { key = "text", label = "Text", section = page.textSection },
  }, "general")
  self.pages.secondary = page
end

function ConfigWindow:CreateProfilesPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content
  page.controls = {}

  page.scopeBox = MakeFlatSection(CreateSectionBox(content, "Active Profile", 10, -10, PAGE_SECTION_WIDTH, 170), "Active Profile")
  page.scopeBox.controls = {}
  page.scopeBox.description = CreateLabel(page.scopeBox, "Choose the active profile for Global or Character settings.", "GameFontHighlightSmall")
  page.scopeBox.description:SetPoint("TOPLEFT", 12, -34)

  page.scopeBox.globalLabel = CreateLabel(page.scopeBox, "Global", "GameFontHighlight")
  page.scopeBox.globalLabel:SetPoint("TOPLEFT", 12, -88)
  page.scopeBox.scopeToggle = CreateToggle(
    page.scopeBox,
    "",
    76,
    -78,
    function()
      return ns.DB:GetActiveScope() == ns.PROFILE_SCOPE_CHARACTER
    end,
    function(characterSelected)
      ns.DB:SetActiveScope(characterSelected and ns.PROFILE_SCOPE_CHARACTER or ns.PROFILE_SCOPE_GLOBAL)
    end
  )
  page.scopeBox.characterLabel = CreateLabel(page.scopeBox, "Character", "GameFontHighlight")
  page.scopeBox.characterLabel:SetPoint("LEFT", page.scopeBox.scopeToggle, "RIGHT", 10, 0)
  page.scopeBox.arrow = CreateLabel(page.scopeBox, "->", "GameFontHighlight")
  page.scopeBox.arrow:SetPoint("TOPLEFT", 260, -94)
  Theme.SetText(page.scopeBox.arrow, "textSecondary")
  page.scopeBox.activeProfile = CreateLabeledDropdown(page.scopeBox, "Active Profile", 300, -68, 300, {}, function() return ns.DB:GetActiveProfileName() end, function(value) ns.DB:SetActiveProfile(ns.DB:GetActiveScope(), value) end)
  page.scopeBox.activeProfile.dropdown.entries = {}
  page.scopeBox.controls[#page.scopeBox.controls + 1] = page.scopeBox.activeProfile
  page.scopeBox.refresh = function(self)
    self.scopeToggle:refresh()
    local characterSelected = ns.DB:GetActiveScope() == ns.PROFILE_SCOPE_CHARACTER
    Theme.SetText(self.globalLabel, characterSelected and "textSecondary" or "accentBright")
    Theme.SetText(self.characterLabel, characterSelected and "accentBright" or "textSecondary")
    self.activeProfile.dropdown.entries = {}
    for _, name in ipairs(ns.DB:GetProfileNames(ns.DB:GetActiveScope())) do
      self.activeProfile.dropdown.entries[#self.activeProfile.dropdown.entries + 1] = { key = name, label = name }
    end
    RefreshControls(self.controls)
  end

  page.manageBox = MakeFlatSection(CreateSectionBox(content, "Manage Profiles", 10, -198, PAGE_SECTION_WIDTH, 260), "Manage Profiles")
  page.manageBox.controls = {}
  page.manageBox.description = CreateLabel(page.manageBox, "Create, copy, delete, or reset profiles.", "GameFontHighlightSmall")
  page.manageBox.description:SetPoint("TOPLEFT", 12, -34)
  page.manageBox.nameInput = CreateLabeledInput(page.manageBox, "Profile Name", 12, -72, 180, function() return "" end, function() end)
  page.manageBox.nameInput.input.commitOnFocusLost = false
  page.manageBox.createButton = CreateButton(page.manageBox, "Create", 88, 24, function()
    local name = ns.TrimString(page.manageBox.nameInput.input:GetText())
    if name == "" then
      return
    end
    local _, err = ns.DB:CreateProfile(ns.DB:GetActiveScope(), name, nil)
    if err then
      print("SimpleUnitText: " .. err)
      return
    end
    ns.DB:SetActiveProfile(ns.DB:GetActiveScope(), name)
    page.manageBox.nameInput.input:SetText("")
    ApplyAndRefresh()
  end, "success")
  page.manageBox.createButton:SetPoint("TOPLEFT", 230, -90)

  page.manageBox.copyButton = CreateButton(page.manageBox, "Copy Active", 108, 24, function()
    local name = ns.TrimString(page.manageBox.nameInput.input:GetText())
    if name == "" then
      return
    end
    local source = ns.DB:GetProfileCopy(ns.DB:GetActiveScope(), ns.DB:GetActiveProfileName())
    local _, err = ns.DB:CreateProfile(ns.DB:GetActiveScope(), name, source)
    if err then
      print("SimpleUnitText: " .. err)
      return
    end
    ns.DB:SetActiveProfile(ns.DB:GetActiveScope(), name)
    page.manageBox.nameInput.input:SetText("")
    ApplyAndRefresh()
  end)
  page.manageBox.copyButton:SetPoint("LEFT", page.manageBox.createButton, "RIGHT", 10, 0)

  page.manageBox.deleteButton = CreateButton(page.manageBox, "Delete Active", 108, 24, function()
    local ok, err = ns.DB:DeleteProfile(ns.DB:GetActiveScope(), ns.DB:GetActiveProfileName())
    if not ok then
      print("SimpleUnitText: " .. tostring(err))
      return
    end
    ApplyAndRefresh()
  end, "danger")
  page.manageBox.deleteButton:SetPoint("LEFT", page.manageBox.copyButton, "RIGHT", 10, 0)

  page.manageBox.resetButton = CreateButton(page.manageBox, "Reset Active", 96, 24, function()
    ns.DB:ResetProfile(ns.DB:GetActiveScope(), ns.DB:GetActiveProfileName())
    ApplyAndRefresh()
  end)
  page.manageBox.resetButton:SetPoint("LEFT", page.manageBox.deleteButton, "RIGHT", 10, 0)

  page.manageBox.copyOtherScope = CreateButton(page.manageBox, "Copy to Characters", 164, 24, function()
    local name = ns.TrimString(page.manageBox.nameInput.input:GetText())
    if name == "" then
      name = ns.DB:GetActiveProfileName()
    end
    local source = ns.DB:GetProfileCopy(ns.DB:GetActiveScope(), ns.DB:GetActiveProfileName())
    local otherScope = ns.DB:GetActiveScope() == ns.PROFILE_SCOPE_GLOBAL and ns.PROFILE_SCOPE_CHARACTER or ns.PROFILE_SCOPE_GLOBAL
    local _, err = ns.DB:CreateProfile(otherScope, name, source)
    if err then
      print("SimpleUnitText: " .. err)
      return
    end
    print(string.format("SimpleUnitText: copied '%s' to %s.", name, otherScope))
    ApplyAndRefresh()
  end)
  page.manageBox.actionDivider = Theme.CreateAccentLine(page.manageBox, 1, "border")
  page.manageBox.actionDivider:SetPoint("TOPLEFT", 12, -142)
  page.manageBox.actionDivider:SetPoint("TOPRIGHT", -12, -142)

  page.manageBox.copyOtherScope:SetPoint("TOPLEFT", 12, -166)

  page.manageBox.info = CreateLabel(page.manageBox, "", "GameFontHighlightSmall")
  page.manageBox.info:SetPoint("TOPLEFT", page.manageBox.copyOtherScope, "BOTTOMLEFT", 0, -12)
  page.manageBox.refresh = function(self)
    local isGlobal = ns.DB:GetActiveScope() == ns.PROFILE_SCOPE_GLOBAL
    self.copyOtherScope.Text:SetText(isGlobal and "Copy to Characters" or "Copy to Global")
    self.info:SetText(string.format(
      "%s - %s",
      isGlobal and "Global" or "Character",
      ns.DB:GetActiveProfileName()
    ))
  end

  if ns.ProfilesUI then
    page.classBox = ns.ProfilesUI:CreateClassSection(content, 10, -476, {
      CreateSectionBox = CreateSectionBox,
      MakeFlatSection = MakeFlatSection,
      CreateLabel = CreateLabel,
      CreateButton = CreateButton,
      CreateToggle = CreateToggle,
      ApplyAndRefresh = ApplyAndRefresh,
      width = PAGE_SECTION_WIDTH,
    })
  end

  page.refresh = function(self)
    self.scopeBox:refresh()
    self.manageBox:refresh()
    if self.classBox then
      self.classBox:refresh()
    end
  end

  content:SetHeight(page.classBox and 700 or 480)
  self.pages.profiles = page
end

function ConfigWindow:CreateImportExportPage()
  local page = CreatePageContainer(self.frame.pageHost)
  local content = page.content

  local function CreateTransferEditor(parent)
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    holder:SetSize(IMPORT_BOX_WIDTH, 350)
    Theme.StyleSurface(holder, "control", "border")

    local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -30, 8)
    Theme.StyleScrollFrame(scroll)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetWidth(IMPORT_EDIT_WIDTH)
    editBox:SetPoint("TOPLEFT")
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetJustifyH("LEFT")
    editBox:SetJustifyV("TOP")
    editBox:SetTextInsets(8, 8, 8, 8)
    Theme.SetText(editBox, "text")
    editBox:SetScript("OnEscapePressed", function(self)
      self:ClearFocus()
    end)
    editBox:SetScript("OnTextChanged", function(self)
      local lineCount = 1
      for _ in self:GetText():gmatch("\n") do
        lineCount = lineCount + 1
      end
      self:SetHeight(math.max(320, lineCount * 16 + 32))
    end)
    editBox:SetHeight(320)
    scroll:SetScrollChild(editBox)
    return holder, editBox
  end

  page.exportSection = CreateFrame("Frame", nil, content)
  page.exportSection:SetSize(PAGE_SECTION_WIDTH, 440)
  page.exportDesc = CreateLabel(
    page.exportSection,
    "Generate a copyable string containing settings from the active profile.",
    "GameFontHighlight"
  )
  page.exportDesc:SetPoint("TOPLEFT", 12, -8)
  page.exportHolder, page.exportEditBox = CreateTransferEditor(page.exportSection)
  page.exportHolder:SetPoint("TOPLEFT", 12, -38)

  page.exportButton = CreateButton(page.exportSection, "Export Active Profile", 160, 26, function()
    local encoded = ns.Export:EncodeProfile(ns.DB:GetActiveScope(), ns.DB:GetActiveProfileName())
    page.exportEditBox:SetText(encoded)
    page.exportEditBox:SetFocus()
    page.exportEditBox:HighlightText()
  end, "primary")
  page.exportButton:SetPoint("TOPLEFT", page.exportHolder, "BOTTOMLEFT", 0, -14)

  page.importSection = CreateFrame("Frame", nil, content)
  page.importSection:SetSize(PAGE_SECTION_WIDTH, 510)
  page.importDesc = CreateLabel(
    page.importSection,
    "Paste an exported profile string, then import it as a new profile or replace the active profile.",
    "GameFontHighlight"
  )
  page.importDesc:SetPoint("TOPLEFT", 12, -8)
  page.importHolder, page.importEditBox = CreateTransferEditor(page.importSection)
  page.importHolder:SetPoint("TOPLEFT", 12, -38)

  page.importScope = CreateLabeledDropdown(
    page.importSection,
    "Import Scope",
    12,
    -410,
    150,
    scopeEntries,
    function()
      return ns.DB:GetCharacterRoot().ui.importTargetScope
    end,
    function(value)
      ns.DB:GetCharacterRoot().ui.importTargetScope = value
    end
  )

  page.importName = CreateLabeledInput(
    page.importSection,
    "New Profile Name",
    202,
    -410,
    150,
    function()
      return ns.DB:GetCharacterRoot().ui.importProfileName or "Imported"
    end,
    function(text)
      ns.DB:GetCharacterRoot().ui.importProfileName = ns.TrimString(text)
    end
  )

  page.importButton = CreateButton(page.importSection, "Import As New", 120, 26, function()
    local result, err = ns.Export:Import(
      page.importEditBox:GetText(),
      ns.DB:GetCharacterRoot().ui.importTargetScope,
      ns.DB:GetCharacterRoot().ui.importProfileName,
      false
    )
    if not result then
      print("SimpleUnitText: " .. tostring(err))
      return
    end
    print(string.format("SimpleUnitText: imported '%s' into %s scope.", result.profileName, result.scope))
    ApplyAndRefresh()
  end, "success")
  page.importButton:SetPoint("TOPLEFT", 392, -432)

  page.replaceButton = CreateButton(page.importSection, "Replace Current", 120, 26, function()
    local result, err = ns.Export:Import(page.importEditBox:GetText(), ns.DB:GetActiveScope(), nil, true)
    if not result then
      print("SimpleUnitText: " .. tostring(err))
      return
    end
    print(string.format("SimpleUnitText: replaced current profile '%s'.", result.profileName))
    ApplyAndRefresh()
  end, "danger")
  page.replaceButton:SetPoint("LEFT", page.importButton, "RIGHT", 10, 0)

  page.refresh = function(self)
    self.importScope:refresh()
    self.importName:refresh()
    self:RefreshSectionLayout()
  end

  page:SetSections({
    { key = "export", label = "Export", section = page.exportSection },
    { key = "import", label = "Import", section = page.importSection },
  }, "export")
  self.pages.import_export = page
end

local function CreateLauncherPanel()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then
    return
  end

  local panel = CreateFrame("Frame", "SimpleUnitTextSettingsLauncher", UIParent)
  panel.name = "SimpleUnitText"

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("SimpleUnitText")

  local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  sub:SetText("Open the SimpleUnitText editor.")

  local button = CreateButton(panel, "Open Config Window", 180, 26, function()
    ConfigWindow:Open()
  end, true)
  button:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)

  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
end

CreateLauncherPanel()
