local addonName, ns = ...

-- The window. Without a build: the builds for your class to pick from.
-- With one: the next talent to take (name, tree, rank) and why, what comes
-- after it, and how you stand against the build.

local WIDTH, PAD = 440, 14
local INNER = WIDTH - PAD * 2
local TEXT_R, TEXT_G, TEXT_B = 0.88, 0.86, 0.80      -- light on dark, easy to read
local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.65, 0.40

local window, autoOpened
-- Change build: the list shows, but the build you follow stays until you
-- press Choose (Keep my build goes back to it), as in the big window.
-- Holds the id of the build being replaced: a build chosen any other way
-- (the big window, a copied build) ends the picking too.
local picking = false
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

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local function NiceDate(date)
    local y, m, d = tostring(date or ""):match("^(%d+)-(%d+)-(%d+)")
    if not y then return date end
    return ("%d %s %s"):format(tonumber(d), MONTHS[tonumber(m)] or m, y)
end

-- "From Talents Forever and Method, checked 30 Nov 2026": each site once,
-- by its name alone (not the page's).
local SITES = { "Talents Forever", "Method", "Warcraft Tavern", "Wowhead", "Icy Veins", "Mobalytics", "Kami Labs", "WoW Forever Builds" }
local function SiteName(name)
    name = tostring(name or ""):gsub("^Kami%-Labs", "Kami Labs")
    for _, site in ipairs(SITES) do
        if name:lower():find(site:lower(), 1, true) == 1 then return site end
    end
    name = name:gsub("%s*%b()", "")
    return name:match("^(.-)%s+%-%s") or name:match("^(.-),") or name
end
local function SourcesText(build)
    local names, seen = {}, {}
    for _, source in ipairs(build.sources or {}) do
        local site = SiteName(source.name)
        site = site:gsub("^%s+", ""):gsub("%s+$", "")
        if not seen[site] then seen[site] = true; names[#names + 1] = site end
    end
    if #names == 0 then return "" end
    local list = #names == 1 and names[1] or (table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names])
    return "From " .. list .. (build.checked and build.checked ~= "" and (", checked " .. NiceDate(build.checked)) or "")
end

ns.SourcesText = SourcesText

-- How many of the class's levelers take this tree, as a number (or nil).
function ns.Popularity(build)
    return tonumber(tostring(build.popularity or ""):match("^%s*(%d+%.?%d*)%%"))
end

---------------------------------------------------------------------------
-- Picking a build
---------------------------------------------------------------------------

local function PickRow(index)
    local row = pickRows[index]
    if row then return row end
    row = CreateFrame("Frame", nil, window)
    row.bg = Fill(row, 0.10, 0.09, 0.08, 1)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(34, 34)
    row.icon:SetPoint("TOPLEFT", 10, -8)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = Label(row, "GameFontNormalLarge")
    row.name:SetPoint("TOPLEFT", 52, -9)
    row.choose = Button(row, 70, 24, "Choose", function()
        picking = false
        ns.ChooseBuild(row.buildID)
    end)
    row.choose:SetPoint("TOPRIGHT", -8, -6)
    row.meta = Label(row, "GameFontHighlightSmall")
    row.meta:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    row.meta:SetPoint("TOPLEFT", 52, -30)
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
    local builds = ns.PickList(ns.Class())
    local talents = ns.ReadTalents()
    window.heading:SetText("PICK A TALENT TREE FOR YOUR " .. ClassName():upper() .. "  ·  " .. ns.KindName(ns.PickKind()):upper())
    local okStyle, style = pcall(ns.WeaponStyle)
    local okPick, recommended, recommendedWhy = pcall(ns.Recommend, builds, talents, okStyle and style or nil)
    if not okPick then recommended = nil end
    for index, build in ipairs(builds) do
        local row = PickRow(index)
        row.buildID = build.id
        -- The tree's look: the icon of the deepest talent the build takes.
        local capstone = ns.FindTalent(talents, build.points[#build.points].talent)
        for i = #build.points, 1, -1 do
            local point = build.points[i]
            if point.tree == build.spec then
                capstone = ns.FindTalent(talents, point.talent) or capstone
                if capstone and capstone.icon then break end
            end
        end
        row.icon:SetTexture(capstone and capstone.icon or "Interface\\Icons\\INV_Misc_Book_09")
        row.name:SetText(build.kind == "mine" and build.name or build.spec)
        -- Short: how popular, and which is the most popular.
        local share, top = ns.Popularity(build), 0
        for _, other in ipairs(builds) do top = math.max(top, ns.Popularity(other) or 0) end
        local meta = share and ("%d%% of %s levelers"):format(math.floor(share + 0.5), ClassName()) or "Leveling build"
        if share and share == top then meta = meta .. "  ·  |cff50d050Most popular|r" end
        if build.kind == "wowhead" then meta = "Wowhead's leveling guide" end
        if build.kind == "mine" then meta = "Your build, copied " .. tostring(build.checked or "") end
        if recommended == build then meta = meta .. "  ·  |cff50d050Recommended for you|r" end
        row.meta:SetText(meta)
        row.summary:SetText((recommended == build and ("|cff50d050Recommended: " .. recommendedWhy .. ".|r\n") or "") .. (build.summary or ""))
        row.sources:SetText(SourcesText(build))
        local inner = -50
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
    return ("Lv %d  %s%s %d/%s   |cffaaaaaa%s|r"):format(step.level, ns.IconText(step.icon), step.talent, step.rank,
        tostring(step.max or "?"), step.tree or "")
end

local function ShowPlan(y, advice, build)
    window.heading:SetText("NEXT TALENT POINT")
    local card = window.card
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", PAD, y)
    local nextStep = advice.next
    if nextStep then
        card.talent:SetText(nextStep.talent)
        card.icon:SetTexture(nextStep.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        card.icon:Show()
        card.where:SetText(("Rank %d%s  ·  %s tree"):format(
            nextStep.rank, nextStep.max and (" of " .. nextStep.max) or "", nextStep.tree or "?"))
        -- The rank is shown above it, so a trailing "(1/2)" in a reason goes.
        card.why:SetText((tostring(nextStep.why or ""):gsub("%s*%(%d+/%d+%)%s*$", "")))
    else
        card.talent:SetText("Build complete")
        card.icon:SetTexture("Interface\\Icons\\Achievement_General")
        card.icon:Show()
        card.where:SetText("Every point of " .. build.name .. " is spent.")
        card.why:SetText("")
    end
    -- Rank pips: gold for ranks you have, green for the one to take now.
    local max = nextStep and tonumber(nextStep.max) or 0
    for index, pip in ipairs(card.pips) do
        if nextStep and index <= max then
            if index < nextStep.rank then pip:SetColorTexture(0.85, 0.65, 0.25, 1)
            elseif index == nextStep.rank then pip:SetColorTexture(0.35, 0.85, 0.35, 1)
            else pip:SetColorTexture(0.25, 0.22, 0.18, 1) end
            pip:Show()
        else
            pip:Hide()
        end
    end
    -- A green edge while a point is waiting for it.
    local waiting = nextStep and (advice.unspent or 0) > 0
    for _, edge in ipairs(card.edges) do
        if waiting then edge:SetColorTexture(0.35, 0.85, 0.35, 0.9) else edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 0.35) end
    end
    local inner = -66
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

    -- More than one point to spend (after a respec, or a few levels at
    -- once): every one of them, in the build's order, a talent's ranks in a
    -- row on one line. Otherwise the next few coming up.
    local lines = {}
    if unspent >= 2 then
        window.upHeading:SetText(("SPEND NOW, IN THIS ORDER (%d POINTS)"):format(unspent))
        for index, group in ipairs(ns.Grouped(advice.todo)) do
            local ranks = group.from == group.to and ("rank " .. group.to) or ("to " .. group.to)
            lines[#lines + 1] = ("%d. %s%s %s%s  |cffaaaaaa%s|r"):format(index, ns.IconText(group.icon), group.talent, ranks,
                group.max and ("/" .. group.max) or "", group.tree or "")
        end
    else
        window.upHeading:SetText("COMING UP")
        for _, step in ipairs(advice.upcoming) do lines[#lines + 1] = StepText(step) end
    end
    window.upHeading:ClearAllPoints()
    window.upHeading:SetPoint("TOPLEFT", PAD, y - 4)
    window.upHeading:SetShown(#lines > 0)
    if #lines > 0 then y = y - 20 end
    -- Two columns once the list is long, so it still fits a handheld's screen.
    local columns = #lines > 12 and 2 or 1
    local perColumn = math.ceil(#lines / columns)
    for index, text in ipairs(lines) do
        local row = planRows[index]
        if not row then
            row = Label(window, "GameFontHighlightSmall")
            row:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
            planRows[index] = row
        end
        local column = math.floor((index - 1) / perColumn)
        local line = (index - 1) % perColumn
        row:SetWidth(columns == 2 and (INNER / 2 - 6) or INNER)
        row:SetText(text)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", PAD + 4 + column * (INNER / 2), y - line * 16)
        row:Show()
    end
    y = y - perColumn * 16
    for index = #lines + 1, #planRows do planRows[index]:Hide() end

    -- How you stand against the build.
    local notes = {}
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
    local chosen = ns.ChosenBuild()
    if not chosen or picking ~= chosen.id then picking = false end
    -- While picking, the list shows; the build itself only changes on Choose.
    local build = not picking and chosen or nil
    window.sub:SetText(("%s, level %d%s"):format(ClassName(), level, chosen and ("  ·  " .. chosen.name) or ""))
    for _, region in ipairs({ window.card, window.status, window.upHeading, window.notes, window.message, window.banner }) do region:Hide() end
    for _, row in ipairs(pickRows) do row:Hide() end
    for _, row in ipairs(planRows) do row:Hide() end
    local y = -64
    local talents = ns.ReadTalents()
    local advice = build and ns.Advise(build, talents)
    window.split:Hide()
    window.bar:Hide()
    if build then
        local parts = {}
        for _, tree in ipairs(ns.TreeSplit(build, talents)) do
            if tree.plan > 0 or tree.have > 0 then parts[#parts + 1] = ("%s %d/%d"):format(tree.tree, tree.have, tree.plan) end
        end
        window.split:SetText(table.concat(parts, "   "))
        window.split:Show()
        window.bar:Show()
        local share = advice.total > 0 and (advice.onPlan / advice.total) or 0
        window.bar.fill:SetWidth(math.max(1, (INNER - 2) * share))
        window.bar.text:SetText(("%d of %d points on the build"):format(advice.onPlan, advice.total))
        y = y - 30
    end
    -- After a respec: a line saying it's starting over, until the points are spent.
    local respec = ns.char.respec
    if respec and (not advice or (advice.unspent or 0) == 0 or not advice.next) then
        if advice then ns.char.respec = nil end
        respec = nil
    end
    if respec then
        window.banner:SetText(("|cffffd100Talents reset:|r starting %s over at level %d, with %d point%s to spend.")
            :format(build.name, respec.level, respec.points, respec.points == 1 and "" or "s"))
        window.banner:ClearAllPoints()
        window.banner:SetPoint("TOPLEFT", PAD, y)
        window.banner:Show()
        y = y - 20
    end
    window.heading:ClearAllPoints()
    window.heading:SetPoint("TOPLEFT", PAD, y)
    y = y - 20
    if build then
        y = ShowPlan(y, advice, build)
    else
        y = ShowPicker(y)
    end
    -- Change build with a plan; Keep my build while picking another.
    window.change:SetShown(chosen ~= nil)
    window.change.label:SetText(build and "Change build" or "Keep my build")
    window.change:ClearAllPoints()
    window.change:SetPoint("TOPLEFT", PAD, y - 4)
    if chosen and not build then y = y - 30 end   -- its own row above the others
    window.other:SetShown(not build)
    window.other.label:SetText("Show " .. ns.KindName(ns.NextPickKind()))
    window.other:ClearAllPoints()
    window.other:SetPoint("TOPLEFT", PAD, y - 4)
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
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Remembered for next time ({ point, relativePoint, x, y }).
        local point, _, relativePoint, x, y = self:GetPoint()
        if point and type(x) == "number" and type(y) == "number" then
            ns.db.windowPoint = { point, relativePoint or point, x, y }
        end
    end)
    ns.PlaceWindow()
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
    -- Points per tree (spent / the build's), and a bar for the build so far.
    window.split = Label(window, "GameFontHighlightSmall")
    window.split:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    window.split:SetPoint("TOPLEFT", PAD, -72)
    local bar = CreateFrame("Frame", nil, window)
    bar:SetSize(INNER, 12)
    bar:SetPoint("TOPLEFT", PAD, -56)
    bar.bg = Fill(bar, 0.15, 0.13, 0.11, 1)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.fill:SetColorTexture(0.80, 0.60, 0.25, 1)
    bar.text = Label(bar, "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER", 0, 0)
    window.bar = bar
    local close = Button(window, 28, 28, "x", function() window:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)

    window.heading = Label(window, "GameFontNormalSmall")
    window.heading:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)

    -- The next point: a card with the talent, where it is, and why.
    local card = CreateFrame("Frame", nil, window)
    card.bg = Fill(card, 0.12, 0.10, 0.07, 1)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(46, 46)
    card.icon:SetPoint("TOPLEFT", 10, -10)
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.talent = Label(card, "GameFontNormalLarge")
    card.talent:SetPoint("TOPLEFT", 66, -11)
    card.where = Label(card, "GameFontHighlightSmall")
    card.where:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    card.where:SetPoint("TOPLEFT", 66, -32)
    card.where:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    card.talent:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    card.pips = {}
    for index = 1, 5 do
        local pip = card:CreateTexture(nil, "ARTWORK")
        pip:SetSize(14, 6)
        pip:SetPoint("TOPLEFT", 66 + (index - 1) * 18, -48)
        card.pips[index] = pip
    end
    card.edges = {}
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = card:CreateTexture(nil, "BORDER")
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if side[3] then edge:SetHeight(1) else edge:SetWidth(1) end
        card.edges[#card.edges + 1] = edge
    end
    card.why = Label(card, "GameFontHighlight", true)
    card.why:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
    card.why:SetWidth(INNER - 20)
    window.card = card

    window.status = Label(window, "GameFontHighlight")
    window.banner = Label(window, "GameFontHighlightSmall")
    window.banner:SetTextColor(TEXT_R, TEXT_G, TEXT_B)
    window.upHeading = Label(window, "GameFontNormalSmall")
    window.upHeading:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    window.upHeading:SetText("COMING UP")
    window.notes = Label(window, "GameFontHighlightSmall", true)
    window.notes:SetTextColor(0.78, 0.76, 0.70)
    window.notes:SetWidth(INNER)
    window.message = Label(window, "GameFontHighlight")
    window.message:SetTextColor(TEXT_R, TEXT_G, TEXT_B)

    -- Opens the list without dropping the build: it only changes on Choose.
    window.change = Button(window, 120, 26, "Change build", function()
        local chosen = ns.ChosenBuild()
        picking = not picking and chosen and chosen.id or false
        ns.RefreshWindow()
    end)
    -- While picking: Wowhead's guides first; this swaps to the players' picks and back.
    window.other = Button(window, 170, 26, "", function()
        ns.SwapPickKind()
        ns.RefreshWindow()
    end)
    window.auto = Button(window, 170, 26, "", function()
        ns.db.autoShow = not ns.db.autoShow
        ns.RefreshWindow()
    end)
    window:SetScript("OnShow", function() ns.RefreshWindow() end)
    window:SetScript("OnHide", function() autoOpened, picking = false, false end)
    window:Hide()
    -- The controller: B closes it, the D-pad moves over its buttons. Not
    -- when it opened by itself beside the game's talent window: the cursor
    -- stays in the game's window, where the points are spent.
    window.padWait = function() return autoOpened end
    if ns.DPad then ns.DPad.Window(window) end
end

-- Where it was left last time, else beside the game's talent window.
function ns.PlaceWindow()
    if not window then return end
    window:ClearAllPoints()
    local saved = ns.db and ns.db.windowPoint
    if type(saved) == "table" and type(saved[1]) == "string" then
        window:SetPoint(saved[1], UIParent, type(saved[2]) == "string" and saved[2] or saved[1],
            tonumber(saved[3]) or 0, tonumber(saved[4]) or 0)
    else
        window:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40)
    end
end

function ns.ShowWindow(auto)
    if not window then Create() end
    if window:IsShown() then ns.RefreshWindow() return end
    window:Show()
    autoOpened = auto and true or false
    ns.RefreshWindow()
end

-- /tmate build: the builds list, keeping the current build until Choose.
function ns.ChangeBuild()
    if not window then Create() end
    local chosen = ns.ChosenBuild()
    picking = chosen and chosen.id or false
    if not window:IsShown() then
        window:Show()
        autoOpened = false
    end
    ns.RefreshWindow()
end

function ns.HideIfAutoOpened()
    if window and window:IsShown() and autoOpened then window:Hide() end
end

function ns.ToggleWindow()
    if window and window:IsShown() then window:Hide() else ns.ShowWindow() end
end

function ns.Window() return window end
