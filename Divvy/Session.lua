-- Notices raiding: while I'm inside a raid with a raid group, keeps today's session of that raid going
-- (or starts one), notes who's in it, and reads the raid's lockout ID. It never counts loot by itself.
local ADDON, ns = ...
local Public, Loot = ns.Public, ns.Loot

local Session = {}
ns.Session = Session

-- The raid I'm inside: its name and instance ID, or nil.
local function Where()
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    name = Public(name, "string")
    if Public(kind, "string") ~= "raid" or not name or name == "" then return nil end
    return name, Public(id, "number")
end
function Session.Inside() return (Where()) end

local function Start(raid, li)
    local list, now = Loot.Sessions(), GetServerTime()
    -- Forget looks inside that came to nothing. Raids are kept for good: History has all-time totals.
    for i = #list, 1, -1 do
        local s = list[i]
        if now - s.lt > Loot.GAP and not s.b and #s.e == 0 then table.remove(list, i) end
    end
    local s = { id = Loot.NewId(), r = raid, at = now, lt = now, me = ns.Names.Me(), li = li,
        p = {}, sg = {}, rl = {}, e = {} }
    list[#list + 1] = s
    return s
end

-- The session of this raid still going: the same week and my same character, within the gap.
local function Going(raid)
    local now, me, list = GetServerTime(), ns.Names.Me(), Loot.Sessions()
    for i = #list, 1, -1 do
        local s = list[i]
        if s.r == raid and now - s.lt <= Loot.GAP and Loot.Week(s.at) == Loot.Week(now)
            and (not me or not s.me or s.me == me) then
            return s
        end
    end
end

-- Someone first saved by first name only: once the rest loads, everything of theirs moves to the full name.
local function FullNames(s)
    local by, clash = {}, {}
    for _, p in ipairs(ns.Group.people) do
        local first = p.name:match("^(%S+)")
        if by[first] then clash[first] = true end
        by[first] = p
    end
    for first, p in pairs(by) do
        if not clash[first] and p.name ~= first and not p.unsure then
            local function Same(class) return not class or class == "" or not p.class or class == p.class end
            if s.p[first] and Same(s.p[first]) then
                s.p[first], s.sg[first] = nil, nil
                if s.rl then s.rl[first] = nil end
            end
            for _, x in ipairs(s.e) do
                if x.w == first and Same(x.c) then x.w, x.c = p.name, p.class or x.c end
                if x.r == first and not x.q and Same(x.rc) then x.r, x.rc = p.name, p.class or x.rc end
            end
        end
    end
end

-- I'm here now. boss = true when a boss was just pulled. Returns the session, or nil outside a raid.
function Session.Touch(boss)
    if ns.testDB then return nil end
    local raid = Where()
    if not raid or not ns.IsTrue(IsInRaid()) then return nil end
    local s = Going(raid)
    local new = s == nil
    s = s or Start(raid)
    s.lt = GetServerTime()
    s.b = s.b or boss or nil
    s.me = s.me or ns.Names.Me()
    s.sg, s.rl = s.sg or {}, s.rl or {}  -- (raids from before these were kept)
    for _, p in ipairs(ns.Group.people) do
        -- Not whoever is offline or never came in, nor a name that's still loading.
        if p.there ~= false and not p.unsure then
            s.p[p.name], s.sg[p.name] = p.class or s.p[p.name] or "", p.group
            s.rl[p.name] = p.role or s.rl[p.name]
        end
    end
    FullNames(s)
    if new then ns.Fire("RAID"); ns.Fire("LOOT") end
    return s
end

-- The game's saved-raids list has this raid's lockout ID once a boss is down.
local function Loose(s) return (s:lower():gsub("^the%s+", ""):gsub("[^%w]", "")) end
local function ReadLockout()
    local s = Session.Touch()
    if not s then return end
    local raid, id = Where()
    for i = 1, Public(GetNumSavedInstances(), "number") or 0 do
        local name, li, _, _, locked, _, _, _, _, _, _, _, _, inst = GetSavedInstanceInfo(i)
        name, li, inst = Public(name, "string"), Public(li, "number"), Public(inst, "number")
        if li and li > 0 and ns.IsTrue(locked) and ((id and inst == id) or (name and Loose(name) == Loose(raid))) then
            if s.li and s.li ~= li then
                -- The same raid on another lockout, straight after the first: a session of its own.
                s = Start(raid, li)
                Session.Touch()
            end
            s.li = li
            ns.Fire("LOOT")
            return
        end
    end
end

local function Ask() if RequestRaidInfo and Where() then RequestRaidInfo() end end
local function After(sec, fn) C_Timer.After(sec, function() ns.Safe(fn) end) end

ns.Listen("GROUP", function() Session.Touch() end)
ns.Listen("LOADED", function()
    -- Reads the raid again too: who has come in since. (The "GROUP" that follows touches the session.)
    C_Timer.NewTicker(60, function() if not ns.testDB and Where() then ns.Safe(ns.Group.Scan) end end)
end)
ns.OnEvent("PLAYER_ENTERING_WORLD", function() After(2, ns.Group.Scan); After(5, Ask) end)
ns.OnEvent("ENCOUNTER_START", function() Session.Touch(true) end)
ns.OnEvent("ENCOUNTER_END", function() Session.Touch(true); After(5, Ask) end)
ns.OnEvent("UPDATE_INSTANCE_INFO", ReadLockout)
