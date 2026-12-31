local _, ns = ...

-- One-time popup about the new name, once per account. New installs never see it.
-- Its flag is renameNoticeSeen, not the rebrandNoticeSeen of the earlier "is
-- becoming" popup, so players who closed that one still see this one.
local Rebrand = {}
ns.Rebrand = Rebrand

local DELAY = 5 -- seconds after login, so it doesn't compete with the loading screen

local waitingForCombat = false
local frame = CreateFrame("Frame")

StaticPopupDialogs["SIMPLEUNITTEXT_REBRAND"] = {
  text = "%s",
  button1 = OKAY or "Okay",
  timeout = 0,
  whileDead = 1,
  hideOnEscape = 1,
  OnHide = function() ns.DB:GetGlobalRoot().renameNoticeSeen = true end,
}

function Rebrand.GetMessage()
  local old, new = "|cffffd100" .. ns.OLD_TITLE .. "|r", "|cffffd100" .. ns.NEW_TITLE .. "|r"
  return old .. " is now " .. new .. "!"
    .. "\n\nIt's the same addon with a new name. Your settings carry over and there's nothing to reinstall."
    .. "\n\nOpen it with |cffffd100/put|r. /sut still works too."
end

function Rebrand:Show()
  StaticPopup_Show("SIMPLEUNITTEXT_REBRAND", Rebrand.GetMessage())
end

local function ShowOnce()
  if ns.DB:GetGlobalRoot().renameNoticeSeen then
    return
  end
  if InCombatLockdown() then
    waitingForCombat = true
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  Rebrand:Show()
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_LOGIN" then
    if ns.freshInstall then -- PopUnitText_Migration.lua
      ns.DB:GetGlobalRoot().renameNoticeSeen = true
      return
    end
    C_Timer.After(DELAY, ShowOnce)
  elseif waitingForCombat then
    waitingForCombat = false
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    ShowOnce()
  end
end)
