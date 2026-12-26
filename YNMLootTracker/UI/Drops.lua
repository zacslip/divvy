-- Loot waiting to be counted, in two places with the same rows: a small window that shows by itself when
-- someone receives loot, and the New Loot tab. Each row: the item (hover for its tooltip), who got it
-- (click to change), +1 to count it, X to skip it.
local ADDON, ns = ...
local L = ns.L
local UI, Drops = ns.UI, ns.Drops

local DropsUI = {}
ns.DropsUI = DropsUI

local ROW = 36
local WINDOW_W, WINDOW_ROWS, WINDOW_TOP = 330, 5, 30

---------------------------------------------------------------------------------------------------
-- Picking someone else

local picker
local function Pick(drop, parent, anchor)
    if not picker then
        picker = UI.Box(UIParent, 0, 0, 4 * 134 + 16, 100)
        picker:SetBackdropColor(0.03, 0.03, 0.03, 0.97)
        picker:EnableMouse(true)
        picker:SetClampedToScreen(true)
        picker.title = UI.Text(picker, "", "GameFontNormal", 12, -10, 440)
        UI.Button(picker, L.CLOSE, 70, 4 * 134 - 64, -6, function() picker:Hide() end, 20)
        picker.b = {}
        for i = 1, 40 do
            picker.b[i] = UI.Button(picker, "", 132, 8 + (i - 1) % 4 * 134, -32 - math.floor((i - 1) / 4) * 22, function()
                local p = picker.b[i].person
                picker:Hide()
                Drops.Give(picker.drop, p.name, p.class)
            end, 21)
        end
    end
    if picker:IsShown() and picker.drop == drop then picker:Hide() return end
    picker.drop = drop
    picker:SetParent(parent)
    picker:SetFrameStrata("DIALOG")
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    picker.title:SetText(string.format(L.PICK, drop.n or ""))
    local people = {}
    for _, p in ipairs(ns.Group.people) do people[#people + 1] = p end
    table.sort(people, function(a, b) return a.name < b.name end)
    for i, b in ipairs(picker.b) do
        local p = people[i]
        b.person = p
        b:SetShown(p ~= nil)
        if p then b:SetText(UI.Name(p.name, p.class)) end
    end
    picker:SetHeight(40 + math.ceil(math.max(1, math.min(40, #people)) / 4) * 22)
    picker:Show()
end

---------------------------------------------------------------------------------------------------
-- Rows, for both places

local function BuildRow(parent, i, x, top, w)
    local r = CreateFrame("Frame", nil, parent)
    r:SetPoint("TOPLEFT", x, -top - (i - 1) * ROW)
    r:SetSize(w, ROW)
    if i % 2 == 1 then
        local stripe = r:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.04)
    end
    r.loot = UI.Item(r, 5, -4, 28, w - 120)
    -- The name sits on the lower line, beside the icon.
    r.loot.text:ClearAllPoints()
    r.loot.text:SetPoint("TOPLEFT", 34, -1)
    r.who = CreateFrame("Button", nil, r)
    r.who:SetPoint("TOPLEFT", 37, -18)
    r.who:SetSize(w - 126, 16)
    r.who.text = r.who:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.who.text:SetPoint("LEFT", 2, 0)
    local hl = r.who:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.15)
    r.who:SetScript("OnClick", function() ns.Safe(Pick, r.drop, parent, r.who) end)
    UI.Tip(r.who, function() return r.drop.w, L.PICK_TIP end)
    r.plus = UI.Button(r, L.PLUS, 44, w - 80, -7, function() Drops.Count(r.drop) end)
    UI.Tip(r.plus, function() return string.format(L.PLUS_TIP, r.drop.w), r.drop.n end)
    r.skip = UI.Button(r, L.SKIP, 28, w - 33, -7, function() Drops.Skip(r.drop) end)
    UI.Tip(r.skip, function() return L.SKIP_TIP, L.SKIP_TIP_2 end)
    return r
end

local function FillRows(rows, fits)
    local list = Drops.List()
    for i, r in ipairs(rows) do
        local d = i <= fits and list[i] or nil
        r:SetShown(d ~= nil)
        r.drop = d
        if d then
            r.loot.Set(d.i, d.n, d.q)
            r.who.text:SetText(UI.Name(d.w, d.c) .. ns.GREY .. "  " .. UI.Clock(d.t) .. "|r")
        end
    end
    if picker and picker:IsShown() then
        local still = false
        for _, d in ipairs(list) do still = still or d == picker.drop end
        if not still then picker:Hide() end
    end
    return #list
end

---------------------------------------------------------------------------------------------------
-- The New Loot tab

local page
function DropsUI.BuildPage(parent)
    page = UI.Box(parent, 0, 0, UI.INNER_W, 100)
    UI.Text(page, L.DROPS_TITLE, "GameFontNormalLarge", 12, -10)
    UI.Text(page, L.DROPS_HINT, "GameFontDisableSmall", 12, -30, UI.INNER_W - 24)
    page.empty = UI.Text(page, L.DROPS_EMPTY, "GameFontDisable", 20, -110, UI.INNER_W - 40, "CENTER")
    page.more = UI.Text(page, "", "GameFontDisableSmall", UI.INNER_W - 220, -14, 206, "RIGHT")
    page.rows = {}
    for i = 1, 14 do page.rows[i] = BuildRow(page, i, 4, 48, UI.INNER_W - 8) end
    return page
end
function DropsUI.RefreshPage(h)
    page:SetHeight(h)
    local fits = math.min(#page.rows, math.floor((h - 52) / ROW))
    local n = FillRows(page.rows, fits)
    page.empty:SetShown(n == 0)
    page.more:SetText(n > fits and string.format(L.SHOWN, 1, fits, n) or "")
end

---------------------------------------------------------------------------------------------------
-- The small window. It stays where it's dragged, by its top edge, so it grows downwards.

local window

local function Place()
    window:ClearAllPoints()
    local at = ns.db.dropWindow
    if at.x and at.y then
        window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x, at.y)
    else
        window:SetPoint("TOP", UIParent, "TOP", 320, -160)
    end
end

local function BuildWindow()
    window = CreateFrame("Frame", "YNMLootTrackerDrops", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    window:SetSize(WINDOW_W, 100)
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    if window.SetBackdrop then
        window:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        window:SetBackdropColor(0.04, 0.03, 0.03, 0.94)
        window:SetBackdropBorderColor(0.75, 0.58, 0.28, 1)
    end
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local at = ns.db.dropWindow
        at.x, at.y = self:GetLeft(), self:GetTop()
        Place()
    end)
    window.title = UI.Text(window, L.DROPS_TITLE, "GameFontNormal", 12, -10)
    window.more = UI.Text(window, "", "GameFontDisableSmall", 96, -12, WINDOW_W - 140, "RIGHT")
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetSize(26, 26)
    close:SetScript("OnClick", function() window:Hide() end)     -- (never Blizzard's own panel code)
    window.CloseButton = close
    UI.Tip(close, function() return L.CLOSE, L.CLOSE_TIP end)
    window.rows = {}
    for i = 1, WINDOW_ROWS do window.rows[i] = BuildRow(window, i, 5, WINDOW_TOP, WINDOW_W - 10) end
    window:Hide()
    Place()
end

local function Refresh()
    if not window or not window:IsShown() then return end
    local n = FillRows(window.rows, WINDOW_ROWS)
    if n == 0 or not ns.db.settings.dropWindow then window:Hide() return end
    window:SetHeight(WINDOW_TOP + math.min(n, WINDOW_ROWS) * ROW + 6)
    window.more:SetText(n > WINDOW_ROWS and string.format(L.DROPS_MORE, n - WINDOW_ROWS) or "")
end

function DropsUI.ResetPosition()
    wipe(ns.db.dropWindow)
    if window then Place() end
end

ns.Listen("DROP", function()
    if not ns.db.settings.dropWindow or UI.OnDropsTab() then return end
    if not window then BuildWindow() end
    window:Show()
    Refresh()
end)
ns.Listen("LOOT", Refresh)
ns.Listen("GROUP", Refresh)
ns.Listen("SETTINGS", Refresh)
