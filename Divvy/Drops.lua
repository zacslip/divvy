-- Reads the game's loot lines. When someone in my raid receives an epic it goes on the unassigned list
-- (Loot.Got). Nothing here counts loot: only a click does.
local ADDON, ns = ...
local Public = ns.Public

local Drops = {}
ns.Drops = Drops

local EPIC, RARE = 4, 3
local MATERIAL = { [5] = true, [7] = true }      -- item classes: reagents and trade goods (Nexus Crystals)

-- The game's own text as a pattern: each %s captures, %d is a number.
local function Pattern(text)
    local p = text:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
    return "^" .. p:gsub("%%s", "(.+)"):gsub("%%d", "%%d+") .. "$"
end
local others, mine
-- "Bluey Heeler receives loot: [Item]." -> who, link
local function Read(text)
    if not others then
        others, mine = {}, {}
        others[1] = Pattern(LOOT_ITEM or "%s receives loot: %s.")
        others[2] = Pattern(LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d.")
        mine[1] = Pattern(LOOT_ITEM_SELF or "You receive loot: %s.")
        mine[2] = Pattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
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

-- The raid member with this name, or the only one with this first name. The third result: it could be more than one
-- player, or none of them.
local function Member(name)
    local first, found = name:match("^(%S+)"), nil
    for _, p in ipairs(ns.Group.people) do
        if name ~= first then
            if p.name == name then return p.name, p.class end
        elseif p.name:match("^(%S+)") == first then
            if found then return name, nil, true end
            found = p
        end
    end
    if found then return found.name, found.class end
    return name, nil, name == first
end

-- Someone received an item in the session s.
function Drops.Got(s, who, link)
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if not id or not Wanted(id, Quality(link)) then return end
    local w, c, unsure = Member(who)
    ns.Loot.Got(s, w, c or s.p[w], id, unsure)
end

ns.OnEvent("CHAT_MSG_LOOT", function(text)
    text = Public(text, "string")
    if not text then return end
    local who, link = Read(text)
    if not who or not link:find("|Hitem:", 1, true) then return end
    local s = ns.Session.Touch()                 -- nil outside a raid, and in a test raid
    if s then Drops.Got(s, who, link) end
end)
