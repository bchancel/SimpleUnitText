local _, ns = ...

local Window = ns.ui.ConfigWindow
local Theme, Widgets = ns.ui.Theme, ns.ui.Widgets
local Layout = ns.Layout

-- Keep the HUD on its normal drag path. Only the six placement fields and
-- snap preference need an undo snapshot, including the class-owned anchor.
local function Snapshot(profile)
  local before = { snap = profile.hud.snap }
  for _, element in ipairs(Layout.ELEMENTS) do
    local anchor = Layout.GetAnchor(profile, element.key)
    local fields = {}
    for _, key in ipairs(Layout.ANCHOR_FIELDS) do
      fields[key] = anchor[key]
    end
    before[element.key] = fields
  end
  return before
end

function Window:IsArranging()
  return self.arrangeBar ~= nil and self.arrangeBar:IsShown()
end

local function Finish(cancel)
  local bar = Window.arrangeBar
  if cancel then
    local profile = ns.DB:GetActiveProfile()
    profile.hud.snap = bar.before.snap
    for _, element in ipairs(Layout.ELEMENTS) do
      local anchor = Layout.GetAnchor(profile, element.key)
      for _, key in ipairs(Layout.ANCHOR_FIELDS) do
        anchor[key] = bar.before[element.key][key]
      end
    end
  end
  Window:Open()
end

local function CreateGuides()
  local guides = CreateFrame("Frame", nil, UIParent)
  guides:SetFrameStrata("BACKGROUND")
  guides:SetAllPoints(UIParent)
  local shade = guides:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  shade:SetColorTexture(0, 0, 0, 0.32)
  local lines = {}
  local function Draw()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local used = 0
    local function Axis(vertical, extent)
      local count = math.floor(extent / 80)
      for i = -count, count do
        used = used + 1
        local line = lines[used] or guides:CreateTexture(nil, "ARTWORK")
        lines[used] = line
        line:SetColorTexture(1, 1, 1, 1)
        Theme.SetTexture(line, i == 0 and "accentBright" or "textSecondary")
        line:SetAlpha(i == 0 and 0.5 or 0.13)
        line:SetSize(vertical and 1 or width, vertical and height or 1)
        line:SetPoint("CENTER", vertical and i * 40 or 0, vertical and 0 or i * 40)
        line:Show()
      end
    end
    Axis(true, width)
    Axis(false, height)
    for i = used + 1, #lines do lines[i]:Hide() end
  end
  guides:SetScript("OnSizeChanged", Draw)
  Draw()
  return guides
end

local function CreateBar()
  local bar = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  bar:SetFrameStrata("DIALOG")
  bar:SetSize(548, 44)
  bar:SetPoint("TOP", 0, -34)
  bar:SetClampedToScreen(true)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function(self) self:StartMoving() end)
  bar:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  Theme.StyleSurface(bar, "canvas", "borderStrong")
  local title = Widgets.CreateLabel(bar, "Arrange HUD", "controlEmphasis", "accentBright")
  title:SetPoint("LEFT", 14, 0)
  bar.guides = CreateGuides()
  local grid = Widgets.CreateToggle(bar, function(self)
    bar.guides:SetShown(self:GetChecked())
  end)
  grid:SetPoint("LEFT", 112, 0)
  grid:SetChecked(true)
  Widgets.CreateLabel(bar, "Grid"):SetPoint("LEFT", grid, "RIGHT", 4, 0)
  bar.snap = Widgets.CreateToggle(bar, function(self)
    ns.DB:GetActiveProfile().hud.snap = self:GetChecked() == true
  end)
  bar.snap:SetPoint("LEFT", 202, 0)
  Widgets.CreateLabel(bar, "Snap"):SetPoint("LEFT", bar.snap, "RIGHT", 4, 0)
  bar.cancel = Widgets.CreateButton(bar, "Cancel", 92, 28, function() Finish(true) end)
  bar.cancel:SetPoint("RIGHT", -134, 0)
  bar.done = Widgets.CreateButton(bar, "Save & Exit", 112, 28, function() Finish(false) end, "primary")
  bar.done:SetPoint("RIGHT", -12, 0)
  bar.grid = grid
  return bar
end

function Window:StartArrange()
  if self:IsArranging() or (InCombatLockdown and InCombatLockdown()) then return end
  self.arrangeBar = self.arrangeBar or CreateBar()
  local bar = self.arrangeBar
  local profile = ns.DB:GetActiveProfile()
  bar:SetScale(self.frame:GetScale())
  bar.before = Snapshot(profile)
  bar.snap:SetChecked(profile.hud.snap ~= false)
  Theme.UpdateToggle(bar.snap)
  Theme.UpdateToggle(bar.grid)
  bar.guides:SetShown(bar.grid:GetChecked())
  bar:Show()
  -- The window's OnHide refreshes the HUD with arrangement active.
  self.frame:Hide()
end
