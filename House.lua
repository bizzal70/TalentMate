local addonName, ns = ...

-- The TalentMate window: stands in for the game's talent window. This file
-- is the window itself: its frame, the list and button pieces, its sizes,
-- the controller, and standing in for the game's window. HouseTree.lua draws
-- the trees, HousePlan.lua the build beside them.
--
-- The game's talent window isn't needed for learning talents, so the moment
-- it opens on your own talents it is closed and this one opened. It also holds
-- the spellbook and other players' talents: those stay the game's. Nothing of
-- it is hooked (that marks it as touched by an addon).

local H = {}
ns.H = H

H.WIDTH = 1120
local COMPACT = { name = "compact", row = 26, button = 26, height = 640, scale = 0.9 }
-- Auto with a controller: as big on screen as the game's own windows.
local NORMAL = { name = "normal", row = 32, button = 32, height = 660, scale = 0.95 }
local ROOMY = { name = "roomy", row = 34, button = 36, height = 670, scale = 1.15 }
H.HEAD, H.FOOT, H.PAD = 42, 30, 10
H.M = COMPACT

local BAR = 22               -- a list's scroll bar: wide enough for a thumb

local frame, footer, hintText, sizeButton
local layouts, buttons = {}, {}
local useGame = false        -- the game's window was asked for, this once
local concealed = false      -- the game's talent window drawn unseen
local TINY = 0.001
local padSeen = false        -- a controller was used this session

-- The look shared with the author's other addons.
local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.63, 0.40

function ns.Fill(frame, r, g, b, a, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

function ns.Outline(frame, alpha)
    local function Edge(point1, point2, isVertical)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, alpha)
        edge:SetPoint(point1)
        edge:SetPoint(point2)
        if isVertical then edge:SetWidth(1) else edge:SetHeight(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", false)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    Edge("TOPLEFT", "BOTTOMLEFT", true)
    Edge("TOPRIGHT", "BOTTOMRIGHT", true)
end

-- A label's drawn width, or nil when the game can't say yet.
function ns.TextWidth(label)
    local ok, width = pcall(label.GetStringWidth, label)
    return ok and type(width) == "number" and width > 0 and width or nil
end


function ns.Plural(count, word)
    return ("%d %s%s"):format(count, word, count == 1 and "" or "s")
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end
H.Call = Call

----------------------------------------------------------------------------
-- The pieces
----------------------------------------------------------------------------

-- A button. style: "go" (green, the main thing to do), "tab", or plain.
function H.Button(parent, text, width, onClick, style, template)
    local button = CreateFrame("Button", nil, parent, template)
    button.baseWidth = width
    button:SetSize(width, H.M.button)
    button.fill = ns.Fill(button, 0.16, 0.12, 0.08, 1)
    if style == "go" then button.fill:SetColorTexture(0.12, 0.32, 0.14, 1) end
    ns.Outline(button, 0.5)
    -- Strong enough to follow with a controller (the game lights the
    -- button it is on).
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0.3, 0.28)
    button.label = button:CreateFontString(nil, "OVERLAY", style == "go" and "GameFontNormalLarge" or "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button:SetScript(template and "PostClick" or "OnClick", function() ns.Try("press " .. text, onClick, button) end)
    function button:SetLabel(value)
        self.label:SetText(value)
        local needed = ns.TextWidth(self.label)
        local glyph = self.glyph and self.glyph:IsShown() and 32 or 0
        if needed and not self.fixed then self:SetWidth(math.max(self.baseWidth, math.ceil(needed + 20 + glyph))) end
    end
    function button:Allow(yes)
        self.allowed = yes and true or false
        self:SetEnabled(self.allowed)
        self:SetAlpha(yes and 1 or 0.4)
    end
    button:SetLabel(text)
    button.allowed = true
    buttons[#buttons + 1] = button
    return button
end

-- The controller's Y button, drawn on `button` left of its words: the game's
-- own picture of it when it has one, else a yellow Y in a round badge. Y
-- presses the green button showing it: of those on screen, the one with the
-- lowest rank (1 = the main thing to do there). Shown only with a controller.
local goButtons = {}
function H.PadGlyph(button, rank)
    local glyph = CreateFrame("Frame", nil, button)
    glyph:SetSize(26, 26)
    glyph:SetPoint("LEFT", 10, 0)
    local art = glyph:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    local atlas
    local util = InputIconTextureSetUtility
    if type(util) == "table" and type(util.GetNormalActiveInputIconButtonTexture) == "function" then
        for _, key in ipairs({ GAMEPAD_FACE_TOP or false, "PAD4" }) do
            if key and not atlas then
                local ok, found = pcall(util.GetNormalActiveInputIconButtonTexture, key)
                if ok and type(found) == "string" and found ~= "" then atlas = found end
            end
        end
    end
    local known = atlas and C_Texture and C_Texture.GetAtlasInfo and Call(C_Texture.GetAtlasInfo, atlas)
    if known and pcall(art.SetAtlas, art, atlas) then
        H.glyphFrom = "game: " .. atlas
    else
        art:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        art:SetVertexColor(0.98, 0.78, 0.12, 1)
        local ring = glyph:CreateTexture(nil, "BACKGROUND")
        ring:SetPoint("TOPLEFT", -2, 2)
        ring:SetPoint("BOTTOMRIGHT", 2, -2)
        ring:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        ring:SetVertexColor(0.05, 0.05, 0.05, 0.9)
        local letter = glyph:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        letter:SetPoint("CENTER", 0, 0)
        letter:SetText("Y")
        letter:SetTextColor(0.12, 0.09, 0.02)
        H.glyphFrom = "drawn"
    end
    glyph:Hide()
    glyph.art, glyph.atlas = art, known and atlas or nil
    button.glyph, button.yRank = glyph, rank or 1
    goButtons[#goButtons + 1] = button
end

-- The green button Y would press now: on screen and usable, lowest rank
-- (Place the next point, then Learn, then Use this set). A greyed-out one is
-- passed over, so Y never lands on a button that does nothing.
function H.GoTarget()
    local best
    for _, button in ipairs(goButtons) do
        if button:IsVisible() and button.allowed ~= false and (not best or button.yRank < best.yRank) then best = button end
    end
    return best
end

-- The Y picture on that button only; its words move over to make room.
function H.MarkGo()
    local target = H.PadUI() and H.GoTarget()
    for _, button in ipairs(goButtons) do
        local on = button == target
        -- The picture follows the controller in use.
        if on and button.glyph.atlas then
            local atlas = ns.PadHints.Atlas("Y")
            if atlas and atlas ~= button.glyph.atlas and pcall(button.glyph.art.SetAtlas, button.glyph.art, atlas) then button.glyph.atlas = atlas end
        end
        if button.glyphOn ~= on then
            button.glyphOn = on
            button.glyph:SetShown(on)
            button.label:ClearAllPoints()
            button.label:SetPoint("CENTER", on and 15 or 0, 0)
            button:SetLabel(button.label:GetText() or "")
        end
    end
    if H.Hint then H.Hint(target) end
end

function H.Text(parent, font, justify)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    label:SetJustifyH(justify or "LEFT")
    return label
end

function H.Box(parent, width, numeric, letters)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, H.M.button)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlight")
    box:SetTextInsets(8, 8, 0, 0)
    if numeric then box:SetNumeric(true); box:SetJustifyH("RIGHT") end
    if letters then box:SetMaxLetters(letters) end
    ns.Fill(box, 0.02, 0.02, 0.03, 1)
    ns.Outline(box, 0.5)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    if numeric then
        -- Typing over: a tap selects what's there.
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    end
    buttons[#buttons + 1] = box
    return box
end

-- A panel with a slightly lighter body.
function H.Panel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    ns.Fill(panel, 0.09, 0.08, 0.08, 0.9)
    ns.Outline(panel, 0.25)
    return panel
end

-- A list. columns = { { key, title, width, justify } } right of the name,
-- last one rightmost. fill(row, item) sets row.icon / row.name / row[key];
-- click(item, row), tip(item, row). Mouse wheel, a finger or the mouse
-- dragging the rows, and the game's controller navigation all scroll it.
function H.List(parent, options)
    local list = { items = {}, rows = {}, shown = 0 }
    local head = options.columns and not options.noHead and 24 or 0
    local box = H.Panel(parent)
    list.frame = box
    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", 1, -1 - head)
    scroll:SetPoint("BOTTOMRIGHT", -BAR, 1)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(10, 10)
    scroll:SetScrollChild(content)
    list.scroll, list.content = scroll, content

    list.heads = {}
    local x = -10
    for index = #(options.columns or {}), 1, -1 do
        local column = options.columns[index]
        column.x = x
        if head > 0 then
            local title = H.Text(box, "GameFontNormalSmall", column.justify or "RIGHT")
            title:SetPoint("TOPRIGHT", x - BAR, -7)
            title:SetWidth(column.width)
            title:SetWordWrap(false)
            title:SetText(column.title or "")
            list.heads[column.key] = title
        end
        x = x - column.width - 8
    end
    list.nameRight = x
    if head > 0 and options.nameTitle then
        local title = H.Text(box, "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 8, -7)
        title:SetText(options.nameTitle)
    end

    -- The scroll bar: grab its handle and slide, or press above or below it.
    local bar = CreateFrame("Frame", nil, box)
    bar:SetPoint("TOPRIGHT", -1, -1 - head)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetWidth(BAR - 3)
    bar:EnableMouse(true)
    bar:EnableMouseWheel(true)
    ns.Fill(bar, 0, 0, 0, 0.35)
    -- Nothing for the controller to stop on.
    if SmartNavigation_MarkFrameIgnored then pcall(SmartNavigation_MarkFrameIgnored, bar) end
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(BAR - 7)
    list.bar = bar
    local held, over = nil, false   -- held: how far down the handle it was grabbed
    local function Tint()
        thumb:SetColorTexture(0.85, 0.63, 0.40, held and 1 or (over and 0.85 or 0.6))
    end
    Tint()
    list.empty = H.Text(box, "GameFontHighlight", "CENTER")
    list.empty:SetPoint("TOPLEFT", 24, -44)
    list.empty:SetPoint("TOPRIGHT", -24, -44)
    list.empty:SetTextColor(0.7, 0.7, 0.7)

    local function Range()
        return math.max(0, (tonumber(list.total) or 0) - (tonumber(scroll:GetHeight()) or 0))
    end
    local function PlaceThumb()
        local range, view = Range(), tonumber(scroll:GetHeight()) or 1
        bar:SetShown(range > 0)
        if range > 0 then
            local size = math.max(44, view * view / (view + range))
            local at = (tonumber(list.at) or 0) / range * (view - size)
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", bar, "TOP", 0, -at)
            list.thumbSize, list.thumbAt = size, at
        end
    end
    -- The controller's cursor came to `row`: scroll it into sight, with a
    -- row to spare above and below.
    function list:Reveal(row)
        local height, view = tonumber(row:GetHeight()) or 0, tonumber(scroll:GetHeight()) or 0
        if height <= 0 or view <= 0 then return end
        local top, at = (row.padIndex - 1) * height, tonumber(self.at) or 0
        if top - height < at then self:ScrollTo(top - height)
        elseif top + 2 * height > at + view then self:ScrollTo(top + 2 * height - view) end
    end
    function list:ScrollTo(offset)
        self.at = math.max(0, math.min(Range(), offset or 0))
        scroll:SetVerticalScroll(self.at)
        PlaceThumb()
    end
    scroll:SetScript("OnMouseWheel", function(_, delta)
        list:ScrollTo((list.at or 0) - delta * H.M.row * 2)
    end)
    -- The game's controller navigation scrolls by itself: keep up with it.
    scroll:SetScript("OnVerticalScroll", function(_, offset)
        if type(offset) == "number" then list.at = offset; PlaceThumb() end
    end)
    scroll:SetScript("OnSizeChanged", function() list:Refresh() end)

    bar:SetScript("OnMouseWheel", function(_, delta) list:ScrollTo((list.at or 0) - delta * H.M.row * 2) end)
    -- How far down the bar the pointer is.
    local function Pointer()
        local _, y = GetCursorPosition()
        local top = tonumber(bar:GetTop())
        return top and top - y / (bar:GetEffectiveScale() or 1)
    end
    local function SlideTo(at)
        local room = (tonumber(scroll:GetHeight()) or 1) - (list.thumbSize or 44)
        if room > 0 then list:ScrollTo(at / room * Range()) end
    end
    local function Let() held = nil; bar:SetScript("OnUpdate", nil); Tint() end
    bar:SetScript("OnMouseDown", function(_, button)
        local at = button == "LeftButton" and Range() > 0 and Pointer()
        if not at then return end
        local from, size = list.thumbAt or 0, list.thumbSize or 44
        if at >= from and at <= from + size then
            held = at - from
        else
            -- Off the handle: bring its middle here and hold it there.
            held = size / 2
            SlideTo(at - held)
        end
        Tint()
        bar:SetScript("OnUpdate", function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then Let(); return end
            local now = Pointer()
            if now and held then SlideTo(now - held) end
        end)
    end)
    bar:SetScript("OnMouseUp", Let)
    bar:SetScript("OnHide", Let)
    bar:SetScript("OnEnter", function() over = true; Tint() end)
    bar:SetScript("OnLeave", function() over = false; Tint() end)

    local dragFrom, dragAt
    local drag = CreateFrame("Frame", nil, box)
    drag:Hide()
    drag:SetScript("OnUpdate", function(self)
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self:Hide(); return end
        local _, y = GetCursorPosition()
        local scale = scroll:GetEffectiveScale() or 1
        list:ScrollTo(dragAt + (y - dragFrom) / scale)
    end)
    local function StartDrag()
        local _, y = GetCursorPosition()
        dragFrom, dragAt = y, list.at or 0
        drag:Show()
    end
    local function StopDrag() drag:Hide() end

    local function MakeRow(index)
        local row = CreateFrame("Button", nil, content)
        row.stripe = ns.Fill(row, 1, 1, 1, index % 2 == 0 and 0.035 or 0)
        row.chosen = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.chosen:SetAllPoints()
        row.chosen:SetColorTexture(0.85, 0.63, 0.40, 0.25)
        local hover = row:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 0.82, 0.3, 0.20)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("LEFT", 5, 0)
        row.name = H.Text(row, "GameFontHighlight")
        row.name:SetWordWrap(false)
        row.name:SetPoint("LEFT", options.icon and 10 or 8, 0)
        row.name:SetPoint("RIGHT", row, "RIGHT", list.nameRight, 0)
        for _, column in ipairs(options.columns or {}) do
            local text = H.Text(row, column.font or "GameFontHighlight", column.justify or "RIGHT")
            text:SetPoint("RIGHT", column.x, 0)
            text:SetWidth(column.width)
            text:SetWordWrap(false)
            row[column.key] = text
        end
        row:RegisterForDrag("LeftButton")
        row:SetScript("OnDragStart", StartDrag)
        row:SetScript("OnDragStop", StopDrag)
        row:SetScript("OnClick", function(self)
            if self.more then list.shown = list.shown + 60; list:Refresh(); H.PadRefresh()
            elseif self.item and not self.item.head and options.click then ns.Try("row", options.click, self.item, self) end
        end)
        row:SetScript("OnEnter", function(self)
            if self.item and not self.item.head and options.tip then ns.Try("tip", options.tip, self.item, self) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- For the controller: which list and where in it.
        row.padList, row.padIndex = list, index
        list.rows[index] = row
        return row
    end

    function list:Refresh()
        local height, width = H.M.row, math.max(10, (tonumber(scroll:GetWidth()) or 10))
        local count = math.min(#self.items, math.max(60, self.shown))
        local more = #self.items > count
        local rows = count + (more and 1 or 0)
        for index = 1, math.max(rows, #self.rows) do
            local row = self.rows[index]
            if index <= rows then
                row = row or MakeRow(index)
                row:SetSize(width, height)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(index - 1) * height)
                row.icon:SetSize(height - 8, height - 8)
                row.more = index > count
                row.item = not row.more and self.items[index] or nil
                -- A heading among the items: { head = "its words" }.
                local head = row.item and row.item.head
                row:SetEnabled(not head)
                -- The game's controller cursor would stop on a heading too.
                if (row.padSkip or false) ~= (head ~= nil) then
                    row.padSkip = head ~= nil
                    local mark = _G[head and "SmartNavigation_MarkFrameIgnored" or "SmartNavigation_ClearIgnoreStatus"]
                    if mark then pcall(mark, row) end
                end
                row.icon:SetShown((options.icon and not row.more and not head) and true or false)
                row.name:ClearAllPoints()
                row.name:SetPoint("LEFT", (options.icon and not head) and height or 8, 0)
                row.name:SetPoint("RIGHT", row, "RIGHT", self.nameRight, 0)
                for _, column in ipairs(options.columns or {}) do row[column.key]:SetText("") end
                if row.more then
                    row.name:SetText(("Show more (%d)"):format(#self.items - count))
                    row.name:SetTextColor(1, 0.82, 0.3)
                    row.chosen:Hide()
                elseif head then
                    row.name:SetText(head)
                    row.name:SetTextColor(1, 0.82, 0.3)
                    row.chosen:Hide()
                else
                    row.name:SetTextColor(1, 1, 1)
                    row.icon:SetDesaturated(false)
                    options.fill(row, row.item)
                    row.chosen:SetShown((options.chosen and options.chosen(row.item)) and true or false)
                end
                row:Show()
            elseif row then
                row:Hide()
                row.item = nil
            end
        end
        self.total = rows * height
        content:SetSize(width, math.max(1, self.total))
        self:ScrollTo(self.at)
    end
    function list:SetItems(items, message, keep)
        self.items = items
        if not keep then self.at, self.shown = 0, 0 end
        self.empty:SetText(message or "")
        self.empty:SetShown(#items == 0)
        self:Refresh()
    end
    layouts[#layouts + 1] = function() list:Refresh() end
    return list
end

-- Beside the window, or over `at` where there is no room.
function H.Tip(owner, fill, at)
    -- With a controller: on the strip along the bottom, over nothing.
    if ns.PadHints.Told(owner, fill) then GameTooltip:Hide(); return end
    -- With a controller: beside the window, by the row, or not until X.
    local placed = ns.PadHints.Own(owner)
    if placed == false then return end
    -- Beside the window where there is room (it would cover what it is
    -- about), with the top level with what it is for.
    local right = frame and tonumber(frame:GetRight())
    local scale = frame and (tonumber(frame:GetEffectiveScale()) or 1) / (tonumber(UIParent:GetEffectiveScale()) or 1) or 1
    local top, ownTop = frame and tonumber(frame:GetTop()), tonumber(owner:GetTop())
    if placed then   -- in its place already
    elseif right and top and ownTop and (tonumber(UIParent:GetWidth()) or 0) - right * scale > 300 then
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, (ownTop - top) * scale)
    elseif at then
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPLEFT", at, "TOPLEFT", 4, -4)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    end
    pcall(fill, GameTooltip)
    GameTooltip:Show()
    ns.PadHints.Settle()
end

-- The line at the bottom: what just happened, or what went wrong.
function H.Say(text, bad)
    if not footer then return end
    footer:SetText(text or "")
    footer:SetTextColor(bad and 1 or 0.55, bad and 0.4 or 0.9, bad and 0.35 or 0.55)
    H.FitFooter()
end

local function TextWidth(label)
    for _, method in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        if label[method] then
            local ok, width = pcall(label[method], label)
            if ok and type(width) == "number" then return width end
        end
    end
    return 0
end

-- The footer is one line. A message too long to sit beside the button hints
-- would be cut off, so the hints step aside while it shows and come back
-- with the next message that fits (or an empty one).
function H.FitFooter()
    if not (footer and hintText and H.foot) then return end
    local message = footer:GetText() or ""
    local room = H.WIDTH - 2 - 12 - 12 - 12 - TextWidth(hintText)
    local fits = message == "" or TextWidth(footer) <= room
    if fits == hintText:IsShown() and H.footFits ~= nil then return end
    H.footFits = fits
    hintText:SetShown(fits)
    footer:ClearAllPoints()
    footer:SetPoint("LEFT", 12, 0)
    if fits then footer:SetPoint("RIGHT", hintText, "LEFT", -12, 0) else footer:SetPoint("RIGHT", H.foot, "RIGHT", -12, 0) end
end

-- The button hints at the bottom right. With a controller, Y names the
-- green button it presses now (Place the next point, Learn, Use this set).
function H.Hint(target)
    if not hintText then return end
    local text
    if H.PadUI() then
        -- What each button does right now (a talent says "Place a point").
        local line = frame and ns.PadHints.Line(frame, { front = not H.help and "{LB}{RB} Next tree" or nil, go = target or nil,
            close = H.WouldStepBack() and "Back" or "Close" })
        text = line and ns.PadHints.Fill(line, 24) or ""
    else
        text = H.help and "" or "Click: place a point   Right-click: put it back"
    end
    if hintText.words == text then return end
    hintText.words = text
    hintText:SetText(text)
    H.footFits = nil
    H.FitFooter()
end

----------------------------------------------------------------------------
-- The controller
----------------------------------------------------------------------------

function H.PadUI()
    return InputUtil and InputUtil.IsGamepadUIEnabled and Call(InputUtil.IsGamepadUIEnabled) and true or false
end

local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end
local function Manager()
    return type(GamepadMode) == "table" and GamepadMode.FrameControlsManager or nil
end

local padOwner = CreateFrame("Frame")
local registered = false
H.padLog = "not tried"

local function PadKeys(on)
    if not (SetOverrideBindingClick and ClearOverrideBindings) or Fighting() then return end
    ClearOverrideBindings(padOwner)
    if on then
        SetOverrideBindingClick(padOwner, true, "PADLSHOULDER", "TalentMateHousePrev")
        SetOverrideBindingClick(padOwner, true, "PADRSHOULDER", "TalentMateHouseNext")
    end
end

-- The game's cursor only looks 45 degrees either side of the way pressed.
-- These buttons look almost all the way round, and the nearest wins.
function H.PadWide(...)
    if not (SmartNavigation_SetDirectionBufferThreshold and type(SMART_NAV_INPUT_DIRECTION) == "table") then return end
    for i = 1, select("#", ...) do
        local button = select(i, ...)
        if button then pcall(SmartNavigation_SetDirectionBufferThreshold, button, SMART_NAV_INPUT_DIRECTION.DOWN, 86) end
    end
end

function H.PadAttach()
    if not (frame and frame:IsShown()) or Fighting() then return end
    PadKeys(true)
    if not H.PadUI() then H.padLog = "keyboard and mouse"; return end
    local manager = Manager()
    if not (manager and manager.FrameShown and manager.FrameHidden) then H.padLog = "no manager"; return end
    local ok, err = pcall(function()
        local game = _G.PlayerSpellsFrame
        if concealed and game then manager:FrameHidden(game) end
        manager:FrameShown(frame)
    end)
    registered = ok
    H.padLog = ok and "registered" or ("failed: " .. tostring(err))
    H.PadWide(H.howButton, H.sizeButton, H.gameButton, H.closeButton, H.groupButtons[1], H.groupButtons[2], H.useButton)
    H.PadRefresh(H.FirstTarget())
end

function H.PadDetach()
    PadKeys(false)
    local manager = Manager()
    if registered and manager and not Fighting() then pcall(manager.FrameHidden, manager, frame) end
    registered = false
    -- The game's yellow pointer could stay up after the window went, holding
    -- the stick and D-pad until the screen was tapped. With no window of the
    -- game's left open, it is put away with the game's own HideCursor.
    if C_Timer and C_Timer.After then C_Timer.After(0.2, function() H.PointerLeftOver() end) end
end

function H.PointerLeftOver()
    if Fighting() or (frame and frame:IsShown()) then return false end
    local manager, nav = Manager(), SmartNavigation
    -- The game can still count this window as open after it has gone (seen
    -- 4 Dec 2026), which keeps its buttons and pointer: let go of it again.
    if manager and frame and manager.FrameHidden and type(manager.shownFrames) == "table" then
        for _, held in ipairs(manager.shownFrames) do
            if held == frame then pcall(manager.FrameHidden, manager, frame); break end
        end
    end
    if not (manager and type(nav) == "table" and nav.HideCursor and nav.IsShown and nav.GetAlpha) then return false end
    local ok, count = pcall(manager.GetShownFrameCount, manager)
    if not ok or count ~= 0 then return false end
    local okShown, shown = pcall(nav.IsShown, nav)
    local okAlpha, alpha = pcall(nav.GetAlpha, nav)
    if not (okShown and shown and okAlpha and type(alpha) == "number" and alpha > 0.5) then return false end
    pcall(nav.HideCursor, nav)
    return true
end

-- After what's on the window changes: let the game's navigation look again,
-- and start it on `target` when given.
function H.PadRefresh(target)
    if not registered or not SmartNavigation or Fighting() or not (C_Timer and C_Timer.After) then return end
    C_Timer.After(0, function()
        if not (registered and frame:IsShown()) then return end
        pcall(SmartNavigation.RefreshButtonGroups, SmartNavigation, frame)
        if target and SmartNavigation.SetTargetButtonForFrame and target:IsVisible() then
            pcall(SmartNavigation.SetTargetButtonForFrame, SmartNavigation, frame, target)
        end
    end)
end

-- LB and RB: from tree to tree, then the build.
local section = 1
local function Step(by)
    if H.help then return end      -- How to use is up: no trees to go to
    local stops = H.Sections()
    if #stops == 0 then return end
    section = (section - 1 + by) % #stops + 1
    H.PadRefresh(stops[section])
end

----------------------------------------------------------------------------
-- The window
----------------------------------------------------------------------------

H.groupButtons = {}

local function Roomy()
    local size = ns.db.houseSize
    if size == "roomy" then return ROOMY elseif size == "compact" then return COMPACT end
    return (padSeen or H.PadUI()) and NORMAL or COMPACT
end

local SIZE_LABEL = { auto = "Size: auto", compact = "Size: small", roomy = "Size: large" }
local Place   -- below

function H.Layout()
    if not frame then return end
    local M = Roomy()
    H.M = M
    frame:SetSize(H.WIDTH, M.height)
    local scale = M.scale
    local ok, w, h = pcall(function() return UIParent:GetWidth(), UIParent:GetHeight() end)
    if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
        scale = math.min(scale, w * 0.96 / H.WIDTH, h * 0.94 / M.height)
    end
    -- With a controller: taller, with a strip that says what the cursor is on.
    -- The trees and the build keep their height.
    H.stripHeight = ns.PadHints.StripHeight(frame)
    if H.stripHeight > 0 then
        local tall = M.height + H.stripHeight
        frame:SetSize(H.WIDTH, tall)
        if ok and type(h) == "number" and h > 0 then scale = math.min(scale, h * 0.94 / tall) end
    end
    if H.body then H.body:SetPoint("BOTTOMRIGHT", -H.PAD, H.FOOT + 4 + H.stripHeight) end
    pcall(frame.SetScale, frame, scale)
    for _, button in ipairs(buttons) do button:SetHeight(button.tall and M.button + 10 or M.button) end
    H.MarkGo()
    for _, layout in ipairs(layouts) do ns.Try("layout", layout, M) end
    if sizeButton then sizeButton:SetLabel(SIZE_LABEL[ns.db.houseSize] or SIZE_LABEL.auto) end
    H.Hint(H.PadUI() and H.GoTarget())
    -- A new scale: put it back where it was saved, in the screen's units.
    Place()
end
function H.OnLayout(fn) layouts[#layouts + 1] = fn end
function H.IsRoomy() return H.M ~= COMPACT end
function H.Frame() return frame end
function H.Current() return frame and frame:IsShown() and (H.picking and "builds" or "plan") or nil end

local function Scale()
    local ok, scale = pcall(frame.GetScale, frame)
    if not ok or type(scale) ~= "number" or scale <= 0 then return 1 end
    return scale
end

-- Where the window was left is kept in the screen's units (the window's
-- own x and y times its scale), so it stays put when Size changes the scale.
function Place()
    frame:ClearAllPoints()
    local saved = ns.db.housePoint
    if type(saved) == "table" and type(saved[1]) == "string" then
        local scale = Scale()
        local relative = type(saved[2]) == "string" and saved[2] or saved[1]
        local x, y = tonumber(saved[3]) or 0, tonumber(saved[4]) or 0
        if not saved.screen then
            -- Kept before 1.8.0 in the window's own units: put back as it
            -- was, and kept in the screen's units from now on.
            frame:SetPoint(saved[1], UIParent, relative, x, y)
            ns.db.housePoint = { saved[1], relative, x * scale, y * scale, screen = true }
            return
        end
        frame:SetPoint(saved[1], UIParent, relative, x / scale, y / scale)
    elseif H.PadUI() then
        frame:SetPoint("TOP", 0, -16)
    else
        frame:SetPoint("CENTER", 0, 30)
    end
end

-- B, or Back: out of what is open, else away. True: dealt with.
function H.Back()
    if H.help then H.ShowHelp(false) return true end
    if H.picking and ns.ChosenBuild(H.group) then
        H.picking = false
        H.Refresh()
        H.PadRefresh(H.FirstTarget())
        return true
    end
    H.Close()
    return true
end

function H.Close()
    if frame then frame:Hide() end
end

-- B steps back rather than closing (out of How to use, or the builds list).
function H.WouldStepBack()
    return (H.help or H.picking and ns.ChosenBuild(H.group)) and true or false
end

-- The game's talent window is open (seen or not).
function H.GameUp()
    local game = _G.PlayerSpellsFrame
    return game and game:IsShown() and true or false
end

-- Points the secure X and B at the game's own X. Out of fights only (the
-- game allows no changes to secure buttons then); the game's window loads
-- the first time it is asked for, so this runs again then.
function H.ArmClose()
    if InCombatLockdown and InCombatLockdown() then return end
    local game = _G.PlayerSpellsFrame
    local x = game and game.CloseButton
    for _, button in ipairs(H.closers or {}) do
        button:SetAttribute("clickbutton", x)
        if button ~= _G.TalentMateHouseBack then button:SetAttribute("type", x and "click" or nil) end
    end
end

function H.Tell(button, title, words)
    button:SetScript("OnEnter", function(self) H.Tip(self, function(tip)
        tip:SetText(title)
        if words then tip:AddLine(words, 0.8, 0.8, 0.8, true) end
    end) end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Create()
    frame = CreateFrame("Frame", "TalentMateHouse", UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()
    ns.Fill(frame, 0.05, 0.05, 0.06, 1)
    ns.Outline(frame, 0.6)
    frame.SmartNavigationCloseHandler = function() return H.Back() end
    if H.Pad then H.Pad.Follow(frame) end
    tinsert(UISpecialFrames, "TalentMateHouse")

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(H.HEAD)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        if point and type(x) == "number" and type(y) == "number" then
            local scale = Scale()
            ns.db.housePoint = { point, relativePoint or point, x * scale, y * scale, screen = true }
        end
    end)
    ns.Fill(header, 0.16, 0.12, 0.08, 1)
    local title = H.Text(header, "GameFontNormalLarge")
    title:SetPoint("LEFT", 12, 0)
    title:SetText("Talents")
    H.title = title
    for group = 1, 2 do
        local button = H.Button(header, group == 1 and "First set" or "Second set", 92, function() H.ShowGroup(group) end, "tab")
        button:SetPoint("LEFT", group == 1 and title or H.groupButtons[1], "RIGHT", group == 1 and 16 or 6, 0)
        H.Tell(button, group == 1 and "Your first set of talents" or "Your second set of talents",
            "Looking at a set doesn't change to it. Use this set does.")
        H.groupButtons[group] = button
    end
    H.useButton = H.Button(header, "Use this set", 100, function() H.UseSet() end, "go")
    H.PadGlyph(H.useButton, 3)
    H.useButton:SetPoint("LEFT", H.groupButtons[2], "RIGHT", 6, 0)
    H.findLabel = H.Text(header, "GameFontNormal")
    H.findLabel:SetText("Find")
    H.find = H.Box(header, 130, false, 30)
    H.find:SetPoint("LEFT", H.findLabel, "RIGHT", 8, 0)
    H.find:SetScript("OnTextChanged", function() H.dirty = true end)

    local close = H.Button(header, "X", 36, function() H.Close() end, nil, "SecureActionButtonTemplate")
    close:RegisterForClicks("AnyUp")
    H.closers = H.closers or {}
    table.insert(H.closers, close)
    close:SetPoint("RIGHT", -6, 0)
    H.Tell(close, "Close")
    local game = H.Button(header, "Game's window", 100, function() H.UseGame() end)
    game:SetPoint("RIGHT", close, "LEFT", -6, 0)
    H.Tell(game, "The game's own talent window", "Shows the game's own talent window instead, until it closes. /tmate window keeps it.")
    sizeButton = H.Button(header, "Size: auto", 90, function()
        ns.db.houseSize = ({ auto = "roomy", roomy = "compact", compact = "auto" })[ns.db.houseSize or "auto"]
        H.Layout()
        H.Refresh()
        H.PadRefresh()
    end)
    sizeButton:SetPoint("RIGHT", game, "LEFT", -6, 0)
    H.Tell(sizeButton, "How big the window is", "Auto is larger with a controller. Pick large for a touchscreen.")
    local how = H.Button(header, "How to use", 96, function() H.ShowHelp(not H.help) end)
    how:SetPoint("RIGHT", sizeButton, "LEFT", -6, 0)
    H.Tell(how, "How to use", "One short page: what to do here, step by step.")
    H.howButton = how
    H.sizeButton, H.gameButton, H.closeButton = sizeButton, game, close

    local foot = CreateFrame("Frame", nil, frame)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(H.FOOT)
    ns.Fill(foot, 0.10, 0.08, 0.06, 1)
    hintText = H.Text(foot, "GameFontHighlightSmall", "RIGHT")
    hintText:SetPoint("RIGHT", -12, 0)
    footer = H.Text(foot, "GameFontHighlight")
    footer:SetPoint("LEFT", 12, 0)
    footer:SetPoint("RIGHT", hintText, "LEFT", -12, 0)
    footer:SetWordWrap(false)
    -- Reading a talent is what this window is for: always in sight, below.
    ns.PadHints.Strip(frame, H.FOOT + 4, function() H.Layout() end)
    ns.PadHints.Watch(frame, function() H.Hint(H.PadUI() and H.GoTarget()) end)
    H.foot, H.footer, H.hintText = foot, footer, hintText

    -- LB and RB press these; they are never on screen.
    for name, by in pairs({ TalentMateHousePrev = -1, TalentMateHouseNext = 1 }) do
        local button = CreateFrame("Button", name, UIParent)
        button:EnableMouse(false)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", function() if frame:IsShown() then Step(by) end end)
    end

    -- B closes the window (or steps back). It is bound to B whenever this
    -- window is open, as Y is: the game's own B would only close this one and
    -- leave the game's talent window open, unseen, behind it.
    -- B is a secure button that presses the game's own X (see H.ArmClose):
    -- that is exactly what the game's B does in its talent window, and done
    -- this way it is the player's press, not the addon's, so the game's
    -- window closes cleanly and this one follows it (WatchGame). Stepping
    -- back, or with the game's window not open, B does only this window's part.
    local backOwner = CreateFrame("Frame")
    local function BindBack(want)
        if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
        if InCombatLockdown and InCombatLockdown() then return end
        if want then
            local ok, action = pcall(GetBindingAction, "PAD2", true)
            if ok and action == "CLICK TalentMateHouseBack:LeftButton" then return end
            ClearOverrideBindings(backOwner)
            SetOverrideBindingClick(backOwner, true, "PAD2", "TalentMateHouseBack")
        else
            ClearOverrideBindings(backOwner)
        end
    end
    local back = CreateFrame("Button", "TalentMateHouseBack", UIParent, "SecureActionButtonTemplate")
    back:EnableMouse(false)
    -- The press does it all. The release used to be told apart by time, so
    -- holding B a moment longer counted as two presses.
    back:RegisterForClicks("AnyDown")
    back:SetAttribute("useOnKeyDown", true)
    H.closers = H.closers or {}
    table.insert(H.closers, back)
    local stepping, pressedAt = false, -1
    back:SetScript("PreClick", function(self, _, down)
        if down == false then return end
        local now = GetTime and GetTime() or 0
        if now - pressedAt < 0.25 then return end
        pressedAt = now
        stepping = H.WouldStepBack()
        if not (InCombatLockdown and InCombatLockdown()) then
            self:SetAttribute("type", (not stepping and H.GameUp()) and "click" or nil)
        end
    end)
    local doneAt = -1
    back:SetScript("PostClick", function(_, _, down)
        if down == false or doneAt == pressedAt then return end
        doneAt = pressedAt
        if not frame:IsShown() then return end
        if stepping then
            H.Back()
            -- Still open (it stepped back): hand the window to the controller again.
            if frame:IsShown() and not (InCombatLockdown and InCombatLockdown()) then
                local manager = Manager()
                if manager and manager.FrameHidden then pcall(manager.FrameHidden, manager, frame) end
                ns.Try("PadAttach", H.PadAttach)
            end
        else
            H.Close()
        end
    end)
    local backSince = 1
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetScript("OnUpdate", function(_, elapsed)
        backSince = backSince + (elapsed or 0)
        if backSince < 0.5 then return end
        backSince = 0
        BindBack(true)
    end)
    watch:SetScript("OnShow", function() backSince = 1; H.ArmClose() end)
    watch:SetScript("OnHide", function() BindBack(false) end)
    -- A fight: B goes back to its usual job at once.
    pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_DISABLED")
    watch:SetScript("OnEvent", function()
        if ClearOverrideBindings then pcall(ClearOverrideBindings, backOwner) end
    end)
    -- Y presses the green button with the Y on it, wherever the cursor is.
    local press = CreateFrame("Button", "TalentMateHouseGo", UIParent)
    press:EnableMouse(false)
    press:RegisterForClicks("AnyDown")
    press:SetScript("OnClick", function()
        local go = frame:IsShown() and H.GoTarget()
        if not (go and go.allowed) then return end
        -- One press, even if two routes carried it here.
        local now = GetTime and GetTime() or 0
        if press.at and now - press.at < 0.25 then return end
        press.at = now
        go:Click()
    end)
    -- While the window has the controller's cursor, the game binds Y to its
    -- own controller menus. Y is bound back to the invisible button whenever
    -- the game has taken it (checked twice a second, and as the window gains
    -- the cursor); the game's own tables are never touched.
    local yOwner, ySince = CreateFrame("Frame"), 1
    local function BindY()
        if not (SetOverrideBindingClick and ClearOverrideBindings) then return end
        if InCombatLockdown and InCombatLockdown() then return end
        local ok, action = pcall(GetBindingAction, "PAD4", true)
        if ok and action == "CLICK TalentMateHouseGo:LeftButton" then return end
        ClearOverrideBindings(yOwner)
        SetOverrideBindingClick(yOwner, true, "PAD4", "TalentMateHouseGo")
    end
    local yWatch = CreateFrame("Frame", nil, frame)
    yWatch:SetScript("OnUpdate", function(_, elapsed)
        ySince = ySince + (elapsed or 0)
        if ySince < 0.5 then return end
        ySince = 0
        BindY()
        H.MarkGo()
    end)
    yWatch:SetScript("OnHide", function()
        if ClearOverrideBindings and not (InCombatLockdown and InCombatLockdown()) then ClearOverrideBindings(yOwner) end
    end)
    -- A fight: Y goes back to its usual job at once.
    pcall(yWatch.RegisterEvent, yWatch, "PLAYER_REGEN_DISABLED")
    yWatch:SetScript("OnEvent", function() if ClearOverrideBindings then pcall(ClearOverrideBindings, yOwner) end end)
    frame.FocusGamepad = function()
        if C_Timer and C_Timer.After then C_Timer.After(0, function() if frame:IsShown() then BindY() end end) end
    end

    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", H.PAD, -H.HEAD - H.PAD)
    body:SetPoint("BOTTOMRIGHT", -H.PAD, H.FOOT + 4)
    H.body = body
    ns.Try("build trees", H.BuildTrees, body)
    ns.Try("build plan", H.BuildPlan, body)
    -- Edit Mode opened or closed: the buttons grey out or come back. Only
    -- matters while this window shows, so it is looked at from here (ten
    -- times a second), not by a watcher that runs all the time.
    local editShown, sinceEdit = nil, 1
    frame:SetScript("OnUpdate", function(_, elapsed)
        sinceEdit = sinceEdit + (elapsed or 0)
        if sinceEdit >= 0.1 then
            sinceEdit = 0
            local edit = _G.EditModeManagerFrame
            local shown = edit and edit:IsShown() and true or false
            if shown ~= editShown then
                if editShown ~= nil then H.dirty = true end
                editShown = shown
            end
        end
        if not H.dirty then return end
        H.dirty = false
        ns.Try("refresh", H.Refresh)
    end)
    frame:SetScript("OnHide", function()
        GameTooltip:Hide()
        H.PadDetach()
        if H.find then H.find:SetText(""); H.find:ClearFocus() end
        H.ShowHelp(false)
        ns.Try("put back", H.PutBackUnlearned)
    end)
    H.Layout()   -- sets the scale, then places it
end

-- Whether this window should be the one showing. Without the game's talent
-- trees to draw, the small window beside the game's does instead.
function H.Wanted()
    if not (ns.db and ns.db.house ~= false and C_Traits and C_Traits.GetTreeNodes and C_Traits.PurchaseRank) then return false end
    return ns.ActiveConfig() ~= nil
end

function H.Open()
    if not frame then Create() end
    if frame:IsShown() then H.Refresh(); return end
    H.group, section = ns.ActiveGroup(), 1
    H.picking = ns.ChosenBuild(H.group) == nil
    frame:Show()
    H.Layout()
    H.Say("")
    H.Refresh()
    -- A new player: How to use first, once.
    if ns.db.howToDue and not Fighting() then H.ShowHelp(true) end
    if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Try("PadAttach", H.PadAttach) end) end
end

function H.Toggle()
    if frame and frame:IsShown() then H.Close() else H.Open() end
end

function H.UseGame()
    useGame = true
    H.Close()
    ns.Print("The game's own talent window, until you close it.")
end

function H.Info()
    local manager = Manager()
    return ("window %s, %s, size %s; controller UI %s, seen %s, %s, focus on it %s; set %s of %s, in use %s"):format(
        ns.db.house ~= false and "on" or "off", frame and frame:IsShown() and "open" or "closed", H.M.name,
        H.PadUI() and "yes" or "no", padSeen and "yes" or "no", H.padLog,
        manager and frame and manager.focusedFrame == frame and "yes" or "no", tostring(H.group), tostring(ns.GroupCount()), tostring(ns.ActiveGroup()))
end

----------------------------------------------------------------------------
-- Standing in for the game's window
----------------------------------------------------------------------------

-- Standing in for the game's talent window the way MailMate, AuctionMate and
-- BagMate stand in for theirs: the game's window is drawn too small and faint
-- to see or touch, the controller is handed from it to this one with the
-- game's own protected call, and it is never closed from here. (Closing one
-- of the game's windows from an addon, as 1.0.3 did, makes the game's
-- controller code that follows count as the addon's, and the controller was
-- left stuck: no X prompt, dead buttons until the screen was tapped.)
--
-- This window opens when the game's opens on your talents, and closes when
-- it closes (the talents key again, Escape, another window). B and the X
-- press the game's own X (as the game's B does), so the game's window closes
-- with this one and the next press of the talents key opens both again.
local savedScale, gameShown, ours = nil, false, false

-- Neither runs in a fight: the game doesn't let addons resize its talent
-- window then (1.0.8 tried, the game refused SetScale, and a window left
-- open unseen came up in the fight, where it can't be closed).
function H.ConcealGame()
    local game = _G.PlayerSpellsFrame
    if not (game and game.SetScale) or concealed or Fighting() then return end
    local scale = game:GetScale()
    if type(scale) == "number" and scale >= 0.01 then savedScale = scale end
    concealed = true
    game:SetScale(TINY)
    game:SetAlpha(0)
end

function H.RevealGame()
    local game = _G.PlayerSpellsFrame
    if not (game and concealed) or Fighting() then return end
    concealed = false
    game:SetScale(savedScale or 1)
    game:SetAlpha(1)
    -- Hand the controller back to it, if it is up.
    local manager = Manager()
    if game:IsShown() and H.PadUI() and manager and manager.FrameShown and not Fighting() then
        pcall(manager.FrameShown, manager, game)
    end
end
function H.GameConcealed() return concealed end

-- A fight is starting (PLAYER_REGEN_DISABLED, the last moment the game
-- allows the change): the game's window, kept unseen so it never flashes
-- up, is put back to its size. Otherwise opening the spellbook or talents
-- in the fight would show nothing, and nothing could be done about it
-- until the fight ended. Open behind this one, it simply shows; the
-- controller isn't moved. After the fight it goes unseen again.
function H.RevealForFight()
    local game = _G.PlayerSpellsFrame
    if not (game and concealed) or Fighting() then return end
    concealed = false
    game:SetScale(savedScale or 1)
    game:SetAlpha(1)
end

local function OwnTalents(game)
    local talents = game.TalentsFrame
    return talents and talents:IsShown() and not (game.inspectUnit or game.inspectString) and true or false
end

-- Asked every frame, before anything is drawn.
function H.WatchGame()
    local game = _G.PlayerSpellsFrame
    -- In a fight the game's window is left exactly as it is, seen or
    -- unseen; it is looked at again when the fight ends.
    if not game or Fighting() then return end
    local shown = game:IsShown() and true or false
    local take = not useGame and not Fighting() and H.Wanted()
    if not shown then
        if gameShown then
            gameShown, useGame = false, false
            if ours and frame and frame:IsShown() and not Fighting() then H.Close() end
            ours = false
        end
        -- Unseen before it is next opened, so it never flashes up.
        if take then H.ConcealGame() else H.RevealGame() end
        return
    end
    gameShown = true
    if take and OwnTalents(game) then
        H.ConcealGame()
        if not ours then
            -- Opened on the talents, or switched to them from the spellbook.
            ours = true
            if not (frame and frame:IsShown()) then H.Open() else ns.Try("PadAttach", H.PadAttach) end
        end
    else
        -- The spellbook, another player's talents, a fight, or the game's
        -- window asked for: the game's own, as it is.
        H.RevealGame()
    end
end

local lastGameShown, sinceWatch = nil, 0
-- At once when the game's window opens, closes or turns to the talents (before it is drawn, so
-- it never flashes up); otherwise ten times a second while it shows, and
-- twice a second while it is shut (only settings can change then). Run by
-- the one watcher of the game's window (Talents.lua), only once it is loaded.
local WATCH_SHOWN, WATCH_SHUT = 0.1, 0.5
ns.WatchGameWindow("WatchGame", function(elapsed)
    if not ns.db then return end
    local game = _G.PlayerSpellsFrame
    if not game then return end
    -- Shown, and on which page: switching to the talents counts as opening.
    local gameShown = game:IsShown() and (game.TalentsFrame and game.TalentsFrame:IsShown() and 2 or 1) or 0
    sinceWatch = sinceWatch + (elapsed or 0)
    if gameShown == lastGameShown and sinceWatch < (gameShown > 0 and WATCH_SHOWN or WATCH_SHUT) then return end
    lastGameShown, sinceWatch = gameShown, 0
    H.WatchGame()
end)

-- The rest of the addon opens "the window": this one, or the small one.
local Show, Toggle, Refresh = ns.ShowWindow, ns.ToggleWindow, ns.RefreshWindow
function ns.ShowWindow(auto)
    -- auto: beside the game's own talent window.
    -- Beside the game's window: this one opens over it instead (WatchGame).
    if auto and H.Wanted() then return end
    if auto or not H.Wanted() then return Show(auto) end
    H.Open()
end
function ns.ToggleWindow()
    if not H.Wanted() then return Toggle() end
    H.Toggle()
end
-- /tmate build: the builds list in whichever window shows (still following
-- the current build until Choose; B or Keep my build goes back to it).
local ChangeBuild = ns.ChangeBuild
function ns.ChangeBuild()
    if not H.Wanted() then return ChangeBuild() end
    H.Open()
    H.picking = true
    H.Refresh()
    H.PadRefresh(H.FirstBuild())
end
function ns.RefreshWindow()
    Refresh()
    if frame and frame:IsShown() then H.dirty = true end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "GAME_PAD_ACTIVE_CHANGED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "TRAIT_CONFIG_UPDATED", "CONFIG_COMMIT_FAILED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE",
        "ACTIVE_TALENT_GROUP_CHANGED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, arg, arg2)
    if not ns.db then return end
    local open = frame and frame:IsShown()
    if event == "ADDON_LOADED" then
        -- Loaded the moment it is first asked for, before it shows.
        if arg == "Blizzard_PlayerSpells" then ns.Try("ArmClose", H.ArmClose); ns.Try("WatchGame", H.WatchGame) end
    elseif event == "GAME_PAD_ACTIVE_CHANGED" then
        if arg and not padSeen then
            padSeen = true
            if open then H.Layout(); H.Refresh() end
        end
        -- Back on the controller after the keyboard or mouse: the game forgot
        -- this window then, so hand it over again (or B and the cursor stop).
        if arg and C_Timer and C_Timer.After then
            C_Timer.After(0.3, function() if open then ns.Try("PadAttach", H.PadAttach) end end)
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if ClearOverrideBindings then pcall(ClearOverrideBindings, padOwner) end
        ns.Try("RevealForFight", H.RevealForFight)
        H.dirty = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Closed in a fight, the game wasn't told (it allows no changes to
        -- the controller then) and still holds the window, its buttons and
        -- its pointer: told now.
        ns.Try("ArmClose", H.ArmClose)
        if open then H.PadAttach() else ns.Try("pointer", H.PointerLeftOver) end
        H.dirty = true
    elseif event == "TRAIT_CONFIG_UPDATED" or event == "CONFIG_COMMIT_FAILED" then
        H.Answered(event == "TRAIT_CONFIG_UPDATED")
        H.dirty = true
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        H.NewGroup()
        H.dirty = true
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        -- Kept for a bug report: which call the game refused.
        if arg == addonName then
            ns.db.blocked = type(ns.db.blocked) == "table" and ns.db.blocked or {}
            table.insert(ns.db.blocked, { date and date("%Y-%m-%d %H:%M") or "?", event, tostring(arg2), tostring(H.Current()) })
            while #ns.db.blocked > 20 do table.remove(ns.db.blocked, 1) end
            if open then H.Say("The game didn't allow that.", true) end
        end
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if open then H.Layout() end
        H.dirty = true
    else
        H.dirty = true
    end
end)
