-- The Raid tab: one of this week's raids by group, what everyone has had from it, +1 (or -1 with the key held),
-- the loot nobody has been given yet, and the week's loot totals down the right. It opens on the raid I'm in; the list at the top picks another.
local ADDON, ns = ...
local L = ns.L
local UI, Loot, Group = ns.UI, ns.Loot, ns.Group

local Raid = {}
ns.RaidUI = Raid

local GROUP_W, GAP = 400, 6
local LEFT_W = 2 * GROUP_W + GAP                 -- two groups side by side; the loot totals fill the rest
local TOTALS_W = UI.INNER_W - LEFT_W - GAP
local HEAD, STRIP = 28, 74
-- Four groups (up to 20 players) or eight: row height, box height, icon size.
local SMALL = { groups = 4, row = 27, box = 170, icon = 18, y = -1 }
local BIG = { groups = 8, row = 19, box = 126, icon = 14, y = -3 }
for _, m in ipairs({ SMALL, BIG }) do m.h = m.groups / 2 * (m.box + GAP) - GAP end
local MAX_RAIDS, BENCH_ROW = 12, 27

local page
local picked                     -- a session's ID in the raid picked from the list; nil: the raid I'm in
local view                       -- nil, or "bench"
local benchFirst = 1

---------------------------------------------------------------------------------------------------
-- What's showing

-- The runs, the one showing (nil: my raid group before it's inside, or nothing yet), and who's in it.
local function Look(pick)
    local run, runs
    if pick then run, runs = Loot.FindAny(pick) end      -- (an earlier week's, when it still had loot to give out)
    if not run then
        runs = Loot.Runs()
        run = Loot.Now(runs)
        -- In a raid group but not inside: the next raid isn't known yet, and the last one isn't it.
        if Group.raid and #Group.people > 0 and not (run and run.live) then run = nil end
    end
    local people
    if Group.raid and #Group.people > 0 and (run == nil or run.live) then people = Group.people else people = Loot.People(run) end
    return runs, run, people
end
local function Now()
    if picked and not Loot.FindAny(picked) then picked = nil end
    return Look(picked)
end
function Raid.Live() return Look(nil) end        -- the raid I'm in, whatever is picked here
local function Run() return (select(2, Now())) end

function Raid.ShowCurrent() picked, view = nil, nil end

local function Where(run)
    if run.live then return L.NOW end
    return string.format(run.wk == Loot.Week() and L.LAST_MINE or L.OLD_MINE, UI.Date(run.s[1].at))
end
-- "this week" in a text, or "that week" while the raid showing is from an earlier one.
local function When(text)
    if page.run and page.run.wk ~= Loot.Week() then return (text:gsub(L.THIS, L.THAT)) end
    return text
end

---------------------------------------------------------------------------------------------------
-- The list of raids

local list, listFirst = nil, 1
local function ListBuild()
    list = UI.Panel(page, 340)
    list.rows = {}
    for i = 1, MAX_RAIDS do
        local b = CreateFrame("Button", nil, list)
        b:SetPoint("TOPLEFT", 5, -6 - (i - 1) * 28)
        b:SetSize(330, 27)
        b.on = UI.Fill(b, 0, 0, 330, 27, 1, 0.82, 0, 0.16)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.12)
        b.name = UI.Text(b, "", "GameFontHighlight", 8, -7, 136)
        b.sub = UI.Text(b, "", "GameFontDisableSmall", 146, -8, 180)
        b:SetScript("OnClick", function()
            picked, view = b.id, nil
            list:Hide()
            ns.Safe(UI.Refresh)
        end)
        list.rows[i] = b
    end
    list.count = UI.Text(list, "", "GameFontDisableSmall", 13, -10 - MAX_RAIDS * 28)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, d) listFirst = listFirst + (d > 0 and -1 or 1); ns.Safe(UI.Refresh) end)
end
local function ListRefresh(run)
    if not list or not list:IsShown() then return end
    local runs = Loot.Runs()
    local rows, now, id = {}, Loot.Now(runs), run and Loot.IdOf(run)
    if not (now and now.live) and Group.raid and #Group.people > 0 then rows[1] = { L.MY_GROUP, L.MY_GROUP_SUB } end
    for _, r in ipairs(runs) do
        -- The raid I'm in is what shows by itself: picking it goes back to following me.
        rows[#rows + 1] = { r.raid, Where(r), not r.live and Loot.IdOf(r) or nil, Loot.IdOf(r) }
    end
    -- Then earlier weeks' raids with loot still to give out, and the one showing even when it's all given out.
    local older = Loot.Older()
    local listed = not run or run.wk == Loot.Week()
    for _, r in ipairs(older) do listed = listed or Loot.IdOf(r) == id end
    if not listed then table.insert(older, 1, run) end
    for _, r in ipairs(older) do
        rows[#rows + 1] = { r.raid, UI.Date(r.s[1].at) .. ", " .. string.format(L.TO_GIVE, #Loot.Unassigned(r)), Loot.IdOf(r), Loot.IdOf(r) }
    end
    if #rows == 0 then rows[1] = { L.NO_RAID, "" } end
    listFirst = math.max(1, math.min(listFirst, #rows - MAX_RAIDS + 1))
    local more = #rows > MAX_RAIDS
    list.count:SetText(more and string.format(L.DROPS_MORE, listFirst, listFirst + MAX_RAIDS - 1, #rows) or "")
    for i, b in ipairs(list.rows) do
        local r = rows[listFirst + i - 1]
        b:SetShown(r ~= nil)
        if r then
            b.name:SetText(r[1])
            b.sub:SetText(r[2])
            b.id = r[3]
            b.on:SetShown(r[4] == id)
        end
    end
    list:SetHeight(12 + math.min(#rows, MAX_RAIDS) * 28 + (more and 16 or 0))
end

---------------------------------------------------------------------------------------------------
-- The +1 beside a name, here and in the small window. find() = the run it's for, parent() = the window it's in.
function Raid.AddPlus(r, x, find, parent, left)
    r.plus = UI.Button(r, L.PLUS, 42, x, 0, function()
        local p = r.person
        local go = UI.MinusHeld() and UI.Minus or UI.Plus
        go(find, p.name, p.class, parent(), r.plus, left)
    end, 19)
    if r.plus.SetMotionScriptsWhileDisabled then r.plus:SetMotionScriptsWhileDisabled(true) end
    UI.Tip(r.plus, function()
        local name = r.person.name
        if UI.MinusHeld() then return string.format(r.has and L.MINUS_TIP or L.MINUS_NONE, name) end
        if not r.plus:IsEnabled() then return L.PLUS_OFF, L.PLUS_OFF_2 end
        local pick = #Loot.Unassigned(find()) > 0
        return string.format(L.PLUS_TIP, name), string.format(pick and L.PLUS_TIP_PICK or L.PLUS_TIP_KEY, UI.KeyName())
    end)
end
function Raid.SetPlus(r, run)
    local minus = UI.MinusHeld()
    r.plus:SetText(minus and L.MINUS or L.PLUS)
    r.plus:SetEnabled(run ~= nil and (not minus or r.has))
end

-- What they looted from the run that isn't assigned yet, as text; nil for nothing.
function Raid.Waits(run, name)
    local out = {}
    for _, it in ipairs(Loot.Unassigned(run)) do if it.x.r == name then out[#out + 1] = UI.ItemName(it.x.i) end end
    return #out > 0 and table.concat(out, ", ") or nil
end

-- Lights up line (a player here, or a line of the loot totals) while the mouse is on o.
local over, Glow, Reveal
local function Lit(o, line)
    o:HookScript("OnEnter", function()
        over = line
        if line.person then Reveal(line.person.name) end
        Glow()
    end)
    o:HookScript("OnLeave", function() if over == line then over = nil; Glow() end end)
end

-- A player's row, in a group or on the bench

local function BuildRow(parent, w, left)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(w, 27)
    r.glow = UI.Fill(r, 4, 0, w - 8, 19, 1, 0.82, 0, 0.3)       -- the mouse is on them in the loot totals
    r.due = UI.Fill(r, 4, 0, w - 8, 19, 1, 1, 1, 0)      -- they looted something that isn't assigned yet
    r.icon = UI.ClassIcon(r, 8, -1, 18)
    r.role = r:CreateTexture(nil, "ARTWORK")
    r.role:SetSize(15, 15)
    r.role:SetPoint("TOPLEFT", 28, -2)
    r.name = CreateFrame("Button", nil, r)
    r.name:SetPoint("TOPLEFT", 44, 0)
    r.name:SetSize(128, 19)
    r.name.text = UI.Text(r.name, "", "GameFontHighlight", 2, -3, 126)
    local hl = r.name:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.12)
    r.name:SetScript("OnClick", function() ns.Safe(ns.HistoryUI.ShowPlayer, r.person.name) end)
    UI.Tip(r.name, function()
        return r.person.name, (r.waits and string.format(L.DUE_TIP, r.waits) .. "\n" or "") .. L.PLAYER_TIP
    end)
    r.n = UI.Text(r, "", "GameFontNormal", 172, -3, 20, "CENTER")      -- how many count
    r.none = UI.Text(r, "", "GameFontHighlightSmall", 196, -4)
    r.loot = UI.PieceRow(r, 196, -1, 4)
    r.other = CreateFrame("Button", nil, r)
    r.other:SetPoint("TOPLEFT", 278, -1)
    r.other:SetSize(62, 17)
    r.other.text = UI.Text(r.other, "", "GameFontHighlightSmall", 0, -3, 60, "RIGHT")
    r.other:SetScript("OnClick", function() ns.Safe(ns.HistoryUI.ShowPlayer, r.person.name) end)
    UI.Tip(r.other, function() return string.format(When(L.OTHER_TIP), r.person.name, r.otherN), table.concat(r.raids, ", ") end)
    Raid.AddPlus(r, w - 50, Run, function() return _G.DivvyFrame end, left)
    UI.HoverOnly(r)
    Lit(r, r)
    for _, o in ipairs({ r.name, r.other, r.plus }) do Lit(o, r) end
    for _, o in ipairs(r.loot.b) do Lit(o, r) end
    return r
end

local function Fill(r, p, runs, run, mode)
    r.person = p
    local items, n = Loot.Of(run, p.name)
    r.has, r.count = #items > 0, n
    r.icon:ClearAllPoints()
    r.icon:SetPoint("TOPLEFT", 8, mode.y)
    r.icon:SetSize(mode.icon, mode.icon)
    for _, t in ipairs({ r.glow, r.due }) do
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", 4, mode.row / 2 - 10)
        t:SetHeight(mode.row)
    end
    r.waits = Raid.Waits(run, p.name)
    UI.SetClassIcon(r.icon, p.class ~= "" and p.class or nil)
    UI.SetRoleIcon(r.role, p.role)
    r.name.text:SetText(UI.Name(p.name, p.class, p.online))
    r.loot.Set(items, mode.icon, nil, nil, mode.y)
    r.n:SetText(run and UI.Count(n) or "")
    r.none:SetText(#items == 0 and run and UI.GREEN .. L.NO_LOOT_YET .. "|r" or "")
    r.otherN, r.raids = Loot.Other(runs, run, p.name)
    r.other:SetShown(r.otherN > 0)
    r.other.text:SetText(UI.BLUE .. string.format(L.OTHER, r.otherN) .. "|r")
    Raid.SetPlus(r, run)
end

---------------------------------------------------------------------------------------------------
-- The loot totals: everyone from this week's raids and my raid group, with their loot from the raid showing, the
-- week, and all time. Most this week first, until a heading is clicked.

local TOTAL_ROW, TOTAL_ROWS, TOTAL_TOP = 16, 38, 50
local LIST_W = TOTALS_W - 18                     -- the scroll bar has the rest
local totalFirst = 1
local totalSort = { key = "total", up = false }
-- The player under the mouse in gold: their line in the totals, in their group, and the Benched button (and their
-- row there when it's open).
function Glow()
    local who = over and over:IsVisible() and (over.who or over.person and over.person.name) or nil
    for _, r in ipairs(page.totals.rows) do r.glow:SetShown(who ~= nil and r.who == who) end
    local function Light(r)
        local on = who ~= nil and r.person ~= nil and r.person.name == who
        r.glow:SetShown(on)
        UI.SetDue(r.due, r.waits ~= nil and not on)
    end
    for _, box in ipairs(page.groups) do for _, r in ipairs(box.rows) do Light(r) end end
    for _, r in ipairs(page.benched.rows) do Light(r) end
    local benched = who ~= nil and page.onBench[who] == true
    page.bench.glow:SetShown(benched)
    if benched or view == "bench" then page.bench:LockHighlight() else page.bench:UnlockHighlight() end
end

local everyone, room = {}, 1       -- the whole list, and how many lines there's room for

-- The part of the list that's scrolled to.
local function DrawTotals()
    local t = page.totals
    totalFirst = math.max(1, math.min(totalFirst, #everyone - room + 1))
    for i, r in ipairs(t.rows) do
        local p = i <= room and everyone[totalFirst + i - 1] or nil
        r:SetShown(p ~= nil)
        r.who = p and p.name
        if p then
            r.rank:SetText((ns.Names.InGuild(p.name) and ns.GOLD or ns.GREY) .. (totalFirst + i - 1) .. "|r")      -- gold: a guildie
            r.name:SetText(UI.Name(p.name, p.class))
            r.here:SetText(UI.Count(p.here))
            r.week:SetText(UI.Count(p.total))
            r.ever:SetText(UI.Count(p.ever))
        end
    end
    t.bar.Set(totalFirst, #everyone, room)
end
local function ScrollTo(first)
    totalFirst = first
    if GameTooltip then GameTooltip:Hide() end       -- it names whoever was on that line before
    DrawTotals()
    Glow()
end
-- Scrolls to someone when their line isn't showing.
function Reveal(name)
    for i, p in ipairs(everyone) do
        if p.name == name and (i < totalFirst or i >= totalFirst + room) then
            totalFirst = i - math.floor(room / 2)
            DrawTotals()
        end
    end
end

local function Totals()
    local t = UI.Box(page, LEFT_W + GAP, 0, TOTALS_W, 100)
    UI.BoxTitle(t, L.TOTALS, TOTALS_W)
    UI.Text(t, "#", "GameFontHighlightSmall", 8, -32, 20, "RIGHT")
    t.heads = {}
    for i = 1, 4 do t.heads[i] = UI.Heading(t, totalSort, function() totalFirst = 1; UI.Refresh() end) end
    t.empty = UI.Text(t, L.TOTALS_EMPTY, "GameFontDisable", 16, -90, TOTALS_W - 32, "CENTER")
    t.empty:SetWordWrap(true)
    t.rows = {}
    for i = 1, TOTAL_ROWS do
        local r = CreateFrame("Button", nil, t)
        r:SetPoint("TOPLEFT", 4, -TOTAL_TOP - (i - 1) * TOTAL_ROW)
        r:SetSize(LIST_W - 6, TOTAL_ROW)
        if i % 2 == 1 then UI.Fill(r, 0, 0, LIST_W - 6, TOTAL_ROW, 1, 1, 1, 0.04) end
        r.glow = UI.Fill(r, 0, 0, LIST_W - 6, TOTAL_ROW, 1, 0.82, 0, 0.3)
        r.rank = UI.Text(r, "", "GameFontDisableSmall", 4, -3, 20, "RIGHT")
        r.name = UI.Text(r, "", "GameFontHighlightSmall", 32, -3, LIST_W - 196)
        r.here = UI.Text(r, "", "GameFontHighlightSmall", LIST_W - 162, -3, 50, "CENTER")
        r.week = UI.Text(r, "", "GameFontHighlightSmall", LIST_W - 110, -3, 50, "CENTER")
        r.ever = UI.Text(r, "", "GameFontHighlightSmall", LIST_W - 58, -3, 50, "CENTER")
        r:SetScript("OnClick", function() ns.Safe(ns.HistoryUI.ShowPlayer, r.who) end)
        UI.Tip(r, function() return r.who, L.PLAYER_TIP end)
        Lit(r, r)
        t.rows[i] = r
    end
    t.bar = UI.ScrollBar(t, ScrollTo)
    t.bar:SetPoint("TOPRIGHT", -5, -TOTAL_TOP - 16)
    t.bar:SetPoint("BOTTOMRIGHT", -5, 22)
    t:EnableMouseWheel(true)
    t:SetScript("OnMouseWheel", function(_, d) ns.Safe(ScrollTo, totalFirst + (d > 0 and -3 or 3)) end)
    return t
end

local function FillTotals(runs, run, people, h)
    local t, seen = page.totals, {}
    local _, all = Loot.AllTime()
    everyone = Loot.Table(runs).rows
    for _, p in ipairs(everyone) do seen[p.name] = true end
    for _, p in ipairs(people) do
        if not seen[p.name] then everyone[#everyone + 1] = { name = p.name, class = p.class, total = 0 } end
    end
    for _, p in ipairs(everyone) do
        p.here, p.ever = select(2, Loot.Of(run, p.name)), all[p.name] and all[p.name].total or 0
    end
    UI.SortRows(everyone, totalSort, function(p) return p[totalSort.key] end)
    local any = #everyone > 0
    t.heads[1].Set("name", any and L.COL_PLAYER or nil, 36, -28, 90, 18)
    t.heads[2].Set("here", any and L.COL_RAID or nil, LIST_W - 158, -28, 50, 18, true, When(L.RAID_TOTAL_TIP))
    t.heads[3].Set("total", any and L.COL_WEEK or nil, LIST_W - 106, -28, 50, 18, true, When(L.WEEK_TOTAL_TIP))
    t.heads[4].Set("ever", any and L.COL_ALL or nil, LIST_W - 54, -28, 50, 18, true, L.ALL_TOTAL_TIP)
    t:SetHeight(h)
    t.empty:SetShown(not any)
    room = math.min(TOTAL_ROWS, math.floor((h - TOTAL_TOP - 4) / TOTAL_ROW))
    DrawTotals()
end

---------------------------------------------------------------------------------------------------
-- Building it

function Raid.Build(parent)
    page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    -- The raid list's box.
    local d = CreateFrame("Button", nil, page)
    d:SetSize(236, 25)
    d:SetPoint("TOPLEFT", 0, 0)
    page.pick = UI.Box(d, 0, 0, 236, 25)
    page.pick:EnableMouse(false)
    page.pick.text = UI.Text(page.pick, "", "GameFontNormal", 10, -6, 198)
    local arrow = page.pick:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    arrow:SetSize(15, 15)
    arrow:SetPoint("TOPLEFT", 214, -8)
    d:SetScript("OnClick", function()
        if not list then ListBuild() end
        UI.CloseMenus()
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -1)
        list:SetShown(not list:IsShown())
        listFirst = 1
        ns.Safe(UI.Refresh)
    end)
    UI.Tip(d, function() return L.RAIDS_TIP, L.RAIDS_TIP_2 end)
    page.drop = d
    page.sub = UI.Text(page, "", "GameFontHighlightSmall", 246, -8, 400)
    page.bench = UI.Button(page, "", 104, LEFT_W - 106, -1, function()
        view, benchFirst = view ~= "bench" and "bench" or nil, 1
        UI.CloseMenus()
        UI.Refresh()
    end)
    page.bin = UI.BinButton(page, 122, LEFT_W - 232, -1, 22, L.BIN, function(b)
        UI.Bin(function()
            local run = Run()
            return run and UI.Binned({ run }) or {}
        end, _G.DivvyFrame, b, false)
    end)
    page.bench.glow = page.bench:CreateTexture(nil, "BACKGROUND", nil, -8)      -- a gold edge round the button
    page.bench.glow:SetPoint("TOPLEFT", -2, 2)
    page.bench.glow:SetPoint("BOTTOMRIGHT", 2, -2)
    page.bench.glow:SetColorTexture(1, 0.82, 0, 1)
    UI.Tip(page.bench, function() return L.BENCHED_TIP, When(L.BENCHED_TIP_2) end)

    page.groups = {}
    for g = 1, 8 do
        local box = UI.Box(page, 0, 0, GROUP_W, SMALL.box)
        UI.BoxTitle(box, string.format(L.GROUP, g), GROUP_W)
        box.rows = {}
        for i = 1, 5 do box.rows[i] = BuildRow(box, GROUP_W, g % 2 == 0) end
        page.groups[g] = box
    end
    page.empty = UI.Text(page, "", "GameFontDisable", 60, -140, LEFT_W - 120, "CENTER")
    page.empty:SetWordWrap(true)

    local b = UI.Box(page, 0, -HEAD, LEFT_W, 100)
    b.hint = UI.Text(b, "", "GameFontDisableSmall", 10, -9, 500)
    b.shown = UI.Text(b, "", "GameFontDisableSmall", LEFT_W - 220, -9, 208, "RIGHT")
    b.rows = {}
    for i = 1, 20 do
        local r = BuildRow(b, LEFT_W - 8, true)
        r:SetPoint("TOPLEFT", 4, -30 - (i - 1) * BENCH_ROW)
        if i % 2 == 1 then UI.Fill(r, 0, 4, LEFT_W - 8, BENCH_ROW, 1, 1, 1, 0.04) end
        b.rows[i] = r
    end
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, d2) benchFirst = benchFirst + (d2 > 0 and -3 or 3); ns.Safe(UI.Refresh) end)
    page.benched = b

    local s = UI.Box(page, 0, 0, LEFT_W, STRIP - 4)
    s.title = UI.Text(s, "", "GameFontNormal", 10, -7)
    s.hint = UI.Text(s, L.UNASSIGNED_HINT, "GameFontDisableSmall", 160, -9)
    UI.Button(s, L.SHOW_ALL, 76, LEFT_W - 86, -4, function() ns.DropsUI.Open(Run()) end, 18)
    s.cards = {}
    for i = 1, 2 do s.cards[i] = ns.DropsUI.Card(s, 8 + (i - 1) * (GROUP_W + GAP), -28, GROUP_W - 10) end
    page.strip = s
    page.totals = Totals()
    return page
end

-- Everyone in their group; whoever has no group, or whose group is full, in the first free place.
function Raid.Places(people, groups)
    local by, spare, extra = {}, {}, {}
    for g = 1, groups do by[g] = {} end
    for _, p in ipairs(people) do
        local g = by[p.group]
        if g and #g < 5 then g[#g + 1] = p else spare[#spare + 1] = p end
    end
    for _, p in ipairs(spare) do
        local put
        for g = 1, groups do if #by[g] < 5 then put = by[g] break end end
        put = put or extra
        put[#put + 1] = p
    end
    return by, extra
end

local function Bench(bench, runs, run, h)
    local b = page.benched
    b:SetHeight(h)
    b.hint:SetText(run and string.format(When(L.BENCHED_HINT), run.raid) or "")
    local fits = math.min(#b.rows, math.floor((h - 34) / BENCH_ROW))
    benchFirst = math.max(1, math.min(benchFirst, #bench - fits + 1))
    for i, r in ipairs(b.rows) do
        local p = i <= fits and bench[benchFirst + i - 1] or nil
        r:SetShown(p ~= nil)
        if p then Fill(r, p, runs, run, SMALL) end
    end
    b.shown:SetText(#bench > fits and string.format(L.DROPS_MORE, benchFirst, math.min(#bench, benchFirst + fits - 1), #bench) or "")
end

-- Returns the page's height.
function Raid.Refresh()
    local runs, run, people = Now()
    page.run = run
    local mode = #people > 20 and BIG or SMALL
    for _, p in ipairs(people) do if (p.group or 1) > 4 then mode = BIG end end
    local places, extra = Raid.Places(people, mode.groups)
    local bench = run and Loot.Benched(run, people) or {}
    for _, p in ipairs(extra) do bench[#bench + 1] = p end

    page.pick.text:SetText(run and run.raid or #people > 0 and L.MY_GROUP or L.NO_RAID)
    page.where = not run and (#people > 0 and L.PLUS_OFF or "") or run.live and string.format(L.NOW_SESSION, #run.s) or Where(run)
    page.onBench = {}
    for _, p in ipairs(bench) do page.onBench[p.name] = true end
    if view == "bench" and #bench == 0 then view = nil end
    page.bench:SetText(string.format(L.BENCHED, #bench))
    page.bench:SetEnabled(#bench > 0)
    UI.Mark(page.bench, view == "bench")
    ListRefresh(run)
    page.bin.Count(run and #run.bin or 0)
    page.sub:SetWidth(LEFT_W - 246 - (page.bin:IsShown() and 238 or 112))
    page.older = select(2, Loot.Older())

    page.empty:SetText(#people > 0 and "" or Group.unread and L.READING or L.NOT_IN_RAID)
    for g, box in ipairs(page.groups) do
        box:SetShown(#people > 0 and view ~= "bench" and g <= mode.groups)
        box:SetHeight(mode.box)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", (g - 1) % 2 * (GROUP_W + GAP), -HEAD - math.floor((g - 1) / 2) * (mode.box + GAP))
        for i, r in ipairs(box.rows) do
            local p = places[g] and places[g][i]
            r:SetShown(p ~= nil)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -27 - (i - 1) * mode.row)
            r:SetHeight(mode.row)
            if p then Fill(r, p, runs, run, mode) end
        end
    end
    page.benched:SetShown(view == "bench")
    if view == "bench" then Bench(bench, runs, run, mode.h) end

    local waiting = Loot.Unassigned(run)
    local s = page.strip
    s:SetShown(#waiting > 0)
    if #waiting > 0 then
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", 0, -HEAD - mode.h - GAP)
        s.title:SetText(string.format(L.UNASSIGNED_N, #waiting))
        for i, c in ipairs(s.cards) do c.Set(waiting[i], run, runs) end
    end
    Raid.Keys()
    local h = HEAD + mode.h + (#waiting > 0 and STRIP + GAP or 0)
    FillTotals(runs, run, people, #waiting > 0 and h - 4 or h)
    Glow()
    return h
end

-- The key that turns +1 into -1 went down or up.
function Raid.Keys()
    if not page then return end
    local held = UI.MinusHeld() and page.run ~= nil
    page.sub:SetText(held and UI.RED .. string.format(L.KEY_HELD, UI.KeyName()) .. "|r"
        or ns.GREY .. (page.where or "") .. "|r" .. ((page.older or 0) > 0 and "  " .. UI.PURPLE .. string.format(L.OLDER, page.older) .. "|r" or ""))
    for _, box in ipairs(page.groups) do
        for _, r in ipairs(box.rows) do if r.person then Raid.SetPlus(r, page.run) end end
    end
    for _, r in ipairs(page.benched.rows) do if r.person then Raid.SetPlus(r, page.run) end end
end
ns.OnEvent("MODIFIER_STATE_CHANGED", function() if page and page:IsVisible() then Raid.Keys() end end)

function Raid.CloseList()
    local was = list ~= nil and list:IsShown()
    if list then list:Hide() end
    return was
end

-- A raid of mine starting: the tab goes back to following it.
ns.Listen("GUILD", function() if page and page:IsVisible() then DrawTotals() end end)
ns.Listen("RAID", function() picked, view = nil, nil end)
