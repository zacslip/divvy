-- Weeks, sessions and runs, as a raid leader's real week would make them.
DivvyDB = nil
local ns = LoadAddon("Divvy", "Divvy")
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
local function Week() return Loot.Runs() end
-- { week, session, other, where = "here" / "bench" }
local function Row(name, run, here)
    local runs = Loot.Runs()
    local now = Loot.Find(runs, Loot.IdOf(run))
    local _, n = Loot.Of(now, name)
    local r = { week = n, other = (Loot.Other(runs, now, name)), session = 0 }
    for _, t in ipairs(Loot.Table(runs).rows) do if t.name == name then r.session, r.total = t.session, t.total end end
    local list = here or Loot.People(now)
    for _, p in ipairs(list) do if p.name == name then r.where = "here" end end
    for _, p in ipairs(Loot.Benched(now, list)) do if p.name == name then r.where = "bench" end end
    return r, r.where
end
local function TakeBack(run, name)
    local list = Loot.Of(Loot.Find(Loot.Runs(), Loot.IdOf(run)), name)
    if #list == 0 then return false end
    Loot.TakeOff(list[#list])
    return true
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
check(Loot.Live() == nil and #Week()[1].items == 2, "raid over: not live, the week's loot stays")
Raid("Ned Jones", "Bluey Heeler", "Stray Pugsley", "Outside Person", "Another Person")
Enter("Hyjal Summit", 534)
FireEvent("UPDATE_INSTANCE_INFO")
check(#Loot.Sessions() == 2 and #Week() == 1 and #Week()[1].s == 2, "the next day: a second session of the same run")
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
Loot.Add(Week()[1], "Stray Pugsley", "MAGE")
r, where = Row("Bluey Heeler", Week()[1], Group.people)
check(where == "here" and r.week == 2 and r.session == 1, "2 this week, 1 this session")
r, where = Row("Bandit Heeler", Week()[1], Group.people)
check(where == "bench" and r.week == 1 and r.session == 0, "yesterday's raider is benched with their loot")
r = Row("Stray Pugsley", Week()[1], Group.people)
check(r.week == 1 and r.where == "here", "the new person is here")
Loot.Add(Week()[1], "Bandit Heeler", "ROGUE")
check(Row("Bandit Heeler", Week()[1], Group.people).week == 2 and TakeBack(Week()[1], "Bandit Heeler"), "a benched player can be fixed too")

-- -1 reaches back into the earlier session, and never goes below zero.
local hyjal = Week()[1]
check(TakeBack(hyjal, "Bandit Heeler") and not TakeBack(hyjal, "Bandit Heeler"), "-1 takes from the earlier session, then stops")
Loot.Add(hyjal, "Bandit Heeler", "ROGUE")

-- Onyxia straight after: its own count, and +n from the other raid.
Leave(); Tick(600, 30); Enter("Onyxia's Lair", 249)
check(#Week() == 2 and Week()[1].raid == "Onyxia's Lair" and Week()[1].live, "another raid is its own run, and it's the one going on")
r = Row("Bluey Heeler", Week()[1], Group.people)
check(r.week == 0 and r.other == 2, "nothing here yet, +2 from other raids")
Loot.Add(Week()[1], "Bluey Heeler", "MAGE")
r = Row("Bluey Heeler", Week()[2])
check(r.week == 2 and r.other == 1, "and seen from Hyjal: 2, and +1 from Onyxia")
local _, from = Loot.Other(Loot.Runs(), nil, "Bluey Heeler")
check(#from == 2 and Row("Bluey Heeler", Week()[1]).total == 3, "3 for the week, from two raids")
Leave(); Tick(600, 30); Enter("Hyjal Summit", 534)
check(#Loot.Sessions() == 3 and Week()[1].raid == "Hyjal Summit", "back to Hyjal the same evening: that session goes on")

-- Two groups on two lockouts of one raid don't mix, whichever way it's found out.
FAKE.saved = { { "The Hyjal Summit", 7002, 0 } }
FireEvent("UPDATE_INSTANCE_INFO")
check(#Week() == 3 and #Week()[1].s == 1 and Week()[1].li == 7002, "a different lockout ID is a second run")
check(#Loot.Table(Week()).raids == 2, "but one column in the week's list")

-- Before the first boss there's no lockout ID: the people decide.
local function Session(li, at, ...)
    local s = { id = Loot.NewId(), r = "Barrow Deeps", li = li, at = at, lt = at + 60, b = true, p = {}, e = {} }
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
check(#w == 2 and w[1].li == 12 and w[1].s[2].p["Z Z"] and w[1].s[1].p["H H"], "a changed line-up joins the group it shares most people with")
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
local weeks = Loot.Weeks()
local past = Loot.Table(Loot.Runs(weeks[2]))
check(#weeks >= 2 and past.n == 1 and past.raids[1] == "Onyxia's Lair", "after the reset, last week is in the history")
r = Week()[1] and Row("Bluey Heeler", Week()[1])
check(not r or r.week == 0, "and everyone starts at zero")
local mine, class = Loot.Player("Bluey Heeler")
check(mine[#mine].n == 1 and mine[#mine].items[1].run.raid == "Onyxia's Lair" and class == "MAGE", "a player's own history has it")

-- The reset time is remembered for when the game doesn't give it.
local wk = Loot.Week()
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return Secret() end
Tick(120)
check(Loot.Week() == wk, "a hidden reset time: the last one read is used")

-- Saved data survives a reload; old weeks are dropped in the end.
local ns2 = LoadAddon("Divvy", "Divvy")
check(#ns2.Loot.Weeks() == #Loot.Weeks() and #ns2.Loot.Weeks() >= 2, "still there after a reload")
local keptAt = DivvyDB.sessions[1].at
DivvyDB.sessions[1].at, DivvyDB.sessions[1].lt = 1000, 2000
Enter("Barrow Deeps", 600)
check(DivvyDB.sessions[1].at == 1000, "old raids are kept for good")
DivvyDB.sessions[1].at, DivvyDB.sessions[1].lt = keptAt, keptAt

-- Unassigned loot, offspec, and taking off.
SetRaid({ { name = "Ned Jones", group = 1, class = "SHAMAN" }, { name = "Bluey Heeler", group = 2, class = "WARRIOR", role = "TANK" },
    { name = "Bingo Heeler", group = 2, class = "MAGE" } })
FireEvent("GROUP_ROSTER_UPDATE"); Tick(1)
Loot = ns2.Loot
local live = Loot.Live()
check(live and live.sg["Bluey Heeler"] == 2, "a session knows everyone's group")
check(live.rl["Bluey Heeler"] == "TANK" and live.rl["Bingo Heeler"] == nil, "and the roles that were set")
Loot.Got(live, "Bluey Heeler", "WARRIOR", 279032)
local run = Loot.Now(Loot.Runs())
local base = #run.items - 1
check(#Loot.Unassigned(run) == 1 and #Loot.Of(run, "Bluey Heeler") == 0, "received loot is unassigned, and counts for nobody")
Tick(3 * DAY, 600)
if Loot.Week() == run.wk then check(#Loot.Unassigned(Loot.Now(Loot.Runs())) == 1, "it waits as long as it takes") end
Loot.Give(Loot.Unassigned(run)[1], "Bingo Heeler", "MAGE")
run = Loot.Runs(run.wk)[1]
local got, n = Loot.Of(run, "Bingo Heeler")
check(#got == 1 and n == 1 and got[1].x.r == "Bluey Heeler" and #Loot.Unassigned(run) == 0, "given to someone else: it's theirs, and who received it is kept")
Loot.Offspec(got[1], true)
got, n = Loot.Of(Loot.Runs(run.wk)[1], "Bingo Heeler")
check(#got == 1 and n == 1 and got[1].x.o, "offspec is marked, and counts like any other piece")
Loot.TakeOff(got[1])
run = Loot.Runs(run.wk)[1]
check(#Loot.Of(run, "Bingo Heeler") == 0 and #run.items == base + (run.wk == Loot.Week() and 1 or 0), "taken off: back to unassigned while it's still that week")
Loot.Add(run, "Bingo Heeler", "MAGE")
got = Loot.Of(Loot.Runs(run.wk)[1], "Bingo Heeler")
check(#got == 1 and got[1].x.i == nil, "a +1 without an item")
Loot.TakeOff(got[1])
check(#Loot.Of(Loot.Runs(run.wk)[1], "Bingo Heeler") == 0 and #Loot.Runs(run.wk)[1].items == #run.items, "that one just goes")
-- Raids an older test version received from other officers go at load; my own stay.
DivvyDB = { schema = 2, sessions = { { id = "a", mine = true, r = "Hyjal Summit", at = GetServerTime(), lt = GetServerTime(), b = true, p = {}, e = {} },
    { id = "b", r = "Onyxia's Lair", at = GetServerTime(), lt = GetServerTime(), b = true, p = {}, e = {} } } }
local ns3 = LoadAddon("Divvy", "Divvy")
check(#ns3.db.sessions == 1 and ns3.db.sessions[1].id == "a" and ns3.db.schema == 3, "only my own raids are kept")
LoadAddon("Divvy", "Divvy")
check(#DivvyDB.sessions == 1, "and that's done once")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
