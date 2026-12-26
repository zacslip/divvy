-- Weeks, sessions and runs, as a raid leader's real week would make them.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local Loot, Group = ns.Loot, ns.Group
local HOUR, DAY = 3600, 86400

local function Raid(...)
    local rows = {}
    for i, name in ipairs({ ... }) do rows[i] = { name = name, group = math.floor((i - 1) / 5) + 1, class = "MAGE" } end
    SetRaid(rows)
    FireEvent("GROUP_ROSTER_UPDATE")
    Tick(1)
end
local function Enter(name, id) FAKE.inside = { name, id }; FireEvent("PLAYER_ENTERING_WORLD"); Tick(3) end
local function Leave() FAKE.inside = nil end
local function Kill(name, li, id)
    FireEvent("ENCOUNTER_START", 1, "Boss")
    FireEvent("ENCOUNTER_END", 1, "Boss", 9, 20, 1)
    FAKE.saved = { { name, li, id } }
    Tick(6)
    FireEvent("UPDATE_INSTANCE_INFO")
end
local function Week() return Loot.ThisWeek(Loot.Runs()) end
local function Row(name, run, here)
    local main, bench = Loot.Rows(Loot.Runs(), run, here)
    for _, r in ipairs(main) do if r.name == name then return r, "here" end end
    for _, r in ipairs(bench) do if r.name == name then return r, "bench" end end
end

-- Weeks turn over at the game's reset.
check(Loot.WeekStart(Loot.Week() + 1) == FAKE.resetAt, "the week ends at the game's weekly reset")
check(Loot.Week(FAKE.resetAt - 1) == Loot.Week() and Loot.Week(FAKE.resetAt) == Loot.Week() + 1, "to the second")

do
    -- When the game won't say and never has: Tuesday 15:00 UTC, the Americas and Oceanic reset.
    local f, was = C_DateAndTime.GetSecondsUntilWeeklyReset, ns.db.phase
    C_DateAndTime.GetSecondsUntilWeeklyReset, ns.db.phase = function() end, nil
    Tick(61)
    check(os.date("!%a %H:%M", Loot.WeekStart(Loot.Week())) == "Tue 15:00", "the backup is the real reset: Tuesday 15:00 UTC")
    C_DateAndTime.GetSecondsUntilWeeklyReset, ns.db.phase = f, was
    Tick(61)
end

-- Outside a raid nothing starts.
Raid("Ned Jones", "Bluey Heeler", "Bingo Heeler", "Chilli Heeler")
check(#Loot.Sessions() == 0, "a raid group in town isn't a session")
FAKE.inside, FAKE.raid = { "Hyjal Summit", 534 }, false
Tick(61)
check(#Loot.Sessions() == 0, "nor is being inside without a raid group")
FAKE.raid = true

-- Session 1 of Hyjal.
Enter("Hyjal Summit", 534)
check(#Loot.Sessions() == 1 and #Week() == 1 and Week()[1].live, "inside with a raid: a session starts")
Tick(3)
check(RAID_INFO_ASKS > 0, "and the game is asked for the lockout")
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
Kill("Hyjal Summit", 7001, 534)
check(Week()[1].li == 7001, "the lockout ID is known after the first boss")
Loot.Add(Week()[1], "Bandit Heeler", "ROGUE")
Raid("Ned Jones", "Bluey Heeler", "Bingo Heeler", "Bandit Heeler")
Tick(2 * HOUR, 30)
check(#Loot.Sessions() == 1, "two hours on, still the same session")
local r, where = Row("Chilli Heeler", Week()[1], Group.people)
check(r and where == "bench" and r.week == 0, "someone who left is benched, even with no loot")

-- Out for a break, then back in.
Leave(); Tick(HOUR, 30); Enter("Hyjal Summit", 534)
check(#Loot.Sessions() == 1, "an hour out and back: the same session")

-- Next day, another line-up, same lockout.
Leave(); Tick(20 * HOUR, 60)
check(Loot.Live() == nil and Week()[1].n == 2, "raid over: not live, the week's loot stays")
Raid("Ned Jones", "Bluey Heeler", "Stray Pugsley", "Outside Person", "Another Person")
Enter("Hyjal Summit", 534)
FireEvent("UPDATE_INSTANCE_INFO")
check(#Loot.Sessions() == 2 and #Week() == 1 and #Week()[1].s == 2, "the next day: a second session of the same run")
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
Loot.Add(Week()[1], "Stray Pugsley", "MAGE")
r, where = Row("Bluey Heeler", Week()[1], Group.people)
check(where == "here" and r.week == 2 and r.session == 1 and r.came == 2 and r.of == 2, "2 this week, 1 this session, in 2 of 2 sessions")
r, where = Row("Bandit Heeler", Week()[1], Group.people)
check(where == "bench" and r.week == 1 and r.session == 0 and r.came == 1 and r.of == 2, "yesterday's raider is benched with their loot, 1 of 2")
r = Row("Stray Pugsley", Week()[1], Group.people)
check(r.week == 1 and r.came == 1, "the new person: 1 of 2")
Loot.Add(Week()[1], "Bandit Heeler", "ROGUE")
check(Row("Bandit Heeler", Week()[1], Group.people).week == 2 and Loot.TakeBack(Week()[1], "Bandit Heeler"), "a benched player can be fixed too")

-- -1 reaches back into the earlier session, and never goes below zero.
local hyjal = Week()[1]
check(Loot.TakeBack(hyjal, "Bandit Heeler") and not Loot.TakeBack(hyjal, "Bandit Heeler"), "-1 takes from the earlier session, then stops")
Loot.Add(hyjal, "Bandit Heeler", "ROGUE")

-- Onyxia straight after: its own count, and +n from the other raid.
Leave(); Tick(600, 30); Enter("Onyxia's Lair", 249)
check(#Week() == 2 and Week()[1].raid == "Onyxia's Lair" and Week()[1].live, "another raid is its own run, and it's the one going on")
r = Row("Bluey Heeler", Week()[1], Group.people)
check(r.week == 0 and r.other == 2, "nothing here yet, +2 from other raids")
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
r = Row("Bluey Heeler", Week()[2])
check(r.week == 2 and r.other == 1, "and seen from Hyjal: 2, and +1 from Onyxia")
local e = Loot.Elsewhere(Loot.Runs(), Week()[1], "Bluey Heeler")
check(#e == 2 and e[1].run.raid == "Hyjal Summit" and e[1].t > e[2].t, "the +n lists each piece, latest first")
Leave(); Tick(600, 30); Enter("Hyjal Summit", 534)
check(#Loot.Sessions() == 3 and Week()[1].raid == "Hyjal Summit", "back to Hyjal the same evening: that session goes on")

-- Two groups on two lockouts of one raid don't mix, whichever way it's found out.
FAKE.saved = { { "The Hyjal Summit", 7002, 0 } }
FireEvent("UPDATE_INSTANCE_INFO")
check(#Week() == 3 and #Week()[1].s == 1 and Week()[1].name == "Hyjal Summit (2)", "a different lockout ID is a second run")

-- Before the first boss there's no lockout ID: the people decide.
local function Session(li, at, ...)
    local s = { id = Loot.NewId(), mine = true, r = "Barrow Deeps", li = li, at = at, lt = at + 60, b = true, p = {}, e = {} }
    for _, n in ipairs({ ... }) do s.p[n] = "MAGE" end
    return s
end
local now = GetServerTime()
local list = Loot.Sessions()
for i = #list, 1, -1 do list[i] = nil end
list[1] = Session(11, now - 9000, "A A", "B B", "C C", "D D")
list[2] = Session(12, now - 8000, "E E", "F F", "G G", "H H")
list[3] = Session(nil, now - 100, "E E", "F F", "G G", "Z Z")
local w = Week()
check(#w == 2 and w[1].li == 12 and w[1].s[1].p["Z Z"] and w[1].s[1].p["H H"], "a changed line-up joins the group it shares most people with")
list[3] = Session(nil, now - 100, "V V", "W W", "X X", "A A")
check(#Week() == 3, "a mostly different group is its own run")

-- A look inside that comes to nothing is forgotten.
for i = #list, 1, -1 do list[i] = nil end
Leave(); FAKE.saved = {}
Enter("Barrow Deeps", 600)
Leave(); Tick(5 * HOUR, 60)
check(#Week() == 0, "zoning in for a look isn't a session once it's over")
Enter("Onyxia's Lair", 249)
check(#list == 1 and list[1].r == "Onyxia's Lair", "and it's cleared away")

-- The weekly reset, mid-raid and with nobody clicking anything.
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
Tick(8 * DAY, 60)
FAKE.inside = nil
local past = Loot.Past(Loot.Runs())
check(#past == 1 and past[1].n == 1 and past[1].name == "Onyxia's Lair", "after the reset, last week is in the history")
r = Week()[1] and Row("Bluey Heeler", Week()[1])
check(not r or r.week == 0, "and everyone starts at zero")
local top, class, n = Loot.Top(past[1])
check(top == "Bluey Heeler" and class == "MAGE" and n == 1, "with who had the most")

-- The reset time is remembered for when the game doesn't give it.
local wk = Loot.Week()
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return Secret() end
Tick(120)
check(Loot.Week() == wk, "a hidden reset time: the last one read is used")

-- Saved data survives a reload; old weeks are dropped in the end.
YNMLootTrackerDB.sessions[1].id, YNMLootTrackerDB.sessions[1].mine, YNMLootTrackerDB.sessions[1].e[1].k = nil, nil, nil
local ns2 = LoadAddon("YNMLootTracker", "YNMLootTracker")
check(#ns2.Loot.Past(ns2.Loot.Runs()) == 1, "still there after a reload")
check(YNMLootTrackerDB.sessions[1].id and YNMLootTrackerDB.sessions[1].mine and YNMLootTrackerDB.sessions[1].e[1].k, "the first test build's sessions get IDs")
YNMLootTrackerDB.sessions[1].at, YNMLootTrackerDB.sessions[1].lt = 1000, 2000
Enter("Barrow Deeps", 600)
check(YNMLootTrackerDB.sessions[1].at ~= 1000, "sessions older than two years go")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
