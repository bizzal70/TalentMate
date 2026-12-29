local _, ns = ...

-- "How to use": one short page, up to five steps, each a picture, what you
-- do and what happens then. It is a page of TalentMate's own window, in
-- place of the trees and the build, not a window of its own: this window
-- stands in for the game's talent window, so it stays open (and keeps the
-- controller) while the page is read. B, or Got it, goes back.
-- A new player gets it once by itself, the first time the window opens.

local H = ns.H
local ICON, WIDTH, MOST = 40, 760, 5

local page

-- The steps, as things are now.
function ns.HowToSteps()
    local steps = {}
    local function Step(icon, head, text)
        steps[#steps + 1] = { icon = "Interface\\Icons\\" .. icon, head = head, text = text }
    end
    Step("INV_Misc_Book_09", "Pick a build",
        "They're listed on the right, one for each talent tree. Change build swaps it whenever you like.")
    Step("INV_Misc_GroupLooking", "Your next talent says Next",
        "Look for the green word above it. On the right you see why it's a good pick.")
    Step("INV_Misc_Gear_01", "Place it, then Learn",
        "Place the next point puts it in for you. Nothing is final until you press Learn.")
    local tell, toast = ns.db.levelUpTell, ns.db.toast ~= false
    if tell or toast then
        Step("Achievement_General", "When you level up",
            (tell and toast and "A pop-up and a line in chat tell" or toast and "A pop-up tells" or "A line in chat tells")
            .. " you where the new point goes.")
    end
    Step("INV_Misc_Note_01", "Took something else?",
        "That's fine. TalentMate carries on with your build from where you are.")
    return steps
end

local function Height(text, least)
    local ok, height = pcall(text.GetStringHeight, text)
    return math.max(least, ok and tonumber(height) or 0)
end

local function Create()
    page = CreateFrame("Frame", nil, H.Frame())
    page:SetPoint("TOPLEFT", H.body)
    page:SetPoint("BOTTOMRIGHT", H.body)
    ns.Fill(page, 0.03, 0.03, 0.04, 1)
    ns.Outline(page, 0.3)
    local column = CreateFrame("Frame", nil, page)
    column:SetPoint("TOP", 0, -22)
    column:SetSize(WIDTH, 10)
    page.title = H.Text(column, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT")
    page.title:SetText("How to use TalentMate")
    page.steps = {}
    for index = 1, MOST do
        local line = { icon = column:CreateTexture(nil, "ARTWORK"), head = H.Text(column, "GameFontNormal"),
            text = H.Text(column, "GameFontHighlight") }
        line.icon:SetSize(ICON, ICON)
        line.text:SetWidth(WIDTH - ICON - 14)
        line.text:SetJustifyH("LEFT")
        line.text:SetWordWrap(true)
        page.steps[index] = line
    end
    page.back = H.Text(column, "GameFontDisable")
    page.back:SetWidth(WIDTH)
    page.back:SetJustifyH("LEFT")
    page.back:SetWordWrap(true)
    page.back:SetText("To see this again: How to use, at the top of the window.")
    -- Green, and first in line for Y while the page is up.
    page.done = H.Button(page, "Got it", 150, function() H.ShowHelp(false) end, "go")
    H.PadGlyph(page.done, 0)
    page.done:SetPoint("BOTTOM", 0, 18)
    page.done.padDoes = "Got it"
    page:Hide()
    H.helpPage = page
end

-- Shows the page in the window, or goes back to the trees.
function H.ShowHelp(on)
    if not H.Frame() then return end
    on = on and true or false
    if (H.help or false) == on then return end
    H.help = on
    if on then
        ns.db.howToDue = nil
        if not page then Create() end
        local steps, y = ns.HowToSteps(), -40
        for index, line in ipairs(page.steps) do
            local step = steps[index]
            line.icon:SetShown(step ~= nil)
            line.head:SetText(step and step.head or "")
            line.text:SetText(step and step.text or "")
            if step then
                line.icon:SetTexture(step.icon)
                line.icon:SetPoint("TOPLEFT", 0, y - 2)
                line.head:SetPoint("TOPLEFT", ICON + 14, y)
                local head = Height(line.head, 14) + 4
                line.text:SetPoint("TOPLEFT", ICON + 14, y - head)
                y = y - math.max(ICON + 4, head + Height(line.text, 14)) - 16
            end
        end
        page.back:SetPoint("TOPLEFT", 0, y - 4)
    end
    H.body:SetShown(not on)
    page:SetShown(on)
    if H.Frame():IsShown() then
        H.Refresh()
        H.MarkGo()
        H.PadRefresh(H.FirstTarget())
    end
end

-- /tmate how: in the window, or in chat where only the small one is used.
function ns.HowTo()
    if H.Wanted() then
        H.Open()
        H.ShowHelp(true)
        return
    end
    for _, step in ipairs(ns.HowToSteps()) do ns.Print(step.head .. ": " .. step.text) end
end
