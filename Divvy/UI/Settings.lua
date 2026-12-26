-- The Settings page.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI

local Settings = {}
ns.SettingsUI = Settings

local HEIGHT = 390
local KEYS = { "SHIFT", "ALT", "CTRL" }

local page
local function Label(y, label, hint)
    UI.Text(page, label, "GameFontHighlight", 44, y - 6)
    UI.Text(page, hint, "GameFontDisableSmall", 44, y - 23, UI.INNER_W - 60)
end
local function Check(y, key, label, hint)
    local c = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    c:SetPoint("TOPLEFT", 14, y)
    c:SetSize(26, 26)
    c:SetScript("OnClick", function(self)
        ns.db.settings[key] = self:GetChecked() and true or false
        ns.Fire("SETTINGS")
    end)
    Label(y, label, hint)
    c.key = key
    page.checks[#page.checks + 1] = c
end

function Settings.Build(parent)
    page = UI.Box(parent, 0, 0, UI.INNER_W, HEIGHT)
    page.checks, page.keys, page.shades = {}, {}, {}
    UI.Text(page, L.TAB_SETTINGS, "GameFontNormalLarge", 12, -10)
    Check(-40, "dropWindow", L.SET_WINDOW, L.SET_WINDOW_HINT)
    Check(-86, "dropRares", L.SET_RARES, L.SET_RARES_HINT)
    Check(-132, "minimap", L.SET_MINIMAP, L.SET_MINIMAP_HINT)
    Label(-182, L.SET_KEY, L.SET_KEY_HINT)
    for i, key in ipairs(KEYS) do
        page.keys[key] = UI.Button(page, L.KEYS[key], 70, 44 + (i - 1) * 74, -224, function()
            ns.db.settings.minusKey = key
            ns.Fire("SETTINGS")
        end)
    end
    Label(-260, L.SET_SHADE, L.SET_SHADE_HINT)
    for i, key in ipairs({ "LIGHT", "MEDIUM", "STRONG" }) do
        page.shades[key] = UI.Button(page, L.SHADES[key], 70, 44 + (i - 1) * 74, -302, function()
            ns.db.settings.dueShade = key
            ns.Fire("SETTINGS")
        end)
    end
    UI.Button(page, L.SET_CENTER, 200, 44, -348, function()
        UI.ResetPosition()
        ns.DropsUI.ResetPosition()
        ns.MiniUI.ResetPosition()
    end)
    return page
end

-- Returns the page's height.
function Settings.Refresh()
    for _, c in ipairs(page.checks) do c:SetChecked(ns.db.settings[c.key]) end
    for key, b in pairs(page.keys) do UI.Mark(b, ns.db.settings.minusKey == key) end
    for key, b in pairs(page.shades) do UI.Mark(b, ns.db.settings.dueShade == key) end
    return HEIGHT
end
