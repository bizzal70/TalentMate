local addonName, ns = ...

-- Your builds: talents copied from another player you inspect, kept as a
-- build of your own (account-wide, per class, up to three). They show in the
-- builds list under "Your builds", beside Wowhead's guides and the players'
-- picks, and are followed like any other build.
--
-- The game shows only where the points ended up, not the order they were
-- taken in, so TalentMate works one out: in the order its other builds for
-- that tree take the same talents, and always one the game would allow
-- (points in the tree first, every rank of the talent above an arrow first).

local MAX = 3

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Saved(class)
    if not ns.db then return {} end
    ns.db.mine = type(ns.db.mine) == "table" and ns.db.mine or {}
    ns.db.mine[class] = type(ns.db.mine[class]) == "table" and ns.db.mine[class] or {}
    return ns.db.mine[class]
end

function ns.MyBuilds(class)
    return ns.db and type(ns.db.mine) == "table" and type(ns.db.mine[class]) == "table" and ns.db.mine[class] or {}
end

-- Each talent's row in its tree, from the game's positions: rows are evenly
-- spaced, so an empty row still counts.
local function Rows(tree)
    local ys, step, top = {}, nil, nil
    for _, node in pairs(tree.byID) do ys[#ys + 1] = node.y end
    table.sort(ys)
    for i = 2, #ys do
        local gap = ys[i] - ys[i - 1]
        if gap > 0 and (not step or gap < step) then step = gap end
    end
    top = ys[1] or 0
    local rows = {}
    for id, node in pairs(tree.byID) do
        rows[id] = step and math.floor((node.y - top) / step + 0.5) or 0
    end
    return rows
end
ns.TreeRows = Rows

-- The reasons TalentMate already has for a talent, by rank.
local function Reasons(class)
    local whys = {}
    for _, build in ipairs(ns.BUILDS and ns.BUILDS[class] or {}) do
        local seen = {}
        for _, point in ipairs(build.points) do
            local key = ns.Plain(point.talent)
            seen[key] = (seen[key] or 0) + 1
            whys[key] = whys[key] or {}
            if not whys[key][seen[key]] and point.why and point.why ~= "" then whys[key][seen[key]] = point.why end
        end
    end
    return whys
end

-- Where a talent's rank comes in the class's other builds for that tree.
local function Preference(class, spec)
    local at = {}
    for _, build in ipairs(ns.BUILDS and ns.BUILDS[class] or {}) do
        if build.spec == spec then
            local seen = {}
            for index, point in ipairs(build.points) do
                local key = ns.Plain(point.talent)
                seen[key] = (seen[key] or 0) + 1
                local slot = key .. "#" .. seen[key]
                at[slot] = math.min(at[slot] or 999, index)
            end
        end
    end
    return at
end

-- A point order the game allows, for the ranks in `tree` (as read). Returns
-- the steps { node, rank } and whether every point found a place in order.
function ns.OrderPoints(tree, class, spec)
    local rows, prefer = Rows(tree), Preference(class, spec)
    local want, done, spent, steps = {}, {}, {}, {}
    local total = 0
    for id, node in pairs(tree.byID) do
        if node.rank > 0 then want[id], done[id], total = node.rank, 0, total + node.rank end
    end
    local function Allowed(id)
        local node = tree.byID[id]
        if (spent[node.tree] or 0) < rows[id] * 5 then return false end
        for _, before in ipairs(tree.from[id] or {}) do
            local prior = tree.byID[before]
            if (done[before] or 0) < prior.max then return false end
        end
        return true
    end
    local function Score(id)
        local node = tree.byID[id]
        local slot = ns.Plain(node.name) .. "#" .. (done[id] + 1)
        return prefer[slot] or (1000 + rows[id] * 20 + (done[id] + 1)), id
    end
    local clean = true
    while #steps < total do
        local best, bestScore, bestID
        for id in pairs(want) do
            if done[id] < want[id] and Allowed(id) then
                local score, tie = Score(id)
                if not best or score < bestScore or (score == bestScore and tie < bestID) then
                    best, bestScore, bestID = id, score, tie
                end
            end
        end
        if not best then
            -- Shouldn't happen for talents someone really has; the rest go
            -- in by row so nothing is lost.
            clean = false
            for id in pairs(want) do
                if done[id] < want[id] and (not best or rows[id] < rows[best] or (rows[id] == rows[best] and id < best)) then best = id end
            end
        end
        done[best] = done[best] + 1
        local node = tree.byID[best]
        spent[node.tree] = (spent[node.tree] or 0) + 1
        steps[#steps + 1] = { node = node, rank = done[best] }
    end
    return steps, clean
end

-- A new id, never one already kept (two copies in the same second).
local function NewID(class)
    local base, n = ("mine-%s-%d"):format(class, time and time() or 0), 1
    local id = base
    while ns.FindBuild(class, id) do n = n + 1; id = base .. "-" .. n end
    return id
end

-- A build from a talent tree as read (yours or another player's).
function ns.BuildFromTree(tree, class, who)
    local main, most = nil, -1
    for _, one in ipairs(tree.trees) do
        if one.spent > most then main, most = one, one.spent end
    end
    if not main or most <= 0 then return nil, "No talents to copy." end
    local steps, clean = ns.OrderPoints(tree, class, main.name)
    local whys, points, split = Reasons(class), {}, {}
    local function WhyFor(name, rank)
        local reasons = whys[ns.Plain(name)]
        return reasons and (reasons[rank] or reasons[1]) or ("Part of " .. who .. "'s talents.")
    end
    for _, step in ipairs(steps) do
        points[#points + 1] = {
            level = #points + 10, talent = step.node.name, tree = step.node.tree.name, max = step.node.max,
            why = WhyFor(step.node.name, step.rank),
        }
    end
    for _, one in ipairs(tree.trees) do split[#split + 1] = tostring(one.spent) end
    local today = date and date("%Y-%m-%d") or ""
    return {
        id = NewID(class),
        name = who .. "'s " .. main.name,
        spec = main.name,
        kind = "mine",
        summary = ("Copied from %s's talents: %s. The order is TalentMate's, the same as its other %s builds where they agree."):format(
            who, table.concat(split, "/"), main.name),
        popularity = "",
        order = clean and "rebuilt" or "rough",
        notes = clean and "" or "Some points couldn't be put in an order the game allows; they come last.",
        checked = today,
        sources = { { name = "Copied from " .. who, url = "" } },
        points = points,
    }, nil, WhyFor, table.concat(split, "/")
end

---------------------------------------------------------------------------
-- Importing a Wowhead WoW Forever talent calculator link
---------------------------------------------------------------------------
-- .../forever/talent-calc/<class>/<version><ranks>_t<n>/<order>
--   ranks: a digit per talent, the trees apart by "-", trailing 0s left out.
--   order: a digit 0-2 picks a tree; a lowercase letter is one rank of that
--   tree's talent number N, an uppercase letter every rank of it. The letters
--   leave out i, l and o. Talent number N counts the tree by row, then column.
-- Both number the talents the same way as your own talent tree, so the
-- game's tree is the layout: no Wowhead data is kept in TalentMate.

local LETTERS = "abcdefghjkmnpqrstuvwxyz"

-- Your class's talents, per tree in the game's order, by row then column.
local function Layout(tree)
    local layout = {}
    for index, one in ipairs(tree.trees) do
        local nodes = {}
        for _, node in ipairs(one.nodes) do nodes[#nodes + 1] = node end
        table.sort(nodes, function(a, b)
            if a.y ~= b.y then return a.y < b.y end
            if a.x ~= b.x then return a.x < b.x end
            return a.id < b.id
        end)
        layout[index] = nodes
    end
    return layout
end

-- The link's parts, or nil and why not.
function ns.ParseLink(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local class, rest = text:match("forever/talent%-calc/(%a+)/([^%s?#]*)")
    if not class then
        if text:find("talent%-calc/") then return nil, "Only links from Wowhead's WoW Forever talent calculator, not other versions of the game." end
        return nil, "That isn't a Wowhead WoW Forever talent calculator link."
    end
    local version, ranks, after = rest:match("^(%a*)([%d%-]*)(.*)$")
    local order = after and after:match("^_t%d+/(%w+)") or after and after:match("^/(%w+)")
    return { class = class:upper(), version = version, ranks = ranks or "", order = order }
end

-- The points a link gives, in its order (or nil order), against your tree.
-- Returns list of nodes (one per rank, in order) or a rank count per node id.
local function Decode(link, tree)
    local layout = Layout(tree)
    if link.order and link.order ~= "" then
        local steps, which, taken = {}, nil, {}
        for ch in link.order:gmatch(".") do
            if ch:match("%d") then
                which = layout[tonumber(ch) + 1]
                if not which then return nil, "The link names a talent tree your class doesn't have." end
            else
                local n = LETTERS:find(ch:lower(), 1, true)
                local node = which and n and which[n]
                if not node then return nil, "The link names a talent your tree doesn't have (it may be for an older talent tree)." end
                local count = ch:match("%u") and (node.max - (taken[node.id] or 0)) or 1
                for _ = 1, count do
                    taken[node.id] = (taken[node.id] or 0) + 1
                    if taken[node.id] > node.max then return nil, node.name .. " has more ranks in the link than in the game." end
                    steps[#steps + 1] = node
                end
            end
        end
        return steps
    end
    local counts, index = {}, 1
    for block in (link.ranks .. "-"):gmatch("([^%-]*)%-") do
        local nodes = layout[index]
        if not nodes then break end
        local n = 0
        for digit in block:gmatch("%d") do
            n = n + 1
            local node = nodes[n]
            local ranks = tonumber(digit)
            if ranks > 0 then
                if not node then return nil, "The link names a talent your tree doesn't have (it may be for an older talent tree)." end
                if ranks > node.max then return nil, node.name .. " has more ranks in the link than in the game." end
                counts[node.id] = ranks
            end
        end
        index = index + 1
    end
    return nil, nil, counts
end

-- A copy of your tree with these ranks in it, for working out an order.
local function WithRanks(tree, counts)
    local copy = { trees = {}, byID = {}, from = tree.from, treeID = tree.treeID }
    for _, one in ipairs(tree.trees) do
        local new = { name = one.name, icon = one.icon, group = one.group, nodes = {}, spent = 0 }
        copy.trees[#copy.trees + 1] = new
        for _, node in ipairs(one.nodes) do
            local n = {}
            for k, v in pairs(node) do n[k] = v end
            n.tree, n.rank = new, counts[node.id] or 0
            new.nodes[#new.nodes + 1] = n
            new.spent = new.spent + n.rank
            copy.byID[n.id] = n
        end
    end
    return copy
end

-- Whether the game would take these points in this order.
local function Legal(tree, steps)
    local rows, spent, done = ns.TreeRows(tree), {}, {}
    for _, node in ipairs(steps) do
        if (spent[node.tree.name] or 0) < rows[node.id] * 5 then return false end
        for _, before in ipairs(tree.from[node.id] or {}) do
            if (done[before] or 0) < tree.byID[before].max then return false end
        end
        done[node.id] = (done[node.id] or 0) + 1
        spent[node.tree.name] = (spent[node.tree.name] or 0) + 1
    end
    return true
end

-- Imports a link as a build of your own. Says what happened in chat.
function ns.ImportLink(text)
    local link, why = ns.ParseLink(text)
    if not link then ns.Print(why); return nil end
    local class = ns.Class()
    if link.class ~= class then ns.Print("That link is for another class. Only your own class's builds can be followed."); return nil end
    local tree = ns.ReadTree(ns.ActiveConfig())
    if not tree then ns.Print("The game didn't give TalentMate your talent tree yet. Try again in a moment."); return nil end
    local steps, problem, counts = Decode(link, tree)
    if problem then ns.Print(problem); return nil end
    if steps then
        counts = {}
        for _, node in ipairs(steps) do counts[node.id] = (counts[node.id] or 0) + 1 end
    end
    local copy = WithRanks(tree, counts)
    local build, none, whys, split = ns.BuildFromTree(copy, class, "a Wowhead link")
    if not build then ns.Print(none == "No talents to copy." and "That link has no talents in it." or none); return nil end
    if steps and Legal(tree, steps) then
        -- The link's own order, as Wowhead shows it.
        build.points = {}
        local seen = {}
        for _, node in ipairs(steps) do
            seen[node.id] = (seen[node.id] or 0) + 1
            build.points[#build.points + 1] = { level = #build.points + 10, talent = node.name, tree = node.tree.name,
                max = node.max, why = whys(node.name, seen[node.id]) }
        end
        build.order = "exact"
        build.summary = ("From a Wowhead WoW Forever talent calculator link: %s, in the link's own order."):format(split)
    else
        build.summary = ("From a Wowhead WoW Forever talent calculator link: %s. The link has no order%s, so the order is TalentMate's, the same as its other %s builds where they agree."):format(
            split, steps and " the game allows" or "", build.spec)
    end
    build.name = "Wowhead link: " .. build.spec
    build.sources = { { name = "Wowhead WoW Forever talent calculator", url = (text:gsub("^%s+", ""):gsub("%s+$", "")) } }
    local _, gone = ns.KeepMine(class, build)
    if ns.db then ns.db.pickKind = "mine" end
    ns.Print(("Imported %s (%d points%s). Pick it in TalentMate's builds list, under Your builds.%s"):format(
        build.name, #build.points, build.order == "exact" and ", in the link's order" or "",
        gone and (" Your oldest one, " .. gone.name .. ", made room.") or ""))
    if ns.Refresh then ns.Refresh() end
    return build
end

-- Keeps a build of your own; the oldest goes past three. Returns the build
-- and the one it replaced, if any.
function ns.KeepMine(class, build)
    local list = Saved(class)
    local gone
    if #list >= MAX then gone = table.remove(list, 1) end
    list[#list + 1] = build
    return build, gone
end

function ns.ForgetMine(class, index)
    local list = Saved(class)
    local build = list[index]
    if not build then return nil end
    table.remove(list, index)
    for _, key in ipairs({ "build", "build2" }) do
        if ns.char and ns.char[key] == build.id then ns.char[key] = nil end
    end
    if ns.BackUp then ns.BackUp() end
    return build
end

---------------------------------------------------------------------------
-- Copying from the player you inspect
---------------------------------------------------------------------------

-- The other player's talents as the game's talent window shows them, or
-- nil and why not.
function ns.InspectedTree()
    local game = _G.PlayerSpellsFrame
    local talents = game and game.TalentsFrame
    if not (game and game:IsShown() and talents and (game.inspectUnit or game.inspectString)) then
        return nil, "Inspect a player and open their talents first."
    end
    local configID = talents.GetConfigID and select(2, pcall(talents.GetConfigID, talents))
    if not Usable(configID) or not configID then
        configID = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
    end
    local treeID = talents.GetTalentTreeID and select(2, pcall(talents.GetTalentTreeID, talents))
    local tree = configID and ns.ReadTree(configID, Usable(treeID) and treeID or nil)
    if not tree then return nil, "The game didn't share their talents." end
    -- Your class only: a build you can't learn is no use.
    local mine = ns.ReadTree(ns.ActiveConfig())
    if mine and mine.treeID ~= tree.treeID then return nil, "Only a player of your own class can be copied." end
    local unit = game.inspectUnit
    local who = unit and UnitName and UnitName(unit)
    if not who or who == "" then who = "Another player" end
    return tree, who
end

-- Copies them as a build of your own. Says what happened in chat.
function ns.CopyInspected()
    local tree, who = ns.InspectedTree()
    if not tree then ns.Print(who); return nil end
    local class = ns.Class()
    local build, why = ns.BuildFromTree(tree, class, who)
    if not build then ns.Print(why); return nil end
    local _, gone = ns.KeepMine(class, build)
    if ns.db then ns.db.pickKind = "mine" end
    ns.Print(("Copied %s as a build of your own (%d points). Pick it in TalentMate's builds list, under Your builds.%s"):format(
        build.name, #build.points, gone and (" Your oldest one, " .. gone.name .. ", made room.") or ""))
    if ns.Refresh then ns.Refresh() end
    return build
end

-- A button on the game's talent window while it shows another player's
-- talents. Not part of the game's window: anchored beside it only.
local button
local function Button()
    if button then return button end
    button = CreateFrame("Button", addonName .. "CopyButton", UIParent, "UIPanelButtonTemplate")
    button:SetSize(180, 24)
    button:SetText("Copy to TalentMate")
    button:SetFrameStrata("HIGH")
    button:SetScript("OnClick", function() ns.Try("CopyInspected", ns.CopyInspected) end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
        GameTooltip:SetText("Copy to TalentMate")
        GameTooltip:AddLine("Keeps these talents as a build of your own, with an order the game allows.", 1, 1, 1, true)
        GameTooltip:AddLine(ns.PadHints.Fill("With a controller: press {Y}. Or type /tmate copy.", 18), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button:Hide()
    return button
end

-- Y presses it with a controller: the game's cursor stays in its own
-- talent window, so the button can't be reached with the D-pad. Y is bound
-- (an override, out of fights only) while the button shows and the player
-- inspected is of your class; the game's own binding tables are never touched.
local yOwner = CreateFrame("Frame")
local yBound, ySince = false, 1
local press = CreateFrame("Button", addonName .. "CopyGo", UIParent)
press:EnableMouse(false)
press:RegisterForClicks("AnyDown")
press:SetScript("OnClick", function()
    if not (button and button:IsShown()) then return end
    local now = GetTime and GetTime() or 0
    if press.at and now - press.at < 0.5 then return end   -- one copy per press
    press.at = now
    ns.Try("CopyInspected", ns.CopyInspected)
end)

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

local function BindY(want)
    if not (SetOverrideBindingClick and ClearOverrideBindings) or Fighting() then return end
    if want then
        local ok, action = pcall(GetBindingAction, "PAD4", true)
        if not (ok and action == "CLICK " .. addonName .. "CopyGo:LeftButton") then
            ClearOverrideBindings(yOwner)
            SetOverrideBindingClick(yOwner, true, "PAD4", addonName .. "CopyGo")
        end
        yBound = true
    elseif yBound then
        ClearOverrideBindings(yOwner)
        yBound = false
    end
end
-- A fight: Y goes back to its usual job at once.
pcall(yOwner.RegisterEvent, yOwner, "PLAYER_REGEN_DISABLED")
yOwner:SetScript("OnEvent", function()
    if ClearOverrideBindings then pcall(ClearOverrideBindings, yOwner) end
    yBound = false
end)

-- The inspected player's class is yours (true when the game doesn't say:
-- Copy then explains).
local function SameClass(game)
    local unit = game.inspectUnit
    if not (unit and UnitClass) then return true end
    local ok, _, class = pcall(UnitClass, unit)
    if not ok or type(class) ~= "string" then return true end
    return class == ns.Class()
end

local function PadUI()
    local util = InputUtil
    if not (util and util.IsGamepadUIEnabled) then return false end
    local ok, yes = pcall(util.IsGamepadUIEnabled)
    return ok and yes and true or false
end

function ns.WatchInspect(elapsed)
    local game = _G.PlayerSpellsFrame
    local show = game and game:IsShown() and game.TalentsFrame and game.TalentsFrame:IsShown()
        and (game.inspectUnit or game.inspectString) and true or false
    if not show then
        if button and button:IsShown() then button:Hide() end
        BindY(false)
        return
    end
    local b = Button()
    if not b:IsShown() then
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", game, "BOTTOMRIGHT", -4, -2)
        b:Show()
        ySince = 1
    end
    -- Twice a second: the game may take Y back for its own window.
    ySince = ySince + (elapsed or 1)
    if ySince < 0.5 then return end
    ySince = 0
    local useY = SameClass(game)
    BindY(useY)
    local label = (useY and PadUI()) and ns.PadHints.Fill("{Y} Copy to TalentMate", 20) or "Copy to TalentMate"
    if b.words ~= label then b.words = label; b:SetText(label) end
end

-- Ten times a second, by the one watcher of the game's window (Talents.lua),
-- which only runs once that window has been loaded (another player's
-- talents show in it too).
local sinceInspect = 0
ns.WatchGameWindow("WatchInspect", function(elapsed)
    if not ns.db then return end
    sinceInspect = sinceInspect + (elapsed or 0)
    if sinceInspect < 0.1 then return end
    local passed = sinceInspect
    sinceInspect = 0
    ns.WatchInspect(passed)
end)
