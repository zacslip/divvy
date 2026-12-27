-- The loot records: my own raids only. Everyone has one lockout per raid per week, so loot belongs to a player,
-- a raid and a week. Only my click counts, moves or removes a piece.
--
-- A session is one raid's raiding in one go (Session.lua starts and extends them):
--   { id, r = the raid's name, at = start, lt = last there, b = true once a boss was pulled,
--     li = the raid lockout's ID once the game gives it, me = the character I was on,
--     p = { ["First Surname"] = class } everyone who was in it, sg = { ["First Surname"] = their group, 1-8 },
--     rl = { ["First Surname"] = "TANK", "HEALER" or "DAMAGER" } for whoever had a role set,
--     e = { entries: the loot } }
-- An entry is one piece of loot:
--   { k = ID, t = when, i = item ID (nil: a +1 without an item), r, rc = who received it and their class,
--     a = "u" unassigned, "a" counted for w, "x" in the raid's recycle bin, w, c = who it's counted for and their class,
--     q = true when the game only gave a first name and it could be more than one player,
--     o = true for offspec (only a mark: every piece counts as 1) }
-- A run is one raid lockout: that raid's sessions in one of the game's reset weeks. A new week starts empty by
-- itself: nothing is ever reset or moved.
local ADDON, ns = ...

local Loot = {}
ns.Loot = Loot

local DAY, WEEK = 86400, 7 * 86400
Loot.GAP = 4 * 3600              -- a session goes on while the last news of it is this recent

-- An ID of its own: the time and a random number.
function Loot.NewId() return GetServerTime() .. "-" .. math.random(1, 99999999) end

-- The saved data, or the test raid's own data (Dev.lua), which is never saved.
function Loot.Sessions() return (ns.testDB or ns.db).sessions end

---------------------------------------------------------------------------------------------------
-- Weeks follow the game's weekly reset, so a raid the day before it counts with that week.

-- Where in the week the reset falls: from the game, else as last read, else the
-- Americas and Oceanic reset, Tuesday 15:00 UTC (7 am Pacific, Wednesday 1 am in Brisbane).
local readAt
local function Phase()
    local now = GetServerTime()
    if not readAt or math.abs(now - readAt) >= 60 then
        readAt = now
        local f = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset
        local s = f and ns.Public(f(), "number")
        -- Whole minutes, so the second the game reports never moves a week.
        if s and s > 0 and s <= WEEK then ns.db.phase = math.floor(((now + s) % WEEK) / 60 + 0.5) * 60 % WEEK end
    end
    return ns.db.phase or 5 * DAY + 15 * 3600
end
function Loot.Week(at) return math.floor(((at or GetServerTime()) - Phase()) / WEEK) end
function Loot.WeekStart(w) return w * WEEK + Phase() end

---------------------------------------------------------------------------------------------------
-- Sessions and runs

-- Is this recent session still my raid? Inside it: yes. Outside (loot is often given out after leaving): only on the
-- same character, and while at least half the others in my raid group were in it. A new group is a new raid.
local function Mine(s)
    if ns.testDB then return true end
    local me, inside = ns.Names.Me(), ns.Session.Inside()
    if me and s.me and s.me ~= me then return false end
    if inside then return inside == s.r end
    if not ns.Group.raid then return true end
    local n, of = 0, 0
    for _, p in ipairs(ns.Group.people) do
        if p.name ~= me and not p.unsure then
            of = of + 1
            if s.p[p.name] then n = n + 1 end
        end
    end
    return n * 2 >= of
end

-- The session going on now, or nil.
function Loot.Live()
    local now, best = GetServerTime(), nil
    for _, s in ipairs(Loot.Sessions()) do
        if now - s.lt <= Loot.GAP and (not best or s.lt >= best.lt) and Mine(s) then best = s end
    end
    return best and Loot.Week(best.at) == Loot.Week(now) and best or nil
end

-- A session with no boss pulled and no loot (someone zoned in for a look) only counts while it's live.
local function Counts(s, live) return s.b or #s.e > 0 or s == live end

local function InBoth(s, run)
    local n, of = 0, 0
    for name in pairs(s.p) do
        of = of + 1
        for _, x in ipairs(run.s) do
            if x.p[name] then n = n + 1 break end
        end
    end
    return n, of
end

-- A week's runs (this week's, unless told), the latest first:
--   { raid, wk, li, s = { sessions, oldest first }, items = { { x = the entry, s = its session, run }: the pieces
--     not in the bin, oldest first }, bin = { the same for those that are }, lt = last there, live = it's going on now }
-- Sessions with the same lockout ID are one run. The game only gives the ID after the
-- first boss dies, so until then a session joins that week's run of the same raid with the most of the
-- same people, at least half (line-ups change between sessions; two groups on two lockouts don't mix).
function Loot.Runs(wk)
    wk = wk or Loot.Week()
    local live, runs, byKey, rest = Loot.Live(), {}, {}, {}
    local function New(s, li)
        local run = { raid = s.r, wk = wk, li = li, s = { s } }
        runs[#runs + 1] = run
        return run
    end
    for _, s in ipairs(Loot.Sessions()) do
        if Counts(s, live) and Loot.Week(s.at) == wk then
            if s.li then
                local key = s.r .. "|" .. s.li
                if byKey[key] then table.insert(byKey[key].s, s) else byKey[key] = New(s, s.li) end
            else
                rest[#rest + 1] = s
            end
        end
    end
    for _, s in ipairs(rest) do
        local best, most = nil, -1
        for _, run in ipairs(runs) do
            if run.raid == s.r then
                local n, of = InBoth(s, run)
                if n * 2 >= of and n > most then best, most = run, n end
            end
        end
        if best then table.insert(best.s, s) else New(s) end
    end
    for _, run in ipairs(runs) do
        table.sort(run.s, function(a, b)
            if a.at ~= b.at then return a.at < b.at end
            return a.id < b.id
        end)
        run.items, run.bin, run.lt = {}, {}, 0
        for _, s in ipairs(run.s) do
            run.live, run.lt = run.live or s == live, math.max(run.lt, s.lt)
            for _, x in ipairs(s.e) do
                local list = x.a ~= "x" and run.items or run.bin
                -- (A +1 without an item just goes: there's nothing to bring back.)
                if x.a ~= "x" or x.i and x.r then list[#list + 1] = { x = x, s = s, run = run } end
            end
        end
        for _, list in ipairs({ run.items, run.bin }) do
            table.sort(list, function(a, b)
                if a.x.t ~= b.x.t then return a.x.t < b.x.t end
                return a.x.k < b.x.k
            end)
        end
    end
    table.sort(runs, function(a, b)
        if a.lt ~= b.lt then return a.lt > b.lt end
        return a.s[1].id > b.s[1].id
    end)
    return runs
end

-- The run with this saved session in it (what the window keeps its choice as), or nil.
function Loot.Find(runs, id)
    for _, run in ipairs(runs) do
        for _, s in ipairs(run.s) do if s.id == id then return run end end
    end
end
function Loot.IdOf(run) return run.s[1].id end
-- The same whatever week it's from. Returns the run, and its week's runs.
function Loot.FindAny(id)
    for _, s in ipairs(Loot.Sessions()) do
        if s.id == id then
            local runs = Loot.Runs(Loot.Week(s.at))
            return Loot.Find(runs, id), runs
        end
    end
end
-- Runs from before this week with loot still to give out, the latest first, and how many pieces that is.
function Loot.Older()
    local this, weeks, seen, out, n = Loot.Week(), {}, {}, {}, 0
    for _, s in ipairs(Loot.Sessions()) do
        local wk = Loot.Week(s.at)
        if wk < this and not seen[wk] then
            for _, x in ipairs(s.e) do
                if x.a == "u" then seen[wk] = true; weeks[#weeks + 1] = wk break end
            end
        end
    end
    table.sort(weeks, function(a, b) return a > b end)
    for _, wk in ipairs(weeks) do
        for _, run in ipairs(Loot.Runs(wk)) do
            local waiting = #Loot.Unassigned(run)
            if waiting > 0 then out[#out + 1], n = run, n + waiting end
        end
    end
    return out, n
end

-- The run to show first: the raid I'm in, else the week's latest.
function Loot.Now(runs)
    for _, run in ipairs(runs) do if run.live then return run end end
    return runs[1]
end

---------------------------------------------------------------------------------------------------
-- Who has what

function Loot.Unassigned(run)
    local out = {}
    for _, it in ipairs(run and run.items or {}) do if it.x.a == "u" then out[#out + 1] = it end end
    return out
end

-- What someone has from a run: their pieces, and how many (every piece counts as 1, offspec too).
function Loot.Of(run, name)
    local out, n = {}, 0
    for _, it in ipairs(run and run.items or {}) do
        if it.x.a == "a" and it.x.w == name then
            out[#out + 1] = it
            n = n + 1
        end
    end
    return out, n
end

-- How many someone has from the week's other runs, and which raids they're from.
function Loot.Other(runs, run, name)
    local n, raids, seen = 0, {}, {}
    for _, other in ipairs(runs) do
        if other ~= run then
            local _, has = Loot.Of(other, name)
            n = n + has
            if has > 0 and not seen[other.raid] then seen[other.raid] = true; raids[#raids + 1] = other.raid end
        end
    end
    return n, raids
end

-- The latest session's people, for a raid I'm not in right now: { name, class, group }.
function Loot.People(run)
    local out, g = {}, run and run.s[#run.s]
    for name, class in pairs(g and g.p or {}) do out[#out + 1] = { name = name, class = class, group = g.sg and g.sg[name] or 1,
        role = g.rl and g.rl[name] } end
    table.sort(out, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        return a.name < b.name
    end)
    return out
end
-- Everyone who was in the run but isn't in the list here.
function Loot.Benched(run, here)
    local seen, out = {}, {}
    for _, p in ipairs(here) do seen[p.name] = true end
    local function Put(name, class)
        if seen[name] then return end
        seen[name] = true
        local role
        for _, g in ipairs(run.s) do role = g.rl and g.rl[name] or role end
        out[#out + 1] = { name = name, class = class, role = role }
    end
    for _, g in ipairs(run and run.s or {}) do for name, class in pairs(g.p) do Put(name, class) end end
    for _, it in ipairs(run and run.items or {}) do if it.x.a == "a" then Put(it.x.w, it.x.c) end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- A week as one list: { raids = { names }, n = pieces, rows = { { name, class, total, session = from the session
-- going on now, by = { [raid] = their pieces, for each raid they were in } } } }.
function Loot.Table(runs)
    local raids, rows, by, n = {}, {}, {}, 0
    local function Row(name, class)
        local r = by[name]
        if not r then
            r = { name = name, total = 0, session = 0, by = {}, has = {} }
            by[name], rows[#rows + 1] = r, r
        end
        if class and class ~= "" then r.class = class end
        return r
    end
    for _, run in ipairs(runs) do
        local known
        for _, raid in ipairs(raids) do known = known or raid == run.raid end
        if not known then raids[#raids + 1] = run.raid end
        for _, g in ipairs(run.s) do
            for name, class in pairs(g.p) do
                local r = Row(name, class)
                r.by[run.raid] = r.by[run.raid] or {}
            end
        end
        for _, it in ipairs(run.items) do
            local x = it.x
            if x.a == "a" then
                local r = Row(x.w, x.c)
                r.by[run.raid] = r.by[run.raid] or {}
                table.insert(r.by[run.raid], it)
                n, r.total = n + 1, r.total + 1
                r.has[run.raid] = (r.has[run.raid] or 0) + 1
                if run.live and it.s == run.s[#run.s] then r.session = r.session + 1 end
            end
        end
    end
    return { raids = raids, rows = rows, n = n }
end

-- Everyone's loot from every week: the raids there are, by name, and by[name] = { total, has = { [raid] = n } }.
function Loot.AllTime()
    local raids, seen, by = {}, {}, {}
    for _, s in ipairs(Loot.Sessions()) do
        for _, x in ipairs(s.e) do
            if x.a == "a" then
                if not seen[s.r] then seen[s.r] = true; raids[#raids + 1] = s.r end
                local r = by[x.w] or { total = 0, has = {} }
                by[x.w] = r
                r.total, r.has[s.r] = r.total + 1, (r.has[s.r] or 0) + 1
            end
        end
    end
    table.sort(raids)
    return raids, by
end

-- The weeks with any raiding in them, latest first. This week is always there.
function Loot.Weeks()
    local seen, out = { [Loot.Week()] = true }, { Loot.Week() }
    for _, s in ipairs(Loot.Sessions()) do
        local wk = Loot.Week(s.at)
        if not seen[wk] and (s.b or #s.e > 0) then
            seen[wk] = true
            out[#out + 1] = wk
        end
    end
    table.sort(out, function(a, b) return a > b end)
    return out
end

-- Everything someone got: { { wk, n, items = { { it, run }, ... latest first }, none = { raids with no loot } } },
-- latest week first, only weeks they raided in.
function Loot.Player(name)
    local out, class = {}, nil
    for _, wk in ipairs(Loot.Weeks()) do
        local week, came, got = { wk = wk, n = 0, items = {}, none = {} }, {}, {}
        for _, run in ipairs(Loot.Runs(wk)) do
            for _, g in ipairs(run.s) do
                if g.p[name] then came[#came + 1] = run.raid; class = class or g.p[name] ~= "" and g.p[name] or nil end
            end
            local list, n = Loot.Of(run, name)
            week.n = week.n + n
            for _, it in ipairs(list) do
                table.insert(week.items, { it = it, run = run })
                got[run.raid] = true
                class = class or it.x.c ~= "" and it.x.c or nil
            end
        end
        for _, raid in ipairs(came) do
            if not got[raid] then got[raid] = true; week.none[#week.none + 1] = raid end
        end
        table.sort(week.items, function(a, b) return a.it.x.t > b.it.x.t end)
        if #week.items > 0 or #week.none > 0 then out[#out + 1] = week end
    end
    return out, class
end

---------------------------------------------------------------------------------------------------
-- The clicks

local function Change(it, a, w, c, o)
    local x = it.x
    x.a, x.w, x.c, x.o = a, w, c, o or nil
    ns.Fire("LOOT")
end

function Loot.Give(it, name, class) Change(it, "a", name, class) end
function Loot.Offspec(it, on) Change(it, "a", it.x.w, it.x.c, on) end
-- Into the raid's recycle bin, and back out of it to unassigned.
function Loot.Skip(it) Change(it, "x", it.x.w, it.x.c) end
function Loot.Restore(it) Change(it, "u") end
-- Off that player. An item from this week goes back to unassigned, to give to the right one; an older one to the bin.
function Loot.TakeOff(it)
    if it.x.i and it.x.r and it.run.wk == Loot.Week() then Change(it, "u") else Loot.Skip(it) end
end

-- A +1 without an item. It goes to the run's latest session.
function Loot.Add(run, name, class)
    if not run then return end
    local s = run.s[#run.s]
    s.e[#s.e + 1] = { k = Loot.NewId(), a = "a", w = name, c = class,
        t = run.wk == Loot.Week() and GetServerTime() or s.lt }       -- (an earlier week's is dated in that week)
    ns.Fire("LOOT")
end

-- Someone received an item in the session s: it's unassigned until I say who it's for. unsure = who is only a
-- first name that could be more than one player.
function Loot.Got(s, who, class, item, unsure)
    s.e[#s.e + 1] = { k = Loot.NewId(), a = "u", i = item, r = who, rc = class, q = unsure or nil, t = GetServerTime() }
    ns.Fire("DROP", s)
    ns.Fire("LOOT")
end
