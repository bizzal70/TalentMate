local addonName, ns = ...

-- The window. Without a build: the builds for your class to pick from.
-- With one: the next talent to take (name, tree, rank) and why, what comes
-- after it, and how you stand against the build.

local WIDTH, PAD = 440, 14
local INNER = WIDTH - PAD * 2
local TEXT_R, TEXT_G, TEXT_B = 0.88, 0.86, 0.80      -- light on dark, easy to read
local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.65, 0.40

local window, autoOpened
local pickRows, planRows = {}, {}

local function Fill(frame, r, g, b, a, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function Label(parent, font, wrap)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(wrap and true or false)
    return label
end

local function Button(parent, width, height, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.bg = Fill(button, 0.20, 0.15, 0.09, 1)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.10)
    button.label = Label(button, "GameFontHighlightSmall")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- A wrapped label's height. Forever reports one line for a wrapped label
-- with no height of its own, so it gets room first, is measured, then is
-- given exactly that height (as JunkMate's Measure does).
local function Height(label, fallback)
    pcall(label.SetHeight, label, 1000)
    local ok, height = pcall(label.GetStringHeight, label)
    height = ok and tonumber(height) or nil
    if not height or height <= 0 then height = fallback end
    height = math.ceil(height)
    pcall(label.SetHeight, label, height)
    return height
end

local function ClassName()
    local name = UnitClass("player")
    return name or "?"
end

local function SourcesText(build)
    local names = {}
    for _, source in ipairs(build.sources or {}) do names[#names + 1] = source.name end
    return #names > 0 and ("From " .. table.concat(names, ", ") .. (build.checked and (", checked " .. build.checked) or "")) or ""
end

---------------------------------------------------------------------------
-- Picking a build
---------------------------------------------------------------------------

local function PickRow(index)
    local row = pickRows[index]
    if row then return row end
    row = CreateFrame("Frame", nil, window)
    row.bg = Fill(row, 0.10, 0.09, 0.08, 1)
    row.name = Label(row, "GameFontNormal")
    row.name:SetPoint("TOPLEFT", 10, -8)
    row.choose = Button(row, 70, 24, "Choose", function() ns.ChooseBuild(row.buildID) end)
    row.choose:SetPoint("TOPRIGHT", -8, -6)
    row.meta = Label(row, "GameFontHighlightSmall")
    row.meta:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    row.meta:SetPoint("TOPLEFT", 10, -26)
    row.summary = Label(row, "GameFontHighlightSmall", true)
    row.summary:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
    row.summary:SetWidth(INNER - 20)
    row.sources = Label(row, "GameFontHighlightSmall", true)
    row.sources:SetTextColor(0.70, 0.68, 0.62)
    row.sources:SetWidth(INNER - 20)
    pickRows[index] = row
    return row
end

local function ShowPicker(y)
    local builds = ns.BuildsFor(ns.Class())
    window.heading:SetText("PICK A BUILD FOR YOUR " .. ClassName():upper())
    for index, build in ipairs(builds) do
        local row = PickRow(index)
        row.buildID = build.id
        row.name:SetText(build.name)
        row.meta:SetText(build.spec .. ((build.popularity and build.popularity ~= "") and ("  ·  " .. build.popularity) or ""))
        row.summary:SetText(build.summary or "")
        row.sources:SetText(SourcesText(build))
        local inner = -44
        row.summary:ClearAllPoints()
        row.summary:SetPoint("TOPLEFT", 10, inner)
        inner = inner - Height(row.summary, 12) - 4
        row.sources:ClearAllPoints()
        row.sources:SetPoint("TOPLEFT", 10, inner)
        inner = inner - Height(row.sources, 12) - 8
        row:SetSize(INNER, -inner)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD, y)
        row:Show()
        y = y - (-inner) - 6
    end
    for index = #builds + 1, #pickRows do pickRows[index]:Hide() end
    if #builds == 0 then
        window.message:SetText("There are no builds for your class yet.")
        window.message:ClearAllPoints()
        window.message:SetPoint("TOPLEFT", PAD, y)
        window.message:Show()
        y = y - 20
    end
    return y
end

---------------------------------------------------------------------------
-- Following a build
---------------------------------------------------------------------------

local function StepText(step)
    return ("Lv %d   %s %d/%s   |cffaaaaaa%s|r"):format(step.level, step.talent, step.rank, tostring(step.max or "?"), step.tree or "")
end

local function ShowPlan(y, advice, build)
    window.heading:SetText("NEXT TALENT POINT")
    local card = window.card
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", PAD, y)
    local nextStep = advice.next
    if nextStep then
        card.talent:SetText(nextStep.talent)
        card.where:SetText(("Rank %d%s  ·  %s tree  ·  level %d in the build"):format(
            nextStep.rank, nextStep.max and (" of " .. nextStep.max) or "", nextStep.tree or "?", nextStep.level))
        card.why:SetText(nextStep.why or "")
    else
        card.talent:SetText("Build complete")
        card.where:SetText("Every point of " .. build.name .. " is spent.")
        card.why:SetText("")
    end
    local inner = -50
    card.why:ClearAllPoints()
    card.why:SetPoint("TOPLEFT", 10, inner)
    inner = inner - Height(card.why, 12) - 10
    card:SetSize(INNER, -inner)
    card:Show()
    y = y - (-inner) - 8

    -- Points to spend, or when the next one comes.
    local unspent = advice.unspent or 0
    if unspent > 0 then
        window.status:SetText(("|cff50d050You have %d point%s to spend.|r"):format(unspent, unspent == 1 and "" or "s"))
    elseif nextStep then
        window.status:SetText("Your next point comes with the next level.")
    else
        window.status:SetText("")
    end
    window.status:ClearAllPoints()
    window.status:SetPoint("TOPLEFT", PAD, y)
    window.status:Show()
    y = y - 18

    -- Coming up.
    window.upHeading:ClearAllPoints()
    window.upHeading:SetPoint("TOPLEFT", PAD, y - 4)
    window.upHeading:SetShown(#advice.upcoming > 0)
    if #advice.upcoming > 0 then y = y - 20 end
    for index, step in ipairs(advice.upcoming) do
        local row = planRows[index]
        if not row then
            row = Label(window, "GameFontHighlightSmall")
            row:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
            planRows[index] = row
        end
        row:SetText(StepText(step))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD + 4, y)
        row:Show()
        y = y - 16
    end
    for index = #advice.upcoming + 1, #planRows do planRows[index]:Hide() end

    -- How you stand against the build.
    local notes = { ("On the build: %d of %d points."):format(advice.onPlan, advice.total) }
    if #advice.extra > 0 then
        local parts = {}
        for _, extra in ipairs(advice.extra) do parts[#parts + 1] = extra.name .. " (" .. extra.ranks .. ")" end
        notes[#notes + 1] = "Spent outside the build: " .. table.concat(parts, ", ") .. ". The advice carries on from there."
    end
    if #advice.missing > 0 then
        notes[#notes + 1] = "|cffff9933Not in your talent tree by that name:|r " .. table.concat(advice.missing, ", ")
            .. ". Forever may have renamed them; tell the author (/tmate errors copy)."
    end
    notes[#notes + 1] = build.name .. ". " .. SourcesText(build) .. "."
    window.notes:SetText(table.concat(notes, "\n"))
    window.notes:ClearAllPoints()
    window.notes:SetPoint("TOPLEFT", PAD, y - 6)
    window.notes:Show()
    y = y - 6 - Height(window.notes, 40) - 6
    return y
end

---------------------------------------------------------------------------

function ns.RefreshWindow()
    if not window or not window:IsShown() then return end
    local level = UnitLevel("player") or 0
    local build = ns.ChosenBuild()
    window.sub:SetText(("%s, level %d%s"):format(ClassName(), level, build and ("  ·  " .. build.name) or ""))
    for _, region in ipairs({ window.card, window.status, window.upHeading, window.notes, window.message }) do region:Hide() end
    for _, row in ipairs(pickRows) do row:Hide() end
    for _, row in ipairs(planRows) do row:Hide() end
    local y = -64
    window.heading:ClearAllPoints()
    window.heading:SetPoint("TOPLEFT", PAD, y)
    y = y - 20
    if build then
        local advice = ns.Advise(build, ns.ReadTalents())
        y = ShowPlan(y, advice, build)
        window.change:Show()
    else
        y = ShowPicker(y)
        window.change:Hide()
    end
    window.change:ClearAllPoints()
    window.change:SetPoint("TOPLEFT", PAD, y - 4)
    window.auto:ClearAllPoints()
    window.auto:SetPoint("TOPRIGHT", -PAD, y - 4)
    window.auto.label:SetText(ns.db.autoShow and "Opens with talents: on" or "Opens with talents: off")
    window:SetHeight(-(y - 4) + 26 + PAD)
    window.lastAdvice = build and ns.Advise(build, ns.ReadTalents()) or nil
end

local function Create()
    window = CreateFrame("Frame", addonName .. "Window", UIParent)
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    window:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40)
    window:SetWidth(WIDTH)
    Fill(window, 0.05, 0.05, 0.06, 0.97)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = window:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 0.6)
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if side[3] then edge:SetHeight(1) else edge:SetWidth(1) end
    end
    tinsert(UISpecialFrames, window:GetName())

    local title = Label(window, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText("TalentMate")
    title:SetTextColor(1, 0.85, 0.6)
    window.sub = Label(window, "GameFontHighlightSmall")
    window.sub:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
    window.sub:SetPoint("TOPLEFT", PAD, -38)
    local close = Button(window, 28, 28, "x", function() window:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)

    window.heading = Label(window, "GameFontNormalSmall")
    window.heading:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)

    -- The next point: a card with the talent, where it is, and why.
    local card = CreateFrame("Frame", nil, window)
    card.bg = Fill(card, 0.12, 0.10, 0.07, 1)
    card.talent = Label(card, "GameFontNormalLarge")
    card.talent:SetPoint("TOPLEFT", 10, -10)
    card.where = Label(card, "GameFontHighlightSmall")
    card.where:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    card.where:SetPoint("TOPLEFT", 10, -32)
    card.why = Label(card, "GameFontHighlight", true)
    card.why:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
    card.why:SetWidth(INNER - 20)
    window.card = card

    window.status = Label(window, "GameFontHighlight")
    window.upHeading = Label(window, "GameFontNormalSmall")
    window.upHeading:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    window.upHeading:SetText("COMING UP")
    window.notes = Label(window, "GameFontHighlightSmall", true)
    window.notes:SetTextColor(0.78, 0.76, 0.70)
    window.notes:SetWidth(INNER)
    window.message = Label(window, "GameFontHighlight")
    window.message:SetTextColor(TEXT_R, TEXT_G, TEXT_B)

    window.change = Button(window, 120, 26, "Change build", function()
        ns.char.build = nil
        ns.RefreshWindow()
    end)
    window.auto = Button(window, 170, 26, "", function()
        ns.db.autoShow = not ns.db.autoShow
        ns.RefreshWindow()
    end)
    window:SetScript("OnShow", function() ns.RefreshWindow() end)
    window:SetScript("OnHide", function() autoOpened = false end)
    window:Hide()
end

function ns.ShowWindow(auto)
    if not window then Create() end
    if window:IsShown() then ns.RefreshWindow() return end
    window:Show()
    autoOpened = auto and true or false
    ns.RefreshWindow()
end

function ns.HideIfAutoOpened()
    if window and window:IsShown() and autoOpened then window:Hide() end
end

function ns.ToggleWindow()
    if window and window:IsShown() then window:Hide() else ns.ShowWindow() end
end

function ns.Window() return window end
