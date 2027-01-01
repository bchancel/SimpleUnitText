local _, ns = ...
local Widgets, Theme, Fonts = ns.ui.Widgets, ns.ui.Theme, ns.Fonts
local Preview = {}
ns.ui.Preview = Preview

-- Only public sample numbers enter these helpers. No unit resources, target
-- names or runtime frame contents are read back into the editor.
local white = ns.MakeColor(1, 1, 1, 1)
local hostile = ns.MakeColor(1, 0.25, 0.2, 1)
local mana = ns.MakeColor(0.12, 0.62, 1, 1)
local keys = {
  general = { style = "global" },
  player = { health = "playerHealth", power = "playerPower", shields = "playerAbsorb" },
  target = { health = "targetHealth", power = "targetPower", name = "targetName" },
}

local function PreviewKey(page)
  if page.previewKey then return page.previewKey() end
  local key = page.definition.key
  if key == "secondary" then return "secondary" end
  return keys[key] and keys[key][page.activeSectionKey]
end

local function Color(mode, fixed, curve, fallback, fraction)
  if mode == "FIXED" then return fixed end
  if mode == "CURVE" then return ns.Curves.EvaluatePreview(curve, fraction) end
  return fallback
end

local function PowerColor(token)
  local c = PowerBarColor and PowerBarColor[token]
  return c and c.r and c or mana
end

local function Short(value)
  local formatter = ns.Formats.GetFormatter("short")
  return formatter and formatter:FormatNumber(value) or tostring(value)
end

local function ValueText(preset, percent, max)
  local value = math.floor(percent * max / 100 + 0.5)
  if preset == "CURRENT_MAX" then return Short(value) .. " / " .. Short(max) end
  if preset == "CURRENT" then return Short(value) end
  if preset == "CURRENT_FULL" then return tostring(value) end
  if preset == "PERCENT_CURRENT" then return percent .. "  " .. Short(value) end
  if preset == "PERCENT_SIGN" then return percent .. "%" end
  if preset == "MISSING" then return value == max and "" or "-" .. Short(max - value) end
  return tostring(percent)
end

local function Sample(page, key, profile, percent)
  local player, target, hud = profile.player, profile.target, profile.hud
  local fraction = percent / 100
  if key == "global" then
    local text = "87%   12.4k   Player"
    if hud.statusText then
      local c = hud.statusColor
      text = text .. "  " .. ns.Formats.ColorCode(c.r, c.g, c.b) .. "DEAD|r"
    end
    return { size = 28, flags = "OUTLINE" }, text, white
  end
  local element = profile.elements[key]
  if key == "targetName" then
    local fmt = ns.Formats.BuildNameFormat(90, "elite", false, element)
    return target.nameText, fmt:format("Stormwatch Guardian"), target.nameColorMode == "FIXED" and target.nameFixedColor or hostile
  end
  if key == "playerAbsorb" then
    local number = element.format == "SHORT" and Short or tostring
    local text = "+" .. number(24100)
    if element.showHealAbsorb then
      local c = player.healAbsorbColor
      text = text .. "  " .. ns.Formats.ColorCode(c.r, c.g, c.b) .. "-" .. number(6500) .. "|r"
    end
    return player.absorbText, text, player.absorbColor
  end
  local override = (page.activeSectionKey == "style" or page.activeSectionKey == "power")
    and page.previewOverride and page.previewOverride()
  if key == "secondary" then
    local s = profile.secondary
    local editingColor = page.activeSectionKey == "style"
    local options = editingColor and override or s
    local token = editingColor and page.colorSelection.configKey
    if not token or token == "DEFAULT" then token = s.resourceMode end
    if token == "AUTO" then
      token = ns.Addon.ResolveAutoResource and ns.Addon:ResolveAutoResource() or "COMBO_POINTS"
    end
    local definition = ns.secondaryResourceDefinitions and ns.secondaryResourceDefinitions[token]
    local maximum = page.suggestedMax and page.suggestedMax(token) or (definition and definition.defaultMax) or 5
    local combo = token == "COMBO_POINTS"
    if combo then fraction = math.floor(maximum * fraction + 0.5) / maximum end
    if s.valueMode == "SCALED" and not ns.SecondaryGraphics.GetStyle(s.graphics) then
      maximum = math.max(1, tonumber(s.maxValue) or 5)
    end
    local test, testMax = ns.Addon:GetSecondaryTestProgress(token)
    if test then
      fraction = test
      if not combo then maximum = testMax or maximum end
    end
    local amount = token == "STAGGER"
    local count = math.floor(maximum * fraction + 0.5)
    local text = s.showMax and (count .. " / " .. maximum) or tostring(count)
    if amount then text = Short(math.floor(fraction * 40000)) end
    if test then text = string.format("%.0f", fraction * maximum) end
    local fallback = definition and definition.fallbackColor
    local base = fallback and ns.MakeColor(unpack(fallback)) or PowerColor(token)
    local ratio = (amount or test or combo) and fraction or count / maximum
    local color = Color(options.colorMode, options.fixedColor, options.colorCurve, base, ratio)
    return s.valueStyle, text, color, {
      token = token, colors = options, max = maximum, count = count,
      amount = amount, fraction = fraction, test = test,
      fillDefaults = editingColor and page.previewFillDefaults() or s.graphics,
    }
  end
  local definition = ns.Layout.GetElement(key)
  local section = profile[definition.unit]
  if definition.kind == "health" then
    local _, class = UnitClass("player")
    local base = section == player and (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or white) or hostile
    local color = Color(section.hpColorMode, section.hpFixedColor, section.hpCurve, base, fraction)
    return section.hpText, ValueText(element.format, percent, 2000000), color
  end
  local token = page.powerSelection and page.powerSelection.configKey or "MANA"
  if token == "DEFAULT" then token = "MANA" end
  local color = Color(section.powerColorMode, section.powerFixedColor, section.powerCurve, PowerColor(token), fraction)
  if override then
    color = Color(override.colorMode, override.fixedColor, override.colorCurve, PowerColor(token), fraction)
  end
  local text = ValueText(element.format, percent, token == "MANA" and 100000 or 100)
  return override and override.textStyle or section.powerText, text, color
end

local function Paint(fs, style, hud, text, color, file)
  local available = Fonts.ApplyStyle(fs, style, hud, file)
  fs:SetTextColor(color.r, color.g, color.b, color.a or 1)
  fs:SetText(text)
  return available
end

-- Shared by the pinned preview and the font chooser. Hover changes only
-- the local font passed to Paint, never the profile or the live HUD.
function Preview.Stage(parent)
  local stage = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  Theme.StyleSurface(stage, "canvasAlt", "border")
  stage:SetClipsChildren(true)
  local holder = CreateFrame("Frame", nil, stage)
  holder:SetPoint("CENTER")
  local value = Widgets.CreateLabel(holder, "")
  local label = Widgets.CreateLabel(holder, "")
  stage.value, stage.label = value, label
  for _, fs in ipairs({ value, label }) do
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(false)
  end
  local note = Widgets.CreateLabel(stage, "", "caption", "textMuted")
  note:SetPoint("TOPRIGHT", -6, -4)
  local graphics, art
  stage:SetScript("OnHide", function() if graphics then graphics.Hide() end end)

  function stage:Fit()
    if not self.sampleWidth then return end
    local width, height = self:GetWidth(), self:GetHeight()
    if width < 16 or height < 16 then return end
    local scale = math.min(self.zoom, (width - 14) / self.sampleWidth, (height - 10) / self.sampleHeight)
    holder:SetScale(scale)
    note:SetText(not self.available and "Using Standard" or (scale < self.zoom and "Scaled to fit" or ""))
  end
  stage:SetScript("OnSizeChanged", stage.Fit)

  function stage:Draw(root, def, file, testTick)
    local page, key = root.page, root.key
    local profile = ns.DB:GetActiveProfile()
    local hud, s = profile.hud, profile.secondary
    local style, text, color, resource = Sample(page, key, profile, root.percent)
    local previewStyle = def and def.getStyle and def.getStyle()
    local useFile = (not previewStyle or previewStyle == style) and file or nil
    self.available = Paint(value, style, hud, text, color, useFile)
    local width, height = 1, 0
    local showValue = true
    if resource and not def and ns.SecondaryGraphics.GetStyle(s.graphics) then
      graphics = graphics or ns.SecondaryGraphics.NewRenderer()
      -- Reuse the configured bars across ticks so full-point flashes can
      -- play through the hold interval without restarting every half second.
      if not testTick or not art or art.max ~= resource.max then
        local colors = resource.colors
        art = graphics.Configure(holder, s.graphics, {
          max = resource.max, amount = resource.amount, colors = colors, fillDefaults = resource.fillDefaults,
          curve = colors.colorMode == "CURVE" and ns.Curves.BuildColorCurve(colors.colorCurve) or nil,
        })
      end
      width, height = art.layout.extentWidth, art.layout.extentHeight
      showValue = art.showNumber
      local tint = color
      if art.fillColorMode == "COUNT" then
        tint = ns.SecondaryGraphics.GetStepColor(resource.colors.breakpoints or resource.fillDefaults, math.max(1, resource.count), resource.max)
      end
      graphics.SetFillColor(tint.r, tint.g, tint.b, tint.a or 1)
      if resource.amount then
        graphics.SetAmount(resource.fraction, 1)
      else
        graphics.SetValue(resource.test and resource.test * resource.max or resource.count)
      end
      stage.artHeight = height
    else
      if graphics then graphics.Hide() end
      art = nil
      stage.artHeight = nil
    end
    value:SetShown(showValue)
    value:ClearAllPoints()
    value:SetWidth(key == "targetName" and profile.elements.targetName.maxWidth or 0)
    if showValue then
      height = height + (height > 0 and 4 or 0)
      value:SetPoint("BOTTOM", holder, "BOTTOM", 0, height)
      height = height + (tonumber(style.size) or 12)
      width = math.max(width, key == "targetName" and profile.elements.targetName.maxWidth or value:GetStringWidth() or 1)
    end
    label:SetShown(resource and s.showLabel or false)
    if resource and s.showLabel then
      local caption = Widgets.GetEntryLabel(ns.secondaryResourceEntries, resource.token)
      local ok = Paint(label, s.labelStyle, hud, caption, white, previewStyle == s.labelStyle and file or nil)
      self.available = self.available and ok
      label:ClearAllPoints()
      label:SetPoint("BOTTOM", holder, "BOTTOM", 0, height + 4)
      height = height + 4 + (tonumber(s.labelStyle.size) or 12)
      width = math.max(width, label:GetStringWidth() or 1)
    end
    if stage.artHeight then graphics.SetOffset(holder, 0, (stage.artHeight - height) / 2) end
    self.sampleKey = key
    self.sampleWidth, self.sampleHeight = width, math.max(1, height)
    holder:SetSize(width, self.sampleHeight)
    self.zoom = (tonumber(hud.scale) or 1) / ns.ui.ConfigWindow.frame:GetScale()
    self:Fit()
  end
  return stage
end

function Preview.Create(editor)
  local root = CreateFrame("Frame", nil, editor)
  root.percent = 60
  local title = Widgets.CreateLabel(root, "PREVIEW", "bodySmall", "navigation")
  title:SetPoint("TOPLEFT", 3, -6)
  root.toggle = Widgets.CreateIconButton(root, "Chevron", "Toggle preview", 24, function()
    local state = ns.DB:GetConfigWindowState()
    state.previewCollapsed = not state.previewCollapsed
    ns.ui.ConfigWindow:Refresh()
  end)
  root.toggle:SetPoint("TOPRIGHT")
  local rule = Theme.CreateAccentLine(root, 1, "border")
  root.stage = Preview.Stage(root)
  root.stage:SetPoint("TOPLEFT", 0, -27)
  root.stage:SetPoint("BOTTOMRIGHT", 0, 6)
  local buttons = {}
  root.levels = buttons
  for i, percent in ipairs({ 20, 60, 100 }) do
    local button = Widgets.CreateButton(root, percent .. "%", 42, 22, function()
      root.percent = percent
      root:Refresh()
    end, "ghost")
    button:SetPoint("TOPRIGHT", -34 - (3 - i) * 44, 0)
    buttons[i] = button
    button.percent = percent
  end
  function root:Layout(page)
    self.page, self.key = page, PreviewKey(page)
    self:SetShown(self.key ~= nil)
    if not self.key then return 0 end
    local collapsed = ns.DB:GetConfigWindowState().previewCollapsed == true
    local levels = not collapsed and self.key ~= "global" and self.key ~= "playerAbsorb" and self.key ~= "targetName"
    for _, button in ipairs(buttons) do button:SetShown(levels) end
    local right = levels and buttons[1] or self.toggle
    rule:ClearAllPoints()
    rule:SetPoint("LEFT", title, "RIGHT", 12, 0)
    rule:SetPoint("RIGHT", right, "LEFT", -8, 0)
    self.toggle.Icon:SetTexCoord(0, 1, collapsed and 0 or 1, collapsed and 1 or 0)
    self.stage:SetShown(not collapsed)
    local height = self.key == "secondary" and 128 or 104
    if self.stage.sampleKey == self.key then
      -- Grow on commit, keeping the control under the cursor during a drag.
      height = math.max(height, math.min(196, math.ceil(self.stage.sampleHeight * self.stage.zoom) + 44))
    end
    if collapsed then height = 26 end
    self:SetHeight(height)
    return height
  end
  function root:Refresh()
    if not self.key or not self.stage:IsShown() then return end
    local testing = self.key == "secondary" and ns.Addon:IsSecondaryTestRunning()
    for _, button in ipairs(buttons) do
      button:SetEnabled(not testing)
      button:SetAlpha(testing and 0.4 or 1)
      Theme.StyleButton(button, not testing and button.percent == self.percent and "primary" or "ghost")
    end
    self.stage:Draw(self)
  end
  return root
end
