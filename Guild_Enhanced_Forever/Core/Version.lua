-- Guild Enhanced Forever: new version alert
-- Addons can't reach the internet (CurseForge): the version is compared with the other players who
-- have the addon. "V:<version>" is sent to the guild at login and to the group or raid when it
-- changes. Hearing a newer version prints one line in the chat, then a reminder at each login until
-- the addon is updated. A player with an older version gets ours back (addon whisper, once) so they
-- are told too. Own prefix, apart from the data messages (Core\Net.lua).
local ADDON, ns = ...
local L = ns.L

local PREFIX = "GUIFVersion"
local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local VERSION = getMeta and getMeta(ADDON, "Version") or "?"
ns.VERSION = VERSION

local CI = C_ChatInfo or {}
local Register = CI.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
local SendAddon = CI.SendAddonMessage or SendAddonMessage

local function numbers(v)
  local t = {}
  for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

-- true when version a is newer than b
function ns.IsNewerVersion(a, b)
  local x, y = numbers(a), numbers(b)
  if #x == 0 or #y == 0 then return false end
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end

local function enabled() return ns.db and not ns.db.noVersionCheck end

local warned = false
local function warn(v)
  if warned then return end
  warned = true
  ns.Print(string.format(L["a new version is available on CurseForge (v%s, you have v%s)."], v, VERSION))
end

local lastSent, replied = {}, {}
local function sendVersion(channel, target)
  if not (enabled() and SendAddon) then return end
  local key, now = channel .. (target or ""), GetTime()
  if lastSent[key] and now - lastSent[key] < 10 then return end
  lastSent[key] = now
  pcall(SendAddon, PREFIX, "V:" .. VERSION, channel, target)
end

local function broadcast()
  if IsInGuild() then sendVersion("GUILD") end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then sendVersion("INSTANCE_CHAT")
  elseif IsInRaid() then sendVersion("RAID")
  elseif IsInGroup() then sendVersion("PARTY") end
end

-- my own messages come back on the guild and group channels
local function isMe(sender)
  local name = tostring(sender or ""):gsub("%-[^%-]*$", "")
  return name == UnitName("player") or name == ns.MyName() or sender == ns.MyName()
end

-- a version heard from another player (sender: as the event gives it, for the whisper back)
local function onPeerVersion(v, sender)
  if not enabled() or not v or v == "" or v == "?" then return end
  if ns.IsNewerVersion(v, VERSION) then
    if not ns.db.newestVersion or ns.IsNewerVersion(v, ns.db.newestVersion) then
      ns.db.newestVersion = v
    end
    warn(v)
  elseif sender and ns.IsNewerVersion(VERSION, v) and not replied[sender] then
    replied[sender] = true
    C_Timer.After(1 + math.random() * 4, function() sendVersion("WHISPER", sender) end)
  end
end

-- /gui version [on|off]
function ns.VersionCommand(arg)
  if arg == "on" or arg == "off" then
    ns.db.noVersionCheck = arg == "off" or nil
    if arg == "on" then broadcast() end
  end
  ns.Print(string.format(L["version %s - new version alert: %s"], VERSION,
    enabled() and ("|cff00ff00" .. L["on"] .. "|r") or ("|cffff5555" .. L["off"] .. "|r")))
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
  if event == "PLAYER_LOGIN" then
    if not ns.db then return end
    -- updated since the last alert: forget it; otherwise remind
    local newest = ns.db.newestVersion
    if newest and not ns.IsNewerVersion(newest, VERSION) then
      ns.db.newestVersion = nil
    elseif newest and enabled() then
      C_Timer.After(8, function() warn(newest) end)
    end
    if Register then pcall(Register, PREFIX) end
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    C_Timer.After(10, broadcast) -- the guild roster isn't ready right at login
  elseif event == "GROUP_ROSTER_UPDATE" then
    C_Timer.After(2, broadcast)
  elseif prefix == PREFIX then
    if ns.Secret(msg, sender) then return end
    local v = type(msg) == "string" and msg:match("^V:(.+)$")
    if v and sender and not isMe(sender) then onPeerVersion(v, sender) end
  end
end)
