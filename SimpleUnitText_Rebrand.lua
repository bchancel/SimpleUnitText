local _, ns = ...

-- One-time popup about the new name, once per account. Before patch 12.2.0 it
-- says the change is coming; anyone who first updates after the patch is told
-- it has happened. New installs after the patch never see it. The build number
-- only picks the wording: this announces a date, it is not a client feature.
local Rebrand = {}
ns.Rebrand = Rebrand

local DELAY = 5 -- seconds after login, so it doesn't compete with the loading screen
local REBRAND_BUILD = 120200

-- The client replaces this table when saved settings exist, so the same table
-- after loading means a fresh install.
local tableAtLoad = SimpleUnitTextDB
local freshInstall = false
local waitingForCombat = false
local frame = CreateFrame("Frame")

StaticPopupDialogs["SIMPLEUNITTEXT_REBRAND"] = {
  text = "%s",
  button1 = OKAY or "Okay",
  timeout = 0,
  whileDead = 1,
  hideOnEscape = 1,
  OnHide = function() ns.DB:GetGlobalRoot().rebrandNoticeSeen = true end,
}

function Rebrand.IsOfficial()
  return (select(4, GetBuildInfo()) or 0) >= REBRAND_BUILD
end

function Rebrand.GetMessage()
  local old, new = "|cffffd100" .. ns.OLD_TITLE .. "|r", "|cffffd100" .. ns.NEW_TITLE .. "|r"
  local headline, preview
  if Rebrand.IsOfficial() then
    headline, preview = old .. " is now " .. new .. "!", ""
  else
    headline = old .. " is officially becoming " .. new .. " when patch 12.2.0 goes live!"
    preview = " You'll already see the new name in game."
  end
  return headline .. "\n\nIt's the same addon with a new name. Your settings carry over and there's nothing to reinstall." .. preview
    .. "\n\nOpen it with |cffffd100/put|r. /sut still works too."
end

function Rebrand:Show()
  StaticPopup_Show("SIMPLEUNITTEXT_REBRAND", Rebrand.GetMessage())
end

local function ShowOnce()
  if ns.DB:GetGlobalRoot().rebrandNoticeSeen then
    return
  end
  if InCombatLockdown() then
    waitingForCombat = true
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  Rebrand:Show()
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
  if event == "ADDON_LOADED" then
    if name == ns.name then
      freshInstall = SimpleUnitTextDB == tableAtLoad
      self:UnregisterEvent("ADDON_LOADED")
    end
  elseif event == "PLAYER_LOGIN" then
    if freshInstall and Rebrand.IsOfficial() then
      ns.DB:GetGlobalRoot().rebrandNoticeSeen = true
      return
    end
    C_Timer.After(DELAY, ShowOnce)
  elseif waitingForCombat then
    waitingForCombat = false
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    ShowOnce()
  end
end)
