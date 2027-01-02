local _, ns = ...

-- Beside the trees: the build you follow (or the ones to pick from), the next
-- talent and why, what comes after it, and the buttons that place and learn.

local H = ns.H
local panel, plan, pick, tools
local cards = {}
local WIDTH = H.WIDTH - H.PAD * 2 - H.TREES - 10 - 24
local R, G, B = 0.88, 0.86, 0.80

-- A wrapped label's height. Forever reports one line for a wrapped label with
-- no height of its own, so it gets room first and is then measured.
local function Height(label, fallback)
    pcall(label.SetHeight, label, 1000)
    local ok, height = pcall(label.GetStringHeight, label)
    height = ok and tonumber(height) or nil
    if not height or height <= 0 then height = fallback end
    height = math.ceil(height) + 2
    pcall(label.SetHeight, label, height)
    return height
end

local function Wrapped(parent, font)
    local label = H.Text(parent, font)
    label:SetWordWrap(true)
    label:SetJustifyV("TOP")
    label:SetTextColor(R, G, B)
    return label
end

function H.PickBuild(id)
    ns.SetBuildID(id, H.group)
    H.picking = false
    local build = ns.ChosenBuild(H.group)
    if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    H.Refresh()
    H.Say(build and ("Following %s."):format(build.name) or "")
    H.PadRefresh(H.FirstTarget())
end

local function Card(index)
    local card = cards[index]
    if card then return card end
    card = CreateFrame("Button", nil, pick)
    ns.Fill(card, 0.12, 0.10, 0.07, 1)
    ns.Outline(card, 0.4)
    local hover = card:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0.3, 0.2)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(32, 32)
    card.icon:SetPoint("TOPLEFT", 8, -8)
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.label = H.Text(card, "GameFontNormalLarge")
    card.label:SetPoint("TOPLEFT", 50, -8)
    -- The share and the green tags can be wider than the card (bigger
    -- fonts on a handheld), so this line wraps and pushes the words down.
    card.meta = Wrapped(card, "GameFontHighlightSmall")
    card.meta:SetPoint("TOPLEFT", 50, -28)
    card.meta:SetWidth(WIDTH - 58)
    card.meta:SetTextColor(0.85, 0.63, 0.40)
    card.words = Wrapped(card, "GameFontHighlightSmall")
    card.words:SetWidth(WIDTH - 16)
    card:SetScript("OnClick", function(self) ns.Try("press " .. self.build.name, H.PickBuild, self.build.id) end)
    cards[index] = card
    return card
end

-- The cards' words, shorter when they'd run under the buttons: 1 is
-- everything, 2 leaves out the sources (shown once you pick the build),
-- 3 keeps the first sentence too.
function H.CardWords(build, why, size)
    local summary = build.summary or ""
    if size >= 3 then summary = summary:match("^(.-%.)%s") or summary end
    return (why and ("|cff50d050Recommended: " .. why .. ".|r\n") or "") .. summary
        .. (size == 1 and ("\n|cffb0aa9c" .. ns.SourcesText(build) .. "|r") or "")
end

local function PlaceCards(builds, picked, why, size)
    local y = -38
    for index, build in ipairs(builds) do
        local card = cards[index]
        card.words:SetText(H.CardWords(build, picked == build and why or nil, size))
        local top = math.max(46, 28 + Height(card.meta, 14) + 4)
        card.words:ClearAllPoints()
        card.words:SetPoint("TOPLEFT", 8, -top)
        local height = top + Height(card.words, 70) + 6
        card:SetSize(WIDTH, height)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", 12, y)
        y = y - height - 8
    end
    return -y
end

local function RefreshPick(tree, talents)
    local builds, top = ns.PickList(ns.Class()), 0
    for _, build in ipairs(builds) do top = math.max(top, ns.Popularity(build) or 0) end
    local okStyle, style = pcall(ns.WeaponStyle)
    local okPick, picked, why = pcall(ns.Recommend, builds, talents, okStyle and style or nil)
    if not okPick then picked, why = nil, nil end
    for index, build in ipairs(builds) do
        local card = Card(index)
        card.build = build
        local look
        for i = #build.points, 1, -1 do
            local found = not look and build.points[i].tree == build.spec and ns.FindTalent(talents, build.points[i].talent)
            look = look or (found and found.icon)
        end
        card.icon:SetTexture(look or "Interface\\Icons\\INV_Misc_Book_09")
        card.label:SetText(build.kind == "mine" and build.name or build.spec)
        local share = ns.Popularity(build)
        card.meta:SetText(build.kind == "mine" and ("Your build, copied " .. tostring(build.checked or ""))
            or build.kind == "wowhead" and "Wowhead's leveling guide"
            or ((share and ("%d%% of levelers"):format(math.floor(share + 0.5)) or "Leveling build")
            .. (share and share == top and "  ·  |cff50d050Most popular|r" or ""))
            .. (picked == build and "  ·  |cff50d050Recommended for you|r" or ""))
        card:Show()
    end
    for index = #builds + 1, #cards do cards[index]:Hide() end
    pick.title:SetText(#builds > 0 and ("Pick a build to follow: " .. ns.KindName(ns.PickKind())) or "There are no builds for your class yet.")
    pick.other:SetLabel("Show " .. ns.KindName(ns.NextPickKind()))
    pick.keep:SetShown(ns.ChosenBuild(H.group) ~= nil and not (tree and tree.staged))
    -- The two buttons grow to fit their words; side by side they can meet
    -- (bigger fonts on a handheld), so then Keep my build goes above.
    local ok, keepWidth, otherWidth = pcall(function() return pick.keep:GetWidth(), pick.other:GetWidth() end)
    local stack = pick.keep:IsShown() and ok and type(keepWidth) == "number" and type(otherWidth) == "number"
        and keepWidth + otherWidth + 8 > WIDTH
    pick.keep:ClearAllPoints()
    if stack then
        pick.keep:SetPoint("BOTTOMRIGHT", pick.other, "TOPRIGHT", 0, 6)
    else
        pick.keep:SetPoint("BOTTOMLEFT", 12, 12)
    end
    -- The cards stay clear of the buttons (bigger fonts on a handheld).
    local okRoom, room = pcall(function()
        local button = pick.other:GetHeight()
        return pick:GetHeight() - 12 - button - (stack and button + 6 or 0)
    end)
    for size = 1, 3 do
        local used = PlaceCards(builds, picked, why, size)
        if not okRoom or type(room) ~= "number" or room <= 0 or used <= room then break end
    end
end

function H.FirstBuild()
    return cards[1] and cards[1]:IsVisible() and cards[1] or nil
end

function H.BuildPlan(body)
    panel = H.Panel(body)
    panel:SetPoint("TOPLEFT", H.TREES + 10, 0)
    panel:SetPoint("BOTTOMRIGHT", 0, 0)

    pick = CreateFrame("Frame", nil, panel)
    pick:SetAllPoints()
    H.pickPage = pick
    pick.title = H.Text(pick, "GameFontNormalLarge")
    pick.title:SetPoint("TOPLEFT", 12, -12)
    pick.keep = H.Button(pick, "Keep my build", 150, function() H.Back() end)
    pick.keep:SetPoint("BOTTOMLEFT", 12, 12)
    -- Wowhead's guides first; this swaps to the players' picks and back.
    pick.other = H.Button(pick, "Show players' picks", 170, function()
        ns.SwapPickKind()
        H.Refresh()
        H.PadRefresh(H.FirstBuild())
    end)
    pick.other:SetPoint("BOTTOMRIGHT", -12, 12)

    plan = CreateFrame("Frame", nil, panel)
    plan:SetAllPoints()
    plan.change = H.Button(plan, "Change build", 104, function()
        H.picking = true
        H.Refresh()
        H.PadRefresh(H.FirstBuild())
    end)
    plan.change:SetPoint("TOPRIGHT", -8, -6)
    plan.name = H.Text(plan, "GameFontNormalLarge")
    plan.name:SetPoint("TOPLEFT", 12, -12)
    plan.name:SetPoint("RIGHT", plan.change, "LEFT", -8, 0)
    plan.name:SetWordWrap(false)

    local bar = CreateFrame("Frame", nil, plan)
    bar:SetSize(WIDTH, 16)
    ns.Fill(bar, 0.15, 0.13, 0.11, 1)
    bar.fill = bar:CreateTexture(nil, "ARTWORK")
    bar.fill:SetPoint("TOPLEFT", 1, -1)
    bar.fill:SetPoint("BOTTOMLEFT", 1, 1)
    bar.fill:SetColorTexture(0.60, 0.44, 0.18, 1)
    bar.text = H.Text(bar, "GameFontHighlightSmall", "CENTER")
    bar.text:SetPoint("CENTER", 0, 0)
    plan.bar = bar
    plan.split = H.Text(plan, "GameFontHighlightSmall")
    plan.split:SetTextColor(0.85, 0.63, 0.40)

    local card = CreateFrame("Frame", nil, plan)
    ns.Fill(card, 0.12, 0.10, 0.07, 1)
    ns.Outline(card, 0.5)
    card.head = H.Text(card, "GameFontNormalSmall")
    card.head:SetPoint("TOPLEFT", 10, -8)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(44, 44)
    card.icon:SetPoint("TOPLEFT", 10, -26)
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.name = H.Text(card, "GameFontNormalLarge")
    card.name:SetPoint("TOPLEFT", 64, -28)
    card.name:SetWidth(WIDTH - 74)
    card.name:SetWordWrap(false)
    card.where = H.Text(card, "GameFontHighlight")
    card.where:SetPoint("TOPLEFT", 64, -50)
    card.why = Wrapped(card, "GameFontHighlight")
    card.why:SetPoint("TOPLEFT", 10, -78)
    card.why:SetWidth(WIDTH - 20)
    plan.card = card

    plan.heading = H.Text(plan, "GameFontNormal")
    plan.list = H.List(plan, {
        icon = true, noHead = true,
        columns = { { key = "rank", width = 50 } },
        fill = function(row, step)
            row.icon:SetTexture(step.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.name:SetText(("|cffaaaaaa%s|r  %s"):format(step.lead, step.talent))
            row.rank:SetText(step.rank)
        end,
        tip = function(step, row) H.Tip(row, function(tip)
            tip:SetText(step.talent)
            tip:AddLine((step.tree or "?") .. " tree", 0.85, 0.63, 0.40)
            tip:AddLine(step.when, 1, 0.82, 0.3)
            if step.why then tip:AddLine(step.why, R, G, B, true) end
        end) end,
    })
    plan.notes = Wrapped(plan, "GameFontHighlightSmall")
    plan.notes:SetTextColor(0.75, 0.72, 0.66)
    plan.notes:SetWidth(WIDTH)

    -- Placing by the build.
    plan.points = H.Text(plan, "GameFontNormalLarge")
    plan.take = H.Button(plan, "Place the next point", 170, function() H.TakeNext(false) end)
    plan.all = H.Button(plan, "Place all", 110, function() H.TakeNext(true) end)
    H.PadGlyph(plan.take, 1)
    H.Tell(plan.take, "Place the build's next point", "A placed point is only yours once you press Learn.")
    H.Tell(plan.all, "Place every point you have", "In your build's order. Nothing is learned until you press Learn.")

    -- Learning and undoing: with or without a build.
    tools = CreateFrame("Frame", nil, panel)
    tools:SetPoint("BOTTOMLEFT", 0, 0)
    tools:SetPoint("BOTTOMRIGHT", 0, 0)
    tools:SetHeight(60)
    tools.undoAll = H.Button(tools, "Undo all", 78, function() H.UndoAll() end)
    tools.undoAll:SetPoint("BOTTOMLEFT", 8, 8)
    tools.undo = H.Button(tools, "Undo last", 78, function() H.UndoLast() end)
    tools.undo:SetPoint("LEFT", tools.undoAll, "RIGHT", 6, 0)
    tools.learn = H.Button(tools, "Learn", 140, function() H.Learn() end, "go")
    H.PadGlyph(tools.learn, 2)
    tools.learn.tall = true
    tools.learn:SetPoint("BOTTOMRIGHT", -8, 8)
    H.Tell(tools.undo, "Put the last placed point back")
    H.Tell(tools.undoAll, "Put every placed point back")
    H.Tell(tools.learn, "Learn the points you placed", "Yours until you reset your talents at a class trainer.")
end

local function RefreshButtons(tree, advice)
    local unspent, count = tree and tree.unspent or 0, #H.placed
    local can_change, why = ns.CanChange()
    local ready = tree and H.Active() and can_change and not H.Learning()
    plan.points:SetText(unspent > 0 and ("|cff50d050%s to spend|r"):format(ns.Plural(unspent, "point"))
        or (count > 0 and "Every point placed" or "|cffaaaaaaNo points to spend|r"))
    -- Greyed buttons say why (Edit Mode open, in a fight...).
    if tree and H.Active() and not can_change and not H.Learning() and why then
        plan.points:SetText(plan.points:GetText() .. "   |cffaaaaaa" .. why .. "|r")
    end
    local can = ready and unspent > 0 and advice and advice.next
    plan.take:Allow(can)
    plan.all:SetLabel(unspent > 1 and ("Place all %d"):format(unspent) or "Place all")
    plan.all:Allow(can and unspent > 1)
    local staged = tree and tree.staged and H.Active()
    tools.undo:Allow(ready and staged and count > 0)
    tools.undoAll:Allow(ready and staged)
    tools.learn:SetLabel(H.Learning() and "Learning..." or (count > 0 and ("Learn " .. ns.Plural(count, "point")) or "Learn"))
    tools.learn:Allow(ready and staged)
end

-- The points of each tree on one line; on two when they are too wide for it
-- (it ran out of the window on a Legion Go, 1 Jan 2027). Returns its lines.
function H.SplitText(label, parts, width)
    label:SetText(table.concat(parts, "    "))
    local wide = ns.TextWidth(label)
    if not wide or wide <= width or #parts < 2 then return 1 end
    label:SetText(table.concat(parts, "    ", 1, #parts - 1) .. "\n" .. parts[#parts])
    return 2
end

local function RefreshAdvice(tree, advice, build, talents)
    local button = H.M.button
    plan.name:SetText(build.name)
    local y = -button - 16
    plan.bar:ClearAllPoints()
    plan.bar:SetPoint("TOPLEFT", 12, y)
    plan.bar.fill:SetWidth(math.max(1, (WIDTH - 2) * (advice.total > 0 and advice.onPlan / advice.total or 0)))
    plan.bar.text:SetText(("%d of %d points on the build"):format(advice.onPlan, advice.total))
    y = y - 22
    local parts = {}
    for _, one in ipairs(ns.TreeSplit(build, talents)) do
        if one.plan > 0 or one.have > 0 then parts[#parts + 1] = ("%s %d/%d"):format(one.tree, one.have, one.plan) end
    end
    local lines = H.SplitText(plan.split, parts, WIDTH)
    plan.split:ClearAllPoints()
    plan.split:SetPoint("TOPLEFT", 12, y)
    y = y - 20 - (lines - 1) * 14

    local step, card, unspent = advice.next, plan.card, tree.unspent
    if step then
        card.head:SetText(unspent > 0 and "|cff50d050TAKE THIS NOW|r" or "NEXT, WHEN YOU GET A POINT")
        card.icon:SetTexture(step.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        card.name:SetText(step.talent)
        card.where:SetText(("Rank %d%s, %s tree"):format(step.rank, step.max and (" of " .. step.max) or "", step.tree or "?"))
        card.why:SetText((tostring(step.why or ""):gsub("%s*%(%d+/%d+%)%s*$", "")))
    else
        card.head:SetText("")
        card.icon:SetTexture("Interface\\Icons\\Achievement_General")
        card.name:SetText("Build complete")
        card.where:SetText("Every point of it is spent.")
        card.why:SetText("")
    end
    local height = 78 + Height(card.why, 32) + 8
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", 12, y)
    card:SetSize(WIDTH, height)
    y = y - height - 10

    local rows = ns.Path(advice, unspent, UnitLevel("player"))
    plan.heading:SetText("The rest of the build, in order")
    plan.heading:ClearAllPoints()
    plan.heading:SetPoint("TOPLEFT", 12, y)
    y = y - 20

    -- From the bottom up: the buttons, the points, the notes; the list takes the rest.
    local bottom = button + 28
    plan.take:ClearAllPoints()
    plan.take:SetPoint("BOTTOMLEFT", 8, bottom)
    plan.all:ClearAllPoints()
    plan.all:SetPoint("LEFT", plan.take, "RIGHT", 6, 0)
    bottom = bottom + button + 10
    plan.points:ClearAllPoints()
    plan.points:SetPoint("BOTTOMLEFT", 12, bottom)
    bottom = bottom + 24
    local notes = {}
    local respec = H.Active() and ns.char.respec
    if respec then
        if unspent == 0 and not tree.staged then
            ns.char.respec = nil
        else
            notes[#notes + 1] = ("|cffffd100Talents reset:|r starting over with %s."):format(ns.Plural(respec.points, "point"))
        end
    end
    if #advice.extra > 0 then
        local names = {}
        for _, extra in ipairs(advice.extra) do names[#names + 1] = extra.name .. " (" .. extra.ranks .. ")" end
        notes[#notes + 1] = "Outside the build: " .. table.concat(names, ", ") .. ". The advice carries on from there."
    end
    if #advice.missing > 0 then
        notes[#notes + 1] = "|cffff9933Not in your trees by that name:|r " .. table.concat(advice.missing, ", ") .. "."
    end
    notes[#notes + 1] = ns.SourcesText(build) .. "."
    plan.notes:SetText(table.concat(notes, "\n"))
    local noteHeight = Height(plan.notes, 24)
    plan.notes:ClearAllPoints()
    plan.notes:SetPoint("BOTTOMLEFT", 12, bottom)
    bottom = bottom + noteHeight + 8
    plan.list.frame:ClearAllPoints()
    plan.list.frame:SetPoint("TOPLEFT", 12, y)
    plan.list.frame:SetPoint("BOTTOMRIGHT", -12, bottom)
    plan.list:SetItems(rows, "Every point of it is spent.", true)
end

function H.RefreshPlan(tree, advice, build, talents)
    local picking = (H.picking or not build) and true or false
    pick:SetShown(picking)
    plan:SetShown(not picking)
    -- Points placed by hand still need learning while there's no build.
    tools:SetShown(not picking or (tree and tree.staged and H.Active()) and true or false)
    if picking then
        RefreshPick(tree, talents or { byName = {}, list = {} })
    else
        RefreshAdvice(tree, advice, build, talents)
    end
    RefreshButtons(tree, advice)
end

function H.PlanTarget()
    for _, button in ipairs({ tools.learn, plan.take, plan.change }) do
        if button.allowed and button:IsVisible() then return button end
    end
    return H.FirstBuild()
end
