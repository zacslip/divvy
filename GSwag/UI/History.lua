-- The History tab: a week at a time, everyone from the raids I was in, with a column per raid: their
-- items that week and how many they've had from it all time. The all-time total is on the far right.
-- It opens on this week; past weeks are down the left. A click on a player lists everything they've had.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local History = {}
ns.HistoryUI = History

History.HEIGHT = 460
local SIDE, GAP, ROW, ROWS, WEEKS, MAX_COLS = 160, 6, 23, 17, 10, 5
local NUM_W, ALL_W = 54, 34         -- the total columns, and the all-time number beside a raid's items
local TABLE_W = UI.INNER_W - SIDE - GAP

local page
local week                       -- the week showing; nil: this week
local player                     -- the name showing, or nil for the week's list
local firstRow, firstWeek, sort = 1, 1, "total"

function History.ShowThisWeek() week, player, firstRow, firstWeek = nil, nil, 1, 1 end
function History.ShowPlayer(name)
    player, firstRow = name, 1
    UI.CloseMenus()
    UI.ShowTab("history")
end

---------------------------------------------------------------------------------------------------
-- Building it

local function BuildWeeks(parent)
    local a = UI.Box(parent, 0, 0, SIDE, History.HEIGHT)
    UI.BoxTitle(a, L.WEEKS, SIDE)
    a.rows = {}
    for i = 1, WEEKS do
        local b = CreateFrame("Button", nil, a)
        b:SetPoint("TOPLEFT", 5, -28 - (i - 1) * 42)
        b:SetSize(SIDE - 10, 39)
        b.on = UI.Fill(b, 0, 0, SIDE - 10, 39, 1, 0.82, 0, 0.16)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.12)
        b.name = UI.Text(b, "", "GameFontHighlight", 7, -5, SIDE - 20)
        b.sub = UI.Text(b, "", "GameFontDisableSmall", 7, -21, SIDE - 20)
        b:SetScript("OnClick", function()
            week, firstRow = b.wk, 1
            UI.CloseMenus()
            ns.Safe(UI.Refresh)
        end)
        a.rows[i] = b
    end
    a:EnableMouseWheel(true)
    a:SetScript("OnMouseWheel", function(_, d) firstWeek = firstWeek + (d > 0 and -1 or 1); ns.Safe(UI.Refresh) end)
    return a
end

local function BuildTable(parent)
    local b = UI.Box(parent, SIDE + GAP, 0, TABLE_W, History.HEIGHT)
    b.title = UI.Text(b, "", "GameFontNormalLarge", 10, -9)
    b.sum = UI.Text(b, "", "GameFontHighlightSmall", 160, -13)
    b.shown = UI.Text(b, "", "GameFontDisableSmall", TABLE_W - NUM_W - 220, -13, 200, "RIGHT")
    b.all = UI.Fill(b, TABLE_W - NUM_W - 8, -4, NUM_W + 4, History.HEIGHT - 8, 0.35, 0.05, 0.04, 0.35)
    b.empty = UI.Text(b, "", "GameFontDisable", 40, -160, TABLE_W - 80, "CENTER")
    b.empty:SetWordWrap(true)
    -- Headings: the name, a raid each, the session, the total. A click sorts by it.
    b.heads = {}
    for i = 1, 4 + 2 * MAX_COLS do
        local h = CreateFrame("Button", nil, b)
        h.text = UI.Text(h, "", "GameFontDisableSmall", 0, 0, 80)
        h.text:ClearAllPoints()
        h.text:SetPoint("BOTTOMLEFT", 0, 3)
        h.text:SetWordWrap(true)
        h:SetScript("OnClick", function() sort, firstRow = h.key, 1; ns.Safe(UI.Refresh) end)
        UI.Tip(h, function() return h.tip or L.SORT_TIP, h.tip and L.SORT_TIP end)
        b.heads[i] = h
    end
    b.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, b)
        r:SetPoint("TOPLEFT", 4, -62 - (i - 1) * ROW)
        r:SetSize(TABLE_W - 8, ROW)
        if i % 2 == 1 then UI.Fill(r, 0, 0, TABLE_W - 8, ROW, 1, 1, 1, 0.04) end
        r.icon = UI.ClassIcon(r, 5, -3, 17)
        r.name = CreateFrame("Button", nil, r)
        r.name:SetPoint("TOPLEFT", 26, -2)
        r.name:SetSize(122, 19)
        r.name.text = UI.Text(r.name, "", "GameFontHighlight", 3, -3, 119)
        local hl = r.name:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.12)
        r.name:SetScript("OnClick", function() ns.Safe(History.ShowPlayer, r.row.name) end)
        UI.Tip(r.name, function() return r.row.name, L.PLAYER_TIP end)
        r.cells, r.texts = {}, {}
        for c = 1, MAX_COLS do
            r.cells[c] = UI.PieceRow(r, 0, -3, 6)
            r.texts[c] = UI.Text(r, "", "GameFontDisableSmall", 0, -6)
        end
        r.all = {}                       -- the all-time number for each raid
        for c = 1, MAX_COLS do r.all[c] = UI.Text(r, "", "GameFontHighlight", 0, -5, ALL_W, "CENTER") end
        r.session = UI.Text(r, "", "GameFontHighlight", TABLE_W - 12 - 3 * NUM_W, -5, NUM_W, "CENTER")
        r.total = UI.Text(r, "", "GameFontHighlight", TABLE_W - 12 - 2 * NUM_W, -5, NUM_W, "CENTER")
        r.ever = UI.Text(r, "", "GameFontNormal", TABLE_W - 10 - NUM_W, -5, NUM_W, "CENTER")
        b.rows[i] = r
    end
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, d) firstRow = firstRow + (d > 0 and -3 or 3); ns.Safe(UI.Refresh) end)
    return b
end

local LINE, LINES = 23, 17
local function BuildPlayer(parent)
    local b = UI.Box(parent, 0, 0, UI.INNER_W, History.HEIGHT)
    b.icon = UI.ClassIcon(b, 12, -10, 30)
    b.name = UI.Text(b, "", "GameFontNormalLarge", 50, -9)
    b.sum = UI.Text(b, "", "GameFontHighlightSmall", 50, -28)
    b.shown = UI.Text(b, "", "GameFontDisableSmall", UI.INNER_W - 300, -28, 200, "RIGHT")
    UI.Button(b, L.BACK, 74, UI.INNER_W - 84, -9, function()
        player, firstRow = nil, 1
        UI.CloseMenus()
        UI.Refresh()
    end)
    b.rows = {}
    for i = 1, LINES do
        local r = CreateFrame("Frame", nil, b)
        r:SetPoint("TOPLEFT", 5, -52 - (i - 1) * LINE)
        r:SetSize(UI.INNER_W - 10, LINE)
        r.bar = UI.Fill(r, 0, -1, UI.INNER_W - 10, LINE - 2, 0.35, 0.05, 0.04, 0.8)
        r.head = UI.Text(r, "", "GameFontNormal", 8, -5, 100)
        r.dates = UI.Text(r, "", "GameFontDisableSmall", 110, -6)
        r.n = UI.Text(r, "", "GameFontNormal", UI.INNER_W - 70, -5, 46, "RIGHT")
        r.loot = UI.Piece(r, 10, -2, 18)
        r.item = UI.Text(r, "", "GameFontHighlight", 38, -4, 300)
        r.raid = UI.Text(r, "", "GameFontHighlightSmall", 370, -5, 160)
        r.at = UI.Text(r, "", "GameFontHighlightSmall", 560, -5, 100)
        b.rows[i] = r
    end
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, d) firstRow = firstRow + (d > 0 and -3 or 3); ns.Safe(UI.Refresh) end)
    return b
end

function History.Build(parent)
    page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page.weeks, page.table, page.player = BuildWeeks(page), BuildTable(page), BuildPlayer(page)
    return page
end

---------------------------------------------------------------------------------------------------
-- Filling it

local function Raids(n) return n == 1 and L.RAID or string.format(L.RAIDS, n) end
local function Shown(list, fits)
    firstRow = math.max(1, math.min(firstRow, #list - fits + 1))
    return #list > fits and string.format(L.DROPS_MORE, firstRow, math.min(#list, firstRow + fits - 1), #list) or ""
end

local function FillWeeks(wk)
    local all, this = Loot.Weeks(), Loot.Week()
    firstWeek = math.max(1, math.min(firstWeek, #all - WEEKS + 1))
    for i, b in ipairs(page.weeks.rows) do
        local w = all[firstWeek + i - 1]
        b:SetShown(w ~= nil)
        if w then
            b.wk = w ~= this and w or nil
            b.on:SetShown(w == wk)
            b.name:SetText((w == wk and ns.GOLD or "|cffffffff") .. (w == this and L.THIS_WEEK or UI.WeekDates(w)) .. "|r")
            local t = w ~= this and Loot.Table(Loot.Runs(w))
            b.sub:SetText(t and string.format(L.WEEK_SUM, Raids(#t.raids), UI.Pieces(t.n)) or UI.WeekDates(w))
        end
    end
end

local function FillTable(wk)
    local b, this = page.table, wk == Loot.Week()
    local t = Loot.Table(Loot.Runs(wk))
    b.title:SetText(this and L.THIS_WEEK or UI.WeekDates(wk))
    b.sum:SetText(#t.rows == 0 and "" or ns.GREY .. UI.Pieces(t.n) .. ", "
        .. (#t.rows == 1 and L.PLAYER_1 or string.format(L.PLAYERS, #t.rows)) .. ", " .. Raids(#t.raids) .. "|r")
    b.empty:SetText(#t.rows == 0 and L.WEEK_EMPTY or "")

    -- A column for every raid there's been, by name, so they stay put from week to week. Past MAX_COLS of them
    -- the rest share the last one.
    local raids, all = Loot.AllTime()
    local seen, cols = {}, {}
    for _, raid in ipairs(raids) do seen[raid] = true end
    for _, raid in ipairs(t.raids) do if not seen[raid] then raids[#raids + 1] = raid end end
    table.sort(raids)
    for i, raid in ipairs(raids) do
        if #raids > MAX_COLS and i >= MAX_COLS then
            cols[MAX_COLS] = cols[MAX_COLS] or { name = L.COL_REST, raids = {} }
            table.insert(cols[MAX_COLS].raids, raid)
        else
            cols[i] = { name = raid, raids = { raid } }
        end
    end
    local any = #t.rows > 0
    local left, right = 156, TABLE_W - 16 - (this and 3 or 2) * NUM_W
    local w = #cols > 0 and (right - left) / #cols or 0
    b.all:SetShown(any)

    local function Head(i, key, text, x, width, justify, tip)
        local h = b.heads[i]
        h:SetShown(text ~= nil)
        if not text then return end
        h.key, h.tip = key, tip
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", x, -32)
        h:SetSize(width, 29)
        h.text:SetWidth(width)
        h.text:SetJustifyH(justify or "LEFT")
        h.text:SetText((sort == key and ns.GOLD or ns.GREY) .. text .. "|r")
    end
    local known = sort == "total" or sort == "name" or sort == "all" or (sort == "session" and this)
    for _, c in ipairs(cols) do known = known or sort == c.name or sort == "all " .. c.name end
    if not known then sort = "total" end
    Head(1, "name", any and L.COL_PLAYER or nil, 33, 110)
    Head(2, "session", any and this and L.COL_SESSION or nil, TABLE_W - 8 - 3 * NUM_W, NUM_W, "CENTER", L.SESSION_TIP)
    Head(3, "total", any and L.COL_TOTAL or nil, TABLE_W - 8 - 2 * NUM_W, NUM_W, "CENTER")
    Head(4, "all", any and L.COL_EVER or nil, TABLE_W - 6 - NUM_W, NUM_W, "CENTER", L.ALL_TOTAL_TIP)
    for i = 1, MAX_COLS do
        local c, x = any and cols[i], left + 4 + (i - 1) * w
        Head(4 + i, c and c.name, c and c.name or nil, x + ALL_W + 4, w - ALL_W - 12)
        Head(4 + MAX_COLS + i, c and "all " .. c.name, c and L.ALL_TIME or nil, x, ALL_W, "CENTER",
            c and string.format(L.ALL_TIP, c.name))
    end

    local function AllTime(name, c)
        local p, n = all[name], 0
        for _, raid in ipairs(p and c.raids or {}) do n = n + (p.has[raid] or 0) end
        return n
    end
    local function Key(r)
        if sort == "total" or sort == "name" then return r.total end
        if sort == "session" then return r.session end
        if sort == "all" then return all[r.name] and all[r.name].total or 0 end
        for _, c in ipairs(cols) do if sort == "all " .. c.name then return AllTime(r.name, c) end end
        local n = -1
        for _, c in ipairs(cols) do
            if c.name == sort then
                for _, raid in ipairs(c.raids) do if r.by[raid] then n = math.max(n, 0) + (r.has[raid] or 0) end end
            end
        end
        return n
    end
    for _, r in ipairs(t.rows) do r.key = Key(r) end
    table.sort(t.rows, function(x, y)
        if sort ~= "name" then
            if x.key ~= y.key then return x.key > y.key end
            if x.total ~= y.total then return x.total > y.total end
        end
        return x.name < y.name
    end)

    b.shown:SetText(Shown(t.rows, ROWS))
    for i, r in ipairs(b.rows) do
        local row = t.rows[firstRow + i - 1]
        r:SetShown(row ~= nil)
        if row then
            r.row = row
            UI.SetClassIcon(r.icon, row.class)
            r.name.text:SetText(UI.Name(row.name, row.class))
            for c = 1, MAX_COLS do
                local col, x, items, came = cols[c], left + (c - 1) * w, {}, false
                for _, raid in ipairs(col and col.raids or {}) do
                    came = came or row.by[raid] ~= nil
                    for _, it in ipairs(row.by[raid] or {}) do items[#items + 1] = it end
                end
                r.cells[c].Set(items, 17, x + ALL_W + 4, math.max(1, math.min(6, math.floor((w - ALL_W - 12) / 22))))
                r.texts[c]:ClearAllPoints()
                r.texts[c]:SetPoint("TOPLEFT", x + ALL_W + 4, -6)
                r.texts[c]:SetText(not col and "" or #items > 0 and "" or came and L.NO_LOOT or L.NOT_THERE)
                r.all[c]:ClearAllPoints()
                r.all[c]:SetPoint("TOPLEFT", x, -5)
                r.all[c]:SetText(col and UI.Count(AllTime(row.name, col)) or "")
            end
            r.session:SetText(this and UI.Count(row.session) or "")
            r.total:SetText(UI.Count(row.total))
            r.ever:SetText(UI.Count(all[row.name] and all[row.name].total or 0))
        end
    end
end

local function Ago(wk)
    local n = Loot.Week() - wk
    return n == 0 and L.THIS_WEEK or n == 1 and L.LAST_WEEK or string.format(L.WEEKS_AGO, n)
end
local function FillPlayer()
    local b = page.player
    local weeks, class = Loot.Player(player)
    local lines, this, month, ever, last = {}, 0, 0, 0, nil
    for _, w in ipairs(weeks) do
        local ago = Loot.Week() - w.wk
        ever = ever + w.n
        if ago == 0 then this = w.n end
        if ago < 4 then month = month + w.n end
        lines[#lines + 1] = { week = w }
        for _, e in ipairs(w.items) do
            last = last or e.it.x.t
            lines[#lines + 1] = { e = e }
        end
        if #w.none > 0 then lines[#lines + 1] = { none = string.format(L.NONE_IN, table.concat(w.none, ", ")) } end
    end
    UI.SetClassIcon(b.icon, class ~= "" and class or nil)
    b.name:SetText(UI.Name(player, class))
    b.sum:SetText(#weeks == 0 and L.PLAYER_NONE or string.format(L.PLAYER_SUM, this, month, ever)
        .. (last and " " .. string.format(L.PLAYER_LAST, UI.Date(last)) or ""))
    b.shown:SetText(Shown(lines, LINES))
    for i, r in ipairs(b.rows) do
        local line = lines[firstRow + i - 1]
        r:SetShown(line ~= nil)
        if line then
            local w, e = line.week, line.e
            local x = e and e.it.x
            r.bar:SetShown(w ~= nil)
            r.head:SetText(w and Ago(w.wk) or "")
            r.dates:SetText(w and UI.WeekDates(w.wk) or "")
            r.n:SetText(w and UI.Count(w.n) or "")
            r.loot.Set(e and e.it or nil)
            r.item:SetText(x and UI.ItemName(x.i) .. (x.o and ns.GREY .. "  " .. L.OFFSPEC .. "|r" or "") or line.none and ns.GREY .. line.none .. "|r" or "")
            r.item:SetWidth(line.none and 600 or 300)
            r.raid:SetText(e and e.run.raid or "")
            r.at:SetText(x and UI.Date(x.t) or "")
        end
    end
end

-- Returns the page's height.
function History.Refresh()
    local wk = week or Loot.Week()
    page.weeks:SetShown(not player)
    page.table:SetShown(not player)
    page.player:SetShown(player ~= nil)
    if player then
        FillPlayer()
    else
        FillWeeks(wk)
        FillTable(wk)
    end
    return History.HEIGHT
end
