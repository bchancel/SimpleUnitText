local _, ns = ...

-- Layout page: HUD-wide placement settings and the per-element anchor editor.
-- It edits the same anchor fields the drag & snap code writes
-- (profile.elements[key], profile.secondary for the class-owned secondary
-- window), so the two always agree.

local Widgets = ns.ui.Widgets
local ConfigWindow = ns.ui.ConfigWindow
local Layout = ns.Layout
local Snap = ns.Snap

local function GetProfile()
  return ns.DB:GetActiveProfile()
end

local function NumberOr(text, fallback)
  return tonumber(text) or fallback
end

local function Hud()
  return GetProfile().hud
end

local state = { elementKey = "playerHealth" }

local function Selected()
  return Layout.GetAnchor(GetProfile(), state.elementKey)
end

local function SelectedDefinition()
  return Layout.GetElement(state.elementKey)
end

local function IsSecondarySelected()
  return state.elementKey == "secondary"
end

local function IsAttached()
  local anchor = Selected()
  return anchor ~= nil and Layout.IsElementKey(anchor.relativeTo)
end

local function ElementEntries()
  local entries = {}
  for _, definition in ipairs(Layout.ELEMENTS) do
    entries[#entries + 1] = { key = definition.key, label = definition.label }
  end
  return entries
end

-- Anchor targets for the selected element: the screen, Blizzard frames for
-- group roots, and every element that would not close an anchor loop.
local function AnchorTargetEntries()
  local entries = {}
  for _, target in ipairs(ns.Anchors.GetTargetList()) do
    entries[#entries + 1] = { key = target.key, label = target.label }
  end
  local anchors = Layout.GetAnchorMap(GetProfile())
  for _, definition in ipairs(Layout.ELEMENTS) do
    if definition.key ~= state.elementKey and not Snap.WouldCreateCycle(anchors, state.elementKey, definition.key) then
      entries[#entries + 1] = { key = definition.key, label = "Element: " .. definition.label }
    end
  end
  return entries
end

local function GroupDescription()
  local profile = GetProfile()
  local anchors = Layout.GetAnchorMap(profile)
  local root = Snap.GetRoot(anchors, state.elementKey)
  local members = Snap.GetGroupMembers(anchors, state.elementKey)
  local names = {}
  for _, key in ipairs(members) do
    names[#names + 1] = Layout.GetLabel(key)
  end
  local text
  if IsAttached() then
    text = "Attached to " .. Layout.GetLabel(Selected().relativeTo) .. ". Group root: " .. Layout.GetLabel(root) .. "."
  else
    text = "Group root."
  end
  if #names > 1 then
    text = text .. " Group: " .. table.concat(names, ", ") .. "."
  end
  return text
end

local function SetAnchorField(field, value)
  local anchor = Selected()
  if not anchor then
    return
  end
  if field == "relativeTo" and Layout.IsElementKey(value) then
    if Snap.WouldCreateCycle(Layout.GetAnchorMap(GetProfile()), state.elementKey, value) then
      return
    end
  end
  anchor[field] = value
end

function ConfigWindow:ShowElementLayout(key)
  if not Layout.IsElementKey(key) then return end
  state.elementKey = key
  self:ShowPage("layout")
  local page = self.pages.layout
  local top = page.elementGrid:GetTop()
  if top and page.content:GetTop() then
    page.scroll:SetVerticalScroll(math.min(page.scroll:GetVerticalScrollRange(),
      math.max(0, page.content:GetTop() - top)))
  end
end

ConfigWindow:RegisterPage({
  key = "layout",
  label = "Layout",
  hint = "Arrange the HUD or fine-tune individual anchors and offsets.",
  icon = "Layout",
  order = 15,
  build = function(page)
    local content = page.content
    page.previewKey = function() return state.elementKey end

    local hudGrid = Widgets.CreateSettingsGrid(content, "HUD", {
      {
        kind = "toggle",
        label = "Snap While Dragging",
        get = function() return Hud().snap end,
        set = function(checked) Hud().snap = checked end,
      },
      {
        kind = "range",
        label = "Snap Distance",
        min = 2,
        max = 40,
        step = 1,
        shown = function() return Hud().snap ~= false end,
        get = function() return Hud().snapDistance end,
        set = function(text) Hud().snapDistance = ns.Clamp(NumberOr(text, 10), 0, 40) end,
      },
      {
        kind = "range",
        label = "HUD Scale %",
        min = 50,
        max = 200,
        step = 5,
        get = function() return math.floor((Hud().scale or 1) * 100 + 0.5) end,
        set = function(text) Hud().scale = ns.Clamp(NumberOr(text, 100) / 100, 0.5, 2) end,
      },
      {
        kind = "button",
        label = "All Elements",
        text = "Reset Positions",
        width = 140,
        onClick = function()
          ns.Addon:ResetPositions()
          Widgets.NotifyChanged()
        end,
      },
    }, {
      hint = "Drag near another element to attach it. Ctrl-drag moves the group. Shift-drag skips snapping.",
    })

    local elementGrid = Widgets.CreateSettingsGrid(content, "Element", {
      {
        kind = "dropdown",
        label = "Edit Element",
        width = 210,
        entries = ElementEntries,
        get = function() return state.elementKey end,
        set = function(value)
          state.elementKey = value
          page:Refresh()
        end,
      },
      {
        kind = "toggle",
        label = "Enabled",
        get = function() return Layout.IsEnabled(GetProfile(), state.elementKey) end,
        set = function(checked) Layout.SetEnabled(GetProfile(), state.elementKey, checked) end,
      },
      {
        kind = "dropdown",
        label = "Anchor To",
        width = 210,
        entries = AnchorTargetEntries,
        get = function() return Selected().relativeTo end,
        set = function(value) SetAnchorField("relativeTo", value) end,
      },
      {
        kind = "input",
        label = "Custom Global",
        width = 170,
        shown = function() return Selected().relativeTo == "CUSTOM" end,
        get = function() return Selected().customRelativeTo or "" end,
        set = function(text) Selected().customRelativeTo = ns.TrimString(text) end,
      },
      {
        kind = "dropdown",
        label = "Anchor Point",
        entries = ns.Anchors.GetPointList(),
        get = function() return Selected().point end,
        set = function(value) SetAnchorField("point", value) end,
      },
      {
        kind = "dropdown",
        label = "Relative Point",
        entries = ns.Anchors.GetPointList(),
        get = function() return Selected().relativePoint end,
        set = function(value) SetAnchorField("relativePoint", value) end,
      },
      {
        kind = "input",
        label = "Offset X",
        width = 80,
        get = function() return Selected().x end,
        set = function(text) Selected().x = math.floor(NumberOr(text, Selected().x or 0) + 0.5) end,
      },
      {
        kind = "input",
        label = "Offset Y",
        width = 80,
        get = function() return Selected().y end,
        set = function(text) Selected().y = math.floor(NumberOr(text, Selected().y or 0) + 0.5) end,
      },
      {
        kind = "dropdown",
        label = "Text Align",
        shown = function() return not IsSecondarySelected() and state.elementKey ~= "targetName" end,
        entries = Layout.JUSTIFY_ENTRIES,
        get = function() return Selected().justify end,
        set = function(value) Selected().justify = value end,
      },
      {
        kind = "range",
        label = "Width (0 = auto)",
        min = 0,
        max = 400,
        step = 1,
        shown = function() return not IsSecondarySelected() and state.elementKey ~= "targetName" end,
        get = function() return Selected().width or 0 end,
        set = function(text) Selected().width = math.max(0, math.floor(NumberOr(text, 0))) end,
      },
      {
        kind = "range",
        label = "Max Name Width",
        min = 40,
        max = 600,
        step = 1,
        shown = function() return state.elementKey == "targetName" end,
        get = function() return Selected().maxWidth end,
        set = function(text) Selected().maxWidth = math.max(40, math.floor(NumberOr(text, 180))) end,
      },
      {
        kind = "range",
        label = "Window Width",
        min = 90,
        max = 800,
        step = 1,
        shown = IsSecondarySelected,
        get = function() return Selected().width end,
        set = function(text) Selected().width = math.max(90, NumberOr(text, Selected().width or 180)) end,
      },
      {
        kind = "range",
        label = "Window Height",
        min = 40,
        max = 400,
        step = 1,
        shown = IsSecondarySelected,
        get = function() return Selected().height end,
        set = function(text) Selected().height = math.max(40, NumberOr(text, Selected().height or 78)) end,
      },
      {
        kind = "range",
        label = "Background %",
        min = 0,
        max = 100,
        step = 1,
        get = function() return math.floor((Selected().bgAlpha or 0) * 100 + 0.5) end,
        set = function(text) Selected().bgAlpha = ns.Clamp(NumberOr(text, 0) / 100, 0, 1) end,
      },
      {
        kind = "actions",
        buttons = {
          {
            text = "Detach",
            width = 110,
            enabled = IsAttached,
            onClick = function()
              ns.Addon:DetachElement(state.elementKey)
              Widgets.NotifyChanged()
            end,
          },
          {
            text = "Reset Position",
            width = 130,
            onClick = function()
              ns.Addon:ResetElementPosition(state.elementKey)
              Widgets.NotifyChanged()
            end,
          },
        },
      },
    }, {
      hint = function()
        local text = GroupDescription()
        if IsSecondarySelected() then
          text = text .. " The secondary window's position is saved per class."
        end
        return text
      end,
    })

    page.elementGrid = elementGrid
    page.body = Widgets.CreateStack(content, { hudGrid, elementGrid })
  end,
})
