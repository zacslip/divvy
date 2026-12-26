-- Test raids, for trying the addon alone. Only in a copy installed from source: the CurseForge build
-- leaves this whole file out (.toc and .pkgmeta).
--
-- "Fake loot" gives someone in the test raid an epic, as if the game had said so.
-- "Loot window" shows the small window, which otherwise stays away while the Raid tab is open.
-- The other buttons under the window put a made-up raid of 20 or 40 on it, in its second session of the week
-- with a changed line-up, three raids other officers ran this week, and past weeks. It has its own data, kept in memory
-- only, so nothing clicked in a test raid touches the real counts.
local ADDON, ns = ...

local FIRST = { "Bluey", "Shazza", "Dazza", "Kylie", "Bazza", "Tilly", "Wazza", "Nikki", "Jacko", "Mel" }
local LAST = { "Quokka", "Wombat", "Bilby", "Numbat", "Dingo" }
local CLASSES = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "HUNTER", "SHAMAN", "DRUID", "WARLOCK", "PALADIN" }

-- Epics that really dropped in Forever raids.
local ITEMS = { 279032, 279033, 278549, 17064, 278611, 278658, 279034, 278513, 279041, 279028 }

local Dev = {}
ns.Dev = Dev

local function Person(i)
    return FIRST[(i - 1) % #FIRST + 1] .. " " .. LAST[math.floor((i - 1) / #FIRST) + 1], CLASSES[(i - 1) % #CLASSES + 1]
end

-- A session with people from..to, and a few pieces of loot spread over them (more with a bigger step).
local function Make(raid, li, at, lt, from, to, step, officer)
    local s = { id = ns.Loot.NewId(), mine = not officer, me = officer or ns.Names.Me() or "Me", r = raid, li = li, at = at, lt = lt,
        b = true, p = {}, sg = {}, e = {} }
    for i = from, to do
        local name, class = Person(i)
        s.p[name], s.sg[name] = class, math.floor((i - from) / 5) + 1
        if (i * step) % 5 < 2 then
            local t = at + math.floor((lt - at) * (i - from + 1) / (to - from + 2))
            s.e[#s.e + 1] = { k = ns.Loot.NewId(), a = "a", w = name, c = class, r = name, rc = class, i = ITEMS[(i + step) % #ITEMS + 1],
                t = t, m = t, by = s.me, o = i % 9 == 0 or nil }
        end
    end
    return s
end

function Dev.TestRaid(size)
    if not size then
        ns.testPeople, ns.testDB = nil, nil
    else
        local people = {}
        for i = 1, size do
            local name, class = Person(i)
            people[i] = { name = name, class = class, group = math.floor((i - 1) / 5) + 1, online = i ~= 7 }
        end
        local now, hour, week = GetServerTime(), 3600, 7 * 86400
        -- Earlier this week, however soon after the reset it is now.
        local open = math.min(now - ns.Loot.WeekStart(ns.Loot.Week()), 3 * 86400)
        local function Ago(part) return now - math.floor(open * part) end
        local list = {}
        for w = 5, 1, -1 do
            list[#list + 1] = Make("Hyjal Summit", 100 + w, now - w * week - 3 * hour, now - w * week, 1, size, w + 1)
            if w % 2 == 1 then
                list[#list + 1] = Make("Onyxia's Lair", 200 + w, now - w * week - 6 * hour, now - w * week - 5 * hour, 1, size, w + 2, "Bea Officer")
            end
        end
        list[#list + 1] = Make("Barrow Deeps", 300, Ago(0.95), Ago(0.9), 1, 10, 3, "Bea Officer")
        list[#list + 1] = Make("Barrow Deeps", 301, Ago(0.9), Ago(0.86), 11, 20, 4, "Cat Leader")
        list[#list + 1] = Make("Onyxia's Lair", 200, Ago(0.85), Ago(0.8), 3, size, 2, "Cat Leader")
        list[#list + 1] = Make("Hyjal Summit", 100, Ago(0.7), Ago(0.6), 4, size + 3, 3)
        list[#list + 1] = Make("Hyjal Summit", 100, now - math.min(2 * hour, math.floor(open * 0.3)), now, 1, size, 4)
        ns.testPeople, ns.testDB = people, { sessions = list }
    end
    ns.Group.people = {}
    ns.Fire("RAID")
    ns.Group.Scan()
    ns.Fire("LOOT")
end

function Dev.FakeLoot()
    if not ns.testDB then Dev.TestRaid(20) end
    local s = ns.Loot.Live()
    if not s then return end
    local p = ns.testPeople[math.random(#ns.testPeople)]
    ns.Loot.Got(s, p.name, p.class, ITEMS[math.random(#ITEMS)])
end

function Dev.Build(frame)
    local UI = ns.UI
    local x = 0
    local function Add(label, w, onClick)
        local b = UI.Button(frame, label, w, 0, 0, onClick)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", x, -2)
        x = x + w + 4
    end
    Add("Test raid: 20", 110, function() Dev.TestRaid(20) end)
    Add("Test raid: 40", 110, function() Dev.TestRaid(40) end)
    Add("Fake loot", 110, Dev.FakeLoot)
    Add("Loot window", 110, function()
        if ns.testDB then ns.DropsUI.Open(ns.Loot.Now(ns.Loot.Runs())) end
    end)
    Add("Test raid off", 110, function() Dev.TestRaid(nil) end)
end
