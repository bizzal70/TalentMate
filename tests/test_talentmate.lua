-- TalentMate against a fake Mage with Forever's Frost build (Builds.lua).
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end

LEVEL = 12
UnitLevel = function() return LEVEL end
UnitClass = function() return "Mage", "MAGE", 8 end

-- The game's talents, by the older talent functions: tree -> { { name, rank, max } }.
TREES = { "Arcane", "Fire", "Frost" }
TALENTS = { Arcane = {}, Fire = {}, Frost = {} }

local ns = LoadAddon(ADDON_DIR, "TalentMate")
-- 1.8.1: nothing watches the game's talent window until the game loads it.
check(ns.gameWatch and not ns.gameWatch:IsShown(), "before the game's talent window is loaded, nothing watches it")
-- Every talent the Mage builds name, at rank 0, in the tree each build says.
for _, build in ipairs(ns.BUILDS.MAGE) do
    for _, point in ipairs(build.points) do
        local list = TALENTS[point.tree]
        local found
        for _, t in ipairs(list) do if t[1] == point.talent then found = t end end
        if not found then list[#list + 1] = { point.talent, 0, point.max or 5 } end
    end
end
local function Set(name, rank)
    for _, tree in ipairs(TREES) do
        for _, t in ipairs(TALENTS[tree]) do if t[1] == name then t[2] = rank end end
    end
end
GetNumTalentTabs = function() return 3 end
GetTalentTabInfo = function(tab) return 100 + tab, TREES[tab] end
GetNumTalents = function(tab) return #TALENTS[TREES[tab]] end
GetTalentInfo = function(tab, index)
    local t = TALENTS[TREES[tab]][index]
    if t then return t[1], "icon", 1, 1, t[2], t[3] end
end

Fire("ADDON_LOADED", "TalentMate")
Fire("PLAYER_LOGIN")
for _, fn in ipairs(AFTERS) do fn() end
AFTERS = {}
local function Said(from) return table.concat(PRINTED, " | ", from + 1) end

-- The data: every class's builds are 51 points, levels 10 to 60, with a reason each.
local classes = 0
for class, builds in pairs(ns.BUILDS) do
    classes = classes + 1
    for _, build in ipairs(builds) do
        local ok = #build.points == 51 and build.points[1].level == 10 and build.points[51].level == 60
        for _, point in ipairs(build.points) do
            if not (point.talent and point.talent ~= "" and point.why and point.why ~= "") then ok = false end
        end
        check(ok and #(build.sources or {}) > 0, class .. " " .. build.name .. ": 51 points with reasons and sources")
    end
end
check(classes >= 1, "builds for " .. classes .. " classes")

-- Two builds per tree: Wowhead's guide first, then the players' pick.
for class, builds in pairs(ns.BUILDS) do
    local ok = #builds == 6
    for index = 1, #builds, 2 do
        local a, b = builds[index], builds[index + 1]
        if not (a and b and a.spec == b.spec and a.kind == "wowhead" and b.kind == "players") then ok = false end
        if a and a.kind == "wowhead" and not (a.sources[1].url:find("wowhead.com/forever/", 1, true)) then ok = false end
    end
    check(ok, class .. ": a Wowhead build and a players' pick for each tree, Wowhead's first and from its Forever pages")
end
do
    local list = ns.PickList("MAGE")
    check(ns.PickKind() == "wowhead" and #list == 3 and list[1].kind == "wowhead", "the picker shows Wowhead's three first")
    ns.SwapPickKind()
    list = ns.PickList("MAGE")
    check(ns.PickKind() == "players" and #list == 3 and list[3].kind == "players", "and swaps to the players' picks")
    ns.SwapPickKind()
    check(ns.PickKind() == "wowhead", "and back")
end

-- Reading the talents.
local talents = ns.ReadTalents()
check(talents.source == "talentinfo" and #talents.list > 10 and talents.unspent == 3, "talents read: " .. #talents.list .. ", " .. tostring(talents.unspent) .. " to spend at level 12")
check(PRINTED[#PRINTED]:find("Pick a talent build", 1, true), "first login says what TalentMate does")

-- Picking a build.
ns.ShowWindow()
local window = ns.Window()
check(window:IsShown() and window.heading:GetText():find("PICK A TALENT TREE FOR YOUR MAGE", 1, true), "without a build, the window offers the Mage builds")
local frost
for _, build in ipairs(ns.BUILDS.MAGE) do if build.spec == "Frost" then frost = build end end
check(frost and ns.BUILDS.MAGE[#ns.BUILDS.MAGE].spec == "Frost", "the Mage builds are in tree order, Frost last")
check(window.heading:GetText():find("WOWHEAD'S GUIDES", 1, true) and window.other:IsShown()
    and window.other.label:GetText() == "Show players' picks", "Wowhead's guides first, a button for the players' picks")
window.other.__scripts.OnClick()
check(window.heading:GetText():find("PLAYERS' PICKS", 1, true) and window.other.label:GetText() == "Show Wowhead's guides", "pressed: the players' picks")
window.other.__scripts.OnClick()
local before = #PRINTED
ns.ChooseBuild(frost.id)
check(ns.char.build == frost.id and Said(before):find("Next: Improved Frostbolt (rank 1", 1, true), "choosing Frost says the next talent: " .. Said(before))

-- The advice follows what's been spent.
Set("Improved Frostbolt", 2)
local advice = ns.Now()
check(advice.next.talent == "Improved Frostbolt" and advice.next.rank == 3 and advice.onPlan == 2, "two ranks in: next is rank 3")
check(#advice.upcoming == 4 and advice.unspent == 1, "with four more coming up, and one point to spend")
check(advice.next.why and advice.next.why ~= "", "and a reason")
check(TalentMate_NextStep().text == "Improved Frostbolt, rank 3" and TalentMate_NextStep().points == 1, "the Toolkit's next page gets the talent by name")
ns.RefreshWindow()
check(window.card.talent:GetText() == "Improved Frostbolt" and window.card.where:GetText():find("Rank 3", 1, true), "the window shows it: " .. window.card.where:GetText())
check(window.status:GetText():find("1 point to spend", 1, true), "and the point to spend")

-- A point spent off the build is pointed out; the advice carries on.
local other
for _, t in ipairs(TALENTS.Fire) do other = other or t[1] end
if other then
    local plannedFire = 0
    for _, point in ipairs(frost.points) do if point.talent == other then plannedFire = plannedFire + 1 end end
    Set(other, plannedFire + 1)
    advice = ns.Now()
    local listed = false
    for _, extra in ipairs(advice.extra) do if extra.name == other then listed = true end end
    check(listed and advice.next.talent == "Improved Frostbolt", "a point outside the build is listed, and the next point is unchanged")
    Set(other, 0)
end

-- A build talent the game doesn't have by that name.
local renamed = frost.points[51].talent
local saved
for _, tree in ipairs(TREES) do
    for index, t in ipairs(TALENTS[tree]) do
        if t[1] == renamed then saved = { tree, index, t }; table.remove(TALENTS[tree], index); break end
    end
    if saved then break end
end
advice = ns.Now()
local missing = false
for _, name in ipairs(advice.missing) do if name == renamed then missing = true end end
check(missing, "a talent missing from the game's tree is reported: " .. renamed)
table.insert(TALENTS[saved[1]], saved[2], saved[3])
-- A near spelling is matched (one letter off).
saved[3][1] = renamed:sub(1, -2) .. "x"
advice = ns.Now()
check(#advice.missing == 0, "a name a letter off is still matched")
saved[3][1] = renamed

-- Level up: chat says the next talent.
LEVEL = 13
before = #PRINTED
Fire("PLAYER_LEVEL_UP")
for _, fn in ipairs(AFTERS) do fn() end
AFTERS = {}
check(Said(before):find("New talent point: put it in Improved Frostbolt (rank 3 of 5", 1, true), "levelling up says where the point goes: " .. Said(before))
local toast = ns.ToastFrame()
check(toast and toast:IsShown() and toast.title:GetText():find("Improved Frostbolt", 1, true), "and a pop-up shows it: " .. tostring(toast and toast.title:GetText()))
toast.__scripts.OnUpdate(toast, 20)
check(not toast:IsShown(), "the pop-up goes by itself")
ns.Toast("New talent point", ns.Now().next)
toast.__scripts.OnClick(toast)
check(not toast:IsShown() and ns.Window():IsShown(), "clicking it opens TalentMate")
ns.db.levelUpTell = false
before = #PRINTED
Fire("PLAYER_LEVEL_UP")
for _, fn in ipairs(AFTERS) do fn() end
AFTERS = {}
check(not Said(before):find("New talent point", 1, true), "and can be turned off")
ns.db.levelUpTell = true

-- With the game's talent window: opens beside it and closes with it.
window:Hide()
PlayerSpellsFrame = CreateFrame("Frame")
PlayerSpellsFrame.TalentsFrame = CreateFrame("Frame")
PlayerSpellsFrame.SpellBookFrame = CreateFrame("Frame")
Fire("ADDON_LOADED", "SomeOtherAddon")
check(ns.gameWatch:IsShown(), "once the game has loaded it, the one watcher starts")
-- The spellbook (or professions) tab: TalentMate stays shut.
PlayerSpellsFrame.TalentsFrame:Hide()
PlayerSpellsFrame:Show()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
check(not window:IsShown(), "the spellbook or professions tab doesn't open TalentMate")
PlayerSpellsFrame:Hide()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
PlayerSpellsFrame.SpellBookFrame:Hide()
PlayerSpellsFrame.TalentsFrame:Show()
local watcher
for _, frame in ipairs(Frames()) do
    if frame.__scripts.OnUpdate and not frame.__name then watcher = watcher or frame end
end
PlayerSpellsFrame:Show()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
check(window:IsShown(), "opening the talent window opens TalentMate")
PlayerSpellsFrame:Hide()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
check(not window:IsShown(), "and closing it closes TalentMate")
ns.ShowWindow()
PlayerSpellsFrame:Show()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
PlayerSpellsFrame:Hide()
for _, frame in ipairs(Frames()) do if frame.__scripts.OnUpdate then pcall(frame.__scripts.OnUpdate, frame, 1) end end
check(window:IsShown(), "but one you opened yourself stays open")
-- The one watcher alone does it (no other frame looks at the game's window).
window:Hide()
PlayerSpellsFrame:Show()
ns.gameWatch.__scripts.OnUpdate(ns.gameWatch, 1)
check(window:IsShown(), "the one shared watcher opens TalentMate with the game's talent window")
PlayerSpellsFrame:Hide()
ns.gameWatch.__scripts.OnUpdate(ns.gameWatch, 1)
check(not window:IsShown(), "and closes it with it")

-- A respec: TalentMate notices, starts the build over for this level's
-- points, says so, and lays out every point to spend in order.
do
    ns.ChooseBuild(frost.id)
    LEVEL = 32
    -- Spend the build's first 23 points, as a player would.
    local function SpendBuild(n)
        for _, tree in ipairs(TREES) do for _, t in ipairs(TALENTS[tree]) do t[2] = 0 end end
        local counts = {}
        for i = 1, n do
            local name = frost.points[i].talent
            counts[name] = (counts[name] or 0) + 1
            Set(name, counts[name])
        end
    end
    SpendBuild(23)
    ns.WatchRespec("PLAYER_TALENT_UPDATE")
    check(ns.char.lastSpent == 23 and ns.char.respec == nil, "spending points is not a respec")
    -- Reset at a trainer.
    SpendBuild(0)
    ns.Window():Hide()
    local before2 = #PRINTED
    ns.WatchRespec("PLAYER_TALENT_UPDATE")
    local said2 = table.concat(PRINTED, " | ", before2 + 1)
    check(said2:find("Your talents were reset: 23 points to spend at level 32. Starting " .. frost.name .. " over", 1, true),
        "a reset is noticed and said: " .. said2)
    local w = ns.Window()
    check(w:IsShown() and w.banner:IsShown() and w.banner:GetText():find("Talents reset", 1, true), "the window opens with a starting-over line")
    check(w.upHeading:GetText() == "SPEND NOW, IN THIS ORDER (23 POINTS)", "and every point to spend, in order: " .. w.upHeading:GetText())
    local advice2 = ns.Now()
    local groups = ns.Grouped(advice2.todo)
    check(#advice2.todo == 23 and groups[1].talent == frost.points[1].talent, "23 points from the build's first, a talent's ranks made one line")
    -- Spending them follows the same order; once spent, the line goes.
    SpendBuild(23)
    ns.WatchRespec("PLAYER_TALENT_UPDATE")
    ns.RefreshWindow()
    check(ns.char.respec == nil and not w.banner:IsShown() and w.upHeading:GetText() == "COMING UP", "once they're spent, back to the next point")
    -- A dual-spec switch isn't a respec.
    SpendBuild(5)
    before2 = #PRINTED
    ns.WatchRespec("ACTIVE_TALENT_GROUP_CHANGED")
    check(#PRINTED == before2 and ns.char.respec == nil and ns.char.lastSpent == 5, "switching talent sets isn't taken for a respec")
    -- A reset with no build picked: it says to pick a tree.
    ns.char.build = nil
    SpendBuild(0)
    before2 = #PRINTED
    ns.WatchRespec("PLAYER_TALENT_UPDATE")
    check(table.concat(PRINTED, " | ", before2 + 1):find("Pick a talent tree", 1, true), "with no build, a reset says to pick a tree")
    ns.char.respec = nil
    ns.ChooseBuild(frost.id)
    LEVEL = 13
    SpendBuild(0)
    Set("Improved Frostbolt", 2)
end

-- The trait system (Forever's talent frame): nodes, ranks and trees.
GetNumTalentTabs = nil
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
local NODES = {
    [11] = { name = "Improved Frostbolt", rank = 4, max = 5, group = 303 },
    [12] = { name = "Frostbite", rank = 1, max = 3, group = 303 },
    [13] = { name = "Arcane Subtlety", rank = 0, max = 2, group = 301 },
}
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 70 } } end,
    GetGroupDisplayInfoByTreeID = function() return { { groupID = 301, displayName = "Arcane" }, { groupID = 302, displayName = "Fire" }, { groupID = 303, displayName = "Frost" } } end,
    GetTreeNodes = function() return { 11, 12, 13 } end,
    GetNodeInfo = function(_, id) local n = NODES[id]; return { ID = id, activeRank = n.rank, maxRanks = n.max, entryIDs = { id * 10 }, groupIDs = { n.group }, isVisible = true } end,
    GetEntryInfo = function(_, entryID) return { definitionID = entryID } end,
    GetDefinitionInfo = function(definitionID) return { overrideName = NODES[definitionID / 10].name } end,
    GetTreeCurrencyInfo = function() return { { quantity = 2 } } end,
}
talents = ns.ReadTalents()
check(talents.source == "traits" and #talents.list == 3 and talents.byName[ns.Plain("Frostbite")].tree == "Frost"
    and talents.spent == 5 and talents.unspent == 2, "talents read from the trait system, with trees, ranks and points to spend")

-- Slash commands.
before = #PRINTED
SlashCmdList.TALENTMATE("scan")
check(Said(before):find("Read 3 talents", 1, true), "/tmate scan says what the game reports: " .. Said(before))
before = #PRINTED
SlashCmdList.TALENTMATE("next")
check(Said(before):find("Next point:", 1, true), "/tmate next")
-- Change build opens the list; the build only changes on Choose.
local following = ns.char.build
SlashCmdList.TALENTMATE("build")
check(following ~= nil and ns.char.build == following and window.heading:GetText():find("PICK A TALENT TREE", 1, true), "/tmate build shows the list and keeps the build")
check(window.change:IsShown() and window.change.label:GetText() == "Keep my build" and window.other:IsShown(), "with Keep my build beside the list")
window.change.__scripts.OnClick()
check(ns.char.build == following and not window.heading:GetText():find("PICK A TALENT TREE", 1, true)
    and window.change.label:GetText() == "Change build", "Keep my build goes back to the plan")
window.change.__scripts.OnClick()
check(ns.char.build == following and window.heading:GetText():find("PICK A TALENT TREE", 1, true), "Change build in the window opens the list, build kept")
window:Hide()
window.__scripts.OnHide()   -- the stub's Hide doesn't run scripts
ns.ShowWindow()
check(not window.heading:GetText():find("PICK A TALENT TREE", 1, true), "closed and opened again: back on the plan")
SlashCmdList.TALENTMATE("build")
local another
for _, build in ipairs(ns.BUILDS.MAGE) do if build.id ~= following then another = build break end end
ns.ChooseBuild(another.id)
check(ns.char.build == another.id and not window.heading:GetText():find("PICK A TALENT TREE", 1, true), "Choose in the list follows the new build")
ns.ChooseBuild(following)
TalentMate_OnAddonCompartmentClick()
check(not window:IsShown(), "the addon menu entry closes it")

-- Sources read by site name, each once.
do
    local text = ns.SourcesText({ sources = { { name = "Talents Forever (Paladin leveling)" }, { name = "Talents Forever, Paladin builds" },
        { name = "Method WoW Forever Paladin leveling guide" }, { name = "Kami-Labs, WoW Forever Holy Priest levelling build" } }, checked = "2026-11-30" })
    check(text == "From Talents Forever, Method and Kami Labs, checked 30 Nov 2026", "sources by site name, each once: " .. text)
end

-- A copy of each character's build choice in the account's saved data.
do
    UNITS.player = { name = "Frostie" }
    GetRealmName = function() return "Forever" end
    local frost
    for _, build in ipairs(ns.BUILDS.MAGE) do if build.spec == "Frost" then frost = build end end
    ns.SetBuildID(frost.id)
    local copies = 0
    for _, copy in pairs(ns.db.backup or {}) do if copy.build == frost.id and copy.class == "MAGE" then copies = copies + 1 end end
    check(copies == 1, "choosing a build keeps a copy in the account's saved data")
    local kept = ns.char
    ns.char = {}
    check(ns.Restore() and ns.char.build == frost.id, "an empty character file gets the build back from the copy")
    ns.SetBuildID(nil)
    check(not ns.Restore() and ns.char.build == nil, "a build put down on purpose stays put down")
    ns.char = kept
    check(ns.db.backup[PLAYER_GUID] ~= nil and ns.db.backup["Frostie-Forever"] == nil, "kept by the character's GUID, not its name")

    -- A copy from before 1.7.1, under name and realm: moved once to the GUID.
    ns.db.backup = { ["Frostie-Forever"] = { class = "MAGE", build = frost.id } }
    ns.char = {}
    check(ns.Restore() and ns.char.build == frost.id, "an old name-and-realm copy of this class comes back")
    check(ns.db.backup["Frostie-Forever"] == nil and ns.db.backup[PLAYER_GUID].build == frost.id, "and is moved to the GUID")
    -- Another class's copy under the same name is never taken.
    ns.db.backup = { ["Frostie-Forever"] = { class = "WARRIOR", build = frost.id } }
    ns.char = {}
    check(not ns.Restore() and ns.char.build == nil, "another class's copy under this name isn't restored")
    check(ns.db.backup["Frostie-Forever"] ~= nil, "and is left where it was")
    -- A new character with the same name gets nothing from the old one's GUID.
    ns.db.backup = { ["Player-99"] = { class = "MAGE", build = frost.id } }
    ns.char = {}
    check(not ns.Restore() and ns.char.build == nil, "another character's copy (other GUID) isn't restored")
    -- No GUID yet: name and realm.
    local guid = UnitGUID
    UnitGUID = function() return nil end
    ns.BackUp()
    check(ns.db.backup["Frostie-Forever"] ~= nil, "without a GUID, kept by name and realm")
    UnitGUID = guid
    ns.char = kept
end

-- Edit Mode open: talents can't be changed, and it says why.
do
    EditModeManagerFrame = { IsShown = function() return true end }
    local ok, why = ns.CanChange()
    check(not ok and why == "Close Edit Mode first.", "Edit Mode open: " .. tostring(why))
    EditModeManagerFrame = nil
    check(ns.CanChange(), "Edit Mode closed: talents can be changed")
end

-- A burst of talent events (SPELLS_CHANGED fires often): one look, not one each.
do
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    for _ = 1, 5 do Fire("SPELLS_CHANGED") end
    Fire("TRAIT_NODE_CHANGED")
    check(#AFTERS == 1, "six talent events in a burst: one look at the talents (" .. #AFTERS .. ")")
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    Fire("SPELLS_CHANGED")
    check(#AFTERS == 1, "and the next event after it is looked at again")
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
end

-- 1.6.0: "Recommended for you" in the build picker.
do
    local ret = { id = "r", kind = "wowhead", spec = "Retribution", name = "Retribution (Wowhead)", summary = "Two-handed damage build." }
    local prot = { id = "p", kind = "wowhead", spec = "Protection", name = "Protection (Wowhead)", summary = "Sword and shield, hard to kill." }
    local holy = { id = "h", kind = "wowhead", spec = "Holy", name = "Holy (Wowhead)", summary = "Healing." }
    local builds = { holy, prot, ret }
    local spentRet = { list = { { name = "Benediction", tree = "Retribution", rank = 3 } } }
    local picked, why = ns.Recommend(builds, spentRet, "shield")
    check(picked == ret and why == "your 3 points are in Retribution", "points already spent decide first: " .. tostring(why))
    picked, why = ns.Recommend(builds, { list = {} }, "shield")
    check(picked == prot and why == "you're using a shield", "with no points yet, the weapon you use: " .. tostring(why))
    picked, why = ns.Recommend(builds, { list = {} }, "two-hand")
    check(picked == ret and why == "you're using a two-handed weapon", "a two-hander points to the two-handed build")
    local realBuildsFor = ns.BuildsFor
    ns.BuildsFor = function() return { holy, prot, ret,
        { spec = "Retribution", kind = "players", popularity = "46.8% of Paladin leveling orders" },
        { spec = "Holy", kind = "players", popularity = "20% of Paladin leveling orders" } } end
    picked, why = ns.Recommend(builds, { list = {} }, nil)
    check(picked == ret and why:find("(47%)", 1, true) ~= nil, "otherwise the tree most players level with: " .. tostring(why))
    ns.BuildsFor = realBuildsFor
    check(ns.Recommend({ ret }, spentRet, nil) == nil, "with only one build to pick from, no tag")
    check(ns.Recommend({ { kind = "mine", spec = "Retribution" }, { kind = "mine", spec = "Holy" } }, spentRet, nil) == nil,
        "your own copied builds aren't tagged")
end

-- The small window: the controller's cursor goes in (B closes it) unless it
-- opened by itself beside the game's window, and it stays where it was put.
do
    local w = ns.Window()
    w:Hide()
    local handed = {}
    GamepadMode = { FrameControlsManager = { FrameShown = function(_, f) handed[#handed + 1] = f end, FrameHidden = function() end } }
    InputUtil = { IsGamepadUIEnabled = function() return true end }
    AFTERS = {}
    ns.ShowWindow()
    w.__scripts.OnShow(w)   -- the fake's Show doesn't run it
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    check(handed[1] == w, "opened by the player: the controller's cursor goes into the small window")
    check(w.SmartNavigationCloseHandler and w.SmartNavigationCloseHandler() and not w:IsShown(), "B closes it")
    w.__scripts.OnHide(w)
    handed = {}
    ns.ShowWindow(true)
    w.__scripts.OnShow(w)
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    check(w:IsShown() and #handed == 0, "opened by itself beside the game's window: the cursor stays in the game's")
    w:Hide()
    GamepadMode, InputUtil = nil, nil
    -- Its place.
    w.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 300, -120 end
    w.__scripts.OnDragStop(w)
    local saved = ns.db.windowPoint
    check(saved and saved[1] == "TOPLEFT" and saved[3] == 300 and saved[4] == -120, "where it was dragged is remembered")
    w:SetPoint("CENTER")
    ns.PlaceWindow()
    check(w.__point[1] == "TOPLEFT" and w.__point[4] == 300 and w.__point[5] == -120, "and it opens there again")
    ns.db.windowPoint = nil
    ns.PlaceWindow()
    check(w.__point[1] == "RIGHT", "never moved: beside the game's talent window as before")
    w.GetPoint = nil
end
