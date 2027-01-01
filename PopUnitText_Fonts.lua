local _, ns = ...

local FRIZ = "Fonts\\FRIZQT__.TTF"
local Fonts = { standard = STANDARD_TEXT_FONT or FRIZ }
ns.Fonts = Fonts

-- Old profiles wrote a stock path on every style, even untouched ones.
-- An explicit selection can now pin that same face independently of the HUD.
function Fonts.Choice(style)
  local file = style.fontFile
  if type(file) ~= "string" or file == "" then return "DEFAULT" end
  if not style.fontPinned and (file == FRIZ or file == Fonts.standard) then return "DEFAULT" end
  return file
end

function Fonts.Resolve(choice, global)
  if choice == "DEFAULT" then choice = global end
  if type(choice) ~= "string" or choice == "" or choice == "STANDARD" or choice == "DEFAULT" then
    return Fonts.standard
  end
  return choice
end

-- A shared-media path may no longer be installed on the importing client.
-- Fall back for display without replacing the saved choice.
function Fonts.Apply(region, file, size, flags)
  if file ~= Fonts.standard then
    local ok, loaded = pcall(region.SetFont, region, file, size, flags)
    if ok and loaded then return true end
  end
  region:SetFont(Fonts.standard, size, flags)
  return file == Fonts.standard
end

function Fonts.ApplyStyle(region, style, hud, previewFile)
  local file = previewFile or Fonts.Resolve(Fonts.Choice(style), hud.fontFile)
  local ok = Fonts.Apply(region, file, tonumber(style.size) or 12, style.flags or "")
  if hud.fontShadow == true then
    region:SetShadowOffset(tonumber(hud.shadowOffsetX) or 1, tonumber(hud.shadowOffsetY) or -1)
    region:SetShadowColor(0, 0, 0, ns.Clamp(hud.shadowAlpha or 1, 0, 1))
  else
    region:SetShadowOffset(0, 0)
    region:SetShadowColor(0, 0, 0, 0)
  end
  return ok
end

local builtin = {
  { "Friz Quadrata", FRIZ },
  { "Arial Narrow", "Fonts\\ARIALN.TTF" },
  { "Morpheus", "Fonts\\MORPHEUS.TTF" },
  { "Skurri", "Fonts\\skurri.ttf" },
  { "Nimrod MT", "Fonts\\NIM_____.ttf" },
  { "2002", "Fonts\\2002.TTF" },
  { "2002 Bold", "Fonts\\2002B.TTF" },
}

function Fonts.Key(path)
  return (path:gsub("/", "\\"):lower())
end

-- Rebuild when the picker opens so addons registering after login appear.
function Fonts.Catalog()
  local list, names = {}, {}
  local function Add(label, file)
    if type(file) ~= "string" or file == "" or type(label) ~= "string" then return end
    local key = Fonts.Key(file)
    if names[key] then return end
    names[key] = label
    list[#list + 1] = { label = label, file = file }
  end
  for _, entry in ipairs(builtin) do Add(entry[1], entry[2]) end
  local media = LibStub and LibStub("LibSharedMedia-3.0", true)
  if media then
    local fonts = media:HashTable("font") or {}
    for _, name in ipairs(ns.SortedKeys(fonts)) do Add(name, fonts[name]) end
  end
  if not names[Fonts.Key(Fonts.standard)] then Add(Fonts.Name(Fonts.standard, names), Fonts.standard) end
  table.sort(list, function(a, b) return a.label:lower() < b.label:lower() end)
  return list, names
end

function Fonts.Name(file, names)
  return names[Fonts.Key(file)] or (file:match("([^/\\]+)$") or file):gsub("%.[^%.]+$", "")
end
