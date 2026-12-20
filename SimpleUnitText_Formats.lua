local _, ns = ...

-- Text format presets (no free-text tokens) and the number formatters they
-- use. Everything here is decided at settings time: the runtime receives a
-- preset key, a fixed format string and, where needed, a Blizzard numeric
-- formatter. Resource values are only ever handed straight to
-- FormatNumber / SetFormattedText / SetText (see AGENTS.md).
--
-- Secret-safety notes (Blizzard_APIDocumentationGenerated, 12.2.0):
--   * UnitHealth, UnitHealthMax, UnitHealthMissing, UnitPower, UnitPowerMax,
--     UnitPowerMissing, UnitGetTotalAbsorbs, UnitGetTotalHealAbsorbs and
--     UnitStagger all declare SecretReturnTags = { Enum.SecretTag.Quantity }.
--   * NumericFormatter:FormatNumber is SecretArguments =
--     "AllowedWhenTaintedIfTagged" with the Quantity tag, so those values may
--     be abbreviated by Blizzard's formatter from addon code.
--   * FontString:SetFormattedText / SetText are AllowedWhenTainted.
-- Every preset offered below only combines those APIs. A value without the
-- Quantity tag (none of the values used here, per the docs) must not be
-- given to FormatNumber; such a preset would not be offered for that element.
--
-- 12.1.x has no Quantity tag and FormatNumber rejects Secret values from
-- addon code. Formatters are therefore gated on the "abbreviatedNumbers"
-- feature flag (SimpleUnitText_Features.lua): without it GetFormatter returns
-- nil and every preset uses its full-number format string instead.

ns.Formats = ns.Formats or {}
local Formats = ns.Formats

Formats.PRESETS = {
  { key = "AUTO", label = "Automatic (mana %, else value)" },
  { key = "PERCENT", label = "Percent  (87)" },
  { key = "PERCENT_SIGN", label = "Percent  (87%)" },
  { key = "CURRENT", label = "Current  (1.84M)" },
  { key = "CURRENT_MAX", label = "Current / Max  (1.84M / 4.38M)" },
  { key = "PERCENT_CURRENT", label = "Percent + Current  (87  1.84M)" },
  { key = "MISSING", label = "Missing  (-540k)" },
  { key = "CURRENT_FULL", label = "Current, full number  (1840212)" },
  { key = "SHORT", label = "Short  (+24.1k)" },
  { key = "FULL", label = "Full number  (+24100)" },
}

local presetLabels = {}
for _, preset in ipairs(Formats.PRESETS) do
  presetLabels[preset.key] = preset.label
end

local VALUE_PRESETS = { "PERCENT", "PERCENT_SIGN", "CURRENT", "CURRENT_MAX", "PERCENT_CURRENT", "MISSING", "CURRENT_FULL" }

-- Which presets each element offers; the first entry is the default, which
-- reproduces the pre-preset display.
Formats.PRESET_LISTS = {
  health = VALUE_PRESETS,
  playerPower = { "AUTO", "PERCENT", "PERCENT_SIGN", "CURRENT", "CURRENT_MAX", "PERCENT_CURRENT", "MISSING", "CURRENT_FULL" },
  targetPower = VALUE_PRESETS,
  absorb = { "SHORT", "FULL" },
}

-- Fixed format strings per preset. "%s" slots receive formatter output,
-- "%.0f" slots receive the raw (possibly Secret) number.
local FORMAT_WITH_FORMATTER = {
  PERCENT = "%.0f",
  PERCENT_SIGN = "%.0f%%",
  CURRENT = "%s",
  CURRENT_MAX = "%s / %s",
  PERCENT_CURRENT = "%.0f  %s",
  MISSING = "%s",
  CURRENT_FULL = "%.0f",
  AUTO = "%.0f",
}

local FORMAT_WITHOUT_FORMATTER = {
  PERCENT = "%.0f",
  PERCENT_SIGN = "%.0f%%",
  CURRENT = "%.0f",
  CURRENT_MAX = "%.0f / %.0f",
  PERCENT_CURRENT = "%.0f  %.0f",
  MISSING = "-%.0f",
  CURRENT_FULL = "%.0f",
  AUTO = "%.0f",
}

-- Rough character counts used to size auto-width element windows.
local PRESET_CHARS = {
  AUTO = 3,
  PERCENT = 3,
  PERCENT_SIGN = 4,
  CURRENT = 5,
  CURRENT_MAX = 13,
  PERCENT_CURRENT = 9,
  MISSING = 5,
  CURRENT_FULL = 8,
  SHORT = 6,
  FULL = 7,
}

-- Labels and widths for presets that show full numbers while the client
-- lacks the "abbreviatedNumbers" feature (12.1.x).
local FULL_NUMBER_LABELS = {
  CURRENT = "Current  (1840212)",
  CURRENT_MAX = "Current / Max  (1840212 / 4380000)",
  PERCENT_CURRENT = "Percent + Current  (87  1840212)",
  MISSING = "Missing  (-540000)",
  SHORT = "Short  (+24100, short numbers from 12.2)",
}

local FULL_NUMBER_CHARS = {
  CURRENT = 8,
  CURRENT_MAX = 17,
  PERCENT_CURRENT = 12,
  MISSING = 8,
  SHORT = 7,
}

local function AbbreviationAvailable()
  return ns.Features.IsEnabled("abbreviatedNumbers")
end

function Formats.GetPresetLabel(key)
  if not AbbreviationAvailable() and FULL_NUMBER_LABELS[key] then
    return FULL_NUMBER_LABELS[key]
  end
  return presetLabels[key] or tostring(key or "")
end

function Formats.GetPresetEntries(listKey)
  local entries = {}
  for _, key in ipairs(Formats.PRESET_LISTS[listKey] or {}) do
    entries[#entries + 1] = { key = key, label = Formats.GetPresetLabel(key) }
  end
  return entries
end

function Formats.GetDefaultPreset(listKey)
  local list = Formats.PRESET_LISTS[listKey]
  return list and list[1] or nil
end

function Formats.IsPresetAllowed(listKey, preset)
  for _, key in ipairs(Formats.PRESET_LISTS[listKey] or {}) do
    if key == preset then
      return true
    end
  end
  return false
end

function Formats.NormalizePreset(listKey, preset)
  if Formats.IsPresetAllowed(listKey, preset) then
    return preset
  end
  return Formats.GetDefaultPreset(listKey)
end

function Formats.GetFormatString(preset, hasFormatter)
  local map = hasFormatter and FORMAT_WITH_FORMATTER or FORMAT_WITHOUT_FORMATTER
  return map[preset] or "%.0f"
end

function Formats.EstimateChars(preset)
  if not AbbreviationAvailable() and FULL_NUMBER_CHARS[preset] then
    return FULL_NUMBER_CHARS[preset]
  end
  return PRESET_CHARS[preset] or 4
end

-- Unit APIs each preset reads; a preset whose API is missing in this client
-- falls back to the element default at settings time.
local REQUIRED_APIS = {
  health = {
    PERCENT = { "UnitHealthPercent" },
    PERCENT_SIGN = { "UnitHealthPercent" },
    CURRENT = { "UnitHealth" },
    CURRENT_MAX = { "UnitHealth", "UnitHealthMax" },
    PERCENT_CURRENT = { "UnitHealthPercent", "UnitHealth" },
    MISSING = { "UnitHealthMissing" },
    CURRENT_FULL = { "UnitHealth" },
  },
  power = {
    AUTO = { "UnitPowerPercent", "UnitPower" },
    PERCENT = { "UnitPowerPercent" },
    PERCENT_SIGN = { "UnitPowerPercent" },
    CURRENT = { "UnitPower" },
    CURRENT_MAX = { "UnitPower", "UnitPowerMax" },
    PERCENT_CURRENT = { "UnitPowerPercent", "UnitPower" },
    MISSING = { "UnitPowerMissing" },
    CURRENT_FULL = { "UnitPower" },
  },
}

function Formats.IsPresetSupported(kind, preset)
  local required = REQUIRED_APIS[kind] and REQUIRED_APIS[kind][preset]
  if not required then
    return true
  end
  for _, name in ipairs(required) do
    if type(_G[name]) ~= "function" then
      return false
    end
  end
  return true
end

--------------------------------------------------------------------------------
-- Number formatters (created once, at settings time)
--------------------------------------------------------------------------------

-- Breakpoints for C_StringUtil.CreateNumericRuleFormatter. With
-- emptyAtZero the formatter itself returns "" for 0, so "Missing" and shield
-- text vanish without any Lua comparison on the value.
function Formats.BuildRuleBreakpoints(prefix, emptyAtZero)
  prefix = prefix or ""
  local breakpoints = {}
  if emptyAtZero then
    breakpoints[#breakpoints + 1] = { threshold = 0, format = "" }
    breakpoints[#breakpoints + 1] = { threshold = 1, format = prefix .. "%.0f" }
  else
    breakpoints[#breakpoints + 1] = { threshold = 0, format = prefix .. "%.0f" }
  end
  breakpoints[#breakpoints + 1] = { threshold = 1000, format = prefix .. "%.1fk", components = { { div = 1000 } } }
  breakpoints[#breakpoints + 1] = { threshold = 100000, format = prefix .. "%.0fk", components = { { div = 1000 } } }
  breakpoints[#breakpoints + 1] = { threshold = 1000000, format = prefix .. "%.2fM", components = { { div = 1000000 } } }
  breakpoints[#breakpoints + 1] = { threshold = 1000000000, format = prefix .. "%.2fB", components = { { div = 1000000000 } } }
  return breakpoints
end

local FORMATTER_SPECS = {
  short = { prefix = "", emptyAtZero = false },
  missing = { prefix = "-", emptyAtZero = true },
  absorb = { prefix = "+", emptyAtZero = true },
  healAbsorb = { prefix = "-", emptyAtZero = true },
}

local formatterCache = {}

local function CreateRuleFormatter(spec)
  local util = C_StringUtil
  if not (util and type(util.CreateNumericRuleFormatter) == "function") then
    return nil
  end
  local ok, formatter = pcall(util.CreateNumericRuleFormatter)
  if not ok or not formatter then
    return nil
  end
  ok = pcall(formatter.SetBreakpoints, formatter, Formats.BuildRuleBreakpoints(spec.prefix, spec.emptyAtZero))
  if not ok then
    return nil
  end
  -- Probe with plain Lua constants (never resource values) that the rules
  -- were accepted.
  local probeOk, zeroText = pcall(formatter.FormatNumber, formatter, 0)
  if not probeOk or type(zeroText) ~= "string" then
    return nil
  end
  return formatter, spec.emptyAtZero and zeroText == ""
end

local function CreateAbbreviatedFormatter()
  local util = C_StringUtil
  if not (util and type(util.CreateAbbreviatedNumberFormatter) == "function") then
    return nil
  end
  local ok, formatter = pcall(util.CreateAbbreviatedNumberFormatter)
  if ok and formatter and type(formatter.FormatNumber) == "function" then
    return formatter
  end
  return nil
end

-- Returns formatter, emptiesAtZero, includesPrefix.
--   kind: "short" | "missing" | "absorb" | "healAbsorb"
-- Falls back to the locale AbbreviatedNumberFormatter (no prefix, never
-- empty), or nil when the client offers neither.
function Formats.GetFormatter(kind)
  if not AbbreviationAvailable() then
    return nil, false, false
  end
  local cached = formatterCache[kind]
  if cached then
    return cached.formatter, cached.emptiesAtZero, cached.includesPrefix
  end
  local spec = FORMATTER_SPECS[kind] or FORMATTER_SPECS.short
  local formatter, emptiesAtZero = CreateRuleFormatter(spec)
  local includesPrefix = formatter ~= nil
  if not formatter then
    formatter = CreateAbbreviatedFormatter()
    emptiesAtZero = false
  end
  cached = { formatter = formatter, emptiesAtZero = emptiesAtZero == true, includesPrefix = includesPrefix }
  formatterCache[kind] = cached
  return cached.formatter, cached.emptiesAtZero, cached.includesPrefix
end

function Formats.ResetFormatterCache()
  for key in pairs(formatterCache) do
    formatterCache[key] = nil
  end
end

--------------------------------------------------------------------------------
-- Dead / ghost / offline status (non-secret unit state)
--------------------------------------------------------------------------------

Formats.STATUS_LABELS = {
  OFFLINE = "OFFLINE",
  GHOST = "GHOST",
  DEAD = "DEAD",
}

-- UnitIsConnected, UnitIsGhost and UnitIsDeadOrGhost return plain booleans
-- (no Secret annotations in the 12.2 docs), so ordinary branching is fine.
function Formats.GetUnitStatus(unit)
  if type(UnitIsConnected) == "function" and UnitIsConnected(unit) == false then
    return "OFFLINE"
  end
  if type(UnitIsGhost) == "function" and UnitIsGhost(unit) then
    return "GHOST"
  end
  if type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost(unit) then
    return "DEAD"
  end
  return nil
end

--------------------------------------------------------------------------------
-- Target level / classification prefix (non-secret metadata)
--------------------------------------------------------------------------------

Formats.CLASSIFICATION_MARKERS = {
  elite = "+",
  rareelite = "R+",
  rare = "R",
  worldboss = "B",
}

local function EscapeFormat(text)
  return (tostring(text or ""):gsub("%%", "%%%%"))
end

local function ColorCode(r, g, b)
  return string.format("|cff%02x%02x%02x", math.floor((r or 1) * 255 + 0.5), math.floor((g or 1) * 255 + 0.5), math.floor((b or 1) * 255 + 0.5))
end
Formats.ColorCode = ColorCode

-- Format string for the target name line: a level/classification prefix
-- built from public metadata, then one "%s" for the (possibly Secret) name.
function Formats.BuildNameFormat(level, classification, isBoss, options)
  options = options or {}
  local prefix = ""
  if options.showLevel ~= false and level ~= nil then
    local levelText = (tonumber(level) or 0) > 0 and tostring(level) or "??"
    if options.levelColor then
      prefix = ColorCode(options.levelColor.r, options.levelColor.g, options.levelColor.b) .. levelText .. "|r"
    else
      prefix = levelText
    end
  end
  if options.showClassification ~= false then
    local marker = isBoss and "B" or Formats.CLASSIFICATION_MARKERS[classification or ""]
    if marker then
      prefix = prefix .. marker
    end
  end
  if prefix == "" then
    return "%s"
  end
  return EscapeFormat(prefix) .. " %s"
end
