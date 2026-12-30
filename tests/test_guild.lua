-- The loot totals: a guildie's number is gold, everyone else's grey.
DivvyDB = nil
local ns = LoadAddon("Divvy", "Divvy")
FireEvent("PLAYER_ENTERING_WORLD")
Tick(1)
SlashCmdList.DIVVY("")
SetRaid({ { name = "Bluey Heeler", group = 1, class = "WARRIOR" }, { name = "Chilli Heeler", group = 1, class = "MAGE" },
    { name = "Sam Stranger", group = 1, class = "MAGE" } })
FireEvent("GROUP_ROSTER_UPDATE")
Tick(1)
local function Is(name, colour)
    local r = find(function(o) return o.rank and o.who == name and o:IsVisible() end)
    return r ~= nil and r.rank._text:find(colour, 1, true) == 1
end
local function Roster() FireEvent("GUILD_ROSTER_UPDATE"); Tick(2) end

check(Is("Bluey Heeler", ns.GREY), "grey until the guild roster has loaded")
Roster()
check(Is("Bluey Heeler", ns.GOLD), "a guildie is gold as soon as it has")
check(Is("Chilli Heeler", ns.GOLD), "also when the roster writes the realm after the name")
check(Is("Sam Stranger", ns.GREY), "someone from outside the guild is grey")

local real = GetGuildRosterInfo
GetGuildRosterInfo = function() end
Roster()
check(Is("Bluey Heeler", ns.GOLD), "names the game hides don't turn anyone grey")
GetGuildRosterInfo = real

local bluey = table.remove(FAKE.roster, 2)
Roster()
check(Is("Bluey Heeler", ns.GREY) and Is("Chilli Heeler", ns.GOLD), "left the guild: grey again")
FAKE.roster[#FAKE.roster + 1] = bluey
Roster()
check(Is("Bluey Heeler", ns.GOLD), "joined: gold")
FAKE.guild = nil
Roster()
check(Is("Bluey Heeler", ns.GREY), "not in a guild: nobody is gold")
