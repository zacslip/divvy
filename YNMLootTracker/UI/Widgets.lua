-- Small builders shared by the window. All frames are our own; none is a Blizzard panel.
local ADDON, ns = ...
local L = ns.L

local UI = {}
ns.UI = UI

UI.ICON = "Interface\\AddOns\\YNMLootTracker\\Media\\icon"

-- Blizzard's frame template closes through its panel system, which is blocked in combat and taints
-- Blizzard's UI. Our X just hides our own window.
function UI.PlainClose(frame)
    if frame.CloseButton then frame.CloseButton:SetScript("OnClick", function() frame:Hide() end) end
end

function UI.Text(parent, text, font, x, y, w, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, y)
    if w then
        fs:SetWidth(w)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
    end
    fs:SetText(text or "")
    return fs
end

function UI.Button(parent, label, w, x, y, onClick, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", function(...) ns.Safe(onClick, ...) end)
    return b
end

-- tip() returns the lines to show (the first in gold), or nothing.
function UI.Tip(frame, tip)
    frame:SetScript("OnEnter", function(self)
        local a, b = tip()
        if not a or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(a, 1, 0.82, 0)
        if b then GameTooltip:AddLine(b, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

function UI.Box(parent, x, y, w, h)
    local b = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(w, h)
    if b.SetBackdrop then
        b:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        b:SetBackdropColor(0, 0, 0, 0.45)
        b:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.9)
    end
    return b
end

-- The dark red bar with a gold title along the top of a box.
function UI.BoxTitle(box, text, w)
    local bar = box:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT", 4, -4)
    bar:SetSize(w - 8, 18)
    bar:SetColorTexture(0.35, 0.05, 0.04, 0.8)
    return UI.Text(box, text, "GameFontNormal", 4, -6, w - 8, "CENTER")
end

-- The game's own class icon.
local function Capital(class) return class:sub(1, 1) .. class:sub(2):lower() end
function UI.SetClassIcon(tex, class)
    tex:SetShown(class ~= nil)
    if class then tex:SetTexture("Interface\\Icons\\ClassIcon_" .. Capital(class)) end
end
function UI.ClassIcon(parent, x, y, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("TOPLEFT", x, y)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

-- An item: its icon, its name in its quality's colour, and the game's own tooltip. w = the name's room
-- (nil: just the icon). item.Set(id, name, quality): name and quality only until the game has them.
local QUALITY = { [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" }
function UI.Item(parent, x, y, size, w)
    local b = CreateFrame("Frame", nil, parent)
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(size + (w and w + 6 or 0), size)
    b:EnableMouse(true)
    b.icon = UI.ClassIcon(b, 0, 0, size)
    if w then
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("LEFT", size + 6, 0)
        b.text:SetWidth(w)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
    end
    function b.Set(id, name, quality)
        b.id = id
        b:SetShown(id ~= nil)
        if not id then return end
        local icon = C_Item.GetItemIconByID and ns.Public(C_Item.GetItemIconByID(id))
        b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        if not b.text then return end
        local n, _, q = (C_Item.GetItemInfo or GetItemInfo)(id)
        n, q = ns.Public(n, "string") or name, ns.Public(q, "number") or quality or 4
        if not n and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        b.text:SetText((QUALITY[q] or "|cffffffff") .. (n or string.format(L.ITEM_LOADING, id)) .. "|r")
    end
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, b.id)
        if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. b.id) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end

-- A name in its class colour, grey when offline.
function UI.Name(name, class, online)
    if online == false then return ns.GREY .. name .. "|r" end
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return name end
    return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, name)
end

-- "5 Jan", "8:41 pm", and "Mon 5 Jan, 8:41 pm". Server times, shown in local time.
function UI.Day(t) return (date("%d %b", t):gsub("^0", "")) end
function UI.Clock(t) return (date("%I:%M %p", t):gsub("^0", ""):lower()) end
function UI.Moment(t) return date("%a", t) .. " " .. UI.Day(t) .. ", " .. UI.Clock(t) end
-- A reset week's first and last day. (The last day is the one it's 12 hours before the reset.)
function UI.WeekDates(w)
    return UI.Day(ns.Loot.WeekStart(w)) .. " - " .. UI.Day(ns.Loot.WeekStart(w + 1) - 12 * 3600)
end
-- A count, with zeros faded.
function UI.Count(n) return n > 0 and tostring(n) or ns.GREY .. "0|r" end
function UI.Pieces(n) return n == 1 and L.PIECE or string.format(L.PIECES, n) end
