local addonName, ns = ...

-- A button on the minimap's rim: click it for the window, drag it around
-- the rim to move it. Hidden with /tmate button. A number shows how many
-- talent points are waiting while you follow a build.

local button = CreateFrame("Button", addonName .. "MinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:Hide()

local background = button:CreateTexture(nil, "BACKGROUND")
background:SetSize(24, 24)
background:SetPoint("CENTER")
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetPoint("CENTER")
icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(50, 50)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- Points to spend, in green.
local alert = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
alert:SetPoint("TOPRIGHT", 2, 2)
alert:Hide()

local function Place()
    local angle = ns.db.minimapAngle or 2.2
    local radius = Minimap:GetWidth() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor(self)
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
        self:SetScript("OnUpdate", nil)
        return
    end
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.db.minimapAngle = math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)
    Place()
end

button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
button:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
-- The tooltip goes first: it would stay up over the window.
button:SetScript("OnClick", function() GameTooltip:Hide(); ns.ToggleWindow() end)
button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("TalentMate")
    local ok, advice, build = pcall(ns.Now)
    if ok and build then
        GameTooltip:AddLine(build.name, 0.85, 0.63, 0.40)
        GameTooltip:AddLine("Next: " .. ns.NextLine(advice), 0.88, 0.86, 0.80, true)
        if advice and (advice.unspent or 0) > 0 then
            GameTooltip:AddLine(advice.unspent .. " point" .. (advice.unspent == 1 and "" or "s") .. " to spend", 0.3, 0.85, 0.3)
        end
    else
        GameTooltip:AddLine("Pick a talent build for your class", 0.88, 0.86, 0.80)
    end
    GameTooltip:AddLine("Click: your build and next talent", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

function ns.UpdateMinimapButton()
    if not ns.db then return end
    if ns.db.minimapButton then
        Place()
        button:Show()
        local ok, advice = pcall(ns.Now)
        local points = ok and advice and advice.next and advice.unspent or 0
        alert:SetText(points > 0 and ("|cff50d050" .. points .. "|r") or "")
        alert:SetShown(points > 0)
    else
        button:Hide()
    end
end
ns.minimapButton = button

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function() ns.UpdateMinimapButton() end)
