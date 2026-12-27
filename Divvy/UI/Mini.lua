-- The small window: just the raid I'm in by group, with everyone's count, "+n" from their other raids and the +1.
-- A right click on the minimap button opens and closes it. It's a widget to leave up while raiding: it never takes
-- the keyboard, and it can be dragged by any part that isn't a button.
local ADDON, ns = ...
local L = ns.L
local UI, Loot, Raid = ns.UI, ns.Loot, ns.RaidUI

local Mini = {}
ns.MiniUI = Mini

local GROUP_W, GAP, PAD, TOP = 256, 4, 8, 30
local W = 2 * GROUP_W + GAP + 2 * PAD
local HEAD, ROW = 24, 20                      -- a group's title and a player's line
local BOX = HEAD + 5 * ROW + 5

local SEE = 0.5                               -- how solid the title bar and the black background are

local window, reset
local function Run() return (select(2, Raid.Live())) end

local function BuildRow(box, i, left)
    local r = CreateFrame("Frame", nil, box)
    r:SetPoint("TOPLEFT", 0, -HEAD - (i - 1) * ROW)
    r:SetSize(GROUP_W, ROW)
    r.due = UI.Fill(r, 4, 0, GROUP_W - 8, ROW, 1, 1, 1, 0)
    r.icon = UI.ClassIcon(r, 7, -2, 16)
    r.role = r:CreateTexture(nil, "ARTWORK")
    r.role:SetSize(14, 14)
    r.role:SetPoint("TOPLEFT", 25, -3)
    r.name = UI.Text(r, "", "GameFontHighlight", 42, -4, 124)
    r.n = UI.Text(r, "", "GameFontNormal", 166, -4, 18, "CENTER")
    r.other = UI.Text(r, "", "GameFontHighlightSmall", 184, -5, 24, "CENTER")
    Raid.AddPlus(r, GROUP_W - 47, Run, function() return window end, left)
    -- What's behind the purple and the "+n". The mouse can still drag the window from here.
    UI.HoverOnly(r)
    UI.Tip(r, function()
        local lines = {}
        if r.waits then lines[1] = string.format(L.DUE_TIP, r.waits) end
        if r.otherN > 0 then lines[#lines + 1] = string.format(L.MINI_OTHER_TIP, r.otherN, table.concat(r.raids, ", ")) end
        return #lines > 0 and r.person.name or nil, table.concat(lines, "\n")
    end)
    return r
end

local function Build()
    window = UI.Panel(UIParent, W, "DivvyMini")
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    reset = UI.Movable(window, "mini", function() window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -200) end)
    UI.CloseX(window)
    local top = UI.Header(window, W + 10, "title_small", 12.3)
    top.bar:SetAlpha(SEE)
    -- No border, and the black starts under the bar: anything behind it would show through.
    if window.SetBackdrop then window:SetBackdrop(nil) end
    local back = window:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", 0, -23)
    back:SetPoint("BOTTOMRIGHT", 0, 0)
    back:SetColorTexture(0, 0, 0, SEE)
    -- Beside the X: the unassigned loot, with how many there are.
    window.loot = UI.Button(window, "", 74, 0, 0, function() ns.DropsUI.Toggle(Run()) end, 20)
    window.loot:SetFrameLevel(top:GetFrameLevel() + 5)
    window.loot:ClearAllPoints()
    window.loot:SetPoint("RIGHT", window.CloseButton, "LEFT", -2, 0)
    if window.loot.SetMotionScriptsWhileDisabled then window.loot:SetMotionScriptsWhileDisabled(true) end
    UI.Tip(window.loot, function() return L.UNASSIGNED, window.loot:IsEnabled() and L.MINI_LOOT_TIP or L.MINI_LOOT_NONE end)
    window.empty = UI.Text(window, "", "GameFontDisable", 40, -TOP - 14, W - 80, "CENTER")
    window.empty:SetWordWrap(true)
    window.groups = {}
    for g = 1, 8 do
        local box = UI.Box(window, 0, 0, GROUP_W, BOX)
        UI.BoxTitle(box, string.format(L.GROUP, g), GROUP_W)
        if box.SetBackdropColor then box:SetBackdropColor(0, 0, 0, 0) end      -- (the window's own is behind it)
        box.rows = {}
        window.groups[g] = box
    end
    window:SetScript("OnHide", function() UI.CloseMenusOf(window) end)
    if ns.Dev then ns.Dev.BuildFake(window, 0) end       -- only in a copy installed from source
    C_Timer.NewTicker(60, function() ns.Safe(Mini.Refresh) end)      -- a raid ends, the week turns over
end

function Mini.Refresh()
    if not window or not window:IsShown() then return end
    local runs, run, people = Raid.Live()
    local places = Raid.Places(people, 8)
    window.run = run
    local waiting = #Loot.Unassigned(run)
    window.loot:SetText(string.format(L.MINI_LOOT, waiting))
    window.loot:SetEnabled(waiting > 0)
    local at = 0
    for g, box in ipairs(window.groups) do
        local group = places[g]
        box:SetShown(#group > 0)                -- only the groups with someone in them, two to a line
        if #group > 0 then
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", PAD + at % 2 * (GROUP_W + GAP), -TOP - math.floor(at / 2) * (BOX + GAP))
            for i = 1, 5 do
                local p = group[i]
                local r = box.rows[i]
                if p and not r then
                    r = BuildRow(box, i, false)
                    box.rows[i] = r
                end
                if r then r:SetShown(p ~= nil) end
                if p then
                    local items, n = Loot.Of(run, p.name)
                    r.person, r.has = p, #items > 0
                    UI.SetClassIcon(r.icon, p.class ~= "" and p.class or nil)
                    UI.SetRoleIcon(r.role, p.role)
                    r.name:SetText(UI.Name(p.name, p.class, p.online))
                    r.n:SetText(run and UI.Count(n) or "")
                    r.otherN, r.raids = Loot.Other(runs, run, p.name)
                    r.other:SetText(r.otherN > 0 and UI.BLUE .. string.format(L.MINI_OTHER, r.otherN) .. "|r" or "")
                    r.waits = Raid.Waits(run, p.name)
                    UI.SetDue(r.due, r.waits ~= nil)
                    Raid.SetPlus(r, run)
                end
            end
            at = at + 1
        end
    end
    window.empty:SetText(at > 0 and "" or ns.Group.unread and L.READING or L.NOT_IN_RAID)
    window:SetHeight(at > 0 and TOP + math.ceil(at / 2) * (BOX + GAP) - GAP + PAD or TOP + 60)
end

function Mini.Toggle()
    if not window then Build() end
    window:SetShown(not window:IsShown())
    if window:IsShown() then ns.Group.Scan() end          -- (fills it in)
end

function Mini.ResetPosition()
    wipe(ns.db.mini)
    if reset then reset() end
end

ns.OnEvent("MODIFIER_STATE_CHANGED", function()
    if not window or not window:IsShown() then return end
    for _, box in ipairs(window.groups) do
        for _, r in ipairs(box.rows) do if r.person then Raid.SetPlus(r, window.run) end end
    end
end)
for _, what in ipairs({ "GROUP", "LOOT", "RAID", "SETTINGS", "ITEMS" }) do ns.Listen(what, Mini.Refresh) end
