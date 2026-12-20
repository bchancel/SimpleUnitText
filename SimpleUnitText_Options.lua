local _, ns = ...

-- Options window shell: sidebar navigation, page header, top tabs and the
-- scrolling page host. Page content is registered by the SimpleUnitText_Options*
-- page modules through ConfigWindow:RegisterPage.

local Theme = ns.ui.Theme
local Widgets = ns.ui.Widgets
local Layout = Theme.layout

local ConfigWindow = ns.ui.ConfigWindow or {}
ns.ui.ConfigWindow = ConfigWindow

ConfigWindow.pageDefinitions = ConfigWindow.pageDefinitions or {}

local DEFAULT_PAGE = "general"
local TAB_TOP = 88
local CONTENT_TOP_WITH_TABS = 138
local CONTENT_TOP_NO_TABS = 100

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
    windowWidth = tonumber(ns.DB:GetConfigWindowState().width) or 1100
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
    windowHeight = tonumber(ns.DB:GetConfigWindowState().height) or 700
  end
  return windowHeight - 1 - (hasTabs and CONTENT_TOP_WITH_TABS or CONTENT_TOP_NO_TABS) - 14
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
    local bodyHeight = (body and body:GetHeight() or 1) + 24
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
  local button = Widgets.CreateButton(parent, definition.label, Layout.sidebarWidth - 36, Layout.navButtonHeight, function()
    ConfigWindow:ShowPage(definition.key)
  end, "navigation")
  Theme.ApplyTypography(button.Text, "control")
  button.Text:ClearAllPoints()
  button.Text:SetPoint("LEFT", 46, 0)
  button.Text:SetJustifyH("LEFT")

  button.Icon = button:CreateTexture(nil, "ARTWORK")
  button.Icon:SetSize(18, 18)
  button.Icon:SetPoint("LEFT", 18, 0)
  button.Icon:SetTexture(definition.icon)
  button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  button.Icon:SetDesaturated(true)
  Theme.StyleNavigationButton(button, false)
  return button
end

local function CreateSidebar(frame)
  local sidebar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  sidebar:SetPoint("TOPLEFT", 1, -1)
  sidebar:SetPoint("BOTTOMLEFT", 1, 1)
  sidebar:SetWidth(Layout.sidebarWidth)
  Theme.StyleSurface(sidebar, "canvasAlt", "border")

  sidebar.brandMark = CreateFrame("Frame", nil, sidebar, "BackdropTemplate")
  sidebar.brandMark:SetSize(46, 36)
  sidebar.brandMark:SetPoint("TOPLEFT", 18, -17)
  Theme.StyleSurface(sidebar.brandMark, "accentSoft", "accent")
  sidebar.brandLetters = Widgets.CreateLabel(sidebar.brandMark, "/SUT", "brand", "accentBright")
  sidebar.brandLetters:SetPoint("CENTER", 0, 1)
  sidebar.brandLetters:SetJustifyH("CENTER")

  sidebar.brandText = Widgets.CreateLabel(sidebar, "SimpleUnitText", "windowTitle", "accentBright")
  sidebar.brandText:SetPoint("LEFT", sidebar.brandMark, "RIGHT", 10, 1)

  sidebar.accent = Theme.CreateAccentLine(sidebar, 2, "accent")
  sidebar.accent:SetPoint("TOPLEFT", 16, -Layout.headerHeight)
  sidebar.accent:SetPoint("TOPRIGHT", -16, -Layout.headerHeight)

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

  editor.title = Widgets.CreateLabel(editor, "", "panelTitle", "text")
  editor.title:SetPoint("TOPLEFT", Layout.panelPadding, -20)

  editor.subtitle = Widgets.CreateLabel(editor, "", "bodySmall", "textMuted")
  editor.subtitle:SetPoint("TOPLEFT", editor.title, "BOTTOMLEFT", 0, -7)

  editor.closeButton = Widgets.CreateButton(editor, "x", 28, 28, function()
    frame:Hide()
  end, "ghost")
  editor.closeButton:SetPoint("TOPRIGHT", -16, -14)
  Theme.ApplyTypography(editor.closeButton.Text, "glyph", "")

  -- Lock HUD locks/unlocks every element window together.
  editor.lockToggle = Widgets.CreateToggle(editor, function(self)
    ns.DB:GetActiveProfile().hud.locked = self:GetChecked() == true
    Widgets.NotifyChanged()
  end)
  editor.lockToggle:SetPoint("RIGHT", editor.closeButton, "LEFT", -18, 0)
  editor.lockLabel = Widgets.CreateLabel(editor, "Lock HUD", "bodySmall", "textSecondary")
  editor.lockLabel:SetPoint("RIGHT", editor.lockToggle, "LEFT", -8, 0)

  editor.tabs = {}
  editor.divider = Theme.CreateAccentLine(editor, 1, "borderStrong")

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
  editor.divider:ClearAllPoints()
  editor.divider:SetPoint("TOPLEFT", 0, -dividerY)
  editor.divider:SetPoint("TOPRIGHT", 0, -dividerY)

  local contentTop = hasTabs and CONTENT_TOP_WITH_TABS or CONTENT_TOP_NO_TABS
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

  frame.sidebar = CreateSidebar(frame)
  frame.editor = CreateEditorHeader(frame)

  frame.resizeHandle = Widgets.CreateButton(frame, "//", 24, 24, nil, "ghost")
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
  end)

  self.frame = frame
  self.pages = {}
  self.pageButtons = {}

  for index, definition in ipairs(self.pageDefinitions) do
    local button = CreateNavigationButton(frame.sidebar, definition)
    button:SetPoint("TOPLEFT", 18, -(Layout.headerHeight + 16) - ((index - 1) * Layout.navButtonStep))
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
    self:LayoutHeader(page)
  end
end

function ConfigWindow:Open(pageKey)
  self:Create()
  ns.Anchors.Apply(self.frame, ns.DB:GetConfigWindowState())
  self.frame:Show()
  self:ShowPage(pageKey or self.activePageKey or DEFAULT_PAGE)
  if ns.RefreshAddon then
    ns.RefreshAddon()
  end
end

function ConfigWindow:IsOpen()
  return self.frame and self.frame:IsShown() == true or false
end

--------------------------------------------------------------------------------
-- Blizzard Settings launcher
--------------------------------------------------------------------------------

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

  local button = Widgets.CreateButton(panel, "Open Config Window", 180, 26, function()
    ConfigWindow:Open()
  end, "primary")
  button:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -16)

  local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
  Settings.RegisterAddOnCategory(category)
end

CreateLauncherPanel()
