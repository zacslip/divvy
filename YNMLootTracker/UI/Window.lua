-- The window: Roster (the raid's groups with +1 buttons, and the totals beside them), the Loot Tracker
-- tab (UI/Lists.lua), and along the bottom the last three weeks and Reset Week. Built when first opened.
-- Escape is handled on our own frame; never UISpecialFrames or the panel functions, which taint
-- Blizzard's UI on Forever.
local ADDON, ns = ...
local L = ns.L
local UI, Loot, Group = ns.UI, ns.Loot, ns.Group

local PAD, TOP, FOOT = 12, 62, 66    -- side margin, where the pages start, the bottom strip's height
local GROUP_W, GAP, TOTALS_W = 222, 6, 226
UI.INNER_W = 2 * GROUP_W + 2 * GAP + TOTALS_W
local W = UI.INNER_W + 2 * PAD

-- Four groups (a 20-player raid) or eight (up to 40): row height, and the height of the whole block.
local SMALL = { groups = 4, row = 25, box = 157 }
local BIG = { groups = 8, row = 19, box = 126 }
for _, m in ipairs({ SMALL, BIG }) do m.h = m.groups / 2 * (m.box + GAP) - GAP end

local TOTAL_ROW, TOTAL_TOP = 13, 56  -- the totals panel's rows
local MAX_TOTALS = math.floor((BIG.h - TOTAL_TOP - 4) / TOTAL_ROW)
local HISTORY_SHOWN = 3

local frame, roster, lists, foot
local tabs, current = {}, "roster"

---------------------------------------------------------------------------------------------------
-- Roster page

local function BuildGroup(parent, g)
    local box = UI.Box(parent, 0, 0, GROUP_W, SMALL.box)
    UI.BoxTitle(box, string.format(L.GROUP, g), GROUP_W)
    box.rows = {}
    for i = 1, 5 do
        local r = CreateFrame("Frame", nil, box)
        r.icon = UI.ClassIcon(r, 2, -2, 16)
        r.name = UI.Text(r, "", "GameFontHighlight", 23, -4, 124)
        r.count = UI.Text(r, "", "GameFontNormal", 148, -4, 20, "RIGHT")
        r.plus = UI.Button(r, L.PLUS, 36, 172, 0, function() Loot.Add(r.person.name, r.person.class) end, 19)
        UI.Tip(r.plus, function() return string.format(L.PLUS_TIP, r.person.name), L.PLUS_TIP_2 end)
        box.rows[i] = r
    end
    return box
end

local function BuildTotals(parent)
    local t = UI.Box(parent, 2 * GROUP_W + 2 * GAP, 0, TOTALS_W, SMALL.h)
    UI.BoxTitle(t, L.TOTALS, TOTALS_W)
    t.dates = UI.Text(t, "", "GameFontHighlightSmall", 4, -26, TOTALS_W - 8, "CENTER")
    UI.Text(t, "#", "GameFontDisableSmall", 8, -41, 18, "RIGHT")
    UI.Text(t, L.COL_PLAYER, "GameFontDisableSmall", 32, -41)
    UI.Text(t, L.COL_LOOT, "GameFontDisableSmall", TOTALS_W - 46, -41, 36, "CENTER")
    t.rows = {}
    for i = 1, MAX_TOTALS do
        local y = -TOTAL_TOP - (i - 1) * TOTAL_ROW
        t.rows[i] = {
            num = UI.Text(t, "", "GameFontDisableSmall", 8, y, 18, "RIGHT"),
            name = UI.Text(t, "", "GameFontHighlightSmall", 32, y, TOTALS_W - 82),
            loot = UI.Text(t, "", "GameFontNormalSmall", TOTALS_W - 46, y, 36, "CENTER"),
        }
    end
    return t
end

local function BuildRoster(parent)
    roster = CreateFrame("Frame", nil, parent)
    roster:SetAllPoints()
    roster.groups = {}
    for g = 1, 8 do roster.groups[g] = BuildGroup(roster, g) end
    roster.totals = BuildTotals(roster)
    roster.empty = UI.Text(roster, "", "GameFontDisable", 30, -100, 2 * GROUP_W + GAP - 60, "CENTER")
    roster.empty:SetWordWrap(true)
end

-- Eight groups once anyone is in group 5 or later.
local function Mode()
    for _, p in ipairs(Group.people) do if p.group > 4 then return BIG end end
    return SMALL
end

local function RefreshGroups(mode)
    local by, counts = {}, Loot.Counts()
    for _, p in ipairs(Group.people) do
        by[p.group] = by[p.group] or {}
        table.insert(by[p.group], p)
    end
    local any = #Group.people > 0
    roster.empty:SetText(any and "" or (Group.unread and L.READING or L.NOT_IN_RAID))
    for g, box in ipairs(roster.groups) do
        box:SetShown(any and g <= mode.groups)
        box:SetHeight(mode.box)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", (g - 1) % 2 * (GROUP_W + GAP), -math.floor((g - 1) / 2) * (mode.box + GAP))
        for i, r in ipairs(box.rows) do
            local p = by[g] and by[g][i]
            r:SetShown(p ~= nil)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * mode.row)
            r:SetSize(GROUP_W - 12, mode.row)
            if p then
                r.person = p
                UI.SetClassIcon(r.icon, p.class)
                r.name:SetText(UI.Name(p.name, p.class, p.online))
                local n = counts[p.name] or 0
                r.count:SetText(n > 0 and tostring(n) or "")
            end
        end
    end
end

local function RefreshTotals(mode)
    local t = roster.totals
    t:SetHeight(mode.h)
    local week = Loot.Current()
    local list = Loot.Totals(week, Group.people)
    t.dates:SetText(UI.WeekDates(week))
    local fits = math.floor((mode.h - TOTAL_TOP - 4) / TOTAL_ROW)
    local cut = #list > fits         -- then the last line says how many more there are
    for i, r in ipairs(t.rows) do
        local p = i <= (cut and fits - 1 or fits) and list[i] or nil
        r.num:SetText(p and tostring(i) or "")
        r.name:SetText(p and UI.Name(p.name, p.class) or "")
        r.loot:SetText(p and (p.n > 0 and tostring(p.n) or ns.GREY .. "0|r") or "")
        if cut and i == fits then r.name:SetText(ns.GREY .. string.format(L.MORE, #list - fits + 1) .. "|r") end
    end
end

---------------------------------------------------------------------------------------------------
-- The bottom strip: past weeks, and the reset.

local function OpenLists(show, ...)
    current = "loot"
    show(...)
end

local function BuildFoot()
    foot = CreateFrame("Frame", nil, frame)
    foot:SetSize(UI.INNER_W, FOOT)
    local historyW = UI.INNER_W - TOTALS_W - GAP
    local h = UI.Box(foot, 0, 0, historyW, FOOT)
    UI.Text(h, L.HISTORY, "GameFontNormal", 10, -8)
    foot.all = UI.Button(h, L.ALL_WEEKS, 76, historyW - 84, -5, function() OpenLists(ns.Lists.ShowWeeks) end, 18)
    foot.none = UI.Text(h, L.HISTORY_EMPTY, "GameFontDisableSmall", 10, -34)
    foot.weeks = {}
    local each = math.floor((historyW - 16) / HISTORY_SHOWN)
    for i = 1, HISTORY_SHOWN do
        local c = CreateFrame("Frame", nil, h)
        c:SetPoint("TOPLEFT", 10 + (i - 1) * each, -28)
        c:SetSize(each - 4, 32)
        c.dates = UI.Text(c, "", "GameFontHighlightSmall", 0, 0, each - 52)
        c.top = UI.Text(c, "", "GameFontDisableSmall", 0, -14, each - 6)
        c.view = UI.Button(c, L.VIEW, 42, each - 50, 4, function() OpenLists(ns.Lists.ShowWeek, c.week) end, 17)
        foot.weeks[i] = c
    end

    -- Two clicks, so one stray click can't end the week.
    local x = historyW + GAP
    foot.reset = UI.Button(foot, L.RESET, TOTALS_W, x, -2, function()
        if not foot.armed then
            foot.armed = GetTime()
            local mine = foot.armed
            C_Timer.After(5, function() if foot.armed == mine then foot.armed = nil; UI.Refresh() end end)
            UI.Refresh()
            return
        end
        foot.armed = nil
        ns.Lists.ShowCurrent()
        Loot.Reset()
    end, 28)
    local hint = UI.Text(foot, L.RESET_TIP, "GameFontDisableSmall", x, -34, TOTALS_W, "CENTER")
    hint:SetWordWrap(true)
end

local function RefreshFoot()
    local history = Loot.History()
    foot.none:SetShown(#history == 0)
    foot.all:SetShown(#history > HISTORY_SHOWN)
    for i, c in ipairs(foot.weeks) do
        local w = history[i]
        c:SetShown(w ~= nil)
        if w then
            local top = Loot.Totals(w)[1]
            c.week = w
            c.dates:SetText(UI.WeekDates(w))
            c.top:SetText(string.format(L.TOP, top.name, top.n))
        end
    end
    if not Loot.CanReset() then foot.armed = nil end
    foot.reset:SetEnabled(Loot.CanReset())
    foot.reset:SetText(foot.armed and L.RESET_SURE or L.RESET)
end

---------------------------------------------------------------------------------------------------
-- The window itself

function UI.Refresh()
    if not frame or not frame:IsShown() then return end
    local mode = Mode()
    frame:SetHeight(TOP + mode.h + GAP + FOOT + PAD)
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", PAD, -TOP - mode.h - GAP)
    for key, b in pairs(tabs) do
        if key == current then b:LockHighlight() else b:UnlockHighlight() end
        b.sel:SetShown(key == current)
    end
    roster:SetShown(current == "roster")
    lists:SetShown(current == "loot")
    if current == "roster" then
        RefreshGroups(mode)
        RefreshTotals(mode)
    else
        ns.Lists.Refresh(mode.h)
    end
    RefreshFoot()
end

local function BuildTab(key, label, x, w)
    local b = UI.Button(frame, label, w, x, -30, function()
        current = key
        if key == "loot" then ns.Lists.ShowCurrent() else UI.Refresh() end
    end, 25)
    b.sel = b:CreateTexture(nil, "OVERLAY")
    b.sel:SetColorTexture(1, 0.82, 0, 1)
    b.sel:SetPoint("BOTTOMLEFT", 8, 2)
    b.sel:SetPoint("BOTTOMRIGHT", -8, 2)
    b.sel:SetHeight(2)
    tabs[key] = b
end

local function Place()
    frame:ClearAllPoints()
    local w = ns.db.window
    if w.point then
        frame:SetPoint(w.point, UIParent, w.relPoint or w.point, w.x or 0, w.y or 0)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -80)
    end
end

-- Keys pass through to the game except the Escape that closes the window. The game doesn't let
-- addons change that in a fight: Escape still closes the window then, but the game sees it too.
local function Keys(pass)
    if not InCombatLockdown() then frame:SetPropagateKeyboardInput(pass) end
end

local function Build()
    frame = CreateFrame("Frame", "YNMLootTrackerFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(W, TOP + SMALL.h + GAP + FOOT + PAD)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        local w = ns.db.window
        w.point, w.relPoint, w.x, w.y = point, relPoint, x, y
    end)
    frame:Hide()
    Place()
    UI.PlainClose(frame)

    frame:EnableKeyboard(true)
    Keys(true)
    frame:SetScript("OnKeyDown", function(self, key)
        Keys(key ~= "ESCAPE")
        if key == "ESCAPE" then self:Hide() end
    end)
    frame:SetScript("OnShow", function(self)
        self:Raise()
        Keys(true)
        ns.Safe(Group.Scan)          -- (redraws the window)
    end)
    -- Right after the Escape that closed it, let keys through again, so a window opened later (even in
    -- a fight, when this can't change) never eats them.
    frame:SetScript("OnHide", function()
        foot.armed = nil
        C_Timer.After(0, function() Keys(true) end)
    end)
    ns.OnEvent("PLAYER_REGEN_DISABLED", function() Keys(true) end)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -5)
    title:SetText(L.TITLE)
    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("TOPRIGHT", -16, -38)
    version:SetText("v" .. ns.VERSION)
    BuildTab("roster", L.TAB_ROSTER, PAD, 110)
    BuildTab("loot", L.TAB_LOOT, PAD + 114, 130)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", PAD, -TOP)
    content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    BuildRoster(content)
    lists = ns.Lists.Build(content)
    BuildFoot()
    if ns.Dev then ns.Dev.Build(frame) end       -- only in a copy installed from source
end

function UI.Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

function UI.ResetPosition()
    wipe(ns.db.window)
    if frame then Place() end
end

ns.Listen("GROUP", UI.Refresh)
ns.Listen("LOOT", UI.Refresh)
