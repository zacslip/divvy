-- The count itself: +1, -1, totals, reset and history.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
local Loot = ns.Loot

check(not Loot.CanReset() and not Loot.Reset(), "an empty week can't be reset")
check(#YNMLootTrackerDB.history == 0, "and leaves nothing in the history")

Loot.Add("Bluey Heeler", "WARRIOR")
local started = Loot.Current().start
Tick(60)
Loot.Add("Bluey Heeler", "WARRIOR")
Loot.Add("Bingo Heeler", "PRIEST")
check(started and Loot.Current().start == started, "the week starts at the first +1 and stays there")

local people = { { name = "Ned Jones", class = "SHAMAN" }, { name = "Bingo Heeler", class = "PRIEST" } }
local t = Loot.Totals(Loot.Current(), people)
check(#t == 3 and t[1].name == "Bluey Heeler" and t[1].n == 2 and t[2].name == "Bingo Heeler" and t[2].n == 1,
    "totals: most loot first, and someone who left the raid still counts")
check(t[3].name == "Ned Jones" and t[3].n == 0, "raiders with nothing show at zero")
check(t[1].class == "WARRIOR" and t[1].last == started + 60, "class and time of the last piece")
Loot.Add("Ned Jones", "SHAMAN")
t = Loot.Totals(Loot.Current())
check(t[2].name == "Bingo Heeler" and t[3].name == "Ned Jones", "a tie goes by name")

check(Loot.TakeBack("Bluey Heeler") and Loot.Counts()["Bluey Heeler"] == 1, "-1 takes one off")
check(Loot.Totals(Loot.Current())[2].last == started, "the latest one, not the first")
check(Loot.TakeBack("Bluey Heeler") and not Loot.TakeBack("Bluey Heeler"), "never below zero")
check(Loot.Counts()["Bingo Heeler"] == 1, "nobody else's count moves")

Tick(3600)
check(Loot.Reset(), "reset")
local h = YNMLootTrackerDB.history
check(#h == 1 and #h[1].e == 2 and h[1].start == started and h[1].stop == GetServerTime(), "the week is saved in the history")
check(#Loot.Current().e == 0 and next(Loot.Counts()) == nil, "everyone's back to zero")
check(Loot.Current().start == h[1].stop, "the new week starts where the old one ended")

Loot.Add("Chilli Heeler", "MAGE")
Loot.Reset()
check(#h == 2 and h[1].e[1].w == "Chilli Heeler", "newest week first")
for _ = 1, Loot.KEEP + 5 do Loot.Add("Ned Jones", "SHAMAN"); Loot.Reset() end
check(#h == Loot.KEEP, "the history stops at " .. Loot.KEEP .. " weeks")

-- Saved data survives a reload.
Loot.Add("Ned Jones", "SHAMAN")
local ns2 = LoadAddon("YNMLootTracker", "YNMLootTracker")
check(ns2.Loot.Counts()["Ned Jones"] == 1 and #ns2.Loot.History() == Loot.KEEP, "totals and history are still there after a reload")
check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
