-- The Settings tab.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI

local Settings = {}
ns.SettingsUI = Settings

local page
local function Check(y, key, label, hint)
    local c = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    c:SetPoint("TOPLEFT", 14, y)
    c:SetSize(26, 26)
    c:SetScript("OnClick", function(self)
        ns.db.settings[key] = self:GetChecked() and true or false
        ns.Fire("SETTINGS")
    end)
    UI.Text(page, label, "GameFontHighlight", 44, y - 6)
    UI.Text(page, hint, "GameFontDisableSmall", 44, y - 22, UI.INNER_W - 60)
    c.key = key
    page.checks[#page.checks + 1] = c
end

function Settings.Build(parent)
    page = UI.Box(parent, 0, 0, UI.INNER_W, 100)
    page.checks = {}
    UI.Text(page, L.TAB_SETTINGS, "GameFontNormalLarge", 12, -10)
    Check(-40, "dropWindow", L.SET_WINDOW, L.SET_WINDOW_HINT)
    Check(-86, "dropRares", L.SET_RARES, L.SET_RARES_HINT)
    Check(-132, "minimap", L.SET_MINIMAP, L.SET_MINIMAP_HINT)
    UI.Button(page, L.SET_CENTER, 220, 16, -184, function() UI.ResetPosition(); ns.DropsUI.ResetPosition() end)
    return page
end

function Settings.Refresh(h)
    page:SetHeight(h)
    for _, c in ipairs(page.checks) do c:SetChecked(ns.db.settings[c.key]) end
end
