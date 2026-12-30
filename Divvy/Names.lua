-- Names. On Forever every character has a first name and a surname ("Ned Jones"), and the game writes
-- it differently in different places: UnitName gives the surname where the realm usually goes, other
-- places add a sub-realm ("Ned Jones-SERVER1Realm1PvE") or a dash ("Ned-Jones"), and some only give the
-- first name. A player's loot has to add up from week to week, so everyone is kept under the plain
-- "First Surname".
local ADDON, ns = ...
local Public = ns.Public

local Names = {}
ns.Names = Names

-- Forever's realm names have digits in them; surnames never do.
local function IsRealm(s)
    return s:find("%d") ~= nil
        or (GetNormalizedRealmName ~= nil and s == GetNormalizedRealmName())
        or (GetRealmName ~= nil and s == GetRealmName())
end

-- Any way the game writes a name -> "First Surname" (or just "First" when that's all it gave).
function Names.Key(name)
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return nil end
    local base, tail = name:match("^(.-)%-([^%-]+)$")
    if base and base ~= "" and IsRealm(tail) then name = base end
    local first, second = name:match("^([^%s%-]+)%-([^%s%-]+)$")
    if first then name = first .. " " .. second end
    return name
end

local function Whole(key) return key ~= nil and key:find(" ", 1, true) ~= nil end

local function UnitKey(unit)
    local name, second = UnitName(unit)
    name, second = Names.Key(Public(name, "string")), Public(second, "string")
    if name and not Whole(name) and second and second ~= "" and not IsRealm(second) then
        return name .. " " .. second
    end
    return name
end

-- The one guildie with this first name and class (just the first name when the class isn't known), or nil.
local function FromGuild(first, class)
    if not (IsInGuild and GetNumGuildMembers and GetGuildRosterInfo) or not ns.IsTrue(IsInGuild()) then return nil end
    local want = first:lower()
    local any, nAny, same, nSame = nil, 0, nil, 0
    for i = 1, Public((GetNumGuildMembers()), "number") or 0 do
        local name, _, _, _, _, _, _, _, _, _, file = GetGuildRosterInfo(i)
        local key = Names.Key(Public(name, "string"))
        if Whole(key) and key:match("^(%S+)"):lower() == want then
            any, nAny = key, nAny + 1
            if class and Public(file, "string") == class then same, nSame = key, nSame + 1 end
        end
    end
    if class then return nSame == 1 and same or nil end
    return nAny == 1 and any or nil
end

-- Everyone in the guild now, by name. The game sends the roster often, so it's only read again shortly after it
-- does, and "GUILD" fires only when someone joined or left.
local guild = {}
local function ReadGuild()
    if not (IsInGuild and GetNumGuildMembers and GetGuildRosterInfo) then return end
    local inOne = Public(IsInGuild(), "boolean")
    local n = Public((GetNumGuildMembers()), "number") or 0
    if inOne == nil or inOne and n == 0 then return end      -- hidden, or not loaded yet: what we had stands
    local now, all, changed = {}, true, false
    for i = 1, inOne and n or 0 do
        local key = Names.Key(Public((GetGuildRosterInfo(i)), "string"))
        if key then now[key] = true else all = false end
    end
    if not all then for key in pairs(guild) do now[key] = true end end      -- some were hidden: nobody is dropped
    for key in pairs(now) do changed = changed or not guild[key] end
    for key in pairs(guild) do changed = changed or not now[key] end
    guild = now
    if changed then ns.Fire("GUILD") end
end
local queued = false
ns.OnEvent("GUILD_ROSTER_UPDATE", function()
    if queued then return end
    queued = true
    C_Timer.After(1, function() queued = false; ns.Safe(ReadGuild) end)
end)

-- Are they in my guild now?
function Names.InGuild(name) return (ns.testGuild or guild)[name] == true end

-- A group member's name: from the unit, else from the raid screen's own row (rosterName). nil when the game won't say (hidden in a fight, or not loaded).
-- When the game only gave a first name the second result is true, and the third is the one guildie it fits, if any:
-- only a guess, as the rest may still be loading.
function Names.Of(unit, rosterName, class)
    local a = UnitKey(unit)
    if Whole(a) then return a end
    local b = Names.Key(Public(rosterName, "string"))
    if Whole(b) then return b end
    local first = a or b
    if not first then return nil end
    return first, true, FromGuild(first, class)
end

-- My own character's name (nil until the game gives all of it).
local me
function Names.Me()
    if not me then
        local name, _, guess = Names.Of("player")
        if guess or Whole(name) then me = guess or name end
    end
    return me
end
