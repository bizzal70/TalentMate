local addonName, ns = ...

-- A small card at the top of the screen when a talent point arrives (a
-- level up) or the talents are reset: the talent's icon, what to take and
-- a line of why. Click it for TalentMate; it fades by itself after a few
-- seconds. Off with /tmate toast.

local SHOW_FOR = 9            -- seconds before it starts to fade
local FADE = 1.5

local toast

local function Create()
    toast = CreateFrame("Button", addonName .. "Toast", UIParent)
    toast:SetSize(360, 64)
    toast:SetPoint("TOP", UIParent, "TOP", 0, -120)
    toast:SetFrameStrata("HIGH")
    toast:SetClampedToScreen(true)
    local bg = toast:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.07, 0.94)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = toast:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(0.35, 0.85, 0.35, 0.9)
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if side[3] then edge:SetHeight(1) else edge:SetWidth(1) end
    end
    toast.icon = toast:CreateTexture(nil, "ARTWORK")
    toast.icon:SetSize(44, 44)
    toast.icon:SetPoint("LEFT", 10, 0)
    toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    toast.title = toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    toast.title:SetPoint("TOPLEFT", 64, -10)
    toast.title:SetPoint("RIGHT", -10, 0)
    toast.title:SetJustifyH("LEFT")
    toast.title:SetWordWrap(false)
    toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toast.text:SetPoint("TOPLEFT", 64, -30)
    toast.text:SetPoint("RIGHT", -10, 0)
    toast.text:SetJustifyH("LEFT")
    toast.text:SetWordWrap(true)
    toast.text:SetTextColor(0.88, 0.86, 0.80)
    toast:SetScript("OnClick", function(self)
        self:Hide()
        ns.ShowWindow()
    end)
    toast:SetScript("OnEnter", function(self) self.shownFor = 0; self:SetAlpha(1) end)
    toast:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver() then return end
        self.shownFor = (self.shownFor or 0) + (elapsed or 0)
        if self.shownFor > SHOW_FOR + FADE then
            self:Hide()
        elseif self.shownFor > SHOW_FOR then
            self:SetAlpha(1 - (self.shownFor - SHOW_FOR) / FADE)
        end
    end)
    toast:Hide()
end

-- title: "New talent point" / "Talents reset"; step: the next step (icon,
-- talent, rank, max, why); extra: a line instead of the why.
function ns.Toast(title, step, extra)
    if not (ns.db and ns.db.toast ~= false) then return end
    if not toast then Create() end
    toast.icon:SetTexture(step and step.icon or "Interface\\Icons\\INV_Misc_Book_09")
    if step then
        toast.title:SetText(("%s: |cffffffff%s|r %d/%s"):format(title, step.talent, step.rank, tostring(step.max or "?")))
    else
        toast.title:SetText(title)
    end
    toast.text:SetText(extra or (step and step.why) or "")
    toast.shownFor = 0
    toast:SetAlpha(1)
    toast:Show()
end

function ns.ToastFrame() return toast end
