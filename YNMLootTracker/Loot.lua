-- The loot count. One +1 = one piece of loot, whatever the item is. Only a click adds or removes one.
--
-- A session is one raid's raiding in one go (Session.lua starts and extends them):
--   { id, r = the raid's name, at = start, lt = last there, b = true once a boss was pulled,
--     li = the raid lockout's ID once the game gives it, g = the guild it was counted in,
--     mine = true when I was there (else it came from another officer, Share.lua), me = my character,
--     p = { ["First Surname"] = class } everyone who was in it,
--     e = { { k = ID, w = "First Surname", c = class, t = when, i = item ID if known, by = who
--             clicked, d = true once taken back }, ... } the loot, oldest first }
-- A run is one raid lockout: that raid's sessions in one of the game's reset weeks. Each run has its own
-- count, and a new week starts at zero by itself: nothing is ever reset or moved, only counted.
local ADDON, ns = ...

local Loot = {}
ns.Loot = Loot

local DAY, WEEK = 86400, 7 * 86400
Loot.GAP = 4 * 3600              -- a session goes on while the last news of it is this recent
Loot.KEEP = 104                  -- weeks kept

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

-- Two officers in one raid each have a session of it: together they're one. parts = the saved sessions.
local function Join(parts)
    table.sort(parts, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.id < b.id
    end)
    local out, g = {}, nil
    for _, s in ipairs(parts) do
        if not g or s.at - g.lt > Loot.GAP then
            g = { at = s.at, lt = s.lt, p = {}, e = {}, parts = {} }
            out[#out + 1] = g
        end
        g.lt, g.mine = math.max(g.lt, s.lt), g.mine or s.mine
        g.parts[#g.parts + 1] = s
        for name, class in pairs(s.p) do if not g.p[name] or g.p[name] == "" then g.p[name] = class end end
        for _, x in ipairs(s.e) do if not x.d then g.e[#g.e + 1] = x end end
    end
    return out
end

-- Every run, the latest first: { key, raid, wk, li, s = { sessions, oldest first }, n = pieces, lt }.
-- Sessions with the same lockout ID are one run, whoever was there. The game only gives the ID after the
-- first boss dies, so until then a session joins that week's run of the same raid with the most of the
-- same people, at least half (line-ups change between sessions; two groups on two lockouts don't mix).
function Loot.Runs()
    local live, runs, byKey, rest = Loot.Live(), {}, {}, {}
    local function New(s, li)
        local run = { raid = s.r, wk = Loot.Week(s.at), li = li, s = { s } }
        runs[#runs + 1] = run
        return run
    end
    for _, s in ipairs(Loot.Sessions()) do
        if Counts(s, live) then
            if s.li then
                local key = Loot.Week(s.at) .. "|" .. s.r .. "|" .. s.li
                if byKey[key] then table.insert(byKey[key].s, s) else byKey[key] = New(s, s.li) end
            else
                rest[#rest + 1] = s
            end
        end
    end
    for _, s in ipairs(rest) do
        local wk, best, most = Loot.Week(s.at), nil, -1
        for _, run in ipairs(runs) do
            if run.wk == wk and run.raid == s.r then
                local n, of = Shared(s, run)
                if n * 2 >= of and n > most then best, most = run, n end
            end
        end
        if best then table.insert(best.s, s) else New(s) end
    end
    local seen = {}
    for _, run in ipairs(runs) do
        for _, s in ipairs(run.s) do if s == live then run.live = true end end
        run.s = Join(run.s)
        run.n, run.lt = 0, 0
        for _, s in ipairs(run.s) do
            run.n, run.lt = run.n + #s.e, math.max(run.lt, s.lt)
            run.mine = run.mine or s.mine
        end
        run.key = run.wk .. "|" .. run.raid .. "|" .. run.s[1].at
    end
    -- Two groups through the same raid in one week: the second is "Barrow Deeps (2)".
    table.sort(runs, function(a, b) return a.s[1].at < b.s[1].at end)
    for _, run in ipairs(runs) do
        local k = run.wk .. "|" .. run.raid
        seen[k] = (seen[k] or 0) + 1
        run.name = seen[k] > 1 and (run.raid .. " (" .. seen[k] .. ")") or run.raid
    end
    table.sort(runs, function(a, b)
        if a.lt ~= b.lt then return a.lt > b.lt end
        return a.key > b.key
    end)
    return runs
end

-- This week's runs, latest first; and past weeks' runs that had loot.
function Loot.ThisWeek(runs)
    local out, wk = {}, Loot.Week()
    for _, run in ipairs(runs) do if run.wk == wk then out[#out + 1] = run end end
    return out
end
-- The run to show first: the raid I'm in, else the latest one I was in this week, else the latest.
function Loot.Now(runs)
    local week = Loot.ThisWeek(runs)
    for _, run in ipairs(week) do if run.live then return run end end
    for _, run in ipairs(week) do if run.mine then return run end end
    return week[1]
end
function Loot.Past(runs)
    local out, wk = {}, Loot.Week()
    for _, run in ipairs(runs) do if run.wk < wk and run.n > 0 then out[#out + 1] = run end end
    return out
end

---------------------------------------------------------------------------------------------------
-- Counting

-- Everyone in the run, in two lists: who's here and who's benched (raided this lockout, not here now).
-- here = the raid group as it is ({ name, class }), or nil for whoever was in the latest session.
-- Each: { name, class, week, session = in the latest session, other = from other raids that week,
-- came = sessions they were in, of = sessions, last = when they last got one, item = what }. Most loot first, then by name.
function Loot.Rows(runs, run, here)
    local by, main, bench = {}, {}, {}
    local function Row(name, class)
        local r = by[name]
        if not r then
            r = { name = name, week = 0, session = 0, other = 0, came = 0, of = run and #run.s or 0 }
            by[name] = r
        end
        if class and class ~= "" then r.class = class end
        return r
    end
    local latest = run and run.s[#run.s]
    for _, s in ipairs(run and run.s or {}) do
        for name, class in pairs(s.p) do
            local r = Row(name, class)
            r.came = r.came + 1
            if s == latest and not here then r.here = true end
        end
        for _, x in ipairs(s.e) do
            local r = Row(x.w, x.c)
            r.week = r.week + 1
            if not r.last or x.t >= r.last then r.last, r.item = x.t, x.i end
            if s == latest then r.session = r.session + 1 end
        end
    end
    for _, p in ipairs(here or {}) do Row(p.name, p.class).here = true end
    for _, other in ipairs(runs) do
        if run and other.key ~= run.key and other.wk == run.wk then
            for _, s in ipairs(other.s) do
                for _, x in ipairs(s.e) do
                    if by[x.w] then by[x.w].other = by[x.w].other + 1 end
                end
            end
        end
    end
    for _, r in pairs(by) do
        if r.here then main[#main + 1] = r else bench[#bench + 1] = r end
    end
    local function Order(a, b)
        if a.week ~= b.week then return a.week > b.week end
        return a.name < b.name
    end
    table.sort(main, Order)
    table.sort(bench, Order)
    return main, bench
end

-- What someone got in run's week: { { run, t, i }, ... }, latest first. all = with run itself, else only
-- the other raids.
function Loot.Pieces(runs, run, name, all)
    local out = {}
    for _, other in ipairs(runs) do
        if (all or other.key ~= run.key) and other.wk == run.wk then
            for _, s in ipairs(other.s) do
                for _, x in ipairs(s.e) do
                    if x.w == name then out[#out + 1] = { run = other, t = x.t, i = x.i } end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

-- The player with the most loot in a run: name, class, count.
function Loot.Top(run)
    local n, class, best = {}, {}, nil
    for _, s in ipairs(run.s) do
        for _, x in ipairs(s.e) do
            n[x.w], class[x.w] = (n[x.w] or 0) + 1, x.c
        end
    end
    for name, c in pairs(n) do
        if not best or c > n[best] or (c == n[best] and name < best) then best = name end
    end
    return best, class[best], n[best]
end

---------------------------------------------------------------------------------------------------
-- The clicks

-- +1 goes to the run's latest session: the one going on now, when it's live. (My own part of it, when
-- another officer has one too.)
function Loot.Add(run, name, class, item)
    local parts = run.s[#run.s].parts
    local s = parts[#parts]
    for _, part in ipairs(parts) do if part.mine then s = part end end
    local x = { k = Loot.NewId(), w = name, c = class, t = GetServerTime(), i = item, by = ns.Names.Me() }
    s.e[#s.e + 1] = x
    ns.Fire("SHARE", s, x)
    ns.Fire("LOOT")
end

-- Take back someone's latest +1 in the run. Returns false when they have none. It's marked, not removed,
-- so another officer's copy can't bring it back.
function Loot.TakeBack(run, name)
    local last, from
    for _, s in ipairs(run.s) do
        for _, part in ipairs(s.parts) do
            for _, x in ipairs(part.e) do
                if x.w == name and not x.d and (not last or x.t >= last.t) then last, from = x, part end
            end
        end
    end
    if not last then return false end
    last.d = true
    ns.Fire("SHARE", from, last)
    ns.Fire("LOOT")
    return true
end
