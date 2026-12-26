-- The window: the title and crest, two tabs (Raid, History) and Settings, and the line along the bottom.
-- Built when first opened. Escape is handled on our own frame; never UISpecialFrames or the panel functions,
-- which taint Blizzard's UI on Forever.
local ADDON, ns = ...
local L = ns.L
local UI, Loot, Group = ns.UI, ns.Loot, ns.Group

local PAD, TOP, FOOT = 12, 62, 28    -- side margin, where the pages start, the bottom line's height
local W = UI.INNER_W + 2 * PAD

local frame, foot, resetPlace
local tabs, pages, current = {}, {}, "raid"

-- Is the Raid tab on the screen? (Its strip has the unassigned loot, so the loot window needn't show.)
function UI.OnRaidTab() return frame ~= nil and frame:IsShown() and current == "raid" end

---------------------------------------------------------------------------------------------------

function UI.Refresh()
    if not frame or not frame:IsShown() then return end
    for key, b in pairs(tabs) do UI.Mark(b, key == current) end
    for key, p in pairs(pages) do p.page:SetShown(key == current) end
    local h = pages[current].ui.Refresh()
    frame:SetHeight(TOP + h + FOOT)
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", PAD, -TOP - h)
    foot.reset:SetText(string.format(L.RESETS, UI.Moment(Loot.WeekStart(Loot.Week() + 1))))
    foot.test:SetText(ns.testDB and L.TEST_RAID or "")
end
function UI.ShowTab(key)
    current = key
    ns.RaidUI.CloseList()
    UI.CloseMenus()
    UI.Refresh()
end

local function BuildTab(key, label, x, y, w, h, before)
    tabs[key] = UI.Button(frame, label, w, x, y, function()
        if before then before() end
        UI.ShowTab(key)
    end, h)
end

-- The crest over the top left corner (my faction's sign in our own ring), and the title plate.
local FACTION = { Horde = "ui-character-info-honor-icon-horde-c60", Alliance = "ui-character-info-honor-icon-alliance-c60" }
local function BuildHeader()
    local top = CreateFrame("Frame", nil, frame)     -- above the template's own title bar
    top:SetAllPoints()
    top:SetFrameLevel(frame:GetFrameLevel() + 20)
    local plate = top:CreateTexture(nil, "ARTWORK")
    plate:SetTexture("Interface\\AddOns\\GSwag\\Media\\title")
    plate:SetSize(400, 50)
    plate:SetPoint("CENTER", top, "TOP", 0, -6)
    local title = top:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("CENTER", plate, "CENTER", 0, 0)
    title:SetText(L.TITLE)

    local ring = top:CreateTexture(nil, "ARTWORK")
    ring:SetTexture("Interface\\AddOns\\GSwag\\Media\\ring")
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

-- Keys pass through to the game except the Escape that closes the window. The game doesn't let
-- addons change that in a fight: Escape still closes the window then, but the game sees it too.
local function Keys(pass)
    if not InCombatLockdown() then frame:SetPropagateKeyboardInput(pass) end
end

local function Build()
    frame = CreateFrame("Frame", "GSwagFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(W, 500)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:Hide()
    resetPlace = UI.Movable(frame, "window", function() frame:SetPoint("TOP", UIParent, "TOP", 0, -80) end)
    UI.PlainClose(frame)

    frame:EnableKeyboard(true)
    Keys(true)
    frame:SetScript("OnKeyDown", function(self, key)
        Keys(key ~= "ESCAPE")
        -- Escape closes a menu first, then the window.
        if key ~= "ESCAPE" then return end
        if not UI.CloseMenu() and not ns.RaidUI.CloseList() then self:Hide() end
        -- Let keys through again straight after, so a fight starting now (when this can't change) never eats them.
        C_Timer.After(0, function() Keys(true) end)
    end)
    frame:SetScript("OnShow", function(self)
        self:Raise()
        Keys(true)
        ns.Safe(Group.Scan)          -- (redraws the window)
    end)
    frame:SetScript("OnHide", function()
        UI.CloseMenus()
        ns.RaidUI.CloseList()
    end)
    ns.OnEvent("PLAYER_REGEN_DISABLED", function() Keys(true) end)

    BuildHeader()
    BuildTab("raid", L.TAB_RAID, 66, -30, 110, 25, ns.RaidUI.ShowCurrent)
    BuildTab("history", L.TAB_HISTORY, 180, -30, 110, 25, ns.HistoryUI.ShowThisWeek)
    BuildTab("settings", L.TAB_SETTINGS, W - 86, -32, 74, 20)
    UI.Text(frame, ns.GREY .. L.TAGLINE .. "  v" .. ns.VERSION .. "|r", "GameFontHighlightSmall", W - 296, -37, 200, "RIGHT")

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", PAD, -TOP)
    content:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    for key, ui in pairs({ raid = ns.RaidUI, history = ns.HistoryUI, settings = ns.SettingsUI }) do
        pages[key] = { ui = ui, page = ui.Build(content) }
    end
    foot = CreateFrame("Frame", nil, frame)
    foot:SetSize(UI.INNER_W, FOOT)
    foot.reset = UI.Text(foot, "", "GameFontDisableSmall", 4, -8, 300)
    foot.test = UI.Text(foot, "", "GameFontDisableSmall", UI.INNER_W - 304, -8, 300, "RIGHT")
    -- Time passing changes it too: a raid ends, the week turns over.
    C_Timer.NewTicker(60, function() ns.Safe(UI.Refresh) end)
    if ns.Dev then ns.Dev.Build(frame) end       -- only in a copy installed from source
end

function UI.Toggle()
    if not frame then Build() end
    frame:SetShown(not frame:IsShown())
end

function UI.ResetPosition()
    wipe(ns.db.window)
    if resetPlace then resetPlace() end
end

ns.Listen("GROUP", UI.Refresh)
ns.Listen("LOOT", UI.Refresh)
ns.Listen("SETTINGS", UI.Refresh)
-- An item's name arrived from the server.
ns.OnEvent("ITEM_DATA_LOAD_RESULT", UI.Refresh)
