-- Run from the repository root with a Lua 5.1 interpreter.
-- Smoke test for the options window: builds every page against a minimal
-- widget mock and drives each settings control through its getter/setter.
-- It does not model layout, rendering, fonts or Blizzard dropdown internals.

local noop = function() end
local refreshCount = 0
local allFrames = {}

local methods = {}
local dataFields = { NormalTexture = true, PushedTexture = true, DisabledTexture = true, HighlightTexture = true }
local methodPrefixes = { "Set", "Get", "Enable", "Disable", "Register", "Unregister", "Clear", "Start", "Stop", "Raise", "Lower", "Add" }
local function widget(kind)
  local object = { kind = kind, scripts = {}, hooks = {}, shown = true, width = 0, height = 0, text = "", children = {} }
  allFrames[#allFrames + 1] = object
  return setmetatable(object, { __index = function(_, key)
    if methods[key] then return methods[key] end
    -- Unknown widget API methods are no-ops; data fields (Icon, Text, ...) stay nil.
    if type(key) == "string" and not dataFields[key] then
      for _, prefix in ipairs(methodPrefixes) do
        if key:sub(1, #prefix) == prefix then return noop end
      end
    end
    return nil
  end })
end

function methods:SetScript(name, fn) self.scripts[name] = fn; self.hooks[name] = nil end
function methods:GetScript(name) return self.scripts[name] end
function methods:HookScript(name, fn)
  self.hooks[name] = self.hooks[name] or {}
  table.insert(self.hooks[name], fn)
end
function methods:Fire(name, ...)
  if self.scripts[name] then self.scripts[name](self, ...) end
  for _, hook in ipairs(self.hooks[name] or {}) do hook(self, ...) end
end
function methods:SetShown(shown) self.shown = shown and true or false end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsShown() return self.shown end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetSize(width, height) self.width = width; self.height = height end
function methods:GetWidth() return (self.width and self.width > 0) and self.width or 760 end
function methods:GetHeight() return self.height or 0 end
function methods:SetFont(file, size, flags)
  self.font = { file, size, flags }
  return true
end
function methods:SetTextColor(...) self.color = { ... } end
function methods:SetText(text) self.text = text end
function methods:GetText() return self.text or "" end
function methods:SetChecked(checked) self.checked = checked and true or false end
function methods:GetChecked() return self.checked == true end
function methods:HasFocus() return false end
function methods:SetValue(value)
  self.value = value
  self:Fire("OnValueChanged", value, false)
end
function methods:GetValue() return self.value or 0 end
function methods:GetVerticalScroll() return 0 end
function methods:GetVerticalScrollRange() return 0 end
function methods:GetFrameLevel() return 1 end
function methods:GetFontString() return self.Text end
function methods:GetNormalTexture() return widget("Texture") end
function methods:GetPushedTexture() return widget("Texture") end
function methods:GetHighlightTexture() return widget("Texture") end
function methods:GetCheckedTexture() return widget("Texture") end
function methods:GetDisabledCheckedTexture() return widget("Texture") end
function methods:GetThumbTexture() return widget("Texture") end
function methods:GetRegions() return end
function methods:GetChildren() return end
function methods:IsEnabled() return self.enabled ~= false end
function methods:CreateAnimationGroup() return widget("AnimationGroup") end
function methods:CreateAnimation() return widget("Translation") end
function methods:Play() self.playing = true; self.plays = (self.plays or 0) + 1 end
function methods:Stop() self.playing = false end
function methods:IsMouseOver() return false end
function methods:GetName() return self.name end
function methods:GetObjectType() return self.kind end
function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function methods:CreateTexture() return widget("Texture") end
function methods:CreateFontString() return widget("FontString") end
function methods:HighlightText() end
function methods:SetParent(parent) self.parent = parent end
function methods:SetEnabled(enabled) self.enabled = enabled end

function CreateFrame(kind, name, parent, template)
  local frame = widget(kind)
  frame.name = name
  frame.parent = parent
  frame.template = template
  if template == "UICheckButtonTemplate" then
    frame.Text = widget("FontString")
  end
  if template == "UIPanelScrollFrameTemplate" then
    frame.ScrollBar = widget("Slider")
  end
  if template == "UIDropDownMenuTemplate" then
    frame.Text = widget("FontString")
    frame.Button = widget("Button")
  end
  if name then _G[name] = frame end
  return frame
end

UIParent = widget("Frame")
UIParent:SetSize(1600, 900)
function methods:SetScale(scale) self.scale = scale end
function methods:GetScale() return self.scale or 1 end
function methods:GetEffectiveScale() return self:GetScale() end
function methods:GetCenter() return self:GetWidth() / 2, self:GetHeight() / 2 end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ChatFontNormal = {}
UISpecialFrames = {}
function hooksecurefunc() end
function CreateColor(...) return { ... } end
function ToggleDropDownMenu() end
function InCombatLockdown() return false end
function UnitClass() return "Rogue", "ROGUE", 4 end
function GetNumSpecializationsForClassID() return 3 end
function GetSpecializationInfoForClassID(_, index) return 259 + index, "Spec" .. index end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return 259 end
C_AddOns = { GetAddOnMetadata = function() return "test" end }
C_Timer = { After = function(_, fn) fn() end }
time = os.time
local printed = {}
print = function(message) printed[#printed + 1] = tostring(message) end

-- UIDropDownMenu stubs: record the initializer so tests can choose entries.
local menuButtons
function UIDropDownMenu_SetWidth(frame, width) frame.width = width + 50 end
function UIDropDownMenu_Initialize(frame, initializer) frame.initializer = initializer end
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_AddButton(info) menuButtons[#menuButtons + 1] = info end
function UIDropDownMenu_SetSelectedValue(frame, value) frame.selectedValue = value end
function UIDropDownMenu_SetText(frame, text) frame.text = text end

local function OpenMenu(dropdown)
  menuButtons = {}
  dropdown.initializer(dropdown, 1)
  return menuButtons
end

local function eq(actual, expected, message)
  assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local ns = {}
for _, file in ipairs({
  "PopUnitText.lua",
  "PopUnitText_Features.lua",
  "PopUnitText_UITheme.lua", "PopUnitText_Fonts.lua",
  "PopUnitText_Snap.lua",
  "PopUnitText_Layout.lua",
  "PopUnitText_Formats.lua",
  "PopUnitText_Visibility.lua",
  "PopUnitText_DB.lua",
  "PopUnitText_Anchors.lua",
  "PopUnitText_Curves.lua",
  "PopUnitText_Export.lua",
}) do
  assert(loadfile(file))("PopUnitText", ns)
end
ns.secondaryResourceEntries = {
  { key = "AUTO", label = "Automatic" },
  { key = "COMBO_POINTS", label = "Combo Points" },
}
assert(loadfile("PopUnitText_SecondaryGraphics.lua"))("PopUnitText", ns)
ns.RefreshAddon = function() refreshCount = refreshCount + 1 end
local addonCalls = {}
ns.Addon = {
  IsSecondaryTestRunning = function(self) return self.testing == true end,
  SetSecondaryTest = function(self, enabled) self.testing = enabled; self.progress = enabled and 0 or nil end,
  GetSecondaryTestProgress = function(self) return self.progress end,
  ResetPositions = function() addonCalls[#addonCalls + 1] = "reset" end,
  DetachElement = function(_, key) addonCalls[#addonCalls + 1] = "detach:" .. key; return true end,
  ResetElementPosition = function(_, key) addonCalls[#addonCalls + 1] = "resetElement:" .. key; return true end,
}

-- Every options module must load in TOC order.
local toc = assert(io.open("PopUnitText.toc", "r"))
local optionFiles = {}
for line in toc:lines() do
  line = line:gsub("%s+$", "")
  if line:match("^PopUnitText_UIWidgets") or line:match("^PopUnitText_Options") or line:match("^PopUnitText_ProfilesUI") then
    optionFiles[#optionFiles + 1] = line
  end
end
toc:close()
assert(#optionFiles >= 3, "options modules listed in TOC")
for _, file in ipairs(optionFiles) do
  assert(loadfile(file))("PopUnitText", ns)
end

local window = ns.ui.ConfigWindow
local Widgets = ns.ui.Widgets
window:Open()
assert(window:IsOpen(), "window opens")
eq(window.activePageKey, "general", "default page")

local expectedPages = { "general", "layout", "player", "target", "secondary", "profiles", "import_export" }
eq(#window.pageDefinitions, #expectedPages, "registered page count")
for index, key in ipairs(expectedPages) do
  eq(window.pageDefinitions[index].key, key, "page order " .. index)
end

-- Collect every grid entry of a page (all tabs).
local function PageEntries(page)
  local entries = {}
  local function Walk(item)
    if item.entries then
      for _, entry in ipairs(item.entries) do
        entries[#entries + 1] = entry
      end
    end
    for _, child in ipairs(item.items or {}) do
      Walk(child)
    end
  end
  for _, body in ipairs(page:GetBodies()) do
    Walk(body)
  end
  return entries
end

local function FindEntry(page, label)
  for _, entry in ipairs(PageEntries(page)) do
    if entry.def.label == label then
      return entry
    end
  end
  error("entry not found: " .. label)
end

local function ShowEverything(page)
  for _, section in ipairs(page.sections or { {} }) do
    if section.key then
      page:SetActiveSection(section.key)
    end
  end
end

-- Visit every page and tab; refresh must succeed for all of them.
for _, key in ipairs(expectedPages) do
  window:ShowPage(key)
  local page = window.pages[key]
  assert(page, "page built: " .. key)
  ShowEverything(page)
end

local profile = ns.DB:GetActiveProfile()

-- Toggle -> profile.
window:ShowPage("general")
local general = window.pages.general
local showTargetHP = FindEntry(general, "Show Target Health")
showTargetHP.control:SetChecked(false)
showTargetHP.control:Fire("OnClick")
eq(profile.visibility.showTargetHP, false, "toggle writes profile")
assert(showTargetHP.control._sutSlide.playing, "click slides toggle knob")
showTargetHP.control._sutSlide:Fire("OnFinished")
assert(window.frame.editor.closeButton.Icon, "editor close glyph")
assert(refreshCount > 0, "toggle refreshes HUD")

-- Sidebar footer shows scope + profile next to the version.
window:Refresh()
eq(window.frame.sidebar.status:GetText(), "Global - Default", "footer shows scope and profile")
assert(window.frame.sidebar.version:GetText():find("v", 1, true), "footer keeps the version")

-- Grids get the window-derived content width (two columns on first open).
local page = window.pages.general
assert(page.content.width >= 700, "content width from window size: " .. tostring(page.content.width))
assert(page.activeBody.items[1]._sutLayoutWidth == page.content.width, "grid receives layout width")

-- Resizing and zoom affect the editor only. Screen fitting is temporary.
local frame, sidebar = window.frame, window.frame.sidebar
local hudScale = profile.hud.scale
sidebar.smaller:Fire("OnClick")
eq(frame:GetScale(), 0.95, "zoom out")
eq(profile.hud.scale, hudScale, "zoom leaves HUD scale alone")
local placement = {}
ns.Anchors.SaveToScreenCenter(frame, placement)
eq(placement.x, math.floor(frame.width / 2 - 800 / 0.95 + 0.5), "scaled center X")
eq(placement.y, math.floor(frame.height / 2 - 450 / 0.95 + 0.5), "scaled center Y")
sidebar.zoom:Fire("OnClick")
eq(frame:GetScale(), 1, "reset zoom")
UIParent:SetSize(800, 600)
frame:Fire("OnEvent", "DISPLAY_SIZE_CHANGED")
eq(frame:GetScale(), 800 / frame.width, "fit screen")
UIParent:SetSize(1600, 900)
frame:Fire("OnEvent", "UI_SCALE_CHANGED")
eq(frame:GetScale(), 1, "restore preferred zoom")
page:SetActiveSection("visibility")
local savedWidth = frame.width
frame:SetWidth(820)
window:Refresh()
eq(page.activeBody.items[1].entries[7].cell.width, math.floor(page.content.width / 2), "odd control keeps first column width")
local narrow = page.activeBody.items[1].entries[1].cell.width
assert(narrow >= 280 and narrow < 300, "compact two-column grid")
frame:SetWidth(1440)
window:Refresh()
local wide = page.activeBody.items[1].entries[1].cell.width
eq(page.activeBody.items[1].entries[7].cell.width, wide, "wide grid keeps last control aligned")
assert(wide >= 380 and wide < 410, "wide three-column grid")
frame:SetWidth(savedWidth)
window:Refresh()

-- Scroll bar hides when the content fits.
page:UpdateContentHeight()
eq(page.scroll.ScrollBar.shown, false, "scroll bar hidden when content fits")
page.activeBody.height = 5000
page:UpdateContentHeight()
eq(page.scroll.ScrollBar.shown, true, "scroll bar shown when content overflows")
page.activeBody.height = 1
page:UpdateContentHeight()

-- Fade rules write the visibility section.
local combatAlpha = FindEntry(general, "In Combat %")
combatAlpha.input:SetText("40")
combatAlpha.input:Fire("OnEnterPressed")
eq(profile.visibility.combatAlpha, 0.4, "combat alpha stored as fraction")

general:SetActiveSection("style")
local preview = frame.editor.preview
local sharedPath = "Interface\\AddOns\\Example\\Rounded.ttf"
function LibStub(name)
  eq(name, "LibSharedMedia-3.0", "optional font library")
  return { HashTable = function()
    return { Rounded = sharedPath, Duplicate = "fonts/FRIZQT__.ttf" }
  end }
end
local globalFont = FindEntry(general, "Global Font")
globalFont.control:Fire("OnClick")
local picker = Widgets.fontDialog
eq(#picker.items, 9, "shared media adds one distinct face")
assert(picker.rows[1].mark.shown and picker.rows[2].mark.shown, "standard and matching face marked")
picker.search:SetText("ound")
picker.search:Fire("OnTextChanged")
eq(#picker.matches, 1, "font name search")
picker.rows[1]:Fire("OnEnter")
eq(picker.preview.value.font[1], sharedPath, "try font on hover")
eq(profile.hud.fontFile, "STANDARD", "hover does not change settings")
picker.rows[1]:Fire("OnLeave")
eq(picker.preview.value.font[1], STANDARD_TEXT_FONT, "leave restores sample")
picker.rows[1]:Fire("OnClick")
eq(profile.hud.fontFile, sharedPath, "global choice")
eq(preview.stage.value.font[1], sharedPath, "pinned preview refreshes")
preview.toggle:Fire("OnClick")
eq(preview.stage.shown, false, "preview collapsed")
eq(ns.DB:GetConfigWindowState().previewCollapsed, true, "collapse saved in window state")
preview.toggle:Fire("OnClick")
eq(preview.stage.shown, true, "preview restored")
local shadow = FindEntry(general, "Font Shadow")
shadow.control:SetChecked(true)
shadow.control:Fire("OnClick")
eq(profile.hud.fontShadow, true, "font shadow toggle")
local statusToggle = FindEntry(general, "Dead / Ghost / Offline")
statusToggle.control:SetChecked(true)
statusToggle.control:Fire("OnClick")
eq(profile.hud.statusText, true, "status text toggle")

-- Lock HUD writes the single account-wide lock.
window.frame.editor.lockToggle:SetChecked(true)
window.frame.editor.lockToggle:Fire("OnClick")
eq(profile.hud.locked, true, "lock HUD")
local previousX, previousSecondary = profile.elements.playerHealth.x, profile.secondary.y
local previousSnap = profile.hud.snap
frame.editor.arrange:Fire("OnClick")
assert(window:IsArranging() and window:IsOpen() and not frame:IsShown(), "toolbar replaces window")
local bar = window.arrangeBar
profile.elements.playerHealth.x = 901
profile.secondary.y = 902
bar.snap:SetChecked(not previousSnap)
bar.snap:Fire("OnClick")
eq(profile.hud.snap, not previousSnap, "toolbar snap")
bar.cancel:Fire("OnClick")
eq(profile.elements.playerHealth.x, previousX, "cancel restores position")
eq(profile.secondary.y, previousSecondary, "cancel restores class position")
eq(profile.hud.snap, previousSnap, "cancel restores snap")
assert(frame:IsShown() and not bar.guides:IsShown(), "return to editor")
frame.editor.arrange:Fire("OnClick")
profile.elements.playerHealth.x = 903
bar.done:Fire("OnClick")
eq(profile.elements.playerHealth.x, 903, "commit placement")
eq(profile.hud.locked, true, "arrangement preserves lock")
profile.elements.playerHealth.x = previousX
window.frame.editor.lockToggle:SetChecked(false)
window.frame.editor.lockToggle:Fire("OnClick")
eq(profile.hud.locked, false, "unlock HUD")

-- Layout page edits per-element anchors.
window:ShowPage("layout")
local layout = window.pages.layout
local scale = FindEntry(layout, "HUD Scale %")
scale.input:SetText("150")
scale.input:Fire("OnEnterPressed")
eq(profile.hud.scale, 1.5, "hud scale stored as factor")

local selector = FindEntry(layout, "Edit Element")
local function SelectElement(key)
  for _, info in ipairs(OpenMenu(selector.control)) do
    if info.value == key then info.func() end
  end
end
SelectElement("targetPower")
local anchorTo = FindEntry(layout, "Anchor To")
local offered = {}
for _, info in ipairs(OpenMenu(anchorTo.control)) do offered[info.value] = true end
assert(offered.UIParent and offered.PlayerFrame and offered.CUSTOM, "blizzard / screen anchors offered")
assert(offered.playerHealth and not offered.targetPower, "other elements offered, self excluded")

-- Anchor choices that would close a loop are not offered.
SelectElement("playerHealth")
offered = {}
for _, info in ipairs(OpenMenu(anchorTo.control)) do offered[info.value] = true end
eq(offered.targetHealth, nil, "descendant not offered as anchor (cycle)")
eq(offered.UIParent, true, "screen offered for root")

local offsetX = FindEntry(layout, "Offset X")
offsetX.input:SetText("42")
offsetX.input:Fire("OnEnterPressed")
eq(profile.elements.playerHealth.x, 42, "offset writes element anchor")

local bg = FindEntry(layout, "Background %")
bg.input:SetText("50")
bg.input:Fire("OnEnterPressed")
eq(profile.elements.playerHealth.bgAlpha, 0.5, "background percent stored as alpha")

local custom = FindEntry(layout, "Custom Global")
window:Refresh()
eq(custom.visible, false, "custom global hidden by default")
for _, info in ipairs(OpenMenu(anchorTo.control)) do
  if info.value == "CUSTOM" then info.func() end
end
eq(profile.elements.playerHealth.relativeTo, "CUSTOM", "dropdown writes anchor target")
eq(custom.visible, true, "custom global shown for CUSTOM anchor")

-- Secondary element edits the class-layer secondary section.
SelectElement("secondary")
local windowWidth = FindEntry(layout, "Window Width")
eq(windowWidth.visible, true, "secondary size shown")
windowWidth.input:SetText("20")
windowWidth.input:Fire("OnEnterPressed")
eq(profile.secondary.width, 90, "secondary width clamps to 90")

-- Detach / reset buttons call the runtime.
SelectElement("playerPower")
for _, entry in ipairs(PageEntries(layout)) do
  if entry.def.kind == "actions" then
    for _, button in ipairs(entry.control.buttons) do button:Fire("OnClick") end
  end
end
eq(addonCalls[#addonCalls - 1], "detach:playerPower", "detach called for selected element")
eq(addonCalls[#addonCalls], "resetElement:playerPower", "reset called for selected element")

-- Format presets are dropdowns fed by the preset registry.
window:ShowPage("target")
local target = window.pages.target
local formats = {}
for _, entry in ipairs(PageEntries(target)) do
  if entry.def.label == "Text Format" then formats[#formats + 1] = entry end
end
eq(#formats, 2, "target health + power format dropdowns")
local presetValues = {}
for _, info in ipairs(OpenMenu(formats[1].control)) do presetValues[#presetValues + 1] = info.value end
eq(#presetValues, 7, "seven health presets")
for _, info in ipairs(OpenMenu(formats[1].control)) do
  if info.value == "CURRENT_MAX" then info.func() end
end
eq(profile.elements.targetHealth.format, "CURRENT_MAX", "format preset written to element")
local nameWidth = FindEntry(target, "Max Width")
nameWidth.input:SetText("10")
nameWidth.input:Fire("OnEnterPressed")
eq(profile.elements.targetName.maxWidth, 40, "name width clamps")

-- Player power override editing goes through the saved override tables.
window:ShowPage("player")
local player = window.pages.player
player:SetActiveSection("health")
preview.levels[1]:Fire("OnClick")
eq(preview.stage.value.text, "20", "low sample")
preview.levels[3]:Fire("OnClick")
eq(preview.stage.value.text, "100", "full sample")
preview.levels[2]:Fire("OnClick")
local healthFont = FindEntry(player, "Font")
eq(healthFont.control.Text.text, "Default (Rounded)", "inherited font labelled")
healthFont.control:Fire("OnClick")
eq(picker.rows[1].choice, "DEFAULT", "section offers inheritance")
assert(picker.rows[1].mark.shown and picker.rows[3].mark.shown, "default and shared face marked")
picker.rows[2]:Fire("OnClick")
eq(preview.stage.value.font[1], STANDARD_TEXT_FONT, "explicit standard overrides global")
healthFont.control:Fire("OnClick")
picker.rows[1]:Fire("OnClick")
eq(preview.stage.value.font[1], sharedPath, "default follows global again")
local healthSize = FindEntry(player, "Size")
healthSize.slider:Fire("OnValueChanged", 39, true)
eq(preview.stage.value.font[2], 39, "preview follows slider before release")
profile.player.hpColorMode = "FIXED"
profile.player.hpFixedColor = ns.MakeColor(0.3, 0.4, 0.5, 0.6)
window:Refresh()
eq(preview.stage.value.color[4], 0.6, "preview uses fixed opacity")
player:SetActiveSection("power")
local powerType = FindEntry(player, "Power Type")
for _, info in ipairs(OpenMenu(powerType.control)) do
  if info.value == "ENERGY" then info.func() end
end
local useOverride = FindEntry(player, "Use Override")
eq(useOverride.visible, true, "override toggle shown for a power type")
useOverride.control:SetChecked(true)
useOverride.control:Fire("OnClick")
assert(profile.player.powerOverrides.ENERGY, "energy override created")
eq(profile.player.powerOverrides.ENERGY.enabled, true, "energy override enabled")

local sizeEntries = {}
for _, entry in ipairs(PageEntries(player)) do
  if entry.def.label == "Size" then sizeEntries[#sizeEntries + 1] = entry end
end
local powerSize = sizeEntries[2]
powerSize.input:SetText("30")
powerSize.input:Fire("OnEnterPressed")
eq(profile.player.powerOverrides.ENERGY.textStyle.size, 30, "power text size writes override")
eq(preview.stage.value.font[2], 30, "preview follows selected override")

-- Color mode switch reveals the curve editor and stops stay within limits.
local colorModes = {}
for _, entry in ipairs(PageEntries(player)) do
  if entry.def.label == "Color Mode" then colorModes[#colorModes + 1] = entry end
end
for _, info in ipairs(OpenMenu(colorModes[1].control)) do
  if info.value == "CURVE" then info.func() end
end
eq(profile.player.hpColorMode, "CURVE", "health color mode")

-- Shields tab.
player:SetActiveSection("shields")
local healAbsorb = FindEntry(player, "Show Heal Absorbs")
healAbsorb.control:SetChecked(true)
healAbsorb.control:Fire("OnClick")
eq(profile.elements.playerAbsorb.showHealAbsorb, true, "heal absorb toggle")

-- Secondary tabs are disabled until the feature is enabled.
window:ShowPage("secondary")
local secondary = window.pages.secondary
secondary:SetActiveSection("style")
eq(secondary.activeSectionKey, "general", "disabled tab falls back to general")
local enable = FindEntry(secondary, "Show Secondary Resource")
enable.control:SetChecked(true)
enable.control:Fire("OnClick")
eq(profile.secondary.enabled, true, "secondary enabled")
local unspent = FindEntry(secondary, "Show Unspent Points Outside Cat Form")
local inactive = FindEntry(secondary, "Hide When Inactive / Wrong Form")
inactive.def.set(true)
window:Refresh()
eq(unspent.visible, false, "rogue has no form exception")
local oldClass = UnitClass
UnitClass = function() return "Druid", "DRUID", 11 end
window:Refresh()
eq(unspent.visible, true, "druid auto combo exception")
unspent.def.set(true)
eq(profile.secondary.showUnspentComboPoints, true, "unspent setting stored")
inactive.def.set(false)
window:Refresh()
eq(unspent.visible, false, "exception hidden when inactive rule disabled")
UnitClass = oldClass
eq(profile.visibility.showSecondary, true, "secondary visible")
secondary:SetActiveSection("style")
eq(#secondary.sections, 2, "General and Style only")
eq(secondary.activeSectionKey, "style", "merged Style tab available")
eq(frame.editor.layoutButton.shown, true, "secondary shortcut visible")
local mode = FindEntry(secondary, "Mode")
local resourceSelector = FindEntry(secondary, "Resource")
eq(mode.visible, true, "resource color on Style")
eq(mode.grid, resourceSelector.grid, "resource and mode share a grid")
eq(mode.divider.shown, true, "mode next to resource by default")
eq(mode.grid.hint, nil, "no redundant resource hint")
eq(FindEntry(secondary, "Font").visible, true, "font on Style")
local graphicsSettings = profile.secondary.graphics
local function SetGraphics(key, value) graphicsSettings[key] = value; window:Refresh() end
local style = FindEntry(secondary, "Style")
eq(style.grid.hint, nil, "no test fill subtext")
local styleMenu = OpenMenu(style.control)
eq(#styleMenu, 8, "text and seven graphic styles")
styleMenu[8].func(styleMenu[8])
eq(graphicsSettings.style, "ARC", "style saved in the class layer")
assert(preview.stage.artHeight > 0, "independent graphics preview")
eq(FindEntry(secondary, "Arc Radius").visible, true, "arc radius shown for the arc")
eq(FindEntry(secondary, "Width %").visible, false, "orbs keep their shape")
SetGraphics("style", "ORBS")
eq(FindEntry(secondary, "Empty Color").cell.width, style.cell.width, "empty color stays compact")
do
  local function choose(label, key)
    for _, info in ipairs(OpenMenu(FindEntry(secondary, label).control)) do
      if info.value == key then info.func(); return end
    end
    error("Missing " .. label .. " option " .. key)
  end
  choose("Resource", "COMBO_POINTS")
  local spec = FindEntry(secondary, "Spec")
  local filters = OpenMenu(spec.control)
  eq(filters[2].value, "DRUID", "all druid filter")
  eq(filters[3].value, "ROGUE", "all rogue filter")
  local original = ns.DB:GetClassProfile("DRUID")
  choose("Spec", "DRUID")
  eq(ns.DB:GetClassProfile("DRUID"), original, "browsing leaves foreign class alone")
  choose("Mode", "BREAKPOINTS")
  local druid = ns.DB:GetClassProfile("DRUID").secondary.colorSpecOverrides.COMBO_POINTS.DRUID
  eq(druid.useBreakpoints, true, "foreign class receives edits")
  eq(druid.enabled, false, "editing does not enable overrides")
  eq(FindEntry(secondary, "First Point").visible, true, "fixed breakpoints expose swatches")
  choose("Change Color", "STEP")
  choose("Mode", "CURVE")
  eq(druid.pointBehavior, "STEP", "behavior independent of source")
  eq(FindEntry(secondary, "First Point").visible, false, "curve hides breakpoints")
  local curve = mode.grid._sutParentStack.items[2]
  eq(curve.ticks[2].text, "2 CP  40%", "five point scale")
  eq(curve.rows[2].points.text, "1.75 / 5 CP", "stop in points")
  ns.Addon.GetComboPointMax = function() return 7 end
  choose("Spec", "ROGUE")
  choose("Mode", "CURVE")
  eq(curve.ticks[7].text, "7 CP  100%", "uses public cap")
  choose("Change Color", "COUNT")
  eq(profile.secondary.colorSpecOverrides.COMBO_POINTS.ROGUE.pointBehavior, "COUNT", "current class edited")
  choose("Resource", "CHI")
  eq(spec.def.get(), "ALL", "class filter cleared")
  choose("Resource", "DEFAULT")
  ns.Addon.GetComboPointMax = nil
end
SetGraphics("style", "BLOCKS")
eq(FindEntry(secondary, "Arc Radius").visible, false, "arc radius hidden otherwise")
eq(FindEntry(secondary, "Width %").visible, true, "blocks can stretch")
eq(FindEntry(secondary, "First Point").visible, false, "fill colors hidden while off")
SetGraphics("fillColorMode", "STEP")
eq(FindEntry(secondary, "First Point").visible, true, "fill colors shown when used")
eq(FindEntry(secondary, "Flash Color").visible, false, "flash color hidden while off")
SetGraphics("flashFull", true)
eq(FindEntry(secondary, "Flash Color").visible, true, "flash color shown when used")
preview.toggle:Fire("OnClick")
FindEntry(secondary, "Preview").control:Fire("OnClick")
eq(ns.Addon.testing, true, "test fill starts")
eq(FindEntry(secondary, "Preview").control.Text.text, "Stop Test", "button offers to stop")

eq(preview.stage.shown, true, "test opens collapsed preview")
eq(preview.stage.value.text, "0", "test starts empty in preview")
eq(preview.levels[1].enabled, false, "sample controls disabled during test")
local flash, plays
for _, region in ipairs(allFrames) do
  if region.kind == "AnimationGroup" and region.playing then
    flash, plays = region, region.plays
  end
end
assert(flash, "flash animation playing")
ns.Addon.progress = 0.4
window:RefreshSecondaryTest()
eq(preview.stage.value.text, "2", "test advances preview")
local updatedBars = 0
for _, region in ipairs(allFrames) do
  if region.kind == "StatusBar" and region.shown and region.value == 2 then updatedBars = updatedBars + 1 end
end
eq(updatedBars, 10, "five fill and five flash bars receive the test value")
ns.Addon.progress = 1
window:RefreshSecondaryTest()
eq(preview.stage.value.text, "5", "test reaches full in preview")
eq(flash.plays, plays, "ticks do not restart full animation")
FindEntry(secondary, "Preview").control:Fire("OnClick")
eq(preview.stage.value.text, "3", "stop restores manual sample")
eq(preview.levels[1].enabled, true, "manual sample controls restored")
FindEntry(secondary, "Preview").control:Fire("OnClick")
styleMenu[1].func()
eq(ns.Addon.testing, false, "text only stops hidden test")
frame.editor.layoutButton:Fire("OnClick")
eq(window.activePageKey, "layout", "direct navigation to layout")
eq(window.pages.layout.previewKey(), "secondary", "secondary preselected")
window:ShowPage("secondary")
local resource = FindEntry(secondary, "Resource Display")
for _, info in ipairs(OpenMenu(resource.control)) do
  if info.value == "COMBO_POINTS" then info.func() end
end
eq(profile.secondary.resourceMode, "COMBO_POINTS", "resource mode")
eq(profile.secondary.maxValue, 5, "suggested max applied")
local valueMode = FindEntry(secondary, "Value Mode")
for _, info in ipairs(OpenMenu(valueMode.control)) do
  if info.value == "ACTUAL" then info.func() end
end
eq(profile.secondary.valueMode, "ACTUAL", "actual count mode")
secondary:SetActiveSection("general")
window:Refresh()
eq(FindEntry(secondary, "Display Max").visible, false, "display max hidden in actual mode")

-- Profiles page actions call the DB layer.
window:ShowPage("profiles")
local profiles = window.pages.profiles
local nameEntry = FindEntry(profiles, "Profile Name")
nameEntry.input:SetText("Raid")
for _, entry in ipairs(PageEntries(profiles)) do
  if entry.def.kind == "actions" then
    for _, button in ipairs(entry.control.buttons) do
      if button.Text.text == "Create" then button:Fire("OnClick") end
    end
  end
end
eq(ns.DB:GetActiveProfileName(), "Raid", "profile created and activated")

local scope = FindEntry(profiles, "Profile Scope")
for _, button in ipairs(scope.control.buttons) do
  if button._sutKey == ns.PROFILE_SCOPE_CHARACTER then button:Fire("OnClick") end
end
eq(ns.DB:GetActiveScope(), ns.PROFILE_SCOPE_CHARACTER, "scope switched")

-- Delete goes through the confirmation dialog.
ns.DB:CreateProfile(ns.DB:GetActiveScope(), "Temp", nil)
ns.DB:SetActiveProfile(ns.DB:GetActiveScope(), "Temp")
for _, entry in ipairs(PageEntries(profiles)) do
  if entry.def.kind == "actions" then
    for _, button in ipairs(entry.control.buttons) do
      if button.Text.text == "Delete Active" then button:Fire("OnClick") end
    end
  end
end
eq(ns.DB:GetActiveProfileName(), "Temp", "delete waits for confirmation")
Widgets.confirmation.dialog.acceptButton:Fire("OnClick")
assert(ns.DB:GetActiveProfileName() ~= "Temp", "confirmed delete removes profile")

-- Export produces a payload; import round-trips it as a new profile.
window:ShowPage("import_export")
local transfer = window.pages.import_export
local exportBody = transfer.sections[1].body
local exportArea = exportBody.items[1]
exportBody.items[2].entries[1].control.buttons[1]:Fire("OnClick")
local payload = exportArea.editBox:GetText()
assert(type(payload) == "string" and #payload > 10, "export payload generated")

transfer:SetActiveSection("import")
local importBody = transfer.sections[2].body
importBody.items[1].editBox:SetText(payload)
local importButtons = importBody.items[2].entries[3].control.buttons
importButtons[1]:Fire("OnClick")
assert(printed[#printed]:find("imported", 1, true), "import reported: " .. tostring(printed[#printed]))

-- The header follows tab changes even with the preview collapsed.
eq(frame.editor.layoutButton.shown, false, "no element shortcut on transfer")
preview.toggle:Fire("OnClick")
for _, route in ipairs({
  { "player", "health", "playerHealth" }, { "player", "power", "playerPower" },
  { "player", "shields", "playerAbsorb" }, { "target", "health", "targetHealth" },
  { "target", "power", "targetPower" }, { "target", "name", "targetName" },
  { "secondary", "general", "secondary" },
}) do
  window:ShowPage(route[1])
  window.pages[route[1]]:SetActiveSection(route[2])
  eq(frame.editor.layoutButton.shown, true, "header shortcut for " .. route[3])
  frame.editor.layoutButton:Fire("OnClick")
  eq(window.activePageKey, "layout", "opens layout")
  eq(window.pages.layout.previewKey(), route[3], "correct element preselected")
  eq(frame.editor.layoutButton.shown, false, "no duplicate layout button")
end

io.write("PASS: options window pages, controls, profiles and transfer\n")
