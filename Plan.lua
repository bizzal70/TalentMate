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
function ns.BuildsFor(class)
    return ns.BUILDS and ns.BUILDS[class] or {}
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
    local advice = { upcoming = {}, onPlan = 0, total = #build.points, extra = {}, missing = {}, unspent = talents.unspent }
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
                why = point.why, game = game,
            }
            if not advice.next then
                advice.next = step
            elseif #advice.upcoming < ahead then
                advice.upcoming[#advice.upcoming + 1] = step
            end
        end
    end
    for _, entry in ipairs(talents.list) do
        local key = ns.Plain(entry.name)
        local over = (entry.rank or 0) - (planned[key] or 0)
        if over > 0 then advice.extra[#advice.extra + 1] = { name = entry.name, ranks = over } end
    end
    return advice
end

-- The build this character follows, if any (saved per character).
function ns.ChosenBuild()
    if not (ns.char and ns.char.build) then return nil end
    return ns.FindBuild(ns.Class(), ns.char.build)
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
