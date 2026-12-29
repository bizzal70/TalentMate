local addonName, ns = ...

-- TalentMate: pick a talent build for the class you're playing, made from
-- Forever community guides (Builds.lua), and see which talent to take with
-- each new point, and why.

local ACCOUNT_DEFAULTS = { house = true, houseSize = "auto", minimapButton = true, minimapAngle = 2.2, autoShow = true, levelUpTell = true, toast = true }

function ns.Print(text)
    print("|cffd9a066TalentMate|r: " .. tostring(text))
end

local function Refresh()
    if ns.RefreshWindow then ns.Try("RefreshWindow", ns.RefreshWindow) end
    if ns.UpdateMinimapButton then ns.Try("UpdateMinimapButton", ns.UpdateMinimapButton) end
end
ns.Refresh = Refresh

function ns.ChooseBuild(id)
    ns.SetBuildID(id)
    local build = ns.ChosenBuild()
    if build then
        local advice = ns.Now()
        ns.Print("Following " .. build.name .. ". Next: " .. ns.NextLine(advice))
    end
    Refresh()
end

-- Chat after a level up with a point to spend (and once at login).
local function TellNext(why)
    if not (ns.db.levelUpTell and ns.BuildID()) then return end
    local advice, build = ns.Now()
    if not (advice and advice.next and (advice.unspent or 0) > 0) then return end
    ns.Print(("%s: put it in %s Type /tmate for the plan."):format(why, ns.NextLine(advice)))
    if ns.Toast then ns.Toast(why, advice.next) end
    if build and #advice.missing > 0 then
        ns.Print("Some of " .. build.name .. "'s talents aren't in your talent tree by that name: " .. table.concat(advice.missing, ", ")
            .. ". Type /tmate check to see them.")
    end
end

-- A respec: fewer points spent than last time (talents reset at a trainer,
-- or points given back). TalentMate starts the chosen build over from the
-- first point, for as many points as this level gives, and says so. A
-- switch between dual-spec talent sets is not a respec.
local settled = false
function ns.WatchRespec(event)
    if not (ns.char and settled) then return end
    -- Points placed but not learned (and put back) aren't a reset.
    if ns.HasStaged() then return end
    local talents = ns.ReadTalents()
    if not talents.source then return end
    local before = ns.char.lastSpent
    ns.char.lastSpent = talents.spent
    if event == "ACTIVE_TALENT_GROUP_CHANGED" or not before or talents.spent >= before then return end
    local level = tonumber(UnitLevel("player")) or 0
    local points = talents.unspent or 0
    ns.char.respec = { level = level, points = points }
    local build = ns.ChosenBuild()
    if build then
        ns.Print(("Your talents were reset: %d point%s to spend at level %d. Starting %s over from its first point; your build's order is in /tmate.")
            :format(points, points == 1 and "" or "s", level, build.name))
    else
        ns.Print(("Your talents were reset: %d point%s to spend at level %d. Pick a talent tree and TalentMate sets out where they go.")
            :format(points, points == 1 and "" or "s", level))
    end
    if ns.Toast then
        local advice = build and ns.Now()
        ns.Toast("Talents reset", advice and advice.next,
            build and ("Starting " .. build.name .. " over: " .. points .. " points to spend, in order.")
            or "Pick a talent tree and TalentMate sets out where your points go.")
    end
    if ns.ShowWindow then ns.ShowWindow() end
end
function ns.Settle()
    settled = true
    local talents = ns.ReadTalents()
    if talents.source then ns.char.lastSpent = talents.spent end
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

BINDING_HEADER_TALENTMATE = "TalentMate"
BINDING_NAME_TALENTMATE_TOGGLE = "Open or close TalentMate"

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
    elseif command == "how" or command == "howto" then
        ns.HowTo()
    elseif command == "build" then
        -- The builds list; the build you follow stays until you Choose another.
        ns.ChangeBuild()
    elseif command == "window" then
        ns.db.house = ns.db.house == false
        ns.Print(ns.db.house and "TalentMate's own talent window is on." or "The game's talent window is back, with TalentMate beside it.")
        if not ns.db.house and ns.H then ns.H.Close() end
    elseif command == "debug" then
        ns.Print(ns.H.Info())
    elseif command == "frames" then
        ns.FramesReport()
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
    elseif command == "toast" then
        ns.db.toast = ns.db.toast == false
        ns.Print("The pop-up when a talent point arrives is " .. (ns.db.toast and "on." or "off."))
    elseif command == "button" then
        ns.db.minimapButton = not ns.db.minimapButton
        ns.UpdateMinimapButton()
        ns.Print("Minimap button " .. (ns.db.minimapButton and "shown." or "hidden. /tmate button brings it back."))
    elseif command == "errors" then
        ns.ErrorCommand(rest)
    elseif command == "import" then
        -- The link as typed: its order code is case-sensitive.
        local link = (message or ""):match("^%s*%S+%s*(.-)%s*$")
        if link == "" then
            ns.Print("Paste a Wowhead WoW Forever talent calculator link after it: /tmate import <link>")
        else
            ns.ImportLink(link)
        end
    elseif command == "copy" then
        ns.CopyInspected()
    elseif command == "mine" then
        local list = ns.MyBuilds(ns.Class())
        if #list == 0 then ns.Print("No builds of your own yet. Inspect a player of your class, open their talents and press Copy to TalentMate (or /tmate copy).") end
        for index, build in ipairs(list) do
            ns.Print(("%d. %s (%d points, copied %s)"):format(index, build.name, #build.points, tostring(build.checked or "")))
        end
        if #list > 0 then ns.Print("/tmate forget <number> removes one.") end
    elseif command == "forget" then
        local build = ns.ForgetMine(ns.Class(), tonumber(rest) or 0)
        ns.Print(build and (build.name .. " removed.") or "No build of your own with that number: /tmate mine lists them.")
        Refresh()
    else
        ns.Print("/tmate - your build, the next talent to take and why")
        ns.Print("/tmate window - TalentMate's talent window, or the game's")
        ns.Print("/tmate next - the next talent, in chat")
        ns.Print("/tmate copy - copy the talents of a player you inspect (your class) as a build of your own")
        ns.Print("/tmate import <link> - a Wowhead WoW Forever talent calculator link as a build of your own")
        ns.Print("/tmate mine - your own builds; /tmate forget <number> removes one")
        ns.Print("/tmate build - pick a different build")
        ns.Print("/tmate auto - open with your talent window on/off")
        ns.Print("/tmate tell - say the next talent when you level up on/off")
        ns.Print("/tmate toast - the pop-up when a talent point arrives on/off")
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
-- Only the talents themselves: Forever's PlayerSpellsFrame also holds the
-- spellbook and professions, and TalentMate must not open with those. When
-- it can't tell which part is showing, it doesn't open by itself.
local function Visible(frame)
    return type(frame) == "table" and frame.IsVisible ~= nil and frame:IsVisible() == true
end
local TALENT_PARTS = { "TalentsFrame", "ClassTalentsFrame", "TalentFrame", "TalentsTab" }
local TALENT_ONLY = { "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
function ns.TalentFrameShown()
    local spells = _G.PlayerSpellsFrame
    if Visible(spells) then
        for _, key in ipairs(TALENT_PARTS) do
            if type(spells[key]) == "table" then return Visible(spells[key]) end
        end
    end
    for _, name in ipairs(TALENT_ONLY) do
        if Visible(_G[name]) then return true end
    end
    return false
end

-- /tmate frames: which parts of the game's spells window are showing, to
-- check the talent window is told apart from the spellbook.
function ns.FramesReport()
    local spells = _G.PlayerSpellsFrame
    if type(spells) ~= "table" then
        ns.Print("No PlayerSpellsFrame. Talent windows open: " .. tostring(ns.TalentFrameShown()))
        return
    end
    local parts = {}
    for key, value in pairs(spells) do
        if type(key) == "string" and type(value) == "table" and value.IsVisible and key:match("^%u") then
            parts[#parts + 1] = key .. (Visible(value) and " (showing)" or "")
        end
    end
    table.sort(parts)
    ns.Print("Spells window " .. (Visible(spells) and "open" or "closed") .. "; parts: " .. table.concat(parts, ", ")
        .. ". Talents showing: " .. tostring(ns.TalentFrameShown()) .. ".")
end

-- Four times a second, by the one watcher of the game's window (Talents.lua),
-- which only runs once that window has been loaded.
local wasShown, sinceCheck = false, 0
ns.WatchGameWindow("WatchTalentFrame", function(elapsed)
    sinceCheck = sinceCheck + (elapsed or 0)
    if sinceCheck < 0.25 or not ns.db then return end
    sinceCheck = 0
    local shown = ns.TalentFrameShown()
    if shown and not wasShown and ns.db.autoShow and ns.BuildID() then
        ns.ShowWindow(true)
    elseif not shown and wasShown then
        ns.HideIfAutoOpened()
    end
    wasShown = shown
end)

local talentPending, talentGroupChanged = false, false   -- a look at the talents is on its way
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        TalentMateDB = type(TalentMateDB) == "table" and TalentMateDB or { howToDue = true }    -- "How to use", once (HowTo.lua)
        TalentMateDB.debugLog, TalentMateDB.debugState = nil, nil   -- left by the test versions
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
        local ok, restored = ns.Try("Restore", ns.Restore)
        if ok and restored then
            ns.Print("Your build choice came back from TalentMate's backup copy (this character's saved data was empty).")
        end
        -- The backup of a deleted character's build choice goes.
        C_Timer.After(10, function()
            ns.AskAccount(function() ns.Try("KeepRoster", ns.KeepRoster, ns.db, "backup") end)
        end)
        C_Timer.After(4, function()
            ns.Settle()
            if not ns.BuildID() and #ns.BuildsFor(ns.Class()) > 0 and not ns.db.welcomed then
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
        -- These come in bursts (a learned point fires several, and
        -- SPELLS_CHANGED fires often): one look once they settle.
        if event == "ACTIVE_TALENT_GROUP_CHANGED" then talentGroupChanged = true end
        if talentPending then return end
        talentPending = true
        C_Timer.After(0.3, function()
            talentPending = false
            local seen = talentGroupChanged and "ACTIVE_TALENT_GROUP_CHANGED" or event
            talentGroupChanged = false
            ns.Try("WatchRespec", ns.WatchRespec, seen)
            Refresh()
        end)
    end
end)
