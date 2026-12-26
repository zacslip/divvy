-- Minimap button: click to open, right click for the small window, drag around the minimap's edge. /divvy minimap hides it.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI

local button

local function Place()
    local a = math.rad(ns.db.settings.minimapAngle)
    local r = Minimap:GetWidth() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Build()
    local b = CreateFrame("Button", "DivvyMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForDrag("LeftButton")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    icon:SetPoint("TOPLEFT", 6, -5)
    icon:SetTexture(UI.ICON)
    if icon.SetMask then icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    -- OnUpdate only runs while it's being dragged.
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            ns.db.settings.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, key) ns.Safe(key == "RightButton" and ns.MiniUI.Toggle or UI.Toggle) end)
    UI.Tip(b, function() return L.ADDON, L.MINIMAP_TIP end)
    button = b
    Place()
end

local function Update()
    if ns.db.settings.minimap and not button then Build() end
    if button then button:SetShown(ns.db.settings.minimap) end
end

ns.Listen("LOADED", Update)
ns.Listen("SETTINGS", Update)
