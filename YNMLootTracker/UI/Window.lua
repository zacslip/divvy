-- The window: Roster (the raid's groups with +1 buttons, and the totals beside them), the Loot Tracker
-- tab (UI/Lists.lua), and along the bottom past weeks and the weekly reset. Built when first opened.
-- Escape is handled on our own frame; never UISpecialFrames or the panel functions, which taint
-- Blizzard's UI on Forever.
local ADDON, ns = ...
local L = ns.L
local UI, Loot, Group = ns.UI, ns.Loot, ns.Group

local PAD, TOP, FOOT = 12, 62, 68    -- side margin, where the pages start, the bottom strip's height
local GROUP_W, GAP, TOTALS_W = 250, 6, 262
UI.INNER_W = 2 * GROUP_W + 2 * GAP + TOTALS_W
local W = UI.INNER_W + 2 * PAD

-- Four groups (a 20-player raid) or eight (up to 40): row height, and the height of the whole block.
local SMALL = { groups = 4, row = 27, box = 170 }
local BIG = { groups = 8, row = 19, box = 126 }
for _, m in ipairs({ SMALL, BIG }) do m.h = m.groups / 2 * (m.box + GAP) - GAP end

-- The totals panel: row height, where they start, and the room for the Benched button under them.
local TOTAL_ROW, TOTAL_TOP, TOTAL_FOOT = 13, 56, 28
local function TotalsFit(mode) return math.floor((mode.h - TOTAL_TOP - TOTAL_FOOT) / TOTAL_ROW) end
local HISTORY_SHOWN = 3

local frame, roster, lists, drops, settings, foot
local tabs, current = {}, "roster"
UI.bench = false                 -- the lists show the benched players instead of the raid

-- Who's here, for a run's list: the raid group I'm in for the raid going on (or up next), else nil =
-- whoever was in its latest session.
function UI.Here(run, now)
    if run == now and Group.raid and #Group.people > 0 then return Group.people end
end

function UI.BenchTip()
    if UI.bench then return nil end
    return L.BENCHED_TIP, L.BENCHED_TIP_2
end

-- Is the New Loot tab on the screen? (Then the loot window needn't show.)
function UI.OnDropsTab() return frame ~= nil and frame:IsShown() and current == "drops" end

-- A +1 counts the loot that player has waiting, when there is some.
function UI.PlusTip(run, name)
    local d = ns.Drops.For(run, name)
    return string.format(L.PLUS_TIP, name), d and d.n or L.PLUS_TIP_2
end

local function OpenLists(show, ...)
    current = "loot"
    show(...)
end

-- The blue +n: loot from the week's other raids. A click lists it.
function UI.OtherLink(parent, x, y, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(w, h)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(0.4, 0.75, 1, 0.2)
    function b.Set(run, item)
        b.run, b.item = run, item
        b:SetShown(run ~= nil and item ~= nil and item.other > 0)
        b.text:SetText(item and "|cff66bbff" .. string.format(L.OTHER, item.other) .. "|r" or "")
    end
    b:SetScript("OnClick", function() ns.Safe(OpenLists, ns.Lists.ShowElsewhere, b.run, b.item.name) end)
    UI.Tip(b, function() return string.format(L.OTHER_TIP, b.item.name, b.item.other), L.OTHER_TIP_2 end)
    return b
end

---------------------------------------------------------------------------------------------------
-- Roster page

local function BuildGroup(parent, g)
    local box = UI.Box(parent, 0, 0, GROUP_W, SMALL.box)
    UI.BoxTitle(box, string.format(L.GROUP, g), GROUP_W)
    box.rows = {}
    for i = 1, 5 do
        local r = CreateFrame("Frame", nil, box)
        r.icon = UI.ClassIcon(r, 2, -2, 16)
        r.name = UI.Text(r, "", "GameFontHighlight", 23, -4, 120)
        r.other = UI.OtherLink(r, 146, -1, 28, 17)
        r.count = UI.Text(r, "", "GameFontNormal", 174, -4, 20, "RIGHT")
        r.plus = UI.Button(r, L.PLUS, 36, 200, 0, function() ns.Drops.Plus(roster.run, r.person.name, r.person.class) end, 19)
        if r.plus.SetMotionScriptsWhileDisabled then r.plus:SetMotionScriptsWhileDisabled(true) end
        UI.Tip(r.plus, function()
            if not r.plus:IsEnabled() then return L.PLUS_OFF, L.PLUS_OFF_2 end
            return UI.PlusTip(roster.run, r.person.name)
        end)
        box.rows[i] = r
    end
    return box
end

local T = { num = 8, name = 32, session = 140, week = 188, other = 224 }     -- the totals' columns
local function BuildTotals(parent)
    local t = UI.Box(parent, 2 * GROUP_W + 2 * GAP, 0, TOTALS_W, SMALL.h)
    t.title = UI.BoxTitle(t, L.TOTALS, TOTALS_W)
    t.raid = UI.Text(t, "", "GameFontHighlightSmall", 4, -26, TOTALS_W - 8, "CENTER")
    UI.Text(t, "#", "GameFontDisableSmall", T.num, -41, 18, "RIGHT")
    UI.Text(t, L.COL_PLAYER, "GameFontDisableSmall", T.name, -41)
    t.session = UI.Text(t, "", "GameFontDisableSmall", T.session, -41, 46, "CENTER")
    UI.Text(t, L.COL_WEEK, "GameFontDisableSmall", T.week, -41, 34, "CENTER")
    UI.Text(t, L.COL_OTHER, "GameFontDisableSmall", T.other - 2, -41, 36, "CENTER")
    t.rows = {}
    for i = 1, TotalsFit(BIG) do
        local y = -TOTAL_TOP - (i - 1) * TOTAL_ROW
        t.rows[i] = {
            num = UI.Text(t, "", "GameFontDisableSmall", T.num, y, 18, "RIGHT"),
            name = UI.Text(t, "", "GameFontHighlightSmall", T.name, y, T.session - T.name - 2),
            session = UI.Text(t, "", "GameFontHighlightSmall", T.session, y, 46, "CENTER"),
            week = UI.Text(t, "", "GameFontNormalSmall", T.week, y, 34, "CENTER"),
            other = UI.OtherLink(t, T.other, y + 1, 32, TOTAL_ROW),
        }
    end
    t.bench = UI.Button(t, "", 140, 0, 0, function() UI.bench = not UI.bench; UI.Refresh() end, 20)
    t.bench:ClearAllPoints()
    t.bench:SetPoint("BOTTOM", 0, 5)
    UI.Tip(t.bench, UI.BenchTip)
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

local function RefreshGroups(mode, run, rows)
    local by, counts = {}, {}
    for _, r in ipairs(rows) do counts[r.name] = r end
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
            r:SetPoint("TOPLEFT", 6, -27 - (i - 1) * mode.row)
            r:SetSize(GROUP_W - 12, mode.row)
            if p then
                r.person = p
                UI.SetClassIcon(r.icon, p.class)
                r.name:SetText(UI.Name(p.name, p.class, p.online))
                local c = counts[p.name]
                r.count:SetText(c and c.week > 0 and tostring(c.week) or "")
                r.other.Set(run, c)
                r.plus:SetEnabled(run ~= nil and run.live == true)
            end
        end
    end
end

local function RefreshTotals(mode, run, main, bench)
    local t, list = roster.totals, UI.bench and bench or main
    t:SetHeight(mode.h)
    t.title:SetText(UI.bench and L.BENCHED_TITLE or L.TOTALS)
    t.raid:SetText(run and (run.name .. ", " .. UI.WeekDates(run.wk)) or L.NO_RUN)
    local live = run ~= nil and run.live == true
    t.session:SetText(live and L.COL_SESSION or "")
    local fits = TotalsFit(mode)
    local cut = #list > fits         -- then the last line says how many more there are
    for i, r in ipairs(t.rows) do
        local p = i <= (cut and fits - 1 or fits) and list[i] or nil
        r.num:SetText(p and tostring(i) or "")
        r.name:SetText(p and UI.Name(p.name, p.class) or "")
        r.session:SetText(p and live and UI.Count(p.session) or "")
        r.week:SetText(p and UI.Count(p.week) or "")
        r.other.Set(run, p)
        if cut and i == fits then r.name:SetText(ns.GREY .. string.format(L.MORE, #list - fits + 1) .. "|r") end
        r.name:SetWidth(cut and i == fits and TOTALS_W - T.name - 8 or T.session - T.name - 2)
    end
    t.bench:SetText(UI.bench and L.BENCH_BACK or string.format(L.BENCHED, #bench))
    t.bench:SetEnabled(UI.bench or #bench > 0)
end

---------------------------------------------------------------------------------------------------
-- The bottom strip: past weeks, and the weekly reset.

local function BuildFoot()
    foot = CreateFrame("Frame", nil, frame)
    foot:SetSize(UI.INNER_W, FOOT)
    local historyW = UI.INNER_W - TOTALS_W - GAP
    local h = UI.Box(foot, 0, 0, historyW, FOOT)
    UI.Text(h, L.HISTORY, "GameFontNormal", 10, -7)
    foot.all = UI.Button(h, L.ALL_WEEKS, 76, historyW - 84, -4, function() OpenLists(ns.Lists.ShowWeeks) end, 18)
    foot.none = UI.Text(h, L.HISTORY_EMPTY, "GameFontDisableSmall", 10, -34)
    foot.past = {}
    local each = math.floor((historyW - 16) / HISTORY_SHOWN)
    for i = 1, HISTORY_SHOWN do
        local c = CreateFrame("Frame", nil, h)
        c:SetPoint("TOPLEFT", 10 + (i - 1) * each, -25)
        c:SetSize(each - 4, 40)
        c.raid = UI.Text(c, "", "GameFontHighlightSmall", 0, 0, each - 56)
        c.dates = UI.Text(c, "", "GameFontDisableSmall", 0, -12, each - 56)
        c.top = UI.Text(c, "", "GameFontDisableSmall", 0, -24, each - 6)
        c.view = UI.Button(c, L.VIEW, 42, each - 52, 0, function() OpenLists(ns.Lists.ShowRun, c.key) end, 17)
        foot.past[i] = c
    end
    local b = UI.Box(foot, historyW + GAP, 0, TOTALS_W, FOOT)
    foot.reset = UI.Text(b, "", "GameFontNormalSmall", 8, -8, TOTALS_W - 16, "CENTER")
    foot.live = UI.Text(b, "", "GameFontHighlightSmall", 8, -22, TOTALS_W - 16, "CENTER")
    foot.share = UI.Text(b, "", "GameFontDisableSmall", 8, -42, TOTALS_W - 16, "CENTER")
end

local function RefreshFoot(runs, now)
    local past = Loot.Past(runs)
    foot.none:SetShown(#past == 0)
    foot.all:SetShown(#past > HISTORY_SHOWN)
    for i, c in ipairs(foot.past) do
        local run = past[i]
        c:SetShown(run ~= nil)
        if run then
            local top, _, n = Loot.Top(run)
            c.key = run.key
            c.raid:SetText(run.name)
            c.dates:SetText(UI.WeekDates(run.wk))
            c.top:SetText(string.format(L.TOP, top, n))
        end
    end
    foot.reset:SetText(string.format(L.RESETS, UI.Moment(Loot.WeekStart(Loot.Week() + 1))))
    foot.live:SetText(now and now.live and string.format(L.LIVE, #now.s, UI.Clock(now.s[#now.s].at)) or L.NOT_LIVE)
    foot.share:SetText(ns.Share.Status())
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
    local runs = Loot.Runs()
    local now = Loot.Now(runs)
    roster:SetShown(current == "roster")
    lists:SetShown(current == "loot")
    drops:SetShown(current == "drops")
    settings:SetShown(current == "settings")
    local waiting = #ns.Drops.List()
    tabs.drops:SetText(waiting > 0 and string.format(L.TAB_DROPS_N, waiting) or L.TAB_DROPS)
    if current == "drops" then
        ns.DropsUI.RefreshPage(mode.h)
    elseif current == "settings" then
        ns.SettingsUI.Refresh(mode.h)
    elseif current == "roster" then
        roster.run = now
        local main, bench = Loot.Rows(runs, now, UI.Here(now, now))
        RefreshGroups(mode, now, main)
        RefreshTotals(mode, now, main, bench)
    else
        ns.Lists.Refresh(mode.h, runs, now)
    end
    RefreshFoot(runs, now)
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

-- The crest over the top left corner (my faction's sign in our own ring), and the title plate.
local FACTION = { Horde = "ui-character-info-honor-icon-horde-c60", Alliance = "ui-character-info-honor-icon-alliance-c60" }
local function BuildHeader()
    local top = CreateFrame("Frame", nil, frame)     -- above the template's own title bar
    top:SetAllPoints()
    top:SetFrameLevel(frame:GetFrameLevel() + 20)
    local plate = top:CreateTexture(nil, "ARTWORK")
    plate:SetTexture("Interface\\AddOns\\YNMLootTracker\\Media\\title")
    plate:SetSize(400, 50)
    plate:SetPoint("CENTER", top, "TOP", 0, -6)
    local title = top:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("CENTER", plate, "CENTER", 0, 0)
    title:SetText(L.TITLE)

    local ring = top:CreateTexture(nil, "ARTWORK")
    ring:SetTexture("Interface\\AddOns\\YNMLootTracker\\Media\\ring")
    ring:SetSize(76, 76)
    ring:SetPoint("CENTER", top, "TOPLEFT", 24, -22)
    local atlas = FACTION[ns.Public(UnitFactionGroup("player"), "string") or ""]
    if atlas then
        local sign = top:CreateTexture(nil, "OVERLAY")
        sign:SetAtlas(atlas)
        sign:SetSize(50, 50)
        sign:SetPoint("CENTER", ring, "CENTER", 0, 0)
    end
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
        C_Timer.After(0, function() Keys(true) end)
    end)
    ns.OnEvent("PLAYER_REGEN_DISABLED", function() Keys(true) end)

    BuildHeader()
    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("TOPRIGHT", -16, -38)
    version:SetText("v" .. ns.VERSION)
    BuildTab("roster", L.TAB_ROSTER, 66, 110)
    BuildTab("loot", L.TAB_LOOT, 180, 130)
    BuildTab("drops", L.TAB_DROPS, 314, 130)
    BuildTab("settings", L.TAB_SETTINGS, 448, 100)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", PAD, -TOP)
    content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    BuildRoster(content)
    lists = ns.Lists.Build(content)
    drops = ns.DropsUI.BuildPage(content)
    settings = ns.SettingsUI.Build(content)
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
ns.Listen("SETTINGS", UI.Refresh)
-- An item's name arrived from the server.
ns.OnEvent("ITEM_DATA_LOAD_RESULT", UI.Refresh)
