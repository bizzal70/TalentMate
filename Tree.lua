local _, ns = ...

-- The talent trees as the game has them now, for the window to draw and
-- spend in: every talent's place, rank, what it needs, and the calls that
-- take a point, give it back and learn. All the game's own (C_Traits).

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

-- Which of the two talent sets (dual spec) is in use, and how many there are.
function ns.ActiveGroup()
    return tonumber(C_SpecializationInfo and Try(C_SpecializationInfo.GetActiveSpecGroup)) or 1
end
function ns.GroupCount()
    return tonumber(Try(GetNumSpecGroups)) or 1
end

-- The game's id for a set of talents (the one in use when none is named).
function ns.ConfigOf(group)
    if group and group ~= ns.ActiveGroup() then
        return C_SpecializationInfo and Try(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
    end
    return ns.ActiveConfig()
end

local function NodeOf(configID, nodeID)
    local info = Try(C_Traits.GetNodeInfo, configID, nodeID)
    if type(info) ~= "table" or not info.ID or info.ID == 0 or info.isVisible == false then return nil end
    local entryID = info.activeEntry and info.activeEntry.entryID or (info.entryIDs and info.entryIDs[1])
    local entry = entryID and Try(C_Traits.GetEntryInfo, configID, entryID)
    local definition = entry and entry.definitionID and Try(C_Traits.GetDefinitionInfo, entry.definitionID)
    if not definition then return nil end
    local name = (Usable(definition.overrideName) and definition.overrideName ~= "" and definition.overrideName) or ns.SpellName(definition.spellID)
    if not name then return nil end
    return {
        id = nodeID, entryID = entryID, spellID = definition.spellID, name = name,
        icon = (Usable(definition.overrideIcon) and definition.overrideIcon) or ns.SpellIcon(definition.spellID),
        rank = tonumber(info.currentRank or info.activeRank) or 0, max = tonumber(info.maxRanks) or 1,
        x = tonumber(info.posX) or 0, y = tonumber(info.posY) or 0,
        can = info.canPurchaseRank and true or false, back = info.canRefundRank and true or false,
        open = info.isAvailable ~= false, linked = info.meetsEdgeRequirements ~= false,
        edges = info.visibleEdges or {}, groups = info.groupIDs or {}, conditions = info.conditionIDs or {},
    }
end

-- { configID, treeID, unspent, staged, trees = { { name, icon, group, nodes, spent } },
--   byID, from = { [id] = the ids it hangs from } }
-- treeID: given when the game knows it but not from the set (another
-- player's talents, when inspecting).
function ns.ReadTree(configID, treeID)
    if not (configID and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes) then return nil end
    local config = not treeID and Try(C_Traits.GetConfigInfo, configID)
    treeID = treeID or (type(config) == "table" and config.treeIDs and config.treeIDs[1])
    if not treeID then return nil end
    local tree = { configID = configID, treeID = treeID, trees = {}, byID = {}, from = {} }
    local byGroup, count = {}, 0
    for _, display in ipairs(Try(C_Traits.GetGroupDisplayInfoByTreeID, treeID) or {}) do
        local one = { name = display.displayName or "?", icon = display.icon, group = display.groupID, nodes = {}, spent = 0 }
        tree.trees[#tree.trees + 1] = one
        byGroup[display.groupID] = one
    end
    for _, nodeID in ipairs(Try(C_Traits.GetTreeNodes, treeID) or {}) do
        local node = NodeOf(configID, nodeID)
        local home
        for _, group in ipairs(node and node.groups or {}) do home = home or byGroup[group] end
        if home then
            node.tree = home
            home.nodes[#home.nodes + 1] = node
            home.spent = home.spent + node.rank
            tree.byID[nodeID] = node
            count = count + 1
        end
    end
    if count == 0 then return nil end
    for id, node in pairs(tree.byID) do
        for _, edge in ipairs(node.edges) do
            local to = edge.targetNode
            if tree.byID[to] then
                tree.from[to] = tree.from[to] or {}
                table.insert(tree.from[to], id)
            end
        end
    end
    local currency = Try(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
    currency = type(currency) == "table" and currency[1]
    tree.unspent = currency and Usable(currency.quantity) and tonumber(currency.quantity) or 0
    tree.staged = Try(C_Traits.ConfigHasStagedChanges, configID) and true or false
    return tree
end

-- Why a point can't go here now, in words. nil when it can.
function ns.WhyNot(tree, node)
    if node.rank >= node.max then return "It has every rank." end
    if node.can and tree.unspent > 0 then return nil end
    for _, condID in ipairs(node.conditions) do
        local cond = Try(C_Traits.GetConditionInfo, tree.configID, condID)
        if type(cond) == "table" and cond.isMet == false then
            local needs = Usable(cond.spentAmountRequired) and tonumber(cond.spentAmountRequired)
            if needs and needs > 0 then
                return ("Needs %d more point%s in %s first."):format(needs, needs == 1 and "" or "s", node.tree.name)
            end
            if Usable(cond.playerLevel) then return ("Needs level %d."):format(cond.playerLevel) end
        end
    end
    if not node.linked then
        for _, id in ipairs(tree.from[node.id] or {}) do
            local before = tree.byID[id]
            if before.rank < before.max then return ("Needs every rank of %s first."):format(before.name) end
        end
        return "Needs the talent before it first."
    end
    if tree.unspent <= 0 then return "No points to spend." end
    if not node.open then return ("Needs more points in %s first."):format(node.tree.name) end
    return "The game doesn't allow it yet."
end

-- Whether a talent is locked now (not just short of points to spend), and
-- a few words to show on it: "17 more" (points in that tree), "Lv 25", or
-- "locked" (the talent before it first). nil when it is open.
function ns.Lock(tree, node)
    if node.rank >= node.max then return nil end
    local why = ns.WhyNot(tree, node)
    if not why or why == "No points to spend." or why == "It has every rank." then return nil end
    local points = why:match("^Needs (%d+) more point")
    if points then return points .. " more", why end
    local level = why:match("^Needs level (%d+)")
    if level then return "Lv " .. level, why end
    return "locked", why
end

-- Whether talents can be changed now; if not, why, in words.
function ns.CanChange()
    if InCombatLockdown and InCombatLockdown() then return false, "Not in combat." end
    -- Changing talents while the game's Edit Mode is open can upset the
    -- game's own windows: wait until it is closed.
    local edit = _G.EditModeManagerFrame
    if edit and edit.IsShown and edit:IsShown() then return false, "Close Edit Mode first." end
    local edit2 = C_ClassTalents and C_ClassTalents.CanEditTalents
    if type(edit2) == "function" then
        local ok, can, why = pcall(edit2)
        if ok and can == false then
            return false, Usable(why) and type(why) == "string" and why ~= "" and why or "Talents can't be changed right now."
        end
    end
    local change = C_ClassTalents and C_ClassTalents.CanChangeTalents
    if type(change) ~= "function" then return true end
    local ok, can, canAdd, why = pcall(change)
    if not ok or can or canAdd then return true end
    return false, Usable(why) and type(why) == "string" and why ~= "" and why or "Talents can't be changed right now."
end

function ns.HasStaged()
    local configID = C_Traits and C_Traits.ConfigHasStagedChanges and ns.ActiveConfig()
    return configID and Try(C_Traits.ConfigHasStagedChanges, configID) and true or false
end
function ns.TakePoint(configID, nodeID) return Try(C_Traits.PurchaseRank, configID, nodeID) and true or false end
function ns.GiveBack(configID, nodeID) return Try(C_Traits.RefundRank, configID, nodeID) and true or false end
function ns.PutBackAll(configID) return Try(C_Traits.RollbackConfig, configID) and true or false end
function ns.LearnAll() return C_ClassTalents and Try(C_ClassTalents.CommitConfig) and true or false end
function ns.UseGroup(group)
    if C_SpecializationInfo then Try(C_SpecializationInfo.SetActiveSpecGroup, group) end
end
