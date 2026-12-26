-- Test raids, for trying the addon alone. Only in a copy installed from source: the CurseForge build
-- leaves this whole file out (.toc and .pkgmeta).
--
-- Three buttons above the window put a made-up raid of 20 or 40 on it. It has its own loot and history,
-- kept in memory only, so nothing clicked in a test raid touches the real totals.
local ADDON, ns = ...

local FIRST = { "Bluey", "Shazza", "Dazza", "Kylie", "Bazza", "Tilly", "Wazza", "Nikki", "Jacko", "Mel" }
local LAST = { "Quokka", "Wombat", "Bilby", "Numbat" }
local CLASSES = { "WARRIOR", "PRIEST", "MAGE", "ROGUE", "HUNTER", "SHAMAN", "DRUID", "WARLOCK", "PALADIN" }

local Dev = {}
ns.Dev = Dev

function Dev.TestRaid(size)
    if not size then
        ns.testPeople, ns.testDB = nil, nil
    else
        local people = {}
        for i = 1, size do
            people[i] = {
                name = FIRST[(i - 1) % #FIRST + 1] .. " " .. LAST[math.floor((i - 1) / #FIRST) + 1],
                class = CLASSES[(i - 1) % #CLASSES + 1],
                group = math.floor((i - 1) / 5) + 1,
                online = i ~= 7,
            }
        end
        local now, day = GetServerTime(), 86400
        local db = { current = { start = now - 4 * day, e = {} }, history = {} }
        local function Fill(week, from, step)
            for i = 1, size do
                for k = 1, (i * step) % 4 do
                    week.e[#week.e + 1] = { w = people[i].name, c = people[i].class, t = from + k * 1800 + i * 60 }
                end
            end
            table.sort(week.e, function(a, b) return a.t < b.t end)
        end
        Fill(db.current, now - day, 3)
        for w = 1, 5 do
            local stop = now - (4 + (w - 1) * 7) * day
            db.history[w] = { start = stop - 7 * day, stop = stop, e = {} }
            Fill(db.history[w], stop - 3 * day, 2 * w + 3)
        end
        ns.testPeople, ns.testDB = people, db
    end
    ns.Group.people = {}
    ns.Group.Scan()
    ns.Fire("LOOT")
end

function Dev.Build(frame)
    local UI = ns.UI
    local x = 0
    local function Add(label, w, size)
        local b = UI.Button(frame, label, w, 0, 0, function() Dev.TestRaid(size) end)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", x, 2)
        x = x + w + 4
    end
    Add("Test raid: 20", 110, 20)
    Add("Test raid: 40", 110, 40)
    Add("Test raid off", 110, nil)
end
