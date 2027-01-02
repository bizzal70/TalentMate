-- The talent window (House*.lua) against a fake of the game's talent trees.
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
local function RunAfters() local list = AFTERS; AFTERS = {}; for _, fn in ipairs(list) do fn() end end

LEVEL = 14
UnitLevel = function() return LEVEL end
UnitClass = function() return "Warlock", "WARLOCK", 9 end
CreateFrame("Frame")
getmetatable(UIParent).__index = getmetatable(UIParent).__index

-- Three trees, made from what the Warlock builds name.
local GROUPS = { { 1, "Affliction" }, { 2, "Demonology" }, { 3, "Destruction" } }
local NODES, SET, STAGED, POINTS, ACTIVE, SETS = {}, { [1] = {}, [2] = {} }, {}, 5, 1, 1
local commits, rollbacks, shutCommit, changeOK = 0, 0, false, true
local function Cfg(group) return 100 + group end
local function Rank(config, id) return (SET[config - 100][id] or 0) + (config == Cfg(ACTIVE) and STAGED[id] or 0) end
local function StagedCount() local n = 0; for _, v in pairs(STAGED) do n = n + v end return n end
local function Spent(config, group) local n = 0; for id, node in pairs(NODES) do if node.group == group then n = n + Rank(config, id) end end return n end
local function Open(config, node)
    if Spent(config, node.group) < (node.row - 1) * 5 then return false end
    return true
end
C_Traits = {
    GetConfigInfo = function(id) return { ID = id, treeIDs = { 9 } } end,
    GetTreeNodes = function() local list = {}; for id in pairs(NODES) do list[#list + 1] = id end table.sort(list); return list end,
    GetGroupDisplayInfoByTreeID = function() local list = {}; for i, g in ipairs(GROUPS) do list[i] = { groupID = g[1], displayName = g[2], icon = 1, orderIndex = i } end return list end,
    GetNodeInfo = function(config, id)
        local node = NODES[id]
        local rank = Rank(config, id)
        return { ID = id, isVisible = true, posX = node.group * 3000 + node.col * 600, posY = node.row * 600, entryIDs = { id }, currentRank = rank, activeRank = rank,
            maxRanks = node.max, groupIDs = { node.group }, canPurchaseRank = rank < node.max and Open(config, node) and POINTS > StagedCount(), isAvailable = Open(config, node),
            meetsEdgeRequirements = true, visibleEdges = node.edge and { { targetNode = node.edge, isActive = false } } or {}, conditionIDs = node.row > 1 and { node.group * 100 + node.row } or {} }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id } end,
    GetDefinitionInfo = function(id) return { spellID = id } end,
    GetConditionInfo = function(config, cond)
        local group, row = math.floor(cond / 100), cond % 100
        local needs = (row - 1) * 5 - Spent(config, group)
        return { isMet = needs <= 0, isGate = true, spentAmountRequired = needs }
    end,
    GetTreeCurrencyInfo = function(config) return { { traitCurrencyID = 1, quantity = config == Cfg(ACTIVE) and POINTS - StagedCount() or 0, spent = 0 } } end,
    ConfigHasStagedChanges = function(config) return config == Cfg(ACTIVE) and StagedCount() > 0 end,
    PurchaseRank = function(config, id)
        assert(config == Cfg(ACTIVE))
        if not C_Traits.GetNodeInfo(config, id).canPurchaseRank then return false end
        STAGED[id] = (STAGED[id] or 0) + 1
        Fire("TRAIT_NODE_CHANGED", id); Fire("TRAIT_CONFIG_UPDATED", config)
        return true
    end,
    RefundRank = function(_, id) if (STAGED[id] or 0) <= 0 then return false end STAGED[id] = STAGED[id] - 1; if STAGED[id] == 0 then STAGED[id] = nil end Fire("TRAIT_NODE_CHANGED", id) return true end,
    RollbackConfig = function() rollbacks = rollbacks + 1; STAGED = {}; return true end,
}
local function Finish()
    for id, n in pairs(STAGED) do SET[ACTIVE][id] = (SET[ACTIVE][id] or 0) + n end
    POINTS = POINTS - StagedCount(); STAGED = {}
    Fire("TRAIT_CONFIG_UPDATED", Cfg(ACTIVE))
end
C_ClassTalents = {
    GetActiveConfigID = function() return Cfg(ACTIVE) end,
    CanChangeTalents = function() if changeOK then return true, true end return false, false, "You can't do that here." end,
    CommitConfig = function() commits = commits + 1; return not shutCommit end,
}
C_SpecializationInfo = { GetActiveSpecGroup = function() return ACTIVE end, GetCombatConfigIDForSpecGroup = function(g) return Cfg(g) end,
    SetActiveSpecGroup = function(g) ACTIVE = g; Fire("ACTIVE_TALENT_GROUP_CHANGED", g) end }
GetNumSpecGroups = function() return SETS end
local names = {}
C_Spell = { GetSpellName = function(id) return names[id] end, GetSpellTexture = function() return 5 end }
local function Game(name)
    local f = CreateFrame("Frame", name)
    f.__shown = false
    f.SetAlpha = function(self, a) self.alpha = a end
    f.scale = 1
    f.SetScale = function(self, v) self.scale = v end
    f.GetScale = function(self) return self.scale end
    return f
end

ADDON_VERSION = "1.0.0-test2"
local ns = LoadAddon(ADDON_DIR, "TalentMate")
local H = ns.H
do
    local id, seen = 0, {}
    for _, build in ipairs(ns.BUILDS.WARLOCK) do
        for _, point in ipairs(build.points) do
            if not seen[point.talent] then
                id = id + 1
                local group
                for _, g in ipairs(GROUPS) do if g[2] == point.tree then group = g[1] end end
                names[id] = point.talent
                NODES[id] = { group = group, col = id % 4, row = math.max(1, math.floor((point.level - 10) / 5) + 1), max = tonumber(point.max) or 5 }
                seen[point.talent] = id
            else
                -- Two builds per tree: a talent's row is the earliest any build takes it.
                local node = NODES[seen[point.talent]]
                node.row = math.min(node.row, math.max(1, math.floor((point.level - 10) / 5) + 1))
            end
        end
    end
end
Fire("ADDON_LOADED", "TalentMate")
Fire("PLAYER_LOGIN")
RunAfters()

-- Standing in for the game's window as MailMate does for the mail: the game's
-- is drawn unseen and the controller handed over with the game's own call,
-- never closed from here (that left the controller stuck).
PlayerSpellsFrame = Game("PlayerSpellsFrame")
PlayerSpellsFrame.TalentsFrame, PlayerSpellsFrame.SpellBookFrame = Game(), Game()
PlayerSpellsFrame.inspectUnit, PlayerSpellsFrame.inspectString = false, false
local hidden = 0
HideUIPanel = function(f) hidden = hidden + 1; f.__shown = false end
local function Unseen() return PlayerSpellsFrame.alpha == 0 and PlayerSpellsFrame.scale < 0.01 end
check(ns.db.howToDue == true, "how to use: due for a new install")
ns.db.howToDue = nil      -- tested below
Fire("ADDON_LOADED", "Blizzard_PlayerSpells")
check(Unseen(), "the game's window waits unseen, never a flash of it")
PlayerSpellsFrame.__shown, PlayerSpellsFrame.SpellBookFrame.__shown = true, true
H.WatchGame()
check(not Unseen() and not H.Frame(), "the spellbook shows as ever, this window stays shut")
PlayerSpellsFrame.TalentsFrame.__shown, PlayerSpellsFrame.SpellBookFrame.__shown = true, false
H.WatchGame()
check(Unseen() and H.Frame():IsShown(), "switched to the talents tab: this window instead")
PlayerSpellsFrame.__shown, PlayerSpellsFrame.TalentsFrame.__shown = false, false
H.WatchGame()
check(not H.Frame():IsShown() and Unseen(), "the game's closed: this one goes too, and the game's waits unseen")
local function PressN() PlayerSpellsFrame.__shown = not PlayerSpellsFrame.__shown; PlayerSpellsFrame.TalentsFrame.__shown = PlayerSpellsFrame.__shown; H.WatchGame() end
PressN()
check(H.Frame():IsShown() and PlayerSpellsFrame:IsShown() and Unseen(), "the talents key: this window, the game's unseen")
H.WatchGame()
check(H.Frame():IsShown(), "and stays open")
PressN()
check(not H.Frame():IsShown(), "pressed again closes it")
PressN()
H.Close()
H.WatchGame()
check(not H.Frame():IsShown(), "closed with B: not opened again by itself")
PressN()
check(not H.Frame():IsShown() and not PlayerSpellsFrame:IsShown(), "the next press closes the unseen one")
PressN()
check(H.Frame():IsShown(), "and the one after opens it again")
PressN()
-- B is a secure button that presses the game's own X, as the game's B does
-- in its talent window: the game's window closes itself, this one follows,
-- and the next press of the talents key opens both at once.
do
    local x = CreateFrame("Button")
    x.Click = function() PlayerSpellsFrame.__shown = false; PlayerSpellsFrame.TalentsFrame.__shown = false end
    PlayerSpellsFrame.CloseButton = x
    local back = _G.TalentMateHouseBack
    local function PressB()
        GetTime = function() return (GetTime_now or 100) end
        GetTime_now = (GetTime_now or 100) + 1
        back.__scripts.PreClick(back, "LeftButton", true)
        if back:GetAttribute("type") == "click" then back:GetAttribute("clickbutton"):Click() end
        back.__scripts.PostClick(back, "LeftButton", true)
        -- Let go half a second later: not a second press.
        GetTime_now = GetTime_now + 1
        back.__scripts.PreClick(back, "LeftButton", false)
        back.__scripts.PostClick(back, "LeftButton", false)
        H.WatchGame()
    end
    PressN()
    H.ArmClose()
    check(back:GetAttribute("clickbutton") == x and H.closeButton:GetAttribute("type") == "click", "B and the X point at the game's own X")
    PressB()
    check(not H.Frame():IsShown() and not PlayerSpellsFrame:IsShown(), "B: both windows closed, nothing left open unseen")
    PressN()
    check(H.Frame():IsShown() and PlayerSpellsFrame:IsShown(), "one press of the talents key opens it again")
    H.picking = true
    local chosen = ns.ChosenBuild
    ns.ChosenBuild = function() return ns.BUILDS.WARLOCK[1] end
    PressB()
    check(H.Frame():IsShown() and PlayerSpellsFrame:IsShown() and not H.picking, "B in the builds list only steps back")
    ns.ChosenBuild = chosen
    PressB()
    check(not H.Frame():IsShown() and not PlayerSpellsFrame:IsShown(), "and then closes both")
    -- "How to use": a page of this window, first and once for a new player.
    ns.db.howToDue = true
    PressN()
    check(H.Frame():IsShown() and H.help and H.helpPage:IsShown() and not H.body:IsShown() and not ns.db.howToDue, "how to use: first, in place of the trees")
    check(#ns.HowToSteps() == 5 and H.FirstTarget() == H.helpPage.done and H.WouldStepBack(), "how to use: five steps, the cursor on Got it")
    PressB()
    check(H.Frame():IsShown() and PlayerSpellsFrame:IsShown() and not H.help and H.body:IsShown() and not H.helpPage:IsShown(), "how to use: B goes back to the trees, both windows stay open")
    H.howButton.__scripts.OnClick(H.howButton)
    check(H.help, "how to use: its button brings it back")
    H.helpPage.done.__scripts.OnClick(H.helpPage.done)
    check(not H.help and H.body:IsShown(), "how to use: Got it goes back too")
    SlashCmdList.TALENTMATE("how")
    check(H.help and H.Frame():IsShown(), "how to use: /tmate how")
    PressN()
    H.Frame().__scripts.OnHide(H.Frame())      -- the game says so when a window closes
    PressN()
    check(H.Frame():IsShown() and not H.help and H.body:IsShown(), "how to use: closed on it, the window opens on the trees again")
    ns.db.levelUpTell, ns.db.toast = false, false
    check(#ns.HowToSteps() == 4, "how to use: nothing about leveling up when both are switched off")
    ns.db.levelUpTell, ns.db.toast = true, true
    PressB()
    H.Open()
    PressB()
    check(not H.Frame():IsShown() and not PlayerSpellsFrame:IsShown(), "opened by /tmate: B closes it")
    PlayerSpellsFrame.CloseButton = nil
    H.ArmClose()
end

-- In a fight the game's window is never resized (the game refuses it then).
-- So it is put back to its size as the fight starts (PLAYER_REGEN_DISABLED
-- comes just before the game locks it): opened in the fight, the spellbook
-- or talents always show.
local scaled = 0
local realSetScale = PlayerSpellsFrame.SetScale
PlayerSpellsFrame.SetScale = function(self, v) if IN_COMBAT then scaled = scaled + 1 end; realSetScale(self, v) end
PressN()
H.Close()
check(PlayerSpellsFrame:IsShown() and Unseen() and not H.Frame():IsShown(), "closed with B: the game's window is still open, unseen")
Fire("PLAYER_REGEN_DISABLED")
IN_COMBAT = true
H.WatchGame(); H.WatchGame()
check(not Unseen() and scaled == 0, "a fight starts: the game's window is put back to its size, never resized in the fight")
PressN()
check(not PlayerSpellsFrame:IsShown() and scaled == 0, "the talents key in a fight closes it, nothing resized")
PressN()
check(PlayerSpellsFrame:IsShown() and not Unseen() and scaled == 0, "and opens it again where it can be seen")
PressN()
check(not PlayerSpellsFrame:IsShown(), "closed again")
IN_COMBAT = false
Fire("PLAYER_REGEN_ENABLED")
H.WatchGame()
check(Unseen(), "after the fight the closed window waits unseen again")
Fire("PLAYER_REGEN_DISABLED")
IN_COMBAT = true
PlayerSpellsFrame.__shown, PlayerSpellsFrame.SpellBookFrame.__shown = true, true
H.WatchGame()
check(PlayerSpellsFrame:IsShown() and not Unseen() and not H.Frame():IsShown(), "the spellbook opened in a fight can be seen")
PlayerSpellsFrame.__shown, PlayerSpellsFrame.SpellBookFrame.__shown = false, false
H.WatchGame()
IN_COMBAT = false
Fire("PLAYER_REGEN_ENABLED")
H.WatchGame()
PlayerSpellsFrame.SetScale = realSetScale
PlayerSpellsFrame.inspectUnit = "target"
PressN()
check(PlayerSpellsFrame:IsShown() and not Unseen() and not H.Frame():IsShown(), "another player's talents stay in the game's window")
PressN()
PlayerSpellsFrame.inspectUnit = false
H.WatchGame()
PressN()
check(H.Frame():IsShown(), "open again")
H.UseGame()
H.WatchGame()
check(not H.Frame():IsShown() and not Unseen() and PlayerSpellsFrame:IsShown(), "Game's window: the game's own shows at once")
PressN()
PressN()
check(H.Frame():IsShown() and Unseen(), "and this one the time after")
check(hidden == 0, "the game's window was never closed from here")

-- No build yet: the builds to pick from.
check(H.picking and H.Current() == "builds" and H.FirstBuild(), "with no build, the builds to pick from")
do  -- Short of space, the cards say less, and never run under the button.
    local card = H.FirstBuild()
    local build, page = card.build, H.pickPage
    check(card.words:GetText():find(ns.SourcesText(build), 1, true), "room enough: the cards name their sources")
    rawset(page, "GetHeight", function() return 300 end)
    H.Refresh()
    check(not H.FirstBuild().words:GetText():find(ns.SourcesText(build), 1, true), "short of space: no sources on the cards")
    local two = H.CardWords({ summary = "First one. Second one.", sources = build.sources, checked = build.checked }, "because", 3)
    check(two:find("First one.", 1, true) and not two:find("Second", 1, true) and two:find("because", 1, true), "shorter still: one sentence, and why it's recommended")
    check(H.CardWords({ summary = "No full stop" }, nil, 3) == "No full stop", "a summary of one sentence stays whole")
    rawset(page, "GetHeight", nil)
    H.Refresh()
end
local demo
for _, build in ipairs(ns.BUILDS.WARLOCK) do if build.spec == "Demonology" then demo = build end end
H.PickBuild(demo.id)
check(not H.picking and ns.BuildID() == demo.id and H.Current() == "plan", "picking one follows it")
SlashCmdList.TALENTMATE("build")
check(H.picking and H.Current() == "builds" and ns.BuildID() == demo.id, "/tmate build: the builds list here, the build kept until Choose")
check(H.Back() and not H.picking and ns.BuildID() == demo.id and H.Frame():IsShown(), "B goes back to the plan, same build")
local tree = H.Tree()
check(#tree.trees == 3 and tree.unspent == 5, "three trees, five points to spend")

local function Path(unspent, level) return ns.Path(ns.Advise(ns.ChosenBuild(), ns.ReadTalents(H.Tree().configID), 51), unspent, level) end
local path = Path(1, 10)
check(path[1].lead == "Now" and path[2].lead:find("^Lv 11") and path[#path].lead:find("60$") and not path[#path].late, "the list runs to level 60: " .. path[#path].lead .. " " .. path[#path].talent)
path = Path(0, 10)
check(path[1].lead:find("^Lv 11") and path[#path].late, "a point spent elsewhere pushes it back, the last past 60: " .. path[1].lead)

-- Placing, undoing, learning.
local function IdOf(name) for id, n in pairs(names) do if n == name then return id end end end
local first = IdOf(demo.points[1].talent)
local function MarkOf(id)
    H.Refresh()
    for _, frame in ipairs(FRAMES) do
        local node = rawget(frame, "node")
        if type(node) == "table" and node.id == id and rawget(frame, "mark") then return frame.mark:GetText() or "" end
    end
end
H.TakeNext(false)
check(STAGED[first] == 1 and #H.placed == 1 and H.Tree().unspent == 4, "place the next point: " .. names[first])
check(MarkOf(first):find("^%+1"), "a point placed but not saved says +1, not just in blue: " .. tostring(MarkOf(first)))
H.PressNode(H.Tree().byID[first])
check(STAGED[first] == 2 and #H.placed == 2, "pressing a talent places a point")
H.PutBackNode(H.Tree().byID[first])
check(STAGED[first] == 1 and #H.placed == 1, "right-click puts one back")
H.TakeNext(true)
check(StagedCount() == 5 and #H.placed == 5 and H.Tree().unspent == 0, "place all: five, in the build's order")
H.UndoLast()
check(StagedCount() == 4, "undo last")
H.UndoAll()
check(StagedCount() == 0 and #H.placed == 0 and rollbacks == 1, "undo all")
check(not MarkOf(first):find("+", 1, true), "put back: no +1")
local deep
for id, node in pairs(NODES) do if node.row > 1 then deep = id end end
H.PressNode(H.Tree().byID[deep])
check(StagedCount() == 0 and ns.WhyNot(H.Tree(), H.Tree().byID[deep]):find("more point", 1, true), "a talent further down says what it needs: " .. ns.WhyNot(H.Tree(), H.Tree().byID[deep]))
local lockWords = ns.Lock(H.Tree(), H.Tree().byID[deep])
check(lockWords and lockWords:find("^%d+ more$"), "a locked talent gets short words for its padlock: " .. tostring(lockWords))
check(ns.Lock(H.Tree(), H.Tree().byID[first]) == nil, "an open one has no padlock")
H.TakeNext(true)
local before = ns.char.lastSpent
RunAfters()
check(ns.char.lastSpent == before and not ns.char.respec, "placed points aren't noted as spent")
H.Learn()
check(commits == 1 and H.Learning(), "learn asks the game once")
H.Learn()
check(commits == 1, "and not again while it answers")
H.PressNode(H.Tree().byID[first])
check(StagedCount() == 5, "nothing is placed meanwhile")
Finish()
check(not H.Learning() and #H.placed == 0, "learned")
H.Refresh()
check(H.Tree().unspent == 0 and not H.Tree().staged, "none left")
RunAfters()

-- Stopped by moving.
POINTS = 2
H.Refresh()
H.TakeNext(false)
H.Learn()
Fire("CONFIG_COMMIT_FAILED", 101)
check(not H.Learning() and #H.placed == 1 and StagedCount() == 1, "stopped: the point is still placed")

-- Closed without learning: put back.
local said = #PRINTED
H.Close()
H.Frame().__scripts.OnHide(H.Frame())
check(StagedCount() == 0 and #H.placed == 0 and PRINTED[#PRINTED]:find("put back", 1, true) and #PRINTED == said + 1, "closed with a point placed: put back, and says so")
RunAfters()
check(not ns.char.respec, "which isn't a respec")

-- Not now.
H.Open()
changeOK = false
H.TakeNext(false)
check(StagedCount() == 0, "nothing placed where talents can't be changed")
changeOK = true

-- Two sets of talents.
SETS = 2
H.Refresh()
H.ShowGroup(2)
check(H.group == 2 and not H.Active() and H.picking, "the second set: only looked at, with its own build to pick")
H.PickBuild(ns.BUILDS.WARLOCK[1].id)
check(ns.BuildID(2) == ns.BUILDS.WARLOCK[1].id and ns.BuildID(1) == demo.id, "a build each")
H.TakeNext(false)
check(StagedCount() == 0, "nothing is placed in a set not in use")
H.UseSet()
check(ACTIVE == 2 and H.Active() and ns.ChosenBuild().id == ns.BUILDS.WARLOCK[1].id, "use this set changes to it")
check(#H.Sections() == 4, "LB and RB: three trees and the build")
check(H.GoTarget() and H.GoTarget().glyph, "a green button carries the controller's Y")
do
    local target = H.GoTarget()
    check(target.allowed ~= false, "Y never lands on a grayed-out button")
    local was = target.allowed
    target.allowed = false
    check(H.GoTarget() ~= target, "a grayed-out button is passed over")
    target.allowed = was
    -- The game's yellow pointer left up with no window open is put away.
    local hidden = false
    GamepadMode = { FrameControlsManager = { GetShownFrameCount = function() return 0 end } }
    SmartNavigation = { IsShown = function() return true end, GetAlpha = function() return 1 end, HideCursor = function() hidden = true end }
    local shown = H.Frame and H.Frame() and H.Frame():IsShown()
    if not shown then
        check(H.PointerLeftOver() and hidden, "a pointer left up after the window went is put away")
    end
    GamepadMode.FrameControlsManager.GetShownFrameCount = function() return 1 end
    hidden = false
    check(not H.PointerLeftOver() and not hidden, "while a game window is open the pointer is left alone")
    GamepadMode, SmartNavigation = nil, nil
end
do
    local bound = {}
    SetOverrideBindingClick = function(owner, _, key, name) bound[owner] = bound[owner] or {}; bound[owner][key] = name end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    GetBindingAction = function() return "CLICK SomeoneElse:LeftButton" end
    for _, f in ipairs(Frames()) do
        local s = f.__scripts
        if s.OnUpdate and s.OnEvent and s.OnHide then pcall(s.OnUpdate, f, 1) end
    end
    local y
    for _, keys in pairs(bound) do y = y or keys.PAD4 end
    check(y == "TalentMateHouseGo" and _G.TalentMateHouseGo, "when the game takes Y, it is bound back to the green button")
    SetOverrideBindingClick, ClearOverrideBindings, GetBindingAction = nil, nil, nil
end

-- Off: the small window beside the game's, as before.
SlashCmdList.TALENTMATE("window")
PlayerSpellsFrame.__shown = false
H.WatchGame()
PressN()
check(PlayerSpellsFrame:IsShown() and not Unseen() and not H.Wanted(), "/tmate window: the game's talent window is back")
do
    H.Frame():Hide()
    local hidden = false
    GamepadMode = { FrameControlsManager = { GetShownFrameCount = function() return 0 end } }
    SmartNavigation = { IsShown = function() return true end, GetAlpha = function() return 1 end, HideCursor = function() hidden = true end }
    check(H.PointerLeftOver() and hidden, "the game's pointer left up after the window went is put away")
    SmartNavigation.GetAlpha = function() return 0 end
    hidden = false
    check(not H.PointerLeftOver() and not hidden, "a pointer already put away is left alone")
    local let = nil
    GamepadMode.FrameControlsManager.shownFrames = { H.Frame() }
    GamepadMode.FrameControlsManager.FrameHidden = function(_, f) let = f end
    H.PointerLeftOver()
    check(let == H.Frame(), "the game still holding the closed window: it is let go")
    let = nil
    Fire("PLAYER_REGEN_ENABLED")
    check(let == H.Frame(), "closed in a fight: the game is told when the fight is over")
    GamepadMode, SmartNavigation = nil, nil
end
-- Copying another player's talents as a build of your own.
do
    -- Their talents: the first 14 points of the Wowhead Affliction build (this
    -- fake tree's rows are guessed from build levels and allow no more).
    local aff
    for _, build in ipairs(ns.BUILDS.WARLOCK) do if build.spec == "Affliction" and build.kind == "wowhead" then aff = build end end
    SET[3] = {}
    for i = 1, 14 do
        local talent = aff.points[i].talent
        for id, n in pairs(names) do if n == talent then SET[3][id] = (SET[3][id] or 0) + 1 end end
    end
    check(ns.CopyInspected() == nil, "nothing to copy without an inspected player's talents")
    local game = PlayerSpellsFrame
    local talents = CreateFrame("Frame")
    talents.GetConfigID = function() return 103 end
    talents.GetTalentTreeID = function() return 9 end
    local was = { game.TalentsFrame, game.inspectUnit, game.__shown }
    game.TalentsFrame, game.inspectUnit, game.__shown = talents, "target", true
    UNITS.target = { name = "Copycat" }
    local build = ns.CopyInspected()
    check(build and #build.points == 14 and build.spec == "Affliction" and build.kind == "mine" and build.name == "Copycat's Affliction",
        "their talents copied as a build of your own: " .. tostring(build and build.name))
    -- Learnable in that order: each row needs 5 points per row above it in that tree.
    local spent, row, ok = {}, {}, build.order == "rebuilt"
    for id, node in pairs(NODES) do row[names[id]] = node.row end
    for _, point in ipairs(build.points) do
        if (spent[point.tree] or 0) < (row[point.talent] - 1) * 5 then ok = false end
        spent[point.tree] = (spent[point.tree] or 0) + 1
    end
    check(ok and build.points[1].level == 10 and build.points[1].why ~= "", "in an order the game allows, with reasons: " .. build.order)
    local same = 0
    for i = 1, 14 do if build.points[i].talent == aff.points[i].talent then same = same + 1 end end
    check(same == 14, "in the same order as the build it came from: " .. same .. " of 14")
    check(ns.PickKind() == "mine" and #ns.PickList("WARLOCK") == 1 and ns.NextPickKind() == "wowhead", "the builds list shows Your builds, then back to Wowhead's")
    check(ns.FindBuild("WARLOCK", build.id) == build, "and it can be followed like any build")
    WatchInspect = ns.WatchInspect
    ns.WatchInspect()
    check(_G.TalentMateCopyButton and _G.TalentMateCopyButton:IsShown(), "a Copy to TalentMate button beside their talents")
    -- Y presses it with a controller (the D-pad stays in the game's window).
    do
        local bound = {}
        SetOverrideBindingClick = function(owner, _, key, name) bound[owner] = bound[owner] or {}; bound[owner][key] = name end
        ClearOverrideBindings = function(owner) bound[owner] = nil end
        InputUtil = { IsGamepadUIEnabled = function() return true end }
        local function Y() local y; for _, keys in pairs(bound) do y = y or keys.PAD4 end; return y end
        ns.WatchInspect(1)
        check(Y() == "TalentMateCopyGo" and _G.TalentMateCopyButton:GetText():find("Y Copy to TalentMate", 1, true),
            "inspecting your own class: Y is bound to Copy, and the button says so")
        local before = #ns.MyBuilds("WARLOCK")
        NOW = NOW + 5
        _G.TalentMateCopyGo.__scripts.OnClick(_G.TalentMateCopyGo)
        _G.TalentMateCopyGo.__scripts.OnClick(_G.TalentMateCopyGo)
        check(#ns.MyBuilds("WARLOCK") == before + 1, "Y copies them, once per press")
        IN_COMBAT = true
        Fire("PLAYER_REGEN_DISABLED")
        check(Y() == nil, "a fight: Y goes back to its usual job")
        IN_COMBAT = false
        local classWas = UnitClass
        UnitClass = function(unit) if unit == "target" then return "Mage", "MAGE", 8 end return classWas(unit) end
        ns.WatchInspect(1)
        check(Y() == nil and _G.TalentMateCopyButton:GetText() == "Copy to TalentMate", "another class: Y is left alone")
        UnitClass = classWas
        ns.WatchInspect(1)
        check(Y() == "TalentMateCopyGo", "your class again: bound again")
        local w = { game.__shown }
        game.__shown = false
        ns.WatchInspect(1)
        check(Y() == nil and not _G.TalentMateCopyButton:IsShown(), "their talents closed: the button and Y both go")
        game.__shown = w[1]
        ns.WatchInspect(1)
        SetOverrideBindingClick, ClearOverrideBindings, InputUtil = nil, nil, nil
    end
    for _ = 1, 3 do ns.CopyInspected() end
    check(#ns.MyBuilds("WARLOCK") == 3, "three of your own at most: the oldest makes room")
    SlashCmdList.TALENTMATE("forget 1")
    check(#ns.MyBuilds("WARLOCK") == 2, "/tmate forget removes one")
    ns.db.mine = nil
    check(ns.PickKind() == "wowhead", "none left: back to Wowhead's guides")
    -- Another class's talents can't be copied.
    talents.GetTalentTreeID = function() return 8 end
    check(ns.CopyInspected() == nil and #ns.MyBuilds("WARLOCK") == 0, "another class's talents aren't copied")
    game.TalentsFrame, game.inspectUnit, game.__shown = was[1], was[2], was[3]
    ns.WatchInspect()
    check(not _G.TalentMateCopyButton:IsShown(), "the button goes with their talents")
    SET[3] = nil
end

-- The big window's place is kept in the screen's units, so Size (which
-- changes its scale) doesn't move it.
do
    local f = H.Frame()
    f.scale = 1
    f.SetScale = function(self, v) self.scale = v end
    f.GetScale = function(self) return self.scale end
    f.GetPoint = function(self) local p = self.__point; return p[1], p[2], p[3], p[4], p[5] end
    UIParent.GetWidth, UIParent.GetHeight = function() return 1920 end, function() return 1080 end
    -- Saved before 1.8.0: the window's own units, no mark. Put back as it was.
    ns.db.houseSize = "roomy"
    ns.db.housePoint = { "TOPLEFT", "TOPLEFT", 100, -50 }
    H.Layout()
    local p = f.__point
    check(f.scale == 1.15 and p[1] == "TOPLEFT" and p[4] == 100 and p[5] == -50, "an old saved place is put back as it was")
    local saved = ns.db.housePoint
    check(saved.screen and math.abs(saved[3] - 115) < 0.01 and math.abs(saved[4] + 57.5) < 0.01, "and kept in the screen's units from then on")
    ns.db.houseSize = "compact"
    H.Layout()
    p = f.__point
    check(f.scale == 0.9 and math.abs(p[4] * 0.9 - 115) < 0.01 and math.abs(p[5] * 0.9 + 57.5) < 0.01, "a smaller size: the same place on screen")
    -- Dragged: saved times the scale.
    f:SetPoint("CENTER", UIParent, "CENTER", 20, 10)
    for _, child in ipairs(Frames()) do
        if child.__scripts.OnDragStop and child.__scripts.OnDragStart and child ~= ns.Window() then pcall(child.__scripts.OnDragStop, child) end
    end
    saved = ns.db.housePoint
    check(saved[1] == "CENTER" and math.abs(saved[3] - 18) < 0.01 and math.abs(saved[4] - 9) < 0.01 and saved.screen, "dragged: kept in the screen's units")
    ns.db.houseSize = "auto"
    H.Layout()
    UIParent.GetWidth, UIParent.GetHeight = nil, nil
end
-- The hint names what Y presses, and a long message moves it out of the way.
do
    InputUtil = { IsGamepadUIEnabled = function() return true end }
    H.Hint({ label = { GetText = function() return "Learn" end } })
    check(H.hintText:GetText() == "LBRB Next tree    Y Learn    B Close", "the hint says what Y presses: " .. H.hintText:GetText())
    H.hintText.GetStringWidth = function() return 300 end
    H.footer.GetStringWidth = function(self) return #(self:GetText() or "") * 7 end
    H.Say("Learned 2 points.")
    check(H.hintText:IsShown(), "a short message sits beside the hints")
    H.Say(string.rep("A long message that would be cut off. ", 4), true)
    check(not H.hintText:IsShown() and H.footer.__point[2] == H.foot, "a long one: the hints step aside and it gets the whole line")
    H.Say("")
    check(H.hintText:IsShown(), "and they come back with the next short one")
    H.hintText.GetStringWidth, H.footer.GetStringWidth = nil, nil
    InputUtil = nil
end

-- 1.8.1: Edit Mode is looked at by the window itself while it shows, not
-- by a watcher that runs all the time.
do
    H.Open()
    local f = H.Frame()
    local refreshed = 0
    local Refresh = H.Refresh
    H.Refresh = function(...) refreshed = refreshed + 1; return Refresh(...) end
    EditModeManagerFrame = CreateFrame("Frame"); EditModeManagerFrame:Hide()
    H.dirty = false
    f.__scripts.OnUpdate(f, 1)
    local before = refreshed
    EditModeManagerFrame:Show()
    f.__scripts.OnUpdate(f, 1)
    check(refreshed == before + 1, "Edit Mode opening redraws the open window (its buttons gray out)")
    f.__scripts.OnUpdate(f, 1)
    check(refreshed == before + 1, "and only once")
    EditModeManagerFrame:Hide()
    f.__scripts.OnUpdate(f, 1)
    check(refreshed == before + 2, "closing it redraws it again")
    H.Refresh, EditModeManagerFrame = Refresh, nil
    H.Close()
end

check(#(TalentMateDB.errorLog or {}) == 0, "no errors: " .. tostring(TalentMateDB.errorLog and TalentMateDB.errorLog[1] and (TalentMateDB.errorLog[1].text or TalentMateDB.errorLog[1].message or TalentMateDB.errorLog[1][1])))

-- 1.8.4: the talent's name stays on its tooltip (the game rebuilt the
-- tooltip from its own text, which starts at "Passive").
do
    local savedInfo, appended = C_TooltipInfo, false
    local lines = {}
    local savedText, savedLine, savedAppend = rawget(GameTooltip, "SetText"), rawget(GameTooltip, "AddLine"), rawget(GameTooltip, "AppendInfo")
    rawset(GameTooltip, "SetText", function(_, text) lines = { text } end)
    rawset(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
    rawset(GameTooltip, "AppendInfo", function() appended = true end)
    C_TooltipInfo = { GetTraitEntry = function() return { dataInstanceID = 7, lines = { { leftText = "Passive" }, { leftText = "Does a thing." } } } end }
    local button
    for _, frame in ipairs(FRAMES or {}) do if rawget(frame, "node") and frame.__scripts and frame.__scripts.OnEnter then button = frame; break end end
    if button then
        button.__scripts.OnEnter(button)
        check(lines[1] == button.node.name and lines[2] == "Passive" and not appended, "the name, then the game's words: " .. table.concat(lines, " / "))
    else
        error("no talent button found to test")
    end
    C_TooltipInfo = savedInfo
    rawset(GameTooltip, "SetText", savedText); rawset(GameTooltip, "AddLine", savedLine); rawset(GameTooltip, "AppendInfo", savedAppend)
end

-- 1.11.0: with a controller, a talent's words are on the strip along the
-- bottom of the window: nothing over the trees, nothing to press.
do
    local H, hints = ns.H, ns.PadHints
    local frame = H.Frame()
    local pad, realSize, visible, info, hide, why, lock = hints.PadUI, rawget(frame, "SetSize"), rawget(frame, "IsVisible"), C_TooltipInfo, rawget(GameTooltip, "SetOwner"), ns.WhyNot, ns.Lock
    local heights, opened = {}, 0
    rawset(frame, "SetSize", function(_, _, h) heights[#heights + 1] = h end)
    rawset(frame, "IsVisible", function() return true end)
    rawset(GameTooltip, "SetOwner", function() opened = opened + 1 end)
    hints.PadUI = function() return true end
    H.Layout()
    check(#heights == 2 and heights[2] - heights[1] == H.stripHeight and H.stripHeight > 90, "strip: the window grows by just the strip, the trees keep their height")
    local strip = frame.padStrip
    -- As wide as the real columns: about 50 letters a line, five lines high (counted on a photo of it).
    for _, column in ipairs(strip.columns) do
        rawset(column, "GetStringHeight", function(self)
            local rows = 0
            for line in ((self.__text or "") .. "\n"):gmatch("(.-)\n") do
                line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                rows = rows + math.max(1, math.ceil(#line / 50))
            end
            return rows * 14.6
        end)
    end
    local button
    for _, one in ipairs(FRAMES or {}) do if rawget(one, "node") and one.__scripts and one.__scripts.OnEnter then button = one; break end end
    local up = rawget(button, "GetParent")
    rawset(button, "GetParent", function() return frame end)
    rawset(button, "IsVisible", function() return true end)
    local function Said() local all = {} for _, c in ipairs(strip.columns) do all[#all + 1] = c.__text or "" end return table.concat(all, "\n") end
    local text = "Increases the maximum health and Mana of your Imp, Voidwalker, Succubus, Incubus, and Felhunter by 5%, and increases your maximum Mana by 5%."
    C_TooltipInfo = { GetTraitEntry = function() return { dataInstanceID = 9, lines = { { leftText = "Passive" }, { leftText = text } } } end }
    ns.WhyNot = function() return "Needs 4 more points in Demonology first." end
    ns.Lock = function() return true end
    button.__scripts.OnEnter(button)
    local said = Said()
    check(opened == 0 and said:find(button.node.name, 1, true) and said:find("increases your maximum Mana by 5%.", 1, true) and said:find("Rank ", 1, true),
        "strip: the talent's name, words and rank are there, and no tooltip opens")
    check(said:find("Locked: Needs 4 more points", 1, true) and strip.columns[1].__text:find("Locked", 1, true), "strip: why it's locked is with the name")
    check(not said:find("Passive", 1, true) and strip.columns[2].__text:find("Increases the maximum", 1, true), "strip: what it does has the second column to itself, without \"Passive\"")
    check(hints.DetailsWord(frame) == nil, "strip: all of it is there, so X has nothing to do")
    -- A rank taken, no points left (seen 28 Dec 2026: "Next rank:" was cut off
    -- from its text and the reason for it didn't fit).
    do
        local node = button.node
        local rank, max, realWhy, realLock = node.rank, node.max, ns.WhyNot, ns.Lock
        node.rank, node.max = 1, 5
        ns.WhyNot = function() return "No points to spend." end
        ns.Lock = function() return nil end
        C_TooltipInfo = { GetTraitEntry = function(_, r) return { dataInstanceID = 9, lines = { { leftText = "Passive" },
            { leftText = ("Increases all damage done by your Imp, Voidwalker, Succubus, Incubus, and Felhunter pets by %d%%."):format(r * 2) } } } end }
        button.__scripts.OnEnter(button)
        check(strip.columns[2].__text:find("Now:", 1, true) and strip.columns[2].__text:find("by 2%.", 1, true)
            and strip.columns[3].__text:find("Next rank:", 1, true) and strip.columns[3].__text:find("by 4%.", 1, true), "strip: now and the next rank, a column each: " .. Said())
        check(not Said():find("No points to spend", 1, true) and hints.DetailsWord(frame) == nil, "strip: nothing said twice, and all of it fits")
        node.rank, node.max, ns.WhyNot, ns.Lock = rank, max, realWhy, realLock
        C_TooltipInfo = { GetTraitEntry = function() return { dataInstanceID = 9, lines = { { leftText = "Passive" }, { leftText = text } } } end }
    end
    -- Soul Link, as the game words it (seen 28 Dec 2026: "Why your build takes
    -- it:" stood there with nothing after it).
    do
        local data = C_TooltipInfo
        ns.WhyNot = function() return "Needs 19 more points in Demonology first." end
        C_TooltipInfo = { GetTraitEntry = function() return { dataInstanceID = 9, lines = { { leftText = "40 Mana", rightText = "100 yd range" }, { leftText = "Instant" },
            { leftText = "When active, 30% of all damage taken by the caster is taken by your Imp, Voidwalker, Succubus, Incubus, or Felhunter Demon instead. In addition, both the Demon and the master will inflict 3% more damage. Lasts as long as the Demon is active." } } } end }
        button.__scripts.OnEnter(button)
        check(strip.columns[2].__text:find("40 Mana, 100 yd range, Instant", 1, true) and Said():find("as long as the Demon is active.", 1, true), "strip: mana, range and instant share a line")
        check(Said():find("Why your build takes it: %u") and hints.DetailsWord(frame) == nil, "strip: a long talent with its reason fits too: " .. Said())
        -- Far too long: a heading doesn't stay behind alone.
        local row = CreateFrame("Button", nil, frame)
        rawset(row, "GetParent", function() return frame end); rawset(row, "IsVisible", function() return true end)
        hints.Told(row, function(tip) tip:SetText("Name"); tip:Column(3); tip:AddLine("A heading:"); tip:AddLine(("many words "):rep(60)) end)
        check(not Said():find("A heading", 1, true), "strip: no heading with nothing under it")
        C_TooltipInfo = data
    end
    -- A very long one, in sentences over the columns.
    text = ("Your spells do a good deal more than they did before this one was taken. "):rep(5) .. "The end of it."
    button.__scripts.OnEnter(button)
    check(Said():find("The end of it.", 1, true), "strip: a long text goes over the columns to its end")
    -- Its words arrive a moment later.
    text = "Late words."
    for _, one in ipairs(FRAMES or {}) do
        local on = one.__scripts and one.__scripts.OnEvent
        if on and one.__events and one.__events.TOOLTIP_DATA_UPDATE then on(one, "TOOLTIP_DATA_UPDATE", 9) end
    end
    check(Said():find("Late words.", 1, true), "strip: words the game sends later are written too")
    heights = {}
    hints.PadUI = function() return false end
    H.Layout()
    check(#heights == 1 and H.stripHeight == 0 and not strip.__shown, "strip: with a mouse the window is as it was")
    hints.PadUI, C_TooltipInfo, ns.WhyNot, ns.Lock = pad, info, why, lock
    rawset(frame, "SetSize", realSize); rawset(frame, "IsVisible", visible); rawset(GameTooltip, "SetOwner", hide)
    rawset(button, "GetParent", up); rawset(button, "IsVisible", nil)
end

-- Long names and bigger text (Legion Go, 1 Jan 2027).
do
    local H = ns.H
    local function Label(text)
        return { text = text, SetText = function(self, to) self.text = to end, GetText = function(self) return self.text end,
            GetStringWidth = function(self) local most = 0; for line in self.text:gmatch("[^\n]+") do most = math.max(most, #line * 8) end return most end }
    end
    local function Head(name, spent) return { name = Label(name), spent = Label(spent), IsShown = function() return true end } end
    local heads = { Head("Elemental Combat", "0 points"), Head("Enhancement", "2 points") }
    H.FitHeads(heads, 220)
    check(heads[1].spent.text == "0" and heads[2].spent.text == "2", "a long tree name: all trees show just the number")
    heads = { Head("Arms", "0 points"), Head("Fury", "12 points") }
    H.FitHeads(heads, 220)
    check(heads[2].spent.text == "12 points", "short names keep the word")
    local split, parts = Label(""), { "Enhancement 2/34", "Restoration 0/5", "Elemental 0/12" }
    check(H.SplitText(split, parts, 300) == 2 and split:GetStringWidth() <= 300 and split.text:find("Elemental 0/12", 1, true), "three long trees take two lines: " .. split.text)
    check(H.SplitText(split, { "Arms 1/2", "Fury 1/2" }, 300) == 1, "short ones stay on one")
end
