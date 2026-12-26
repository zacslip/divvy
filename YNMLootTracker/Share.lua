-- Shares the count between the guild's officers, so loot from another officer's raid shows here too.
-- The only file that sends or receives anything (test_rules).
--
-- * Hidden addon messages on the officer channel: the game itself only lets ranks with officer chat send
--   or read them. Nothing is ever typed in chat, and nothing goes to anyone else.
-- * Only raids with loot counted in them, from this week and last, and only within the guild they were
--   counted in.
-- * Everyone keeps every session and every +1 by its ID. Copies only ever add up (a taken-back +1 stays,
--   marked), so the order they arrive in, or getting one twice, never matters.
-- * At login we say what we have as a checksum (Q). Someone whose differs sends all they have (R ... F);
--   whoever still has something more after that sends theirs. It stops once the checksums match.
-- * Messages wait while the game blocks them (boss fights), one a second, a fresh +1 first.
local ADDON, ns = ...
local Public, Loot, Names, L = ns.Public, ns.Loot, ns.Names, ns.L

local Share = {}
ns.Share = Share

Share.PREFIX = "YNMLoot1"        -- the 1 is the message format: a new format gets a new prefix
local CHANNEL, MAX = "OFFICER", 250
-- The order never changes: a class travels as its place in this list.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CLASS_NO = {}
for i, c in ipairs(CLASSES) do CLASS_NO[c] = i end

local fresh, copies = {}, {}     -- messages waiting: news, and full copies behind it
local told = {}                  -- session ID -> what we last sent of it
local works, refused             -- a message (ours or someone's) came through / the game refused ours

local function Guild()
    if not ns.IsTrue(IsInGuild()) then return nil end
    return Public((GetGuildInfo("player")), "string")
end
-- For a new session: the guild it belongs to, "" for none, nil when the game hasn't said yet.
function Share.GuildNow() return Guild() or (not ns.IsTrue(IsInGuild()) and "" or nil) end

---------------------------------------------------------------------------------------------------
-- Sending

local function Locked()
    local f = C_ChatInfo.InChatMessagingLockdown
    return f ~= nil and ns.IsTrue(f())
end

function Share.Raw(text) return C_ChatInfo.SendAddonMessage(Share.PREFIX, text, CHANNEL) end

local running = false
local function Pump()
    local list = #fresh > 0 and fresh or copies
    if #list == 0 then running = false return end
    C_Timer.After(1, function() ns.Safe(Pump) end)
    if Locked() then return end
    if not Guild() then wipe(fresh); wipe(copies) return end
    local result = Public(Share.Raw(list[1]), "number") or 0
    if result == 3 or result == 8 or result == 11 then return end     -- too fast, or a boss fight: try again
    table.remove(list, 1)
    refused = result ~= 0
end
local function Send(list, ...)
    list[#list + 1] = table.concat({ ... }, "\t")
    if not running then
        running = true
        C_Timer.After(0, function() ns.Safe(Pump) end)
    end
end

-- Pieces joined with ";" into as few messages as they fit in.
local function SendPieces(list, kind, id, pieces)
    local text
    for _, p in ipairs(pieces) do
        if text and #kind + #id + #text + #p + 3 > MAX then Send(list, kind, id, text); text = nil end
        text = text and (text .. ";" .. p) or p
    end
    if text then Send(list, kind, id, text) end
end

local function Entry(x)
    return table.concat({ x.k, x.w, CLASS_NO[x.c] or 0, x.t, x.by or "", x.d and 1 or 0, x.i or 0 }, ":")
end
local function Session(list, s)
    Send(list, "S", s.id, s.r, s.at, s.lt, s.li or 0, s.b and 1 or 0)
    local people = {}
    for name, class in pairs(s.p) do people[#people + 1] = name .. ":" .. (CLASS_NO[class] or 0) end
    table.sort(people)
    SendPieces(list, "P", s.id, people)
end

local function State(s)
    local n = 0
    for _ in pairs(s.p) do n = n + 1 end
    return n .. "|" .. tostring(s.li) .. "|" .. tostring(s.b)
end
-- May this session go out? (ns.testDB: a test raid, never.)
local function Mine(s)
    if ns.testDB or #s.e == 0 then return false end
    local g = Guild()
    if s.g == nil then s.g = g end
    return g ~= nil and s.g == g
end

-- News: a +1 or -1 (x), or something new about a session.
ns.Listen("SHARE", function(s, x)
    if not Mine(s) then return end
    if told[s.id] ~= State(s) then
        told[s.id] = State(s)
        Session(fresh, s)
    end
    if x then Send(fresh, "E", s.id, Entry(x)) end
end)

---------------------------------------------------------------------------------------------------
-- Catching up

local function Sessions()
    local out, from = {}, Loot.Week() - 1
    if ns.testDB then return out end
    for _, s in ipairs(ns.db.sessions) do
        if Loot.Week(s.at) >= from and Mine(s) then out[#out + 1] = s end
    end
    return out
end

-- What we have, as a count and a checksum that doesn't depend on the order.
function Share.Digest()
    local n, sum = 0, 0
    local function Take(...)
        local h = 7
        for c in table.concat({ ... }, "|"):gmatch(".") do h = (h * 31 + c:byte()) % 16777213 end
        n, sum = n + 1, (sum + h) % 16777213
    end
    for _, s in ipairs(Sessions()) do
        Take(s.id, s.li or 0, s.b and 1 or 0)
        for name in pairs(s.p) do Take(s.id, name) end
        for _, x in ipairs(s.e) do Take(s.id, x.k, x.d and 1 or 0) end
    end
    return n .. ":" .. sum
end

local plan, sentAll              -- a full copy waiting its turn; the checksum we last sent one at
local function SendAll()
    local digest = Share.Digest()
    sentAll = digest
    wipe(copies)
    Send(copies, "R", digest)
    for _, s in ipairs(Sessions()) do
        Session(copies, s)
        local pieces = {}
        for _, x in ipairs(s.e) do pieces[#pieces + 1] = Entry(x) end
        SendPieces(copies, "E", s.id, pieces)
    end
    Send(copies, "F", digest)
end
-- After a random wait, so that when several of us have the same, only the first one sends it.
local function PlanAll()
    if plan then return end
    plan = {}
    local mine = plan
    C_Timer.After(2 + math.random() * 10, function()
        if plan ~= mine then return end
        plan = nil
        ns.Safe(SendAll)
    end)
end

local asked = false
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
    if asked then return end
    asked = true
    C_ChatInfo.RegisterAddonMessagePrefix(Share.PREFIX)
    C_Timer.After(10, function() ns.Safe(function() if Guild() then Send(fresh, "Q", Share.Digest()) end end) end)
end)

---------------------------------------------------------------------------------------------------
-- Receiving. Nothing in a message is trusted: every part is checked, and junk is dropped.

local function Num(v, lo, hi)
    v = tonumber(v)
    return v and v >= lo and v <= hi and v == math.floor(v) and v or nil
end
local function Name(v)
    if type(v) ~= "string" or #v < 2 or #v > 48 or v:find("[|%c]") then return nil end
    return Names.Key(v)
end
local function Id(v) return type(v) == "string" and v:match("^%d+%-%d+$") and #v <= 30 and v or nil end
-- (15 days: this week and last, never older.)
local function Time(v) return Num(v, GetServerTime() - 15 * 86400, GetServerTime() + 600) end

local function Find(id)
    for _, s in ipairs(ns.db.sessions) do if s.id == id then return s end end
end

local MAX_SESSIONS, MAX_PEOPLE, MAX_LOOT = 1000, 120, 500
local take = {}
function take.S(id, raid, at, lt, li, b)
    id, at, lt, li = Id(id), Time(at), Time(lt), Num(li, 0, 2 ^ 53 - 1)
    if not id or not at or not lt or lt < at or not li then return end
    if type(raid) ~= "string" or raid == "" or #raid > 60 or raid:find("[|%c]") then return end
    local s = Find(id)
    if not s then
        if #ns.db.sessions >= MAX_SESSIONS then return end
        s = { id = id, r = raid, at = at, lt = lt, g = Guild(), p = {}, e = {} }
        table.insert(ns.db.sessions, s)
    end
    if s.g ~= Guild() then return end
    -- When someone was last there only matters for my own session, and I know that best.
    if not s.mine then s.lt = math.max(s.lt, lt) end
    s.li = s.li or (li > 0 and li or nil)
    s.b = s.b or b == "1" or nil
end
function take.P(id, list)
    local s = Id(id) and Find(id)
    if not s or s.g ~= Guild() or type(list) ~= "string" then return end
    local n = 0
    for _ in pairs(s.p) do n = n + 1 end
    for name, class in list:gmatch("([^:;]+):(%d+)") do
        name = Name(name)
        if name and (s.p[name] or n < MAX_PEOPLE) then
            if not s.p[name] then n = n + 1 end
            if not s.p[name] or s.p[name] == "" then s.p[name] = CLASSES[tonumber(class)] or "" end
        end
    end
end
function take.E(id, list)
    local s = Id(id) and Find(id)
    if not s or s.g ~= Guild() or type(list) ~= "string" then return end
    for k, w, class, t, by, d, item in list:gmatch("([^:;]+):([^:;]+):(%d+):(%d+):([^:;]*):([01]):(%d+)") do
        local have
        for _, x in ipairs(s.e) do if x.k == k then have = x end end
        w, t, item = Name(w), Time(t), Num(item, 1, 2 ^ 31)
        if have then
            have.d = have.d or d == "1" or nil
        elseif Id(k) and w and t and #s.e < MAX_LOOT then
            local x = { k = k, w = w, c = CLASSES[tonumber(class)] or "", t = t, i = item, by = Name(by), d = d == "1" or nil }
            table.insert(s.e, x)
            if not x.d then ns.Fire("ADDED", s, x) end
            table.sort(s.e, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.k < b.k end)
        end
    end
end
function take.Q(digest) if digest ~= Share.Digest() then PlanAll() end end
function take.R(digest) if digest == Share.Digest() then plan = nil end end
function take.F(digest)
    local mine = Share.Digest()
    if digest ~= mine and mine ~= "0:0" and mine ~= sentAll then PlanAll() end
end

function Share.Receive(prefix, text, channel, sender)
    prefix, text = Public(prefix, "string"), Public(text, "string")
    if prefix ~= Share.PREFIX or not text or Public(channel, "string") ~= CHANNEL then return end
    if not works then works = true; ns.Fire("LOOT") end
    sender = Names.Key(Public(sender, "string"))
    if not sender or sender == Names.Me() or not Guild() then return end
    local kind, a, b, c, d, e, f = strsplit("\t", text)
    if not take[kind] then return end
    take[kind](a, b, c, d, e, f)
    if #kind == 1 and ("SPE"):find(kind, 1, true) then ns.Fire("LOOT") end
end
ns.OnEvent("CHAT_MSG_ADDON", Share.Receive)

-- For the window: is the count shared?
function Share.Status()
    if ns.testDB then return L.SHARE_TEST end
    if not Guild() then return L.SHARE_NO_GUILD end
    if works then return L.SHARE_ON end
    if refused then return L.SHARE_OFF end
    return L.SHARE_WAIT
end
