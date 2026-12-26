-- The window, clicked through as a raid leader would.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local L, Loot = ns.L, ns.Loot

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Seen(text)
    return find(function(o) return o._text and Plain(o._text) == text and o:IsVisible() end)
end
local function Has(part)
    return find(function(o) return o._text and Plain(o._text):find(part, 1, true) and o:IsVisible() end)
end
local function Click(label, n)
    local hits = findAll(function(o) return o._kind == "Button" and Plain(o._text) == label and o:IsVisible() end)
    assert(hits[n or 1], "no button " .. label .. " " .. (n or 1)):Click()
end
-- The button with this label on someone's row (+1, -1, or a +n link).
local function RowButton(name, label)
    for _, fs in ipairs(findAll(function(o) return o._kind == "FontString" and Plain(o._text) == name and o:IsVisible() end)) do
        local b = find(function(o)
            return o._kind == "Button" and o._parent == fs._parent and o:IsVisible()
                and (o._text == label or (o.text and Plain(o.text._text) == label and o.item and o.item.name == name))
        end)
        if b then return b end
    end
end
local function Count(name, run)
    for _, list in ipairs({ Loot.Rows(Loot.Runs(), run or Loot.Now(Loot.Runs())) }) do
        for _, r in ipairs(list) do if r.name == name then return r.week end end
    end
end
local function Group(rows) SetRaid(rows); FireEvent("GROUP_ROSTER_UPDATE"); Tick(1) end

SlashCmdList.YNMLOOTTRACKER("")
check(YNMLootTrackerFrame:IsShown() and Seen(L.NOT_IN_RAID) and Seen(L.NO_RUN), "opens, and says you're not in a raid")
check(Seen(L.TITLE) and find(function(o) return o._atlas == "ui-character-info-honor-icon-horde-c60" end), "the title and the Horde sign")
Click(L.TAB_LOOT)
check(Seen(L.LIST_EMPTY), "the empty Loot Tracker tab says why")
Click(L.TAB_ROSTER)

local rows = {}
for i = 1, 20 do rows[i] = { name = "Raider S" .. string.char(96 + i), group = math.floor((i - 1) / 5) + 1, class = "MAGE" } end
rows[1] = { name = "Bluey Heeler", group = 1, class = "WARRIOR" }
Group(rows)
check(Seen("Group 4") and not Seen("Group 5"), "a 20-player raid: four groups")
check(#findAll(function(o) return o._text == L.PLUS and o:IsVisible() end) == 20, "a +1 beside all 20")
check(not RowButton("Bluey Heeler", L.PLUS)._enabled, "in town +1 is off: there's no raid to count it for")
local small = YNMLootTrackerFrame._h

FAKE.inside = { "Hyjal Summit", 534 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
RowButton("Bluey Heeler", L.PLUS):Click()
RowButton("Bluey Heeler", L.PLUS):Click()
RowButton("Raider Sb", L.PLUS):Click()
check(Count("Bluey Heeler") == 2, "inside the raid, +1 twice")
check(Has("Hyjal Summit, ") and Has("Session 1, started"), "the totals say which raid, and the session shows")
check(Seen(string.format(L.BENCHED, 0)) and not Seen(string.format(L.BENCHED, 0))._enabled, "nobody benched yet")

-- The next day someone sits out.
FAKE.inside = nil
Tick(86400, 60)
rows[2] = { name = "Raider New", group = 1, class = "ROGUE" }
Group(rows)
FAKE.inside = { "Hyjal Summit", 534 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
FireEvent("ENCOUNTER_START", 1, "Boss")
check(Has("Session 2, started"), "the second session")
check(not Seen("Raider Sb"), "who isn't here isn't in the raid's list")
Click(string.format(L.BENCHED, 1))
check(Seen("Raider Sb") and Seen(L.BENCHED_TITLE), "the Benched button shows them")
Click(L.TAB_LOOT)
check(RowButton("Raider Sb", L.MINUS) and Seen("1 of 2") and Seen(L.BENCH_BACK), "on the Loot Tracker tab too, with their loot and 1 of 2 sessions")
Click(L.BENCH_BACK)
check(not Seen("Raider Sb") and Seen("Bluey Heeler") and Seen("2 of 2"), "and back to the raid")
RowButton("Bluey Heeler", L.MINUS):Click()
check(Count("Bluey Heeler") == 1, "-1 on the Loot Tracker tab")
check(RowButton("Raider Sc", L.MINUS)._enabled == false, "no -1 for someone with nothing")
check(Seen("1-12 of 20"), "a long list says how much there is")
Click("v")
check(Seen("Raider St"), "and pages down to the last raider")

-- Another raid the same week: +n, and the way through it.
FAKE.inside = { "Onyxia's Lair", 249 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
Click(L.TAB_ROSTER)
check(Count("Bluey Heeler") == 0 and RowButton("Bluey Heeler", "+1") ~= nil, "Onyxia starts at zero, with +1 from Hyjal beside it")
local link = find(function(o) return o._kind == "Button" and o.item and o.item.name == "Bluey Heeler" and o.text and o:IsVisible() end)
link:Click()
check(Seen(string.format(L.OTHER_TITLE, "Bluey Heeler")) and #findAll(function(o) return o._text == "Hyjal Summit" and o:IsVisible() end) == 2,
    "clicking the +n lists the other raids' loot (the raid button and one piece)")
local views = findAll(function(o) return o._text == L.VIEW and o:IsVisible() end)
views[1]:Click()
check(Has("Hyjal Summit  2 pieces of loot, 2 sessions"), "View opens that raid")
Click(L.BACK)
check(Seen(string.format(L.OTHER_TITLE, "Bluey Heeler")), "Back goes to the player")
Click(L.BACK)
check(Has("Onyxia's Lair  0 pieces") and not Seen(L.BACK), "and Back again to the raid going on")
Click("Hyjal Summit")
check(Has("Hyjal Summit  2 pieces"), "the week's raids are buttons along the top")
RowButton("Bluey Heeler", L.PLUS):Click()
check(Count("Bluey Heeler", Loot.ThisWeek(Loot.Runs())[2]) == 2 and Count("Bluey Heeler") == 0, "+1 there goes to the raid that's showing")

-- The weekly reset.
FAKE.inside = nil
check(Seen(L.HISTORY_EMPTY), "no history yet")
Tick(7 * 86400, 600)
ns.UI.Refresh()
check(Has("Top: Bluey Heeler (2)") and not Seen(L.HISTORY_EMPTY), "a week later it's in the history")
Click(L.VIEW)
check(Seen("Raider Sb") and Seen("Bluey Heeler") and not RowButton("Bluey Heeler", L.MINUS), "a past raid: everyone in one list, read only")
Click(L.TAB_LOOT)
check(Seen(L.NO_RUN), "and this week starts empty")

for w = 1, 4 do
    local at = GetServerTime() - w * 7 * 86400
    table.insert(ns.db.sessions, { id = Loot.NewId(), mine = true, r = "Barrow Deeps", at = at, lt = at + 60, b = true, p = { ["Ned Jones"] = "SHAMAN" },
        e = { { w = "Ned Jones", c = "SHAMAN", t = at } } })
end
ns.UI.Refresh()
Click(L.ALL_WEEKS)
check(Seen(L.PAST_WEEKS), "All weeks")
Click(L.VIEW, 1)
Click(L.BACK)
check(Seen(L.PAST_WEEKS), "Back from a week goes to the list it came from")

-- 40 players: eight groups and a taller window.
Click(L.TAB_ROSTER)
for i = 21, 40 do rows[i] = { name = "Raider T" .. string.char(76 + i), group = math.floor((i - 1) / 5) + 1, class = "ROGUE" } end
Group(rows)
FAKE.inside = { "Onyxia's Lair", 249 }
FireEvent("PLAYER_ENTERING_WORLD")
Tick(3)
check(Seen("Group 8") and YNMLootTrackerFrame._h > small, "a 40-player raid: eight groups")
check(Has("more: see Loot Tracker"), "the side list says how many don't fit")

-- Opening, clicking and closing in a fight.
FAKE.combat, FAKE.hideNames = true, true
FireEvent("PLAYER_REGEN_DISABLED")
RowButton("Bluey Heeler", L.PLUS):Click()
check(Count("Bluey Heeler") == 1, "+1 works in a fight")
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "W")
check(YNMLootTrackerFrame:IsShown() and YNMLootTrackerFrame._propagate == true, "keys still reach the game")
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "ESCAPE")
check(not YNMLootTrackerFrame:IsShown(), "Escape closes it")
SlashCmdList.YNMLOOTTRACKER("")
check(RowButton("Bluey Heeler", L.PLUS) ~= nil, "opened again in the fight: the raid's still there")
for _, fn in ipairs({ "GetInstanceInfo", "GetNumSavedInstances", "GetSavedInstanceInfo", "UnitFactionGroup" }) do
    local real = _G[fn]
    FAKE.saved = { { "Onyxia's Lair", 5, 249 } }
    _G[fn] = function() local x = Secret() return x, x, x, x, x, x, x, x, x, x, x, x, x, x end
    FireEvent("ENCOUNTER_START"); FireEvent("UPDATE_INSTANCE_INFO"); Tick(61)
    _G[fn] = real
    check(#ERRORS == 0, fn .. " hidden: no error (" .. (ERRORS[1] or "none") .. ")")
end
FAKE.combat, FAKE.hideNames = false, false
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "ESCAPE")
Tick(0.2)
check(YNMLootTrackerFrame._propagate == true, "after Escape, keys pass through again")
SlashCmdList.YNMLOOTTRACKER("")
YNMLootTrackerFrame.CloseButton:Click()
check(not YNMLootTrackerFrame:IsShown() and PanelManagerCalls == 0, "the X closes it without Blizzard's panel code")

-- The test raid never touches the real counts.
SlashCmdList.YNMLOOTTRACKER("")
local real = ns.db.sessions
local before, n = Count("Bluey Heeler"), #real
Click("Test raid: 20")
RowButton("Bluey Quokka", L.PLUS):Click()
check(Count("Bluey Quokka") > 0 and Has("Session 2, started"), "a test raid, in its second session")
Tick(120)
FireEvent("ENCOUNTER_START")
Click("Test raid off")
check(ns.testDB == nil and #real == n and Count("Bluey Heeler") == before, "stays out of the real counts")

SlashCmdList.YNMLOOTTRACKER("minimap")
check(not YNMLootTrackerMinimapButton:IsShown(), "/ynmloot minimap hides the button")
SlashCmdList.YNMLOOTTRACKER("minimap")
check(YNMLootTrackerMinimapButton:IsShown(), "and shows it")
for _, cmd in ipairs({ "center", "errors", "what" }) do SlashCmdList.YNMLOOTTRACKER(cmd) end
for _, m in ipairs(SENT) do if m.channel ~= "OFFICER" then check(false, "sent on " .. m.channel) end end
check(#WHISPERS == 0, "nothing goes to chat, and messages only to officers")
check(Seen(L.SHARE_WAIT), "the window doesn't claim sharing works before a message came through")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")

-- An error in our code shows once, and is saved with a count.
for _ = 1, 5 do ns.Safe(function() error("boom") end) end
check(#ERRORS == 1 and ns.db.errors[1].count == 5, "a repeating error shows once and is counted")
