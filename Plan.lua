local addonName, ns = ...

-- The advice: given a build (Builds.lua) and this character's talents
-- (Talents.lua), which point comes next, why, and what follows.
--
-- A build is 51 steps, one per level from 10 to 60, each naming a talent.
-- Step N is done when the character has at least as many ranks in that
-- talent as the build has given it by step N. The first step not done is
-- the next point, wherever the character spent before: points spent off
-- the build are pointed out, never undone.

local function Distance(a, b)
    if math.abs(#a - #b) > 2 then return 99 end
    local previous = {}
    for j = 0, #b do previous[j] = j end
    for i = 1, #a do
        local current = { [0] = i }
        for j = 1, #b do
            local cost = a:sub(i, i) == b:sub(j, j) and 0 or 1
            current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
        end
        previous = current
    end
    return previous[#b]
end

-- The game's talent for a name the build uses: the same name (ignoring
-- capitals and punctuation), else the only one a letter or two off.
function ns.FindTalent(talents, name)
    local plain = ns.Plain(name)
    local found = talents.byName[plain]
    if found then return found end
    if #plain < 6 then return nil end
    local best, count
    for key, entry in pairs(talents.byName) do
        if Distance(plain, key) <= 2 then best, count = entry, (count or 0) + 1 end
    end
    if count == 1 then return best end
end

-- Builds for a class, from Builds.lua.
-- With the builds of your own (Mine.lua) after them.
function ns.BuildsFor(class)
    local builds = ns.BUILDS and ns.BUILDS[class] or {}
    local mine = ns.MyBuilds and ns.MyBuilds(class) or {}
    if #mine == 0 then return builds end
    local all = {}
    for _, build in ipairs(builds) do all[#all + 1] = build end
    for _, build in ipairs(mine) do all[#all + 1] = build end
    return all
end

-- Each tree has two builds: Wowhead's guide ("wowhead", shown first) and the
-- players' pick from Talents Forever and Method ("players"). The picker shows
-- one set at a time; a button swaps to the other (saved for all characters).
-- With builds of your own (copied from a player you inspected), a third
-- set: "mine". The button goes round them in turn.
local function Kinds()
    local kinds = { "wowhead", "players" }
    if ns.MyBuilds and #ns.MyBuilds(ns.Class()) > 0 then kinds[3] = "mine" end
    return kinds
end
function ns.PickKind()
    local want = ns.db and ns.db.pickKind
    for _, kind in ipairs(Kinds()) do if kind == want then return kind end end
    return "wowhead"
end
function ns.NextPickKind()
    local kinds, now = Kinds(), ns.PickKind()
    for index, kind in ipairs(kinds) do
        if kind == now then return kinds[index % #kinds + 1] end
    end
    return "wowhead"
end
function ns.SwapPickKind()
    if ns.db then ns.db.pickKind = ns.NextPickKind() end
end
function ns.KindName(kind)
    return kind == "players" and "players' picks" or kind == "mine" and "your builds" or "Wowhead's guides"
end
function ns.PickList(class)
    local kind, list = ns.PickKind(), {}
    for _, build in ipairs(ns.BuildsFor(class)) do
        if (build.kind or "players") == kind then list[#list + 1] = build end
    end
    if #list == 0 then return ns.BuildsFor(class) end
    return list
end

-- What this character is set up for, from what's worn: "shield",
-- "two-hand", "dual" (two weapons) or nil.
function ns.WeaponStyle()
    if not (GetInventoryItemID and C_Item and C_Item.GetItemInfoInstant) then return nil end
    local function Info(slot)
        local id = GetInventoryItemID("player", slot)
        if not id then return nil end
        local ok, _, _, _, equipLoc, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, id)
        if ok then return equipLoc, classID, subclassID end
    end
    local mainLoc = Info(16)
    local offLoc, offClass, offSub = Info(17)
    if offClass == 4 and offSub == 6 then return "shield" end
    if mainLoc == "INVTYPE_2HWEAPON" then return "two-hand" end
    if offClass == 2 then return "dual" end
    return nil
end

local STYLE_WORDS = { shield = { "shield" }, ["two-hand"] = { "two-hand", "2h" }, dual = { "dual" } }

-- Which of `builds` suits this character best, and why (plain words), or
-- nil. In order: the tree your points are already in; the weapon you use
-- (a shield, a two-hander, two weapons) when the build names one; then the
-- tree most players level with.
function ns.Recommend(builds, talents, style)
    local candidates = {}
    for _, build in ipairs(builds) do if build.kind ~= "mine" then candidates[#candidates + 1] = build end end
    if #candidates < 2 then return nil end
    -- Points already spent, by tree.
    local byTree, spent = {}, 0
    for _, entry in ipairs(talents and talents.list or {}) do
        if (entry.rank or 0) > 0 and entry.tree then
            byTree[entry.tree] = (byTree[entry.tree] or 0) + entry.rank
            spent = spent + entry.rank
        end
    end
    local topTree, topPoints = nil, 0
    for tree, points in pairs(byTree) do if points > topPoints then topTree, topPoints = tree, points end end
    local function Words(build) return ((build.name or "") .. " " .. (build.summary or "")):lower() end
    local function Styled(build)
        for _, word in ipairs(STYLE_WORDS[style] or {}) do if Words(build):find(word, 1, true) then return true end end
        return false
    end
    local function Share(build)
        local share = ns.Popularity(build)
        if share then return share end
        -- Wowhead's builds have no share: the players' build of the same tree.
        for _, other in ipairs(ns.BuildsFor(ns.Class())) do
            if other.spec == build.spec and ns.Popularity(other) then return ns.Popularity(other) end
        end
        return 0
    end
    if topTree then
        local inTree = {}
        for _, build in ipairs(candidates) do if build.spec == topTree then inTree[#inTree + 1] = build end end
        if #inTree > 0 then
            local best = inTree[1]
            for _, build in ipairs(inTree) do if style and Styled(build) and not Styled(best) then best = build end end
            return best, ("your %d point%s %s in %s"):format(topPoints, topPoints == 1 and "" or "s", topPoints == 1 and "is" or "are", topTree)
        end
    end
    if style then
        for _, build in ipairs(candidates) do
            if Styled(build) then
                local worn = style == "shield" and "a shield" or style == "two-hand" and "a two-handed weapon" or "two weapons"
                return build, "you're using " .. worn
            end
        end
    end
    local best, bestShare = nil, 0
    for _, build in ipairs(candidates) do
        local share = Share(build)
        if share > bestShare then best, bestShare = build, share end
    end
    local className = UnitClass and UnitClass("player")
    if best then return best, ("the tree most %s levelers pick (%d%%)"):format(type(className) == "string" and className or "", math.floor(bestShare + 0.5)) end
end

function ns.FindBuild(class, id)
    for _, build in ipairs(ns.BuildsFor(class)) do
        if build.id == id then return build end
    end
end

-- {
--   next = { step, level, talent, tree, rank, max, why, game } or nil when the build is done,
--   upcoming = { the steps after next, up to `ahead` },
--   onPlan = steps done, total = #build.points,
--   extra = { { name, ranks } } spent beyond the build,
--   missing = { build talent names the game's trees don't have },
--   unspent = points to spend now (nil when unknown),
-- }
function ns.Advise(build, talents, ahead)
    ahead = ahead or 4
    local advice = { upcoming = {}, todo = {}, onPlan = 0, total = #build.points, extra = {}, missing = {}, unspent = talents.unspent }
    local canSpend = math.max(1, tonumber(talents.unspent) or 0)
    local given, planned, missingSeen = {}, {}, {}
    for index, point in ipairs(build.points) do
        local game = ns.FindTalent(talents, point.talent)
        local key = game and ns.Plain(game.name) or ns.Plain(point.talent)
        given[key] = (given[key] or 0) + 1
        planned[key] = given[key]
        if not game and not missingSeen[key] and talents.source then
            missingSeen[key] = true
            advice.missing[#advice.missing + 1] = point.talent
        end
        local have = game and game.rank or 0
        if have >= given[key] then
            advice.onPlan = advice.onPlan + 1
        else
            local step = {
                step = index, level = point.level or (index + 9), talent = game and game.name or point.talent,
                tree = point.tree or (game and game.tree), rank = given[key], max = game and game.max or point.max,
                why = point.why, game = game, icon = game and game.icon,
            }
            if not advice.next then
                advice.next = step
            elseif #advice.upcoming < ahead then
                advice.upcoming[#advice.upcoming + 1] = step
            end
            -- Every point there is to spend now, in the build's order.
            if #advice.todo < canSpend then advice.todo[#advice.todo + 1] = step end
        end
    end
    for _, entry in ipairs(talents.list) do
        local key = ns.Plain(entry.name)
        local over = (entry.rank or 0) - (planned[key] or 0)
        if over > 0 then advice.extra[#advice.extra + 1] = { name = entry.name, ranks = over } end
    end
    return advice
end

-- The points to spend now, a talent's ranks in a row made one line:
-- { talent, tree, from, to, max, points }.
function ns.Grouped(steps)
    local groups = {}
    for _, step in ipairs(steps) do
        local last = groups[#groups]
        if last and last.talent == step.talent and step.rank == last.to + 1 then
            last.to, last.points = step.rank, last.points + 1
        else
            groups[#groups + 1] = { talent = step.talent, tree = step.tree, from = step.rank, to = step.rank, max = step.max, points = 1, icon = step.icon }
        end
    end
    return groups
end

-- Every point still to come, one row per talent in a row: when you get it
-- (from your own level, so points outside the build push it back), and which
-- ranks. { lead, when, talent, tree, icon, why, rank }
local LAST = 60
function ns.Path(advice, unspent, level)
    unspent, level = tonumber(unspent) or 0, math.max(9, tonumber(level) or 9)
    local groups, last = {}, nil
    for index, step in ipairs({ advice.next, unpack(advice.upcoming) }) do
        local now = index <= unspent
        local at = not now and level + index - unspent or nil
        local late = at and at > LAST or false
        if last and last.talent == step.talent and step.rank == last.to + 1 and last.now == now and last.late == late then
            last.to, last.untilLevel = step.rank, at
        else
            last = { talent = step.talent, tree = step.tree, icon = step.icon, why = step.why, max = step.max,
                from = step.rank, to = step.rank, now = now, late = late, level = at, untilLevel = at }
            groups[#groups + 1] = last
        end
    end
    for _, group in ipairs(groups) do
        local span = group.level and (group.level == group.untilLevel and tostring(group.level) or group.level .. "-" .. group.untilLevel)
        group.lead = group.now and "Now" or (group.late and "Past 60" or "Lv " .. span)
        group.when = group.now and "You can take this now." or (group.late and "Won't fit by level 60: points went outside the build."
            or (group.level == group.untilLevel and "At level " or "At levels ") .. span:gsub("-", " to ") .. ".")
        group.rank = (group.from == group.to and group.to or (group.from .. "-" .. group.to)) .. "/" .. tostring(group.max or "?")
    end
    return groups
end

-- Points per tree: what's spent now, and what the build puts there in all.
-- { { tree, have, plan } } in the build's tree order.
function ns.TreeSplit(build, talents)
    local order, have, plan = {}, {}, {}
    for _, tree in ipairs(talents.trees or {}) do order[#order + 1] = tree end
    for _, point in ipairs(build.points) do
        local tree = point.tree or "?"
        plan[tree] = (plan[tree] or 0) + 1
        local known = false
        for _, t in ipairs(order) do if t == tree then known = true end end
        if not known then order[#order + 1] = tree end
    end
    for _, entry in ipairs(talents.list) do
        if entry.tree then have[entry.tree] = (have[entry.tree] or 0) + (entry.rank or 0) end
    end
    local split = {}
    for _, tree in ipairs(order) do split[#split + 1] = { tree = tree, have = have[tree] or 0, plan = plan[tree] or 0 } end
    return split
end

-- An inline icon for a line of text ("|T...|t "), or "".
function ns.IconText(icon, size)
    if not icon then return "" end
    return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t "):format(tostring(icon), size or 14, size or 14)
end

-- The build this character follows, if any (saved per character).
-- group: which of the two talent sets (dual spec), else the one in use.
local function Key(group)
    return (group or ns.ActiveGroup()) == 2 and "build2" or "build"
end
function ns.BuildID(group)
    return ns.char and ns.char[Key(group)]
end
function ns.SetBuildID(id, group)
    ns.char[Key(group)] = id
    ns.BackUp()
end

-- A copy of each character's build choice in the account's saved data, so
-- an empty or lost character file (saved data in OneDrive, a game version
-- that skipped loading it) doesn't lose it. Keyed by the character's GUID:
-- a name and realm can belong to a new character after the old one is
-- deleted, and must not get its build. Name and realm only when the game
-- has no GUID yet.
local function NameKey()
    local name = UnitName and UnitName("player")
    local realm = GetRealmName and GetRealmName()
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    return name .. "-" .. tostring(realm or "")
end
local function CharKey()
    local guid = UnitGUID and UnitGUID("player")
    if type(guid) == "string" and guid ~= "" then return guid end
    return NameKey()
end
-- Copies from before 1.7.1 sit under name and realm. Moved once to the
-- GUID, and only when made by this class: another class's build is never
-- taken (left for the character it belongs to).
local function MoveOldCopy(key)
    local old = NameKey()
    if not old or old == key or type(ns.db.backup) ~= "table" then return end
    local copy = ns.db.backup[old]
    if type(copy) ~= "table" or copy.class ~= ns.Class() then return end
    if ns.db.backup[key] == nil then ns.db.backup[key] = copy end
    ns.db.backup[old] = nil
end
function ns.BackUp()
    local key = ns.db and ns.char and CharKey()
    if not key then return end
    ns.db.backup = type(ns.db.backup) == "table" and ns.db.backup or {}
    ns.db.backup[key] = { class = ns.Class(), build = ns.char.build, build2 = ns.char.build2 }
end
-- At login. True when the character's choice came back from the copy.
function ns.Restore()
    local key = ns.db and ns.char and CharKey()
    if not key then return false end
    MoveOldCopy(key)
    local copy = type(ns.db.backup) == "table" and ns.db.backup[key]
    local restored = false
    -- Only a character file that has never been seen by this version is
    -- filled from the copy: a build put down on purpose stays put down.
    if not ns.char.seen and type(copy) == "table" and copy.class == ns.Class() then
        for _, field in ipairs({ "build", "build2" }) do
            if ns.char[field] == nil and copy[field] and ns.FindBuild(ns.Class(), copy[field]) then
                ns.char[field], restored = copy[field], true
            end
        end
    end
    ns.char.seen = true
    ns.BackUp()
    return restored
end
function ns.ChosenBuild(group)
    local id = ns.BuildID(group)
    return id and ns.FindBuild(ns.Class(), id) or nil
end

function ns.Class()
    local _, class = UnitClass("player")
    return class
end

-- The advice for this character now, or nil without a build.
function ns.Now()
    local build = ns.ChosenBuild()
    if not build then return nil end
    local talents = ns.ReadTalents()
    return ns.Advise(build, talents), build, talents
end

-- One line for chat: the next point and why.
function ns.NextLine(advice)
    local nextStep = advice and advice.next
    if not nextStep then return "your build is complete." end
    return ("%s (rank %d%s%s). %s"):format(
        nextStep.talent, nextStep.rank, nextStep.max and (" of " .. nextStep.max) or "",
        nextStep.tree and (", " .. nextStep.tree) or "", nextStep.why or "")
end

-- For the Toolkit's "What should I do next?" page: the next talent of the
-- build you follow, { text, points }; nil without a build or a point to spend.
function TalentMate_NextStep()
    local ok, advice = pcall(ns.Now)
    local step = ok and type(advice) == "table" and advice.next
    if not step or (tonumber(advice.unspent) or 0) <= 0 then return nil end
    return { text = ("%s, rank %d"):format(tostring(step.talent), tonumber(step.rank) or 1), points = tonumber(advice.unspent) }
end
