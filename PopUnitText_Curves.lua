local _, ns = ...

ns.Curves = ns.Curves or {}
local Curves = ns.Curves

Curves.discreteCache = Curves.discreteCache or {}

local function GetEnumCurveType(curveType)
  local enumTable = Enum and Enum.LuaCurveType or nil
  if not enumTable then
    return nil
  end
  return enumTable[curveType or "Linear"] or enumTable.Linear
end

function Curves.GetDefinitionDomainMax(definition)
  if type(definition) ~= "table" then
    return 100
  end

  if definition.inputMode == "VALUE" then
    return math.max(1, tonumber(definition.valueRangeMax) or 100)
  end

  return 100
end

function Curves.GetPointRatio(definition, point)
  local domainMax = Curves.GetDefinitionDomainMax(definition)
  local value = tonumber(point and point.value)
  if value == nil then
    value = tonumber(point and point.x) or 0
    if definition and definition.inputMode ~= "VALUE" then
      value = value * 100
    else
      value = value * domainMax
    end
  end

  return ns.Clamp(value / domainMax, 0, 1)
end

function Curves.NormalizeDefinition(definition)
  local normalized = ns.DeepCopy(definition or {})
  normalized.curveType = normalized.curveType or "Linear"
  normalized.inputMode = normalized.inputMode == "VALUE" and "VALUE" or "PERCENT"
  normalized.valueRangeMax = math.max(1, tonumber(normalized.valueRangeMax) or 100)
  normalized.points = normalized.points or {}

  for index = #normalized.points, 1, -1 do
    local point = normalized.points[index]
    if type(point) ~= "table" then
      table.remove(normalized.points, index)
    else
      local domainMax = Curves.GetDefinitionDomainMax(normalized)
      local value = tonumber(point.value)
      if value == nil and point.x ~= nil then
        if normalized.inputMode == "VALUE" then
          value = (tonumber(point.x) or 0) * domainMax
        else
          value = (tonumber(point.x) or 0) * 100
        end
      end

      point.value = ns.Clamp(value or 0, 0, domainMax)
      point.color = ns.CopyColor(point.color)
      point.glow = nil
      point.soundFile = nil
      point.x = nil
    end
  end

  table.sort(normalized.points, function(left, right)
    return Curves.GetPointRatio(normalized, left) < Curves.GetPointRatio(normalized, right)
  end)

  if #normalized.points < 2 then
    local domainMax = Curves.GetDefinitionDomainMax(normalized)
    normalized.points = {
      { value = 0, color = ns.MakeColor(1, 0, 0, 1) },
      { value = domainMax, color = ns.MakeColor(0, 1, 0, 1) },
    }
  end

  return normalized
end

function Curves.NormalizeFixedDefinition(definition)
  local normalized = Curves.NormalizeDefinition(definition)
  for _, point in ipairs(normalized.points) do
    point.value = Curves.GetPointRatio(normalized, point) * 100
  end
  normalized.curveType = "Linear"
  normalized.inputMode = "PERCENT"
  normalized.valueRangeMax = 100
  table.sort(normalized.points, function(left, right)
    return (tonumber(left.value) or 0) < (tonumber(right.value) or 0)
  end)
  return normalized
end

function Curves.BuildColorCurve(definition)
  if not (C_CurveUtil and C_CurveUtil.CreateColorCurve) then
    return nil
  end

  local normalized = Curves.NormalizeFixedDefinition(definition)
  local curve = C_CurveUtil.CreateColorCurve()
  local enumType = GetEnumCurveType(normalized.curveType)
  if enumType and curve.SetType then
    curve:SetType(enumType)
  end

  for _, point in ipairs(normalized.points) do
    curve:AddPoint(
      Curves.GetPointRatio(normalized, point),
      CreateColor(point.color.r, point.color.g, point.color.b, point.color.a)
    )
  end

  return curve
end

function Curves.BuildDiscreteColorCurve(points)
  if not (C_CurveUtil and C_CurveUtil.CreateColorCurve) or type(points) ~= "table" then
    return nil
  end

  local normalized = {}
  for _, point in ipairs(points) do
    local value = tonumber(point and point.value)
    local color = point and point.color
    if value ~= nil and type(color) == "table"
      and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number"
    then
      normalized[#normalized + 1] = {
        value = value,
        color = color,
      }
    end
  end

  if #normalized == 0 then
    return nil
  end

  table.sort(normalized, function(left, right)
    return left.value < right.value
  end)

  local curve = C_CurveUtil.CreateColorCurve()
  local enumType = GetEnumCurveType("Step")
  if enumType and curve.SetType then
    curve:SetType(enumType)
  end

  for _, point in ipairs(normalized) do
    local color = point.color
    curve:AddPoint(point.value, CreateColor(color.r, color.g, color.b, color.a == nil and 1 or color.a))
  end

  return curve
end

function Curves.EvaluatePreview(definition, x)
  local curve = Curves.BuildColorCurve(definition)
  if not curve or not curve.Evaluate then
    return ns.MakeColor(1, 1, 1, 1)
  end

  local ok, color = pcall(curve.Evaluate, curve, ns.Clamp(x or 0, 0, 1))
  if not ok or not color then
    return ns.MakeColor(1, 1, 1, 1)
  end

  local r, g, b, a = color:GetRGBA()
  return ns.MakeColor(r, g, b, a)
end

function Curves.GetDiscreteValueCurve(maxValue)
  maxValue = math.max(1, math.floor(tonumber(maxValue) or 1))
  if Curves.discreteCache[maxValue] then
    return Curves.discreteCache[maxValue]
  end

  if not (C_CurveUtil and C_CurveUtil.CreateCurve) then
    return nil
  end

  local curve = C_CurveUtil.CreateCurve()
  if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
    curve:SetType(Enum.LuaCurveType.Step)
  end

  curve:AddPoint(0.0, 0)
  for value = 1, maxValue do
    curve:AddPoint(value / maxValue, value)
  end

  Curves.discreteCache[maxValue] = curve
  return curve
end

function Curves.GetAbsoluteDiscreteValueCurve(maxValue)
  maxValue = math.max(1, math.floor(tonumber(maxValue) or 1))
  local cacheKey = "abs:" .. maxValue
  if Curves.discreteCache[cacheKey] then
    return Curves.discreteCache[cacheKey]
  end

  if not (C_CurveUtil and C_CurveUtil.CreateCurve) then
    return nil
  end

  local curve = C_CurveUtil.CreateCurve()
  if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
    curve:SetType(Enum.LuaCurveType.Step)
  end

  curve:AddPoint(0, 0)
  for value = 1, maxValue do
    curve:AddPoint(value, value)
  end

  Curves.discreteCache[cacheKey] = curve
  return curve
end

function Curves.GetAbsoluteRatioCurve(maxValue)
  maxValue = math.max(1, math.floor(tonumber(maxValue) or 1))
  local cacheKey = "ratio:" .. maxValue
  if Curves.discreteCache[cacheKey] then
    return Curves.discreteCache[cacheKey]
  end

  if not (C_CurveUtil and C_CurveUtil.CreateCurve) then
    return nil
  end

  local curve = C_CurveUtil.CreateCurve()
  if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
    curve:SetType(Enum.LuaCurveType.Step)
  end

  curve:AddPoint(0, 0)
  for value = 1, maxValue do
    curve:AddPoint(value, value / maxValue)
  end

  Curves.discreteCache[cacheKey] = curve
  return curve
end

-- Numeric Step curve on the 0..1 percentage: 1 below full, 0 at exactly
-- 100%. Evaluated by UnitHealthPercent/UnitPowerPercent and handed to
-- FontString:SetAlpha, so "hide when full" is decided inside the curve and
-- never by a Lua comparison on the (Secret) value.
function Curves.GetFullHideAlphaCurve()
  if Curves.discreteCache.fullHideAlpha then
    return Curves.discreteCache.fullHideAlpha
  end
  if not (C_CurveUtil and C_CurveUtil.CreateCurve) then
    return nil
  end
  local curve = C_CurveUtil.CreateCurve()
  if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
    curve:SetType(Enum.LuaCurveType.Step)
  end
  curve:AddPoint(0, 1)
  curve:AddPoint(1, 0)
  Curves.discreteCache.fullHideAlpha = curve
  return curve
end

-- UnitPowerPercent evaluates this on the client. One combo point is always
-- above 1% of the bar. Use a color channel so SetAlpha receives color data.
function Curves.GetUnspentComboAlphaCurve()
  if not Curves.discreteCache.unspentCombo then
    Curves.discreteCache.unspentCombo = Curves.BuildDiscreteColorCurve({
      { value = 0, color = ns.MakeColor(1, 1, 1, 0) },
      { value = 0.01, color = ns.MakeColor(1, 1, 1, 1) },
    })
  end
  return Curves.discreteCache.unspentCombo
end
