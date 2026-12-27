-- The second review's cases: names that load late and clash, no-shows as I zone in, menus over more than one window,
-- and an earlier week's raid on the Raid tab.
DivvyDB = nil
local ns = LoadAddon("Divvy", "Divvy")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
local L, Loot, UI, Group = ns.L, ns.Loot, ns.UI, ns.Group

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Under(o, root) while o do if o == root then return true end o = o._parent end return false end
local function Has(part, root)
    return find(function(o) return o._text and Plain(o._text):find(part, 1, true) and o:IsVisible() and (not root or Under(o, root)) end)
end
local function Press(label, root, n)
    local hits = findAll(function(o) return o._kind == "Button" and Plain(o._text) == label and o:IsVisible() and (not root or Under(o, root)) end)
    assert(hits[n or 1], "no button " .. label):Click()
end
local function Raid(rows) SetRaid(rows); FireEvent("GROUP_ROSTER_UPDATE"); Tick(1) end
local function Enter(name, id) FAKE.inside = { name, id }; FireEvent("PLAYER_ENTERING_WORLD"); Tick(3) end
local function Now() return Loot.Now(Loot.Runs()) end
local function Count(name) return (select(2, Loot.Of(Now(), name))) end
local function P(name, class, more)
    local r = { name = name, group = 1, class = class or "MAGE" }
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end
local function Says(who, id) FireEvent("CHAT_MSG_LOOT", who .. " receives loot: |cffa335ee|Hitem:" .. id .. "::::|h[Thing]|h|r.") end
FAKE.items = { [279032] = "Dragon Axe", [17064] = "Dragon Shield", [18422] = "Dragon Head", [18600] = "Dragon Recipe" }
local US = { P("Ned Jones", "SHAMAN"), P("Bluey Heeler", "WARRIOR"), P("Bingo Heeler"), P("Chilli Heeler", "PRIEST") }

local function Card() return find(function(o) return o.skip and o:IsVisible() and Under(o, DivvyDrops) end) end
local function Fresh() wipe(ns.db.sessions); FAKE.inside, FAKE.firstOnly = nil, nil; UI.CloseMenus() end
SlashCmdList.DIVVY("")

-- The lockout reply comes just as I zone in, before the raid has been read from inside.
Raid({ US[1], US[2], P("Off Line", "MAGE", { online = false }), P("In Town", "MAGE", { zone = "Orgrimmar" }) })
FAKE.inside = { "Hyjal Summit", 534 }
FireEvent("UPDATE_INSTANCE_INFO")
Tick(5)
FireEvent("PLAYER_ENTERING_WORLD"); Tick(3)
local s = Loot.Live()
check(s and s.p["Bluey Heeler"] and not s.p["Off Line"] and not s.p["In Town"], "no-shows aren't saved, however early the lockout comes")

-- Loads late, leaves, comes back and loads late again.
Fresh()
Raid({ US[1], P("Stray Pugsley", "ROGUE") }); Enter("Hyjal Summit", 534)
FAKE.firstOnly = true; FireEvent("GROUP_ROSTER_UPDATE"); Tick(1)
FAKE.firstOnly = nil; Tick(5)
Raid({ US[1] }); Tick(120, 1)
FAKE.firstOnly = true
Raid({ US[1], P("Stray Pugsley", "ROGUE") })
check(Loot.Live().p["Stray"] == nil, "back again with only a first name: the wait starts afresh")
FAKE.firstOnly = nil; Tick(5)

-- A stranger with a guildie's first name and class.
Fresh()
Raid({ US[1] }); Enter("Hyjal Summit", 534)
FAKE.firstOnly = true
Raid({ US[1], P("Bluey Smith", "WARRIOR") })
check(not find(function(o) return o.person and o.person.name == "Bluey Heeler" and o:IsVisible() end), "not shown as the guildie while the surname loads")
Loot.Add(Now(), Group.people[2].name, "WARRIOR")
FAKE.firstOnly = nil; Tick(5)
check(Count("Bluey Smith") == 1 and Count("Bluey Heeler") == 0, "and their loot is theirs, not the guildie's")

-- Two raiders share a first name, and both load late.
Fresh()
Raid({ US[1] }); Enter("Hyjal Summit", 534)
FAKE.firstOnly = true
Raid({ US[1], P("Stray Aa", "ROGUE"), P("Stray Bb", "PRIEST") })
Loot.Add(Now(), "Stray", "ROGUE")
Says("Stray", 279032)
check(Card() and not Card().plus._enabled, "a loot line with their shared first name: +1 is off")
FAKE.firstOnly = nil; Tick(5)
check(Count("Stray Aa") == 1 and Count("Stray") == 0 and Count("Stray Bb") == 0, "a +1 moves to the one of that class")

-- Outside, loot still being given out, and a name loads late there.
Fresh()
Raid({ US[1], US[2], US[3], P("Stray Pugsley", "ROGUE") }); Enter("Hyjal Summit", 534)
FAKE.inside = nil; FAKE.firstOnly = true
FireEvent("GROUP_ROSTER_UPDATE"); Tick(1)
check(Now() and Now().live, "names loading outside: still my raid")
Loot.Add(Now(), "Stray", "ROGUE")
FAKE.firstOnly = nil; Tick(5)
check(Count("Stray Pugsley") == 1 and Count("Stray") == 0, "a +1 outside moves to the full name too")

-- The +1 menu is open when the group becomes a new raid.
Loot.Got(Loot.Live(), "Bluey Heeler", "WARRIOR", 279032); DivvyDrops:Hide()
find(function(o) return o.plus and o.person and o.person.name == "Bluey Heeler" and o:IsVisible() end).plus:Click()
check(Has(L.JUST_PLUS), "the +1 menu is open")
Raid({ US[1], P("New Aa"), P("New Bb"), P("New Cc") })
check(not Has(L.JUST_PLUS), "a new group: it closes")
Loot.Add(nil, "Bluey Heeler", "WARRIOR")
Raid(US)

-- The item goes in the bin while its picker is open.
ns.DropsUI.Open(Now())
Press(L.SOMEONE, DivvyDrops)
Loot.Got(Loot.Live(), "Bingo Heeler", "MAGE", 17064)
check(Has("Who got Dragon Axe?"), "other loot leaves the picker open")
Card().skip:Click()
check(not Has("Who got Dragon Axe?") and #Now().bin == 1, "its item binned: the picker closes")

-- More than one window.
SlashCmdList.DIVVY("widget")
Press(L.SOMEONE, DivvyDrops)
SlashCmdList.DIVVY("widget")
check(Has("Who got Dragon Shield?"), "closing the small window leaves the loot window's picker")
DivvyFrame:Hide()
check(Has("Who got Dragon Shield?"), "closing the main one too")
UI.CloseMenus(); DivvyFrame:Show()
Press(string.format(L.BIN, 1), DivvyFrame)
Press(string.format(L.BIN_SHORT, 1), DivvyDrops)
check(Has(L.RESTORE), "one bin open, another's button opens that one")
Press(string.format(L.BIN_SHORT, 1), DivvyDrops)
check(not Has(L.RESTORE), "and the same button closes it")

-- An earlier week's raid, and more of them than fit in the list.
local old = GetServerTime() - 10 * 86400
for i = 1, 14 do
    table.insert(ns.db.sessions, i, { id = "old" .. i, r = "Barrow Deeps", li = i, at = old - i * 9000, lt = old - i * 9000 + 60, b = true,
        p = { ["Bluey Heeler"] = "WARRIOR" }, sg = {}, e = { { k = "k" .. i, a = "u", i = 279032, r = "Bluey Heeler", rc = "WARRIOR", t = old - i * 9000 } } })
end
SlashCmdList.DIVVY("widget")
ns.DropsUI.Open((Loot.FindAny("old1")))
DivvyMini.loot:Click()
check(DivvyDrops:IsShown() and Has("Dragon Shield", DivvyDrops), "Loot on the small window: from an old raid's loot to this one's")
DivvyMini.loot:Click()
check(not DivvyDrops:IsShown(), "and then closes it")
SlashCmdList.DIVVY("widget")
local drop = find(function(o) return o._kind == "Button" and o:IsVisible() and o._w == 236 end)
drop:Click()
local list = find(function(o) return o.rows and o.count and o:IsVisible() and #o.rows == 12 end)
check(list and Has("scroll for more", list), "over 12 raids: the list says there's more")
for _ = 1, 20 do list._scripts.OnMouseWheel(list, -1) end
local last = list.rows[12]
check(last.id == Loot.IdOf(Loot.Older()[14]), "and scrolls to the oldest")
last:Click()
check(Has("an earlier week"), "an old raid says it's from an earlier week")
local week = find(function(o) return o.key == "total" and o.tip and o:IsVisible() end)
check(week.tip:find(L.THAT) and not week.tip:find(L.THIS), "and its tips say that week, not this week")
local run = Loot.Older()[14]
Loot.Add(run, "Bluey Heeler", "WARRIOR")
local e = run.s[1].e
check(e[#e].t == run.s[1].lt, "a +1 without an item there is dated in its own week")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
