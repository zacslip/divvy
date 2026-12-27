-- The small menus: which item was the +1, which one comes off, fixing a piece, and picking a player.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local W, ROW, SHOWN = 350, 40, 6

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
-- Closes them if they belong to this window (it's closing: they'd come back with it).
function UI.CloseMenusOf(parent)
    if (menu and open and menu:GetParent() == parent) or (UI.picker and UI.picker:IsShown() and UI.picker:GetParent() == parent) then
        UI.CloseMenus()
    end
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
            r.sub:SetWidth(open.label and W - 144 or W - 60)      -- (not under the button)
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
    local wide = #foot == 3 and 154 or W - 20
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
        r.name = UI.Text(r, "", "GameFontHighlight", 46, -5, W - 144)
        r.sub = UI.Text(r, "", "GameFontHighlightSmall", 46, -22, 250)
        r.b = UI.Button(r, "", 78, W - 94, -9, function() open.onRow(r.it) end)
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
ns.Listen("GROUP", Refresh)          -- (a new group: the raid it was for may not be mine any more)
ns.Listen("ITEMS", Refresh)

-- A piece as it is now, after a change (the runs are made afresh each time).
local function Again(it, runs)
    for _, run in ipairs(runs or Loot.Runs(it.run.wk)) do
        for _, now in ipairs(run.items) do
            if now.x == it.x then return now, run end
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
-- The recycle bin: loot left out of the count, to bring back. find() = the pieces in it now, the latest first.
-- after(piece) runs once one is back.

function UI.Bin(find, parent, anchor, left, after)
    Open(parent, anchor, left, {
        key = anchor, title = L.BIN_TITLE, label = L.RESTORE,
        rows = function()
            local list = find()
            return #list > 0 and list or nil
        end,
        sub = function(it) return UI.Name(it.x.r, it.x.rc) .. ns.GREY .. ", " .. it.run.raid .. "|r" end,
        onRow = function(it)
            Loot.Restore(it)
            if after then after(it) end
        end,
    })
end
-- What's in these runs' bins.
function UI.Binned(runs)
    local out = {}
    for _, run in ipairs(runs) do for i = #run.bin, 1, -1 do out[#out + 1] = run.bin[i] end end
    return out
end
-- A button that opens it. Shown only while there's something in it.
function UI.BinButton(parent, w, x, y, h, label, click)
    local b
    b = UI.Button(parent, "", w, x, y, function() click(b) end, h)
    UI.Tip(b, function() return L.BIN_TIP, L.BIN_TIP_2 end)
    function b.Count(n)
        b:SetShown(n > 0)
        b:SetText(string.format(label, n))
    end
    b:Hide()
    return b
end

---------------------------------------------------------------------------------------------------
-- Picking a player: everyone in the run.

local PICK_W, PICK_MAX = 132, 60             -- (more than that scroll, a line of four at a time)
local function PickBuild()
    local p = UI.Panel(UIParent, 4 * (PICK_W + 2) + 16)
    p.title = UI.Text(p, "", "GameFontNormal", 12, -10, 480)
    p.count = UI.Text(p, "", "GameFontDisableSmall", 12, -36 - PICK_MAX / 4 * 22)
    UI.CloseX(p, UI.CloseMenus)
    p.b = {}
    for i = 1, PICK_MAX do
        p.b[i] = UI.Button(p, "", PICK_W, 9 + (i - 1) % 4 * (PICK_W + 2), -32 - math.floor((i - 1) / 4) * 22, function()
            local person, fn = p.b[i].person, p.fn
            UI.CloseMenus()
            fn(person.name, person.class)
        end, 21)
    end
    function p.Fill()
        local n = #p.list
        p.first = math.max(1, math.min(p.first, (math.ceil(n / 4) - PICK_MAX / 4) * 4 + 1))
        for i, b in ipairs(p.b) do
            local q = p.list[p.first + i - 1]
            b.person = q
            b:SetShown(q ~= nil)
            if q then b:SetText(UI.Name(q.name, q.class)) end
        end
        p.count:SetText(n > PICK_MAX and string.format(L.DROPS_MORE, p.first, math.min(n, p.first + PICK_MAX - 1), n) or "")
        p:SetHeight(42 + math.ceil(math.max(1, math.min(PICK_MAX, n)) / 4) * 22 + (n > PICK_MAX and 14 or 0))
    end
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) p.first = p.first + (d > 0 and -4 or 4); ns.Safe(p.Fill) end)
    UI.picker = p
end
function UI.PickPlayer(it, parent, anchor, left)
    if not UI.picker then PickBuild() end
    local p = UI.picker
    if p:IsVisible() and p.x == it.x then UI.CloseMenus() return end
    UI.CloseMenus()
    p.x, p.it, p.a, p.w = it.x, it, it.x.a, it.x.w
    p.fn = function(name, class)
        local now = Again(it)
        if now then Loot.Give(now, name, class) end
    end
    local run = it.run
    local people = run.live and ns.Group.raid and #ns.Group.people > 0 and ns.Group.people or Loot.People(run)
    local list = Loot.Benched(run, people)
    for _, q in ipairs(people) do list[#list + 1] = q end
    table.sort(list, function(a, b) return a.name < b.name end)
    p.list, p.first = list, 1
    p.Fill()
    p.title:SetText(string.format(L.WHO_GOT, it.x.i and UI.ItemName(it.x.i) or L.THIS_ITEM))
    p:SetParent(parent)
    p:SetFrameStrata("DIALOG")
    if parent == _G.DivvyFrame then
        p:ClearAllPoints()
        p:SetPoint("CENTER", parent, "CENTER", 0, 0)
    else
        Beside(p, anchor, left)
    end
    p:Show()
end

-- Its piece was given out, binned or changed some other way: there's nothing left to pick.
ns.Listen("LOOT", function()
    local p = UI.picker
    if p and p:IsShown() and p.it and (p.x.a ~= p.a or p.x.w ~= p.w or not Again(p.it)) then UI.CloseMenus() end
end)

---------------------------------------------------------------------------------------------------
-- Fixing a piece: a click on its icon.

function UI.Fix(it, anchor)
    local parent = _G.DivvyFrame
    local function Now() return (Again(it)) end
    if not Now() then return end
    Open(parent, anchor, false, {
        key = it.x, title = L.FIX,
        rows = function()
            local now = Now()
            return now and now.x.a == "a" and { now } or nil
        end,
        sub = function(now)
            return UI.Name(now.x.w, now.x.c) .. ns.GREY .. ", " .. now.run.raid .. ", " .. UI.Date(now.x.t) .. "|r"
        end,
        foot = {
            { label = L.SOMEONE_GOT, fn = function(b) UI.PickPlayer(Now(), parent, b, false) end },
            { label = it.x.o and L.MAINSPEC or L.OFFSPEC, tip = L.OFFSPEC_TIP,
                fn = function() local now = Now(); UI.CloseMenus(); Loot.Offspec(now, not now.x.o) end },
            { label = L.REMOVE, tip = L.REMOVE_TIP, fn = function() local now = Now(); UI.CloseMenus(); Loot.TakeOff(now) end },
        },
    })
end
