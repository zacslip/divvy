-- The loot records. Everyone has one lockout per raid per week, so loot belongs to a player, a raid and a week,
-- whichever officer ran the raid. Only an officer's click counts, moves or removes a piece.
--
-- A session is one raid's raiding in one go, as one officer's addon saw it (Session.lua starts and extends them):
--   { id, r = the raid's name, at = start, lt = last there, b = true once a boss was pulled,
--     li = the raid lockout's ID once the game gives it, g = the guild it was counted in,
--     mine = true when I was there (else it came from another officer, Share.lua), me = whose addon saw it,
--     p = { ["First Surname"] = class } everyone who was in it, sg = { ["First Surname"] = their group, 1-8 },
--     e = { entries: the loot } }
-- An entry is one piece of loot:
--   { k = ID, t = when, i = item ID (nil: a +1 without an item), r, rc = who received it and their class,
--     a = "u" unassigned, "a" counted for w, "x" taken off, w, c = who it's counted for and their class,
--     o = true for offspec (shown, not counted), by = the officer who last changed it, m = when: the latest wins }
-- A run is one raid lockout: that raid's sessions in one of the game's reset weeks, from every officer who was
-- there. A new week starts empty by itself: nothing is ever reset or moved.
local ADDON, ns = ...

local Loot = {}
ns.Loot = Loot

local DAY, WEEK = 86400, 7 * 86400
Loot.GAP = 4 * 3600              -- a session goes on while the last news of it is this recent
Loot.KEEP = 104                  -- weeks kept
local SAME = 15                  -- two officers see one drop within this many seconds of each other

-- An ID nobody else's addon will make: the time and a random number.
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

-- My session going on now, or nil. (Another officer's raid is never "now" for me.)
function Loot.Live()
    local now, best = GetServerTime(), nil
    for _, s in ipairs(Loot.Sessions()) do
        if s.mine and now - s.lt <= Loot.GAP and (not best or s.lt >= best.lt) then best = s end
    end
    return best and Loot.Week(best.at) == Loot.Week(now) and best or nil
end

-- A session with no boss pulled and no loot (someone zoned in for a look) only counts while it's live.
local function Counts(s, live) return s.b or #s.e > 0 or s == live end

local function Shared(s, run)
    local n, of = 0, 0
    for name in pairs(s.p) do
        of = of + 1
        for _, x in ipairs(run.s) do
            if x.p[name] then n = n + 1 break end
        end
    end
    return n, of
end

-- Of two copies of an entry, the one that counts: the latest change.
function Loot.Newer(a, b)
    if a.m ~= b.m then return a.m > b.m end
    return a.a .. (a.w or "") .. a.k > b.a .. (b.w or "") .. b.k
end

-- One session's pieces from its parts (each officer's own record of it). Two officers in one raid both see a
-- drop: the same item received by the same player at the same moment is one piece, with a ref to each record.
local function Pieces(g)
    local all = {}
    for _, s in ipairs(g.parts) do
        for _, x in ipairs(s.e) do
            local same
            if x.i and x.r then
                for _, it in ipairs(all) do
                    local y = it.refs[1].x
                    if y.i == x.i and y.r == x.r and math.abs(y.t - x.t) <= SAME and not it.from[s] then same = it break end
                end
            end
            if not same then
                same = { refs = {}, from = {}, g = g }
                all[#all + 1] = same
            end
            same.from[s] = true
            same.refs[#same.refs + 1] = { s = s, x = x }
            if not same.x or Loot.Newer(x, same.x) then same.x = x end
        end
    end
    for i = #all, 1, -1 do if all[i].x.a == "x" then table.remove(all, i) end end
    return all
end

-- Two officers in one raid each have a session of it: together they're one. parts = the saved sessions.
local function Join(run)
    local parts = run.s
    table.sort(parts, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.id < b.id
    end)
    local out, g = {}, nil
    for _, s in ipairs(parts) do
        if not g or s.at - g.lt > Loot.GAP then
            g = { at = s.at, lt = s.lt, p = {}, sg = {}, parts = {}, run = run }
            out[#out + 1] = g
        end
        g.lt = math.max(g.lt, s.lt)
        g.parts[#g.parts + 1] = s
        for name, class in pairs(s.p) do
            if not g.p[name] or g.p[name] == "" then g.p[name] = class end
            g.sg[name] = s.sg and s.sg[name] or g.sg[name]
        end
    end
    return out
end

-- A week's runs (this week's, unless told), the latest first:
--   { raid, wk, li, s = { sessions, oldest first }, items = { pieces not taken off, oldest first }, lt, by = the
--     officer whose addon saw it first, mine = I was there, live = it's going on now }
-- Sessions with the same lockout ID are one run, whoever was there. The game only gives the ID after the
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
                local n, of = Shared(s, run)
                if n * 2 >= of and n > most then best, most = run, n end
            end
        end
        if best then table.insert(best.s, s) else New(s) end
    end
    for _, run in ipairs(runs) do
        for _, s in ipairs(run.s) do
            run.live, run.mine = run.live or s == live, run.mine or s.mine
        end
        run.s = Join(run)
        run.by, run.items, run.lt = run.s[1].parts[1].me, {}, 0
        for _, g in ipairs(run.s) do
            run.lt = math.max(run.lt, g.lt)
            for _, it in ipairs(Pieces(g)) do run.items[#run.items + 1] = it end
        end
        table.sort(run.items, function(a, b)
            if a.x.t ~= b.x.t then return a.x.t < b.x.t end
            return a.x.k < b.x.k
        end)
    end
    table.sort(runs, function(a, b)
        if a.lt ~= b.lt then return a.lt > b.lt end
        return a.s[1].parts[1].id > b.s[1].parts[1].id
    end)
    return runs
end

-- The run with this saved session in it (what the window keeps its choice as), or nil.
function Loot.Find(runs, id)
    for _, run in ipairs(runs) do
        for _, g in ipairs(run.s) do
            for _, s in ipairs(g.parts) do if s.id == id then return run end end
        end
    end
end
function Loot.IdOf(run) return run.s[1].parts[1].id end

-- The run to show first: the raid I'm in, else the latest one I was in this week, else the latest.
function Loot.Now(runs)
    for _, run in ipairs(runs) do if run.live then return run end end
    for _, run in ipairs(runs) do if run.mine then return run end end
    return runs[1]
end

---------------------------------------------------------------------------------------------------
-- Who has what

function Loot.Unassigned(run)
    local out = {}
    for _, it in ipairs(run and run.items or {}) do if it.x.a == "u" then out[#out + 1] = it end end
    return out
end

-- What someone has from a run: their pieces, and how many count (offspec doesn't).
function Loot.Of(run, name)
    local out, n = {}, 0
    for _, it in ipairs(run and run.items or {}) do
        if it.x.a == "a" and it.x.w == name then
            out[#out + 1] = it
            if not it.x.o then n = n + 1 end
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

-- The latest session's people, for a raid that isn't mine right now: { name, class, group }.
function Loot.People(run)
    local out, g = {}, run and run.s[#run.s]
    for name, class in pairs(g and g.p or {}) do out[#out + 1] = { name = name, class = class, group = g.sg[name] or 1 } end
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
        out[#out + 1] = { name = name, class = class }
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
                if not x.o then
                    n, r.total = n + 1, r.total + 1
                    r.has[run.raid] = (r.has[run.raid] or 0) + 1
                    if run.live and it.g == run.s[#run.s] then r.session = r.session + 1 end
                end
            end
        end
    end
    return { raids = raids, rows = rows, n = n }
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
                if g.p[name] then came[#came + 1] = run.raid; class = class or g.p[name] end
            end
            local list, n = Loot.Of(run, name)
            week.n = week.n + n
            for _, it in ipairs(list) do
                table.insert(week.items, { it = it, run = run })
                got[run.raid] = true
                class = class or it.x.c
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
-- The clicks. Each change goes on every officer's record of the piece, stamped with who and when.

local function Change(it, a, w, c, o)
    local m = math.max(GetServerTime(), it.x.m + 1)
    for _, ref in ipairs(it.refs) do
        local x = ref.x
        x.a, x.w, x.c, x.o, x.by, x.m = a, w, c, o or nil, ns.Names.Me(), m
        ns.Fire("SHARE", ref.s, x)
    end
    ns.Fire("LOOT")
end

function Loot.Give(it, name, class) Change(it, "a", name, class) end
function Loot.Offspec(it, on) Change(it, "a", it.x.w, it.x.c, on) end
function Loot.Skip(it) Change(it, "x", it.x.w, it.x.c) end
-- Off that player. An item from this week goes back to unassigned, to give to the right one.
function Loot.TakeOff(it)
    if it.x.i and it.x.r and it.g.run.wk == Loot.Week() then Change(it, "u") else Loot.Skip(it) end
end

-- A +1 without an item. It goes to the run's latest session (my own record of it, when I was there).
function Loot.Add(run, name, class)
    local parts = run.s[#run.s].parts
    local s = parts[#parts]
    for _, part in ipairs(parts) do if part.mine then s = part end end
    local now = GetServerTime()
    local x = { k = Loot.NewId(), a = "a", w = name, c = class, t = now, m = now, by = ns.Names.Me() }
    s.e[#s.e + 1] = x
    ns.Fire("SHARE", s, x)
    ns.Fire("LOOT")
end

-- Someone received an item in the session s: it's unassigned until an officer says who it's for.
function Loot.Got(s, who, class, item)
    local now = GetServerTime()
    local x = { k = Loot.NewId(), a = "u", i = item, r = who, rc = class, t = now, m = now }
    s.e[#s.e + 1] = x
    ns.Fire("SHARE", s, x)
    ns.Fire("DROP", s)
    ns.Fire("LOOT")
end
