-- BystanderSpy - window, menus, alerts and commands
--
-- The game forbids changing secure (click to target) buttons in combat. The window
-- itself is therefore a normal frame, and invisible secure buttons float above its
-- rows. In combat the row order is frozen, so a click always targets the name you see;
-- players found during the fight are added at the end and become clickable after it.
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\BystanderSpy\\media\\"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local FONT = "Fonts\\ARIALN.TTF"
local TITLE_H, ROW_H = 20, 17
local MAX_ROWS = 20
local FADE_AFTER = 15           -- seconds without a sighting before a row goes dim
local floor, max, min = math.floor, math.max, math.min
local sort, tinsert = table.sort, table.insert
local GREY = { r = 0.45, g = 0.45, b = 0.48 }

local db, win, menu
local rows, clicks = {}, {}
local order = {}                -- names in display order
local inOrder = {}
local offset = 0
local view = "near"
local dragging, hideLater

local VIEWS = {
    { key = "near",   name = "Nearby Enemies" },
    { key = "hour",   name = "Last Hour" },
    { key = "kos",    name = "Kill on Sight" },
    { key = "ignore", name = "Ignored" },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function skin(f, a)
    f:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f:SetBackdropColor(0, 0, 0, a)
    f:SetBackdropBorderColor(0.22, 0.22, 0.24, 1)
end

local function text(parent, size, justify)
    local t = parent:CreateFontString(nil, "OVERLAY")
    t:SetFont(FONT, size)
    t:SetShadowColor(0, 0, 0, 1)
    t:SetShadowOffset(1, -1)
    t:SetJustifyH(justify or "LEFT")
    return t
end

local function className(class)
    return class and (LOCALIZED_CLASS_NAMES_MALE[class] or class) or "Unknown class"
end

local function ago(seconds)
    if seconds < 60 then return floor(max(0, seconds)) .. "s" end
    if seconds < 3600 then return floor(seconds / 60) .. "m" end
    if seconds < 86400 then return floor(seconds / 3600) .. "h" end
    return floor(seconds / 86400) .. "d"
end

---------------------------------------------------------------------------
-- List
---------------------------------------------------------------------------
local function byName(a, b) return a < b end

local function nearOrder(a, b)
    local x, y = ns.session[a], ns.session[b]
    local kx, ky = x.rec.kos and 1 or 0, y.rec.kos and 1 or 0
    if kx ~= ky then return kx > ky end
    if x.first ~= y.first then return x.first > y.first end
    return a < b
end

local function rebuild()
    local locked = InCombatLockdown()
    if not locked then
        wipe(order)
        wipe(inOrder)
    end
    local found = {}
    if view == "near" then
        for name, e in pairs(ns.session) do
            if e.near and not inOrder[name] then found[#found + 1] = name end
        end
        sort(found, nearOrder)
    elseif not locked then
        local now = time()
        for name, rec in pairs(ns.Store()) do
            if (view == "hour" and not rec.ignore and now - (rec.time or 0) < 3600 and rec.zone)
                or (view ~= "hour" and rec[view]) then found[#found + 1] = name end
        end
        if view == "hour" then
            local store = ns.Store()
            sort(found, function(a, b)
                if store[a].time ~= store[b].time then return store[a].time > store[b].time end
                return a < b
            end)
        else
            sort(found, byName)
        end
    end
    for _, name in ipairs(found) do
        order[#order + 1] = name
        inOrder[name] = true
    end
end

local function countNear()
    local n = 0
    for _, e in pairs(ns.session) do
        if e.near then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------------
-- Secure click buttons
---------------------------------------------------------------------------
local function syncClicks()
    if InCombatLockdown() or dragging then return end
    local left, top = win:GetLeft(), win:GetTop()
    local scale, width = win:GetScale(), win:GetWidth()
    for i = 1, MAX_ROWS do
        local b, row = clicks[i], rows[i]
        if win:IsShown() and row:IsShown() and left and top then
            if b.name ~= row.name then
                b.name = row.name
                b:SetAttribute("*macrotext1", (SLASH_TARGET_EXACT1 or "/target") .. " " .. row.name)
            end
            if b.left ~= left or b.top ~= top or b.scale ~= scale or b.width ~= width then
                b.left, b.top, b.scale, b.width = left, top, scale, width
                b:SetScale(scale)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + 1, top - TITLE_H - 1 - (i - 1) * ROW_H)
                b:SetWidth(width - 2)
                b:SetHeight(ROW_H - 1)
            end
            b:Show()
        else
            b:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function drawRow(row, name)
    local e = ns.Get(name)
    local c = e.class and RAID_CLASS_COLORS[e.class] or GREY
    local idle = GetTime() - e.last
    local width = max(1, win:GetWidth() - 2)
    local left, dim = 1, false
    if view == "near" then
        left = e.near and max(0, 1 - idle / db.timeout) or 0
        dim = not e.near or idle > FADE_AFTER
    end
    row.name = name
    row.bar:SetWidth(max(1, width * left))
    row.bar:SetVertexColor(c.r, c.g, c.b, dim and 0.45 or 0.9)
    local tag = ""
    if e.rec.kos then tag = "|cffff3333KOS|r " end
    if e.near and e.dead then
        tag = tag .. "|cff999999dead|r "
    elseif e.near and e.stealth then
        tag = tag .. "[stealth] "
    end
    row.left:SetText(tag .. name)
    row.right:SetText(ns.LevelText(e) .. (e.class and " " .. className(e.class) or ""))
    local shade = dim and 0.6 or 1
    row.left:SetTextColor(shade, shade, shade)
    row.right:SetTextColor(shade, shade, shade)
    row:Show()
end

local function refresh()
    if not win then return end
    ns.dirty = nil
    rebuild()
    local fits = min(db.rows, MAX_ROWS)
    if not InCombatLockdown() then offset = max(0, min(offset, #order - fits)) end
    local shown = 0
    for i = 1, MAX_ROWS do
        local name = i <= fits and order[offset + i]
        if name then
            drawRow(rows[i], name)
            shown = i
        else
            rows[i].name = nil
            rows[i].hover:Hide()
            rows[i]:Hide()
        end
    end
    local title
    for _, v in ipairs(VIEWS) do
        if v.key == view then title = v.name end
    end
    local n = view == "near" and countNear() or #order
    win.title:SetText(title .. " |cff999999(" .. n .. ")|r")
    if shown == 0 then
        win.empty:SetText(view == "near" and not ns.active and "Off in this zone" or "Nobody")
        win.empty:Show()
    else
        win.empty:Hide()
    end
    win:SetHeight(TITLE_H + 2 + max(1, shown) * ROW_H)
    if not InCombatLockdown() then
        local want = db.shown and not (db.autoHide and view == "near" and n == 0)
        if want then win:Show() else win:Hide() end
    elseif db.shown and n > 0 then
        win:Show()
    end
    syncClicks()
end
ns.Refresh = refresh

local function setView(step)
    if InCombatLockdown() then ns.Print("the list can be switched after combat.") return end
    for i, v in ipairs(VIEWS) do
        if v.key == view then
            view = VIEWS[(i - 1 + step) % #VIEWS + 1].key
            break
        end
    end
    offset = 0
    refresh()
end

local function setShown(on)
    if not on and InCombatLockdown() then
        hideLater = true
        ns.Print("the window will hide after combat.")
        return
    end
    hideLater = nil
    db.shown = on
    if on and db.autoHide and countNear() == 0 then
        db.autoHide = false
        ns.Print("\"Hide window when empty\" is now off.")
    end
    refresh()
end

---------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------
local function openMenu(title, build)
    menu.build = build
    menu.title:SetText(title)
    local items = build()
    local width = menu.title:GetStringWidth()
    for i, item in ipairs(items) do
        local b = menu.items[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetHeight(18)
            b:SetPoint("TOPLEFT", 1, -22 - (i - 1) * 18)
            b:SetPoint("TOPRIGHT", -1, -22 - (i - 1) * 18)
            b:SetHighlightTexture(FLAT)
            b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
            b.box = b:CreateTexture(nil, "ARTWORK")
            b.box:SetWidth(10)
            b.box:SetHeight(10)
            b.box:SetPoint("LEFT", 7, 0)
            b.label = text(b, 12)
            b.label:SetPoint("LEFT", 23, 0)
            b:SetScript("OnClick", function(self)
                self.item.func()
                if self.item.keep then openMenu(menu.title.raw, menu.build) else menu:Hide() end
                refresh()
            end)
            menu.items[i] = b
        end
        b.item = item
        b.label:SetText(item.text)
        if item.checked == nil then
            b.box:Hide()
        else
            if item.checked then b.box:SetTexture(1, 0.25, 0.25, 1) else b.box:SetTexture(0.28, 0.28, 0.3, 1) end
            b.box:Show()
        end
        b:Show()
        width = max(width, b.label:GetStringWidth() + 16)
    end
    for i = #items + 1, #menu.items do menu.items[i]:Hide() end
    menu.title.raw = title
    menu:SetWidth(width + 22)
    menu:SetHeight(24 + #items * 18)
    if not menu:IsShown() then
        local x, y = GetCursorPosition()
        local s = menu:GetEffectiveScale()
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 10, y / s + 10)
        menu.away = 0
        menu:Show()
    end
end

local function toggle(label, key, after)
    return { text = label, checked = db[key] and true or false, keep = true, func = function()
        db[key] = not db[key]
        if after then after() end
    end }
end

local function cycle(label, key, values, show)
    return { text = label .. ": " .. show(db[key]), keep = true, func = function()
        local at = 0
        for i, v in ipairs(values) do
            if v == db[key] then at = i end
        end
        db[key] = values[at % #values + 1]
    end }
end

local function plain(v) return tostring(v) end

local function openOptions()
    if menu:IsShown() then menu:Hide() return end
    openMenu("Options", function()
        return {
            toggle("Sound alerts", "sound"),
            toggle("Red screen edges", "edges", function() ns.Flash() end),
            toggle("Stealth warnings", "stealth"),
            toggle("Battlegrounds and arenas", "battlegrounds", ns.UpdateZone),
            toggle("Read nameplates", "plates"),
            toggle("Hide window when empty", "autoHide"),
            toggle("Lock window", "locked"),
            toggle("Minimap button", "minimap", ns.UpdateMinimap),
            cycle("Forget after", "timeout", { 30, 60, 120, 300 }, function(v) return v .. " s" end),
            cycle("Rows", "rows", { 5, 10, 15, 20 }, plain),
            { text = ("Scale: %d%%"):format(db.scale * 100), keep = true, func = function()
                if InCombatLockdown() then return end
                local s = floor(db.scale * 100 + 0.5) + 10
                db.scale = (s > 150 and 70 or s) / 100
                win:SetScale(db.scale)
                ns.PlaceWindow()
            end },
        }
    end)
end

local function report(name)
    local channel
    if GetNumRaidMembers() > 0 then
        channel = ns.InBattle() and "BATTLEGROUND" or "RAID"
    elseif GetNumPartyMembers() > 0 then
        channel = "PARTY"
    else
        ns.Print("you are not in a group.")
        return
    end
    local e = ns.Get(name)
    local msg = ("Enemy: %s, %s %s"):format(name, ns.LevelText(e), className(e.class))
    if e.guild then msg = msg .. " <" .. e.guild .. ">" end
    if e.rec.zone then msg = msg .. " - " .. e.rec.zone end
    if e.last > 0 then msg = msg .. " (" .. ago(GetTime() - e.last) .. " ago)" end
    SendChatMessage(msg, channel)
end

local function openRowMenu(name)
    menu:Hide()
    openMenu(name, function()
        local rec = ns.Get(name).rec
        return {
            { text = "Kill on Sight", checked = rec.kos or false, func = function() ns.SetFlag(name, "kos", not rec.kos) end },
            { text = "Ignore", checked = rec.ignore or false, func = function() ns.SetFlag(name, "ignore", not rec.ignore) end },
            { text = "Report to group", func = function() report(name) end },
            { text = view == "near" and "Remove from list" or "Delete player", func = function()
                if view == "near" then ns.Remove(name) else ns.Delete(name) end
            end },
        }
    end)
end

---------------------------------------------------------------------------
-- Row mouse handling, shared by plain rows and secure buttons
---------------------------------------------------------------------------
local function rowEnter(self)
    local name = self.name
    if not name then return end
    rows[self.index].hover:Show()
    local e = ns.Get(name)
    local c = e.class and RAID_CLASS_COLORS[e.class] or GREY
    GameTooltip:SetOwner(win, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if (win:GetLeft() or 0) > 260 then
        GameTooltip:SetPoint("TOPRIGHT", win, "TOPLEFT", -4, 0)
    else
        GameTooltip:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
    end
    GameTooltip:AddLine(name, c.r, c.g, c.b)
    if e.guild then GameTooltip:AddLine("<" .. e.guild .. ">", 0.8, 0.8, 0.8) end
    GameTooltip:AddLine((e.race and e.race .. " " or "") .. className(e.class), 1, 1, 1)
    local how = e.exact and "seen" or e.why and "guess: " .. e.why or (e.lo or 1) > 1 and "guess" or "no clue yet"
    GameTooltip:AddDoubleLine("Level " .. ns.LevelText(e), how, 1, 1, 1, 0.6, 0.6, 0.6)
    if e.rec.time then
        GameTooltip:AddDoubleLine("Last seen", ago(time() - e.rec.time) .. " ago", 0.7, 0.7, 0.7, 1, 1, 1)
    end
    if e.rec.zone then GameTooltip:AddDoubleLine("Zone", e.rec.zone, 0.7, 0.7, 0.7, 1, 1, 1) end
    if e.rec.wins or e.rec.losses then
        GameTooltip:AddDoubleLine("You killed / killed you", (e.rec.wins or 0) .. " / " .. (e.rec.losses or 0),
            0.7, 0.7, 0.7, 1, 1, 1)
    end
    GameTooltip:AddLine("Left click: target.  Right click: menu.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function rowLeave(self)
    rows[self.index].hover:Hide()
    GameTooltip:Hide()
end

local function rowClick(self, button)
    if button == "RightButton" then
        if self.name then openRowMenu(self.name) end
    elseif not self.secure then
        ns.Print("this player can be targeted from the list after combat.")
    elseif self.name and UnitName("target") ~= self.name:match("^[^-]+") then
        ns.Print(self.name .. " is too far away or hidden, cannot target.")
    end
end

local function wheel(_, delta)
    if InCombatLockdown() then return end
    offset = offset - delta
    refresh()
end

---------------------------------------------------------------------------
-- Alerts
---------------------------------------------------------------------------
local function warn(msg)
    RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
end

local function describe(e)
    return ("%s (%s %s)"):format(e.name, ns.LevelText(e), className(e.class))
end

-- Red screen edges: the game's own low health glow, pulsing for a few seconds.
local FLASH_TIME, PULSE = 4, 1
local edges

function ns.Flash()
    if not db.edges then
        if edges then edges:Hide() end
        return
    end
    if not edges then
        edges = CreateFrame("Frame", nil, UIParent)
        ns.edges = edges
        edges:Hide()
        edges:SetAllPoints(UIParent)
        edges:SetFrameStrata("FULLSCREEN_DIALOG")
        edges:EnableMouse(false)            -- clicks go through to the game
        local t = edges:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetTexture("Interface\\FullScreenTextures\\LowHealth")
        t:SetBlendMode("ADD")
        edges:SetScript("OnUpdate", function(self)
            local now = GetTime()
            local left = self.stop - now
            if left <= 0 then self:Hide() return end
            local wave = 0.5 - 0.5 * math.cos((now - self.start) / PULSE * 2 * math.pi)
            self:SetAlpha((0.3 + 0.7 * wave) * min(1, left, (now - self.start) * 4))
        end)
    end
    local now = GetTime()
    if not edges:IsShown() then             -- another enemy during a flash only makes it longer
        edges.start = now
        edges:SetAlpha(0)
    end
    edges.stop = now + FLASH_TIME
    edges:Show()
end

function ns.OnNew(e)
    if e.rec.kos or not ns.InBattle() then ns.Flash() end
    if e.rec.kos then
        warn("Kill on Sight: " .. describe(e))
        if db.sound then PlaySoundFile("Sound\\Interface\\RaidWarning.wav") end
    elseif db.sound and not ns.InBattle() then
        PlaySoundFile("Sound\\Interface\\MapPing.wav")
    end
end

function ns.OnStealth(e)
    if not db.stealth then return end
    warn("Stealth: " .. describe(e))
    if db.sound then PlaySoundFile("Sound\\Spells\\PVPFlagTaken.wav") end
end

---------------------------------------------------------------------------
-- Building the frames
---------------------------------------------------------------------------
function ns.PlaceWindow()
    win:ClearAllPoints()
    if db.x then
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x / db.scale, db.y / db.scale)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 300, 100)
    end
end

-- Keep the top left corner fixed, so the window grows downwards.
local function stopDrag()
    if not dragging then return end
    dragging = nil
    win:StopMovingOrSizing()
    db.x, db.y = win:GetLeft() * db.scale, win:GetTop() * db.scale
    db.width = floor(win:GetWidth() + 0.5)
    win:SetWidth(db.width)
    ns.PlaceWindow()
    refresh()
end

local function startDrag(sizing)
    if db.locked or InCombatLockdown() then return end
    dragging = true
    for i = 1, MAX_ROWS do clicks[i]:Hide() end
    if sizing then win:StartSizing("RIGHT") else win:StartMoving() end
end

local function titleButton(icon, tip, x, func)
    local b = CreateFrame("Button", nil, win)
    b:SetWidth(14)
    b:SetHeight(14)
    b:SetPoint("TOPRIGHT", x, -3)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexture(MEDIA .. icon)
    t:SetVertexColor(0.75, 0.75, 0.75)
    b:SetScript("OnEnter", function(self)
        t:SetVertexColor(1, 0.3, 0.3)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        t:SetVertexColor(0.75, 0.75, 0.75)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", func)
    return b
end

local function createWindow()
    win = CreateFrame("Frame", "BystanderSpyFrame", UIParent)
    ns.win = win
    skin(win, 0.8)
    win:SetWidth(db.width)
    win:SetHeight(TITLE_H + 2 + ROW_H)
    win:SetScale(db.scale)
    win:SetMovable(true)
    win:SetResizable(true)
    win:SetMinResize(170, 10)
    win:SetMaxResize(450, 1000)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:EnableMouseWheel(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function() startDrag(false) end)
    win:SetScript("OnDragStop", stopDrag)
    win:SetScript("OnMouseWheel", wheel)

    local head = win:CreateTexture(nil, "BORDER")
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(TITLE_H - 1)
    head:SetTexture(FLAT)
    head:SetGradientAlpha("VERTICAL", 0.05, 0.05, 0.06, 1, 0.19, 0.19, 0.21, 1)
    win.title = text(win, 13)
    win.title:SetPoint("TOPLEFT", 6, -4)
    win.empty = text(win, 12)
    win.empty:SetPoint("TOPLEFT", 6, -TITLE_H - 3)
    win.empty:SetTextColor(0.5, 0.5, 0.5)

    titleButton("close", "Hide (/bspy)", -4, function() setShown(false) end)
    titleButton("next", "Next list", -20, function() setView(1) end)
    titleButton("prev", "Previous list", -34, function() setView(-1) end)
    titleButton("reset", "Clear nearby", -50, function() ns.ClearNearby() refresh() end)
    titleButton("options", "Options", -66, openOptions)

    for i = 1, MAX_ROWS do
        local r = CreateFrame("Button", nil, win)
        r.index = i
        r:SetPoint("TOPLEFT", 1, -TITLE_H - 1 - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", -1, -TITLE_H - 1 - (i - 1) * ROW_H)
        r:SetHeight(ROW_H - 1)
        r.bar = r:CreateTexture(nil, "ARTWORK")
        r.bar:SetTexture(MEDIA .. "bar")
        r.bar:SetPoint("TOPLEFT")
        r.bar:SetPoint("BOTTOMLEFT")
        r.hover = r:CreateTexture(nil, "OVERLAY")
        r.hover:SetTexture(1, 1, 1, 0.12)
        r.hover:SetAllPoints()
        r.hover:Hide()
        r.right = text(r, 12, "RIGHT")
        r.right:SetPoint("RIGHT", -4, 0)
        r.left = text(r, 12)
        r.left:SetPoint("LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
        r.left:SetHeight(ROW_H - 2)
        rows[i] = r

        local b = CreateFrame("Button", "BystanderSpyClick" .. i, UIParent, "SecureActionButtonTemplate")
        b.index, b.secure = i, true
        b:SetFrameStrata("MEDIUM")
        b:SetFrameLevel(win:GetFrameLevel() + 10)
        b:SetAttribute("*type1", "macro")       -- *: also with Shift, Ctrl or Alt held
        b:SetScript("PostClick", rowClick)
        b:Hide()
        clicks[i] = b

        r:SetScript("OnClick", rowClick)
        for _, f in ipairs({ r, b }) do
            f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            f:SetScript("OnEnter", rowEnter)
            f:SetScript("OnLeave", rowLeave)
            f:EnableMouseWheel(true)
            f:SetScript("OnMouseWheel", wheel)
        end
    end

    local grip = CreateFrame("Frame", nil, win)
    grip:SetWidth(5)
    grip:SetPoint("TOPLEFT", win, "TOPRIGHT", -1, 0)
    grip:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", -1, 0)
    grip:EnableMouse(true)
    grip:SetScript("OnMouseDown", function() startDrag(true) end)
    grip:SetScript("OnMouseUp", stopDrag)
    ns.PlaceWindow()
end

local function createMenu()
    menu = CreateFrame("Frame", "BystanderSpyMenu", UIParent)
    ns.menu = menu
    menu.items = {}
    skin(menu, 0.95)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:Hide()
    menu.title = text(menu, 13)
    menu.title:SetPoint("TOPLEFT", 7, -5)
    menu.title:SetTextColor(1, 0.3, 0.3)
    menu:SetScript("OnUpdate", function(self, elapsed)
        if MouseIsOver(self) then self.away = 0 return end
        self.away = self.away + elapsed
        if self.away > 1.5 then self:Hide() end
    end)
    tinsert(UISpecialFrames, "BystanderSpyMenu")
end

local function createMinimap()
    local b = CreateFrame("Button", "BystanderSpyMinimapButton", Minimap)
    b:SetWidth(31)
    b:SetHeight(31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\Ability_Stealth")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetWidth(20)
    icon:SetHeight(20)
    icon:SetPoint("TOPLEFT", 6, -5)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetWidth(53)
    ring:SetHeight(53)
    ring:SetPoint("TOPLEFT")
    local function place()
        local a = math.rad(db.minimapAngle)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
    end
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            local mx, my = Minimap:GetCenter()
            db.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then openOptions() else setShown(not (db.shown and win:IsShown())) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("BystanderSpy")
        GameTooltip:AddLine("Nearby enemies: " .. countNear(), 1, 1, 1)
        GameTooltip:AddLine("Left click: window.  Right click: options.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    place()
    function ns.UpdateMinimap()
        if db.minimap then b:Show() else b:Hide() end
    end
    ns.UpdateMinimap()
end

---------------------------------------------------------------------------
-- Test data and commands
---------------------------------------------------------------------------
local function test()
    local now = GetTime()
    local samples = {
        { "Testmage", "MAGE", "Scourge", 71, { 74, 75 } }, { "Testrogue", "ROGUE", "BloodElf", 80, nil, true },
        { "Testshaman", "SHAMAN", "Tauren", 66 }, { "Testknight", "DEATHKNIGHT", "Orc", 55 }, { "Testhunter" },
    }
    for i, s in ipairs(samples) do
        ns.session[s[1]] = { name = s[1], class = s[2], race = s[3], lo = s[4], caps = s[5] or {}, exact = s[6],
            stealth = i == 2 and now or nil, rec = { kos = i == 3 or nil }, first = now - i, last = now - i * 5,
            near = true }
    end
    ns.Print("added 5 test players, they disappear by themselves.")
    ns.Flash()
    setShown(true)
end

local function slash(msg)
    local cmd, arg = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" then
        setShown(not (db.shown and win:IsShown()))
    elseif cmd == "test" then
        test()
    elseif cmd == "clear" then
        ns.ClearNearby()
        refresh()
    elseif cmd == "options" then
        openOptions()
    elseif cmd == "reset" then
        if InCombatLockdown() then ns.Print("not in combat.") return end
        db.x, db.y, db.scale, db.width = nil, nil, 1, ns.defaults.width
        win:SetScale(1)
        win:SetWidth(db.width)
        ns.PlaceWindow()
        setShown(true)
    elseif cmd == "kos" or cmd == "ignore" then
        if arg == "" then arg = UnitIsPlayer("target") and UnitName("target") or "" end
        if arg == "" then ns.Print("type a name or target a player: /bspy " .. cmd .. " Name") return end
        arg = arg:sub(1, 1):upper() .. arg:sub(2)
        local on = not ns.Get(arg).rec[cmd]
        ns.SetFlag(arg, cmd, on)
        ns.Print(arg .. (on and " added to " or " removed from ") .. (cmd == "kos" and "Kill on Sight." or "the ignore list."))
        refresh()
    else
        ns.Print("/bspy - show or hide, /bspy test, /bspy clear, /bspy kos Name, /bspy ignore Name, /bspy options, /bspy reset")
    end
end

function ns.InitUI()
    db = ns.db
    createWindow()
    createMenu()
    createMinimap()
    SLASH_BYSTANDERSPY1, SLASH_BYSTANDERSPY2 = "/bspy", "/bystanderspy"
    SlashCmdList["BYSTANDERSPY"] = slash

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            stopDrag()                      -- last moment before the secure buttons lock
        elseif hideLater then
            setShown(false)
        end
        refresh()
    end)
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if (acc < 0.1 or not ns.dirty) and acc < 0.5 or dragging then return end
        acc = 0
        refresh()
    end)
    refresh()
end
