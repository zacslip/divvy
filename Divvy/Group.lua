-- Who's in the raid and in which group, from the game's own raid roster. Fires "GROUP" when it changes.
--
-- In a fight the game can hide names from addons. When any can't be read, the last full list stays up
-- and it's read again when the fight ends, so the raid never disappears off the window mid-pull.
local ADDON, ns = ...
local Public = ns.Public

local Group = {}
ns.Group = Group

-- { name, class, group = 1-8, online, role, there = in the raid I'm inside (nil: can't tell),
--   unsure = true while the rest of their name may still be loading }, by group
Group.people = {}
Group.inside = nil               -- the raid I was inside when the list was read
Group.unread = false             -- true while nobody could be read yet
Group.raid = false               -- a raid group (not a party)

local RETRY, RETRY_MAX = 3, 10   -- seconds between tries while names are still loading, and how many
local SETTLE = 25                -- how long a name may be only part of it before it's taken as it is

local function Class(unit, file)
    file = Public(file, "string")
    if file then return file end
    local _, c = UnitClass(unit)
    return Public(c, "string")
end

-- The role they're set to in the game: "TANK", "HEALER" or "DAMAGER", or nil when none is set. While the game
-- hides it, what it was before.
local function Role(unit, name)
    if not UnitGroupRolesAssigned then return nil end
    local role = UnitGroupRolesAssigned(unit)        -- may be hidden: only Public and issecretvalue may look at it
    if issecretvalue and issecretvalue(role) then
        for _, p in ipairs(Group.people) do if p.name == name then return p.role end end
        return nil
    end
    role = Public(role, "string")
    return role ~= "NONE" and role or nil
end

-- Are they in the raid I'm inside, not offline or still in town? nil when I'm not inside or the game won't say.
-- mine = my own zone as the raid screen writes it.
local function There(unit, name, zone, online, mine)
    local inside = ns.Session.Inside()
    if not inside then return nil end
    if Public(online, "boolean") == false then return false end
    if UnitIsVisible and ns.IsTrue(UnitIsVisible(unit)) then return true end
    zone = Public(zone, "string")
    if zone and zone ~= "" then return zone == inside or zone == mine or zone == Public(GetRealZoneText(), "string") end
    for _, p in ipairs(Group.people) do if p.name == name then return p.there end end
end

-- When a first name was first seen without the rest, and which of them the read going on has seen.
local since, seen = {}, {}
local function Loading(first)
    since[first], seen[first] = since[first] or GetTime(), true
    return GetTime() - since[first] < SETTLE
end

-- One member, or nil when their name can't be read. The second result: only a first name was found.
local function Member(unit, group, rosterName, file, online, zone, mine)
    local class = Class(unit, file)
    local name, partial, guess = ns.Names.Of(unit, rosterName, class)
    if not name then return nil end
    local unsure = partial and Loading(name) or nil
    if guess and not unsure then name = guess end        -- the rest had time to load: it's the guildie
    -- Offline only when the game says so: a hidden answer isn't a "no".
    return { name = name, class = class, group = group, online = Public(online, "boolean") ~= false,
        role = Role(unit, name), there = There(unit, name, zone, online, mine), unsure = unsure }, partial
end

-- Returns the list, whether every name could be read, and whether any is only a first name.
local function Read()
    local list, all, partial = {}, true, false
    local function Put(m, part)
        if m then list[#list + 1] = m else all = false end
        partial = partial or part == true
    end
    local raid, group, n = Public(IsInRaid(), "boolean"), Public(IsInGroup(), "boolean"), Public(GetNumGroupMembers(), "number")
    if raid == nil or group == nil or n == nil then return list, false, false end    -- the game won't say
    Group.raid = raid
    if raid then
        local mine
        for i = 1, n do
            if UnitIsUnit and ns.IsTrue(UnitIsUnit("raid" .. i, "player")) then mine = Public((select(7, GetRaidRosterInfo(i))), "string") end
        end
        for i = 1, n do
            local name, _, sub, _, _, file, zone, online = GetRaidRosterInfo(i)
            sub = Public(sub, "number")
            if sub then Put(Member("raid" .. i, sub, name, file, online, zone, mine)) else all = false end
        end
    elseif group then
        Put(Member("player", 1))
        for i = 1, n - 1 do
            local unit = "party" .. i
            Put(Member(unit, 1, nil, nil, UnitIsConnected and UnitIsConnected(unit)))
        end
    end
    return list, all, partial
end

local tries, timer = 0, nil

function Group.Scan()
    if ns.testPeople then
        Group.people, Group.unread, Group.raid = ns.testPeople, false, true
        ns.Fire("GROUP")
        return
    end
    wipe(seen)
    local list, all, partial = Read()
    -- Loaded or gone: their wait starts afresh next time.
    if all then for first in pairs(since) do if not seen[first] then since[first] = nil end end end
    -- A read with names missing only replaces the list when it's no shorter, or when a name still won't
    -- load after all the tries (so one stuck name can't keep new people off the window).
    local stuck = tries >= RETRY_MAX and #list > 0 and not InCombatLockdown()
    if all or #list >= #Group.people or stuck then Group.people, Group.inside = list, ns.Session.Inside() end
    Group.unread = not all and #Group.people == 0
    if all and not partial then
        tries = 0
    elseif tries < RETRY_MAX and not timer then
        tries = tries + 1
        timer = C_Timer.NewTimer(RETRY, function() timer = nil; ns.Safe(Group.Scan) end)
    end
    ns.Fire("GROUP")
end

-- People joining a raid send a burst of these: one read shortly after, not one each.
local queued = false
local function Later()
    if queued then return end
    queued = true
    C_Timer.After(0.3, function() queued = false; ns.Safe(Group.Scan) end)
end
local function Fresh() tries = 0; Later() end

ns.OnEvent("GROUP_ROSTER_UPDATE", Fresh)
ns.OnEvent("PLAYER_ROLES_ASSIGNED", Fresh)
ns.OnEvent("PLAYER_REGEN_ENABLED", Fresh)
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
    -- Surnames may need the guild roster (Names.lua): ask the game for it.
    if C_GuildInfo and C_GuildInfo.GuildRoster and ns.IsTrue(IsInGuild()) then C_GuildInfo.GuildRoster() end
    Fresh()
end)
