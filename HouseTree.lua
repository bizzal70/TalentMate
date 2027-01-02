local _, ns = ...

-- The three trees: every talent where the game has it, its ranks, what the
-- build wants of it, and the presses that place a point and put it back.
-- Points are placed first and learned together (the game's own way), so
-- nothing is for good until Learn.

local H = ns.H
local TREES = 738            -- how wide the three trees are
H.TREES = TREES

local area, lineLayer
local panels, nodeButtons, lines = {}, {}, {}
local tree                   -- as read last (Tree.lua)
local base                   -- [node id] = its rank before anything was placed
local placed = {}            -- node ids, in the order points were placed
local learning               -- { words } while the game is asked
H.placed = placed

function H.Tree() return tree end
function H.Active() return H.group == ns.ActiveGroup() end
function H.Learning() return learning ~= nil end
local function Forget() for i = #placed, 1, -1 do placed[i] = nil end end

local GREEN, GOLD, GREY, BLUE, COPPER = { 0.35, 0.85, 0.35 }, { 0.95, 0.75, 0.25 }, { 0.32, 0.30, 0.28 }, { 0.35, 0.65, 1 }, { 0.72, 0.46, 0.22 }

-- What the build wants of each talent, by its plain name: { ranks, from, to }
local wanted, nextKey = {}, nil
local function ReadWanted(build, talents, advice)
    wanted, nextKey = {}, nil
    if not build then return end
    local keys = {}
    for index, point in ipairs(build.points) do
        local key = keys[point.talent]
        if not key then
            local game = ns.FindTalent(talents, point.talent)
            key = ns.Plain(game and game.name or point.talent)
            keys[point.talent] = key
        end
        local level = point.level or (index + 9)
        local entry = wanted[key] or { ranks = 0, from = level, why = point.why }
        entry.ranks, entry.to = entry.ranks + 1, level
        wanted[key] = entry
    end
    nextKey = advice.next and ns.Plain(advice.next.talent)
end

-- The game's words for a talent's rank, added as plain lines. (Its own
-- AppendInfo rebuilds the whole tooltip when the spell's text loads, and
-- everything we wrote, the name first of all, was gone.)
local told = {}              -- the data behind the tooltip up now
local function AddTalentText(tip, entryID, rank)
    if not (entryID and C_TooltipInfo and C_TooltipInfo.GetTraitEntry) then return end
    local ok, data = pcall(C_TooltipInfo.GetTraitEntry, entryID, rank)
    if not ok or type(data) ~= "table" then return end
    if data.dataInstanceID then told[data.dataInstanceID] = true end
    -- On the strip the short facts (mana, range, instant) share a line.
    local facts = {}
    local function Facts()
        if facts[1] then tip:AddLine(table.concat(facts, ", "), 1, 1, 1) end
        facts = {}
    end
    for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
        local left, right = line.leftText, line.rightText
        -- "Passive" says nothing worth a line of the strip.
        if type(left) == "string" and left ~= "" and not (tip.isStrip == true and left == (SPELL_PASSIVE or "Passive")) then
            local c, d = line.leftColor or {}, line.rightColor or {}
            if type(right) ~= "string" or right == "" then right = nil end
            if tip.isStrip == true and #left + #(right or "") <= 40 and not left:find("%.$") then
                facts[#facts + 1] = left
                facts[#facts + 1] = right
            elseif right then
                if tip.isStrip == true then Facts() end
                tip:AddDoubleLine(left, right, c.r or 1, c.g or 1, c.b or 1, d.r or 1, d.g or 1, d.b or 1)
            else
                if tip.isStrip == true then Facts() end
                -- The strip has three columns: a long text goes in by the sentence.
                local rest = left
                while tip.isStrip == true and #rest > 160 do
                    local cut = rest:find("%.%s+%u", 40)
                    if not cut then break end
                    tip:AddLine(rest:sub(1, cut), c.r or 1, c.g or 1, c.b or 1, true)
                    rest = rest:sub(cut + 1):gsub("^%s+", "")
                end
                tip:AddLine(rest, c.r or 1, c.g or 1, c.b or 1, true)
            end
        end
    end
    if tip.isStrip == true then Facts() end
end

-- On the strip: the talent and your build, what it does now, and what the
-- next rank does, a column each.
local function StripTip(tip, node)
    local more = node.rank > 0 and node.rank < node.max and node.entryID
    local want = wanted[ns.Plain(node.name)]
    local locked = H.Active() and tree and ns.Lock(tree, tree.byID[node.id] or node)
    tip:SetText(node.name)
    tip:AddLine(("Rank %d of %d"):format(node.rank, node.max), 1, 0.82, 0.3)
    -- Not "No points to spend": the panel beside the trees says so.
    if locked then tip:AddLine("Locked: " .. (ns.WhyNot(tree, tree.byID[node.id] or node) or ""), 1, 0.45, 0.4) end
    if want then
        tip:AddLine(("Your build: %d of %d, %s"):format(want.ranks, node.max,
            want.from == want.to and ("level " .. want.from) or ("levels %d to %d"):format(want.from, want.to)), 0.85, 0.63, 0.40)
    end
    local why = want and want.why
    if why and more then tip:AddLine(why, 0.88, 0.86, 0.8) end
    tip:Column(2)
    if more then tip:AddLine("Now:", 0.6, 0.9, 0.6) end
    AddTalentText(tip, node.entryID, math.max(1, node.rank))
    tip:Column(3)
    if more then
        tip:AddLine("Next rank:", 0.6, 0.9, 0.6)
        AddTalentText(tip, node.entryID, node.rank + 1)
    end
    if why and not more then
        tip:AddLine("Why your build takes it: " .. why, 0.88, 0.86, 0.8)
    end
end

local function NodeTip(button)
    local node = button.node
    told = {}
    H.Tip(button, function(tip)
        if tip.isStrip == true then return StripTip(tip, node) end
        -- The game's own talent text starts at "Passive": the name goes above it.
        tip:SetText(node.name)
        AddTalentText(tip, node.entryID, math.max(1, node.rank))
        tip:AddLine(("Rank %d of %d"):format(node.rank, node.max), 1, 0.82, 0.3)
        if node.rank > 0 and node.rank < node.max and node.entryID then
            tip:AddLine("Next rank:", 0.6, 0.9, 0.6)
            AddTalentText(tip, node.entryID, node.rank + 1)
        end
        local want = wanted[ns.Plain(node.name)]
        if want then
            tip:AddLine(" ")
            tip:AddLine(("Your build: %d of %d, %s"):format(want.ranks, node.max,
                want.from == want.to and ("level " .. want.from) or ("levels %d to %d"):format(want.from, want.to)), 0.85, 0.63, 0.40, true)
            if want.why then tip:AddLine(want.why, 0.88, 0.86, 0.8, true) end
        end
        local why = H.Active() and tree and ns.WhyNot(tree, tree.byID[node.id] or node)
        local locked = H.Active() and tree and ns.Lock(tree, tree.byID[node.id] or node)
        if why then tip:AddLine((locked and "Locked: " or "") .. why, 1, 0.45, 0.4, true) end
    end)
end

-- The text of a talent looked at for the first time arrives a moment later.
local textEvents = CreateFrame("Frame")
pcall(textEvents.RegisterEvent, textEvents, "TOOLTIP_DATA_UPDATE")
textEvents:SetScript("OnEvent", function(_, _, id)
    if not (id and told[id]) then return end
    for _, button in ipairs(nodeButtons) do
        if button:IsShown() and (ns.PadHints.Telling(button) or (GameTooltip:IsShown() and GameTooltip:IsOwned(button))) then ns.Try("talent tip", NodeTip, button); return end
    end
end)

local function Border(button)
    local edges = {}
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = button:CreateTexture(nil, "OVERLAY")
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        edges[#edges + 1] = { edge, side[3] }
    end
    return function(color, thick)
        for _, edge in ipairs(edges) do
            edge[1]:SetColorTexture(color[1], color[2], color[3], 1)
            if edge[2] then edge[1]:SetHeight(thick) else edge[1]:SetWidth(thick) end
        end
    end
end

local function NodeButton(index)
    local button = nodeButtons[index]
    if button then return button end
    button = CreateFrame("Button", nil, area)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.padDoes = "Place a point"   -- the hint line, with a controller
    ns.Fill(button, 0, 0, 0, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.border = Border(button)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0.3, 0.28)
    local plate = button:CreateTexture(nil, "OVERLAY", nil, 2)
    plate:SetColorTexture(0, 0, 0, 0.9)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetDrawLayer("OVERLAY", 3)
    button.label:SetPoint("BOTTOM", 0, -8)
    plate:SetPoint("TOPLEFT", button.label, "TOPLEFT", -3, 1)
    plate:SetPoint("BOTTOMRIGHT", button.label, "BOTTOMRIGHT", 3, -1)
    -- A padlock on a talent of the build that isn't open yet.
    button.lock = button:CreateTexture(nil, "OVERLAY", nil, 4)
    button.lock:SetSize(16, 16)
    button.lock:SetPoint("TOPRIGHT", 5, 5)
    button.lock:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
    button.lock:Hide()
    -- Over the build's next point, or what a locked one needs.
    button.mark = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.mark:SetPoint("BOTTOM", button, "TOP", 0, 1)
    button.mark:SetTextColor(0.35, 1, 0.35)
    button:SetScript("OnClick", function(self, which)
        if which == "RightButton" then
            ns.Try("press put back", H.PutBackNode, self.node)
        else
            ns.Try("press talent", H.PressNode, self.node)
        end
        if GameTooltip:IsShown() or ns.PadHints.Telling(self) then NodeTip(self) end
    end)
    button:SetScript("OnEnter", NodeTip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    nodeButtons[index] = button
    return button
end

function H.BuildTrees(body)
    area = CreateFrame("Frame", nil, body)
    area:SetPoint("TOPLEFT", 0, 0)
    area:SetPoint("BOTTOMLEFT", 0, 0)
    area:SetWidth(TREES)
    local width = (TREES - 12) / 3
    for index = 1, 3 do
        local panel = H.Panel(area)
        panel:SetPoint("TOPLEFT", (index - 1) * (width + 6), 0)
        panel:SetPoint("BOTTOMLEFT", (index - 1) * (width + 6), 0)
        panel:SetWidth(width)
        panel.icon = panel:CreateTexture(nil, "ARTWORK")
        panel.icon:SetSize(24, 24)
        panel.icon:SetPoint("TOPLEFT", 8, -6)
        panel.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        panel.name = H.Text(panel, "GameFontNormalLarge")
        panel.name:SetPoint("LEFT", panel.icon, "RIGHT", 8, 0)
        panel.spent = H.Text(panel, "GameFontHighlight", "RIGHT")
        panel.spent:SetPoint("TOPRIGHT", -10, -11)
        panels[index] = panel
    end
    -- The lines between talents: over the panels, under the talents.
    lineLayer = CreateFrame("Frame", nil, area)
    lineLayer:SetAllPoints()
    lineLayer:SetFrameLevel((tonumber(area:GetFrameLevel()) or 1) + 3)
end

-- "Elemental Combat" ran into "0 points" (Legion Go, 1 Jan 2027): when a
-- tree's name leaves no room for it, all three show just the number.
function H.FitHeads(list, width)
    local tight = false
    for _, panel in ipairs(list) do
        local name, spent = ns.TextWidth(panel.name), ns.TextWidth(panel.spent)
        if panel:IsShown() and name and spent and 40 + name + 8 + spent + 10 > width then tight = true end
    end
    if not tight then return end
    for _, panel in ipairs(list) do panel.spent:SetText((tostring(panel.spent:GetText() or ""):match("^%d+")) or "") end
end

-- The trees' talents, where the game has them, to fit their panels.
local TOP, SIDE, BOTTOM = 68, 34, 40
local function Draw()
    local width, height = (TREES - 12) / 3, H.M.height - H.HEAD - H.FOOT - H.PAD - 4
    local rangeX, rangeY, gap = 1, 1, nil
    local bounds = {}
    for index, one in ipairs(tree.trees) do
        local left, right, top, bottom = math.huge, -math.huge, math.huge, -math.huge
        for i, node in ipairs(one.nodes) do
            left, right, top, bottom = math.min(left, node.x), math.max(right, node.x), math.min(top, node.y), math.max(bottom, node.y)
            for j = i + 1, #one.nodes do
                -- The closest two talents say how big one may be.
                local other = one.nodes[j]
                local far = math.max(math.abs(node.x - other.x), math.abs(node.y - other.y))
                if far > 0 and (not gap or far < gap) then gap = far end
            end
        end
        bounds[index] = { left = left, right = right, top = top }
        if #one.nodes > 0 then rangeX, rangeY = math.max(rangeX, right - left), math.max(rangeY, bottom - top) end
    end
    local scaleX, scaleY = (width - SIDE * 2) / rangeX, (height - TOP - BOTTOM) / rangeY
    local size = math.floor(math.max(22, math.min(42, (gap or 100) * math.min(scaleX, scaleY) * 0.72)))
    local used, lineCount, at = 0, 0, {}
    local level = (tonumber(area:GetFrameLevel()) or 1) + 6
    for index, panel in ipairs(panels) do
        local one, bound = tree.trees[index], bounds[index]
        panel:SetShown(one ~= nil)
        if one then
            panel.icon:SetTexture(one.icon or "Interface\\Icons\\INV_Misc_Book_09")
            panel.name:SetText(one.name)
            panel.spent:SetText(ns.Plural(one.spent, "point"))
            local indent = (width - (bound.right - bound.left) * scaleX) / 2
            for _, node in ipairs(one.nodes) do
                used = used + 1
                local button = NodeButton(used)
                button.node = node
                button:SetSize(size, size)
                button:ClearAllPoints()
                button:SetPoint("CENTER", panel, "TOPLEFT", indent + (node.x - bound.left) * scaleX, -(TOP + (node.y - bound.top) * scaleY))
                button:SetFrameLevel(level)
                button:Show()
                at[node.id] = button
            end
        end
    end
    H.FitHeads(panels, width)
    for index = used + 1, #nodeButtons do nodeButtons[index]:Hide() end
    for id, node in pairs(tree.byID) do
        for _, edge in ipairs(node.edges) do
            local to = at[edge.targetNode]
            if to and at[id] then
                lineCount = lineCount + 1
                local line = lines[lineCount] or lineLayer:CreateLine(nil, "ARTWORK")
                lines[lineCount] = line
                line:SetThickness(3)
                line:SetStartPoint("CENTER", at[id])
                line:SetEndPoint("CENTER", to)
                local color = node.rank >= node.max and GOLD or GREY
                line:SetColorTexture(color[1], color[2], color[3], 1)
                line:Show()
            end
        end
    end
    for index = lineCount + 1, #lines do lines[index]:Hide() end
end

local function Paint()
    local words = (H.find:GetText() or ""):lower():match("^%s*(.-)%s*$")
    -- "10 more" over every locked talent of a row ran together ("10 more10
    -- more"): a row's talents all need the same points, so only the row's
    -- first one says it; the others keep their padlock.
    local rows = {}
    for _, button in ipairs(nodeButtons) do
        local node = button.node
        if node and button:IsShown() then
            local new = node.rank - (base and base[node.id] or node.rank)
            local can = node.can and tree.unspent > 0 and H.Active()
            local want = wanted[ns.Plain(node.name)]
            -- A talent of the build that can't be taken yet (its row isn't
            -- open, or the talent before it isn't done): grey, a padlock,
            -- and what it needs above it, so it never looks ready.
            local lock = want and H.Active() and not can and new == 0 and ns.Lock(tree, tree.byID[node.id] or node)
            button.icon:SetTexture(node.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            button.icon:SetDesaturated((node.rank == 0 and not can and not want) or (lock and node.rank == 0) and true or false)
            button.lock:SetShown(lock and true or false)
            if new > 0 then button.border(BLUE, 3)
            elseif node.rank >= node.max then button.border(GOLD, 2)
            elseif can then button.border(GREEN, 2)
            elseif node.rank > 0 then button.border(GOLD, 1)
            elseif lock then button.border(GREY, 1)
            elseif want then button.border(COPPER, 2)
            else button.border(GREY, 1) end
            button.label:SetText(("%d/%d"):format(node.rank, node.max))
            if new > 0 then button.label:SetTextColor(0.5, 0.8, 1)
            elseif node.rank >= node.max then button.label:SetTextColor(1, 0.82, 0.3)
            elseif can then button.label:SetTextColor(0.4, 1, 0.4)
            elseif lock then button.label:SetTextColor(0.62, 0.55, 0.48)
            elseif want then button.label:SetTextColor(0.95, 0.68, 0.40)
            else button.label:SetTextColor(0.75, 0.75, 0.75) end
            -- Points placed but not saved: "+1" as well as the blue.
            local placed = new > 0 and ("+%d"):format(new) or nil
            if nextKey == ns.Plain(node.name) and not lock then
                button.mark:SetText(placed and (placed .. " Next") or "Next")
                button.mark:SetTextColor(0.35, 1, 0.35)
            elseif placed then
                button.mark:SetText(placed)
                button.mark:SetTextColor(0.5, 0.8, 1)
            elseif lock then
                button.mark:SetText(lock)
                button.mark:SetTextColor(0.85, 0.6, 0.45)
                if lock:find(" more$") then
                    local full = tree.byID[node.id] or node
                    local key = tostring(full.tree and full.tree.name or "") .. "|" .. tostring(node.y) .. "|" .. lock
                    rows[key] = rows[key] or {}
                    table.insert(rows[key], button)
                end
            else
                button.mark:SetText("")
            end
            local dim = words ~= "" and not node.name:lower():find(words, 1, true)
            button:SetAlpha(dim and 0.2 or (lock and 0.85) or (node.rank == 0 and not can and not want and 0.6 or 1))
        end
    end
    for _, row in pairs(rows) do
        table.sort(row, function(a, b) return (tonumber(a.node.x) or 0) < (tonumber(b.node.x) or 0) end)
        for index = 2, #row do row[index].mark:SetText("") end
    end
end

function H.Refresh()
    local frame = H.Frame()
    if not (frame and frame:IsShown()) then return end
    local many = ns.GroupCount() > 1
    if H.group > 1 and not many then H.group = ns.ActiveGroup() end
    tree = ns.ReadTree(ns.ConfigOf(H.group))
    for group, button in ipairs(H.groupButtons) do
        button:SetShown(many)
        local on = group == H.group
        button.fill:SetColorTexture(on and 0.42 or 0.14, on and 0.30 or 0.11, on and 0.14 or 0.08, 1)
        button:SetLabel((group == 1 and "First set" or "Second set") .. (group == ns.ActiveGroup() and " (in use)" or ""))
    end
    local using = many and not H.Active()
    H.useButton:SetShown(using)
    H.findLabel:ClearAllPoints()
    H.findLabel:SetPoint("LEFT", using and H.useButton or (many and H.groupButtons[2]) or H.title, "RIGHT", 20, 0)
    if not tree then
        for _, list in ipairs({ panels, nodeButtons, lines }) do for _, piece in ipairs(list) do piece:Hide() end end
        H.RefreshPlan(nil)
        H.Say("The game hasn't given these talents.", true)
        return
    end
    -- What was there before anything was placed.
    if not tree.staged and H.Active() and not learning then Forget() end
    if not tree.staged or not base then
        base = {}
        for id, node in pairs(tree.byID) do base[id] = node.rank end
    end
    local build = ns.ChosenBuild(H.group)
    local talents = ns.ReadTalents(tree.configID)
    local advice = build and ns.Advise(build, talents, #build.points)
    ReadWanted(build, talents, advice)
    ns.Try("draw", Draw)
    ns.Try("paint", Paint)
    ns.Try("plan", H.RefreshPlan, tree, advice, build, talents)
end

-- Where the controller starts: the next point's talent, else the first.
local function ButtonFor(test)
    for _, button in ipairs(nodeButtons) do
        if button:IsShown() and button.node and test(button.node) then return button end
    end
end
function H.FirstTarget()
    if H.help and H.helpPage then return H.helpPage.done end
    return H.picking and H.FirstBuild() or ButtonFor(function(node) return nextKey and ns.Plain(node.name) == nextKey end)
        or ButtonFor(function() return true end)
end
function H.Sections()
    local stops = {}
    for _, one in ipairs(tree and tree.trees or {}) do
        local first = ButtonFor(function(node) return node.tree == one and node.can end) or ButtonFor(function(node) return node.tree == one end)
        if first then stops[#stops + 1] = first end
    end
    local plan = H.PlanTarget()
    if plan then stops[#stops + 1] = plan end
    return stops
end

----------------------------------------------------------------------------
-- Placing points, putting them back, learning
----------------------------------------------------------------------------

-- Whether points can be moved about now; says why not.
local function Ready()
    if not tree then return false end
    if learning then H.Say("Still learning the last ones.", true); return false end
    if not H.Active() then H.Say("This set isn't in use. Press Use this set first.", true); return false end
    local ok, why = ns.CanChange()
    if not ok then H.Say(why, true) end
    return ok
end

local function Keep(node)
    placed[#placed + 1] = node.id
    local sound = SOUNDKIT and SOUNDKIT.UI_CLASS_TALENT_NODE_SPEND
    if sound and PlaySound then pcall(PlaySound, sound) end
end

function H.PressNode(node)
    if not node or not Ready() then return end
    node = tree.byID[node.id] or node
    local why = ns.WhyNot(tree, node)
    if why then H.Say(node.name .. ": " .. why, true); return end
    if not ns.TakePoint(tree.configID, node.id) then H.Say("The game didn't take that point.", true); return end
    Keep(node)
    H.Refresh()
    H.Say(("%s placed (%d of %d). Press Learn to make it yours."):format(node.name, math.min(node.max, node.rank + 1), node.max))
end

-- Right-click: a placed point goes back. Learned ones need a trainer.
function H.PutBackNode(node)
    if not node or not Ready() then return end
    local at
    for index = #placed, 1, -1 do if placed[index] == node.id then at = index; break end end
    if not at then
        H.Say(node.rank > 0 and "Already learned. A class trainer can reset your talents." or "No point here to put back.", true)
        return
    end
    if not ns.GiveBack(tree.configID, node.id) then H.Say("Another talent you placed needs that one. Put that back first.", true); return end
    table.remove(placed, at)
    H.Refresh()
    H.Say(node.name .. ": one point put back.")
end

function H.UndoAll()
    if not Ready() then return end
    local ok = ns.PutBackAll(tree.configID)
    if ok then Forget() end
    H.Refresh()
    H.Say(ok and "Every placed point is back." or "The game didn't put them back.", not ok)
end

function H.UndoLast()
    if not Ready() then return end
    local id = placed[#placed]
    if not id or not ns.GiveBack(tree.configID, id) then H.UndoAll(); return end
    local node = tree.byID[id]
    placed[#placed] = nil
    H.Refresh()
    H.Say((node and node.name or "Last point") .. ": one point put back.")
end

-- The build's next point, or all there are to spend, in its order.
function H.TakeNext(all)
    if not Ready() then return end
    local build = ns.ChosenBuild(H.group)
    if not build then return end
    local count, why, last = 0, nil, nil
    for _ = 1, all and 60 or 1 do
        local step = tree.unspent > 0 and ns.Advise(build, ns.ReadTalents(tree.configID), 0).next
        if not step then break end
        local node = step.game and step.game.nodeID and tree.byID[step.game.nodeID]
        why = not node and (step.talent .. " isn't in your trees.") or ns.WhyNot(tree, node)
        if why then why = node and (node.name .. ": " .. why) or why; break end
        if not ns.TakePoint(tree.configID, node.id) then why = "The game didn't take " .. node.name .. "."; break end
        Keep(node)
        count, last = count + 1, node
        tree = ns.ReadTree(tree.configID) or tree
    end
    H.Refresh()
    if why then
        H.Say((count > 0 and (ns.Plural(count, "point") .. " placed, then stopped. ") or "") .. why, true)
    elseif count == 1 then
        H.Say(last.name .. " placed. Press Learn to make it yours.")
    elseif count > 1 then
        H.Say(ns.Plural(count, "point") .. " placed, in your build's order. Press Learn to make them yours.")
    else
        H.Say("Nothing to place.", true)
    end
end

function H.Learn()
    if not Ready() then return end
    if not tree.staged then H.Say("No points placed yet.", true); return end
    learning = { words = #placed > 0 and ns.Plural(#placed, "point") or "your points" }
    local mine = learning
    if not ns.LearnAll() then
        learning = nil
        H.Say("The game didn't start learning them. Try again in a moment.", true)
        return
    end
    if learning ~= mine then return end     -- answered at once
    H.Say("Learning...")
    H.Refresh()
    -- The game doesn't always answer (moving stops it).
    if C_Timer and C_Timer.After then
        C_Timer.After(10, function()
            if learning ~= mine then return end
            learning = nil
            H.Learned(not ns.HasStaged(), mine.words)
            H.Refresh()
        end)
    end
end

-- The game's answer to Learn. Placing a point isn't one.
function H.Answered(good)
    if not learning or (good and ns.HasStaged()) then return end
    local words = learning.words
    learning = nil
    if good then Forget() end
    H.Learned(good, words)
end
function H.Learned(good, words)
    H.Say(good and ("Learned %s."):format(words) or "Not learned. Your points are still placed: stand still, then press Learn again.", not good)
end

-- Closed with points placed but not learned: they go back, and it says so.
function H.PutBackUnlearned()
    if learning or #placed == 0 then return end
    local count = #placed
    Forget()
    if ns.HasStaged() and ns.PutBackAll(ns.ActiveConfig()) then
        ns.Print(ns.Plural(count, "point") .. " placed but not learned: put back.")
    end
end

----------------------------------------------------------------------------
-- The two sets of talents
----------------------------------------------------------------------------

function H.ShowGroup(group)
    if learning or group == H.group then return end
    if #placed > 0 then H.Say("Learn or undo the points you placed first.", true); return end
    H.group, base = group, nil
    H.picking = ns.ChosenBuild(group) == nil
    H.Say(H.Active() and "" or "Only looking: this set isn't in use.")
    H.Refresh()
    H.PadRefresh(H.FirstTarget())
end
function H.UseSet()
    local ok, why = ns.CanChange()
    if not ok then H.Say(why, true); return end
    H.Say("Changing to this set. Stand still...")
    ns.UseGroup(H.group)
end
function H.NewGroup()
    base, learning = nil, nil
    Forget()
    local frame = H.Frame()
    if frame and frame:IsShown() and H.group ~= ns.ActiveGroup() then
        H.group = ns.ActiveGroup()
        H.picking = ns.ChosenBuild(H.group) == nil
    end
    -- The game tells it at login too.
    if frame and frame:IsShown() then H.Say("This set is in use now.") end
end
