-- The small menus: which item was the +1, which one comes off, fixing a piece, and picking a player.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local W, ROW, SHOWN = 330, 40, 6

---------------------------------------------------------------------------------------------------
-- A list of pieces, each with a button, and buttons along the bottom.

local menu
local open                       -- { key, title, rows = function: the list, or nil to close, label, sub, onRow, foot }
local first = 1

function UI.CloseMenus()
    open = nil
    if menu then menu:Hide() end
    if UI.picker then UI.picker:Hide() end
end
-- Closes them when one was up (Escape does this first). Returns whether it did.
function UI.CloseMenu()
    local was = (menu and menu:IsVisible()) or (UI.picker and UI.picker:IsVisible()) or false
    UI.CloseMenus()
    return was
end

local function Beside(frame, anchor, left)
    frame:ClearAllPoints()
    if left then frame:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 30) else frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 30) end
end

local function Refresh()
    if not open then return end
    local rows = open.rows()
    if not rows then UI.CloseMenus() return end
    menu.title:SetText(open.title)
    first = math.max(1, math.min(first, #rows - SHOWN + 1))
    local n = math.min(#rows, SHOWN)
    for i, r in ipairs(menu.rows) do
        local it = i <= n and rows[first + i - 1] or nil
        r:SetShown(it ~= nil)
        r.it = it
        if it then
            r.icon.Set(it)
            r.name:SetText(UI.ItemName(it.x.i))
            r.sub:SetText(open.sub(it))
            r.b:SetShown(open.label ~= nil)
            r.b:SetText(open.label or "")
        end
    end
    local y = -32 - n * ROW
    menu.count:SetText(#rows > SHOWN and string.format(L.DROPS_MORE, first, first + n - 1, #rows) or "")
    menu.count:ClearAllPoints()
    menu.count:SetPoint("TOPLEFT", 12, y - 2)
    if #rows > SHOWN then y = y - 16 end
    local foot = open.foot or {}
    -- Three buttons: the first has the long label.
    local wide = #foot == 3 and 146 or W - 20
    local w = (W - 28 - wide) / 2
    for i, b in ipairs(menu.foot) do
        local f = foot[i]
        b:SetShown(f ~= nil)
        if f then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", i == 1 and 10 or 14 + wide + (i - 2) * (w + 4), y - 4)
            b:SetSize(i == 1 and wide or w, 24)
            b:SetText(f.label)
            b.f = f
        end
    end
    menu:SetHeight(-y + (#foot > 0 and 36 or 8))
end

local function Build()
    menu = UI.Panel(UIParent, W)
    menu.title = UI.Text(menu, "", "GameFontNormal", 12, -10, W - 44)
    UI.CloseX(menu, UI.CloseMenus)
    menu.count = UI.Text(menu, "", "GameFontDisableSmall", 12, 0)
    menu.rows, menu.foot = {}, {}
    for i = 1, SHOWN do
        local r = CreateFrame("Frame", nil, menu)
        r:SetPoint("TOPLEFT", 4, -30 - (i - 1) * ROW)
        r:SetSize(W - 8, ROW)
        if i % 2 == 1 then UI.Fill(r, 0, 0, W - 8, ROW, 1, 1, 1, 0.04) end
        r.icon = UI.Piece(r, 7, -5, 30, true)
        r.name = UI.Text(r, "", "GameFontHighlight", 46, -5, 186)
        r.sub = UI.Text(r, "", "GameFontHighlightSmall", 46, -22, 250)
        r.b = UI.Button(r, "", 78, 236, -9, function() open.onRow(r.it) end)
        menu.rows[i] = r
    end
    for i = 1, 3 do
        local b = UI.Button(menu, "", 100, 10, 0, function() end, 24)
        b:SetScript("OnClick", function() ns.Safe(b.f.fn, b) end)
        UI.Tip(b, function() return b.f.tip and b.f.label, b.f.tip end)
        menu.foot[i] = b
    end
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(_, d) first = first + (d > 0 and -1 or 1); ns.Safe(Refresh) end)
end

-- parent = the window it belongs to (it hides with it). left = on the anchor's left side.
local function Open(parent, anchor, left, o)
    if not menu then Build() end
    if open and open.key == o.key and menu:IsVisible() then UI.CloseMenus() return end
    UI.CloseMenus()
    open, first = o, 1
    menu:SetParent(parent)
    menu:SetFrameStrata("DIALOG")
    Beside(menu, anchor, left)
    menu:Show()
    Refresh()
end
ns.Listen("LOOT", Refresh)
ns.OnEvent("ITEM_DATA_LOAD_RESULT", Refresh)

-- A piece as it is now, after a change (the runs are made afresh each time).
local function Again(it, runs)
    for _, run in ipairs(runs or Loot.Runs(it.g.run.wk)) do
        for _, now in ipairs(run.items) do
            for _, ref in ipairs(now.refs) do if ref.x == it.refs[1].x then return now, run end end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- +1 and -1 beside a name

-- find() = the run it's for, as it is now.
function UI.Plus(find, name, class, parent, anchor, left)
    if #Loot.Unassigned(find()) == 0 then
        UI.CloseMenus()
        Loot.Add(find(), name, class)
        return
    end
    Open(parent, anchor, left, {
        key = "+" .. name, title = string.format(L.WHAT_GOT, UI.Name(name, class)), label = L.GIVE,
        rows = function()
            local list = Loot.Unassigned(find())
            -- What they received themselves goes first.
            table.sort(list, function(a, b)
                local x, y = a.x.r == name, b.x.r == name
                if x ~= y then return x end
                if a.x.t ~= b.x.t then return a.x.t < b.x.t end
                return a.x.k < b.x.k
            end)
            return #list > 0 and list or nil
        end,
        sub = function(it) return ns.GREY .. string.format(L.RECEIVED_BY, "|r" .. UI.Name(it.x.r, it.x.rc)) end,
        onRow = function(it) UI.CloseMenus(); Loot.Give(it, name, class) end,
        foot = { { label = L.JUST_PLUS, fn = function() UI.CloseMenus(); Loot.Add(find(), name, class) end } },
    })
end

function UI.Minus(find, name, class, parent, anchor, left)
    local list = Loot.Of(find(), name)
    if #list == 0 then return end
    if #list == 1 then UI.CloseMenus(); Loot.TakeOff(list[1]) return end
    Open(parent, anchor, left, {
        key = "-" .. name, title = string.format(L.TAKE_WHICH, UI.Name(name, class)), label = L.TAKE_OFF,
        rows = function()
            local now = Loot.Of(find(), name)
            return #now > 0 and now or nil
        end,
        sub = function(it) return ns.GREY .. UI.Moment(it.x.t) .. (it.x.o and ", " .. L.OFFSPEC or "") .. "|r" end,
        onRow = function(it) UI.CloseMenus(); Loot.TakeOff(it) end,
    })
end

---------------------------------------------------------------------------------------------------
-- Picking a player: everyone in the run.

local PICK_W, PICK_MAX = 132, 60
local function PickBuild()
    local p = UI.Panel(UIParent, 4 * (PICK_W + 2) + 16)
    p.title = UI.Text(p, "", "GameFontNormal", 12, -10, 480)
    UI.CloseX(p, UI.CloseMenus)
    p.b = {}
    for i = 1, PICK_MAX do
        p.b[i] = UI.Button(p, "", PICK_W, 9 + (i - 1) % 4 * (PICK_W + 2), -32 - math.floor((i - 1) / 4) * 22, function()
            local person, fn = p.b[i].person, p.fn
            UI.CloseMenus()
            fn(person.name, person.class)
        end, 21)
    end
    UI.picker = p
end
function UI.PickPlayer(it, parent, anchor, left)
    if not UI.picker then PickBuild() end
    local p = UI.picker
    if p:IsVisible() and p.x == it.refs[1].x then UI.CloseMenus() return end
    UI.CloseMenus()
    p.x = it.refs[1].x
    p.fn = function(name, class)
        local now = Again(it)
        if now then Loot.Give(now, name, class) end
    end
    local run = it.g.run
    local people = run.live and ns.Group.raid and #ns.Group.people > 0 and ns.Group.people or Loot.People(run)
    local list = Loot.Benched(run, people)
    for _, q in ipairs(people) do list[#list + 1] = q end
    table.sort(list, function(a, b) return a.name < b.name end)
    for i, b in ipairs(p.b) do
        b.person = list[i]
        b:SetShown(list[i] ~= nil)
        if list[i] then b:SetText(UI.Name(list[i].name, list[i].class)) end
    end
    p.title:SetText(string.format(L.WHO_GOT, it.x.i and UI.ItemName(it.x.i) or L.THIS_ITEM))
    p:SetHeight(42 + math.ceil(math.max(1, math.min(PICK_MAX, #list)) / 4) * 22)
    p:SetParent(parent)
    p:SetFrameStrata("DIALOG")
    if parent == _G.GSwagFrame then
        p:ClearAllPoints()
        p:SetPoint("CENTER", parent, "CENTER", 0, 0)
    else
        Beside(p, anchor, left)
    end
    p:Show()
end

---------------------------------------------------------------------------------------------------
-- Fixing a piece: a click on its icon.

function UI.Fix(it, anchor)
    local parent = _G.GSwagFrame
    local function Now() return (Again(it)) end
    if not Now() then return end
    Open(parent, anchor, false, {
        key = it.refs[1].x, title = L.FIX,
        rows = function()
            local now = Now()
            return now and now.x.a == "a" and { now } or nil
        end,
        sub = function(now)
            return UI.Name(now.x.w, now.x.c) .. ns.GREY .. ", " .. now.g.run.raid .. ", " .. UI.Date(now.x.t) .. "|r"
        end,
        foot = {
            { label = L.SOMEONE_GOT, fn = function(b) UI.PickPlayer(Now(), parent, b, false) end },
            { label = it.x.o and L.MAINSPEC or L.OFFSPEC, tip = L.OFFSPEC_TIP,
                fn = function() local now = Now(); UI.CloseMenus(); Loot.Offspec(now, not now.x.o) end },
            { label = L.REMOVE, tip = L.REMOVE_TIP, fn = function() local now = Now(); UI.CloseMenus(); Loot.TakeOff(now) end },
        },
    })
end
