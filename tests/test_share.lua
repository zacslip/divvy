-- Two officers (three later), each with their own addon and saved data, on one pretend officer channel.
local HOUR = 3600
local clients, wire = {}, 0
-- A client whose messages reach every other one that's online.
local function Client(name)
    GSwagDB = nil
    local keep = {}
    for _, c in ipairs(clients) do keep[c] = c.db end
    local ns = LoadAddon("GSwag", "GSwag")
    for c, db in pairs(keep) do c.db = db end          -- (loading fires for all of them here)
    ns.who, ns.online = name, true
    ns.Share.Raw = function(text)
        assert(#text <= 255, "over 255 bytes")
        if not ns.online then return 10 end
        wire = wire + 1
        for _, c in ipairs(clients) do
            if c.online then c.Share.Receive("GSwag1", text, "OFFICER", name .. "-SERVER1Realm1PvE") end
        end
        return 0
    end
    ns.Names.Me = function() return name end
    clients[#clients + 1] = ns
    FireEvent("PLAYER_ENTERING_WORLD")
    return ns
end
local function Raid(...)
    local rows = {}
    for i, n in ipairs({ ... }) do rows[i] = { name = n, group = math.floor((i - 1) / 5) + 1, class = "MAGE" } end
    SetRaid(rows)
    FireEvent("GROUP_ROSTER_UPDATE")
    Tick(1)
end
-- Only one of them is in the raid: the others' addons don't see the game at all meanwhile.
local function Play(ns, fn)
    local real = GetInstanceInfo
    local touch = {}
    for _, c in ipairs(clients) do if c ~= ns then touch[c] = c.testDB; c.testDB = { sessions = {}, drops = {} } end end
    fn()
    for _, c in ipairs(clients) do if c ~= ns then c.testDB = touch[c] end end
    GetInstanceInfo = real
end
local function Row(ns, name, raid)
    local runs = ns.Loot.Runs()
    for _, run in ipairs(runs) do
        if run.raid == raid then
            local list, n = ns.Loot.Of(run, name)
            return { week = n, items = list, other = (ns.Loot.Other(runs, run, name)) }, run
        end
    end
end
local function Now(ns) return ns.Loot.Now(ns.Loot.Runs()) end
local function TakeBack(ns, raid, name)
    local r = Row(ns, name, raid)
    ns.Loot.TakeOff(r.items[#r.items])
end

-- Ann runs Hyjal while Bea's offline.
local ann = Client("Ann Officer")
Tick(15)
FAKE.inside = { "Hyjal Summit", 534 }
Raid("Ned Jones", "Bluey Heeler", "Bingo Heeler", "Chilli Heeler")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(30)
local before = wire
Tick(120)
check(wire == before, "a look inside with no boss pulled isn't shared")
FireEvent("ENCOUNTER_START", 1, "Boss")
Tick(3)
ann.Loot.Add(Now(ann), "Bluey Heeler", "MAGE")
ann.Loot.Add(Now(ann), "Bluey Heeler", "MAGE")
ann.Loot.Add(Now(ann), "Bingo Heeler", "MAGE")
TakeBack(ann, "Hyjal Summit", "Bingo Heeler")
FAKE.saved = { { "Hyjal Summit", 7001, 534 } }
FireEvent("UPDATE_INSTANCE_INFO")
Tick(20)
FAKE.inside, FAKE.saved = nil, {}

-- Bea logs in later and catches up.
local bea = Client("Bea Officer")
check(#bea.db.sessions == 0, "Bea starts with nothing")
Tick(90)
local r, run = Row(bea, "Bluey Heeler", "Hyjal Summit")
check(r and r.week == 2 and #run.s == 1 and run.li == 7001 and run.by == "Ann Officer", "at login Bea gets Ann's raid, with the lockout and both pieces")
check(Row(bea, "Bingo Heeler", "Hyjal Summit").week == 0, "the piece Ann took back doesn't count")
check(#run.items == 2 and not run.live and not run.mine, "and it isn't Bea's own raid going on")
check(bea.db.sessions[1].e[1].by == "Ann Officer", "who gave it is kept")
check(ann.Share.Digest() == bea.Share.Digest(), "both have the same")
before = wire
Tick(600)
check(wire == before, "then it's quiet")

-- Bea's own raid the same week: Bluey's loot from Ann's raid is the +n.
Play(bea, function()
    FAKE.inside = { "Onyxia's Lair", 249 }
    Raid("Ned Jones", "Bluey Heeler", "Stray Pugsley")
    FireEvent("PLAYER_ENTERING_WORLD")
    FireEvent("ENCOUNTER_START", 1, "Boss")
    Tick(3)
end)
r = Row(bea, "Bluey Heeler", "Onyxia's Lair")
check(r and r.week == 0 and r.other == 2, "in Bea's raid Bluey shows +2 from Ann's")
Play(bea, function() bea.Loot.Add(Now(bea), "Bluey Heeler", "MAGE") end)
FAKE.inside = nil
Tick(20)
r = Row(ann, "Bluey Heeler", "Hyjal Summit")
check(r.week == 2 and r.other == 1, "seconds later Ann sees +1 from Bea's")
check(Now(ann).raid == "Hyjal Summit", "Ann's window still opens on her own raid")

-- Bea takes one of Ann's back; it goes for both.
TakeBack(bea, "Hyjal Summit", "Bluey Heeler")
Tick(10)
check(Row(ann, "Bluey Heeler", "Hyjal Summit").week == 1, "a -1 reaches the officer who gave it")

-- Both offline from each other, both with news: after one login both have everything.
bea.online = false
ann.online = false
local _, h2 = Row(ann, "Bingo Heeler", "Hyjal Summit")
ann.Loot.Add(h2, "Bingo Heeler", "MAGE")
local _, o2 = Row(bea, "Stray Pugsley", "Onyxia's Lair")
bea.Loot.Add(o2, "Stray Pugsley", "MAGE")
Tick(20)
ann.online, bea.online = true, true
local cat = Client("Cat Officer")
Tick(240)
check(ann.Share.Digest() == bea.Share.Digest() and bea.Share.Digest() == cat.Share.Digest(), "a third login brings all three level")
check(Row(bea, "Bingo Heeler", "Hyjal Summit").week == 1 and Row(ann, "Stray Pugsley", "Onyxia's Lair").week == 1, "with everyone's news")
before = wire
Tick(600)
check(wire == before, "and it stops")

-- Two officers in the same raid, before and after the lockout ID: one session, one count.
FAKE.inside = { "Barrow Deeps", 600 }
Raid("Ned Jones", "Bluey Heeler", "Bingo Heeler", "Chilli Heeler", "Stray Pugsley")
FireEvent("PLAYER_ENTERING_WORLD")
FireEvent("ENCOUNTER_START", 1, "Boss")
Tick(3)
ann.Loot.Add(Now(ann), "Chilli Heeler", "MAGE")
bea.Loot.Add(Now(bea), "Chilli Heeler", "MAGE")
Tick(30)
for _, c in ipairs({ ann, bea, cat }) do
    r, run = Row(c, "Chilli Heeler", "Barrow Deeps")
    check(r.week == 2 and #run.s == 1 and #c.Loot.Runs() == 3,
        c.who .. ": the two officers' sessions are one raid, one session")
end
FAKE.saved = { { "Barrow Deeps", 8001, 600 } }
FireEvent("UPDATE_INSTANCE_INFO")
Tick(30)
r, run = Row(ann, "Chilli Heeler", "Barrow Deeps")
check(run.li == 8001 and #run.s == 1 and r.week == 2, "and still one once the lockout is known")

-- Both officers see the same drop: one piece, whoever deals with it.
for _, c in ipairs({ ann, bea }) do c.Loot.Got(c.Loot.Live(), "Bingo Heeler", "MAGE", 279032); Tick(1) end
Tick(20)
for _, c in ipairs({ ann, bea, cat }) do check(#c.Loot.Unassigned(Now(c)) == 1 or c == cat, c.who .. ": one drop seen by two officers is one piece") end
bea.Loot.Give(bea.Loot.Unassigned(Now(bea))[1], "Stray Pugsley", "MAGE")
Tick(10)
for _, c in ipairs({ ann, bea, cat }) do
    r, run = Row(c, "Stray Pugsley", "Barrow Deeps")
    check(r.week == 1 and r.items[1].x.i == 279032 and r.items[1].x.by == "Bea Officer" and #c.Loot.Unassigned(run) == 0, c.who .. ": given once, by Bea")
end
-- Then both change it, out of touch: the later click wins for everyone.
ann.online, bea.online = false, false
ann.Loot.Give(Row(ann, "Stray Pugsley", "Barrow Deeps").items[1], "Bluey Heeler", "MAGE")
Tick(30)
bea.Loot.Give(Row(bea, "Stray Pugsley", "Barrow Deeps").items[1], "Bingo Heeler", "MAGE")
Tick(30)
ann.online, bea.online = true, true
local dot = Client("Dot Officer")
Tick(300)
for _, c in ipairs({ ann, bea, cat, dot }) do
    check(Row(c, "Bingo Heeler", "Barrow Deeps").week == 1 and Row(c, "Bluey Heeler", "Barrow Deeps").week == 0, c.who .. ": the later of two changes wins")
end
check(ann.Share.Digest() == dot.Share.Digest() and cat.Share.Digest() == dot.Share.Digest(), "and all four are level")
-- Two of one item for one player in one go are two pieces.
for _, c in ipairs({ ann, bea }) do for _ = 1, 2 do c.Loot.Got(c.Loot.Live(), "Bluey Heeler", "MAGE", 17064) end end
Tick(20)
check(#ann.Loot.Unassigned(Now(ann)) == 2 and #bea.Loot.Unassigned(Now(bea)) == 2, "two of the same item stay two")

-- A boss fight holds messages; they go after it.
FAKE.chatLocked = true
ann.Loot.Add(Now(ann), "Bingo Heeler", "MAGE")
Tick(30)
check(Row(cat, "Bingo Heeler", "Barrow Deeps").week == 1, "nothing goes out in a boss fight")
FAKE.chatLocked = false
Tick(10)
check(Row(cat, "Bingo Heeler", "Barrow Deeps").week == 2, "it goes once it's over")
FAKE.inside, FAKE.saved = nil, {}

-- Junk, other channels, and a full 40-player raid.
local digest = cat.Share.Digest()
local now = GetServerTime()
local sid, T = cat.db.sessions[1].id, "\t"
for _, t in ipairs({ "", "S", "S\tx\ty", "S\t1-1\tRaid\t5\t6\t0\t0", "S\t1-1\tA|cff\t" .. now .. T .. now .. "\t0\t0", "P\t1-1\tA:1:1", "E", "P", "Z\t1", "Q", "Q\tx\ty\tz",
    "R\t1", "F\t99999999\t1:1", "E\t9-9\t1-1:a:1:1:1::0:Bob B:1:0:",
    "E\t" .. sid .. "\t1-2:a:" .. now .. ":" .. now .. ":0::0:A|b C:1:0:;bad:a:1:1:1::0:Bob B:1:0:",
    "E\t" .. sid .. "\t1-3:a:99:99:0::0:Bob B:1:0:", "E\t" .. sid .. "\t1-4:z:" .. now .. ":" .. now .. ":0::0:Bob B:1:0:",
    "E\t" .. sid .. "\t1-5:a:" .. now .. ":" .. (now + 9999) .. ":0::0:Bob B:1:0:", "E\t" .. sid .. "\t1-6:u:" .. now .. ":" .. now .. ":0::0::0:0:" }) do
    cat.Share.Receive("GSwag1", t, "OFFICER", "Mean Person")
end
cat.Share.Receive("GSwag1", "S\t1-1\tRaid\t" .. now .. "\t" .. now .. "\t0\t0", "GUILD", "Mean Person")
cat.Share.Receive("GSwag1", Secret(), "OFFICER", Secret())
check(cat.Share.Digest() == digest and #ERRORS == 0, "junk and other channels change nothing (" .. (ERRORS[1] or "no errors") .. ")")

local many = {}
for i = 1, 40 do many[i] = "Longfirstname" .. string.char(96 + (i - 1) % 26 + 1) .. " Longsurname" .. string.char(96 + math.ceil(i / 26)) end
Play(ann, function()
    FAKE.inside = { "Molten Core", 409 }
    Raid(unpack(many))
    FireEvent("PLAYER_ENTERING_WORLD")
    Tick(3)
    for i = 1, 40 do ann.Loot.Add(Now(ann), many[i], "MAGE") end
    FAKE.inside = nil
end)
Tick(90)
r, run = Row(cat, many[40], "Molten Core")
check(r and #run.items == 40, "a 40-player raid with 40 pieces arrives whole")

-- A month on, someone new gets every week, not just this one.
FAKE.inside = nil
local old = ann.Loot.Week()
Tick(28 * 86400, 600)
local eve = Client("Eve Officer")
Tick(600)
check(eve.Loot.Week() == old + 4 and eve.Share.Digest(old) == ann.Share.Digest(old) and eve.Share.Digest(old) ~= "0:0", "a new officer gets the weeks before too")
before = wire
Tick(600)
check(wire == before, "and then it's quiet")
-- One old week changed while she's away: only that week goes again.
eve.online = false
local hy
for _, run2 in ipairs(ann.Loot.Runs(old)) do if run2.raid == "Hyjal Summit" then hy = run2 end end
ann.Loot.Add(hy, "Bluey Heeler", "MAGE")
Tick(30)
eve.online = true
before = wire
Client("Fay Officer").online = false
eve.Share.Receive("GSwag1", "Q\t" .. old .. "\t" .. old .. "\t" .. old .. "=" .. ann.Share.Digest(old), "OFFICER", "Ann Officer")
Tick(120)
check(eve.Share.Digest(old) == ann.Share.Digest(old), "a change to an old week is caught up")

-- Another guild's officers never get this guild's loot.
FAKE.guild = "Other Guild"
check(ann.Share.Digest(old) == "0:0", "in another guild there's nothing to share")
FAKE.guild = "The Good Sorts"
check(#WHISPERS == 0 and #ERRORS == 0, "no chat and no errors (" .. (ERRORS[1] or "none") .. ")")
