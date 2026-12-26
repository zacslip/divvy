-- The loot count. One +1 = one piece of loot, whatever the item is. Only a click adds or removes one.
--
-- A week is { start = when it began, stop = when it was reset, e = { entry, ... } }, and an entry is
-- { w = "First Surname", c = class, t = when }, oldest first. Totals are always counted from the
-- entries. db.current is the week being counted; db.history holds the past ones, newest first.
local ADDON, ns = ...

local Loot = {}
ns.Loot = Loot

Loot.KEEP = 104                  -- past weeks kept (two years of weekly resets)

-- The saved data, or the test raid's own data (Dev.lua), which is never saved.
local function DB() return ns.testDB or ns.db end

function Loot.Current() return DB().current end
function Loot.History() return DB().history end

function Loot.Add(name, class)
    if type(name) ~= "string" or name == "" then return end
    local week, now = Loot.Current(), GetServerTime()
    week.start = week.start or now
    week.e[#week.e + 1] = { w = name, c = class, t = now }
    ns.Fire("LOOT")
end

-- Take back someone's latest +1. Returns false when they have none.
function Loot.TakeBack(name)
    local e = Loot.Current().e
    for i = #e, 1, -1 do
        if e[i].w == name then
            table.remove(e, i)
            ns.Fire("LOOT")
            return true
        end
    end
    return false
end

-- { name, class, n, last } for everyone with loot in the week, plus everyone in people (the raid) even
-- with none: most loot first, then by name.
function Loot.Totals(week, people)
    local by, list = {}, {}
    local function Row(name, class)
        local r = by[name]
        if not r then
            r = { name = name, n = 0 }
            by[name], list[#list + 1] = r, r
        end
        r.class = class or r.class
        return r
    end
    for _, x in ipairs(week.e) do
        local r = Row(x.w, x.c)
        r.n, r.last = r.n + 1, x.t
    end
    for _, p in ipairs(people or {}) do Row(p.name, p.class) end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    return list
end

-- Each player's count this week: { [name] = n }.
function Loot.Counts()
    local out = {}
    for _, x in ipairs(Loot.Current().e) do out[x.w] = (out[x.w] or 0) + 1 end
    return out
end

function Loot.CanReset() return #Loot.Current().e > 0 end

-- Put this week in the history and start everyone at zero. A week with no loot isn't kept.
function Loot.Reset()
    if not Loot.CanReset() then return false end
    local db, now = DB(), GetServerTime()
    db.current.stop = now
    table.insert(db.history, 1, db.current)
    while #db.history > Loot.KEEP do table.remove(db.history) end
    db.current = { start = now, e = {} }
    ns.Fire("LOOT")
    return true
end
