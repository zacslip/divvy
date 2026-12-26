-- Shares the count between the guild's officers, so loot from another officer's raid shows here too.
-- The only file that sends or receives anything (test_rules).
--
-- * Hidden addon messages on the officer channel: the game itself only lets ranks with officer chat send
--   or read them. Nothing is ever typed in chat, and nothing goes to anyone else.
-- * Only raids a boss was pulled in (or with loot), and only within the guild they were recorded in.
-- * Everyone keeps every session and every piece by its ID, with the time of its last change: the latest one
--   wins everywhere, so the order they arrive in, or getting one twice, never matters.
-- * At login we say what we have as a checksum for each week (Q). Someone whose differs for a week sends that
--   week (R ... F); whoever still has something more after that sends theirs. It stops once they match.
-- * Messages wait while the game blocks them (boss fights), one a second, a fresh click first.
local ADDON, ns = ...
local Public, Loot, Names, L = ns.Public, ns.Loot, ns.Names, ns.L

local Share = {}
ns.Share = Share

Share.PREFIX = "GSwag1"        -- the 1 is the message format: a new format gets a new prefix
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
local due, SendWeek = {}, nil    -- weeks to send a full copy of, latest first (below)
local function Pump()
    if #fresh == 0 and #copies == 0 and #due > 0 then SendWeek(table.remove(due, 1)) end
    local list = #fresh > 0 and fresh or copies
    if #list == 0 then running = false return end
    C_Timer.After(1, function() ns.Safe(Pump) end)
    if Locked() then return end
    if not Guild() then wipe(fresh); wipe(copies); wipe(due) return end
    local result = Public(Share.Raw(list[1]), "number") or 0
    if result == 3 or result == 8 or result == 11 then return end     -- too fast, or a boss fight: try again
    table.remove(list, 1)
    refused = result ~= 0
end
local function Run()
    if running then return end
    running = true
    C_Timer.After(0, function() ns.Safe(Pump) end)
end
local function Send(list, ...)
    list[#list + 1] = table.concat({ ... }, "\t")
    Run()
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

local STATE = { u = true, a = true, x = true }
local function Entry(x)
    return table.concat({ x.k, x.a, x.t, x.m, x.i or 0, x.r or "", CLASS_NO[x.rc] or 0, x.w or "", CLASS_NO[x.c] or 0,
        x.o and 1 or 0, x.by or "" }, ":")
end
local function Session(list, s)
    Send(list, "S", s.id, s.r, s.at, s.lt, s.li or 0, s.b and 1 or 0, s.me or "")
    local people = {}
    for name, class in pairs(s.p) do people[#people + 1] = name .. ":" .. (CLASS_NO[class] or 0) .. ":" .. (s.sg and s.sg[name] or 0) end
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
    if ns.testDB or not (s.b or #s.e > 0) then return false end
    local g = Guild()
    if s.g == nil then s.g = g end
    return g ~= nil and s.g == g
end

-- News: a changed piece of loot (x), or something new about a session.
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

-- The sessions to share, by week.
local function Weeks()
    local out, from = {}, Loot.Week() - Loot.KEEP
    if ns.testDB then return out end
    for _, s in ipairs(ns.db.sessions) do
        local wk = Loot.Week(s.at)
        if wk >= from and Mine(s) then
            out[wk] = out[wk] or {}
            table.insert(out[wk], s)
        end
    end
    return out
end

-- What we have of a week, as a count and a checksum that doesn't depend on the order.
local NOTHING = "0:0"
local function Digest(list)
    local n, sum = 0, 0
    local function Take(...)
        local h = 7
        for c in table.concat({ ... }, "|"):gmatch(".") do h = (h * 31 + c:byte()) % 16777213 end
        n, sum = n + 1, (sum + h) % 16777213
    end
    for _, s in ipairs(list or {}) do
        Take(s.id, s.li or 0, s.b and 1 or 0)
        for name in pairs(s.p) do Take(s.id, name) end
        for _, x in ipairs(s.e) do Take(s.id, x.k, x.m, x.a, x.w or "", x.o and 1 or 0) end
    end
    return n .. ":" .. sum
end
function Share.Digest(wk) return Digest(Weeks()[wk or Loot.Week()]) end

local plans, sentWeek = {}, {}   -- by week: a copy waiting its turn; the checksum we last sent one at
function SendWeek(wk)
    if ns.testDB then return end
    local list = Weeks()[wk]
    local digest = Digest(list)
    sentWeek[wk] = digest
    Send(copies, "R", wk, digest)
    for _, s in ipairs(list or {}) do
        Session(copies, s)
        local pieces = {}
        for _, x in ipairs(s.e) do pieces[#pieces + 1] = Entry(x) end
        SendPieces(copies, "E", s.id, pieces)
    end
    Send(copies, "F", wk, digest)
end
-- After a random wait, so that when several of us have the same, only the first one sends it.
local function PlanWeek(wk)
    if plans[wk] then return end
    for _, w in ipairs(due) do if w == wk then return end end
    local mine = {}
    plans[wk] = mine
    C_Timer.After(2 + math.random() * 10, function()
        if plans[wk] ~= mine then return end
        plans[wk] = nil
        due[#due + 1] = wk
        table.sort(due, function(a, b) return a > b end)
        Run()
    end)
end

-- "I have this": the checksum of each week, a few weeks to a message. Weeks left out are ones we have nothing of.
local function Ask()
    if not Guild() then return end
    local weeks, now = Weeks(), Loot.Week()
    local list = {}
    for wk in pairs(weeks) do list[#list + 1] = wk end
    table.sort(list, function(a, b) return a > b end)
    local hi, i = now, 1
    repeat
        local pieces = {}
        while list[i] and #pieces < 10 do pieces[#pieces + 1] = list[i] .. "=" .. Digest(weeks[list[i]]); i = i + 1 end
        local lo = list[i] and list[i - 1] or now - Loot.KEEP
        Send(fresh, "Q", lo, hi, table.concat(pieces, ";"))
        hi = lo - 1
    until not list[i]
end

local asked = false
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
    if asked then return end
    asked = true
    C_ChatInfo.RegisterAddonMessagePrefix(Share.PREFIX)
    C_Timer.After(10, function() ns.Safe(Ask) end)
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
local function Time(v) return Num(v, GetServerTime() - (Loot.KEEP + 1) * 7 * 86400, GetServerTime() + 600) end
local function WeekNo(v) return Num(v, Loot.Week() - Loot.KEEP - 1, Loot.Week()) end

local function Find(id)
    for _, s in ipairs(ns.db.sessions) do if s.id == id then return s end end
end

local MAX_SESSIONS, MAX_PEOPLE, MAX_LOOT = 3000, 120, 500
local take = {}
function take.S(id, raid, at, lt, li, b, me)
    id, at, lt, li = Id(id), Time(at), Time(lt), Num(li, 0, 2 ^ 53 - 1)
    if not id or not at or not lt or lt < at or not li then return end
    if type(raid) ~= "string" or raid == "" or #raid > 60 or raid:find("[|%c]") then return end
    local s = Find(id)
    if not s then
        if #ns.db.sessions >= MAX_SESSIONS then return end
        s = { id = id, r = raid, at = at, lt = lt, g = Guild(), me = Name(me), p = {}, sg = {}, e = {} }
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
    s.sg = s.sg or {}
    for name, class, group in list:gmatch("([^:;]+):(%d+):(%d+)") do
        name = Name(name)
        if name and (s.p[name] or n < MAX_PEOPLE) then
            if not s.p[name] then n = n + 1 end
            if not s.p[name] or s.p[name] == "" then s.p[name] = CLASSES[tonumber(class)] or "" end
            if not s.mine then s.sg[name] = Num(group, 1, 8) or s.sg[name] end
        end
    end
end
local ENTRY = "^" .. ("([^:]*):"):rep(10) .. "([^:]*)$"
function take.E(id, list)
    local s = Id(id) and Find(id)
    if not s or s.g ~= Guild() or type(list) ~= "string" then return end
    for part in list:gmatch("[^;]+") do
        local k, a, t, m, item, who, whoClass, w, c, o, by = part:match(ENTRY)
        t, m = Time(t), Time(m)
        if Id(k) and STATE[a] and t and m then
            local x = { k = k, a = a, t = t, m = m, i = Num(item, 1, 2 ^ 31), r = Name(who), rc = CLASSES[tonumber(whoClass)],
                w = Name(w), c = CLASSES[tonumber(c)], o = o == "1" or nil, by = Name(by) }
            local at
            for i, y in ipairs(s.e) do if y.k == k then at = i end end
            if a == "a" and not x.w or a == "u" and not (x.i and x.r) then
                at = nil                                    -- counted for nobody, or nothing to give: junk
            elseif at then
                local y = s.e[at]
                if Loot.Newer(x, y) then y.a, y.w, y.c, y.o, y.by, y.m = x.a, x.w, x.c, x.o, x.by, x.m end
            elseif #s.e < MAX_LOOT then
                s.e[#s.e + 1] = x
            end
        end
    end
end
function take.Q(lo, hi, list)
    lo, hi = Num(lo, 0, 2 ^ 31), Num(hi, 0, 2 ^ 31)
    if not lo or not hi then return end
    lo, hi = math.max(lo, Loot.Week() - Loot.KEEP), math.min(hi, Loot.Week())
    local theirs, weeks = {}, Weeks()
    for wk, digest in (list or ""):gmatch("(%d+)=(%d+:%d+)") do theirs[tonumber(wk)] = digest end
    for wk = hi, lo, -1 do
        if (theirs[wk] or NOTHING) ~= Digest(weeks[wk]) then PlanWeek(wk) end
    end
end
function take.R(wk, digest)
    wk = WeekNo(wk)
    if not wk or digest ~= Share.Digest(wk) then return end
    plans[wk] = nil
    for i = #due, 1, -1 do if due[i] == wk then table.remove(due, i) end end
end
function take.F(wk, digest)
    wk = WeekNo(wk)
    local mine = wk and Share.Digest(wk)
    if mine and digest ~= mine and mine ~= NOTHING and mine ~= sentWeek[wk] then PlanWeek(wk) end
end

function Share.Receive(prefix, text, channel, sender)
    prefix, text = Public(prefix, "string"), Public(text, "string")
    if prefix ~= Share.PREFIX or not text or Public(channel, "string") ~= CHANNEL then return end
    if not works then works = true; ns.Fire("LOOT") end
    sender = Names.Key(Public(sender, "string"))
    if not sender or sender == Names.Me() or not Guild() then return end
    local kind, a, b, c, d, e, f, g = strsplit("\t", text)
    if not take[kind] or (ns.testDB and ("QRF"):find(kind, 1, true)) then return end
    take[kind](a, b, c, d, e, f, g)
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
