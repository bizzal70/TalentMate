-- Importing a Wowhead WoW Forever talent calculator link (Mine.lua), against
-- a fake Shaman talent tree laid out as the game's: tree, row, column, ranks.
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end

UnitLevel = function() return 60 end
UnitClass = function() return "Shaman", "SHAMAN", 7 end
local GROUPS = { "Elemental", "Enhancement", "Restoration" }
local LAYOUT = {
    { 1, 0, 1, 5, "Convection" },
    { 1, 0, 2, 5, "Concussion" },
    { 1, 1, 0, 3, "Elemental Devastation" },
    { 1, 1, 1, 5, "Reverberation" },
    { 1, 1, 2, 3, "Elemental Alacrity" },
    { 1, 1, 3, 3, "Call of Flame" },
    { 1, 2, 0, 1, "Elemental Focus" },
    { 1, 2, 1, 3, "Elemental Warding" },
    { 1, 3, 0, 2, "Trial by Fire" },
    { 1, 3, 1, 3, "Eye of the Storm" },
    { 1, 3, 3, 1, "Earthbound" },
    { 1, 4, 0, 2, "Elemental Reach" },
    { 1, 4, 1, 1, "Call of Thunder" },
    { 1, 4, 2, 3, "Lightning Overload", "Elemental Alacrity" },
    { 1, 5, 2, 5, "Elemental Fury", "Lightning Overload" },
    { 1, 6, 1, 1, "Lightning Mastery", "Call of Thunder" },
    { 2, 0, 0, 2, "Earth's Grasp" },
    { 2, 0, 1, 5, "Thundering Strikes" },
    { 2, 0, 2, 5, "Ancestral Knowledge" },
    { 2, 1, 0, 2, "Guardian Totems" },
    { 2, 1, 1, 3, "Mental Dexterity" },
    { 2, 1, 2, 3, "Improved Lightning Shield" },
    { 2, 2, 0, 3, "Elemental Weapons" },
    { 2, 2, 2, 1, "Shamanistic Focus" },
    { 2, 2, 3, 3, "Anticipation" },
    { 2, 3, 0, 5, "Toughness" },
    { 2, 3, 1, 5, "Flurry", "Mental Dexterity" },
    { 2, 3, 2, 1, "Stormstrike" },
    { 2, 3, 3, 2, "Improved Ghost Wolf" },
    { 2, 4, 0, 1, "Spirit Weapons" },
    { 2, 4, 1, 2, "Mental Quickness" },
    { 2, 4, 2, 2, "Improved Stormstrike", "Stormstrike" },
    { 2, 5, 2, 5, "Maelstrom Weapon" },
    { 2, 6, 1, 1, "Rage of the Farseer", "Mental Quickness" },
    { 3, 0, 1, 5, "Improved Healing Wave" },
    { 3, 0, 2, 5, "Tidal Focus" },
    { 3, 1, 0, 3, "Mindfulness" },
    { 3, 1, 1, 3, "Natural Grace" },
    { 3, 1, 2, 5, "Totemic Focus" },
    { 3, 1, 3, 2, "Improved Reincarnation" },
    { 3, 2, 0, 3, "Ancestral Healing" },
    { 3, 2, 1, 3, "Healing Focus" },
    { 3, 2, 2, 1, "Water Shield" },
    { 3, 3, 0, 5, "Tidal Mastery" },
    { 3, 3, 1, 5, "Restorative Totems" },
    { 3, 3, 2, 1, "Mana Tide Totem" },
    { 3, 4, 1, 3, "Healing Way" },
    { 3, 4, 2, 1, "Nature's Swiftness" },
    { 3, 5, 2, 5, "Purification" },
    { 3, 6, 1, 1, "Riptide", "Healing Way" },
}
local NODES, BYNAME, names = {}, {}, {}
for id, t in ipairs(LAYOUT) do
    NODES[id] = { group = t[1], row = t[2], col = t[3], max = t[4] }
    names[id], BYNAME[t[5]] = t[5], id
end
for id, t in ipairs(LAYOUT) do
    if t[6] then local from = NODES[BYNAME[t[6]]]; from.edges = from.edges or {}; table.insert(from.edges, { targetNode = id }) end
end
C_Traits = {
    GetConfigInfo = function(id) return { ID = id, treeIDs = { 9 } } end,
    GetTreeNodes = function() local list = {}; for id in pairs(NODES) do list[#list + 1] = id end table.sort(list); return list end,
    GetGroupDisplayInfoByTreeID = function() local list = {}; for i, g in ipairs(GROUPS) do list[i] = { groupID = i, displayName = g, icon = 1 } end return list end,
    GetNodeInfo = function(_, id)
        local node = NODES[id]
        return { ID = id, isVisible = true, posX = node.group * 3000 + node.col * 600, posY = 1200 + node.row * 600, entryIDs = { id },
            currentRank = 0, activeRank = 0, maxRanks = node.max, groupIDs = { node.group }, visibleEdges = node.edges or {}, conditionIDs = {} }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id } end,
    GetDefinitionInfo = function(id) return { spellID = id } end,
    GetTreeCurrencyInfo = function() return { { quantity = 0 } } end,
    ConfigHasStagedChanges = function() return false end,
}
C_ClassTalents = { GetActiveConfigID = function() return 101 end }
C_Spell = { GetSpellName = function(id) return names[id] end, GetSpellTexture = function() return 5 end }

local ns = LoadAddon(ADDON_DIR, "TalentMate")
Fire("ADDON_LOADED", "TalentMate")
local function Said() return PRINTED[#PRINTED] or "" end

-- The Elemental guide's calculator link, and the order Wowhead's page shows for it.
local LINK = "https://www.wowhead.com/forever/talent-calc/shaman/vgakgd3500331023101351-04-053150001001_t0/2BC0BEFgaaamKjpQjRs2eejeeedn1bbbb"
local WANT = { "Tidal Focus", "Tidal Focus", "Tidal Focus", "Tidal Focus", "Tidal Focus", "Mindfulness", "Mindfulness", "Mindfulness", "Concussion", "Concussion", "Concussion", "Concussion", "Concussion", "Elemental Alacrity", "Elemental Alacrity", "Elemental Alacrity", "Call of Flame", "Call of Flame", "Call of Flame", "Elemental Focus", "Convection", "Convection", "Convection", "Earthbound", "Eye of the Storm", "Eye of the Storm", "Eye of the Storm", "Trial by Fire", "Call of Thunder", "Lightning Overload", "Lightning Overload", "Lightning Overload", "Trial by Fire", "Elemental Fury", "Elemental Fury", "Elemental Fury", "Elemental Fury", "Elemental Fury", "Lightning Mastery", "Totemic Focus", "Totemic Focus", "Water Shield", "Totemic Focus", "Totemic Focus", "Totemic Focus", "Natural Grace", "Mana Tide Totem", "Thundering Strikes", "Thundering Strikes", "Thundering Strikes", "Thundering Strikes" }
local build = ns.ImportLink(LINK)
check(build and #build.points == 51 and build.order == "exact" and build.kind == "mine", "a link with an order: imported in that order: " .. Said())
local same = 0
for i, point in ipairs(build.points) do if point.talent == WANT[i] then same = same + 1 end end
check(same == 51 and build.points[1].level == 10 and build.points[51].level == 60, "every point where Wowhead's page has it: " .. same .. " of 51")
check(build.spec == "Elemental" and build.name == "Wowhead link: Elemental" and build.sources[1].url == LINK, "named for its main tree, with the link as its source")
local reasons = 0
for _, point in ipairs(build.points) do if point.why ~= "" then reasons = reasons + 1 end end
check(reasons == 51, "a reason for every point")
check(ns.PickKind() == "mine" and ns.FindBuild("SHAMAN", build.id), "in Your builds, to follow")

-- Only the talents (no order): an order TalentMate works out, one the game allows.
local plain = ns.ImportLink("https://www.wowhead.com/forever/talent-calc/shaman/vgakgd3500331023101351-04-053150001001")
check(plain and #plain.points == 51 and plain.order == "rebuilt", "a link with no order: the same talents, TalentMate's order")
local count, spent, ok = {}, {}, true
for _, point in ipairs(plain.points) do
    local node = NODES[BYNAME[point.talent]]
    if (spent[node.group] or 0) < node.row * 5 then ok = false end
    spent[node.group] = (spent[node.group] or 0) + 1
    count[point.talent] = (count[point.talent] or 0) + 1
end
for _, t in ipairs(LAYOUT) do
    if t[6] and count[t[5]] then
        -- learnt only after every rank of the talent it hangs from
        local before = 0
        for _, point in ipairs(plain.points) do
            if point.talent == t[6] then before = before + 1 end
            if point.talent == t[5] and before < NODES[BYNAME[t[6]]].max then ok = false end
        end
    end
end
check(ok and spent[1] == 31 and spent[2] == 4 and spent[3] == 16, "learnable in that order, 31/4/16")

-- Not taken.
check(ns.ImportLink("https://www.wowhead.com/classic/talent-calc/shaman/550031") == nil and Said():find("not other versions", 1, true), "a Classic link: " .. Said())
check(ns.ImportLink("https://www.wowhead.com/forever/talent-calc/mage/vgakgd5") == nil and Said():find("another class", 1, true), "another class: " .. Said())
check(ns.ImportLink("hello") == nil and Said():find("isn't a Wowhead", 1, true), "not a link: " .. Said())
check(ns.ImportLink("https://www.wowhead.com/forever/talent-calc/shaman/vgakgd_t0/0z") == nil, "a talent the tree doesn't have: " .. Said())
SlashCmdList.TALENTMATE("import " .. LINK)
check(Said():find("in the link's order", 1, true), "/tmate import keeps the link's capitals: " .. Said())
check(#ns.MyBuilds("SHAMAN") == 3, "three of your own")
check(#(TalentMateDB.errorLog or {}) == 0, "no errors")
