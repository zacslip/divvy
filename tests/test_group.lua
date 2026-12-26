-- Reading the raid: names, groups, and what happens when the game hides names in a fight.
YNMLootTrackerDB = nil
local ns = LoadAddon("YNMLootTracker", "YNMLootTracker")
local Group, Names = ns.Group, ns.Names

local function Has(name)
    for _, p in ipairs(Group.people) do if p.name == name then return p end end
end
local function Changed() FireEvent("GROUP_ROSTER_UPDATE"); Tick(1) end

-- Every way the game writes a name comes out the same.
for _, s in ipairs({ "Ned Jones", "Ned-Jones", "Ned Jones-SERVER1Realm1PvE" }) do
    check(Names.Key(s) == "Ned Jones", "name form: " .. s)
end
check(Names.Key("Ned-SERVER1Realm1PvE") == "Ned" and Names.Key("") == nil and Names.Key(nil) == nil, "a realm is never a surname")

FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
check(#Group.people == 0 and not Group.unread, "alone: nobody")
check(ROSTER_ASKS > 0, "asked for the guild roster (surnames)")

local function Rows()
    return {
        { name = "Ned Jones", group = 1, class = "SHAMAN" },
        { name = "Bluey Heeler", group = 1, class = "WARRIOR" },
        { name = "Bingo Heeler", group = 2, class = "PRIEST", online = false },
        { name = "Stray Pugsley", group = 5, class = "MAGE" },
    }
end
SetRaid(Rows())
Changed()
check(#Group.people == 4, "everyone in the raid")
local b, s = Has("Bingo Heeler"), Has("Stray Pugsley")
check(b and b.group == 2 and b.class == "PRIEST" and b.online == false, "group, class and offline")
check(s and s.group == 5 and s.online == true, "someone outside the guild, in group 5")

-- A fight: the game hides the names. The list stays.
FAKE.hideNames, FAKE.combat = true, true
Changed()
check(#Group.people == 4 and Has("Bluey Heeler"), "names hidden in a fight: the list stays up")
Tick(60)
check(#Group.people == 4, "and stays through the whole fight")
local rows = Rows()
rows[5] = { name = "Chilli Heeler", group = 2, class = "MAGE" }
SetRaid(rows)
Changed()
check(not Has("Chilli Heeler"), "someone joining mid-fight can't be read yet")
FAKE.hideNames, FAKE.combat = false, false
FireEvent("PLAYER_REGEN_ENABLED")
Tick(1)
check(Has("Chilli Heeler") ~= nil, "they show when the fight ends")

-- A /reload in a fight: nothing to keep, so say we're reading.
FAKE.hideNames, FAKE.combat = true, true
Group.people = {}
Changed()
check(#Group.people == 0 and Group.unread, "a reload mid-fight: nobody yet, and it says why")
FAKE.hideNames, FAKE.combat = false, false
Tick(4)
check(#Group.people == 5 and not Group.unread, "it tries again by itself")

-- One name that never loads doesn't keep new people out for good.
rows = Rows()
rows[1].hidden, rows[2].hidden = true, true
rows[5] = { name = "Bandit Heeler", group = 3, class = "ROGUE" }
SetRaid(rows)
Changed()
check(not Has("Bandit Heeler") and Has("Bluey Heeler"), "names missing: the full list stays at first")
Tick(60)
check(Has("Bandit Heeler") ~= nil and #Group.people == 3, "after enough tries it shows everyone it can")

-- Every other answer hidden too: no errors, and the list isn't wiped.
SetRaid(Rows())
Changed()
for _, fn in ipairs({ "IsInRaid", "IsInGroup", "GetNumGroupMembers", "GetRaidRosterInfo", "UnitClass" }) do
    local real = _G[fn]
    _G[fn] = function() local x = Secret() return x, x, x, x, x, x, x, x end
    Changed()
    check(#Group.people == 4 and #ERRORS == 0, fn .. " hidden: the list stays (" .. (ERRORS[1] or "no errors") .. ")")
    _G[fn] = real
end

-- Only first names given: matched to the guild roster, so loot adds up under one name.
FAKE.firstOnly = true
Changed()
check(Has("Bluey Heeler") and Has("Bingo Heeler") and Has("Ned Jones"), "first names are matched to guildies")
check(Has("Stray") ~= nil, "a stranger keeps the first name")
FAKE.roster[#FAKE.roster + 1] = { "Bluey Barker", "Member", 3, 20, "Mage", "Durotar", "", "", true, 0, "MAGE" }
Changed()
check(Has("Bluey Heeler") ~= nil, "two guildies called Bluey: the class decides")
FAKE.roster[#FAKE.roster] = { "Bluey Barker", "Member", 3, 20, "Warrior", "Durotar", "", "", true, 0, "WARRIOR" }
Changed()
check(Has("Bluey") ~= nil and not Has("Bluey Barker"), "same class too: no guessing")
FAKE.firstOnly = nil

-- Leaving the raid empties the list; a party counts as group 1.
SetRaid(nil)
Changed()
check(#Group.people == 0, "left the raid")
FAKE.party, FAKE.group = { "Bluey Heeler" }, 2
UnitIsConnected = function() return true end
Changed()
check(#Group.people == 2 and Has("Ned Jones") and Has("Bluey Heeler").group == 1, "a party shows as group 1")

check(#ERRORS == 0, "no errors (" .. (ERRORS[1] or "none") .. ")")
