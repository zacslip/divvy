-- The Loot Tracker tab: one list with four views.
--   run     one raid's week: everyone here, or the benched players
--   player  what someone got this week (from a click on their name), or in the other raids (from a +n)
--   weeks   every past week's raids
-- A past raid uses "run" too, read only and with everyone in one list.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local Lists = {}
ns.Lists = Lists

local ROW, TOP = 21, 80          -- row height, and where the rows start
local MAX_ROWS, MAX_RAIDS = 20, 6
local X = { num = 8, icon = 40, name = 62, raid = 236, session = 236, week = 306, other = 356, came = 426, last = 506, btn = 678 }

local page
local at = { view = "run" }      -- { view, key = the run (nil: the raid going on), name = the player }
local back = {}                  -- where Back goes, latest last
local first = 1                  -- the first row showing

local function Go(to, fresh)
    if fresh then wipe(back) else back[#back + 1] = at end
    at, first = to, 1
    UI.Refresh()
end
function Lists.ShowCurrent() Go({ view = "run" }, true) end
function Lists.ShowWeeks() Go({ view = "weeks" }) end
function Lists.ShowRun(key) Go({ view = "run", key = key }) end
function Lists.ShowElsewhere(run, name) Go({ view = "player", key = run.key, name = name }) end

function Lists.ShowPlayer(run, name) Go({ view = "player", key = run.key, name = name, all = true }) end

function Lists.Move(by)
    first = first + by
    UI.Refresh()
end

---------------------------------------------------------------------------------------------------

local function BuildRow(parent, i)
    local r = CreateFrame("Frame", nil, parent)
    r:SetPoint("TOPLEFT", 4, -TOP - (i - 1) * ROW)
    r:SetSize(UI.INNER_W - 8, ROW)
    if i % 2 == 1 then
        local stripe = r:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.04)
    end
    r.num = UI.Text(r, "", "GameFontDisableSmall", X.num, -5, 24, "RIGHT")
    r.icon = UI.ClassIcon(r, X.icon, -2, 16)
    r.name = UI.Text(r, "", "GameFontHighlight", X.name, -4, X.raid - X.name - 6)
    r.raid = UI.Text(r, "", "GameFontHighlight", X.raid, -4, X.came - X.raid - 6)
    r.loot = UI.Item(r, X.raid, -2, 17, X.last - X.raid - 40)
    r.open = CreateFrame("Button", nil, r)       -- over the name
    r.open:SetPoint("TOPLEFT", X.name - 4, -1)
    r.open:SetSize(X.raid - X.name, ROW - 2)
    local hl = r.open:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.12)
    r.open:SetScript("OnClick", function() ns.Safe(Lists.ShowPlayer, page.run, r.item.name) end)
    UI.Tip(r.open, function() return r.item.name, L.PLAYER_TIP end)
    r.session = UI.Text(r, "", "GameFontHighlight", X.session, -4, 60, "CENTER")
    r.week = UI.Text(r, "", "GameFontNormal", X.week, -4, 44, "CENTER")
    r.other = UI.OtherLink(r, X.other, -2, 60, 17)
    r.came = UI.Text(r, "", "GameFontHighlightSmall", X.came, -5, 60, "CENTER")
    r.lastItem = UI.Item(r, X.last, -2, 17)
    r.last = UI.Text(r, "", "GameFontHighlightSmall", X.last + 22, -5, X.btn - X.last - 28)
    r.minus = UI.Button(r, L.MINUS, 38, X.btn, -1, function() Loot.TakeBack(page.run, r.item.name) end, 19)
    r.plus = UI.Button(r, L.PLUS, 38, X.btn + 42, -1, function() ns.Drops.Plus(page.run, r.item.name, r.item.class) end, 19)
    r.view = UI.Button(r, L.VIEW, 80, X.btn, -1, function() Lists.ShowRun((r.item.run or r.item).key) end, 19)
    UI.Tip(r.minus, function() return string.format(L.MINUS_TIP, r.item.name) end)
    UI.Tip(r.plus, function() return UI.PlusTip(page.run, r.item.name) end)
    return r
end

function Lists.Build(parent)
    page = UI.Box(parent, 0, 0, UI.INNER_W, 100)
    -- The week's raids along the top: pick one to see its loot.
    page.raids = {}
    for i = 1, MAX_RAIDS do
        local b = UI.Button(page, "", 108, 8 + (i - 1) * 112, -7, function() Go({ view = "run", key = page.raids[i].key }, true) end)
        page.raids[i] = b
    end
    page.back = UI.Button(page, L.BACK, 74, UI.INNER_W - 84, -7, function()
        at, first = table.remove(back) or { view = "run" }, 1
        UI.Refresh()
    end)
    page.title = UI.Text(page, "", "GameFontNormalLarge", 12, -38, 440)
    page.bench = UI.Button(page, "", 124, X.came + 4, -35, function() UI.bench = not UI.bench; first = 1; UI.Refresh() end)
    UI.Tip(page.bench, UI.BenchTip)
    page.shown = UI.Text(page, "", "GameFontDisableSmall", X.btn - 100, -40, 116, "RIGHT")
    page.up = UI.Button(page, "^", 22, X.btn + 24, -35, function() Lists.Move(-page.fits) end)
    page.down = UI.Button(page, "v", 22, X.btn + 50, -35, function() Lists.Move(page.fits) end)
    page.heads = {}
    for _, h in ipairs({ { "name" }, { "raid" }, { "session", 60, -5 }, { "week", 44 }, { "other", 70, -5 }, { "came", 60 }, { "last" } }) do
        local key, w = h[1], h[2]
        page.heads[key] = UI.Text(page, "", "GameFontDisableSmall", X[key] + 4 + (h[3] or 0), -64, w and w - 2 * (h[3] or 0) or nil, "CENTER")
    end
    page.empty = UI.Text(page, "", "GameFontDisable", 20, -120, UI.INNER_W - 40, "CENTER")
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta) ns.Safe(Lists.Move, delta > 0 and -3 or 3) end)
    page.rows = {}
    for i = 1, MAX_ROWS do page.rows[i] = BuildRow(page, i) end
    return page
end

---------------------------------------------------------------------------------------------------

local HEADS = {
    run = { name = L.COL_PLAYER, week = L.COL_WEEK, other = L.COL_OTHER_LONG, came = L.COL_CAME, last = L.COL_LAST },
    player = { name = L.COL_RAID, raid = L.COL_ITEM, last = L.COL_WHEN },
    weeks = { name = L.COL_WEEK, raid = L.COL_RAID, came = L.COL_LOOT, last = L.COL_TOP },
}

local function Find(runs, key)
    for _, run in ipairs(runs) do if run.key == key then return run end end
end

local function Fill(r, item, current)
    local v = at.view
    UI.SetClassIcon(r.icon, v == "run" and item.class or nil)
    r.raid:SetText(v == "weeks" and item.name or "")
    r.session:SetText(v == "run" and current and UI.Count(item.session) or "")
    r.week:SetText(v == "run" and UI.Count(item.week) or "")
    r.other.Set(page.run, v == "run" and item or nil)
    r.loot.Set(v == "player" and item.i or nil)
    r.lastItem.Set(v == "run" and item.item or nil)
    r.open:SetShown(v == "run" and page.run ~= nil)
    if v == "run" then
        r.name:SetText(UI.Name(item.name, item.class))
        r.came:SetText(string.format(L.CAME, item.came, item.of))
        r.last:SetText(item.last and UI.Moment(item.last) or "")
    elseif v == "player" then
        r.name:SetText(item.run.name)
        r.came:SetText("")
        r.last:SetText(UI.Moment(item.t))
    else
        local top, class, n = Loot.Top(item)
        r.name:SetText(UI.WeekDates(item.wk))
        r.came:SetText(ns.GOLD .. item.n .. "|r")
        r.last:SetText(UI.Name(top, class) .. " (" .. n .. ")")
    end
    r.view:SetShown(v ~= "run")
    r.plus:SetShown(v == "run" and current)
    r.minus:SetShown(v == "run" and current)
    r.minus:SetEnabled(v == "run" and item.week > 0)
end

function Lists.Refresh(h, runs, now)
    page:SetHeight(h)
    page.fits = math.min(MAX_ROWS, math.floor((h - TOP - 6) / ROW))
    local run = at.key and Find(runs, at.key) or nil
    if at.view == "player" and not run then at = { view = "run" } end
    if at.view == "run" and not run then run = now end
    page.run = run
    local current = run == nil or run.wk == Loot.Week()      -- this week: counts can still change

    local items, title, empty, benched
    if at.view == "weeks" then
        items, title, empty = Loot.Past(runs), L.PAST_WEEKS, L.HISTORY_EMPTY
    elseif at.view == "player" then
        items, title, empty = Loot.Pieces(runs, run, at.name, at.all), string.format(at.all and L.PLAYER_TITLE or L.OTHER_TITLE, at.name), ""
    else
        local main, bench = Loot.Rows(runs, run, UI.Here(run, now))
        if current then
            benched = #bench
            items, empty = UI.bench and bench or main, UI.bench and L.BENCH_EMPTY or L.LIST_EMPTY
        else
            -- A past raid: everyone who was in it, in one list.
            for _, p in ipairs(bench) do main[#main + 1] = p end
            items, empty = Loot.Rows(runs, run, main), ""
        end
        title = run and (run.name .. (UI.bench and benched and ": " .. L.BENCHED_TITLE or "") .. "  " .. ns.GREY
            .. (current and "" or UI.WeekDates(run.wk) .. ", ") .. UI.Pieces(run.n) .. ", "
            .. (#run.s == 1 and L.SESSION or string.format(L.SESSIONS, #run.s)) .. "|r") or L.NO_RUN
    end
    page.title:SetText(title)
    page.empty:SetText(#items == 0 and empty or "")
    page.back:SetShown(#back > 0)
    page.bench:SetShown(benched ~= nil and run ~= nil)
    page.bench:SetText(UI.bench and L.BENCH_BACK or string.format(L.BENCHED, benched or 0))

    for key, fs in pairs(page.heads) do fs:SetText(HEADS[at.view][key] or "") end
    if at.view == "run" and current and run then
        page.heads.session:SetText(run.live and L.COL_SESSION or L.COL_LAST_SESSION)
    end
    local week = Loot.ThisWeek(runs)
    for i, b in ipairs(page.raids) do
        local w = week[i]
        b:SetShown(w ~= nil)
        if w then
            b.key = w.key
            b:SetText(w.name)
            if run and w.key == run.key and at.view == "run" then b:LockHighlight() else b:UnlockHighlight() end
        end
    end

    first = math.max(1, math.min(first, #items - page.fits + 1))
    local last, scroll = math.min(#items, first + page.fits - 1), #items > page.fits
    page.shown:SetShown(scroll); page.up:SetShown(scroll); page.down:SetShown(scroll)
    page.shown:SetText(string.format(L.SHOWN, first, last, #items))
    page.up:SetEnabled(first > 1)
    page.down:SetEnabled(last < #items)
    for i, r in ipairs(page.rows) do
        local item = i <= page.fits and items[first + i - 1] or nil
        r:SetShown(item ~= nil)
        if item then
            r.item = item
            r.num:SetText(tostring(first + i - 1))
            Fill(r, item, current and run ~= nil)
        end
    end
end
