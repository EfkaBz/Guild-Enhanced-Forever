-- Guild Enhanced Forever: "What's new" window. Shown once after an update (not on a first install);
-- /gef new shows it again.
local ADDON, ns = ...
local S, L = ns.Skin, ns.L

-- the new things of this version: icon, title, text (English keys, translated in the locales)
local NEWS = {
  { { "Interface\\Icons\\INV_Misc_PocketWatch_01", "Interface\\Icons\\INV_Misc_Note_06" }, "This week",
    "A new tab in the Achievements page: three weekly challenges for the whole guild, changed at each weekly reset, and the raid bosses the guild has killed since the reset." },
  { { "Interface\\Icons\\Spell_Fire_SelfDestruct", "Interface\\Icons\\INV_Misc_Map_01" }, "Full clears in dungeons",
    "Full clear now works in dungeons too (they have no lockout), with three tiers. New achievement Explorers: fully clear different instances." },
  { { "Interface\\Icons\\INV_Misc_Head_Dragon_01", "Interface\\Icons\\Ability_Warrior_BattleShout" }, "First guild kills",
    "The first time the guild kills a boss, a pop-up and a line in the News page." },
  { { "Interface\\Icons\\INV_Misc_Bone_ElfSkull_01", "Interface\\Icons\\INV_Misc_Trophy_01" }, "Badges and contributors",
    "New Dungeon pillar badge (bosses killed in a guild group), the top contributors in the achievements' tooltips and a badge ranking in the Statistics page." },
  { { "Interface\\Icons\\INV_Misc_Gear_01", "Interface\\Icons\\Trade_Engineering" }, "Fixes",
    "Your roles are now saved for each character: your alts keep their own. Master artisans no longer counts a profession at the cap of a lower rank." },
}

local function version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  return get and get(ADDON, "Version") or "?"
end

local win
local W = 520
local ICON, PAD, GAP = 36, 14, 14 -- icon size, inner margin, space between two entries

local function build()
  win = S.Window("GuildEnhancedForeverWhatsNew", UIParent, W, 200, "", "portrait")
  win:SetFrameStrata("DIALOG")
  win:SetToplevel(true)
  win:SetPoint("CENTER", 0, 60)
  win:Hide()
  S.Draggable(win, win.titleBar)
  if not S.SetPortrait(win, ns.ICON) then
    local icon = win:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 8, -6)
    icon:SetTexture(ns.ICON)
  end
  win.close:SetScript("OnClick", function() win:Hide() end)
  tinsert(UISpecialFrames, "GuildEnhancedForeverWhatsNew")
  win.title:SetText(string.format(L["What's new in %s"], "Guild Enhanced " .. version()))

  local card = CreateFrame("Frame", nil, win)
  card:SetPoint("TOPLEFT", 12, -64)
  card:SetPoint("BOTTOMRIGHT", -12, 48)
  S.Card(card, 6)
  -- entries stacked by their real height (the text wraps, longer in some languages)
  local textW = W - 24 - PAD * 2 - ICON - 12
  local y = -PAD
  for i, n in ipairs(NEWS) do
    if i > 1 then
      local rule = S.Rule(card, nil, 0.35)
      rule:SetPoint("TOPLEFT", PAD, y + GAP / 2)
      rule:SetPoint("TOPRIGHT", -PAD, y + GAP / 2)
    end
    local icon = S.Icon(card, ICON)
    icon:SetPoint("TOPLEFT", PAD, y)
    local list = type(n[1]) == "table" and n[1] or { n[1] }
    local paths = {}
    for _, p in ipairs(list) do paths[#paths + 1] = p end
    paths[#paths + 1] = "Interface\\Icons\\INV_Misc_Note_01"
    icon.tex:SetTexture(S.PickIcon(paths))
    local t = S.Text(card, 13, "gold")
    t:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, 0)
    t:SetWidth(textW)
    t:SetText(L[n[2]])
    local d = S.Text(card, 11, "text")
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
    d:SetWidth(textW)
    d:SetWordWrap(true)
    d:SetJustifyV("TOP")
    d:SetSpacing(2)
    d:SetText(L[n[3]])
    d:SetHeight(d:GetStringHeight() + 2)
    local h = math.max(ICON, t:GetStringHeight() + 4 + d:GetStringHeight())
    y = y - h - GAP
  end
  -- the window fits the entries: title bar 64, card, buttons 48
  win:SetHeight(64 + (-y - GAP + PAD) + 48)
  local hint = S.Text(win, 11, "muted")
  hint:SetPoint("BOTTOMLEFT", 20, 22)
  hint:SetText(L["Type /gef new to see this window again."])
  local ok = S.Button(win, L["OK"], 100, 24, function() win:Hide() end, "primary")
  ok:SetPoint("BOTTOMRIGHT", -16, 16)
end

function ns.ShowWhatsNew()
  if not win then build() end
  win:Show()
  win:Raise()
end

-- once per version, a few seconds after logging in
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if not ns.db then return end
  local v = version()
  if ns.db.seenVersion == v then return end
  local updated = not ns.freshInstall
  ns.db.seenVersion = v
  if updated then C_Timer.After(6, ns.ShowWhatsNew) end
end)

-- /gef new: the window again; /gef anything else: same as /gui
SLASH_GUILDENHANCEDFOREVERGEF1 = "/gef"
SlashCmdList.GUILDENHANCEDFOREVERGEF = function(msg)
  local m = strtrim(msg or ""):lower()
  if m == "new" or m == "news" then
    ns.ShowWhatsNew()
  else
    SlashCmdList.GUILDENHANCEDFOREVER(msg)
  end
end
