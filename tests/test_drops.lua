-- Loot waiting to be counted: the loot window, the New Loot tab, and the settings.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local L, Loot, Drops = ns.L, ns.Loot, ns.Drops

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Under(o, root)
    while o do if o == root then return true end o = o._parent end
    return false
end
local function In(root, part)
    return find(function(o) return o._text and Plain(o._text):find(part, 1, true) and o:IsVisible() and Under(o, root) end)
end
local function Press(root, label, n)
    local hits = findAll(function(o) return o._kind == "Button" and Plain(o._text) == label and o:IsVisible() and Under(o, root) end)
    assert(hits[n or 1], "no button " .. label):Click()
end
FAKE.items = { [279032] = "Dragon Axe", [17064] = "Dragon Shield" }
local function Popup() return YNMLootTrackerDrops ~= nil and YNMLootTrackerDrops:IsShown() end
local function Link(id, name, hex) return "|cff" .. (hex or "a335ee") .. "|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
local function Says(who, link)
    FireEvent("CHAT_MSG_LOOT", who and (who .. " receives loot: " .. link .. ".") or ("You receive loot: " .. link .. "."))
end
local function Row(name)
    local runs = Loot.Runs()
    local main, bench = Loot.Rows(runs, Loot.Now(runs), ns.Group.people)
    for _, list in ipairs({ main, bench }) do for _, r in ipairs(list) do if r.name == name then return r end end end
end

SetRaid({ { name = "Ned Jones", group = 1, class = "SHAMAN" }, { name = "Bluey Heeler", group = 1, class = "WARRIOR" },
    { name = "Bingo Heeler", group = 1, class = "MAGE" }, { name = "Chilli Heeler", group = 1, class = "PRIEST" } })
FireEvent("GROUP_ROSTER_UPDATE")
Tick(1)
Says("Bluey Heeler", Link(279032, "Dragon Axe"))
check(#Drops.List() == 0 and not Popup(), "loot outside a raid is nothing to us")

FAKE.inside = { "Hyjal Summit", 534 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
Says("Bluey Heeler", Link(279032, "Dragon Axe"))
check(Popup() and In(YNMLootTrackerDrops, "Dragon Axe") and In(YNMLootTrackerDrops, "Bluey Heeler"), "an epic: the window shows by itself with the item and the player")
check(Row("Bluey Heeler").week == 0, "nothing is counted until someone clicks")
Says("Bluey Heeler", Link(4240, "Woolen Bag", "1eff00"))
Says("Bluey Heeler", Link(13040, "Blue Sword", "0070dd"))
Says("Bluey Heeler", Link(20725, "Nexus Crystal"))
FireEvent("CHAT_MSG_LOOT", Secret())
FireEvent("CHAT_MSG_LOOT", "Everyone passed on: " .. Link(279032, "Dragon Axe"))
check(#Drops.List() == 1, "greens, blues, crafting materials and other lines don't wait")
Press(YNMLootTrackerDrops, L.PLUS)
local r = Row("Bluey Heeler")
check(r.week == 1 and r.item == 279032 and #Drops.List() == 0, "+1 in the window counts it, with the item")
check(not Popup(), "and the empty window goes away")

-- My own loot, both ways the link's colour is written, and closing the window.
Says(nil, "|cnIQ4:|Hitem:279033::::|h[Dragon Bow]|h|r")
check(Drops.List()[1].w == "Ned Jones" and Drops.List()[1].n == "Dragon Bow", "my own loot is mine, by my full name")
YNMLootTrackerDrops.CloseButton:Click()
check(not Popup() and #Drops.List() == 1, "the X closes the window; the item still waits")
Says("Bingo", Link(278549, "Dragon Hat"))
check(Popup() and Drops.List()[2].w == "Bingo Heeler" and Drops.List()[2].c == "MAGE", "it's back with the next loot; a first name alone finds the player")

-- It went to someone else: click the name, pick another.
local who = find(function(o) return o._kind == "Button" and o.text and Plain(o.text._text):find("Bingo Heeler", 1, true) and o:IsVisible() and Under(o, YNMLootTrackerDrops) end)
who:Click()
check(In(YNMLootTrackerDrops, "Who got Dragon Hat?"), "clicking the name asks who got it")
Press(YNMLootTrackerDrops, "Chilli Heeler")
check(Drops.List()[2].w == "Chilli Heeler", "now it's down for someone else")
Press(YNMLootTrackerDrops, L.PLUS, 2)
check(Row("Chilli Heeler").week == 1 and Row("Bingo Heeler").week == 0, "and counts for them")
Press(YNMLootTrackerDrops, L.SKIP)
check(#Drops.List() == 0 and Row("Ned Jones").week == 0, "skipped: gone, nobody's count changes")

-- Where it was dragged is remembered.
Says("Bluey Heeler", Link(17064, "Dragon Shield"))
YNMLootTrackerDrops._left, YNMLootTrackerDrops._top = 222, 444
YNMLootTrackerDrops._scripts.OnDragStop(YNMLootTrackerDrops)
check(ns.db.dropWindow.x == 222 and ns.db.dropWindow.y == 444, "its place is saved")

-- In the addon: the New Loot tab, and the ordinary +1.
SlashCmdList.YNMLOOTTRACKER("")
local main = YNMLootTrackerFrame
Press(main, string.format(L.TAB_DROPS_N, 1))
check(In(main, "Dragon Shield"), "the New Loot tab has it too")
Says("Bingo Heeler", Link(279034, "Dragon Boots"))
check(In(main, "Dragon Boots"), "new loot goes on the tab while it's open")
Press(main, L.PLUS)
check(Row("Bluey Heeler").week == 2 and #Drops.List() == 1, "+1 on the tab counts it")
Press(main, L.TAB_ROSTER)
local plus
for _, fs in ipairs(findAll(function(o) return o._kind == "FontString" and Plain(o._text) == "Bingo Heeler" and o:IsVisible() and Under(o, main) end)) do
    plus = plus or find(function(o) return o._kind == "Button" and o._parent == fs._parent and o._text == L.PLUS end)
end
plus:Click()
check(Row("Bingo Heeler").week == 1 and Row("Bingo Heeler").item == 279034 and #Drops.List() == 0, "+1 beside the name takes the waiting item, not a second piece")
plus:Click()
check(Row("Bingo Heeler").week == 2 and Row("Bingo Heeler").item == nil, "with nothing waiting it's a plain +1")

-- What a player got.
Press(main, L.TAB_LOOT)
local open = find(function(o) return o._kind == "Button" and o._parent and o._parent.open == o and o._parent.item and o._parent.item.name == "Bluey Heeler" and o:IsVisible() end)
open:Click()
check(In(main, string.format(L.PLAYER_TITLE, "Bluey Heeler")) and In(main, "Dragon Axe") and In(main, "Dragon Shield"), "a click on a name lists what they got")

-- Settings.
Press(main, L.TAB_SETTINGS)
local function Tickbox(key)
    local c = find(function(o) return o._kind == "CheckButton" and o.key == key end)
    c._checked = not c._checked
    c:Click()
end
Tickbox("dropWindow")
YNMLootTrackerDrops:Hide()
Says("Bluey Heeler", Link(279028, "Dragon Ring"))
check(not ns.db.settings.dropWindow and not Popup() and #Drops.List() == 1, "turned off: no window, the item still waits on the tab")
Tickbox("dropWindow")
Tickbox("dropRares")
Says("Bluey Heeler", Link(13040, "Blue Sword", "0070dd"))
check(Popup() and #Drops.List() == 2, "on again, with blues")
Press(main, L.SET_CENTER)
check(ns.db.dropWindow.x == nil, "the windows can be moved back")

-- Another officer counted it first; an old copy of someone's loot changes nothing.
local s = Loot.Live()
ns.Fire("ADDED", s, { k = "1-1", i = 279028, w = "Bluey Heeler", t = GetServerTime() - 3600 })
check(#Drops.List() == 2, "last hour's loot isn't this one")
local id = ns.db.sessions[1].id
FAKE.officer = true
ns.Share.Receive("YNMLoot1", "E\t" .. id .. "\t5-5:Bluey Heeler:1:" .. GetServerTime() .. ":Bea Officer:0:279028", "OFFICER", "Bea Officer")
check(#Drops.List() == 1 and Row("Bluey Heeler").item == 279028, "counted by another officer: it's done here too, item and all")

-- More than fit, a reload, and after the raid.
for i = 1, 7 do Says("Bluey Heeler", Link(279000 + i, "Thing " .. i)) end
check(In(YNMLootTrackerDrops, string.format(L.DROPS_MORE, 3)), "the window says how many more there are")
local ns2 = LoadAddon("YNMLootTracker", "YNMLootTracker")
check(#ns2.Drops.List() == 8, "what's waiting survives a reload")
FAKE.inside = nil
Tick(5 * 3600, 60)
check(#ns2.Drops.List() == 0, "and is gone hours after the raid")

-- The test raid.
Press(main, "Fake loot")
check(ns.testDB and #Drops.List() == 1 and #ns.db.drops == 0, "Fake loot goes in the test raid only")
Press(main, "Test raid off")
check(not Popup(), "test raid off: the window goes")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
