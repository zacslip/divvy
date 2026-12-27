-- Small builders shared by the window. All frames are our own; none is a Blizzard panel.
local ADDON, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI

UI.INNER_W = 1140                -- the pages' width
UI.ICON = "Interface\\AddOns\\Divvy\\Media\\icon"

-- Blizzard's frame template closes through its panel system, which is blocked in combat and taints
-- Blizzard's UI. Our X just hides our own window.
function UI.PlainClose(frame)
    if frame.CloseButton then frame.CloseButton:SetScript("OnClick", function() frame:Hide() end) end
end

function UI.Text(parent, text, font, x, y, w, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y)
    if w then
        fs:SetWidth(w)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
    end
    fs:SetText(text or "")
    return fs
end

function UI.Button(parent, label, w, x, y, onClick, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", function(...) ns.Safe(onClick, ...) end)
    return b
end

-- tip() returns the lines to show (the first in gold), or nothing.
function UI.Tip(frame, tip)
    frame:SetScript("OnEnter", function(self)
        local a, b = tip()
        if not a or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(a, 1, 0.82, 0)
        if b then GameTooltip:AddLine(b, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function UI.Box(parent, x, y, w, h)
    local b = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(w, h)
    if b.SetBackdrop then
        b:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        b:SetBackdropColor(0, 0, 0, 0.45)
        b:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.9)
    end
    return b
end

-- The dark red bar with a gold title along the top of a box.
function UI.BoxTitle(box, text, w)
    local bar = box:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT", 4, -4)
    bar:SetSize(w - 8, 18)
    bar:SetColorTexture(0.35, 0.05, 0.04, 0.8)
    return UI.Text(box, text, "GameFontNormal", 4, -6, w - 8, "CENTER")
end

-- The game's own class icon.
local function Capital(class) return class:sub(1, 1) .. class:sub(2):lower() end
function UI.SetClassIcon(tex, class)
    tex:SetShown(class ~= nil)
    if class then tex:SetTexture("Interface\\Icons\\ClassIcon_" .. Capital(class)) end
end
function UI.ClassIcon(parent, x, y, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("TOPLEFT", x, y)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

-- A tank, healer or damage icon: the Group Finder's own art, or a plain item icon if the game hasn't got it.
local ROLES = {
    TANK = { "groupfinder-icon-role-large-tank", "INV_Shield_06" },
    HEALER = { "groupfinder-icon-role-large-heal", "Spell_Holy_Heal" },
    DAMAGER = { "groupfinder-icon-role-large-dps", "INV_Sword_04" },
}
function UI.SetRoleIcon(t, role)
    local r = ROLES[role]
    t:SetShown(r ~= nil)
    if not r then return end
    for _, atlas in ipairs({ r[1] .. "-c60", r[1] }) do
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then t:SetAtlas(atlas) return end
    end
    t:SetTexture("Interface\\Icons\\" .. r[2])
end

local QUALITY = { [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
local WHITE = { 1, 1, 1 }

-- Items the game hasn't loaded yet: each is asked for once a minute at most, and when ours arrive the windows
-- redraw together ("ITEMS"). Items other addons load, and ones that fail, are nothing to us.
local asked, waiting, queued = {}, {}, false
local function Ask(id)
    if not C_Item.RequestLoadItemDataByID or asked[id] and GetTime() - asked[id] < 60 then return end
    asked[id], waiting[id] = GetTime(), true
    C_Item.RequestLoadItemDataByID(id)
end
ns.OnEvent("ITEM_DATA_LOAD_RESULT", function(id, ok)
    id = ns.Public(id, "number")
    if not id or not waiting[id] then return end
    waiting[id] = nil
    if not ns.IsTrue(ok) or queued then return end
    queued = true
    C_Timer.After(0.1, function() queued = false; ns.Fire("ITEMS") end)
end)

-- What the game says about an item: name, quality. Until it's loaded the name is "Item 123".
function UI.ItemInfo(id)
    if not id then return L.NO_ITEM, 1 end
    local n, _, q = (C_Item.GetItemInfo or GetItemInfo)(id)
    n, q = ns.Public(n, "string"), ns.Public(q, "number")
    if not n then Ask(id) end
    return n or string.format(L.ITEM_LOADING, id), q or 4
end
function UI.ItemName(id)
    local name, q = UI.ItemInfo(id)
    local c = QUALITY[q] or WHITE
    return string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, name)
end

-- A piece of loot as an icon with the game's own item tooltip. Click: fix it. b.Set(piece or nil).
-- plain = no click (it's in a list with its own buttons).
function UI.Piece(parent, x, y, size, plain)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(size, size)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.os = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.os:SetPoint("CENTER")
    function b.Set(it)
        b.it = it
        b:SetShown(it ~= nil)
        if not it then return end
        local id = it.x.i
        local _, q = UI.ItemInfo(id)
        local c = QUALITY[q] or WHITE
        b.edge:SetColorTexture(c[1], c[2], c[3], 1)
        local icon = id and C_Item.GetItemIconByID and ns.Public(C_Item.GetItemIconByID(id))
        b.icon:SetTexture(icon or (id and "Interface\\Icons\\INV_Misc_QuestionMark") or UI.ICON)
        b.os:SetText(it.x.o and L.OFFSPEC_SHORT or "")
    end
    b:SetScript("OnEnter", function(self)
        if not self.it then return end
        local e = self.it.x
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if e.i then
            local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, e.i)
            if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. e.i) end
        else
            GameTooltip:AddLine(L.NO_ITEM, 1, 0.82, 0)
        end
        if e.a == "a" then
            if e.o then GameTooltip:AddLine(L.OFFSPEC, 1, 0.82, 0) end
            if not plain then GameTooltip:AddLine(L.CLICK_FIX, 0.6, 0.6, 0.6) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if not plain then b:SetScript("OnClick", function(self) ns.Safe(UI.Fix, self.it, self) end) end
    b:Hide()
    return b
end

-- A row of someone's pieces: as many as fit in max, then "...". r.Set(list, size, left, room, top).
function UI.PieceRow(parent, x, y, max)
    local r = { b = {}, more = UI.Text(parent, "", "GameFontDisableSmall", x, y - 3) }
    for i = 1, max do r.b[i] = UI.Piece(parent, x, y, 18) end
    function r.Set(list, size, left, room, top)
        size, left, room, top = size or 18, left or x, room or max, top or y
        list = list or {}
        local cut = #list > room
        for i, b in ipairs(r.b) do
            local at = left + (i - 1) * (size + 5)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", at, top)
            b:SetSize(size, size)
            b.Set(i <= (cut and room - 1 or room) and list[i] or nil)
        end
        r.more:ClearAllPoints()
        r.more:SetPoint("TOPLEFT", left + (room - 1) * (size + 5) + 2, y - 3)
        r.more:SetText(cut and "+" .. (#list - room + 1) or "")
    end
    return r
end

-- Sorting a list by its headings: st = { key, up }. A click on a heading sorts by it, most first (names from
-- A); another click turns it round. Every heading looks the same but the chosen one: gold, with an arrow.
function UI.Heading(parent, st, after)
    local h = CreateFrame("Button", nil, parent)
    h.text = UI.Text(h, "", "GameFontHighlightSmall", 0, 0, 80)
    h.text:ClearAllPoints()
    h.text:SetPoint("BOTTOMLEFT", 0, 3)
    h.text:SetWordWrap(true)
    h.arrow = h:CreateTexture(nil, "ARTWORK")
    h.arrow:SetSize(10, 10)
    local hl = h:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.12)
    h:SetScript("OnClick", function()
        if st.key == h.key then st.up = not st.up else st.key, st.up = h.key, h.key == "name" end
        ns.Safe(after)
    end)
    UI.Tip(h, function() return h.tip or L.SORT_TIP, h.tip and L.SORT_TIP end)
    -- text nil: not shown. Numbers are centred, words start at the left.
    function h.Set(key, text, x, y, w, tall, centre, tip)
        h:SetShown(text ~= nil)
        if not text then return end
        local on = st.key == key
        h.key, h.tip = key, tip
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", x, y)
        h:SetSize(w, tall)
        -- Centred words leave room at the side for the arrow (and wrap onto two lines).
        h.text:ClearAllPoints()
        h.text:SetPoint("BOTTOMLEFT", centre and 6 or 0, 3)
        h.text:SetWidth(centre and w - 12 or w)
        h.text:SetJustifyH(centre and "CENTER" or "LEFT")
        h.text:SetText((on and ns.GOLD or "|cffffffff") .. text .. "|r")
        h.arrow:SetShown(on)
        h.arrow:SetTexture("Interface\\Buttons\\Arrow-" .. (st.up and "Up" or "Down") .. "-Up")
        h.arrow:ClearAllPoints()
        if centre then
            h.arrow:SetPoint("BOTTOMRIGHT", 3, 1)
        else
            h.arrow:SetPoint("BOTTOMLEFT", math.min(w - 10, h.text:GetStringWidth() + 3), 1)
        end
    end
    return h
end
-- Sorts rows by st, with value(row) for its column. A nil value goes last either way, then more loot, then names.
function UI.SortRows(rows, st, value)
    local v = {}
    for _, r in ipairs(rows) do if st.key == "name" then v[r] = r.name else v[r] = value(r) end end
    table.sort(rows, function(a, b)
        local x, y = v[a], v[b]
        if x ~= y then
            if x == nil or y == nil then return y == nil end
            if st.up then return x < y end
            return x > y
        end
        if a.total ~= b.total then return a.total > b.total end
        return a.name < b.name
    end)
end

-- A dark box over the window (the menus and the raid list).
function UI.Panel(parent, w, name)
    local m = CreateFrame("Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    m:SetSize(w, 100)
    m:SetFrameStrata("DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    if m.SetBackdrop then
        m:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        m:SetBackdropColor(0.05, 0.04, 0.04, 1)
        m:SetBackdropBorderColor(0.75, 0.58, 0.28, 1)
    end
    m:Hide()
    return m
end
function UI.CloseX(frame, onClick)
    local c = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    c:SetPoint("TOPRIGHT", 0, 0)
    c:SetSize(26, 26)
    c:SetScript("OnClick", onClick or function() frame:Hide() end)       -- (never Blizzard's own panel code)
    frame.CloseButton = c
    return c
end
-- A button that's one of a few: a gold line under the chosen one.
function UI.Mark(b, on)
    if not b.sel then
        b.sel = b:CreateTexture(nil, "OVERLAY")
        b.sel:SetColorTexture(1, 0.82, 0, 1)
        b.sel:SetPoint("BOTTOMLEFT", 8, 2)
        b.sel:SetPoint("BOTTOMRIGHT", -8, 2)
        b.sel:SetHeight(2)
    end
    b.sel:SetShown(on)
    if on then b:LockHighlight() else b:UnlockHighlight() end
end
function UI.Fill(parent, x, y, w, h, r, g, b, a)
    local t = parent:CreateTexture(nil, "BACKGROUND")
    t:SetPoint("TOPLEFT", x, y)
    t:SetSize(w, h)
    t:SetColorTexture(r, g, b, a)
    return t
end

-- A window dragged by the player: where it is, kept by its top left corner so it grows downwards.
function UI.Movable(frame, key, place)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    local function Place()
        local at = ns.db[key]
        frame:ClearAllPoints()
        if at.left and at.top then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.left, at.top) else place() end
    end
    -- by = the frame itself, or a part of it that takes the mouse (its header).
    function frame.DragBy(by)
        by:EnableMouse(true)
        by:RegisterForDrag("LeftButton")
        by:SetScript("OnDragStart", function() frame:StartMoving() end)
        by:SetScript("OnDragStop", function()
            frame:StopMovingOrSizing()
            ns.db[key].left, ns.db[key].top = frame:GetLeft(), frame:GetTop()
            Place()
        end)
    end
    frame.DragBy(frame)
    Place()
    return function() wipe(ns.db[key]); Place() end
end

-- The leather title bar over a movable window's top edge, w wide; ratio = the picture's width by its height. The bag
-- stands out above and below the bar. All of it drags the window, the part above the window's own edge too.
function UI.Header(frame, w, file, ratio)
    local h = w / ratio
    local up = 9 + 0.18 * h                           -- the bar's own top is 9 above the edge
    local top = CreateFrame("Frame", nil, frame)
    top:SetFrameLevel(frame:GetFrameLevel() + 20)     -- above a template's own title bar
    top:SetSize(w, h)
    top:SetPoint("TOP", frame, "TOP", 0, up)
    local bar = top:CreateTexture(nil, "ARTWORK")
    top.bar = bar
    bar:SetAllPoints()
    bar:SetTexture("Interface\\AddOns\\Divvy\\Media\\" .. file)
    frame.DragBy(top)
    frame:SetClampRectInsets(0, 0, up, 0)             -- and it can't be lost off the top of the screen
    if frame.CloseButton then
        frame.CloseButton:SetFrameLevel(top:GetFrameLevel() + 5)
        frame.CloseButton:ClearAllPoints()
        frame.CloseButton:SetPoint("CENTER", top, "RIGHT", -24, -0.05 * h)
    end
    return top
end

-- A scroll bar in the game's own look: arrows at the ends and a knob to drag. onScroll(first) = the first line to
-- show. b.Set(first, lines, fits) puts it where the list is; it hides when everything fits.
local BAR = "Interface\\Buttons\\UI-ScrollBar-"
function UI.ScrollBar(parent, onScroll)
    local b = CreateFrame("Slider", nil, parent)
    b:SetWidth(16)
    b:SetOrientation("VERTICAL")
    b:SetValueStep(1)
    b:SetObeyStepOnDrag(true)
    b:EnableMouse(true)
    b.track = b:CreateTexture(nil, "BACKGROUND")
    b.track:SetAllPoints()
    b.track:SetColorTexture(0, 0, 0, 0.5)
    b.knob = b:CreateTexture(nil, "ARTWORK")
    b.knob:SetTexture(BAR .. "Knob")
    b.knob:SetTexCoord(0.2, 0.8, 0.125, 0.875)
    b.knob:SetSize(18, 24)
    b:SetThumbTexture(b.knob)
    local setting, at, last = false, 1, 1
    local function Arrow(name, step, ...)
        local a = CreateFrame("Button", nil, b)
        a:SetSize(18, 16)
        a:SetPoint(...)
        for _, look in ipairs({ "Up", "Down", "Disabled" }) do
            local t = a:CreateTexture(nil, "ARTWORK")
            t:SetAllPoints()
            t:SetTexture(BAR .. name .. "-" .. look)
            t:SetTexCoord(0.2, 0.8, 0.25, 0.75)
            if look == "Up" then a:SetNormalTexture(t) elseif look == "Down" then a:SetPushedTexture(t) else a:SetDisabledTexture(t) end
        end
        a:SetScript("OnClick", function() ns.Safe(onScroll, math.max(1, math.min(at + step, last))) end)
        return a
    end
    b.up = Arrow("ScrollUpButton", -1, "BOTTOM", b, "TOP", 0, 0)
    b.down = Arrow("ScrollDownButton", 1, "TOP", b, "BOTTOM", 0, 0)
    b:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        if not setting and v ~= at then ns.Safe(onScroll, v) end
    end)
    function b.Set(first, lines, fits)
        at, last = first, math.max(1, lines - fits + 1)
        b:SetShown(last > 1)
        setting = true
        b:SetMinMaxValues(1, last)
        b:SetValue(first)
        setting = false
        b.up:SetEnabled(first > 1)
        b.down:SetEnabled(first < last)
    end
    return b
end

-- Takes the mouse for tips and highlights only: clicks and drags go to the window behind.
function UI.HoverOnly(frame)
    frame:EnableMouse(true)
    if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
end

-- The purple behind someone who looted something that isn't assigned yet.
function UI.SetDue(t, on)
    t:SetColorTexture(0.64, 0.21, 0.93, 0.1)
    t:SetShown(on)
end

-- A name in its class colour, grey when offline.
function UI.Name(name, class, online)
    if online == false then return ns.GREY .. name .. "|r" end
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return name end
    return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, name)
end

-- "5 Jan", "8:41 pm", and "Mon 5 Jan, 8:41 pm". Server times, shown in local time.
function UI.Day(t) return (date("%d %b", t):gsub("^0", "")) end
function UI.Clock(t) return (date("%I:%M %p", t):gsub("^0", ""):lower()) end
function UI.Moment(t) return date("%a", t) .. " " .. UI.Day(t) .. ", " .. UI.Clock(t) end
-- A reset week's first and last day. (The last day is the one it's 12 hours before the reset.)
function UI.WeekDates(w)
    return UI.Day(ns.Loot.WeekStart(w)) .. " - " .. UI.Day(ns.Loot.WeekStart(w + 1) - 12 * 3600)
end
function UI.Date(t) return date("%a", t) .. " " .. UI.Day(t) end
-- A count, with zeros faded.
function UI.Count(n) return n > 0 and tostring(n) or ns.GREY .. "0|r" end
function UI.Pieces(n) return n == 1 and L.PIECE or string.format(L.PIECES, n) end
UI.GREEN, UI.BLUE, UI.RED, UI.PURPLE = "|cff40c040", "|cff66bbff", "|cffff6060", "|cffc77dff"

-- Is the key held that turns +1 into -1?
local HELD = { SHIFT = IsShiftKeyDown, ALT = IsAltKeyDown, CTRL = IsControlKeyDown }
function UI.MinusHeld() return HELD[ns.db.settings.minusKey]() == true end
function UI.KeyName() return L.KEYS[ns.db.settings.minusKey] end
