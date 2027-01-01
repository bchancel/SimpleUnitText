local _, ns = ...

local Fonts, Theme, Widgets = ns.Fonts, ns.ui.Theme, ns.ui.Widgets
local ROWS = 7
local names

local function GlobalFont()
  return ns.DB:GetActiveProfile().hud.fontFile
end

local function Label(choice)
  local file = Fonts.Resolve(choice, GlobalFont())
  local name = Fonts.Name(file, names)
  if choice == "DEFAULT" then return "Default (" .. name .. ")" end
  if choice == "STANDARD" then return "Standard (" .. name .. ")" end
  return name
end

-- One modal list, reusing a fixed number of sample strings even for large
-- shared-media collections. The profile changes only on a row click.
local function CreateDialog()
  local parent = ns.ui.ConfigWindow.frame
  local shade = CreateFrame("Button", nil, parent)
  shade:SetAllPoints()
  shade:SetFrameStrata("FULLSCREEN_DIALOG")
  local dim = shade:CreateTexture(nil, "BACKGROUND")
  dim:SetAllPoints()
  dim:SetColorTexture(0, 0, 0, 0.5)
  local panel = CreateFrame("Frame", nil, shade, "BackdropTemplate")
  panel:SetSize(452, 434)
  panel:SetPoint("CENTER")
  panel:EnableMouse(true)
  Theme.StyleSurface(panel, "canvas", "borderStrong")
  local function Close()
    panel.def = nil
    panel.search:ClearFocus()
    shade:Hide()
  end
  shade:SetScript("OnClick", Close)
  parent:HookScript("OnHide", Close)
  panel.title = Widgets.CreateLabel(panel, "", "sectionTitle")
  panel.title:SetPoint("TOPLEFT", 16, -12)
  Widgets.CreateIconButton(panel, "Close", "Close font picker", 28, Close):SetPoint("TOPRIGHT", -8, -7)
  Widgets.CreateLabel(panel, "Search", "bodySmall", "textMuted"):SetPoint("TOPLEFT", 16, -48)
  panel.search = Widgets.CreateInput(panel, 365)
  panel.search:SetPoint("TOPRIGHT", -16, -41)
  panel.search:SetScript("OnEscapePressed", Close)
  panel.count = Widgets.CreateLabel(panel, "", "bodySmall", "textSecondary")
  panel.count:SetPoint("BOTTOMLEFT", 16, 16)

  local root = parent.editor.preview
  panel.preview = ns.ui.Preview.Stage(panel)
  panel.preview:SetPoint("TOPLEFT", 16, -73)
  panel.preview:SetSize(420, 90)
  local function Try(file)
    if panel.def then panel.preview:Draw(root, panel.def, file) end
  end

  local rows = {}
  panel.rows = rows
  function panel:Draw()
    Try()
    local total = #self.matches
    local start = self.offset
    self.previous:SetEnabled(start > 0)
    self.next:SetEnabled(start + ROWS < total)
    self.count:SetText(total == 0 and "No matching fonts" or
      string.format("%d - %d of %d", start + 1, math.min(total, start + ROWS), total))
    for i, row in ipairs(rows) do
      local item = self.matches[start + i]
      row:SetShown(item ~= nil)
      if item then
        row.choice, row.file = item.choice, item.file
        row:SetText(item.label)
        row.mark:SetShown(item.match)
        Theme.StyleButton(row, item.choice == self.def.get() and "primary" or "ghost")
        local available = Fonts.Apply(row.sample, item.file, 16, "")
        if not available then Theme.ApplyTypography(row.sample, "bodySmall") end
        row.sample:SetText(available and "87%   12.4k   Aa" or "Unavailable")
        Theme.SetText(row.sample, available and "text" or "textMuted")
        row:SetEnabled(available or item.choice == "DEFAULT")
        if row:IsMouseOver() then Try(item.file) end
      end
    end
  end

  function panel:Filter()
    local query = ns.TrimString(self.search:GetText()):lower()
    self.matches, self.offset = {}, 0
    for _, item in ipairs(self.items) do
      if item.label:lower():find(query, 1, true) then
        self.matches[#self.matches + 1] = item
      end
    end
    self:Draw()
  end

  function panel:Open(def)
    self.def = def
    self.title:SetText(def.inherit and "Choose Font" or "Global Font")
    local list
    list, names = Fonts.Catalog()
    self.items = {}
    local selected = def.get()
    local active = Fonts.Key(Fonts.Resolve(selected, GlobalFont()))
    local function Add(choice, file)
      -- Mark the resolved face and Standard together. Default is marked
      -- only when this section actually follows the global setting.
      local match = Fonts.Key(file) == active and (choice ~= "DEFAULT" or selected == "DEFAULT")
      self.items[#self.items + 1] = { choice = choice, file = file, label = Label(choice), match = match }
    end
    if def.inherit then Add("DEFAULT", Fonts.Resolve(GlobalFont())) end
    Add("STANDARD", Fonts.standard)
    -- Keep the matching face beside the aliases even in a large library.
    for _, entry in ipairs(list) do
      if Fonts.Key(entry.file) == active then Add(entry.file, entry.file) end
    end
    for _, entry in ipairs(list) do
      if Fonts.Key(entry.file) ~= active then Add(entry.file, entry.file) end
    end
    self.search:SetText("")
    self:Filter()
    shade:Show()
    self.search:SetFocus()
  end

  for i = 1, ROWS do
    local row = Widgets.CreateButton(panel, "", 420, 31, function(self)
      panel.def.set(self.choice)
      Close()
      Widgets.NotifyChanged()
    end, "ghost")
    row:HookScript("OnEnter", function(self) Try(self.file) end)
    row:HookScript("OnLeave", function() Try() end)
    row:SetPoint("TOPLEFT", 16, -170 - (i - 1) * 32)
    row.Text:ClearAllPoints()
    row.Text:SetPoint("LEFT", 14, 0)
    row.Text:SetWidth(228)
    row.Text:SetWordWrap(false)
    row.Text:SetJustifyH("LEFT")
    row.mark = Theme.CreateAccentLine(row, 19, "accent")
    row.mark:SetWidth(3)
    row.mark:SetPoint("LEFT", 4, 0)
    row.sample = Widgets.CreateLabel(row, "", "control")
    row.sample:SetPoint("RIGHT", -10, 0)
    row.sample:SetWidth(162)
    row.sample:SetJustifyH("RIGHT")
    row.sample:SetWordWrap(false)
    rows[i] = row
  end
  local function Page(delta)
    if not panel.def then return end
    local offset = panel.offset + delta * ROWS
    if offset >= 0 and offset < #panel.matches then
      panel.offset = offset
      panel:Draw()
    end
  end
  panel.previous = Widgets.CreateButton(panel, "Previous", 82, 24, function() Page(-1) end)
  panel.previous:SetPoint("BOTTOMRIGHT", -105, 9)
  panel.next = Widgets.CreateButton(panel, "Next", 82, 24, function() Page(1) end)
  panel.next:SetPoint("BOTTOMRIGHT", -16, 9)
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, delta) Page(delta > 0 and -1 or 1) end)
  panel.search:SetScript("OnTextChanged", function() if panel.def then panel:Filter() end end)
  return panel
end

function Widgets.CreateFontPicker(parent, def)
  local button = Widgets.CreateButton(parent, "", 220, Theme.layout.controlHeight, function()
    Widgets.fontDialog = Widgets.fontDialog or CreateDialog()
    Widgets.fontDialog:Open(def)
  end)
  button.Text:ClearAllPoints()
  button.Text:SetPoint("LEFT", 9, 0)
  button.Text:SetPoint("RIGHT", -24, 0)
  button.Text:SetWordWrap(false)
  button.Text:SetJustifyH("LEFT")
  local arrow = button:CreateTexture(nil, "ARTWORK")
  arrow:SetTexture(Theme.media .. "Chevron")
  arrow:SetSize(10, 10)
  arrow:SetPoint("RIGHT", -8, 0)
  Theme.SetTexture(arrow, "textMuted")
  function button:RefreshFont()
    if not names then names = select(2, Fonts.Catalog()) end
    self:SetText(Label(def.get()))
  end
  return button
end
