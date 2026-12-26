-- Two officers (three later), each with their own addon and saved data, on one pretend officer channel.
local HOUR = 3600
local clients, wire = {}, 0
-- A client whose messages reach every other one that's online.
local function Client(name)
    YNMLootTrackerDB = nil
    local keep = {}
    for _, c in ipairs(clients) do keep[c] = c.db end
    local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
    for c, db in pairs(keep) do c.db = db end          -- (loading fires for all of them here)
    ns.who, ns.online = name, true
    ns.Share.Raw = function(text)
        assert(#text <= 255, "over 255 bytes")
        if not ns.online then return 10 end
        wire = wire + 1
        for _, c in ipairs(clients) do
            if c.online then c.Share.Receive("YNMLoot1", text, "OFFICER", name .. "-SERVER1Realm1PvE") end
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
    for _, run in ipairs(ns.Loot.ThisWeek(runs)) do
        if run.name == raid then
            local main, bench = ns.Loot.Rows(runs, run)
            for _, list in ipairs({ main, bench }) do for _, r in ipairs(list) do if r.name == name then return r, run end end end
        end
    end
end

-- Ann runs Hyjal while Bea's offline.
local ann = Client("Ann Officer")
Tick(15)
FAKE.inside = { "Hyjal Summit", 534 }
Raid("Ned Jones", "Bluey Heeler", "Bingo Heeler", "Chilli Heeler")
FireEvent("PLAYER_ENTERING_WORLD")
FireEvent("ENCOUNTER_START", 1, "Boss")
Tick(3)
local before = wire
Tick(120)
check(wire == before, "a raid with no loot counted isn't shared")
ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), "Bluey Heeler", "MAGE")
ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), "Bluey Heeler", "MAGE")
ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), "Bingo Heeler", "MAGE")
ann.Loot.TakeBack(ann.Loot.Now(ann.Loot.Runs()), "Bingo Heeler")
FAKE.saved = { { "Hyjal Summit", 7001, 534 } }
FireEvent("UPDATE_INSTANCE_INFO")
Tick(20)
FAKE.inside, FAKE.saved = nil, {}

-- Bea logs in later and catches up.
local bea = Client("Bea Officer")
check(#bea.db.sessions == 0, "Bea starts with nothing")
Tick(90)
local r, run = Row(bea, "Bluey Heeler", "Hyjal Summit")
check(r and r.week == 2 and r.came == 1 and run.li == 7001, "at login Bea gets Ann's raid, with the lockout and both pieces")
check(Row(bea, "Bingo Heeler", "Hyjal Summit").week == 0, "the piece Ann took back doesn't count")
check(run.n == 2 and not run.live and not run.mine, "and it isn't Bea's own raid going on")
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
Play(bea, function() bea.Loot.Add(bea.Loot.Now(bea.Loot.Runs()), "Bluey Heeler", "MAGE") end)
FAKE.inside = nil
Tick(20)
r = Row(ann, "Bluey Heeler", "Hyjal Summit")
check(r.week == 2 and r.other == 1, "seconds later Ann sees +1 from Bea's")
check(ann.Loot.Now(ann.Loot.Runs()).raid == "Hyjal Summit", "Ann's window still opens on her own raid")

-- Bea takes one of Ann's back; it goes for both.
local _, hyjal = Row(bea, "Bluey Heeler", "Hyjal Summit")
bea.Loot.TakeBack(hyjal, "Bluey Heeler")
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
ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), "Chilli Heeler", "MAGE")
bea.Loot.Add(bea.Loot.Now(bea.Loot.Runs()), "Chilli Heeler", "MAGE")
Tick(30)
for _, c in ipairs({ ann, bea, cat }) do
    r, run = Row(c, "Chilli Heeler", "Barrow Deeps")
    check(r.week == 2 and r.session == 2 and r.of == 1 and r.came == 1 and #c.Loot.ThisWeek(c.Loot.Runs()) == 3,
        c.who .. ": the two officers' sessions are one raid, one session")
end
FAKE.saved = { { "Barrow Deeps", 8001, 600 } }
FireEvent("UPDATE_INSTANCE_INFO")
Tick(30)
r, run = Row(ann, "Chilli Heeler", "Barrow Deeps")
check(run.li == 8001 and #run.s == 1 and r.week == 2, "and still one once the lockout is known")

-- A boss fight holds messages; they go after it.
FAKE.chatLocked = true
ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), "Bingo Heeler", "MAGE")
Tick(30)
check(Row(cat, "Bingo Heeler", "Barrow Deeps").week == 0, "nothing goes out in a boss fight")
FAKE.chatLocked = false
Tick(10)
check(Row(cat, "Bingo Heeler", "Barrow Deeps").week == 1, "it goes once it's over")
FAKE.inside, FAKE.saved = nil, {}

-- Junk, other channels, and a full 40-player raid.
local digest = cat.Share.Digest()
local now = GetServerTime()
for _, t in ipairs({ "", "S", "S\tx\ty", "S\t1-1\tRaid\t5\t6\t0\t0", "S\t1-1\tA|cff\t" .. now .. "\t" .. now .. "\t0\t0", "P\t1-1\tA:1",
    "E\t9-9\t1-1:Bob:1:1:x:0", "E", "P", "Z\t1", "E\t" .. cat.db.sessions[1].id .. "\t1-2:A|b C:1:" .. now .. "::0:0;bad:Bob B:1:" .. now .. "::0:0",
    "E\t" .. cat.db.sessions[1].id .. "\t1-3:Bob B:1:99:x:0:0" }) do
    cat.Share.Receive("YNMLoot1", t, "OFFICER", "Mean Person")
end
cat.Share.Receive("YNMLoot1", "S\t1-1\tRaid\t" .. now .. "\t" .. now .. "\t0\t0", "GUILD", "Mean Person")
cat.Share.Receive("YNMLoot1", Secret(), "OFFICER", Secret())
check(cat.Share.Digest() == digest and #ERRORS == 0, "junk and other channels change nothing (" .. (ERRORS[1] or "no errors") .. ")")

local many = {}
for i = 1, 40 do many[i] = "Longfirstname" .. string.char(96 + (i - 1) % 26 + 1) .. " Longsurname" .. string.char(96 + math.ceil(i / 26)) end
Play(ann, function()
    FAKE.inside = { "Molten Core", 409 }
    Raid(unpack(many))
    FireEvent("PLAYER_ENTERING_WORLD")
    Tick(3)
    for i = 1, 40 do ann.Loot.Add(ann.Loot.Now(ann.Loot.Runs()), many[i], "MAGE") end
    FAKE.inside = nil
end)
Tick(90)
r, run = Row(cat, many[40], "Molten Core")
check(r and run.n == 40, "a 40-player raid with 40 pieces arrives whole")

-- Another guild's officers never get this guild's loot.
FAKE.guild = "Other Guild"
check(ann.Share.Digest() == "0:0", "in another guild there's nothing to share")
FAKE.guild = "The Good Sorts"
Tick(20 * 86400, 600)
check(ann.Share.Digest() == "0:0", "nor anything older than last week")
check(#WHISPERS == 0 and #ERRORS == 0, "no chat and no errors (" .. (ERRORS[1] or "none") .. ")")
