local _, ns = ...

local Theme = {}
ns.ui.Theme = Theme

local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8x8"

Theme.backdrop = {
  bgFile = WHITE_TEXTURE,
  edgeFile = WHITE_TEXTURE,
  edgeSize = 1,
}

Theme.colors = {
  transparent = { 0.000, 0.000, 0.000, 0.00 },
  canvas = { 0.050, 0.068, 0.085, 0.99 },
  canvasAlt = { 0.039, 0.053, 0.068, 0.99 },
  control = { 0.075, 0.108, 0.135, 0.95 },
  surface = { 0.068, 0.090, 0.110, 0.98 },
  surfaceRaised = { 0.088, 0.115, 0.138, 0.99 },
  surfaceHover = { 0.105, 0.140, 0.165, 1.00 },
  surfacePressed = { 0.045, 0.210, 0.170, 1.00 },
  rowOdd = { 0.060, 0.080, 0.098, 0.96 },
  rowEven = { 0.074, 0.097, 0.117, 0.96 },
  accentSoft = { 0.028, 0.200, 0.155, 0.96 },
  accent = { 0.047, 0.824, 0.616, 1.00 },
  accentBright = { 0.330, 0.930, 0.760, 1.00 },
  border = { 0.150, 0.185, 0.210, 1.00 },
  borderStrong = { 0.205, 0.250, 0.280, 1.00 },
  borderFocus = { 0.047, 0.700, 0.525, 1.00 },
  text = { 0.950, 0.960, 0.970, 1.00 },
  textSecondary = { 0.760, 0.790, 0.810, 1.00 },
  textMuted = { 0.520, 0.560, 0.590, 1.00 },
  textAccent = { 0.180, 0.860, 0.660, 1.00 },
  groupAccent = { 0.180, 0.860, 0.660, 1.00 },
  navigation = { 0.560, 0.600, 0.630, 1.00 },
  success = { 0.028, 0.200, 0.155, 1.00 },
  successBorder = { 0.047, 0.824, 0.616, 1.00 },
  danger = { 0.310, 0.055, 0.070, 0.92 },
  dangerBorder = { 0.880, 0.345, 0.370, 1.00 },
  toggleTrackOff = { 0.180, 0.215, 0.240, 1.00 },
  toggleKnobOff = { 0.620, 0.650, 0.670, 1.00 },
  toggleKnobOn = { 1.000, 1.000, 1.000, 1.00 },
}

Theme.media = "Interface\\AddOns\\PopUnitText\\Media\\Ui"

-- Typography and layout tokens mirror the PopAuras editor so both addons share
-- one visual language. Only the options window uses these; HUD text keeps the
-- fonts configured in the profile.
Theme.primaryFont = "Fonts\\ARIALN.TTF"

Theme.typography = {
  micro = { size = 9, outline = "" },
  caption = { size = 11, outline = "" },
  bodySmall = { size = 12, outline = "" },
  body = { size = 13, outline = "" },
  controlSmall = { size = 12, outline = "" },
  control = { size = 13, outline = "" },
  controlEmphasis = { size = 14, outline = "" },
  sectionTitle = { size = 17, outline = "" },
  panelTitle = { size = 24, outline = "" },
  windowTitle = { size = 20, outline = "" },
  brand = { size = 10, outline = "" },
  glyph = { size = 15, outline = "OUTLINE" },
  mono = { size = 12, outline = "" },
}

Theme.layout = {
  panelPadding = 18,
  sidebarWidth = 188,
  headerHeight = 60,
  navButtonHeight = 34,
  navButtonStep = 34,
  minWidth = 820, minHeight = 500,
  maxWidth = 1700, maxHeight = 1050,
  primaryTabHeight = 34,
  controlHeight = 26,
  sectionHeaderHeight = 24,
  sectionGap = 10,
  gridHeaderHeight = 26,
  gridRowHeight = 40,
  gridCellHeight = 40,
  gridCellGap = 0,
  gridInset = 10,
  dropdownWidth = 170,
  inputWidth = 90,
  sliderWidth = 130,
  scrollBarInset = 16,
  wheelStep = 42,
}

function Theme.ApplyTypography(fontString, role, outlineOverride)
  if not fontString or type(fontString.SetFont) ~= "function" then
    return
  end
  local definition = Theme.typography[role or "body"] or Theme.typography.body
  local outline = outlineOverride
  if outline == nil then
    outline = definition.outline
  end
  fontString:SetFont(definition.file or Theme.primaryFont, definition.size, outline or "")
end

local buttonStyles = {
  secondary = {
    normal = { "surfaceRaised", "border" },
    hover = { "surfaceHover", "borderFocus" },
    pressed = { "surfacePressed", "borderFocus" },
    text = "textSecondary",
    hoverText = "text",
  },
  primary = {
    normal = { "accentSoft", "accent" },
    hover = { "surfacePressed", "accentBright" },
    pressed = { "surfaceHover", "accentBright" },
    text = "text",
    hoverText = "text",
  },
  success = {
    normal = { "success", "successBorder" },
    hover = { "success", "text" },
    pressed = { "surfaceHover", "successBorder" },
    text = "text",
    hoverText = "text",
  },
  danger = {
    normal = { "danger", "dangerBorder" },
    hover = { "danger", "text" },
    pressed = { "surfaceHover", "dangerBorder" },
    text = "text",
    hoverText = "text",
  },
  ghost = {
    normal = { "transparent", "transparent" },
    hover = { "surfaceHover", "borderStrong" },
    pressed = { "surfacePressed", "borderFocus" },
    text = "textMuted",
    hoverText = "text",
  },
  ghostDanger = {
    normal = { "transparent", "transparent" },
    hover = { "danger", "dangerBorder" },
    pressed = { "surfacePressed", "dangerBorder" },
    text = "dangerBorder",
    hoverText = "text",
  },
  tab = {
    normal = { "transparent", "transparent" },
    hover = { "surface", "transparent" },
    pressed = { "surfaceHover", "transparent" },
    active = { "transparent", "transparent" },
    text = "textMuted",
    hoverText = "text",
    activeText = "accentBright",
  },
  navigation = {
    normal = { "transparent", "transparent" },
    hover = { "surface", "transparent" },
    pressed = { "surfaceHover", "transparent" },
    active = { "accentSoft", "transparent" },
    text = "textMuted",
    hoverText = "text",
    activeText = "text",
  },
}

local function ResolveColor(color)
  if type(color) == "string" then
    return Theme.colors[color] or Theme.colors.text
  end
  if type(color) == "table" then
    return color
  end
  return Theme.colors.text
end

local function SetRegionColor(region, method, color)
  if not region or type(region[method]) ~= "function" then
    return
  end
  local value = ResolveColor(color)
  region[method](region, value[1], value[2], value[3], value[4] == nil and 1 or value[4])
end

local function HideRegion(region)
  if region and region.SetAlpha then
    region:SetAlpha(0)
  end
end

local function HideTextureRegions(frame)
  if not frame or not frame.GetRegions then
    return
  end
  for _, region in ipairs({ frame:GetRegions() }) do
    if region and region.GetObjectType and region:GetObjectType() == "Texture" then
      HideRegion(region)
    end
  end
end

local function HideButtonStateTexture(button, fieldName, getterName)
  if not button then
    return
  end
  local texture = button[fieldName]
  if not texture and type(button[getterName]) == "function" then
    texture = button[getterName](button)
  end
  HideRegion(texture)
end

function Theme.GetColor(color)
  return ResolveColor(color)
end

function Theme.SetText(fontString, color)
  SetRegionColor(fontString, "SetTextColor", color)
end

function Theme.SetTexture(texture, color)
  SetRegionColor(texture, "SetVertexColor", color)
end

function Theme.SetBackdrop(frame, background, border)
  if not frame or not frame.SetBackdrop then
    return
  end
  frame:SetBackdrop(Theme.backdrop)
  SetRegionColor(frame, "SetBackdropColor", background or "surface")
  SetRegionColor(frame, "SetBackdropBorderColor", border or "border")
end

function Theme.StyleSurface(frame, background, border)
  Theme.SetBackdrop(frame, background or "surface", border or "border")
end

function Theme.CreateAccentLine(parent, height, color)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetTexture(WHITE_TEXTURE)
  line:SetHeight(height or 2)
  Theme.SetTexture(line, color or "accent")
  return line
end

local function EnsureFlatBox(owner, insets)
  if owner._sutFlatBox then
    return owner._sutFlatBox
  end

  insets = insets or {}
  local left = insets.left or 0
  local right = insets.right or 0
  local top = insets.top or 0
  local bottom = insets.bottom or 0
  local box = {}

  box.background = owner:CreateTexture(nil, "BACKGROUND", nil, -7)
  box.background:SetTexture(WHITE_TEXTURE)
  box.background:SetPoint("TOPLEFT", owner, "TOPLEFT", left, -top)
  box.background:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -right, bottom)

  box.top = owner:CreateTexture(nil, "BORDER")
  box.top:SetTexture(WHITE_TEXTURE)
  box.top:SetPoint("TOPLEFT", box.background, "TOPLEFT")
  box.top:SetPoint("TOPRIGHT", box.background, "TOPRIGHT")
  box.top:SetHeight(1)

  box.bottom = owner:CreateTexture(nil, "BORDER")
  box.bottom:SetTexture(WHITE_TEXTURE)
  box.bottom:SetPoint("BOTTOMLEFT", box.background, "BOTTOMLEFT")
  box.bottom:SetPoint("BOTTOMRIGHT", box.background, "BOTTOMRIGHT")
  box.bottom:SetHeight(1)

  box.left = owner:CreateTexture(nil, "BORDER")
  box.left:SetTexture(WHITE_TEXTURE)
  box.left:SetPoint("TOPLEFT", box.background, "TOPLEFT")
  box.left:SetPoint("BOTTOMLEFT", box.background, "BOTTOMLEFT")
  box.left:SetWidth(1)

  box.right = owner:CreateTexture(nil, "BORDER")
  box.right:SetTexture(WHITE_TEXTURE)
  box.right:SetPoint("TOPRIGHT", box.background, "TOPRIGHT")
  box.right:SetPoint("BOTTOMRIGHT", box.background, "BOTTOMRIGHT")
  box.right:SetWidth(1)

  owner._sutFlatBox = box
  return box
end

local function SetFlatBoxColors(owner, background, border)
  local box = owner and owner._sutFlatBox
  if not box then
    return
  end
  Theme.SetTexture(box.background, background)
  Theme.SetTexture(box.top, border)
  Theme.SetTexture(box.bottom, border)
  Theme.SetTexture(box.left, border)
  Theme.SetTexture(box.right, border)
end

function Theme.ApplyButtonState(button, state)
  if not button then
    return
  end
  local style = buttonStyles[button._sutButtonStyle or "secondary"] or buttonStyles.secondary
  local active = button._sutTabActive == true or button._sutNavigationActive == true
  local stateStyle = active and style.active or style[state or "normal"] or style.normal
  Theme.SetBackdrop(button, stateStyle[1], stateStyle[2])

  local fontString = button.GetFontString and button:GetFontString() or button.Text
  if active and style.activeText then
    Theme.SetText(fontString, style.activeText)
  elseif state == "hover" or state == "pressed" then
    Theme.SetText(fontString, style.hoverText or style.text)
  else
    Theme.SetText(fontString, style.text)
  end

  if button._sutActiveLine then
    button._sutActiveLine:SetShown(button._sutTabActive == true)
  end
  if button._sutNavigationLine then
    button._sutNavigationLine:SetShown(button._sutNavigationActive == true)
  end
  if button.Icon then
    local iconColor = active and "accentBright" or ((state == "hover" or state == "pressed") and "text" or button._sutIconColor or "textSecondary")
    Theme.SetTexture(button.Icon, iconColor)
  end
end

function Theme.StyleButton(button, styleKey)
  if not button then
    return
  end
  button._sutButtonStyle = styleKey or "secondary"
  Theme.ApplyButtonState(button, "normal")
  if button._sutButtonHooks then
    return
  end

  button._sutButtonHooks = true
  button:HookScript("OnEnter", function(self)
    Theme.ApplyButtonState(self, "hover")
  end)
  button:HookScript("OnLeave", function(self)
    Theme.ApplyButtonState(self, "normal")
  end)
  button:HookScript("OnMouseDown", function(self)
    Theme.ApplyButtonState(self, "pressed")
  end)
  button:HookScript("OnMouseUp", function(self)
    Theme.ApplyButtonState(self, self:IsMouseOver() and "hover" or "normal")
  end)
end

function Theme.StyleTab(button, active)
  if not button then
    return
  end
  button._sutTabActive = active == true
  if not button._sutActiveLine then
    button._sutActiveLine = Theme.CreateAccentLine(button, 2, "accentBright")
    button._sutActiveLine:SetPoint("BOTTOMLEFT")
    button._sutActiveLine:SetPoint("BOTTOMRIGHT")
  end
  Theme.StyleButton(button, "tab")
end

function Theme.StyleNavigationButton(button, active)
  if not button then
    return
  end
  button._sutNavigationActive = active == true
  if not button._sutNavigationLine then
    button._sutNavigationLine = Theme.CreateAccentLine(button, 2, "accent")
    button._sutNavigationLine:ClearAllPoints()
    button._sutNavigationLine:SetPoint("TOPLEFT")
    button._sutNavigationLine:SetPoint("BOTTOMLEFT")
    button._sutNavigationLine:SetWidth(2)
  end
  Theme.StyleButton(button, "navigation")
end

function Theme.StyleEditBox(input)
  if not input then
    return
  end
  HideTextureRegions(input)
  EnsureFlatBox(input, { top = 1, bottom = 1 })
  SetFlatBoxColors(input, "control", "border")
  Theme.SetText(input, "text")
  if input._sutEditHooks then
    return
  end

  input._sutEditHooks = true
  input:HookScript("OnEditFocusGained", function(self)
    SetFlatBoxColors(self, "surface", "borderFocus")
  end)
  input:HookScript("OnEditFocusLost", function(self)
    SetFlatBoxColors(self, "control", "border")
  end)
end

local function PaintToggle(check)
  local checked = check:GetChecked()
  local hover = check._sutHovered
  Theme.SetTexture(check._sutTrack, checked and (hover and "accentBright" or "accent")
    or (hover and "borderStrong" or "toggleTrackOff"))
  Theme.SetTexture(check._sutToggleKnob, checked and "toggleKnobOn" or "toggleKnobOff")
  check:SetAlpha(check:IsEnabled() and 1 or 0.4)
end

local function PositionKnob(check, x)
  local knob = check._sutToggleKnob
  knob:ClearAllPoints()
  knob:SetPoint("CENTER", check._sutTrack, "CENTER", x, 0)
end

function Theme.UpdateToggle(check, animate)
  PaintToggle(check)
  local x = check:GetChecked() and 9 or -9
  local slide = check._sutSlide
  if slide then slide:Stop() end
  if animate and slide then
    -- Settings refresh synchronously inside OnClick, before the click hook.
    PositionKnob(check, -x)
    check._sutTranslation:SetOffset(2 * x, 0)
    slide:Play()
  else
    PositionKnob(check, x)
  end
end

function Theme.StyleToggle(check)
  check._sutTrack = check:CreateTexture(nil, "ARTWORK")
  check._sutTrack:SetTexture(Theme.media .. "Pill")
  check._sutTrack:SetSize(38, 20)
  check._sutTrack:SetPoint("CENTER")
  local knob = check:CreateTexture(nil, "OVERLAY")
  check._sutToggleKnob = knob
  knob:SetTexture(Theme.media .. "Knob")
  knob:SetSize(14, 14)
  local slide = knob:CreateAnimationGroup()
  local move = slide:CreateAnimation("Translation")
  move:SetDuration(0.09)
  move:SetSmoothing("OUT")
  slide:SetScript("OnFinished", function()
    PositionKnob(check, check:GetChecked() and 9 or -9)
  end)
  check._sutSlide, check._sutTranslation = slide, move
  check:HookScript("OnClick", function(self) Theme.UpdateToggle(self, true) end)
  check:HookScript("OnShow", function(self) Theme.UpdateToggle(self) end)
  check:HookScript("OnEnter", function(self) self._sutHovered = true; PaintToggle(self) end)
  check:HookScript("OnLeave", function(self) self._sutHovered = false; PaintToggle(self) end)
  check:HookScript("OnEnable", PaintToggle)
  check:HookScript("OnDisable", PaintToggle)
  Theme.UpdateToggle(check)
end

local function GetNamedDropdownRegion(button, suffix, fieldName)
  if not button then
    return nil
  end
  if fieldName and button[fieldName] then
    return button[fieldName]
  end
  local name = button.GetName and button:GetName() or nil
  return name and _G[name .. suffix] or nil
end

local function StyleDropdownMenuButton(button)
  if not button then
    return
  end
  local fontString = button.GetFontString and button:GetFontString()
    or button.NormalText
    or GetNamedDropdownRegion(button, "NormalText")
  Theme.SetText(fontString, "text")

  local highlight = GetNamedDropdownRegion(button, "Highlight", "Highlight")
  if highlight then
    highlight:SetTexture(WHITE_TEXTURE)
    highlight:ClearAllPoints()
    highlight:SetPoint("TOPLEFT", button, "TOPLEFT", 3, 0)
    highlight:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 0)
    local hover = Theme.GetColor("surfaceHover")
    highlight:SetVertexColor(hover[1], hover[2], hover[3], 0.92)
  end

  local check = GetNamedDropdownRegion(button, "Check", "Check")
  if check then
    check:SetTexture(WHITE_TEXTURE)
    check:ClearAllPoints()
    check:SetPoint("LEFT", button, "LEFT", 4, 0)
    check:SetSize(3, 14)
    Theme.SetTexture(check, "accentBright")
  end
  HideRegion(GetNamedDropdownRegion(button, "UnCheck", "UnCheck"))
end

local function StyleDropdownMenuLevel(level)
  local list = _G["DropDownList" .. tostring(level)]
  if not list or not list:IsShown() then
    return
  end
  local name = list.GetName and list:GetName() or nil
  if not list._sutMenuStyled then
    list._sutMenuStyled = true
    HideTextureRegions(list)
    if name then
      HideRegion(_G[name .. "Backdrop"])
      HideRegion(_G[name .. "MenuBackdrop"])
    end
    HideRegion(list.Backdrop)
    HideRegion(list.MenuBackdrop)
    HideRegion(list.NineSlice)
    EnsureFlatBox(list, { left = 7, right = 7, top = 7, bottom = 7 })
  end
  SetFlatBoxColors(list, "canvasAlt", "borderStrong")
  local buttonCount = math.max(tonumber(list.numButtons) or 0, tonumber(UIDROPDOWNMENU_MAXBUTTONS) or 32)
  for index = 1, buttonCount do
    local button = name and _G[name .. "Button" .. index] or nil
    if button and button:IsShown() then
      StyleDropdownMenuButton(button)
    end
  end
end

function Theme.StyleVisibleDropdownMenus()
  for level = 1, 3 do
    StyleDropdownMenuLevel(level)
  end
end

function Theme.InstallDropdownMenuSkin()
  if Theme._dropdownMenuSkinInstalled or type(hooksecurefunc) ~= "function" or type(ToggleDropDownMenu) ~= "function" then
    return
  end
  Theme._dropdownMenuSkinInstalled = true
  hooksecurefunc("ToggleDropDownMenu", function()
    Theme.StyleVisibleDropdownMenus()
    if C_Timer and C_Timer.After then
      C_Timer.After(0, Theme.StyleVisibleDropdownMenus)
    end
  end)
end

local function ApplyDropdownState(dropdown, hovered)
  SetFlatBoxColors(dropdown, hovered and "surfaceRaised" or "control", hovered and "borderFocus" or "border")
  Theme.SetText(dropdown.Text, hovered and "text" or "textSecondary")
  Theme.SetTexture(dropdown._sutArrow, hovered and "accentBright" or "textMuted")
end

function Theme.StyleDropdown(dropdown)
  if not dropdown then
    return
  end
  Theme.InstallDropdownMenuSkin()
  if not dropdown._sutFlatBox then
    HideTextureRegions(dropdown)
    EnsureFlatBox(dropdown, { left = 16, right = 16, top = 5, bottom = 7 })
  end
  local button = dropdown.Button
  if button then
    HideButtonStateTexture(button, "NormalTexture", "GetNormalTexture")
    HideButtonStateTexture(button, "PushedTexture", "GetPushedTexture")
    HideButtonStateTexture(button, "DisabledTexture", "GetDisabledTexture")
    HideButtonStateTexture(button, "HighlightTexture", "GetHighlightTexture")
  end
  if not dropdown._sutArrow then
    dropdown._sutArrow = dropdown:CreateTexture(nil, "OVERLAY")
    dropdown._sutArrow:SetTexture(Theme.media .. "Chevron")
    dropdown._sutArrow:SetSize(10, 10)
    dropdown._sutArrow:SetPoint("RIGHT", dropdown, "RIGHT", -24, 1)
  end
  if dropdown.Text then
    Theme.ApplyTypography(dropdown.Text, "control")
    dropdown.Text:ClearAllPoints()
    dropdown.Text:SetPoint("LEFT", dropdown, "LEFT", 26, 1)
    dropdown.Text:SetPoint("RIGHT", dropdown, "RIGHT", -38, 1)
    dropdown.Text:SetJustifyH("LEFT")
    if dropdown.Text.SetWordWrap then
      dropdown.Text:SetWordWrap(false)
    end
  end
  ApplyDropdownState(dropdown, false)
  if button and not dropdown._sutDropdownHooks then
    dropdown._sutDropdownHooks = true
    button:HookScript("OnEnter", function()
      ApplyDropdownState(dropdown, true)
    end)
    button:HookScript("OnLeave", function()
      ApplyDropdownState(dropdown, false)
    end)
  end
end

local function StyleScrollButton(button, up)
  if not button then
    return
  end
  HideTextureRegions(button)
  button:SetSize(14, 14)
  if not button._sutChevron then
    local arrow = button:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture(Theme.media .. "Chevron")
    arrow:SetSize(10, 10)
    arrow:SetPoint("CENTER")
    if up then arrow:SetTexCoord(0, 1, 1, 0) end
    Theme.SetTexture(arrow, "textMuted")
    button._sutChevron = arrow
  end
end

function Theme.StyleScrollFrame(scrollFrame)
  if not scrollFrame then
    return
  end
  local scrollBar = scrollFrame.ScrollBar
  if not scrollBar and scrollFrame.GetChildren then
    for _, child in ipairs({ scrollFrame:GetChildren() }) do
      if child and child.GetThumbTexture then
        scrollBar = child
        break
      end
    end
  end
  if not scrollBar then
    return
  end

  scrollBar:SetWidth(14)
  HideRegion(scrollBar.Track)
  if not scrollBar._sutTrack then
    scrollBar._sutTrack = scrollBar:CreateTexture(nil, "BACKGROUND")
    scrollBar._sutTrack:SetTexture(WHITE_TEXTURE)
    scrollBar._sutTrack:SetPoint("TOP", 0, -15)
    scrollBar._sutTrack:SetPoint("BOTTOM", 0, 15)
    scrollBar._sutTrack:SetWidth(4)
  end
  Theme.SetTexture(scrollBar._sutTrack, "control")

  if scrollBar.Background then
    scrollBar.Background:SetTexture(WHITE_TEXTURE)
    Theme.SetTexture(scrollBar.Background, "canvas")
  end
  local thumb = scrollBar.GetThumbTexture and scrollBar:GetThumbTexture() or scrollBar.ThumbTexture
  if thumb then
    thumb:SetTexture(WHITE_TEXTURE)
    thumb:SetWidth(4)
    Theme.SetTexture(thumb, "textMuted")
  end
  StyleScrollButton(scrollBar.ScrollUpButton or scrollBar.UpButton, true)
  StyleScrollButton(scrollBar.ScrollDownButton or scrollBar.DownButton, false)
end
