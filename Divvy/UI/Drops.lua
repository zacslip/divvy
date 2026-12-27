-- Unassigned loot: the small window that shows by itself when someone in my raid receives loot, and the cards
-- the Raid tab's strip uses. +1 counts it for whoever received it, Someone else picks who, X puts it in the raid's
-- recycle bin, to bring back if it was a mistake.
local ADDON, ns = ...
local L = ns.L
local UI, Loot = ns.UI, ns.Loot

local DropsUI = {}
ns.DropsUI = DropsUI

local ROW, SHOWN, W, TOP = 40, 5, 440, 30

local window

-- One piece with its three buttons (a narrow one has no room for "+n other"). c.Set(piece or nil, run, the week's runs).
function DropsUI.Card(parent, x, y, w)
    local c = CreateFrame("Frame", nil, parent)
    c:SetPoint("TOPLEFT", x, y)
    c:SetSize(w, ROW)
    c.icon = UI.Piece(c, 6, -4, 30, true)
    c.name = UI.Text(c, "", "GameFontHighlight", 44, -5, w - 236)
    c.who = UI.Text(c, "", "GameFontHighlightSmall", 44, -22, w - 236)
    c.plus = UI.Button(c, L.PLUS, 42, w - 186, -8, function() Loot.Give(c.it, c.it.x.r, c.it.x.rc) end)
    if c.plus.SetMotionScriptsWhileDisabled then c.plus:SetMotionScriptsWhileDisabled(true) end
    UI.Tip(c.plus, function()
        if c.it.x.q then return string.format(L.UNSURE_TIP, c.it.x.r), L.UNSURE_TIP_2 end
        return string.format(L.RECEIVED_TIP, c.it.x.r), (UI.ItemInfo(c.it.x.i))
    end)
    c.else_ = UI.Button(c, L.SOMEONE, 108, w - 142, -8, function() UI.PickPlayer(c.it, parent == window and window or _G.DivvyFrame, c.else_, false) end)
    UI.Tip(c.else_, function() return L.SOMEONE_TIP, L.SOMEONE_TIP_2 end)
    c.skip = UI.Button(c, L.SKIP, 26, w - 32, -8, function() Loot.Skip(c.it) end)
    UI.Tip(c.skip, function() return L.SKIP_TIP, L.SKIP_TIP_2 end)
    function c.Set(it, run, runs)
        c.it = it
        c:SetShown(it ~= nil)
        if not it then return end
        c.icon.Set(it)
        c.plus:SetEnabled(not it.x.q)            -- which player it was isn't known: Someone else picks
        c.name:SetText(UI.ItemName(it.x.i))
        local _, n = Loot.Of(run, it.x.r)
        local other = Loot.Other(runs, run, it.x.r)
        c.who:SetText(UI.Name(it.x.r, it.x.rc) .. "  "
            .. (n > 0 and ns.GOLD .. string.format(L.HAS, n) or UI.GREEN .. L.HAS_NONE) .. "|r"
            .. (other > 0 and w > 400 and "  " .. UI.BLUE .. string.format(L.OTHER, other) .. "|r" or ""))
    end
    return c
end

---------------------------------------------------------------------------------------------------

local reset
local of                         -- the raid it shows: one of its sessions' IDs
local first = 1

local function Refresh()
    if not window or not window:IsShown() then return end
    local run, runs
    if of then run, runs = Loot.FindAny(of) end      -- (still there when the week turns over)
    local list = Loot.Unassigned(run)
    if #list == 0 then window:Hide() return end
    first = math.max(1, math.min(first, #list - SHOWN + 1))
    local n = math.min(#list, SHOWN)
    for i, c in ipairs(window.cards) do c.Set(i <= n and list[first + i - 1] or nil, run, runs) end
    window:SetHeight(TOP + n * ROW + 8)
    window.bin.Count(#run.bin)
    window.more:SetText(#list > SHOWN and string.format(L.DROPS_MORE, first, first + n - 1, #list) or "")
end

local function Build()
    window = UI.Panel(UIParent, W, "DivvyDrops")
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window.title = UI.Text(window, L.UNASSIGNED, "GameFontNormal", 12, -10)
    window.more = UI.Text(window, "", "GameFontDisableSmall", 120, -12, W - 230, "RIGHT")
    UI.CloseX(window)
    UI.Tip(window.CloseButton, function() return L.CLOSE, L.CLOSE_TIP end)
    window.bin = UI.BinButton(window, 74, W - 104, -5, 20, L.BIN_SHORT, function(b)
        UI.Bin(function()
            local run = of and Loot.FindAny(of)
            return run and UI.Binned({ run }) or {}
        end, window, b, false)
    end)
    window:SetScript("OnHide", function() UI.CloseMenusOf(window) end)
    window.cards = {}
    for i = 1, SHOWN do
        window.cards[i] = DropsUI.Card(window, 5, -TOP - (i - 1) * ROW, W - 10)
        if i % 2 == 1 then UI.Fill(window.cards[i], 0, 0, W - 10, ROW, 1, 1, 1, 0.04) end
    end
    window:EnableMouseWheel(true)
    window:SetScript("OnMouseWheel", function(_, d) first = first + (d > 0 and -1 or 1); ns.Safe(Refresh) end)
    reset = UI.Movable(window, "dropWindow", function() window:SetPoint("TOP", UIParent, "TOP", 320, -160) end)
end

-- Shows a raid's unassigned loot, latest pieces in view.
function DropsUI.Open(run)
    if not run then return end
    if not window then Build() end
    of, first = Loot.IdOf(run), 1000
    window:Show()
    Refresh()
end
-- Closes it when it's showing that raid; showing another one, it changes to this.
function DropsUI.Toggle(run)
    if window and window:IsShown() and (not run or Loot.Find({ run }, of)) then window:Hide() else DropsUI.Open(run) end
end
function DropsUI.ResetPosition()
    wipe(ns.db.dropWindow)
    if reset then reset() end
end

ns.Listen("DROP", function(s)
    if not ns.db.settings.dropWindow then return end
    DropsUI.Open(Loot.Find(Loot.Runs(), s.id))
end)
ns.Listen("LOOT", Refresh)
ns.Listen("GROUP", Refresh)
-- Turning it off closes it. (Any other setting leaves one opened by hand alone.)
local auto
ns.Listen("LOADED", function() auto = ns.db.settings.dropWindow end)
ns.Listen("SETTINGS", function()
    if window and auto and not ns.db.settings.dropWindow then window:Hide() end
    auto = ns.db.settings.dropWindow
end)
ns.Listen("ITEMS", Refresh)
