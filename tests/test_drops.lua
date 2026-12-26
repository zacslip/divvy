-- Loot as the game reports it: the unassigned list, the loot window, and the settings.
GSwagDB = nil
local ns = LoadAddon("GSwag", "GSwag")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local L, Loot = ns.L, ns.Loot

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
FAKE.items = { [279032] = "Dragon Axe", [17064] = "Dragon Shield", [278549] = "Dragon Hat", [279033] = "Dragon Bow" }
local function Popup() return GSwagDrops ~= nil and GSwagDrops:IsShown() end
local function Link(id, name, hex) return "|cff" .. (hex or "a335ee") .. "|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
local function Says(who, link)
    FireEvent("CHAT_MSG_LOOT", who and (who .. " receives loot: " .. link .. ".") or ("You receive loot: " .. link .. "."))
end
local function Now() return Loot.Now(Loot.Runs()) end
local function Waiting() return Loot.Unassigned(Now()) end
local function Has(name) return (select(2, Loot.Of(Now(), name))) end

SetRaid({ { name = "Ned Jones", group = 1, class = "SHAMAN" }, { name = "Bluey Heeler", group = 1, class = "WARRIOR" },
    { name = "Bingo Heeler", group = 1, class = "MAGE" }, { name = "Chilli Heeler", group = 1, class = "PRIEST" } })
FireEvent("GROUP_ROSTER_UPDATE")
Tick(1)
Says("Bluey Heeler", Link(279032, "Dragon Axe"))
check(#Loot.Sessions() == 0 and not Popup(), "loot outside a raid is nothing to us")

FAKE.inside = { "Hyjal Summit", 534 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
Says("Bluey Heeler", Link(279032, "Dragon Axe"))
check(Popup() and In(GSwagDrops, "Dragon Axe") and In(GSwagDrops, "Bluey Heeler  " .. L.HAS_NONE), "an epic: the window shows by itself, and says they've had nothing")
check(Has("Bluey Heeler") == 0, "nothing is counted until someone clicks")
Says("Bluey Heeler", Link(4240, "Woolen Bag", "1eff00"))
Says("Bluey Heeler", Link(13040, "Blue Sword", "0070dd"))
Says("Bluey Heeler", Link(20725, "Nexus Crystal"))
FireEvent("CHAT_MSG_LOOT", Secret())
FireEvent("CHAT_MSG_LOOT", "Everyone passed on: " .. Link(279032, "Dragon Axe"))
check(#Waiting() == 1, "greens, blues, crafting materials and other lines don't wait")
Press(GSwagDrops, L.PLUS)
check(Has("Bluey Heeler") == 1 and Loot.Of(Now(), "Bluey Heeler")[1].x.i == 279032 and #Waiting() == 0, "+1 in the window counts it, with the item")
check(not Popup(), "and the empty window goes away")

-- My own loot, both ways the link's colour is written, and closing the window.
Says(nil, "|cnIQ4:|Hitem:279033::::|h[Dragon Bow]|h|r")
check(Waiting()[1].x.r == "Ned Jones", "my own loot is mine, by my full name")
GSwagDrops.CloseButton:Click()
check(not Popup() and #Waiting() == 1, "the X closes the window; the item still waits")
Tick(2)
Says("Bingo", Link(278549, "Dragon Hat"))
check(Popup() and Waiting()[2].x.r == "Bingo Heeler" and Waiting()[2].x.rc == "MAGE", "it's back with the next loot; a first name alone finds the player")

-- It went to someone else.
Press(GSwagDrops, L.SOMEONE, 2)
check(In(GSwagDrops, "Who got Dragon Hat?"), "Someone else asks who got it")
Press(GSwagDrops, "Chilli Heeler")
check(Has("Chilli Heeler") == 1 and Has("Bingo Heeler") == 0 and #Waiting() == 1, "and it counts for the one picked")
Press(GSwagDrops, L.SKIP)
check(#Waiting() == 0 and Has("Ned Jones") == 0, "skipped: gone, nobody's count changes")

-- Where it was dragged is remembered.
Says("Bluey Heeler", Link(17064, "Dragon Shield"))
check(In(GSwagDrops, "Bluey Heeler  has 1"), "the window says when they've already had loot")
GSwagDrops._left, GSwagDrops._top = 222, 444
GSwagDrops._scripts.OnDragStop(GSwagDrops)
check(ns.db.dropWindow.left == 222 and ns.db.dropWindow.top == 444, "its place is saved")

-- The Raid tab has the same list in its strip.
GSwagDrops:Hide()
SlashCmdList.GSWAG("")
local main = GSwagFrame
check(In(main, string.format(L.UNASSIGNED_N, 1)) and In(main, "Dragon Shield"), "the Raid tab has it too")
Says("Bingo Heeler", Link(279034, "Dragon Boots"))
check(not Popup() and In(main, string.format(L.UNASSIGNED_N, 2)), "new loot goes on the tab while it's open, without the window")
Press(main, L.SHOW_ALL)
check(Popup(), "Show all opens the window")
Press(main, L.TAB_HISTORY)
GSwagDrops:Hide()
Says("Chilli Heeler", Link(279028, "Dragon Ring"))
check(Popup() and #Waiting() == 3, "on another tab the window shows")

-- Settings.
Press(main, L.TAB_SETTINGS)
local function Tickbox(key)
    local c = find(function(o) return o._kind == "CheckButton" and o.key == key end)
    c._checked = not c._checked
    c:Click()
end
Tickbox("dropWindow")
check(not Popup(), "turned off: the window goes")
Says("Bluey Heeler", Link(279028, "Dragon Ring"))
check(not ns.db.settings.dropWindow and not Popup() and #Waiting() == 4, "and stays away; the item still waits")
Tickbox("dropWindow")
Tickbox("dropRares")
Says("Bluey Heeler", Link(13040, "Blue Sword", "0070dd"))
check(Popup() and #Waiting() == 5, "on again, with blues")
Press(main, "Alt")
check(ns.db.settings.minusKey == "ALT", "the -1 key can be changed")
Press(main, L.SET_CENTER)
check(ns.db.dropWindow.left == nil, "the windows can be moved back")

-- Another officer in the raid deals with one first.
local w = Waiting()[1]
local now = GetServerTime()
ns.Share.Receive("GSwag1", "S\t7-7\tHyjal Summit\t" .. (now - 60) .. "\t" .. now .. "\t0\t1\tBea Officer", "OFFICER", "Bea Officer")
ns.Share.Receive("GSwag1", "P\t7-7\tNed Jones:6:1;Bluey Heeler:1:1;Bingo Heeler:7:1;Chilli Heeler:5:1", "OFFICER", "Bea Officer")
ns.Share.Receive("GSwag1", "E\t7-7\t7-8:a:" .. w.x.t .. ":" .. now + 5 .. ":" .. w.x.i .. ":" .. w.x.r .. ":1:Bingo Heeler:7:0:Bea Officer", "OFFICER", "Bea Officer")
check(#Waiting() == 4 and Has("Bingo Heeler") == 1 and #Loot.Runs() == 1, "it's done here too, item and all")

-- More than fit, a reload, and hours later.
for i = 1, 4 do Tick(20); Says("Bluey Heeler", Link(279000 + i, "Thing " .. i)) end
check(In(GSwagDrops, string.format(L.DROPS_MORE, 4, 8, 8)), "the window says how many there are")
local ns2 = LoadAddon("GSwag", "GSwag")
FAKE.inside = nil
Tick(20 * 3600, 60)
check(#ns2.Loot.Unassigned(ns2.Loot.Now(ns2.Loot.Runs())) == 8, "what's waiting survives a reload, and the next day")

-- The test raid.
Press(main, L.TAB_RAID)
local n = #ns.db.sessions[1].e
Press(main, "Fake loot")
check(ns.testDB and #Waiting() == 1 and #ns.db.sessions[1].e == n, "Fake loot goes in the test raid only")
Press(main, "Loot window")
check(Popup(), "and the window can be looked at")
Press(main, "Test raid off")
check(not Popup(), "test raid off: the window goes")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
