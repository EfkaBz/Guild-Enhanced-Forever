-- Guild Enhanced Forever: guild achievements and member badges.
--
-- Guild achievements: tiers (bronze, silver, gold, platinum) reached by the whole guild. Once a tier is
-- reached, the first guildmate who sees it writes it in the shared collection "ach" (kept for good):
-- everybody gets the pop-up, a line in the News page, and the unlocker announces it in the guild chat.
-- Counting: the shared records (boss loot, crafts, events...) only stay a few weeks, so every client
-- counts each record once (ids kept in "seen") and shares its totals in its "tally" record; the
-- guild's value is the highest total known (the guildmate who saw the most).
-- Badges: the same counts per member (boss loot received, crafts made, events attended...); each
-- member shares his own in his "tally" record. Shown in the member card and in the My badges view.
-- Boss kills: a boss killed in a guild group (half the group at least from the guild) is written
-- in the collection "kills"; a full clear too: every boss of a saved instance the same evening
-- (raids), or every usual boss of a dungeon in one run, found in the guild's kills (no lockout).
-- This week: three weekly challenges (the same for the whole guild, drawn from the week number)
-- and the raid bosses down since the weekly reset. First guild kills: a line in the News page.
local _, ns = ...
local S, L = ns.Skin, ns.L
local C, color = S.C, S.Color
local Sync = ns.Sync
local now = GetServerTime or time
local DAY = 86400

local PAGE = 12
local CARD_H, GAP = 80, 10
local TIER_NAMES = { "Bronze", "Silver", "Gold", "Platinum" }
local TIER_COLORS = { { 0.85, 0.53, 0.25 }, { 0.78, 0.8, 0.86 }, { 1, 0.82, 0.1 }, { 0.55, 0.9, 1 } }
local TIER_POINTS = { 10, 25, 50, 100 }
local SINGLE_POINTS = 50

local function I(...) return { ... } end
local function icon(name) return "Interface\\Icons\\" .. name end

-- Definitions -------------------------------------------------------------------------------------
-- key, category, name, description (%d = the tier's goal), tiers (goals), icon candidates
local CATS = {
  { "members", "Members", I(icon("Spell_Holy_PrayerOfFortitude"), icon("INV_Misc_GroupNeedMore")) },
  { "raids", "Dungeons and raids", I(icon("INV_Misc_Head_Dragon_01"), icon("Ability_Warrior_BattleShout")) },
  { "profs", "Professions", I(icon("Trade_BlackSmithing"), icon("INV_Hammer_20")) },
  { "life", "Guild life", I(icon("INV_Misc_Note_06"), icon("INV_Scroll_03")) },
  { "games", "Mini-games", I(icon("INV_Misc_Dice_01"), icon("INV_Misc_Dice_02")) },
  { "badges", "My badges", I(icon("INV_Misc_Ribbon_01"), icon("INV_Misc_Trophy_01")) },
  { "week", "This week", I(icon("INV_Misc_PocketWatch_01"), icon("INV_Misc_Note_06")) },
}

local ACH = {
  { key = "members", cat = "members", name = "A growing family", desc = "Have %d members in the guild.",
    tiers = { 10, 50, 100, 250 }, icon = I(icon("Spell_Holy_PrayerOfFortitude"), icon("INV_Misc_GroupNeedMore")) },
  { key = "maxlevel", cat = "members", name = "At the top", desc = "Have %d members at the maximum level.",
    tiers = { 5, 25, 50, 100 }, icon = I(icon("Spell_Holy_SurgeOfLight"), icon("Spell_Holy_HolyBolt")) },
  { key = "classes", cat = "members", name = "Every class",
    desc = "A member at the maximum level in every class of the guild.",
    tiers = "classes", icon = I(icon("INV_Misc_Book_11"), icon("Spell_Holy_MagicalSentry")) },
  { key = "veterans", cat = "members", name = "Faithful to the post",
    desc = "Have %d members in the guild for more than a year.",
    tiers = { 10, 25, 50 }, icon = I(icon("INV_Misc_PocketWatch_01"), icon("INV_Misc_PocketWatch_02")) },
  { key = "peak", cat = "members", name = "Big night crowd", desc = "Have %d members online at the same time.",
    tiers = { 20, 40, 60 }, icon = I(icon("Spell_Holy_PrayerofSpirit"), icon("INV_Misc_GroupLooking")) },

  { key = "loot", cat = "raids", name = "Boss loot", desc = "Obtain %d items from bosses.",
    tiers = { 50, 250, 1000 }, icon = I(icon("INV_Box_02"), icon("INV_Misc_Bag_10")) },
  { key = "epic", cat = "raids", name = "Rain of epics", desc = "Obtain %d epic items from bosses.",
    tiers = { 25, 100, 500 }, icon = I(icon("INV_Chest_Plate16"), icon("INV_Misc_Gem_Amethyst_02")) },
  { key = "legend", cat = "raids", name = "Living legend", desc = "A member obtains a legendary item.",
    tiers = { 1 }, icon = I(icon("INV_Sword_39"), icon("INV_Misc_Gem_Pearl_04")) },
  { key = "kills", cat = "raids", name = "Boss hunters",
    desc = "Kill %d bosses in a guild group (at least half of the group from the guild).",
    tiers = { 25, 100, 500 }, icon = I(icon("Ability_Warrior_BattleShout"), icon("INV_Misc_Head_Dragon_01")) },
  { key = "fullraid", cat = "raids", name = "100% guild raid",
    desc = "Kill a raid boss with a raid made only of guild members.",
    tiers = { 1 }, icon = I(icon("INV_Misc_Head_Dragon_Black"), icon("INV_Misc_Head_Dragon_01")) },
  { key = "clear", cat = "raids", name = "Full clear",
    desc = "Complete %d full clears (every boss of an instance in one run, in a guild group).",
    tiers = { 1, 10, 50 }, icon = I(icon("Spell_Fire_SelfDestruct"), icon("Spell_Fire_Fireball02")) },
  { key = "explorer", cat = "raids", name = "Explorers", desc = "Fully clear %d different instances.",
    tiers = { 3, 6, 10 }, icon = I(icon("INV_Misc_Map_01"), icon("INV_Misc_Spyglass_02")) },

  { key = "masters", cat = "profs", name = "Master artisans",
    desc = "Have a member at the maximum skill in %d professions.",
    tiers = { 3, 6, 9 }, icon = I(icon("Trade_BlackSmithing"), icon("INV_Hammer_20")) },
  { key = "crafts", cat = "profs", name = "At everyone's service", desc = "Fulfill %d craft requests.",
    tiers = { 25, 100, 500 }, icon = I(icon("Trade_Engineering"), icon("INV_Gizmo_01")) },
  { key = "recipes", cat = "profs", name = "Encyclopedia", desc = "Know %d recipes in the guild.",
    tiers = { 250, 1000, 2500 }, icon = I(icon("INV_Misc_Book_09"), icon("INV_Misc_Book_01")) },

  { key = "events", cat = "life", name = "Busy calendar", desc = "Organize %d events.",
    tiers = { 10, 50, 200 }, icon = I(icon("INV_Misc_Note_06"), icon("INV_Scroll_08")) },
  { key = "attend", cat = "life", name = "Everybody's here", desc = "Have %d members signed up for one event.",
    tiers = { 10, 25, 40 }, icon = I(icon("Spell_Holy_PrayerOfHealing"), icon("INV_Misc_GroupNeedMore")) },
  { key = "board", cat = "life", name = "The board speaks", desc = "Publish %d announcements on the board.",
    tiers = { 25, 100, 500 }, icon = I(icon("INV_Misc_Note_02"), icon("INV_Scroll_03")) },
  { key = "recruits", cat = "life", name = "Welcome aboard", desc = "Welcome %d new recruits.",
    tiers = { 10, 50, 100 }, icon = I(icon("INV_Letter_15"), icon("INV_Letter_09")) },

  { key = "games", cat = "games", name = "Let's play!", desc = "Play %d mini-games in the guild.",
    tiers = { 50, 250, 1000 }, icon = I(icon("INV_Misc_Dice_01"), icon("INV_Misc_Dice_02")) },
  { key = "tourneys", cat = "games", name = "Competitive spirit", desc = "Finish %d tournaments.",
    tiers = { 1, 5, 20 }, icon = I(icon("INV_Misc_Trophy_01"), icon("INV_Misc_Ribbon_01")) },
  { key = "chess", cat = "games", name = "Grand master", desc = "A member wins %d chess games.",
    tiers = { 25 }, icon = I(icon("INV_Misc_Crown_01"), icon("INV_Crown_01")) },
}

-- member badges (unit: the goals are shown divided by it, years for the veteran)
local BADGES = {
  { key = "veteran", name = "Veteran", desc = "Be in the guild for %d year(s).", tiers = { 365, 730, 1095 }, unit = 365,
    icon = I(icon("INV_Misc_PocketWatch_01"), icon("INV_Misc_PocketWatch_02")) },
  { key = "raids", name = "Raid pillar", desc = "Take part in %d events.", tiers = { 10, 50, 100 },
    icon = I(icon("Ability_Warrior_BattleShout"), icon("INV_Shield_06")) },
  { key = "crafts", name = "Devoted artisan", desc = "Make %d craft requests.", tiers = { 10, 50, 200 },
    icon = I(icon("Trade_BlackSmithing"), icon("INV_Hammer_20")) },
  { key = "epic", name = "Lucky", desc = "Receive %d epic items from bosses.", tiers = { 10 },
    icon = I(icon("INV_Misc_Coin_02"), icon("INV_Misc_Gem_Amethyst_02")) },
  { key = "champion", name = "Champion", desc = "Win a tournament.", tiers = { 1 },
    icon = I(icon("INV_Misc_Trophy_01"), icon("INV_Crown_01")) },
  { key = "chat", name = "Chatterbox", desc = "Send %d messages in the guild chat.", tiers = { 1000 },
    icon = I(icon("INV_Letter_15"), icon("INV_Misc_Note_01")) },
  { key = "bosses", name = "Dungeon pillar", desc = "Kill %d bosses in a guild group.", tiers = { 25, 100, 500 },
    icon = I(icon("INV_Misc_Bone_ElfSkull_01"), icon("Ability_Warrior_BattleShout")) },
}

-- guild achievement -> member counter: the top contributors shown in the card's tooltip
local CONTRIB = { loot = "loot", epic = "epic", kills = "bosses", crafts = "crafts", events = "org", board = "post" }

local BY_KEY = {}
for _, a in ipairs(ACH) do BY_KEY[a.key] = a end

-- Helpers ----------------------------------------------------------------------------------------
local function db()
  local t = ns.GuildTable("ach")
  t.seen = t.seen or {}
  t.g = t.g or {}
  t.p = t.p or {}
  t.mine = t.mine or {}
  t.ci = t.ci or {} -- instances fully cleared (Explorers)
  t.fk = t.fk or {} -- first guild kill of each boss: encounter -> { t, b = boss, i = instance, old }
  t.start = t.start or now()
  return t
end

-- a guildmate's roster name (the records use full or short names)
local function canon(name)
  if type(name) ~= "string" or name == "" then return nil end
  local m = ns.byName[name] or ns.byName[ns.Short(name)]
  return m and m.name or name
end

local GetInfoItem = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function quality(link)
  local q = select(3, GetInfoItem(link))
  if q then return q end
  local hex = (link:match("^|c(%x%x%x%x%x%x%x%x)") or ""):lower()
  for i = 0, 8 do
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[i]
    if c and c.hex and c.hex:lower():find(hex, 1, true) then return i end
  end
  return 2
end

local function maxLevel()
  return (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion())
    or (GetMaxPlayerLevel and GetMaxPlayerLevel()) or MAX_PLAYER_LEVEL or 60
end

local function joinDate(m)
  local r = Sync.Get("joined", m.short) or Sync.Get("joined", m.name)
  return r and r.d
end

local function tierName(i, n) return n == 1 and L["Completed"] or L[TIER_NAMES[i]] end
local function tierPoints(i, n) return n == 1 and SINGLE_POINTS or TIER_POINTS[i] end

-- Counting -----------------------------------------------------------------------------------------
local dirty
local function once(d, id)
  if d.seen[id] then return false end
  d.seen[id] = now()
  dirty = true
  return true
end
local function bump(d, key, by) d.g[key] = (d.g[key] or 0) + (by or 1); dirty = true end
local function best(d, key, v) if v and v > (d.g[key] or 0) then d.g[key] = v; dirty = true end end
local function bumpP(d, name, key)
  name = canon(name)
  if not name then return end
  local p = d.p[name] or {}
  d.p[name] = p
  p[key] = (p[key] or 0) + 1
  dirty = true
end

local clearRuns = {}  -- the full clears found in the kills (detectClears)
local freshKills = {} -- first guild kills of the last scan (pop-up)

local function scan()
  if not Sync.Started() or not IsInGuild() then return end
  local d, t = db(), now()
  for _, r in ipairs(Sync.All("bossloot")) do
    if type(r.link) == "string" and once(d, "l|" .. r.id) then
      bump(d, "loot")
      local q = quality(r.link)
      if q >= 4 then bump(d, "epic"); bumpP(d, r.who, "epic") end
      if q >= 5 then bump(d, "legend") end
    end
  end
  for _, r in ipairs(Sync.All("craft")) do
    if r.st == "done" and r.crafter and once(d, "c|" .. r.id) then
      bump(d, "crafts")
      bumpP(d, r.crafter, "crafts")
    end
  end
  for _, r in ipairs(Sync.All("events")) do
    if once(d, "e|" .. r.id) then bump(d, "events") end
  end
  local yes = {}
  for _, r in ipairs(Sync.All("rsvp")) do
    if r.st == "yes" and r.ev then
      yes[r.ev] = (yes[r.ev] or 0) + 1
      local ev = Sync.Get("events", r.ev)
      if ev and type(ev.t) == "number" and ev.t <= t and once(d, "r|" .. r.id) then bumpP(d, r.who, "raids") end
    end
  end
  for _, n in pairs(yes) do best(d, "attend", n) end
  for _, r in ipairs(Sync.All("board")) do
    if once(d, "b|" .. r.id) then bump(d, "board") end
  end
  for _, r in ipairs(Sync.All("joined")) do
    if type(r.d) == "number" and r.d >= d.start - DAY and once(d, "j|" .. r.id) then bump(d, "recruits") end
  end
  if ns.TourneyChampion then
    for _, r in ipairs(Sync.All("tourney")) do
      local champ = ns.TourneyChampion(r)
      if champ and once(d, "t|" .. r.id) then
        bump(d, "tourneys")
        bumpP(d, champ, "champion")
      end
    end
  end
  local fkInit = d.fkInit
  if not fkInit then d.fkInit = t end
  for _, r in ipairs(Sync.All("kills")) do
    if r.kind == "clear" then
      if once(d, "x|" .. r.id) then bump(d, "clear") end
      if r.iid and not d.ci[tostring(r.iid)] then d.ci[tostring(r.iid)] = true; dirty = true end
    else
      if once(d, "k|" .. r.id) then
        bump(d, "kills")
        if r.full then bump(d, "fullraid") end
      end
      -- the guildmates of the group (Dungeon pillar badge)
      if type(r.who) == "string" and once(d, "p|" .. r.id) then
        for name in r.who:gmatch("[^,]+") do bumpP(d, name, "bosses") end
      end
      -- first guild kill of a boss: the kills from before the first count only mark the bosses known
      if r.enc and type(r.t) == "number" then
        local fk = d.fk[r.enc]
        if not fk or r.t < fk.t then
          local old = not fkInit or r.t < fkInit
          d.fk[r.enc] = { t = r.t, b = r.boss, i = r.inst, old = (old or (fk and fk.old)) or nil }
          if not fk and not old and r.t > t - 1800 then freshKills[#freshKills + 1] = d.fk[r.enc] end
        end
      end
    end
  end
  -- the full clears found in the kills (dungeons, see detectClears)
  for _, run in ipairs(clearRuns) do
    if once(d, "x|" .. run.id) then bump(d, "clear") end
    if run.iid and not d.ci[tostring(run.iid)] then d.ci[tostring(run.iid)] = true; dirty = true end
  end
  local nci = 0
  for _ in pairs(d.ci) do nci = nci + 1 end
  best(d, "explorer", nci)
  -- members' contributions (tooltips of the guild achievements)
  for _, r in ipairs(Sync.All("bossloot")) do
    if r.who and once(d, "L|" .. r.id) then bumpP(d, r.who, "loot") end
  end
  for _, r in ipairs(Sync.All("events")) do
    if r.by and not r.del and once(d, "o|" .. r.id) then bumpP(d, r.by, "org") end
  end
  for _, r in ipairs(Sync.All("board")) do
    if r.by and not r.del and once(d, "B|" .. r.id) then bumpP(d, r.by, "post") end
  end
  -- mini-games: each game counts for its two players
  local played, chess = 0, 0
  for _, r in ipairs(Sync.All("gstats")) do
    for game, s in pairs(type(r.s) == "table" and r.s or {}) do
      if type(s) == "table" then
        played = played + (tonumber(s[1]) or 0) + (tonumber(s[2]) or 0) + (tonumber(s[3]) or 0)
        if game == "chess" then chess = math.max(chess, tonumber(s[1]) or 0) end
      end
    end
  end
  best(d, "games", math.floor(played / 2))
  best(d, "chess", chess)
  best(d, "peak", ns.numOnline or 0)
  -- old ids: the records they count are long gone
  for id, st in pairs(d.seen) do if t - st > 450 * DAY then d.seen[id] = nil end end
end

-- Shared totals --------------------------------------------------------------------------------------
Sync.Register("tally", {
  keep = 400 * DAY,
  expired = function(r, t) return (r.v or 0) < t - 400 * DAY end,
  validate = function(rec) return rec.id == rec.ed and type(rec.g) == "table" and type(rec.p) == "table" end,
})

local function sameCounts(a, b)
  a, b = a or {}, b or {}
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k, v in pairs(b) do if a[k] ~= v then return false end end
  return true
end

local publishPending
local function publish()
  if publishPending then return end
  publishPending = true
  C_Timer.After(20, function()
    publishPending = nil
    if not Sync.Started() then return end
    local d, me = db(), ns.MyName()
    local g, p = {}, {}
    for k, v in pairs(d.g) do if type(v) == "number" and v > 0 then g[k] = v end end
    for k, v in pairs(d.p[me] or {}) do if type(v) == "number" and v > 0 then p[k] = v end end
    local old = Sync.Get("tally", me)
    if old and sameCounts(old.g, g) and sameCounts(old.p, p) then return end
    Sync.Put("tally", { id = me, g = g, p = p }, true)
  end)
end

-- the guild's total of a counter: the highest one known
local function gval(key)
  local v = db().g[key] or 0
  for _, r in ipairs(Sync.All("tally")) do
    local x = type(r.g) == "table" and tonumber(r.g[key])
    if x and x > v then v = x end
  end
  return v
end

-- a member's own counter: his shared total or what this client counted
local function pval(name, key)
  name = canon(name)
  if not name then return 0 end
  local d = db()
  local v = (d.p[name] and d.p[name][key]) or 0
  local r = Sync.Get("tally", name)
  local x = r and type(r.p) == "table" and tonumber(r.p[key])
  if x and x > v then v = x end
  return v
end

-- Values -------------------------------------------------------------------------------------------
local classTotal = 1
local LIVE = {
  members = function() return #ns.members end,
  maxlevel = function()
    local n, top = 0, maxLevel()
    for _, m in ipairs(ns.members) do if (m.level or 0) >= top then n = n + 1 end end
    return n
  end,
  classes = function()
    local all, top, done = {}, maxLevel(), {}
    for _, m in ipairs(ns.members) do
      if m.classFile then
        all[m.classFile] = true
        if (m.level or 0) >= top then done[m.classFile] = true end
      end
    end
    local n, total = 0, 0
    for c in pairs(all) do total = total + 1; if done[c] then n = n + 1 end end
    classTotal = math.max(1, total)
    return n
  end,
  veterans = function()
    local n, limit = 0, now() - 365 * DAY
    for _, m in ipairs(ns.members) do
      local jd = joinDate(m)
      if jd and jd <= limit then n = n + 1 end
    end
    return n
  end,
  peak = function() return math.max(gval("peak"), ns.numOnline or 0) end,
  masters = function()
    -- the maximum skill: the game's cap (the highest one seen, 300 at least), not the member's
    -- current rank (75/75 at Apprentice is not a master)
    local by, cap = {}, 300
    for _, r in ipairs(Sync.All("prof")) do
      for _, p in ipairs(type(r.p) == "table" and r.p or {}) do
        if p.k then
          cap = math.max(cap, tonumber(p.m) or 0)
          by[p.k] = math.max(by[p.k] or 0, tonumber(p.r) or 0)
        end
      end
    end
    local n = 0
    for _, r in pairs(by) do if r >= cap then n = n + 1 end end
    db().g.masters = nil -- (an old, wrong count)
    return n
  end,
  recipes = function()
    local codes, n = {}, 0
    for _, r in ipairs(Sync.All("prof")) do
      for _, p in ipairs(type(r.p) == "table" and r.p or {}) do
        for c in (type(p.rc) == "string" and p.rc or ""):gmatch("[^,]+") do
          if not codes[c] then codes[c] = true; n = n + 1 end
        end
      end
    end
    best(db(), "recipes", n)
    return math.max(n, gval("recipes"))
  end,
}

local function tiersOf(a)
  if a.tiers == "classes" then return { classTotal } end
  return a.tiers
end

local function value(a)
  if LIVE[a.key] then return LIVE[a.key]() end
  return gval(a.key)
end

local function badgeValue(b, name)
  if b.key == "veteran" then
    local m = ns.byName[name] or ns.byName[ns.Short(name or "")]
    local jd = m and joinDate(m)
    return jd and math.max(0, math.floor((now() - jd) / DAY)) or 0
  end
  return pval(name, b.key)
end

-- tiers of a badge reached by a member
local function badgeTier(b, name)
  local v, tier = badgeValue(b, name), 0
  for i, goal in ipairs(b.tiers) do if v >= goal then tier = i end end
  return tier, v
end

local function unlockedAt(key, i)
  local r = Sync.Get("ach", key .. ":" .. i)
  return r and (r.t or r.v)
end

-- guild achievement points: every tier unlocked
function ns.AchievementPoints()
  local pts = 0
  for _, a in ipairs(ACH) do
    local tiers = tiersOf(a)
    for i = 1, #tiers do if unlockedAt(a.key, i) then pts = pts + tierPoints(i, #tiers) end end
  end
  return pts
end

-- the badges a member earned: { icon, name, tier name, color, description }
function ns.MemberBadges(m)
  local list = {}
  if not m then return list end
  for _, b in ipairs(BADGES) do
    local tier = badgeTier(b, m.name)
    if tier > 0 then
      local goal = b.tiers[tier] / (b.unit or 1)
      list[#list + 1] = { icon = b.icon, name = L[b.name], tier = tierName(tier, #b.tiers),
        color = TIER_COLORS[#b.tiers == 1 and 3 or tier], desc = string.format(L[b.desc], goal) }
    end
  end
  return list
end

-- the achievements unlocked, for the News page: { t, icon, name, tier }
function ns.AchievementNews()
  local list = {}
  for _, r in ipairs(Sync.All("ach")) do
    local a = BY_KEY[r.k or ""]
    if a then
      local n = #tiersOf(a)
      list[#list + 1] = { t = r.t or r.v, icon = a.icon, name = L[a.name], tier = tierName(r.tier or 1, n),
        desc = string.format(L[a.desc], tiersOf(a)[r.tier or 1] or 0) }
    end
  end
  return list
end

local BOSS_ICON = I(icon("INV_Misc_Head_Dragon_01"), icon("Ability_Warrior_BattleShout"))

-- the first guild kills, for the News page: { t, icon, name = boss, inst, fk = true }
function ns.FirstKillNews()
  local list = {}
  for _, fk in pairs(db().fk) do
    if not fk.old and type(fk.t) == "number" then
      list[#list + 1] = { t = fk.t, icon = BOSS_ICON, name = fk.b or "?", inst = fk.i or "", fk = true }
    end
  end
  return list
end

-- the members who contributed the most to a counter: { { name, value } } (3 at most)
local function topContrib(key)
  local d, vals = db(), {}
  for name in pairs(d.p) do vals[name] = true end
  for _, r in ipairs(Sync.All("tally")) do if r.id then vals[r.id] = true end end
  local list = {}
  for name in pairs(vals) do
    if ns.byName[name] or ns.byName[ns.Short(name)] then
      local v = pval(name, key)
      if v > 0 then list[#list + 1] = { name, v } end
    end
  end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  for i = #list, 4, -1 do list[i] = nil end
  return list
end

-- a member's badge points and badges earned
local function memberBadgePoints(name)
  local pts, n = 0, 0
  for _, b in ipairs(BADGES) do
    local tier = badgeTier(b, name)
    if tier > 0 then
      n = n + 1
      for k = 1, tier do pts = pts + tierPoints(k, #b.tiers) end
    end
  end
  return pts, n
end

-- the members ranked by badge points (Statistics page): { { m, pts, n } }, best first
function ns.BadgeRanking()
  local list = {}
  for _, m in ipairs(ns.members) do
    local pts, n = memberBadgePoints(m.name)
    if pts > 0 then list[#list + 1] = { m = m, pts = pts, n = n } end
  end
  table.sort(list, function(a, b)
    if a.pts ~= b.pts then return a.pts > b.pts end
    return (a.m.short or "") < (b.m.short or "")
  end)
  return list
end

-- Unlocking ----------------------------------------------------------------------------------------
local ready -- the shared data had time to arrive (no unlock nor pop-up before)
local pendingUnlock = {}
local function achLabel(a, i)
  return L[a.name] .. " (" .. tierName(i, #tiersOf(a)) .. ")"
end

-- the guild chat line, ready in the chat box: the player sends it himself (the game blocks addons
-- that send chat messages on their own)
local function announce(list)
  local text
  if #list == 1 then
    text = string.format(L["[Guild Enhanced] The guild earned the achievement: %s!"], list[1].label)
  else
    text = string.format(L["[Guild Enhanced] The guild earned %d achievements!"], #list)
  end
  if ChatFrame_OpenChat then ChatFrame_OpenChat("/g " .. text) end
end

local function unlock(a, i)
  local id = a.key .. ":" .. i
  if pendingUnlock[id] then return end
  pendingUnlock[id] = true
  -- a little wait: another guildmate may write it first
  C_Timer.After(1 + math.random() * 5, function()
    pendingUnlock[id] = nil
    if Sync.Get("ach", id) or not Sync.Started() then return end
    Sync.Put("ach", { id = id, k = a.key, tier = i, t = now() })
  end)
end

local function checkUnlocks()
  if not ready then return end
  for _, a in ipairs(ACH) do
    local v, tiers = value(a), tiersOf(a)
    for i, goal in ipairs(tiers) do
      if v >= goal and not unlockedAt(a.key, i) then unlock(a, i) end
    end
  end
end

-- my own new badges: a pop-up (the first time, the badges already earned are only noted)
local function checkMyBadges()
  if not ready then return end
  local d, me = db(), ns.MyName()
  local fresh = {}
  for _, b in ipairs(BADGES) do
    local tier = badgeTier(b, me)
    for i = 1, tier do
      local id = b.key .. ":" .. i
      if not d.mine[id] then
        d.mine[id] = now()
        if d.mineInit then fresh[#fresh + 1] = { b, i } end
      end
    end
  end
  d.mineInit = true
  if #fresh == 0 then return end
  local b, i = fresh[#fresh][1], fresh[#fresh][2]
  ns.Notify({ icon = b.icon, title = L["New badge"],
    text = #fresh == 1 and (L[b.name] .. "  ·  " .. tierName(i, #b.tiers))
      or string.format(L["You earned %d badges!"], #fresh),
    buttons = { { L["View"], function() ns.ShowAchievements("badges") end, true } } })
end

-- pop-ups for the achievements unlocked (several at once: one pop-up)
local toastBatch = {}
local function flushToasts()
  local list = toastBatch
  toastBatch = {}
  if #list == 0 then return end
  local first = list[1]
  local view = function() ns.ShowAchievements(#list == 1 and first.cat or nil) end
  -- the one who unlocked it can announce it in the guild chat (one click, then Enter)
  local mine = false
  for _, it in ipairs(list) do if it.mine then mine = true end end
  local buttons = mine and { { L["Announce"], function() announce(list) end, true }, { L["View"], view } }
    or { { L["View"], view, true } }
  ns.Notify({ icon = #list == 1 and first.icon or I(icon("INV_Misc_Trophy_01"), icon("INV_Crown_01"), icon("INV_Misc_Ribbon_01")), title = L["Guild achievement"],
    text = #list == 1 and first.label or string.format(L["The guild earned %d achievements!"], #list),
    color = C.gold, buttons = buttons })
end

Sync.Register("ach", {
  keep = 3650 * DAY,
  validate = function(rec)
    local a = BY_KEY[rec.k or ""]
    return a ~= nil and type(rec.tier) == "number" and rec.tier >= 1 and rec.tier <= 4
      and rec.id == rec.k .. ":" .. rec.tier and ns.byName[rec.ed or ""] ~= nil
  end,
  changed = function(rec, old)
    if old or rec.del or not ready then return end
    if (rec.t or rec.v or 0) < now() - 600 then return end
    local a = BY_KEY[rec.k]
    if not a then return end
    local first = #toastBatch == 0
    toastBatch[#toastBatch + 1] = { icon = a.icon, label = achLabel(a, rec.tier), cat = a.cat,
      mine = rec.ed == ns.MyName() }
    if first then C_Timer.After(3, flushToasts) end
  end,
})

-- Boss kills -----------------------------------------------------------------------------------------
Sync.Register("kills", {
  keep = 90 * DAY,
  expired = function(r, t) return (r.t or 0) < t - 90 * DAY end,
  validate = function(rec) return type(rec.t) == "number" and ns.byName[rec.ed or ""] ~= nil end,
})

local function safe(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

-- size of my group and how many of them are guildmates
local function groupGuildmates()
  local units = {}
  if IsInRaid and IsInRaid() then
    for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
  else
    units[1] = "player"
    for i = 1, (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) do units[#units + 1] = "party" .. i end
  end
  local n, g, names = 0, 0, {}
  for _, u in ipairs(units) do
    if UnitExists(u) then
      n = n + 1
      local name = UnitName(u)
      if u == "player" or UnitIsUnit(u, "player") then
        g = g + 1
        names[#names + 1] = ns.MyName()
      elseif safe(name) and ns.byName[name] then
        g = g + 1
        names[#names + 1] = ns.byName[name].name
      end
    end
  end
  return n, g, names
end

local waitClear
local function onKill(encounterID, name, difficulty)
  if not Sync.Started() or not IsInGroup or not IsInGroup() then return end
  local n, g, names = groupGuildmates()
  if n < 2 or g * 2 < n then return end
  local instName, instType, _, _, _, _, _, instID = GetInstanceInfo()
  local id = tostring(encounterID) .. ":" .. tostring(difficulty or 0) .. ":" .. math.floor(now() / 1800)
  if not Sync.Get("kills", id) then
    local raid = IsInRaid and IsInRaid() or false
    Sync.Put("kills", { id = id, boss = safe(name) and name or nil, enc = encounterID, inst = instName, iid = instID,
      diff = difficulty, it = instType == "raid" and "raid" or nil, who = table.concat(names, ","),
      n = n, g = g, full = raid and n >= 10 and g == n or nil, t = now() })
  end
  if RequestRaidInfo and GetSavedInstanceInfo then
    waitClear = { iid = instID, inst = instName, diff = difficulty, at = GetTime() }
    RequestRaidInfo()
  end
end

-- after a kill: every boss of the saved instance down, the same evening, in a guild group
local function checkClear()
  local w = waitClear
  if not w then return end
  if GetTime() - w.at > 20 then waitClear = nil return end
  -- (an UPDATE_INSTANCE_INFO sent for something else may come before the answer: kept until found)
  for i = 1, (GetNumSavedInstances and GetNumSavedInstances() or 0) do
    local name, lockID, _, diff, _, _, _, _, _, _, numEnc, progress = GetSavedInstanceInfo(i)
    if name == w.inst and (not w.diff or diff == w.diff) and (numEnc or 0) >= 2 and (progress or 0) >= numEnc then
      waitClear = nil
      local bosses, n, since = {}, 0, now() - 12 * 3600
      for _, r in ipairs(Sync.All("kills")) do
        if r.kind ~= "clear" and r.iid == w.iid and (r.t or 0) >= since and r.enc and not bosses[r.enc] then
          bosses[r.enc] = true
          n = n + 1
        end
      end
      local id = "clear:" .. tostring(lockID)
      if n >= numEnc and not Sync.Get("kills", id) then
        Sync.Put("kills", { id = id, kind = "clear", inst = w.inst, iid = w.iid, t = now() })
      end
      return
    end
  end
end

-- Dungeons have no lockout (GetSavedInstanceInfo never lists them): the clears are found in the
-- shared kills instead. A run: the bosses of one instance (and difficulty) killed by guild groups,
-- less than 3 h between two kills; a boss killed again starts a new run. The instance's bosses are
-- learned from the guild's runs: the ones killed in at least half of them (rare spawns and optional
-- bosses left out). A run that killed them all is a full clear (2 runs and 3 bosses at least known).
local RUN_GAP, SAME_KILL = 3 * 3600, 600
local clearsDirty = true

local function killDiff(r)
  return tonumber(r.diff) or tonumber(type(r.id) == "string" and r.id:match("^%d+:(%d+):") or nil) or 0
end

-- (every client finds them in the same shared kills: counted on its own, nothing sent)
local function detectClears()
  if not clearsDirty or not Sync.Started() then return end
  clearsDirty = false
  local groups, found = {}, {}
  for _, r in ipairs(Sync.All("kills")) do
    if r.kind ~= "clear" and r.iid and r.enc and type(r.t) == "number" then
      local key = tostring(r.iid) .. ":" .. killDiff(r)
      local list = groups[key] or {}
      groups[key] = list
      list[#list + 1] = r
    end
  end
  for key, list in pairs(groups) do
    table.sort(list, function(a, b) return a.t < b.t end)
    local runs, cur = {}, nil
    for _, r in ipairs(list) do
      local seen = cur and cur.set[r.enc]
      if seen and r.t - seen < SAME_KILL then
        -- the same kill written twice (two guildmates, two half-hour ids): counted once
        cur.last = math.max(cur.last, r.t)
      else
        if not cur or seen or r.t - cur.last > RUN_GAP then
          cur = { key = key, set = {}, n = 0, start = r.t, last = r.t, inst = r.inst, iid = r.iid }
          runs[#runs + 1] = cur
        end
        cur.set[r.enc] = r.t
        cur.n = cur.n + 1
        cur.last = r.t
      end
    end
    if #runs >= 2 then
      local count, top = {}, 0
      for _, run in ipairs(runs) do
        for enc in pairs(run.set) do
          count[enc] = (count[enc] or 0) + 1
          if count[enc] > top then top = count[enc] end
        end
      end
      local core, ncore, need = {}, 0, math.max(2, top * 0.5)
      for enc, c in pairs(count) do if c >= need then core[enc] = true; ncore = ncore + 1 end end
      if ncore >= 3 then
        for _, run in ipairs(runs) do
          local all = true
          for enc in pairs(core) do if not run.set[enc] then all = false break end end
          if all then
            run.id = "clear:" .. key .. ":" .. math.floor(run.start / 1800)
            found[#found + 1] = run
          end
        end
      end
    end
  end
  clearRuns = found
end

local kev = CreateFrame("Frame")
for _, e in ipairs({ "ENCOUNTER_END", "UPDATE_INSTANCE_INFO", "CHAT_MSG_GUILD" }) do
  if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(e) then
    pcall(kev.RegisterEvent, kev, e)
  end
end
kev:SetScript("OnEvent", function(_, event, ...)
  if event == "ENCOUNTER_END" then
    local encounterID, name, difficulty, _, success = ...
    if success == 1 or success == true then onKill(encounterID, name, difficulty) end
  elseif event == "UPDATE_INSTANCE_INFO" then
    checkClear()
  elseif event == "CHAT_MSG_GUILD" then
    -- my own guild messages (Chatterbox badge)
    local _, sender = ...
    if not safe(sender) or not IsInGuild() then return end
    local short = ns.Short(sender)
    if short == ns.Short(ns.MyName()) or short == UnitName("player") then
      bumpP(db(), ns.MyName(), "chat")
      publish()
    end
  end
end)

-- This week ---------------------------------------------------------------------------------------------
-- The week runs from the weekly reset (the game's, or Wednesday 7:00 UTC without the API).
local WEEK = 7 * DAY
local ANCHOR = 1704265200 -- a Wednesday, 7:00 UTC
local function weekStart()
  local t = now()
  local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
  if type(left) == "number" and left > 0 and left <= WEEK then return t + left - WEEK, left end
  local start = t - (t - ANCHOR) % WEEK
  return start, start + WEEK - t
end
local function weekIndex(ws) return math.floor((ws - ANCHOR) / WEEK + 0.5) end

local function isRaidKill(r)
  if r.it then return r.it == "raid" end
  local diff = killDiff(r)
  return diff ~= 0 and diff ~= 1 and diff ~= 2 -- (older records: dungeons are normal or heroic)
end

-- the weekly challenges: three of them each week, the same for the whole guild
local CHALLENGES = {
  { key = "clears", name = "Dungeon sweepers", desc = "Complete %d full clears this week.", goal = 5,
    icon = I(icon("Spell_Fire_SelfDestruct"), icon("Spell_Fire_Fireball02")),
    count = function(ws)
      local n = 0
      for _, run in ipairs(clearRuns) do if run.last >= ws then n = n + 1 end end
      for _, r in ipairs(Sync.All("kills")) do if r.kind == "clear" and (r.t or 0) >= ws then n = n + 1 end end
      return n
    end },
  { key = "kills", name = "Boss week", desc = "Kill %d bosses in guild groups this week.", goal = 40,
    icon = I(icon("Ability_Warrior_BattleShout"), icon("INV_Misc_Head_Dragon_01")),
    count = function(ws)
      local n = 0
      for _, r in ipairs(Sync.All("kills")) do if r.kind ~= "clear" and (r.t or 0) >= ws then n = n + 1 end end
      return n
    end },
  { key = "crafts", name = "Busy workshops", desc = "Fulfill %d craft requests this week.", goal = 10,
    icon = I(icon("Trade_Engineering"), icon("INV_Gizmo_01")),
    count = function(ws)
      local n = 0
      for _, r in ipairs(Sync.All("craft")) do if r.st == "done" and (r.v or 0) >= ws then n = n + 1 end end
      return n
    end },
  { key = "epics", name = "Purple week", desc = "Obtain %d epic items from bosses this week.", goal = 8,
    icon = I(icon("INV_Misc_Gem_Amethyst_02"), icon("INV_Chest_Plate16")),
    count = function(ws)
      local n = 0
      for _, r in ipairs(Sync.All("bossloot")) do
        if (r.t or 0) >= ws and type(r.link) == "string" and quality(r.link) >= 4 then n = n + 1 end
      end
      return n
    end },
  { key = "events", name = "Get together", desc = "Hold %d guild events this week.", goal = 3,
    icon = I(icon("INV_Misc_Note_06"), icon("INV_Scroll_08")),
    count = function(ws)
      local n, t = 0, now()
      for _, r in ipairs(Sync.All("events")) do
        if not r.del and type(r.t) == "number" and r.t >= ws and r.t <= t then n = n + 1 end
      end
      return n
    end },
  { key = "signups", name = "All aboard", desc = "Gather %d sign-ups for this week's events.", goal = 25,
    icon = I(icon("Spell_Holy_PrayerOfHealing"), icon("INV_Misc_GroupNeedMore")),
    count = function(ws)
      local n = 0
      for _, r in ipairs(Sync.All("rsvp")) do
        local ev = r.st == "yes" and r.ev and Sync.Get("events", r.ev)
        if ev and type(ev.t) == "number" and ev.t >= ws and ev.t < ws + WEEK then n = n + 1 end
      end
      return n
    end },
  { key = "board", name = "Town crier", desc = "Publish %d announcements this week.", goal = 3,
    icon = I(icon("INV_Misc_Note_02"), icon("INV_Scroll_03")),
    count = function(ws)
      local n = 0
      for _, r in ipairs(Sync.All("board")) do if not r.del and (r.at or r.v or 0) >= ws then n = n + 1 end end
      return n
    end },
}

-- this week's three challenges: { def, value }
local function weeklyChallenges()
  local ws = weekStart()
  -- (Park-Miller: small enough numbers to stay exact, the same draw on every client)
  local seed = weekIndex(ws) % 2147483646 + 1
  local pool = {}
  for i = 1, #CHALLENGES do pool[i] = i end
  for _ = 1, 4 do seed = (seed * 16807) % 2147483647 end -- (the first draws of near seeds are alike)
  local list = {}
  for k = 1, 3 do
    seed = (seed * 16807) % 2147483647
    local j = math.floor(seed * #pool / 2147483647) + 1
    local c = CHALLENGES[table.remove(pool, j)]
    list[k] = { def = c, v = c.count(ws) }
  end
  return list
end

-- the raids of the guild and the bosses down this week: { name, total, killed, bosses = { { name, down } } }
local function raidProgress()
  local ws = weekStart()
  local raids = {}
  for _, r in ipairs(Sync.All("kills")) do
    if r.kind ~= "clear" and r.iid and r.enc and isRaidKill(r) then
      local key = tostring(r.iid)
      local raid = raids[key]
      if not raid then
        raid = { name = r.inst or "?", byEnc = {}, order = {} }
        raids[key] = raid
      end
      local b = raid.byEnc[r.enc]
      if not b then
        b = { name = r.boss or "?", first = r.t or 0 }
        raid.byEnc[r.enc] = b
        raid.order[#raid.order + 1] = b
      end
      if b.name == "?" and r.boss then b.name = r.boss end
      if (r.t or 0) >= ws then b.down = true end
      if (r.t or 0) < b.first then b.first = r.t end
    end
  end
  local list = {}
  for _, raid in pairs(raids) do
    table.sort(raid.order, function(a, b) return a.first < b.first end)
    local killed = 0
    for _, b in ipairs(raid.order) do if b.down then killed = killed + 1 end end
    list[#list + 1] = { name = raid.name, total = #raid.order, killed = killed, bosses = raid.order }
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- a challenge completed: a pop-up, once
local function checkWeekly()
  if not ready then return end
  local d = db()
  local idx = weekIndex(weekStart())
  if type(d.wk) ~= "table" or d.wk.id ~= idx then
    -- a new week: the challenges already done (before the first check) are only noted
    d.wk = { id = idx, done = {}, init = false }
  end
  for _, c in ipairs(weeklyChallenges()) do
    if c.v >= c.def.goal and not d.wk.done[c.def.key] then
      d.wk.done[c.def.key] = true
      if d.wk.init then
        ns.Notify({ icon = c.def.icon, title = L["Weekly challenge completed"],
          text = L[c.def.name] .. "  ·  " .. string.format(L[c.def.desc], c.def.goal), color = C.gold,
          buttons = { { L["View"], function() ns.ShowAchievements("week") end, true } } })
      end
    end
  end
  d.wk.init = true
end

-- the first guild kills just seen: a pop-up
local function flushFirstKills()
  local list = freshKills
  freshKills = {}
  if #list == 0 or not ready then return end
  local fk = list[#list]
  ns.Notify({ icon = BOSS_ICON, title = L["First guild kill"],
    text = #list == 1 and ((fk.b or "?") .. (fk.i and ("  ·  " .. fk.i) or "")) or string.format(L["%d bosses killed by the guild for the first time!"], #list),
    color = C.gold })
end

-- Page ------------------------------------------------------------------------------------------------
local page, scroll, content, pills, cards, emptyText = nil, nil, nil, {}, {}, nil
local cat = "members"

local function medal(parent, size)
  local t = parent:CreateTexture(nil, "OVERLAY")
  t:SetTexture(S.MEDIA .. "Dot")
  t:SetSize(size, size)
  return t
end

local function card(i)
  if cards[i] then return cards[i] end
  local w = math.floor((ns.PAGE_W - 20 - GAP) / 2)
  local c = CreateFrame("Frame", nil, content)
  c:SetSize(w, CARD_H)
  local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
  c:SetPoint("TOPLEFT", col * (w + GAP), -row * (CARD_H + GAP))
  S.Rounded(c, 8, { 0.1, 0.1, 0.1, 0.9 }, { 0.04, 0.04, 0.04, 0.9 }, C.rule)
  c:EnableMouse(true)
  c.icon = S.Icon(c, 40)
  c.icon:SetPoint("TOPLEFT", 10, -10)
  c.title = S.Text(c, 13, "gold")
  c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -1)
  c.title:SetPoint("RIGHT", -70, 0)
  c.desc = S.Text(c, 11, "dim")
  c.desc:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -4)
  c.desc:SetPoint("RIGHT", -12, 0)
  c.desc:SetWordWrap(true)
  c.desc:SetHeight(26)
  c.desc:SetJustifyV("TOP")
  c.bar = S.ProgressBar(c, 14)
  c.bar:SetPoint("BOTTOMLEFT", 10, 8)
  c.bar:SetPoint("BOTTOMRIGHT", -10, 8)
  c.bar.label = S.Text(c.bar.status, 10, "text")
  c.bar.label:SetPoint("CENTER", 0, 0)
  c.medals = {}
  for k = 1, 4 do
    local m = medal(c, 12)
    m:SetPoint("TOPRIGHT", -10 - (4 - k) * 15, -12)
    c.medals[k] = m
  end
  c.points = S.Text(c, 10, "muted")
  c.points:SetPoint("TOPRIGHT", -10, -28)
  c.points:SetJustifyH("RIGHT")
  S.Tooltip(c, function(self) return self.tip end, "ANCHOR_RIGHT")
  cards[i] = c
  return c
end

local function animateBar(c, goal, v, animate)
  local bar = c.bar
  bar:SetMinMaxValues(0, goal)
  local target = math.min(v, goal)
  if not animate then bar:SetValue(target) return end
  bar:SetValue(0)
  S.Tween(bar, { dur = 0.6, delay = 0.1, from = 0, to = target, set = function(x) bar:SetValue(x) end })
end

-- fills a card: def, value, tiers reached (list of booleans / dates), shown goals divided by unit
local function fill(c, n, def, v, tiers, reached, dates, animate)
  local count = 0
  for k = 1, #tiers do if reached[k] then count = k end end
  local nextTier = math.min(count + 1, #tiers)
  local unit = def.unit or 1
  local done = count == #tiers
  c.icon.tex:SetTexture(S.PickIcon(def.icon))
  c.icon.tex:SetDesaturated(count == 0)
  c.icon.tex:SetAlpha(count == 0 and 0.6 or 1)
  local top = count > 0 and TIER_COLORS[#tiers == 1 and 3 or count] or nil
  c:SetBorderColor(color(top and { top[1], top[2], top[3], 1 } or C.rule))
  c.title:SetText(L[def.name])
  c.title:SetTextColor(color(count > 0 and C.gold or C.text))
  c.desc:SetText(string.format(L[def.desc], math.floor(tiers[nextTier] / unit)))
  for k, m in ipairs(c.medals) do
    if k <= #tiers then
      local tc = TIER_COLORS[#tiers == 1 and 3 or k]
      m:SetVertexColor(tc[1], tc[2], tc[3], reached[k] and 1 or 0.18)
      m:ClearAllPoints()
      m:SetPoint("TOPRIGHT", -10 - (#tiers - k) * 15, -12)
      m:Show()
    else
      m:Hide()
    end
  end
  local pts = 0
  for k = 1, count do pts = pts + tierPoints(k, #tiers) end
  c.points:SetText((def.cat ~= nil and not def.nopts) and string.format(L["%d pts"], pts) or "")
  local goal = tiers[nextTier]
  animateBar(c, goal, v, animate)
  c.bar:SetColors(done and C.good or C.gold1)
  c.bar.label:SetText(done and L["Completed"]
    or string.format("%d / %d", math.floor(math.min(v, goal) / unit), math.floor(goal / unit)))
  -- tooltip: every tier, with the date it was reached
  local tip = { L[def.name] }
  for k, goal2 in ipairs(tiers) do
    local label = tierName(k, #tiers) .. "  ·  " .. string.format(L[def.desc], math.floor(goal2 / unit))
    if reached[k] then
      label = "|cff1eff00" .. label .. "|r" .. (dates and dates[k] and ("  |cff999999(" .. date("%d/%m/%Y", dates[k]) .. ")|r") or "")
    else
      label = "|cff999999" .. label .. "|r"
    end
    tip[#tip + 1] = label
  end
  -- the guild achievements: who contributed the most
  local ck = def.cat and CONTRIB[def.key]
  if ck then
    local top = topContrib(ck)
    if #top > 0 then
      tip[#tip + 1] = " "
      tip[#tip + 1] = "|cffffd100" .. L["Top contributors"] .. "|r"
      for k, e in ipairs(top) do
        local m = ns.byName[e[1]] or ns.byName[ns.Short(e[1])]
        local label = m and ("|c" .. ns.ClassHex(m.classFile) .. m.short .. "|r") or ns.Short(e[1])
        tip[#tip + 1] = k .. ".  " .. label .. "  |cffbbbbbb" .. e[2] .. "|r"
      end
    end
  end
  for _, line in ipairs(def.extra or {}) do tip[#tip + 1] = line end
  c.tip = tip
  c:Show()
  if animate then
    c:SetAlpha(0)
    S.Tween(c, { dur = 0.3, delay = (n - 1) * 0.03, from = 0, to = 1, set = function(x) c:SetAlpha(x) end })
  else
    c:SetAlpha(1)
  end
end

local function refresh(animate)
  if not page then return end
  local n = 0
  if cat == "badges" then
    local me = ns.MyName()
    for _, b in ipairs(BADGES) do
      n = n + 1
      local tier, v = badgeTier(b, me)
      local reached = {}
      for k = 1, #b.tiers do reached[k] = k <= tier end
      fill(card(n), n, b, v, b.tiers, reached, nil, animate)
    end
    page.hint:SetText(L["Your badges are shown in your member card."])
  elseif cat == "week" then
    -- the three challenges, then the raids
    for _, ch in ipairs(weeklyChallenges()) do
      n = n + 1
      local c = ch.def
      local def = { name = c.name, desc = c.desc, icon = c.icon, cat = "week", nopts = true }
      fill(card(n), n, def, ch.v, { c.goal }, { ch.v >= c.goal }, nil, animate)
    end
    for _, raid in ipairs(raidProgress()) do
      if raid.total > 0 then
        n = n + 1
        local extra = { " " }
        for _, b in ipairs(raid.bosses) do
          extra[#extra + 1] = (b.down and "|cff1eff00" or "|cff999999") .. b.name .. "|r"
        end
        local def = { name = raid.name, desc = "Bosses killed by the guild this week (out of %d).", icon = BOSS_ICON,
          cat = "week", nopts = true, extra = extra }
        fill(card(n), n, def, raid.killed, { raid.total }, { raid.killed >= raid.total }, nil, animate)
      end
    end
    local _, left = weekStart()
    local span = left >= DAY and string.format(L["%d d"], math.floor(left / DAY))
      or string.format(L["%d h"], math.max(1, math.floor(left / 3600)))
    page.hint:SetText(string.format(L["Weekly challenges change at the weekly reset (in %s)."], span))
  else
    LIVE.classes() -- (the number of classes of the guild)
    for _, a in ipairs(ACH) do
      if a.cat == cat then
        n = n + 1
        local tiers = tiersOf(a)
        local reached, dates = {}, {}
        for k = 1, #tiers do
          dates[k] = unlockedAt(a.key, k)
          reached[k] = dates[k] ~= nil
        end
        fill(card(n), n, a, value(a), tiers, reached, dates, animate)
      end
    end
    page.hint:SetText("")
  end
  for i = n + 1, #cards do cards[i]:Hide() end
  content:SetHeight(math.max(1, math.ceil(n / 2) * (CARD_H + GAP)))
  emptyText:SetShown(n == 0)
  page.points:SetText(string.format(L["Achievement points: %d"], ns.AchievementPoints()))
end

local function selectCat(key)
  cat = key
  for _, q in ipairs(pills) do q:SetActive(q.key == cat) end
  if scroll then scroll.bar:SetValue(0) end
  refresh(true)
end

local function build(p)
  page = p
  local x = 0
  for i, c in ipairs(CATS) do
    local pill = S.Pill(p, L[c[2]], function() selectCat(c[1]) end)
    pill.key = c[1]
    pill:SetPoint("TOPLEFT", x, 0)
    x = x + pill:GetWidth() + 6
    pills[i] = pill
    pill:SetActive(c[1] == cat)
  end
  -- (at the bottom: the category pills take the whole top row)
  p.points = S.Text(p, 12, "gold")
  p.points:SetPoint("BOTTOMRIGHT", -2, 0)
  p.points:SetJustifyH("RIGHT")
  p.hint = S.Text(p, 11, "muted")
  p.hint:SetPoint("BOTTOMLEFT", 2, 0)

  local box = CreateFrame("Frame", nil, p)
  box:SetPoint("TOPLEFT", 0, -32)
  box:SetPoint("BOTTOMRIGHT", 0, 18)
  scroll, content = S.Scroll(box)
  scroll:SetPoint("TOPLEFT", 0, -4)
  scroll:SetPoint("BOTTOMRIGHT", -14, 4)
  content:SetWidth(ns.PAGE_W - 20)
  emptyText = S.Text(box, 13, "muted")
  emptyText:SetPoint("CENTER")
  emptyText:SetText(L["Nothing yet."])
end

local function onShow() refresh(true) end

ns.AddPage(PAGE, "Achievements", build, onShow, { icon("INV_Misc_Trophy_01"), icon("Achievement_Level_10"),
  icon("INV_Misc_Ribbon_01") })

-- opens the page on a category (nil: the current one)
function ns.ShowAchievements(key)
  if key then cat = key end
  ns.OpenPage(PAGE)
  if page then selectCat(cat) end
end

-- Updates ------------------------------------------------------------------------------------------------
local pending
local function update()
  if pending then return end
  pending = true
  C_Timer.After(3, function()
    pending = nil
    if not Sync.Started() then return end
    dirty = false
    if ready then detectClears() end
    scan()
    checkUnlocks()
    checkMyBadges()
    checkWeekly()
    flushFirstKills()
    if dirty then publish() end
    if page and page:IsVisible() then refresh(false) end
    ns.Fire("ACHIEVEMENTS")
  end)
end

for _, e in ipairs({ "SYNC_BOSSLOOT", "SYNC_CRAFT", "SYNC_EVENTS", "SYNC_RSVP", "SYNC_BOARD", "SYNC_JOINED",
  "SYNC_TOURNEY", "SYNC_TRES", "SYNC_KILLS", "SYNC_GSTATS", "SYNC_PROF", "SYNC_TALLY", "SYNC_ACH", "ROSTER" }) do
  ns.On(e, update)
end
ns.On("SYNC_KILLS", function() clearsDirty = true end)
ns.On("SYNC_READY", function()
  update()
  -- the guild's records (achievements already unlocked) arrive first
  C_Timer.After(45, function() ready = true; update() end)
end)
-- the number of guildmates online, now and then
C_Timer.NewTicker(120, function() if ready then update() end end)
