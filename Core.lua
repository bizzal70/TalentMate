local addonName, ns = ...

-- TalentMate: pick a talent build for the class you're playing, made from
-- Forever community guides (Builds.lua), and see which talent to take with
-- each new point, and why.

local ACCOUNT_DEFAULTS = { minimapButton = true, minimapAngle = 2.2, autoShow = true, levelUpTell = true }

function ns.Print(text)
    print("|cffd9a066TalentMate|r: " .. tostring(text))
end

local function Refresh()
    if ns.RefreshWindow then ns.Try("RefreshWindow", ns.RefreshWindow) end
    if ns.UpdateMinimapButton then ns.Try("UpdateMinimapButton", ns.UpdateMinimapButton) end
end
ns.Refresh = Refresh

function ns.ChooseBuild(id)
    ns.char.build = id
    local build = ns.ChosenBuild()
    if build then
        local advice = ns.Now()
        ns.Print("Following " .. build.name .. ". Next: " .. ns.NextLine(advice))
    end
    Refresh()
end

-- Chat after a level up with a point to spend (and once at login).
local function TellNext(why)
    if not (ns.db.levelUpTell and ns.char.build) then return end
    local advice, build = ns.Now()
    if not (advice and advice.next and (advice.unspent or 0) > 0) then return end
    ns.Print(("%s: put it in %s Type /tmate for the plan."):format(why, ns.NextLine(advice)))
    if build and #advice.missing > 0 then
        ns.Print("Some of " .. build.name .. "'s talents aren't in your talent tree by that name: " .. table.concat(advice.missing, ", ")
            .. ". Type /tmate check to see them.")
    end
end

-- What the game reports, for a bug report or to check a build's names.
function ns.Scan()
    local talents = ns.ReadTalents()
    if not talents.source then
        ns.Print("This client didn't give TalentMate your talents.")
        return
    end
    local perTree = {}
    for _, entry in ipairs(talents.list) do
        local tree = entry.tree or "?"
        perTree[tree] = (perTree[tree] or 0) + 1
    end
    local parts = {}
    for tree, count in pairs(perTree) do parts[#parts + 1] = tree .. " " .. count end
    table.sort(parts)
    ns.Print(("Read %d talents (%s) from %s; %d points spent, %s to spend.")
        :format(#talents.list, table.concat(parts, ", "), talents.source, talents.spent, tostring(talents.unspent)))
    local names = {}
    for _, entry in ipairs(talents.list) do
        if entry.rank > 0 then names[#names + 1] = ("%s %d/%d"):format(entry.name, entry.rank, entry.max) end
    end
    if #names > 0 then ns.Print("Taken: " .. table.concat(names, ", ")) end
end

-- Builds' talent names the game doesn't have, for the class.
function ns.Check()
    local talents = ns.ReadTalents()
    if not talents.source then
        ns.Print("This client didn't give TalentMate your talents, so the builds can't be checked.")
        return
    end
    local builds = ns.BuildsFor(ns.Class())
    if #builds == 0 then ns.Print("There are no builds for your class yet.") return end
    for _, build in ipairs(builds) do
        local advice = ns.Advise(build, talents)
        if #advice.missing == 0 then
            ns.Print(build.name .. ": every talent found in your tree.")
        else
            ns.Print(build.name .. ": not found in your tree: " .. table.concat(advice.missing, ", ") .. ".")
        end
    end
end

SLASH_TALENTMATE1 = "/talentmate"
SLASH_TALENTMATE2 = "/tmate"
SlashCmdList.TALENTMATE = function(message)
    local command, rest = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" then
        ns.ToggleWindow()
    elseif command == "next" then
        local advice, build = ns.Now()
        if not build then ns.Print("Pick a build first: type /tmate.") return end
        ns.Print("Next point: " .. ns.NextLine(advice))
    elseif command == "build" then
        ns.char.build = nil
        ns.ShowWindow()
    elseif command == "scan" then
        ns.Scan()
    elseif command == "check" then
        ns.Check()
    elseif command == "auto" then
        ns.db.autoShow = not ns.db.autoShow
        ns.Print("Opening with your talent window is " .. (ns.db.autoShow and "on." or "off."))
    elseif command == "tell" then
        ns.db.levelUpTell = not ns.db.levelUpTell
        ns.Print("Saying your next talent when you level up is " .. (ns.db.levelUpTell and "on." or "off."))
    elseif command == "button" then
        ns.db.minimapButton = not ns.db.minimapButton
        ns.UpdateMinimapButton()
        ns.Print("Minimap button " .. (ns.db.minimapButton and "shown." or "hidden. /tmate button brings it back."))
    elseif command == "errors" then
        ns.ErrorCommand(rest)
    else
        ns.Print("/tmate - your build, the next talent to take and why")
        ns.Print("/tmate next - the next talent, in chat")
        ns.Print("/tmate build - pick a different build")
        ns.Print("/tmate auto - open with your talent window on/off")
        ns.Print("/tmate tell - say the next talent when you level up on/off")
        ns.Print("/tmate check - any talent in the builds your tree doesn't have")
        ns.Print("/tmate scan - what the game reports about your talents")
        ns.Print("/tmate button - show or hide the minimap button")
        ns.Print("/tmate errors - any errors TalentMate hit (copy for a bug report)")
    end
end

function TalentMate_OnAddonCompartmentClick()
    ns.ToggleWindow()
end

-- With the game's talent window: TalentMate opens beside it, and closes
-- with it if it opened that way. Watched, not hooked: nothing is attached
-- to Blizzard's frames (gamepad mode blocks addons that do).
local TALENT_FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
function ns.TalentFrameShown()
    for _, name in ipairs(TALENT_FRAMES) do
        local frame = _G[name]
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then return true end
    end
    return false
end

local watcher = CreateFrame("Frame")
local wasShown, sinceCheck = false, 0
watcher:SetScript("OnUpdate", function(_, elapsed)
    sinceCheck = sinceCheck + (elapsed or 0)
    if sinceCheck < 0.25 or not ns.db then return end
    sinceCheck = 0
    local shown = ns.TalentFrameShown()
    if shown and not wasShown and ns.db.autoShow and ns.char.build then
        ns.ShowWindow(true)
    elseif not shown and wasShown then
        ns.HideIfAutoOpened()
    end
    wasShown = shown
end)

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        TalentMateDB = type(TalentMateDB) == "table" and TalentMateDB or {}
        TalentMateCharDB = type(TalentMateCharDB) == "table" and TalentMateCharDB or {}
        ns.db, ns.char = TalentMateDB, TalentMateCharDB
        for key, value in pairs(ACCOUNT_DEFAULTS) do
            if ns.db[key] == nil then ns.db[key] = value end
        end
        self:UnregisterEvent("ADDON_LOADED")
        for _, name in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED",
                "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "SPELLS_CHANGED" }) do
            pcall(self.RegisterEvent, self, name)
        end
    elseif event == "PLAYER_LOGIN" then
        C_Timer.After(4, function()
            if not ns.char.build and #ns.BuildsFor(ns.Class()) > 0 and not ns.db.welcomed then
                ns.db.welcomed = true
                ns.Print("Pick a talent build for your class and TalentMate says which talent to take with each point, and why. Type /tmate.")
            end
            ns.Try("TellNext", TellNext, "You have a talent point to spend")
            Refresh()
        end)
    elseif event == "PLAYER_LEVEL_UP" then
        -- The new point arrives a moment after the level.
        C_Timer.After(1.5, function()
            ns.Try("TellNext", TellNext, "New talent point")
            Refresh()
        end)
    else
        C_Timer.After(0.2, Refresh)
    end
end)
