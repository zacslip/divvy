-- The awkward cases: a mistaken X, a new raid group after a raid, loot left over at the reset, names that load late,
-- no-shows, items that load late, and a window first opened in a fight.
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

---------------------------------------------------------------------------------------------------
-- First opened in a fight: no keys taken until it's over.
do
    local real = CreateFrame
    local keys
    CreateFrame = function(kind, name, ...)
        local f = real(kind, name, ...)
        if name == "DivvyFrame" then f.EnableKeyboard = function(_, on) keys = on end end
        return f
    end
    FAKE.combat = true
    SlashCmdList.DIVVY("")
    check(DivvyFrame:IsShown() and keys == false, "first opened in a fight: the window takes no keys")
    FAKE.combat = false
    FireEvent("PLAYER_REGEN_ENABLED")
    check(keys == true and DivvyFrame._propagate == true, "after it, it does, and passes them on")
    CreateFrame = real
end

---------------------------------------------------------------------------------------------------
-- Quest items and recipes count like gear.
Raid(US)
Enter("Hyjal Summit", 534)
do
    local real = C_Item.GetItemInfoInstant
    C_Item.GetItemInfoInstant = function(id)
        if id == 18422 then return id, "Quest", "Quest", "", 1, 12, 0 end
        if id == 18600 then return id, "Recipe", "Book", "", 1, 9, 0 end
        return real(id)
    end
    Says("Bluey Heeler", 18422); Tick(1); Says("Bingo Heeler", 18600); Tick(1)
    check(#Loot.Unassigned(Now()) == 2, "an epic quest item and a recipe can be given out")
    C_Item.GetItemInfoInstant = real
end

-- The recycle bin.
Press(L.SKIP, DivvyDrops, 1)
check(#Loot.Unassigned(Now()) == 1 and #Now().bin == 1 and Has(string.format(L.BIN, 1), DivvyFrame), "X: into this raid's recycle bin")
Press(string.format(L.BIN_SHORT, 1), DivvyDrops)
check(Has(L.BIN_TITLE) and Has("Dragon Head") and Has("Bluey Heeler, Hyjal Summit"), "the loot window's button shows what's in it")
Press(L.RESTORE)
check(#Loot.Unassigned(Now()) == 2 and #Now().bin == 0 and not Has(L.BIN_TITLE), "brought back: unassigned again, and the empty bin closes")
check(Loot.Unassigned(Now())[1].x.r == "Bluey Heeler", "still with who received it")
Press(L.SKIP, DivvyDrops, 1); Press(L.SKIP, DivvyDrops, 1)
check(not DivvyDrops:IsShown() and #Now().bin == 2, "both left out: the loot window goes")
Press(string.format(L.BIN, 2), DivvyFrame)
Press(L.RESTORE, nil, 1)
check(#Now().bin == 1 and Has(L.BIN_TITLE) and #Loot.Unassigned(Now()) == 1, "the Raid tab's button does the same, one after another")
Press(L.RESTORE, nil, 1)
for _, it in ipairs(Loot.Unassigned(Now())) do Loot.Give(it, "Bluey Heeler", "WARRIOR") end
check(Count("Bluey Heeler") == 2, "and they count once given out")
Loot.Add(Now(), "Bingo Heeler", "MAGE")
Loot.TakeOff(Loot.Of(Now(), "Bingo Heeler")[1])
check(#Now().bin == 0, "a +1 without an item leaves nothing in the bin")

-- A picker left open doesn't come back with the next loot.
Says("Bluey Heeler", 279032)
Press(L.SOMEONE, DivvyDrops)
check(Has("Who got Dragon Axe?"), "someone else: who?")
DivvyDrops.CloseButton:Click()
Tick(1); Says("Bluey Heeler", 17064)
check(DivvyDrops:IsShown() and not Has("Who got Dragon Axe?"), "the loot window closed, its picker is gone for good")

-- Other settings leave a loot window opened by hand alone.
ns.db.settings.dropWindow = false; ns.Fire("SETTINGS")
check(not DivvyDrops:IsShown(), "turned off: it closes")
ns.DropsUI.Open(Now())
ns.db.settings.minusKey = "ALT"; ns.Fire("SETTINGS")
check(DivvyDrops:IsShown(), "opened by hand, another setting doesn't close it")
ns.db.settings.dropWindow, ns.db.settings.minusKey = true, "SHIFT"; ns.Fire("SETTINGS")
DivvyDrops:Hide()

---------------------------------------------------------------------------------------------------
-- The raid is over and another group forms: +1 waits for the next raid.
FAKE.inside = nil
Tick(600, 30)
check(Now().live, "just outside with the same people: still that raid, to finish giving loot out")
Raid({ P("Ned Jones", "SHAMAN"), P("New Aa"), P("New Bb"), P("New Cc"), P("Bluey Heeler", "WARRIOR") })
local _, run = ns.RaidUI.Live()
check(Loot.Live() == nil and run == nil, "a mostly new group is a new raid, not the last one")
Raid(US)
check(Loot.Live() ~= nil, "the old group back: that raid again")
ns.db.sessions[1].me = "Other Character"
check(Loot.Live() == nil, "another character's raid isn't mine")
ns.db.sessions[1].me = "Ned Jones"

---------------------------------------------------------------------------------------------------
-- Loot left over when the week turns over.
check(#Loot.Unassigned(Now()) == 2, "two pieces left over")
Raid(nil)
Tick(8 * 86400, 600)
UI.Refresh()
local older, n = Loot.Older()
check(#older == 1 and n == 2 and Has(string.format(L.OLDER, 2)), "after the reset the Raid tab says there's older loot to give out")
find(function(o) return o._kind == "Button" and o:IsVisible() and o._w == 236 end):Click()
local line = find(function(o) return o._kind == "Button" and o.sub and o.on and o.name and o:IsVisible() and Has(string.format(L.TO_GIVE, 2), o) end)
check(line and Plain(line.name._text) == "Hyjal Summit", "and the raid is in the list")
line:Click()
check(Has(string.format(L.UNASSIGNED_N, 2)), "picked: its loot is there")
Press(L.PLUS, find(function(o) return o.skip and o:IsVisible() end))
check(select(2, Loot.Older()) == 1 and Loot.Player("Bluey Heeler")[1].n == 3, "+1 counts it in that week")
Press(L.SHOW_ALL)
check(DivvyDrops:IsShown() and Has("Dragon", DivvyDrops), "the loot window shows it too")
Press(L.SKIP, DivvyDrops)
check(#Loot.Older() == 0 and Has("Hyjal Summit", DivvyFrame), "the last one binned: that raid stays up")
Press(L.TAB_HISTORY)
check(not Has(string.format(L.BIN, 1)), "this week's bins are empty")
find(function(o) return o.wk and o.on and o:IsVisible() end):Click()
Press(string.format(L.BIN, 1))
Press(L.RESTORE)
check(select(2, Loot.Older()) == 1 and DivvyDrops:IsShown(), "History has that week's bin: brought back, the loot window opens with it")
DivvyDrops:Hide()

---------------------------------------------------------------------------------------------------
-- Names.
wipe(ns.db.sessions)
Raid({ P("Ned Jones", "SHAMAN"), P("Stray Pugsley", "ROGUE"), P("Bluey Smith") })
FAKE.firstOnly = true
Enter("Barrow Deeps", 600)
local s = Loot.Live()
check(s and s.p["Stray"] == nil and s.p["Bluey"] == nil, "a name still loading isn't saved yet")
check(s.p["Bluey Heeler"] == nil, "nor taken for a guildie of another class")
Loot.Add(Now(), "Stray", "ROGUE")
FAKE.firstOnly = nil
Tick(4)
check(s.p["Stray Pugsley"] == "ROGUE" and Count("Stray Pugsley") == 1 and Count("Stray") == 0, "loaded: a +1 from before moves to the full name")
FAKE.firstOnly = true
Raid({ P("Ned Jones", "SHAMAN"), P("Slow Loader", "ROGUE") })
Tick(100, 1)
check(s.p["Slow"] == "ROGUE", "a name that never loads is saved as it is in the end")
FAKE.firstOnly = nil
Tick(61, 1)
check(s.p["Slow"] == nil and s.p["Slow Loader"] == "ROGUE", "and becomes the full one if it does: one player, not two")

-- A first name two raiders share.
Raid({ P("Ned Jones", "SHAMAN"), P("Bluey Heeler", "WARRIOR"), P("Bluey Barker") })
Says("Bluey", 279032)
local card = find(function(o) return o.skip and o:IsVisible() and Under(o, DivvyDrops) end)
check(card and not card.plus._enabled and card.else_._enabled, "two Blueys and only a first name: +1 is off, Someone else picks")
Press(L.SOMEONE, DivvyDrops); Press("Bluey Barker")
check(Count("Bluey Barker") == 1 and Count("Bluey") == 0, "and it counts for the right one")

-- The game hides roles while names can still be read.
do
    local real = UnitGroupRolesAssigned
    UnitGroupRolesAssigned = function() return Secret() end
    Raid({ P("Ned Jones", "SHAMAN"), P("Bluey Heeler", "WARRIOR"), P("Late Comer") })
    check(#Group.people == 3 and #ERRORS == 0, "hidden roles don't stop the raid being read")
    UnitGroupRolesAssigned = real
end

---------------------------------------------------------------------------------------------------
-- No-shows.
wipe(ns.db.sessions)
local rows = { P("Ned Jones", "SHAMAN"), P("Bluey Heeler", "WARRIOR"), P("Off Line", "MAGE", { online = false }), P("In Town", "MAGE", { zone = "Orgrimmar" }) }
Raid(rows)
Enter("Onyxia's Lair", 249)
s = Loot.Live()
check(s.p["Bluey Heeler"] and not s.p["Off Line"] and not s.p["In Town"], "offline or still in town: not in the raid")
rows[4].zone = nil
Tick(61)
check(s.p["In Town"] and not s.p["Off Line"], "saved once they come in")
rows[2].online = false
FireEvent("GROUP_ROSTER_UPDATE"); Tick(1)
check(s.p["Bluey Heeler"], "going offline later doesn't take anyone out")

-- More than 60 people in one raid's week.
do
    for i = 1, 65 do s.p[string.format("Person %s%s", string.char(65 + math.floor(i / 26)), string.char(97 + i % 26))] = "MAGE" end
    Loot.Got(s, "Bluey Heeler", "WARRIOR", 279032)
    Press(L.SOMEONE, DivvyDrops)
    local seen = {}
    local function Look() for _, b in ipairs(UI.picker.b) do if b:IsShown() then seen[b.person.name] = true end end end
    Look()
    local before = 0
    for _ in pairs(seen) do before = before + 1 end
    for _ = 1, 5 do UI.picker._scripts.OnMouseWheel(UI.picker, -1); Look() end
    local all = 0
    for _ in pairs(seen) do all = all + 1 end
    check(before == 60 and all == #UI.picker.list and all > 65 and Has("scroll for more", UI.picker), "over 60 to pick from: the list scrolls to all of them")
    UI.CloseMenus()
end

-- A class the game wouldn't say in the latest raid.
table.insert(ns.db.sessions, { id = "old", r = "Hyjal Summit", at = GetServerTime() - 9e5, lt = GetServerTime() - 9e5, b = true, p = { ["Off Line"] = "MAGE" }, sg = {}, e = {} })
s.p["Off Line"] = ""
check(select(2, Loot.Player("Off Line")) == "MAGE", "a player's class comes from a raid that knew it")

---------------------------------------------------------------------------------------------------
-- Items that load late.
do
    local asks, draws = 0, 0
    C_Item.RequestLoadItemDataByID = function() asks = asks + 1 end
    ns.Listen("ITEMS", function() draws = draws + 1 end)
    if not (DivvyMini and DivvyMini:IsShown()) then SlashCmdList.DIVVY("widget") end
    Loot.Got(s, "Ned Jones", "SHAMAN", 555001)
    local me = find(function(o) return o.waits and o.waits:find("555001") and Under(o, DivvyMini) end)
    check(asks == 1 and me, "an item the game hasn't loaded is asked for once")
    for i = 1, 50 do FireEvent("ITEM_DATA_LOAD_RESULT", 1000 + i, true) end
    Tick(1)
    check(draws == 0, "other addons' items don't redraw anything")
    FireEvent("ITEM_DATA_LOAD_RESULT", 555001, false); Tick(1)
    check(draws == 0 and asks == 1, "one that fails doesn't go round and round")
    Tick(61); UI.Refresh()
    check(asks == 2, "it's asked for again a minute later")
    FAKE.items[555001] = "Dragon Cloak"
    FireEvent("ITEM_DATA_LOAD_RESULT", 555001, true); Tick(1)
    check(draws == 1 and me.waits:find("Dragon Cloak"), "loaded: one redraw, the small window's tip too")
end
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
