-- Guild Enhanced Forever: entries in the game's menus
-- * the addons menu of the minimap (AddonCompartmentFrame): a click opens or closes the window
-- * Esc > Options > AddOns: a page built when first shown (language loaded), with a button that
--   closes the game's options and opens the window
local ADDON, ns = ...
local S, L = ns.Skin, ns.L

local NAME = "Guild Enhanced Forever"

local function closeGameSettings()
  if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
  if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
  if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
end

local function openFromSettings()
  closeGameSettings()
  if ns.Show then ns.Show() end
end

-- Addons menu of the minimap ------------------------------------------------------------------------
local function tooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:AddLine(NAME, 1, 0.82, 0)
  GameTooltip:AddLine("v" .. (ns.VERSION or "?"), 0.6, 0.6, 0.6)
  GameTooltip:AddLine(L["Click to open or close the guild window."], 1, 1, 1, true)
  GameTooltip:Show()
end

local function registerCompartment()
  local cf = AddonCompartmentFrame
  if not (cf and cf.RegisterAddon) or ns.compartment then return end
  ns.compartment = true
  pcall(cf.RegisterAddon, cf, {
    text = NAME,
    icon = ns.ICON,
    notCheckable = true,
    func = function() ns.Toggle() end,
    funcOnEnter = function(button) tooltip(button) end,
    funcOnLeave = function() GameTooltip:Hide() end,
  })
end

-- Esc > Options > AddOns ------------------------------------------------------------------------------
local function buildSettingsPanel(panel)
  local icon = S.Icon(panel, 40)
  icon:SetPoint("TOPLEFT", 16, -16)
  icon.tex:SetTexture(ns.ICON)
  icon.tex:SetTexCoord(0, 1, 0, 1)
  local title = S.Text(panel, 18, "gold")
  title:SetPoint("LEFT", icon, "RIGHT", 12, 4)
  title:SetText(NAME)
  local version = S.Text(panel, 12, "muted")
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  version:SetText("v" .. (ns.VERSION or "?"))

  local hint = S.Text(panel, 13, "text")
  hint:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetWordWrap(true)
  hint:SetText(L["All settings are in the addon window. You can also open it with /gui or the J key."])

  local open = S.Button(panel, L["Open Guild Enhanced"], 200, 26, openFromSettings, "primary")
  open:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -14)
end

local function registerSettings()
  local panel = CreateFrame("Frame")
  panel.name = NAME
  panel:SetScript("OnShow", function(self)
    if not self.built then self.built = true; buildSettingsPanel(self) end -- built late: language is loaded
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end
registerSettings()

-- the compartment entry once the saved language is applied
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", registerCompartment)
