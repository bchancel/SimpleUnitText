local _, ns = ...

ns.Export = ns.Export or {}
local Export = ns.Export

Export.PREFIX = "SUT1:"

local base64Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function IsFiniteNumber(value)
  return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function SerializeNumber(value)
  if not IsFiniteNumber(value) then
    return "0"
  end

  local serialized = string.format("%.17g", value)
  if serialized:find(",", 1, true) then
    serialized = serialized:gsub(",", ".")
  end
  return serialized
end

local function BuildSortKey(value)
  local valueType = type(value)
  if valueType == "number" then
    return "1:" .. SerializeNumber(value)
  elseif valueType == "string" then
    return "2:" .. value
  elseif valueType == "boolean" then
    return "3:" .. tostring(value)
  end
  return "9:" .. tostring(value)
end

local function SerializeValue(value, seen)
  local valueType = type(value)
  if valueType == "nil" then
    return "nil"
  elseif valueType == "number" then
    return SerializeNumber(value)
  elseif valueType == "boolean" then
    return tostring(value)
  elseif valueType == "string" then
    return string.format("%q", value)
  elseif valueType == "table" then
    seen = seen or {}
    if seen[value] then
      return "{}"
    end
    seen[value] = true

    local fragments = { "{" }
    local entries = {}
    for key, nestedValue in pairs(value) do
      if type(key) == "number" or type(key) == "string" or type(key) == "boolean" then
        entries[#entries + 1] = {
          key = key,
          value = nestedValue,
          sortKey = BuildSortKey(key),
        }
      end
    end

    table.sort(entries, function(left, right)
      return left.sortKey < right.sortKey
    end)

    for _, entry in ipairs(entries) do
      fragments[#fragments + 1] = "[" .. SerializeValue(entry.key, seen) .. "]=" .. SerializeValue(entry.value, seen) .. ","
    end

    fragments[#fragments + 1] = "}"
    seen[value] = nil
    return table.concat(fragments)
  end

  return "nil"
end

local function ValuesEqual(left, right)
  if left == right then
    return true
  end

  if type(left) ~= type(right) then
    return false
  end

  if type(left) ~= "table" then
    return false
  end

  for key, value in pairs(left) do
    if not ValuesEqual(value, right[key]) then
      return false
    end
  end
  for key, value in pairs(right) do
    if left[key] == nil and value ~= nil then
      return false
    end
  end
  return true
end

local function PruneAgainstDefaults(value, defaults)
  if type(value) ~= "table" then
    if defaults ~= nil and ValuesEqual(value, defaults) then
      return nil
    end
    return value
  end

  local result = {}
  for key, nestedValue in pairs(value) do
    local defaultValue = type(defaults) == "table" and defaults[key] or nil
    local prunedValue = PruneAgainstDefaults(nestedValue, defaultValue)
    if prunedValue ~= nil then
      result[key] = prunedValue
    end
  end

  if next(result) == nil and type(defaults) == "table" then
    return nil
  end
  return result
end

local function Base64Encode(text)
  local bytes = { string.byte(text or "", 1, #text) }
  local fragments = {}
  local index = 1

  while index <= #bytes do
    local a = bytes[index] or 0
    local b = bytes[index + 1] or 0
    local c = bytes[index + 2] or 0
    local value = (a * 65536) + (b * 256) + c

    local first = math.floor(value / 262144) % 64 + 1
    local second = math.floor(value / 4096) % 64 + 1
    local third = math.floor(value / 64) % 64 + 1
    local fourth = (value % 64) + 1

    fragments[#fragments + 1] = base64Alphabet:sub(first, first)
    fragments[#fragments + 1] = base64Alphabet:sub(second, second)
    fragments[#fragments + 1] = (index + 1 <= #bytes) and base64Alphabet:sub(third, third) or "="
    fragments[#fragments + 1] = (index + 2 <= #bytes) and base64Alphabet:sub(fourth, fourth) or "="

    index = index + 3
  end

  return table.concat(fragments)
end

local function Base64Decode(text)
  text = tostring(text or ""):gsub("%s+", "")
  local bytes = {}
  local index = 1

  while index <= #text do
    local c1 = text:sub(index, index)
    local c2 = text:sub(index + 1, index + 1)
    local c3 = text:sub(index + 2, index + 2)
    local c4 = text:sub(index + 3, index + 3)

    local v1 = c1 == "=" and 0 or (base64Alphabet:find(c1, 1, true) or 1) - 1
    local v2 = c2 == "=" and 0 or (base64Alphabet:find(c2, 1, true) or 1) - 1
    local v3 = c3 == "=" and 0 or (base64Alphabet:find(c3, 1, true) or 1) - 1
    local v4 = c4 == "=" and 0 or (base64Alphabet:find(c4, 1, true) or 1) - 1

    local value = (v1 * 262144) + (v2 * 4096) + (v3 * 64) + v4
    local a = math.floor(value / 65536) % 256
    local b = math.floor(value / 256) % 256
    local c = value % 256

    bytes[#bytes + 1] = string.char(a)
    if c3 ~= "=" then
      bytes[#bytes + 1] = string.char(b)
    end
    if c4 ~= "=" then
      bytes[#bytes + 1] = string.char(c)
    end

    index = index + 4
  end

  return table.concat(bytes)
end

-- Reads what SerializeValue writes and nothing else. Export strings are shared
-- between players, so they are parsed as data and never run as Lua code.
local MAX_PARSE_DEPTH = 32
local LITERALS = { ["true"] = true, ["false"] = false }

local function ParseString(text, position)
  local fragments = {}
  local index = position + 1
  while true do
    local stop = text:find('["\\]', index)
    if not stop then
      error("unfinished string")
    end
    fragments[#fragments + 1] = text:sub(index, stop - 1)
    if text:sub(stop, stop) == '"' then
      return table.concat(fragments), stop + 1
    end
    -- string.format("%q") escapes: \" \\ \<newline> \r \n and \ddd.
    local digits = text:match("^%d%d?%d?", stop + 1)
    if digits then
      local byte = tonumber(digits)
      if byte > 255 then
        error("invalid escape")
      end
      fragments[#fragments + 1] = string.char(byte)
      index = stop + 1 + #digits
    else
      local escaped = text:sub(stop + 1, stop + 1)
      fragments[#fragments + 1] = escaped == "r" and "\r" or escaped == "n" and "\n" or escaped
      index = stop + 2
    end
  end
end

local function SkipSpace(text, position)
  return text:find("%S", position) or #text + 1
end

local function Expect(text, position, character)
  position = SkipSpace(text, position)
  if text:sub(position, position) ~= character then
    error("expected " .. character)
  end
  return position + 1
end

local function ParseValue(text, position, depth)
  if depth > MAX_PARSE_DEPTH then
    error("nested too deeply")
  end
  position = SkipSpace(text, position)
  local first = text:sub(position, position)
  if first == '"' then
    return ParseString(text, position)
  elseif first == "{" then
    local result = {}
    position = SkipSpace(text, position + 1)
    while text:sub(position, position) ~= "}" do
      local key, value
      key, position = ParseValue(text, Expect(text, position, "["), depth + 1)
      position = Expect(text, position, "]")
      value, position = ParseValue(text, Expect(text, position, "="), depth + 1)
      if key == nil then
        error("missing key")
      end
      result[key] = value
      position = SkipSpace(text, position)
      if text:sub(position, position) == "," then
        position = SkipSpace(text, position + 1)
      elseif text:sub(position, position) ~= "}" then
        error("expected ,")
      end
    end
    return result, position + 1
  end

  local word = text:match("^%a+", position)
  if word == "nil" then
    return nil, position + 3
  elseif word and LITERALS[word] ~= nil then
    return LITERALS[word], position + #word
  end
  local digits = text:match("^%-?[%d%.]+[eE]?[%+%-]?%d*", position)
  local number = digits and tonumber(digits)
  if not number then
    error("unexpected value")
  end
  return number, position + #digits
end

local function ParsePayload(text)
  local ok, payload = pcall(function()
    local start = text:match("^%s*return%s+()")
    if not start then
      error("missing payload")
    end
    local value, position = ParseValue(text, start, 1)
    if SkipSpace(text, position) <= #text then
      error("trailing data")
    end
    return value
  end)
  return ok and payload or nil
end

function Export:BuildPayload(scope, profileName)
  local profileCopy = ns.DB:GetProfileCopy(scope, profileName)
  local defaults = ns.DB:NewDefaultProfile()
  local compactProfile = PruneAgainstDefaults(profileCopy, defaults) or {}

  return {
    version = 1,
    -- Payloads without layoutVersion predate per-element windows; their
    -- main-frame layout is converted on import.
    layoutVersion = ns.DB_VERSION,
    exportedAt = time(),
    sourceScope = scope,
    sourceProfileName = profileName,
    profile = compactProfile,
  }
end

function Export:EncodeProfile(scope, profileName)
  scope = scope or ns.DB:GetActiveScope()
  profileName = profileName or ns.DB:GetActiveProfileName(scope)
  local payload = self:BuildPayload(scope, profileName)
  local serialized = "return " .. SerializeValue(payload)
  return self.PREFIX .. Base64Encode(serialized), payload
end

function Export:Decode(text)
  text = ns.TrimString(text)
  if text == "" then
    return nil, "Paste an export string first."
  end
  if text:sub(1, #self.PREFIX) ~= self.PREFIX then
    return nil, "That does not look like a " .. ns.title .. " export."
  end

  local decoded = Base64Decode(text:sub(#self.PREFIX + 1))
  if decoded == "" then
    return nil, "Failed to decode export data."
  end

  local payload = ParsePayload(decoded)
  if type(payload) ~= "table" then
    return nil, "Invalid export payload."
  end

  if payload.version ~= 1 or type(payload.profile) ~= "table" then
    return nil, "Unsupported export payload."
  end

  return payload
end

function Export:Import(text, targetScope, targetProfileName, replaceCurrent)
  local payload, err = self:Decode(text)
  if not payload then
    return nil, err
  end

  if payload.layoutVersion == nil then
    ns.DB:MigrateLegacyLayout(payload.profile)
  end
  if (tonumber(payload.layoutVersion) or 0) < 5 then
    ns.DB:MigrateSecondaryValueMode(payload.profile and payload.profile.secondary)
  end
  local profile = ns.DB:NewDefaultProfile()
  ns.MergeDefaults(payload.profile, profile)
  profile = payload.profile

  targetScope = targetScope or ns.DB:GetActiveScope()
  if replaceCurrent == true then
    targetProfileName = ns.DB:GetActiveProfileName(targetScope)
  else
    targetProfileName = ns.TrimString(targetProfileName)
    if targetProfileName == "" then
      targetProfileName = payload.sourceProfileName or "Imported"
    end
  end

  -- Stores settings only, activates the profile and, for the account scope,
  -- routes class-owned sections into this character's class layer.
  local stored, importErr = ns.DB:ImportProfile(targetScope, targetProfileName, profile)
  if not stored then
    return nil, importErr
  end

  return {
    scope = targetScope,
    profileName = targetProfileName,
    sourceScope = payload.sourceScope,
    sourceProfileName = payload.sourceProfileName,
  }
end
