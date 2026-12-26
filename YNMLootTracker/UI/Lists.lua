-- The Loot Tracker tab: one list that shows this week, a past week, or all the past weeks.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local Lists = {}
ns.Lists = Lists

local ROW, TOP = 21, 52          -- row height, and where the rows start
local MAX_ROWS = 22              -- as many as the tallest window fits
local X_NUM, X_ICON, X_NAME, X_LOOT, X_LAST, X_BTN = 8, 40, 62, 300, 370, 584

local page
local view, week = "current", nil    -- "current", "week" (then week is the past week) or "weeks"
local from = nil                     -- where Back goes from a past week: "current" or "weeks"
local first = 1                      -- the first row showing

local function Go(newView, newWeek, back)
    view, week, from, first = newView, newWeek, back, 1
    UI.Refresh()
end
function Lists.ShowCurrent() Go("current") end
function Lists.ShowWeeks() Go("weeks", nil, "current") end
function Lists.ShowWeek(w, back) Go("week", w, back or "current") end

local function Items()
    if view == "weeks" then return Loot.History() end
    if view == "week" then return Loot.Totals(week) end
    return Loot.Totals(Loot.Current(), ns.Group.people)
end

local function FillWeek(r, w)
    local top = Loot.Totals(w)[1]
    r.icon:Hide()
    r.name:SetText(UI.WeekDates(w))
    r.loot:SetText(tostring(#w.e))
    r.last:SetText(top and (UI.Name(top.name, top.class) .. " (" .. top.n .. ")") or "")
end

local function FillPlayer(r, p)
    UI.SetClassIcon(r.icon, p.class)
    r.name:SetText(UI.Name(p.name, p.class))
    r.loot:SetText(p.n > 0 and tostring(p.n) or ns.GREY .. "0|r")
    r.last:SetText(p.last and UI.Moment(p.last) or "")
end

local function BuildRow(parent, i)
    local r = CreateFrame("Frame", nil, parent)
    r:SetPoint("TOPLEFT", 4, -TOP - (i - 1) * ROW)
    r:SetSize(UI.INNER_W - 8, ROW)
    if i % 2 == 1 then
        local stripe = r:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.04)
    end
    r.num = UI.Text(r, "", "GameFontDisableSmall", X_NUM, -5, 24, "RIGHT")
    r.icon = UI.ClassIcon(r, X_ICON, -2, 16)
    r.name = UI.Text(r, "", "GameFontHighlight", X_NAME, -4, X_LOOT - X_NAME - 6)
    r.loot = UI.Text(r, "", "GameFontNormal", X_LOOT, -4, 40, "CENTER")
    r.last = UI.Text(r, "", "GameFontHighlightSmall", X_LAST, -5, X_BTN - X_LAST - 6)
    r.minus = UI.Button(r, L.MINUS, 38, X_BTN, -1, function() Loot.TakeBack(r.item.name) end, 19)
    r.plus = UI.Button(r, L.PLUS, 38, X_BTN + 42, -1, function() Loot.Add(r.item.name, r.item.class) end, 19)
    r.view = UI.Button(r, L.VIEW, 80, X_BTN, -1, function() Lists.ShowWeek(r.item, "weeks") end, 19)
    UI.Tip(r.minus, function() return string.format(L.MINUS_TIP, r.item.name) end)
    UI.Tip(r.plus, function() return string.format(L.PLUS_TIP, r.item.name) end)
    return r
end

local function Fits() return math.min(MAX_ROWS, math.floor((page.h - TOP - 6) / ROW)) end

function Lists.Move(by)
    first = first + by
    UI.Refresh()
end

function Lists.Build(parent)
    page = UI.Box(parent, 0, 0, UI.INNER_W, 100)
    page.title = UI.Text(page, "", "GameFontNormalLarge", 12, -10, 360)
    page.back = UI.Button(page, L.BACK, 70, UI.INNER_W - 82, -8, function()
        if view == "week" and from == "weeks" then Lists.ShowWeeks() else Lists.ShowCurrent() end
    end)
    page.shown = UI.Text(page, "", "GameFontDisableSmall", 380, -14, 160, "RIGHT")
    page.up = UI.Button(page, "^", 22, 546, -8, function() Lists.Move(-Fits()) end)
    page.down = UI.Button(page, "v", 22, 570, -8, function() Lists.Move(Fits()) end)
    page.colName = UI.Text(page, "", "GameFontDisableSmall", X_NAME + 4, -36)
    page.colLoot = UI.Text(page, L.COL_LOOT, "GameFontDisableSmall", X_LOOT + 4, -36, 40, "CENTER")
    page.colLast = UI.Text(page, "", "GameFontDisableSmall", X_LAST + 4, -36)
    page.empty = UI.Text(page, "", "GameFontDisable", 20, -80, UI.INNER_W - 40, "CENTER")
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta) ns.Safe(Lists.Move, delta > 0 and -3 or 3) end)
    page.rows = {}
    for i = 1, MAX_ROWS do page.rows[i] = BuildRow(page, i) end
    return page
end

function Lists.Refresh(h)
    page.h = h
    page:SetHeight(h)
    local items, fits = Items(), Fits()
    first = math.max(1, math.min(first, #items - fits + 1))
    local last = math.min(#items, first + fits - 1)

    if view == "weeks" then
        page.title:SetText(L.PAST_WEEKS)
    else
        local w = view == "week" and week or Loot.Current()
        local name = view == "week" and UI.WeekDates(w) or L.LIST_CURRENT
        page.title:SetText(name .. "  " .. ns.GREY .. UI.Pieces(#w.e) .. "|r")
    end
    page.colName:SetText(view == "weeks" and L.COL_WEEK or L.COL_PLAYER)
    page.colLast:SetText(view == "weeks" and L.COL_TOP or L.COL_LAST)
    page.back:SetShown(view ~= "current")
    page.empty:SetText(#items > 0 and "" or (view == "weeks" and L.HISTORY_EMPTY or L.LIST_EMPTY))
    local scroll = #items > fits
    page.shown:SetShown(scroll); page.up:SetShown(scroll); page.down:SetShown(scroll)
    page.shown:SetText(string.format(L.SHOWN, first, last, #items))
    page.up:SetEnabled(first > 1)
    page.down:SetEnabled(last < #items)

    for i, r in ipairs(page.rows) do
        local at = first + i - 1
        local item = i <= fits and items[at] or nil
        r:SetShown(item ~= nil)
        if item then
            r.item = item
            r.num:SetText(tostring(at))
            if view == "weeks" then FillWeek(r, item) else FillPlayer(r, item) end
            r.view:SetShown(view == "weeks")
            r.plus:SetShown(view == "current")
            r.minus:SetShown(view == "current")
            r.minus:SetEnabled(view == "current" and item.n > 0)
        end
    end
end
