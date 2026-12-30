-- The window, clicked through as a raid leader would.
DivvyDB = nil
local ns = LoadAddon("Divvy", "Divvy")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local L, Loot, UI = ns.L, ns.Loot, ns.UI

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Seen(text) return find(function(o) return o._text and Plain(o._text) == text and o:IsVisible() end) end
local function Has(part) return find(function(o) return o._text and Plain(o._text):find(part, 1, true) and o:IsVisible() end) end
local function Button(label, n)
    return findAll(function(o) return o._kind == "Button" and Plain(o._text) == label and o:IsVisible() end)[n or 1]
end
local function Click(label, n) assert(Button(label, n), "no button " .. label .. " " .. (n or 1)):Click() end
-- Someone's row on the Raid tab.
local function Row(name) return find(function(o) return o.plus and o.person and o.person.name == name and o:IsVisible() end) end
local function Count(name, run) return (select(2, Loot.Of(run or Loot.Now(Loot.Runs()), name))) end
local function Group(rows) SetRaid(rows); FireEvent("GROUP_ROSTER_UPDATE"); Tick(1) end
local function Enter(name, id) FAKE.inside = { name, id }; FireEvent("PLAYER_ENTERING_WORLD"); Tick(3) end
local function Hold(key) FAKE.held = key; FireEvent("MODIFIER_STATE_CHANGED", "LSHIFT", key and 1 or 0) end
local function Drop(name, item) Loot.Got(Loot.Live(), name, "MAGE", item) end
FAKE.items = { [279032] = "Dragon Axe", [17064] = "Dragon Shield", [278549] = "Dragon Hat" }

SlashCmdList.DIVVY("")
check(DivvyFrame:IsShown() and Seen(L.NOT_IN_RAID) and Seen(L.NO_RAID), "opens, and says you're not in a raid")
check(find(function(o) return o._texture == "Interface\\AddOns\\Divvy\\Media\\title" and o:IsVisible() end), "the title bar")
check(Button(L.TAB_RAID) and Button(L.TAB_HISTORY) and not Has("Loot Tracker") and not Has("New Loot"), "two tabs and Settings, nothing else")
Click(L.TAB_HISTORY)
check(Seen(L.WEEK_EMPTY), "the empty History says why")
Click(L.TAB_RAID)

local rows = {}
for i = 1, 20 do rows[i] = { name = "Raider S" .. string.char(96 + i), group = math.floor((i - 1) / 5) + 1, class = "MAGE" } end
rows[1] = { name = "Bluey Heeler", group = 1, class = "WARRIOR" }
Group(rows)
check(Seen("Group 4") and not Seen("Group 5") and Seen(L.MY_GROUP), "a 20-player raid: four groups")
check(#findAll(function(o) return o._text == L.PLUS and o:IsVisible() end) == 20, "a +1 beside all 20")
check(not Row("Bluey Heeler").plus._enabled, "in town +1 is off: there's no raid to count it for")
local small = DivvyFrame._h

Enter("Hyjal Summit", 534)
check(Seen("Hyjal Summit") and Seen(string.format(L.NOW_SESSION, 1)) and #findAll(function(o) return Plain(o._text) == L.NO_LOOT_YET and o:IsVisible() end) == 20,
    "inside: the raid I'm in, and nobody has loot yet")
Row("Bluey Heeler").plus:Click()
check(Count("Bluey Heeler") == 1 and not Seen(L.JUST_PLUS), "with nothing unassigned, +1 counts straight away")
check(Plain(Row("Bluey Heeler").n._text) == "1" and Plain(Row("Raider Sc").n._text) == "0", "and the number beside the name goes up")
Row("Raider Sb").plus:Click()

-- +1 with loot unassigned asks which item.
Drop("Raider Sc", 279032)
Tick(20)
Drop("Bluey Heeler", 17064)
check(DivvyFrame._h > small and Seen(string.format(L.UNASSIGNED_N, 2)), "unassigned loot shows along the bottom")
Row("Bluey Heeler").plus:Click()
check(Row("Bluey Heeler").due:IsShown() and Row("Bluey Heeler").waits ~= nil, "who looted something not assigned yet is lit up")
check(not Row("Raider Sd").due:IsShown(), "nobody else is")
check(Seen("What did Bluey Heeler get?") and #findAll(function(o) return o._text == L.GIVE and o:IsVisible() end) == 2, "+1 asks what they got")
Click(L.GIVE, 1)
check(Count("Bluey Heeler") == 2 and Loot.Of(Loot.Now(Loot.Runs()), "Bluey Heeler")[2].x.i == 17064, "their own item is first; Give counts it")
check(not Seen(L.GIVE) and Seen(string.format(L.UNASSIGNED_N, 1)), "the menu closes and the item's no longer unassigned")
Row("Raider Sd").plus:Click()
Click(L.JUST_PLUS)
check(Count("Raider Sd") == 1 and Seen(string.format(L.UNASSIGNED_N, 1)), "Just +1 counts one and leaves the loot unassigned")
Row("Raider Se").plus:Click()
Click(L.GIVE)
check(not find(function(o) return o.due and o.due:IsShown() and o:IsVisible() end), "nobody is once it's all given out")
check(Count("Raider Se") == 1 and Count("Raider Sc") == 0 and not Seen(L.UNASSIGNED_HINT), "an item someone else received can go to anyone; then the strip goes")
check(DivvyFrame._h == small, "and the window is its old size")

-- The key that makes it -1.
Hold("ALT")
check(not Button(L.MINUS), "another key does nothing")
Hold("SHIFT")
check(#findAll(function(o) return o._text == L.MINUS and o:IsVisible() end) == 20 and Seen(string.format(L.KEY_HELD, "Shift")), "Shift held: every +1 is a -1")
check(not Row("Raider Sf").plus._enabled and Row("Raider Se").plus._enabled, "only for someone who has something")
Row("Raider Se").plus:Click()
check(Count("Raider Se") == 0 and Seen(string.format(L.UNASSIGNED_N, 1)), "one piece comes straight off, back to unassigned")
Row("Bluey Heeler").plus:Click()
check(Seen("Take which one off Bluey Heeler?") and Seen(L.NO_ITEM), "with more than one it asks which")
Click(L.TAKE_OFF, 1)
check(Count("Bluey Heeler") == 1 and Loot.Of(Loot.Now(Loot.Runs()), "Bluey Heeler")[1].x.i == 17064, "and takes that one")
Hold(nil)
check(not Button(L.MINUS) and #findAll(function(o) return o._text == L.PLUS and o._parent.person and o:IsVisible() end) == 20, "let go: +1 again")

-- Click an item to fix it.
local function Icon(name) return find(function(o) return o.it and o.edge and o:IsVisible() and o.it.x.w == name and o._parent.person end) end
Icon("Bluey Heeler"):Click()
check(Seen(L.FIX) and Has("Bluey Heeler, Hyjal Summit"), "a click on an item: fix it")
Click(L.OFFSPEC)
check(Count("Bluey Heeler") == 1 and Icon("Bluey Heeler") and Seen(L.OFFSPEC_SHORT), "offspec is marked, and still counts")
Icon("Bluey Heeler"):Click()
Click(L.SOMEONE_GOT)
check(Seen("Who got Dragon Shield?"), "someone else got it: who?")
Click("Raider Sg")
check(Count("Raider Sg") == 1 and #Loot.Of(Loot.Now(Loot.Runs()), "Bluey Heeler") == 0, "it moves to them")
Icon("Raider Sg"):Click()
DivvyFrame._scripts.OnKeyDown(DivvyFrame, "ESCAPE")
check(DivvyFrame:IsShown() and not Seen(L.FIX), "Escape closes the menu first, not the window")

-- The mouse on a player in the loot totals.
do
    local line = find(function(o) return o.rank and o.who == "Raider Sg" and o:IsVisible() end)
    local function Lit() return #findAll(function(o) return o.glow and o.glow:IsShown() and o:IsVisible() end) end
    check(Lit() == 0, "nobody is lit up without the mouse")
    line._scripts.OnEnter(line)
    check(line.glow:IsShown() and Row("Raider Sg").glow:IsShown() and Lit() == 2, "the mouse on a total lights up that line and that player")
    UI.Refresh()
    check(Lit() == 2, "and it stays through a refresh")
    line._scripts.OnLeave(line)
    check(Lit() == 0, "until the mouse leaves")
    local row = Row("Raider Sg")
    for _, o in ipairs({ row, row.name, row.plus }) do
        o._scripts.OnEnter(o)
        check(line.glow:IsShown() and Lit() == 2, "and from the group to the loot totals")
        o._scripts.OnLeave(o)
        check(Lit() == 0, "until it leaves there")
    end
end

-- The small window.
DivvyMinimapButton:Click("RightButton")
do
    local main = DivvyFrame:IsShown()
    local function Small(name)
        return find(function(o) return o.plus and o.person and o.person.name == name and o:IsVisible() and o._parent._parent == DivvyMini end)
    end
    check(DivvyMini:IsShown() and main and Small("Bluey Heeler") and Small("Raider Se"), "a right click on the minimap button opens the small window")
    check(Plain(Small("Bluey Heeler").n._text) == tostring(Count("Bluey Heeler")) and not Small("Raider Se").loot, "with counts, and no items")
    Drop("Raider Sg", 279032)
    check(Small("Raider Sg").due:IsShown() and not Small("Raider Se").due:IsShown(), "whoever looted something is lit up there too")
    if DivvyDrops then DivvyDrops:Hide() end
    DivvyMini.loot:Click()
    check(DivvyMini.loot._text == string.format(L.MINI_LOOT, #Loot.Unassigned(Loot.Now(Loot.Runs()))) and DivvyDrops:IsShown(), "its Loot button opens the loot window")
    DivvyMini.loot:Click()
    check(not DivvyDrops:IsShown(), "and closes it")
    local had = Count("Raider Sg")
    Small("Raider Sg").plus:Click()
    check(Seen("What did Raider Sg get?"), "its +1 asks the same thing")
    Click(L.GIVE)
    check(Count("Raider Sg") == had + 1 and Plain(Small("Raider Sg").n._text) == tostring(had + 1) and not Small("Raider Sg").due:IsShown(), "and counts it")
    Hold("SHIFT")
    check(Small("Raider Sg").plus._text == L.MINUS and not Small("Raider Sh").plus._enabled, "the key makes it -1 there too")
    Hold(nil)
    Loot.TakeOff(Loot.Of(Loot.Now(Loot.Runs()), "Raider Sg")[had + 1])
    for _, it in ipairs(Loot.Unassigned(Loot.Now(Loot.Runs()))) do if it.x.r == "Raider Sg" then Loot.Skip(it) end end
    for _, it in ipairs(Loot.Unassigned(Loot.Now(Loot.Runs()))) do
        Loot.Skip(it)
        if #Loot.Unassigned(Loot.Now(Loot.Runs())) == 0 then check(not DivvyMini.loot._enabled, "with nothing to give out it's off") end
    end
    -- Both headers drag their window, and it stays where it was put.
    for key, window in pairs({ window = DivvyFrame, mini = DivvyMini }) do
        local header = find(function(o) return o._parent == window and o._scripts.OnDragStart and o ~= window end)
        window._left, window._top = 321, 456
        header._scripts.OnDragStart(header)
        header._scripts.OnDragStop(header)
        check(ns.db[key].left == 321 and ns.db[key].top == 456, "the header drags the " .. key)
    end
    DivvyMinimapButton:Click("RightButton")
    check(not DivvyMini:IsShown() and DivvyFrame:IsShown(), "another right click closes just the small one")
    for _, cmd in ipairs({ "widget", "small" }) do
        SlashCmdList.DIVVY(cmd)
        check(DivvyMini:IsShown() and DivvyFrame:IsShown(), "/divvy " .. cmd .. " opens it")
        SlashCmdList.DIVVY(cmd)
        check(not DivvyMini:IsShown(), "and closes it")
    end
end

-- The next day someone sits out.
for _, it in ipairs(Loot.Unassigned(Loot.Now(Loot.Runs()))) do Loot.Skip(it) end
FAKE.inside = nil
Tick(86400, 60)
check(Seen(L.MY_GROUP), "out of the raid the next day, the next raid isn't known yet")
rows[2] = { name = "Raider New", group = 1, class = "ROGUE" }
Group(rows)
Enter("Hyjal Summit", 534)
FireEvent("ENCOUNTER_START", 1, "Boss")
check(Seen(string.format(L.NOW_SESSION, 2)), "the second session")
check(not Row("Raider Sb"), "who isn't here isn't in a group")
do
    local line = find(function(o) return o.rank and o.who == "Raider Sb" and o:IsVisible() end)
    local button = find(function(o) return o._kind == "Button" and Plain(o._text) == string.format(L.BENCHED, 1) and o:IsVisible() end)
    check(not button.glow:IsShown(), "the Benched button is plain without the mouse")
    line._scripts.OnEnter(line)
    check(button.glow:IsShown(), "the mouse on a benched player lights up the Benched button")
    line._scripts.OnLeave(line)
    local here = find(function(o) return o.rank and o.who == "Raider Sg" and o:IsVisible() end)
    here._scripts.OnEnter(here)
    check(not button.glow:IsShown(), "but not on someone who's here")
    here._scripts.OnLeave(here)
end
Click(string.format(L.BENCHED, 1))
check(Row("Raider Sb") and Seen(string.format(L.BENCHED_HINT, "Hyjal Summit")) and not Seen("Group 1"), "the Benched button shows them")
Row("Raider Sb").plus:Click()
check(Count("Raider Sb") == 2, "with a +1 too")
Click(string.format(L.BENCHED, 1))
check(not Row("Raider Sb") and Row("Bluey Heeler"), "and back to the raid")

-- Another raid the same week, and picking between them.
Row("Bluey Heeler").plus:Click()
Enter("Onyxia's Lair", 249)
FireEvent("ENCOUNTER_START", 1, "Boss")
check(Count("Bluey Heeler") == 0 and Plain(Row("Bluey Heeler").other.text._text) == "+1 other", "Onyxia starts at nothing, with +1 other from Hyjal")
local function Pick(text)
    find(function(o) return o._kind == "Button" and o:IsVisible() and o._children == nil and o._w == 236 end):Click()
    local b = find(function(o) return o._kind == "Button" and o.sub and o.on and o.name and o:IsVisible() and Plain(o.name._text) == text end)
    assert(b, "not in the raid list: " .. text):Click()
end
Pick("Hyjal Summit")
check(Has("Your raid, ") and Count("Raider Sb", UI and Loot.Find(Loot.Runs(), ns.db.sessions[1].id)) == 2, "the list picks another of the week's raids")
Row("Raider Sf").plus:Click()
check(Count("Raider Sf") == 0 and Count("Raider Sf", Loot.Find(Loot.Runs(), ns.db.sessions[1].id)) == 1, "+1 there goes to the raid that's showing")
Pick("Onyxia's Lair")
check(Seen(string.format(L.NOW_SESSION, 1)), "and back to the one I'm in")

-- Another raid I was in this week, without my current group's people.
local now = GetServerTime()
do
    local s = { id = "9-1", r = "Barrow Deeps", li = 51, at = now - 7200, lt = now - 3600, b = true, p = {}, sg = {}, e = {} }
    for k = 1, 10 do s.p["Other A" .. string.char(96 + k)] = "PRIEST"; s.sg["Other A" .. string.char(96 + k)] = k > 5 and 2 or 1 end
    table.insert(ns.db.sessions, 1, s)
end
Pick("Barrow Deeps")
check(Row("Other Aa") and Has("Your raid, ") and Seen("Group 4") and not Row("Bluey Heeler"), "an earlier raid shows its own people, by group")
Enter("Hyjal Summit", 534)
Tick(1)

-- History.
Click(L.TAB_HISTORY)
check(Seen(L.THIS_WEEK) and Seen("Barrow Deeps") and Seen("Hyjal Summit") and Seen("Onyxia's Lair") and Has(" players, 3 raids"), "History opens on this week, a column per raid")
local first = find(function(o) return o.row and o.cells and o:IsVisible() end)
check(first.row.name == "Raider Sb" and Plain(first.total._text) == "2", "most loot first")

local function Head(text) return find(function(o) return o._kind == "Button" and o.key and o.text and Plain(o.text._text) == text and o:IsVisible() end) end
assert(Head(L.COL_PLAYER)):Click()
check(find(function(o) return o.row and o.cells and o:IsVisible() end).row.name == "Bluey Heeler", "a heading sorts by it")
Head(L.COL_TOTAL):Click()
check(Seen(L.COL_EVER) and Plain(find(function(o) return o.row and o.all and o:IsVisible() end).ever._text) == "2", "with everyone's all-time total on the right")
do
    local r = find(function(o) return o.row and o.cells and o:IsVisible() end)
    local item = find(function(o) return o.it and o.edge and o._parent == r and o:IsVisible() end)
    check(not r.glow:IsShown(), "no line lit up without the mouse")
    r._scripts.OnEnter(r)
    check(r.glow:IsShown(), "the mouse on a line lights it all up")
    r._scripts.OnLeave(r)
    if item then
        item._scripts.OnEnter(item)
        check(r.glow:IsShown(), "on its items too")
        item._scripts.OnLeave(item)
    end
    check(not r.glow:IsShown(), "until the mouse leaves")
end
find(function(o) return o.row and o.cells and o:IsVisible() end):Click()
check(Seen("Raider Sb") and Seen(string.format(L.PLAYER_SUM, 2, 2, 2) .. " " .. string.format(L.PLAYER_LAST, UI.Date(GetServerTime()))),
    "a click on a player: everything they've had")
Click(L.BACK)
check(Seen(L.COL_TOTAL), "and back to the week")

-- The weekly reset.
FAKE.inside = nil
Tick(7 * 86400, 600)
UI.Refresh()
check(Seen(L.WEEK_EMPTY), "a week later this week starts empty")
local past = find(function(o) return o.wk and o.on and o:IsVisible() end)
past:Click()
check(Seen("Raider Sb") and Has("3 raids") and not Seen(L.COL_SESSION), "and last week is down the left")
local icon = find(function(o) return o.it and o.edge and o:IsVisible() end)
icon:Click()
Click(L.REMOVE)
check(#ERRORS == 0, "old weeks can be fixed too")

-- 40 players: eight groups and a taller window.
Click(L.TAB_RAID)
for i = 21, 40 do rows[i] = { name = "Raider T" .. string.char(76 + i), group = math.floor((i - 1) / 5) + 1, class = "ROGUE" } end
Group(rows)
Enter("Onyxia's Lair", 249)
check(Seen("Group 8") and DivvyFrame._h > small, "a 40-player raid: eight groups")

-- Opening, clicking and closing in a fight.
FAKE.combat, FAKE.hideNames = true, true
FireEvent("PLAYER_REGEN_DISABLED")
Row("Bluey Heeler").plus:Click()
check(Count("Bluey Heeler") == 1, "+1 works in a fight")
DivvyFrame._scripts.OnKeyDown(DivvyFrame, "W")
check(DivvyFrame:IsShown() and DivvyFrame._propagate == true, "keys still reach the game")
DivvyFrame._scripts.OnKeyDown(DivvyFrame, "ESCAPE")
check(not DivvyFrame:IsShown(), "Escape closes it")
SlashCmdList.DIVVY("")
check(Row("Bluey Heeler") ~= nil, "opened again in the fight: the raid's still there")
for _, fn in ipairs({ "GetInstanceInfo", "GetNumSavedInstances", "GetSavedInstanceInfo" }) do
    local real = _G[fn]
    FAKE.saved = { { "Onyxia's Lair", 5, 249 } }
    _G[fn] = function() local x = Secret() return x, x, x, x, x, x, x, x, x, x, x, x, x, x end
    FireEvent("ENCOUNTER_START"); FireEvent("UPDATE_INSTANCE_INFO"); Tick(61)
    _G[fn] = real
    check(#ERRORS == 0, fn .. " hidden: no error (" .. (ERRORS[1] or "none") .. ")")
end
FAKE.combat, FAKE.hideNames = false, false
DivvyFrame._scripts.OnKeyDown(DivvyFrame, "ESCAPE")
Tick(0.2)
check(DivvyFrame._propagate == true, "after Escape, keys pass through again")
SlashCmdList.DIVVY("")
DivvyFrame.CloseButton:Click()
check(not DivvyFrame:IsShown() and PanelManagerCalls == 0, "the X closes it without Blizzard's panel code")

-- The test raid never touches the real counts.
SlashCmdList.DIVVY("")
local real = ns.db.sessions
local before, n = Count("Bluey Heeler"), #real
local sent = #SENT
Click("Test data")
do
    local t = Loot.Table(Loot.Runs())
    check(#t.raids == 3 and #Loot.Unassigned(Loot.Now(Loot.Runs())) == 0 and #Loot.Weeks() >= 6, "test data: all three raids and past weeks, nothing to give out")
    Click("Fake loot")
    check(#Loot.Unassigned(Loot.Now(Loot.Runs())) == 1, "until Fake loot")
    for _, w in ipairs({ { "Barrow Deeps", 10 }, { "Onyxia's Lair", 40 }, { "Hyjal Summit", 20 } }) do
        local raid, size = w[1], w[2]
        Pick(raid)
        check(#findAll(function(o) return o.plus and o.person and o:IsVisible() end) == size, raid .. " has " .. size .. " players")
    end
    -- The loot totals scroll through everyone.
    local bar = find(function(o) return o.knob and o:IsVisible() end)
    local function Lines() return findAll(function(o) return o.rank and o.who and o:IsVisible() end) end
    local shown = #Lines()
    check(bar and shown < 40 and bar._max == 40 - shown + 1 and Plain(Lines()[1].rank._text) == "1", "40 players: the loot totals get a scroll bar")
    check(not bar.up._enabled and bar.down._enabled, "at the top, only down")
    bar:SetValue(bar._max)
    check(Plain(Lines()[shown].rank._text) == "40" and bar.up._enabled and not bar.down._enabled, "dragged to the end: the last player")
    bar.up:Click()
    check(Plain(Lines()[shown].rank._text) == "39" and bar:GetValue() == bar._max - 1, "the arrow goes up one")
    bar._parent._scripts.OnMouseWheel(bar._parent, 1)
    check(Plain(Lines()[shown].rank._text) == "36", "and the mouse wheel three")
    bar:SetValue(1)
    local seen = {}
    for _, l in ipairs(Lines()) do seen[l.who] = true end
    local hidden = find(function(o) return o.plus and o.person and o:IsVisible() and not seen[o.person.name] end)
    if hidden then
        hidden._scripts.OnEnter(hidden)
        check(find(function(o) return o.rank and o.who == hidden.person.name and o:IsVisible() and o.glow:IsShown() end), "pointing at someone further down scrolls to them")
        hidden._scripts.OnLeave(hidden)
    end
    bar:SetValue(1)
end
local had = Count("Bluey Quokka")
Row("Bluey Quokka").plus:Click()
Click(L.JUST_PLUS)
check(Count("Bluey Quokka") == had + 1 and Seen(string.format(L.NOW_SESSION, 2)), "a test raid, in its second session")
Tick(120)
FireEvent("ENCOUNTER_START")
check(#SENT == sent, "nothing of it is sent")
Click(L.TAB_HISTORY)
check(Has("scroll for more"), "a long list says how much there is")
Click("Test data")
check(ns.testDB == nil and #real == n and Count("Bluey Heeler") == before, "it stays out of the real counts")
check(not Button("Fake loot"), "and Fake loot goes with it")

SlashCmdList.DIVVY("minimap")
check(not DivvyMinimapButton:IsShown(), "/divvy minimap hides the button")
SlashCmdList.DIVVY("minimap")
check(DivvyMinimapButton:IsShown(), "and shows it")
for _, cmd in ipairs({ "center", "errors", "what" }) do SlashCmdList.DIVVY(cmd) end
check(#WHISPERS == 0 and #SENT == 0, "nothing goes to chat")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")

-- An error in our code shows once, and is saved with a count.
for _ = 1, 5 do ns.Safe(function() error("boom") end) end
check(#ERRORS == 1 and ns.db.errors[1].count == 5, "a repeating error shows once and is counted")

-- The loot totals and the all-time columns.
do
    local wk = 7 * 86400
    local t = GetServerTime()
    wipe(ns.db.sessions)
    FAKE.inside = nil
    local function Add(raid, at, loot)
        local s = { id = raid .. at, r = raid, at = at, lt = at + 60, b = true, p = {}, sg = {}, e = {} }
        for name, n in pairs(loot) do
            s.p[name] = "MAGE"
            for i = 1, math.abs(n) do s.e[#s.e + 1] = { k = name .. i, a = "a", w = name, c = "MAGE", t = at, o = n < 0 or nil } end
        end
        table.insert(ns.db.sessions, s)
    end
    Add("Hyjal Summit", t - 3 * wk, { ["Aa Aa"] = 4, ["Gone Gone"] = 9 })
    Add("Onyxia's Lair", t - 2 * wk, { ["Aa Aa"] = 1, ["Bb Bb"] = 5 })
    Add("Barrow Deeps", t - 100, { ["Aa Aa"] = 2, ["Dd Dd"] = 0 })
    Add("Hyjal Summit", t - 50, { ["Aa Aa"] = 1, ["Bb Bb"] = 2, ["Cc Cc"] = -1 })
    Tick(5 * 3600, 600)
    if Loot.Week(t - 100) == Loot.Week() then
        if not DivvyFrame:IsShown() then SlashCmdList.DIVVY("") end
        SetRaid({})
        FAKE.raid = false
        FireEvent("GROUP_ROSTER_UPDATE")
        Tick(1)
        Click(L.TAB_RAID)
        local list = findAll(function(o) return o.who and o.rank and o:IsVisible() end)
        check(#list == 4 and list[1].who == "Aa Aa" and Plain(list[1].here._text) == "1" and Plain(list[1].week._text) == "3" and Plain(list[1].ever._text) == "8" and list[2].who == "Bb Bb" and Plain(list[4].week._text) == "0",
            "loot totals: everyone from this week, most first, for the raid showing, the week and all time")
        -- Every heading sorts, and a second click turns it round.
        local function First() return find(function(o) return o.who and o.rank and o:IsVisible() end).who end
        for _, w in ipairs({ { "here", "Bb Bb" }, { "ever", "Aa Aa" }, { "total", "Aa Aa" }, { "name", "Aa Aa" } }) do
            local h = find(function(o) return o.key == w[1] and o.arrow and o:IsVisible() end)
            h:Click()
            local one = First()
            h:Click()
            check(one == w[2] and First() ~= one and h.arrow:IsVisible(), "loot totals sort by " .. w[1] .. ", both ways")
        end
        find(function(o) return o.who == "Bb Bb" and o.rank and o:IsVisible() end):Click()
        check(Seen("Bb Bb") and Has("2 this week, 2 in the last 4 weeks") == nil and Has("7 all time"), "a click there shows everything they've had")
        Click(L.TAB_HISTORY)
        local function All(name)
            local r = find(function(o) return o.row and o.all and o.row.name == name and o:IsVisible() end)
            local out = {}
            for i, x in ipairs(r.all) do out[i] = Plain(x._text) end
            return table.concat(out, " ") .. "= " .. Plain(r.ever._text)
        end
        check(All("Aa Aa") == "2 5 1  = 8" and All("Bb Bb") == "0 2 5  = 7" and All("Cc Cc") == "0 1 0  = 1", "all time: a number beside each raid's items, then the total")
        find(function(o) return o.key == "all" and o:IsVisible() end):Click()
        check(find(function(o) return o.row and o.all and o:IsVisible() end).row.name == "Aa Aa", "they sort too")
        local n = 0
        for _, h in ipairs(findAll(function(o) return o.key and o.arrow and o:IsVisible() end)) do
            for _ = 1, 2 do h:Click() end
            n = n + 1
        end
        check(n == 10 and #ERRORS == 1, "every History heading can be clicked, both ways")
        local h = find(function(o) return o.key == "Barrow Deeps" and o:IsVisible() end)
        for _ = 1, 2 do
            h:Click()
            local rows = findAll(function(o) return o.row and o.all and o:IsVisible() end)
            check(not rows[#rows].row.by["Barrow Deeps"], "who wasn't in a raid is last, either way")
        end
    else
        check(false, "the test's clock is too near the reset")
    end
    check(#ERRORS == 1, "no new errors (" .. (ERRORS[2] or "none") .. ")")
end
