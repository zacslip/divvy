-- Loot waiting to be counted. When someone in my raid receives an epic, it waits in a list with their name
-- until an officer counts it (one click) or skips it. Nothing here counts loot by itself.
--   drop = { k = ID, s = the session's ID, w = who, c = class, i = item ID, n = item name, q = quality, t }
-- Shown by the loot window and the New Loot tab (UI/Drops.lua).
local ADDON, ns = ...
local Public, Loot = ns.Public, ns.Loot

local Drops = {}
ns.Drops = Drops

local EPIC, RARE = 4, 3
local MATERIAL = { [5] = true, [7] = true }      -- item classes: reagents and trade goods (Nexus Crystals)
local MAX = 40

-- What's waiting, oldest first. Anything older than a session's gap is dropped.
function Drops.List()
    local list, now = (ns.testDB or ns.db).drops, GetServerTime()
    for i = #list, 1, -1 do if now - list[i].t > Loot.GAP then table.remove(list, i) end end
    return list
end

local function Remove(drop)
    local list = Drops.List()
    for i, d in ipairs(list) do if d == drop then table.remove(list, i) return true end end
    return false
end

---------------------------------------------------------------------------------------------------
-- The game's loot line: "Bluey Heeler receives loot: [Item]."

-- The game's own text as a pattern: each %s captures, %d is a number.
local function Pattern(text)
    local p = text:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
    return "^" .. p:gsub("%%s", "(.+)"):gsub("%%d", "%%d+") .. "$"
end
local others, mine
local function Read(text)
    if not others then
        others, mine = {}, {}
        for _, g in ipairs({ LOOT_ITEM or "%s receives loot: %s.", LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d." }) do others[#others + 1] = Pattern(g) end
        for _, g in ipairs({ LOOT_ITEM_SELF or "You receive loot: %s.", LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d." }) do mine[#mine + 1] = Pattern(g) end
    end
    -- Mine first: "You receive loot" could never be someone's name, but the patterns are loose.
    for _, p in ipairs(mine) do
        local item = text:match(p)
        if item then return ns.Names.Me(), item end
    end
    for _, p in ipairs(others) do
        local who, item = text:match(p)
        if who then return ns.Names.Key(who), item end
    end
end

-- The quality is in the link's colour, written in one of two ways.
local HEX = { ["0070dd"] = 3, a335ee = 4, ff8000 = 5 }
local function Quality(link)
    local q = link:match("|cnIQ(%d+):")
    if q then return tonumber(q) end
    local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
    return hex and HEX[hex:lower()] or 0
end

local function Wanted(id, quality)
    if quality < (ns.db.settings.dropRares and RARE or EPIC) then return false end
    local f = C_Item and C_Item.GetItemInfoInstant
    return not (f and MATERIAL[Public((select(6, f(id))), "number") or -1])
end

-- The raid member with this name, or the only one with this first name.
local function Member(name)
    local first, found = name:match("^(%S+)"), nil
    for _, p in ipairs(ns.Group.people) do
        if p.name == name then return p.name, p.class end
        if name == first and p.name:match("^(%S+)") == first then
            if found then return name end
            found = p
        end
    end
    if found then return found.name, found.class end
    return name
end

-- Someone received an item in the session s.
function Drops.Got(s, who, link)
    local id, name = tonumber(link:match("|Hitem:(%d+)")), link:match("|h%[(.-)%]|h")
    if not id or not Wanted(id, Quality(link)) then return nil end
    local list = Drops.List()
    if #list >= MAX then table.remove(list, 1) end
    local w, c = Member(who)
    local drop = { k = Loot.NewId(), s = s.id, w = w, c = c or s.p[w], i = id, n = name, q = Quality(link), t = GetServerTime() }
    list[#list + 1] = drop
    ns.Fire("DROP", drop)
    ns.Fire("LOOT")
    return drop
end

ns.OnEvent("CHAT_MSG_LOOT", function(text)
    text = Public(text, "string")
    if not text then return end
    local who, link = Read(text)
    if not who or not link:find("|Hitem:", 1, true) then return end
    local s = ns.Session.Touch()                 -- nil outside a raid, and in a test raid
    if s then Drops.Got(s, who, link) end
end)

---------------------------------------------------------------------------------------------------
-- The clicks

-- The run a drop belongs to.
local function RunOf(drop)
    for _, run in ipairs(Loot.Runs()) do
        for _, s in ipairs(run.s) do
            for _, part in ipairs(s.parts) do if part.id == drop.s then return run end end
        end
    end
end

-- Count it for whoever it's down for now.
function Drops.Count(drop)
    local run = RunOf(drop)
    if run and Remove(drop) then Loot.Add(run, drop.w, drop.c, drop.i) end
end
function Drops.Skip(drop)
    if Remove(drop) then ns.Fire("LOOT") end
end
-- It went to someone else (traded, or handed out by the master looter).
function Drops.Give(drop, name, class)
    drop.w, drop.c = name, class
    ns.Fire("LOOT")
end

-- What this player has waiting in this run (the oldest), or nil.
function Drops.For(run, name)
    if not run then return nil end
    for _, d in ipairs(Drops.List()) do
        if d.w == name then
            for _, s in ipairs(run.s) do
                for _, part in ipairs(s.parts) do if part.id == d.s then return d end end
            end
        end
    end
end
-- A +1 beside a name: counts what they have waiting, so using both never counts one piece twice.
function Drops.Plus(run, name, class)
    local drop = Drops.For(run, name)
    if drop then Drops.Count(drop) else Loot.Add(run, name, class) end
end

-- Another officer in the raid counted it first: it's done here too.
ns.Listen("ADDED", function(_, x)
    if not x.i then return end
    local found
    for _, d in ipairs(Drops.List()) do
        if d.i == x.i and x.t >= d.t - 60 and (not found or (d.w == x.w and found.w ~= x.w)) then found = d end
    end
    if found then Drops.Skip(found) end
end)
