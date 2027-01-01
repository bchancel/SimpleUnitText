local _, ns = ...

-- Options window shell: sidebar navigation, page header, top tabs and the
-- scrolling page host. Page content is registered by the PopUnitText_Options*
-- page modules through ConfigWindow:RegisterPage.

local Theme = ns.ui.Theme
local Widgets = ns.ui.Widgets
local Layout = Theme.layout

local ConfigWindow = ns.ui.ConfigWindow or {}
ns.ui.ConfigWindow = ConfigWindow

ConfigWindow.pageDefinitions = ConfigWindow.pageDefinitions or {}

local DEFAULT_PAGE = "general"
local TAB_TOP = 60
local CONTENT_TOP_WITH_TABS = 104
local CONTENT_TOP_NO_TABS = 86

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

-- Width of a page's scroll content, derived from the window's explicit size.
-- Anchored frames report 0 (or a stale size) until the client resolves their
-- rects, which is what left the settings grids in a single narrow column on
-- the first open; the window size is always known.
local function GetContentWidth()
  local frame = ConfigWindow.frame
  local windowWidth = frame and tonumber(frame:GetWidth()) or 0
  if windowWidth < 200 then
    windowWidth = tonumber(ns.DB:GetConfigWindowState().width) or 1000
  end
  -- window - sidebar (inset 1) - editor inset 1 - page host padding - page
  -- host right inset - scroll bar inset - content margin.
  local width = windowWidth - 1 - Layout.sidebarWidth - 1 - Layout.panelPadding - 14 - Layout.scrollBarInset - 6
  return math.max(400, math.floor(width))
end

local function GetScrollHeight(page, hasTabs)
  local height = tonumber(page.scroll:GetHeight()) or 0
  if height > 50 then
    return height
  end
  local frame = ConfigWindow.frame
  local windowHeight = frame and tonumber(frame:GetHeight()) or 0
  if windowHeight < 200 then
    windowHeight = tonumber(ns.DB:GetConfigWindowState().height) or 590
  end
  return windowHeight - 1 - (page.previewHeight or 0) - (hasTabs and CONTENT_TOP_WITH_TABS or CONTENT_TOP_NO_TABS) - 14
end

local function GetPageDefinition(key)
  for _, definition in ipairs(ConfigWindow.pageDefinitions) do
    if definition.key == key then
      return definition
    end
  end
  return nil
end

-- definition = { key, label, hint, icon, order, build = function(page) end }
-- build() fills page.sections = { { key, label, body, enabled = fn } } for a
-- tabbed page, or page.body for a single-view page. Bodies are Widgets stacks.
function ConfigWindow:RegisterPage(definition)
  local list = self.pageDefinitions
  for index, existing in ipairs(list) do
    if existing.key == definition.key then
      table.remove(list, index)
      break
    end
  end
  list[#list + 1] = definition
  table.sort(list, function(left, right)
    return (left.order or 100) < (right.order or 100)
  end)
end

--------------------------------------------------------------------------------
-- Page container
--------------------------------------------------------------------------------

local function CreatePage(host, definition)
  local page = CreateFrame("Frame", nil, host)
  page:SetAllPoints()
  page:Hide()
  page.definition = definition

  local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
  -- Let the template hide the bar when there is nothing to scroll.
  scroll.scrollBarHideable = true
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", -Layout.scrollBarInset, 0)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local current = self:GetVerticalScroll() or 0
    local maximum = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(maximum, current - (delta * Layout.wheelStep))))
  end)
  Theme.StyleScrollFrame(scroll)

  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(600, 400)
  scroll:SetScrollChild(content)

  page.scroll = scroll
  page.content = content

  function page:GetBodies()
    if self.sections then
      local bodies = {}
      for _, section in ipairs(self.sections) do
        bodies[#bodies + 1] = section.body
      end
      return bodies
    end
    return { self.body }
  end

  function page:IsSectionEnabled(section)
    return section and (section.enabled == nil or section.enabled() == true)
  end

  function page:GetActiveSection()
    if not self.sections then
      return nil
    end
    local fallback = self.sections[1]
    for _, section in ipairs(self.sections) do
      if section.key == self.activeSectionKey and self:IsSectionEnabled(section) then
        return section
      end
    end
    self.activeSectionKey = fallback and fallback.key or nil
    return fallback
  end

  function page:SetActiveSection(key)
    if self.activeSectionKey ~= key then
      self.activeSectionKey = key
      self.scroll:SetVerticalScroll(0)
    end
    ConfigWindow:Refresh()
  end

  function page:UpdateContentHeight()
    local body = self.activeBody
    local bodyHeight = (body and body:GetHeight() or 1) + 6
    local scrollHeight = GetScrollHeight(self, self.sections ~= nil and #self.sections > 0)
    local needsScroll = bodyHeight > scrollHeight + 1
    self.content:SetHeight(math.max(scrollHeight, bodyHeight))
    local scrollBar = self.scroll.ScrollBar
    if scrollBar then
      scrollBar:SetShown(needsScroll)
    end
    if not needsScroll then
      self.scroll:SetVerticalScroll(0)
    end
  end

  function page:ApplyContentWidth()
    local width = GetContentWidth()
    self.content:SetWidth(width)
    for _, body in ipairs(self:GetBodies()) do
      Widgets.SetLayoutWidth(body, width)
    end
    return width
  end

  function page:Refresh()
    if self.onRefresh then
      self:onRefresh()
    end
    local active = self.sections and self:GetActiveSection() or nil
    self.activeBody = active and active.body or self.body
    self:ApplyContentWidth()
    for _, body in ipairs(self:GetBodies()) do
      body:SetShown(body == self.activeBody)
    end
    if self.activeBody then
      self.activeBody:Refresh()
    end
    self:UpdateContentHeight()
  end

  local function UpdateContentWidth()
    page:ApplyContentWidth()
    if page.activeBody then
      Widgets.RelayoutTree(page.activeBody)
    end
    page:UpdateContentHeight()
  end
  page:SetScript("OnSizeChanged", UpdateContentWidth)

  definition.build(page)

  for _, body in ipairs(page:GetBodies()) do
    body:SetParent(content)
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -4)
    body:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -4)
    body.onHeightChanged = function()
      page:UpdateContentHeight()
    end
  end
  if page.sections and not page.activeSectionKey then
    page.activeSectionKey = page.sections[1] and page.sections[1].key
  end
  UpdateContentWidth()
  return page
end

--------------------------------------------------------------------------------
-- Window chrome
--------------------------------------------------------------------------------

local function CreateNavigationButton(parent, definition)
  local button = Widgets.CreateButton(parent, definition.label, Layout.sidebarWidth - 2, Layout.navButtonHeight, function()
    ConfigWindow:ShowPage(definition.key)
  end, "navigation")
  Theme.ApplyTypography(button.Text, "control")
  button.Text:ClearAllPoints()
  button.Text:SetPoint("LEFT", 42, 0)
  button.Text:SetJustifyH("LEFT")

  button.Icon = button:CreateTexture(nil, "ARTWORK")
  button.Icon:SetSize(16, 16)
  button.Icon:SetPoint("LEFT", 15, 0)
  button.Icon:SetTexture(Theme.media .. definition.icon)
  Theme.StyleNavigationButton(button, false)
  return button
end

-- Preserve the preferred zoom when a smaller display temporarily limits it.
local function FitWindow(frame)
  local state = ns.DB:GetConfigWindowState()
  local scale = ns.Clamp(tonumber(state.scale) or 1, 0.7, 1.3)
  local width, height = UIParent:GetWidth(), UIParent:GetHeight()
  if width > 0 and height > 0 then
    scale = math.min(scale, width / frame:GetWidth(), height / frame:GetHeight())
  end
  frame:SetScale(scale)
  if frame.editor then frame.editor.preview:Refresh() end
  frame.sidebar.zoom:SetText(math.floor(scale * 100 + 0.5) .. "%")
  ns.Anchors.Apply(frame, state)
end

local function CreateSidebar(frame)
  local sidebar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  sidebar:SetPoint("TOPLEFT", 1, -1)
  sidebar:SetPoint("BOTTOMLEFT", 1, 1)
  sidebar:SetWidth(Layout.sidebarWidth)
  Theme.StyleSurface(sidebar, "canvasAlt", "border")

  sidebar.brandMark = sidebar:CreateTexture(nil, "ARTWORK")
  sidebar.brandMark:SetTexture(Theme.media .. "Ring")
  sidebar.brandMark:SetSize(34, 34)
  sidebar.brandMark:SetPoint("TOPLEFT", 13, -13)
  Theme.SetTexture(sidebar.brandMark, "accent")
  sidebar.brandLetters = Widgets.CreateLabel(sidebar, "/PUT", "brand", "accentBright")
  sidebar.brandLetters:SetPoint("CENTER", sidebar.brandMark)
  sidebar.brandText = Widgets.CreateLabel(sidebar, ns.title, "windowTitle", "text")
  sidebar.brandText:SetPoint("LEFT", sidebar.brandMark, "RIGHT", 10, 0)

  local function Zoom(delta)
    local state = ns.DB:GetConfigWindowState()
    state.scale = delta and ns.Clamp(frame:GetScale() + delta, 0.7, 1.3) or 1
    FitWindow(frame)
  end
  Widgets.CreateLabel(sidebar, "UI Scale", "bodySmall", "textMuted"):SetPoint("BOTTOMLEFT", 14, 57)
  sidebar.zoom = Widgets.CreateButton(sidebar, "", 48, 24, function() Zoom() end, "ghost")
  Widgets.AddTooltip(sidebar.zoom, "Reset editor scale to 100%")
  sidebar.zoom:SetPoint("BOTTOMRIGHT", -42, 51)
  sidebar.smaller = Widgets.CreateIconButton(sidebar, "Minus", "Zoom out", 26, function() Zoom(-0.05) end)
  sidebar.smaller:SetPoint("RIGHT", sidebar.zoom, "LEFT", -3, 0)
  sidebar.larger = Widgets.CreateIconButton(sidebar, "Plus", "Zoom in", 26, function() Zoom(0.05) end)
  sidebar.larger:SetPoint("LEFT", sidebar.zoom, "RIGHT", 3, 0)

  sidebar.footerLine = Theme.CreateAccentLine(sidebar, 1, "border")
  sidebar.footerLine:SetPoint("BOTTOMLEFT", 16, 44)
  sidebar.footerLine:SetPoint("BOTTOMRIGHT", -16, 44)

  sidebar.version = Widgets.CreateLabel(sidebar, "", "caption", "textSecondary")
  sidebar.version:SetPoint("BOTTOMRIGHT", -18, 17)
  sidebar.version:SetJustifyH("RIGHT")
  local version = GetAddonVersion()
  sidebar.version:SetText(version and ("v" .. version) or "")

  -- Active scope + profile, on the same baseline as the version. Both
  -- anchors are bottom anchors: the previous "RIGHT" anchor stretched the
  -- label to the sidebar's vertical middle and pushed the text off the footer.
  sidebar.status = Widgets.CreateLabel(sidebar, "", "caption", "textMuted")
  sidebar.status:SetPoint("BOTTOMLEFT", 18, 17)
  sidebar.status:SetPoint("BOTTOMRIGHT", sidebar.version, "BOTTOMLEFT", -8, 0)
  sidebar.status:SetJustifyH("LEFT")
  if sidebar.status.SetWordWrap then
    sidebar.status:SetWordWrap(false)
  end
  return sidebar
end

local function CreateEditorHeader(frame)
  local editor = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  editor:SetPoint("TOPLEFT", frame.sidebar, "TOPRIGHT", 0, 0)
  editor:SetPoint("BOTTOMRIGHT", -1, 1)
  Theme.StyleSurface(editor, "canvas", "border")

  editor.glow = editor:CreateTexture(nil, "ARTWORK")
  editor.glow:SetTexture("Interface\\Buttons\\WHITE8x8")
  editor.glow:SetPoint("TOPLEFT", 1, -1)
  editor.glow:SetWidth(520)
  local accent = Theme.GetColor("accent")
  editor.glow:SetGradient("HORIZONTAL",
    CreateColor(accent[1], accent[2], accent[3], 0.13),
    CreateColor(accent[1], accent[2], accent[3], 0))

  editor.title = Widgets.CreateLabel(editor, "", "panelTitle", "text")
  editor.title:SetPoint("TOPLEFT", Layout.panelPadding, -10)

  editor.subtitle = Widgets.CreateLabel(editor, "", "bodySmall", "textMuted")
  editor.subtitle:SetPoint("TOPLEFT", Layout.panelPadding, -39)
  editor.subtitle:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -12, -39)
  editor.subtitle:SetWordWrap(false)

  editor.closeButton = Widgets.CreateIconButton(editor, "Close", "Close editor", 30, function()
    frame:Hide()
  end)
  editor.closeButton:SetPoint("TOPRIGHT", -10, -6)

  -- Lock HUD locks/unlocks every element window together.
  editor.lockToggle = Widgets.CreateToggle(editor, function(self)
    ns.DB:GetActiveProfile().hud.locked = self:GetChecked() == true
    Widgets.NotifyChanged()
  end)
  editor.lockToggle:SetPoint("RIGHT", editor.closeButton, "LEFT", -18, 0)
  editor.lockLabel = Widgets.CreateLabel(editor, "Lock HUD", "bodySmall", "textSecondary")
  editor.lockLabel:SetPoint("RIGHT", editor.lockToggle, "LEFT", -8, 0)

  editor.arrange = Widgets.CreateButton(editor, "Arrange HUD", 108, 28, function()
    ConfigWindow:StartArrange()
  end, "primary")
  editor.arrange:SetPoint("RIGHT", editor.lockLabel, "LEFT", -22, 0)

  editor.layoutButton = Widgets.CreateButton(editor, "Layout", 96, 28, function()
    ConfigWindow:ShowElementLayout(editor.preview.key)
  end)
  editor.layoutButton:SetPoint("RIGHT", editor.arrange, "LEFT", -10, 0)

  editor.tabs = {}
  editor.divider = Theme.CreateAccentLine(editor, 1, "border")

  editor.preview = ns.ui.Preview.Create(editor)
  editor.pageHost = CreateFrame("Frame", nil, editor)
  return editor
end

local function GetTab(editor, index)
  local tab = editor.tabs[index]
  if tab then
    return tab
  end
  tab = Widgets.CreateButton(editor, "", 100, Layout.primaryTabHeight, nil, "tab")
  Theme.ApplyTypography(tab.Text, "control")
  Theme.StyleTab(tab, false)
  editor.tabs[index] = tab
  return tab
end

function ConfigWindow:LayoutHeader(page)
  local editor = self.frame.editor
  local sections = page and page.sections or nil
  local active = page and page:GetActiveSection() or nil
  local previous

  for index, tab in ipairs(editor.tabs) do
    tab:Hide()
    tab:SetScript("OnClick", nil)
  end

  for index, section in ipairs(sections or {}) do
    local tab = GetTab(editor, index)
    local label = section.label or section.key
    tab:SetText(label)
    tab:SetSize(math.max(92, math.min(150, 34 + (#label * 8))), Layout.primaryTabHeight)
    tab:ClearAllPoints()
    if previous then
      tab:SetPoint("TOPLEFT", previous, "TOPRIGHT", 4, 0)
    else
      tab:SetPoint("TOPLEFT", Layout.panelPadding, -TAB_TOP)
    end
    local enabled = page:IsSectionEnabled(section)
    tab:SetEnabled(enabled)
    tab:SetAlpha(enabled and 1 or 0.38)
    Theme.StyleTab(tab, section == active)
    local key = section.key
    tab:SetScript("OnClick", function()
      page:SetActiveSection(key)
    end)
    tab:Show()
    previous = tab
  end

  local hasTabs = sections ~= nil and #sections > 0
  local dividerY = hasTabs and (TAB_TOP + Layout.primaryTabHeight) or (CONTENT_TOP_NO_TABS - 16)
  editor.glow:SetHeight(dividerY - 1)
  editor.divider:ClearAllPoints()
  editor.divider:SetPoint("TOPLEFT", 0, -dividerY)
  editor.divider:SetPoint("TOPRIGHT", 0, -dividerY)

  local contentTop = hasTabs and CONTENT_TOP_WITH_TABS or CONTENT_TOP_NO_TABS
  local preview = editor.preview
  preview:ClearAllPoints()
  preview:SetPoint("TOPLEFT", Layout.panelPadding, -contentTop)
  preview:SetPoint("TOPRIGHT", -14 - Layout.scrollBarInset - 6, -contentTop)
  page.previewHeight = preview:Layout(page)
  editor.layoutButton:SetShown(page.definition.key ~= "layout" and ns.Layout.IsElementKey(preview.key))
  contentTop = contentTop + page.previewHeight
  editor.pageHost:ClearAllPoints()
  editor.pageHost:SetPoint("TOPLEFT", Layout.panelPadding, -contentTop)
  editor.pageHost:SetPoint("BOTTOMRIGHT", -14, 14)
end

function ConfigWindow:Create()
  if self.frame then
    return self.frame
  end

  local windowState = ns.DB:GetConfigWindowState()
  local frame = CreateFrame("Frame", "SimpleUnitTextConfigWindow", UIParent, "BackdropTemplate")
  frame:SetSize(
    ns.Clamp(tonumber(windowState.width) or 1000, Layout.minWidth, Layout.maxWidth),
    ns.Clamp(tonumber(windowState.height) or 590, Layout.minHeight, Layout.maxHeight)
  )
  if frame.SetResizeBounds then
    frame:SetResizeBounds(Layout.minWidth, Layout.minHeight, Layout.maxWidth, Layout.maxHeight)
  end
  Theme.StyleSurface(frame, "canvas", "borderStrong")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetClampedToScreen(true)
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

  frame.sidebar = CreateSidebar(frame)
  frame.editor = CreateEditorHeader(frame)
  FitWindow(frame)
  frame:RegisterEvent("UI_SCALE_CHANGED")
  frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
  frame:SetScript("OnEvent", FitWindow)

  frame.resizeHandle = Widgets.CreateIconButton(frame, "Grip", "Drag to resize", 20)
  frame.resizeHandle:SetPoint("BOTTOMRIGHT", -2, 2)
  frame.resizeHandle:SetFrameLevel(frame:GetFrameLevel() + 40)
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
    FitWindow(frame)
  end)

  self.frame = frame
  self.pages = {}
  self.pageButtons = {}

  local groups = { general = "HUD", player = "Displays", profiles = "Settings" }
  local y = Layout.headerHeight
  for _, definition in ipairs(self.pageDefinitions) do
    local group = groups[definition.key]
    if group then
      local heading = Widgets.CreateLabel(frame.sidebar, group:upper(), "caption", "navigation")
      heading:SetPoint("TOPLEFT", 16, -y - 10)
      y = y + 32
    end
    local button = CreateNavigationButton(frame.sidebar, definition)
    button:SetPoint("TOPLEFT", 1, -y)
    y = y + Layout.navButtonStep
    self.pageButtons[definition.key] = button
  end

  -- Pages are built lazily the first time they are shown.
  self:ShowPage(ns.DB:GetCharacterRoot().ui.selectedPage or DEFAULT_PAGE)
  return frame
end

function ConfigWindow:GetPage(pageKey)
  local page = self.pages[pageKey]
  if page then
    return page
  end
  local definition = GetPageDefinition(pageKey)
  if not definition then
    return nil
  end
  page = CreatePage(self.frame.editor.pageHost, definition)
  self.pages[pageKey] = page
  return page
end

function ConfigWindow:ShowPage(pageKey)
  self:Create()
  if not GetPageDefinition(pageKey) then
    pageKey = GetPageDefinition(self.activePageKey) and self.activePageKey or DEFAULT_PAGE
  end
  self.activePageKey = pageKey
  ns.DB:GetCharacterRoot().ui.selectedPage = pageKey

  local active = self:GetPage(pageKey)
  for key, page in pairs(self.pages) do
    page:SetShown(page == active)
  end
  for key, button in pairs(self.pageButtons) do
    Theme.StyleNavigationButton(button, key == pageKey)
  end

  local definition = GetPageDefinition(pageKey)
  self.frame.editor.title:SetText(definition and definition.label or "")
  self.frame.editor.subtitle:SetText(definition and definition.hint or "")
  if active then
    active.scroll:SetVerticalScroll(0)
  end
  self:Refresh()
end

-- Sidebar footer: active scope and profile, e.g. "Global - Default".
function ConfigWindow.GetStatusText()
  local scope = ns.DB:GetActiveScope() == ns.PROFILE_SCOPE_CHARACTER and "Character" or "Global"
  return scope .. " - " .. tostring(ns.DB:GetActiveProfileName() or "")
end

function ConfigWindow:RefreshSecondaryTest()
  if not self.frame or not self.frame:IsShown() then return end
  local preview = self.frame.editor.preview
  if preview.key == "secondary" and preview.stage:IsShown() then
    preview.stage:Draw(preview, nil, nil, true)
  end
end

function ConfigWindow:Refresh()
  if not self.frame then
    return
  end

  local profile = ns.DB:GetActiveProfile()
  local editor = self.frame.editor
  editor.lockToggle:SetChecked(profile.hud.locked == true)
  Theme.UpdateToggle(editor.lockToggle)

  self.frame.sidebar.status:SetText(ConfigWindow.GetStatusText())

  local page = self.pages and self.pages[self.activePageKey]
  if page then
    -- Anchor the page host first so grids measure their real width.
    self:LayoutHeader(page)
    page:Refresh()
    editor.preview:Refresh()
    self:LayoutHeader(page)
    page:UpdateContentHeight()
  end
end

function ConfigWindow:Open(pageKey)
  self:Create()
  FitWindow(self.frame)
  if self:IsArranging() then
    self.arrangeBar.guides:Hide()
    self.arrangeBar:Hide()
    self.arrangeBar.before = nil
  end
  self.frame:Show()
  self:ShowPage(pageKey or self.activePageKey or DEFAULT_PAGE)
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
end

function ConfigWindow:IsOpen()
  return self:IsArranging() or (self.frame and self.frame:IsShown() == true or false)
end

--------------------------------------------------------------------------------
-- Blizzard Settings launcher
--------------------------------------------------------------------------------

local function CreateLauncherPanel()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then
    return
  end

  local panel = CreateFrame("Frame", "SimpleUnitTextSettingsLauncher", UIParent)
  panel.name = ns.title

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(ns.title)

  local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
  sub:SetText("Open the " .. ns.title .. " editor.")

  local button = Widgets.CreateButton(panel, "Open Config Window", 180, 26, function()
    ConfigWindow:Open()
  end, "primary")
  button:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)

  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
end

CreateLauncherPanel()
