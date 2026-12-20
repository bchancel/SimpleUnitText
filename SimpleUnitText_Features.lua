local _, ns = ...

-- Client feature flags. Each flag is detected from what the running client
-- actually provides (never from a version number), so one build runs on
-- 12.1.x and turns the 12.2 features on by itself once the client has them.
-- Flags are read at settings time only, never in the render path.

local Features = {}
ns.Features = Features

-- 12.2.0 tags health / power / absorb / stagger values with
-- Enum.SecretTag.Quantity, and NumericFormatter:FormatNumber accepts Secret
-- arguments only when they carry that tag ("AllowedWhenTaintedIfTagged").
-- In 12.1.x FormatNumber is "AllowedWhenUntainted": giving it a Secret value
-- from addon code fails, so abbreviated numbers (1.84M, +24.1k) are only
-- offered when the tag exists. Without it the presets show full numbers
-- through SetFormattedText, which accepts Secret values in both patches.
local function HasQuantitySecretTag()
  local enum = Enum
  return type(enum) == "table" and type(enum.SecretTag) == "table" and enum.SecretTag.Quantity ~= nil
end

Features.DEFINITIONS = {
  {
    key = "abbreviatedNumbers",
    label = "Short numbers (1.84M, +24.1k)",
    patch = "12.2.0",
    detect = HasQuantitySecretTag,
  },
}

local definitionsByKey = {}
for _, definition in ipairs(Features.DEFINITIONS) do
  definitionsByKey[definition.key] = definition
end

function Features.IsEnabled(key)
  local definition = definitionsByKey[key]
  if not definition then
    return false
  end
  local ok, enabled = pcall(definition.detect)
  return ok and enabled == true
end

function Features.GetDefinition(key)
  return definitionsByKey[key]
end

-- One line per flag, e.g. for /sut features.
function Features.Describe()
  local lines = {}
  for _, definition in ipairs(Features.DEFINITIONS) do
    lines[#lines + 1] = string.format(
      "%s: %s",
      definition.label,
      Features.IsEnabled(definition.key) and "on" or ("off (needs patch " .. definition.patch .. ")")
    )
  end
  return lines
end
