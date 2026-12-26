-- Who's in the raid and in which group, from the game's own raid roster. Fires "GROUP" when it changes.
--
-- In a fight the game can hide names from addons. When any can't be read, the last full list stays up
-- and it's read again when the fight ends, so the raid never disappears off the window mid-pull.
local ADDON, ns = ...
local Public = ns.Public

local Group = {}
ns.Group = Group

Group.people = {}                -- { name, class, group = 1-8, online, role }, by group
Group.unread = false             -- true while nobody could be read yet
Group.raid = false               -- a raid group (not a party)

local RETRY, RETRY_MAX = 3, 10   -- seconds between tries while names are still loading, and how many

local function Class(unit, file)
    file = Public(file, "string")
    if file then return file end
    local _, c = UnitClass(unit)
    return Public(c, "string")
end

-- The role they're set to in the game: "TANK", "HEALER" or "DAMAGER", or nil when none is set. While the game
-- hides it, what it was before.
local function Role(unit, name)
    local role = Public(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or "NONE", "string")
    if role then return role ~= "NONE" and role or nil end
    for _, p in ipairs(Group.people) do if p.name == name then return p.role end end
end

-- One member, or nil when their name can't be read. The second result: only a first name was found.
local function Member(unit, group, rosterName, file, online)
    local class = Class(unit, file)
    local name, partial = ns.Names.Of(unit, rosterName, class)
    if not name then return nil end
    -- Offline only when the game says so: a hidden answer isn't a "no".
    return { name = name, class = class, group = group, online = Public(online, "boolean") ~= false,
        role = Role(unit, name) }, partial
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
        for i = 1, n do
            local name, _, sub, _, _, file, _, online = GetRaidRosterInfo(i)
            sub = Public(sub, "number")
            if sub then Put(Member("raid" .. i, sub, name, file, online)) else all = false end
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
    local list, all, partial = Read()
    -- A read with names missing only replaces the list when it's no shorter, or when a name still won't
    -- load after all the tries (so one stuck name can't keep new people off the window).
    local stuck = tries >= RETRY_MAX and #list > 0 and not InCombatLockdown()
    if all or #list >= #Group.people or stuck then Group.people = list end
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
