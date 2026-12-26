-- The window, clicked through as a raid leader would.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local L = ns.L

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Seen(text)
    return find(function(o) return o._text and Plain(o._text) == text and o:IsVisible() end)
end
local function Click(label, n)
    local hits = findAll(function(o) return o._kind == "Button" and Plain(o._text) == label and o:IsVisible() end)
    assert(hits[n or 1], "no button " .. label .. " " .. (n or 1)):Click()
    return #hits
end
-- The +1 / -1 on someone's row.
local function RowButton(name, label)
    local fs = find(function(o) return o._kind == "FontString" and Plain(o._text) == name and o:IsVisible()
        and find(function(b) return b._parent == o._parent and b._text == label and b:IsVisible() end) end)
    return fs and find(function(b) return b._parent == fs._parent and b._text == label end)
end

SlashCmdList.YNMLOOTTRACKER("")
check(YNMLootTrackerFrame:IsShown() and Seen(L.NOT_IN_RAID), "opens, and says you're not in a raid")

local rows = {}
for i = 1, 20 do rows[i] = { name = "Raider S" .. string.char(96 + i), group = math.floor((i - 1) / 5) + 1, class = "MAGE" } end
rows[1] = { name = "Bluey Heeler", group = 1, class = "WARRIOR" }
SetRaid(rows)
FireEvent("GROUP_ROSTER_UPDATE")
Tick(1)
check(Seen("Group 4") and not Seen("Group 5"), "a 20-player raid: four groups")
local pluses = #findAll(function(o) return o._text == L.PLUS and o:IsVisible() end)
check(pluses == 20, "a +1 beside all 20")
local small = YNMLootTrackerFrame._h

RowButton("Bluey Heeler", L.PLUS):Click()
RowButton("Bluey Heeler", L.PLUS):Click()
check(ns.Loot.Counts()["Bluey Heeler"] == 2, "+1 twice")
check(Seen(string.format(L.SINCE, ns.UI.Day(GetServerTime()))), "the totals say since when")

Click(L.TAB_LOOT)
check(not Seen("Group 1") and Seen(L.COL_LAST), "the Loot Tracker tab")
RowButton("Bluey Heeler", L.MINUS):Click()
check(ns.Loot.Counts()["Bluey Heeler"] == 1, "-1 on the Loot Tracker tab")
check(RowButton("Raider Sb", L.MINUS)._enabled == false, "no -1 for someone with nothing")
check(Seen("1-12 of 20") or Seen("1-13 of 20"), "a long list says how much there is")
Click("v")
check(Seen("Raider St"), "and pages down to the last raider")

-- Reset takes two clicks, and the first one wears off.
Click(L.RESET)
check(#ns.Loot.History() == 0 and Seen(L.RESET_SURE), "first click only asks")
Tick(6)
check(Seen(L.RESET) and #ns.Loot.History() == 0, "left alone, it goes back")
Click(L.RESET)
YNMLootTrackerFrame:Hide()
SlashCmdList.YNMLOOTTRACKER("")
check(Seen(L.RESET) ~= nil, "closing the window forgets the first click")
Click(L.RESET)
Click(L.RESET_SURE)
check(#ns.Loot.History() == 1 and not ns.Loot.CanReset(), "second click resets")
check(Seen(string.format(L.TOP, "Bluey Heeler", 1)), "the week shows in History")
Click(L.VIEW)
check(Seen(L.BACK) and not RowButton("Bluey Heeler", L.PLUS) and Seen("Bluey Heeler"), "View opens it, read only")
Click(L.BACK)
check(not Seen(L.BACK), "Back")

for _ = 1, 4 do ns.Loot.Add("Ned Jones", "SHAMAN"); Tick(86400 * 7, 86400); ns.Loot.Reset() end
Click(L.ALL_WEEKS)
check(Seen(L.PAST_WEEKS), "All weeks")
Click(L.VIEW, 1)
Click(L.BACK)
check(Seen(L.PAST_WEEKS), "Back from a week goes to the list it came from")

-- 40 players: eight groups and a taller window.
Click(L.TAB_ROSTER)
for i = 21, 40 do rows[i] = { name = "Raider T" .. string.char(76 + i), group = math.floor((i - 1) / 5) + 1, class = "ROGUE" } end
SetRaid(rows)
FireEvent("GROUP_ROSTER_UPDATE")
Tick(1)
check(Seen("Group 8") and YNMLootTrackerFrame._h > small, "a 40-player raid: eight groups")
check(#findAll(function(o) return o._text == L.PLUS and o:IsVisible() end) == 40, "a +1 beside all 40")
check(Seen(string.format(L.MORE, 6)), "the side list says how many don't fit")

-- Opening, clicking and closing in a fight.
FAKE.combat, FAKE.hideNames = true, true
FireEvent("PLAYER_REGEN_DISABLED")
RowButton("Bluey Heeler", L.PLUS):Click()
check(ns.Loot.Counts()["Bluey Heeler"] == 1, "+1 works in a fight")
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "W")
check(YNMLootTrackerFrame:IsShown() and YNMLootTrackerFrame._propagate == true, "keys still reach the game")
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "ESCAPE")
check(not YNMLootTrackerFrame:IsShown(), "Escape closes it")
SlashCmdList.YNMLOOTTRACKER("")
check(RowButton("Bluey Heeler", L.PLUS) ~= nil, "opened again in the fight: the raid's still there")
FAKE.combat, FAKE.hideNames = false, false
YNMLootTrackerFrame._scripts.OnKeyDown(YNMLootTrackerFrame, "ESCAPE")
Tick(0.2)
check(YNMLootTrackerFrame._propagate == true, "after Escape, keys pass through again")
SlashCmdList.YNMLOOTTRACKER("")
YNMLootTrackerFrame.CloseButton:Click()
check(not YNMLootTrackerFrame:IsShown() and PanelManagerCalls == 0, "the X closes it without Blizzard's panel code")

-- The test raid never touches the real totals.
SlashCmdList.YNMLOOTTRACKER("")
local before = #ns.db.current.e
Click("Test raid: 40")
Click(L.PLUS)
Click(L.RESET); Click(L.RESET_SURE)
check(#ns.db.current.e == before and #ns.db.history == 5, "a test raid's clicks stay out of the real data")
Click("Test raid off")
check(ns.testDB == nil and ns.Loot.Counts()["Bluey Heeler"] == 1, "and the real totals come back")

SlashCmdList.YNMLOOTTRACKER("minimap")
check(not YNMLootTrackerMinimapButton:IsShown(), "/ynmloot minimap hides the button")
SlashCmdList.YNMLOOTTRACKER("minimap")
check(YNMLootTrackerMinimapButton:IsShown(), "and shows it")
for _, cmd in ipairs({ "center", "errors", "what" }) do SlashCmdList.YNMLOOTTRACKER(cmd) end
check(#SENT == 0 and #WHISPERS == 0, "nothing was sent to anyone")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")

-- An error in our code shows once, and is saved with a count.
for _ = 1, 5 do ns.Safe(function() error("boom") end) end
check(#ERRORS == 1 and ns.db.errors[1].count == 5, "a repeating error shows once and is counted")
