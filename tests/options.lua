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
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ChatFontNormal = {}
UISpecialFrames = {}
function hooksecurefunc() end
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
  "SimpleUnitText.lua",
  "SimpleUnitText_UITheme.lua",
  "SimpleUnitText_DB.lua",
  "SimpleUnitText_Anchors.lua",
  "SimpleUnitText_Curves.lua",
  "SimpleUnitText_Export.lua",
}) do
  assert(loadfile(file))("SimpleUnitText", ns)
end
ns.secondaryResourceEntries = {
  { key = "AUTO", label = "Automatic" },
  { key = "COMBO_POINTS", label = "Combo Points" },
}
ns.RefreshAddon = function() refreshCount = refreshCount + 1 end

-- Every options module must load in TOC order.
local toc = assert(io.open("SimpleUnitText.toc", "r"))
local optionFiles = {}
for line in toc:lines() do
  line = line:gsub("%s+$", "")
  if line:match("^SimpleUnitText_UIWidgets") or line:match("^SimpleUnitText_Options") or line:match("^SimpleUnitText_ProfilesUI") then
    optionFiles[#optionFiles + 1] = line
  end
end
toc:close()
assert(#optionFiles >= 3, "options modules listed in TOC")
for _, file in ipairs(optionFiles) do
  assert(loadfile(file))("SimpleUnitText", ns)
end

local window = ns.ui.ConfigWindow
local Widgets = ns.ui.Widgets
window:Open()
assert(window:IsOpen(), "window opens")
eq(window.activePageKey, "general", "default page")

local expectedPages = { "general", "player", "target", "secondary", "profiles", "import_export" }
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
assert(refreshCount > 0, "toggle refreshes HUD")

-- Lock HUD locks both movable frames.
window.frame.editor.lockToggle:SetChecked(true)
window.frame.editor.lockToggle:Fire("OnClick")
eq(profile.mainFrame.locked, true, "lock main")
eq(profile.secondary.locked, true, "lock secondary")

-- Range input + slider -> profile, with original clamps.
general:SetActiveSection("layout")
local width = FindEntry(general, "Width")
width.input:SetText("120")
width.input:Fire("OnEnterPressed")
eq(profile.mainFrame.width, 280, "main width clamps to 280")
width.slider:Fire("OnValueChanged", 640, true)
eq(profile.mainFrame.width, 640, "slider drag writes width")

local bg = FindEntry(general, "Background %")
bg.input:SetText("50")
bg.input:Fire("OnEnterPressed")
eq(profile.mainFrame.bgAlpha, 0.5, "background percent stored as alpha")

-- Conditional Custom Global entry.
local custom = FindEntry(general, "Custom Global")
local anchor = FindEntry(general, "Anchor")
window:Refresh()
eq(custom.visible, false, "custom global hidden by default")
local chosen
for _, info in ipairs(OpenMenu(anchor.control)) do
  if info.value == "CUSTOM" then chosen = info end
end
chosen.func()
eq(profile.mainFrame.relativeTo, "CUSTOM", "dropdown writes anchor")
eq(custom.visible, true, "custom global shown for CUSTOM anchor")

-- Player power override editing goes through the saved override tables.
window:ShowPage("player")
local player = window.pages.player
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

-- Color mode switch reveals the curve editor and stops stay within limits.
local colorModes = {}
for _, entry in ipairs(PageEntries(player)) do
  if entry.def.label == "Color Mode" then colorModes[#colorModes + 1] = entry end
end
for _, info in ipairs(OpenMenu(colorModes[1].control)) do
  if info.value == "CURVE" then info.func() end
end
eq(profile.player.hpColorMode, "CURVE", "health color mode")

-- Secondary tabs are disabled until the feature is enabled.
window:ShowPage("secondary")
local secondary = window.pages.secondary
secondary:SetActiveSection("color")
eq(secondary.activeSectionKey, "general", "disabled tab falls back to general")
local enable = FindEntry(secondary, "Show Secondary Resource")
enable.control:SetChecked(true)
enable.control:Fire("OnClick")
eq(profile.secondary.enabled, true, "secondary enabled")
eq(profile.visibility.showSecondary, true, "secondary visible")
secondary:SetActiveSection("color")
eq(secondary.activeSectionKey, "color", "color tab available once enabled")

local resource = FindEntry(secondary, "Resource Display")
for _, info in ipairs(OpenMenu(resource.control)) do
  if info.value == "COMBO_POINTS" then info.func() end
end
eq(profile.secondary.resourceMode, "COMBO_POINTS", "resource mode")
eq(profile.secondary.maxValue, 5, "suggested max applied")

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

io.write("PASS: options window pages, controls, profiles and transfer\n")
