-- The core: namespace, saved data, game events, our own internal events (ns.Listen / ns.Fire), the
-- error catcher and the slash command.
--
-- Rules this file keeps (CONTRIBUTING.md): nothing here touches Blizzard's tables or panels, nothing
-- runs every frame, and errors in our code are caught, saved, and shown once instead of over and over.
local ADDON, ns = ...
local L = ns.L

ns.VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "dev"
ns.GOLD = "|cffe6c35c"
ns.GREY = "|cff9d9d9d"

function ns.Print(text)
    print(ns.GOLD .. L.ADDON .. "|r " .. tostring(text))
end

---------------------------------------------------------------------------------------------------
-- Secret values. In a fight Forever hides some values from addons, and even comparing a hidden value
-- is an error. Everything the game hands us goes through one of these first.

-- The value, or nil when it's hidden or not the kind we expect.
function ns.Public(v, kind)
    if issecretvalue and issecretvalue(v) then return nil end
    if v == nil or (kind and type(v) ~= kind) then return nil end
    return v
end

-- True only for a readable true.
function ns.IsTrue(v) return ns.Public(v, "boolean") == true end

---------------------------------------------------------------------------------------------------
-- Errors: the last 30 are kept in the saved data (repeats counted). Each shows once a session.

local pending = {}               -- errors before the saved data is loaded
local shown, shownN, SHOWN_MAX = {}, 0, 3

local function OnError(err)
    err = tostring(err)
    local list = ns.db and ns.db.errors or pending
    for _, e in ipairs(list) do
        if e.msg == err and e.ver == ns.VERSION then
            e.count, e.last = e.count + 1, GetServerTime()
            return err
        end
    end
    list[#list + 1] = { msg = err, ver = ns.VERSION, count = 1, last = GetServerTime(),
        stack = debugstack and debugstack(2) or nil }
    while #list > 30 do table.remove(list, 1) end
    return err
end

-- Run fn(...), catching any error in it.
function ns.Safe(fn, ...)
    local ok, err = xpcall(fn, OnError, ...)
    if ok then return true end
    local key = tostring(err):gsub("%d+", "#")
    local handler = geterrorhandler and geterrorhandler()
    if handler and not shown[key] and shownN < SHOWN_MAX then
        shown[key], shownN = true, shownN + 1
        handler(err)
    end
    return false
end

---------------------------------------------------------------------------------------------------
-- Our own events between files, and the game's events (one frame for the whole addon).

local listeners = {}
function ns.Listen(name, fn)
    listeners[name] = listeners[name] or {}
    table.insert(listeners[name], fn)
end
function ns.Fire(name, ...)
    for _, fn in ipairs(listeners[name] or {}) do ns.Safe(fn, ...) end
end

local eventFrame, handlers = CreateFrame("Frame"), {}
function ns.OnEvent(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        eventFrame:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end
eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do ns.Safe(fn, ...) end
end)

---------------------------------------------------------------------------------------------------
-- Saved data, per account. Loot.lua describes a session.

local DEFAULTS = {
    schema = 3,
    settings = { minimap = true, minimapAngle = 225, dropWindow = true, dropRares = false, minusKey = "SHIFT",
        dueShade = "MEDIUM" },
    window = {}, dropWindow = {}, mini = {},      -- where the windows were dragged to
    sessions = {},               -- oldest first
    errors = {},
}

local function Fill(t, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(t[k]) ~= "table" then t[k] = {} end
            Fill(t[k], v)
        elseif t[k] == nil then
            t[k] = v
        end
    end
end

ns.OnEvent("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    if type(DivvyDB) ~= "table" then DivvyDB = {} end
    local old = DivvyDB.schema and DivvyDB.schema < 3
    Fill(DivvyDB, DEFAULTS)
    ns.db = DivvyDB
    if old then
        -- Test versions shared raids between officers: keep only my own.
        for i = #ns.db.sessions, 1, -1 do if not ns.db.sessions[i].mine then table.remove(ns.db.sessions, i) end end
        ns.db.schema = 3
    end
    for _, e in ipairs(pending) do table.insert(ns.db.errors, e) end
    wipe(pending)
    ns.Fire("LOADED")
end)

---------------------------------------------------------------------------------------------------
-- /divvy

function ns.Slash(input)
    local cmd = strtrim(strlower(input or ""))
    if cmd == "" then
        ns.UI.Toggle()
    elseif cmd == "small" then
        ns.MiniUI.Toggle()
    elseif cmd == "minimap" then
        ns.db.settings.minimap = not ns.db.settings.minimap
        ns.Fire("SETTINGS")
        ns.Print(ns.db.settings.minimap and L.MINIMAP_ON or L.MINIMAP_OFF)
    elseif cmd == "center" then
        ns.UI.ResetPosition()
        ns.DropsUI.ResetPosition()
        ns.MiniUI.ResetPosition()
        ns.Print(L.POSITION_RESET)
    elseif cmd == "errors" then
        if #ns.db.errors == 0 then ns.Print(L.NO_ERRORS) end
        for _, e in ipairs(ns.db.errors) do print(string.format("  %s x%d: %s", e.ver, e.count, e.msg)) end
    else
        ns.Print(L.HELP)
    end
end

SLASH_DIVVY1 = "/divvy"
SlashCmdList.DIVVY = function(input) ns.Safe(ns.Slash, input) end
function Divvy_OnAddonCompartmentClick(_, key) ns.Safe(key == "RightButton" and ns.MiniUI.Toggle or ns.UI.Toggle) end
