-- Test data, for trying the addon alone. Only in a copy installed from source: the CurseForge build leaves this
-- whole file out (.toc and .pkgmeta).
--
-- Test data, a button under the window, on and off: a made-up week as it would really be. Barrow Deeps with 10,
-- Onyxia's Lair with 40, and Hyjal Summit with 20 going on now, in its second session with a changed line-up; and
-- five weeks before it. Fake loot, beside it and under the small window: someone in that raid loots an epic.
-- It has its own data, kept in memory only, so nothing clicked in it touches the real lists.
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

local ROLES = { PRIEST = "HEALER", PALADIN = "HEALER", SHAMAN = "HEALER" }
local function Role(i, class) return class == "WARRIOR" and i < 19 and "TANK" or ROLES[class] or "DAMAGER" end

-- A session with people from..to and n pieces of loot over them, some getting two.
local function Make(raid, li, at, lt, from, to, n, seed)
    local s = { id = ns.Loot.NewId(), r = raid, li = li, at = at, lt = lt, b = true, p = {}, sg = {}, rl = {}, e = {} }
    for i = from, to do
        local name, class = Person(i)
        s.p[name], s.sg[name], s.rl[name] = class, math.floor((i - from) / 5) + 1, Role(i, class)
    end
    for k = 1, n do
        local name, class = Person(from + (k * k * 3 + seed * 7) % (to - from + 1))
        local x = { k = ns.Loot.NewId(), a = "a", w = name, c = class, r = name, rc = class, i = ITEMS[(k + seed) % #ITEMS + 1],
            t = at + math.floor((lt - at) * k / (n + 1)), o = (k + seed) % 8 == 0 or nil }
        s.e[k] = x
    end
    return s
end

function Dev.TestData(on)
    if not on then
        ns.testPeople, ns.testDB, ns.testGuild = nil, nil, nil
    else
        local people, guild = {}, {}
        for i = 1, 50 do guild[(Person(i))] = i % 6 ~= 0 end        -- every sixth is from outside the guild
        for i = 1, 20 do
            local name, class = Person(i)
            people[i] = { name = name, class = class, group = math.floor((i - 1) / 5) + 1, online = i ~= 7,
                role = Role(i, class) }
        end
        local now, hour, week = GetServerTime(), 3600, 7 * 86400
        -- Earlier this week, however soon after the reset it is now.
        local open = math.min(now - ns.Loot.WeekStart(ns.Loot.Week()), 3 * 86400)
        local function Ago(part) return now - math.floor(open * part) end
        local list = {}
        for w = 5, 1, -1 do
            local at = now - w * week
            list[#list + 1] = Make("Barrow Deeps", 300 + w, at - 9 * hour, at - 7 * hour, 1 + w, 10 + w, 6, w)
            list[#list + 1] = Make("Onyxia's Lair", 200 + w, at - 6 * hour, at - 5 * hour, 1, 40, 5, w)
            list[#list + 1] = Make("Hyjal Summit", 100 + w, at - 3 * hour, at, 1, 20 + w % 2, 20, w)
        end
        list[#list + 1] = Make("Barrow Deeps", 300, Ago(0.95), Ago(0.9), 1, 10, 6, 6)
        list[#list + 1] = Make("Onyxia's Lair", 200, Ago(0.85), Ago(0.8), 1, 40, 5, 6)
        list[#list + 1] = Make("Hyjal Summit", 100, Ago(0.7), Ago(0.6), 4, 23, 10, 7)
        list[#list + 1] = Make("Hyjal Summit", 100, now - math.min(2 * hour, math.floor(open * 0.3)), now, 1, 20, 7, 8)
        ns.testPeople, ns.testDB, ns.testGuild = people, { sessions = list }, guild
    end
    ns.Group.people = {}
    ns.Fire("RAID")
    ns.Group.Scan()
    ns.Fire("LOOT")
end

-- Someone in the made-up raid loots an epic, just as if the game had said so: the loot window, the purple, all of it.
function Dev.FakeLoot()
    if not ns.testDB then return end
    local s = ns.testDB.sessions[#ns.testDB.sessions]
    local here = {}
    for _, p in ipairs(ns.testPeople) do if p.online then here[#here + 1] = p end end
    local p = here[math.random(#here)]
    s.lt = GetServerTime()                            -- it's still going, however long ago it was made
    ns.Loot.Got(s, p.name, p.class, ITEMS[math.random(#ITEMS)])
end

-- The buttons under a window: Test data (the main window's only), and Fake loot while it's on.
local fakes = {}
local function Under(frame, label, x, fn)
    local b = ns.UI.Button(frame, label, 110, 0, 0, fn)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", x, -2)
    return b
end
local function Update() for _, b in ipairs(fakes) do b:SetShown(ns.testDB ~= nil) end end
function Dev.BuildFake(frame, x)
    fakes[#fakes + 1] = Under(frame, "Fake loot", x, Dev.FakeLoot)
    Update()
end
function Dev.Build(frame)
    local b
    b = Under(frame, "Test data", 0, function()
        Dev.TestData(ns.testDB == nil)
        ns.UI.Mark(b, ns.testDB ~= nil)
        Update()
    end)
    Dev.BuildFake(frame, 114)
end
