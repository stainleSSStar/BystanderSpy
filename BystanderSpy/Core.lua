-- BystanderSpy - detection of enemy players and level guessing (WoW 3.3.5a)
local ADDON, ns = ...

local band = bit.band
local GetTime, time, floor, max, min = GetTime, time, math.floor, math.max, math.min
local pairs, ipairs, tonumber, select, wipe = pairs, ipairs, tonumber, select, wipe
local UnitExists, UnitIsPlayer, UnitIsVisible, UnitName = UnitExists, UnitIsPlayer, UnitIsVisible, UnitName

local MAX_LEVEL = 80
local GROUP_MASK = 0x7          -- mine / party / raid
local MINE = 0x1
local FRIENDLY, HOSTILE = 0x10, 0x40
local TYPE_PLAYER = 0x400
local KEEP_DAYS = 30            -- unlisted players are forgotten after this many days

ns.defaults = {
    shown = true, locked = false, sound = true, edges = true, stealth = true, battlegrounds = true, plates = true,
    autoHide = false, minimap = true, minimapAngle = 200, timeout = 60, rows = 10, scale = 1, width = 230, theme = "classic",
}

local RACE_FACTION = {
    Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance", Draenei = "Alliance",
    Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde", BloodElf = "Horde",
}

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff" .. ns.Metal.Hex() .. "Bystander|r|cff" .. ns.Metal.Hex(true) .. "Spy|r: " .. msg)
end

---------------------------------------------------------------------------
-- Spell data (Data.lua): class, required level, next rank
---------------------------------------------------------------------------
local spellClass, spellLevel, spellChain, spellCap = {}, {}, {}, {}

do
    local chain = 0
    for class, raw in pairs(ns.rawSpells) do
        for group in raw:gmatch("[^;]+") do
            chain = chain + 1
            local ids, levels = {}, {}
            for id, level in group:gmatch("(%d+):(%d+)") do
                ids[#ids + 1], levels[#levels + 1] = tonumber(id), tonumber(level)
            end
            for i = 1, #ids do
                local id = ids[i]
                spellClass[id], spellLevel[id], spellChain[id] = class, levels[i], chain
                for j = i + 1, #ids do
                    if levels[j] > levels[i] then       -- a higher rank exists, so probably below its level
                        spellCap[id] = levels[j] - 1
                        break
                    end
                end
            end
        end
    end
    for level, raw in pairs(ns.rawItems) do
        for id in raw:gmatch("%d+") do spellLevel[tonumber(id)] = level end
    end
    ns.rawSpells, ns.rawItems = nil, nil
end

---------------------------------------------------------------------------
-- Players. store = saved between sessions, session = everything seen since login
---------------------------------------------------------------------------
local db, store
local session = {}
ns.session = session

local active = false            -- detection enabled in this zone
local freeForAll = false        -- own faction can be an enemy too (arena, battleground, FFA area)
local inBattle = false          -- battleground or arena
local myFaction, playerGUID
local lastHit, lastHitTime

function ns.Get(name)
    local e = session[name]
    if not e then
        local rec = store[name] or {}
        e = { name = name, rec = rec, class = rec.class, race = rec.race, guild = rec.guild,
            lo = rec.level, last = 0, caps = {} }
        session[name] = e
    end
    return e
end

function ns.Store() return store end
function ns.InBattle() return inBattle end

local function setInfo(e, class, race, guild)
    local rec = e.rec
    if class then e.class, rec.class = class, class end
    if race then e.race, rec.race = race, race end
    if guild then e.guild, rec.guild = guild, guild end
    if e.class == "DEATHKNIGHT" and (e.lo or 0) < 55 then e.lo, rec.level = 55, 55 end
end

function ns.SetExactLevel(e, level)
    e.lo, e.exact, e.why = level, true, nil
    e.rec.level = level
end

-- why: the spell that proved this level
function ns.SetMinLevel(e, level, why)
    if e.exact or level <= (e.lo or 1) then return end
    e.lo = min(level, MAX_LEVEL)
    e.why = why
    e.rec.level = e.lo
end

-- Returns lowest and highest probable level. A single low rank proves little
-- (downranking), so the upper bound needs two different abilities.
function ns.LevelRange(e)
    local lo = e.lo or 1
    if e.exact or lo >= MAX_LEVEL then return lo, lo end
    local hi, n = MAX_LEVEL, 0
    for _, cap in pairs(e.caps) do
        if cap >= lo and cap <= MAX_LEVEL then
            n = n + 1
            if cap < hi then hi = cap end
        end
    end
    if n < 2 then hi = nil end
    return lo, hi
end

function ns.LevelText(e)
    local lo, hi = ns.LevelRange(e)
    if e.exact or lo >= MAX_LEVEL then return tostring(lo) end
    if hi then return lo == hi and "~" .. lo or ("~%d-%d"):format(lo, hi) end
    if lo > 1 then return lo .. "+" end
    return "??"
end

local function spellEvidence(e, id, spell, isCast)
    local class = spellClass[id]
    if class then
        if not e.class and isCast then setInfo(e, class) end
        -- a stolen buff or an item effect of another class proves nothing
        if e.class ~= class then return end
        local chain, cap = spellChain[id], spellCap[id] or 99       -- 99: top rank, no upper bound
        if cap > (e.caps[chain] or 0) then e.caps[chain] = cap end
    elseif not isCast then
        return
    end
    local level = spellLevel[id]
    if level then ns.SetMinLevel(e, level, spell) end
end

---------------------------------------------------------------------------
-- Sightings
---------------------------------------------------------------------------
local function forget(e)
    e.near = nil
    ns.dirty = true
end

function ns.Remove(name)
    if session[name] then forget(session[name]) end
end

function ns.ClearNearby()
    for _, e in pairs(session) do e.near = nil end
    ns.dirty = true
end

local function sameFaction(race)
    return not freeForAll and RACE_FACTION[race or ""] == myFaction
end

local function lookup(e, now)
    if not e.guid or (e.class and e.race) or now < (e.nextLookup or 0) then return end
    e.nextLookup = now + 1
    local _, class, _, race = GetPlayerInfoByGUID(e.guid)
    if class and class ~= "" then setInfo(e, class, race) end
end

local function sight(name, guid)
    local rec = store[name]
    if rec and rec.ignore then return end
    local now, e = GetTime(), ns.Get(name)
    if guid then e.guid = guid end
    lookup(e, now)
    if sameFaction(e.race) then             -- duel or mind control
        if e.near then forget(e) end
        return
    end
    if not store[name] then store[name] = e.rec end
    e.last = now
    e.rec.time = time()
    e.rec.zone = GetRealZoneText()
    -- everyone in a level 80 battleground or arena is level 80
    if inBattle and not e.exact and UnitLevel("player") == MAX_LEVEL then ns.SetExactLevel(e, MAX_LEVEL) end
    if not e.near then
        e.near, e.first, e.dead, e.stealth = true, now, nil, nil
        ns.dirty = true
        if ns.OnNew then ns.OnNew(e) end
    end
    return e
end
ns.Sight = sight

---------------------------------------------------------------------------
-- Combat log
---------------------------------------------------------------------------
local stealthNames = {}
for _, id in ipairs({ 1784, 5215, 1856, 58984, 66 }) do     -- Stealth, Prowl, Vanish, Shadowmeld, Invisibility
    local n = GetSpellInfo(id)
    if n then stealthNames[n] = true end
end
local VANISH = GetSpellInfo(1856)

local CASTS = { SPELL_CAST_START = true, SPELL_CAST_SUCCESS = true }
local DIRECT = { SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true }
-- The caster of these may be long gone, so they do not count as a sighting of the source.
local LINGERING = {
    SPELL_PERIODIC_DAMAGE = true, SPELL_PERIODIC_MISSED = true, SPELL_PERIODIC_HEAL = true,
    SPELL_PERIODIC_ENERGIZE = true, SPELL_PERIODIC_LEECH = true, SPELL_PERIODIC_DRAIN = true,
    SPELL_AURA_REMOVED = true, SPELL_AURA_REMOVED_DOSE = true, SPELL_AURA_BROKEN = true,
    SPELL_AURA_BROKEN_SPELL = true,
}

local function isEnemy(guid, name, flags)
    if not name or not flags or name == UNKNOWN or band(flags, TYPE_PLAYER) == 0
        or band(flags, GROUP_MASK) ~= 0 or band(flags, FRIENDLY) ~= 0 then return false end
    if band(flags, HOSTILE) ~= 0 then return true end
    -- neutral: only when the race says it is the other faction
    local _, _, _, race = GetPlayerInfoByGUID(guid)
    local faction = RACE_FACTION[race or ""]
    return faction ~= nil and faction ~= myFaction
end

local function onStealth(e)
    local now = GetTime()
    local fresh = now - (e.stealth or e.stealthAlert or -99) > 10
    e.stealth = now
    ns.dirty = true
    if fresh then
        e.stealthAlert = now
        if ns.OnStealth then ns.OnStealth(e) end
    end
end

local function onLog(event, srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, spellId, spell)
    if isEnemy(srcGUID, srcName, srcFlags) then
        local e
        if LINGERING[event] then
            e = session[srcName]
            if e and not e.near then e = nil end
        else
            e = sight(srcName, srcGUID)
        end
        if e then
            if spellId and (event:find("^SPELL_") or event:find("^RANGE_")) then spellEvidence(e, spellId, spell, CASTS[event]) end
            if DIRECT[event] then e.stealth, e.dead = nil, nil end
            if CASTS[event] then
                e.dead = nil
                if stealthNames[spell] then onStealth(e) end
            end
            if dstGUID == playerGUID and event:find("_DAMAGE$") then
                lastHit, lastHitTime = e, GetTime()
            end
        end
    end
    if dstGUID ~= srcGUID or event:find("^SPELL_AURA") then
        if isEnemy(dstGUID, dstName, dstFlags) then
            local e = sight(dstName, dstGUID)
            if not e then return end
            if event == "UNIT_DIED" then
                e.dead, e.stealth = true, nil
            elseif event == "PARTY_KILL" and band(srcFlags or 0, MINE) ~= 0 then
                e.rec.wins = (e.rec.wins or 0) + 1
            elseif stealthNames[spell] then
                if event == "SPELL_AURA_APPLIED" then
                    onStealth(e)
                elseif event == "SPELL_AURA_REMOVED" and spell ~= VANISH then
                    e.stealth = nil
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Units: target, focus, mouseover and the targets of your group (exact level)
---------------------------------------------------------------------------
local function scanUnit(unit)
    if not UnitExists(unit) or not UnitIsPlayer(unit) or not UnitIsVisible(unit)
        or UnitIsUnit(unit, "player") or UnitInParty(unit) or UnitInRaid(unit) then return end
    if freeForAll then
        if not UnitCanAttack("player", unit) then return end
    else
        local faction = UnitFactionGroup(unit)
        if not faction or faction == myFaction then return end
    end
    local name, realm = UnitName(unit)
    if not name or name == UNKNOWN then return end
    if realm and realm ~= "" then name = name .. "-" .. realm end
    local e = sight(name, UnitGUID(unit))
    if not e then return end
    local _, class = UnitClass(unit)
    local _, race = UnitRace(unit)
    setInfo(e, class, race, (GetGuildInfo(unit)))
    local level = UnitLevel(unit)
    if level and level > 0 then
        ns.SetExactLevel(e, level)
    elseif level == -1 then                 -- skull: at least 10 levels above you
        ns.SetMinLevel(e, UnitLevel("player") + 10, "skull level")
    end
    e.dead = UnitIsDeadOrGhost(unit) and true or nil
end

local function scanGroupTargets()
    local raid = GetNumRaidMembers()
    if raid > 0 then
        for i = 1, raid do scanUnit("raid" .. i .. "target") end
    else
        for i = 1, GetNumPartyMembers() do scanUnit("party" .. i .. "target") end
    end
    if inBattle then
        for i = 1, 5 do scanUnit("arena" .. i) end
    end
end

---------------------------------------------------------------------------
-- Nameplates: exact level of known enemies, and new ones when the game
-- colours enemy nameplates by class (Interface -> Names)
---------------------------------------------------------------------------
local plates, knownChildren = {}, 0

local function addPlates(...)
    for i = knownChildren + 1, select("#", ...) do
        local f = select(i, ...)
        local first = not f:GetName() and f:GetRegions()
        if first and first:GetObjectType() == "Texture"
            and first:GetTexture() == "Interface\\TargetingFrame\\UI-TargetingFrame-Flash" then
            local _, _, _, _, _, _, name, level, boss = f:GetRegions()
            local bar = f:GetChildren()
            if name and name.GetText and level and level.GetText and boss and bar and bar.GetStatusBarColor then
                plates[f] = { name = name, level = level, boss = boss, bar = bar }
            end
        end
    end
end

local function plateClass(bar)
    local r, g, b = bar:GetStatusBarColor()
    if not r then return end
    for class, c in pairs(RAID_CLASS_COLORS) do
        if math.abs(c.r - r) < 0.02 and math.abs(c.g - g) < 0.02 and math.abs(c.b - b) < 0.02 then return class end
    end
end

local function scanPlates()
    local n = WorldFrame:GetNumChildren()
    if n ~= knownChildren then
        addPlates(WorldFrame:GetChildren())
        knownChildren = n
    end
    local coloured = GetCVar("ShowClassColorInNameplate") == "1"
    for f, p in pairs(plates) do
        if f:IsShown() then
            local name = p.name:GetText()
            local e = name and session[name]
            if e and not e.near then e = nil end
            if name and not e and coloured and not name:find(" ") and not UnitInParty(name) and not UnitInRaid(name)
                and name ~= UnitName("player") then
                local class = plateClass(p.bar)
                if class then
                    e = sight(name)
                    if e and not e.class then setInfo(e, class) end
                end
            elseif e then
                sight(name)
            end
            if e then
                local level = tonumber(p.level:GetText() or "")
                if p.boss:IsShown() then
                    ns.SetMinLevel(e, UnitLevel("player") + 10, "skull level")
                elseif level and level > 0 and level <= MAX_LEVEL then
                    ns.SetExactLevel(e, level)
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Kill on Sight / ignore
---------------------------------------------------------------------------
function ns.SetFlag(name, flag, on)
    local e = ns.Get(name)
    store[name] = e.rec
    e.rec.time = e.rec.time or time()
    e.rec[flag] = on or nil
    if on then
        if flag == "ignore" then
            e.rec.kos = nil
            forget(e)
        else
            e.rec.ignore = nil
        end
    end
    ns.dirty = true
end

function ns.Delete(name)
    store[name], session[name] = nil, nil
    ns.dirty = true
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local logFrame = CreateFrame("Frame")
local lastLog = 0
logFrame:SetScript("OnEvent", function(_, _, _, event, ...)
    lastLog = GetTime()
    if active then onLog(event, ...) end
end)

function ns.UpdateZone()
    local _, kind = IsInInstance()
    local pvp = GetZonePVPInfo()
    inBattle = kind == "pvp" or kind == "arena"
    freeForAll = inBattle or pvp == "arena"
    local on
    if inBattle then
        on = db.battlegrounds
    else
        on = kind ~= "party" and kind ~= "raid" and pvp ~= "sanctuary"
    end
    if active and not on then ns.ClearNearby() end
    active = on
    ns.active = on
    ns.dirty = true
end

local function prune()
    local limit = time() - KEEP_DAYS * 86400
    for name, rec in pairs(store) do
        if not rec.kos and not rec.ignore and (rec.time or 0) < limit then store[name] = nil end
    end
end

local function load()
    if type(BystanderSpyDB) ~= "table" then BystanderSpyDB = {} end
    db = BystanderSpyDB
    for k, v in pairs(ns.defaults) do
        if db[k] == nil then db[k] = v end
    end
    ns.db = db
    ns.Metal.UseTheme(db)
end

local function login()
    playerGUID = UnitGUID("player")
    myFaction = UnitFactionGroup("player")
    db.realms = db.realms or {}
    local key = GetRealmName() .. " - " .. (myFaction or "?")
    db.realms[key] = db.realms[key] or {}
    store = db.realms[key]
    prune()
    logFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    if ns.InitUI then ns.InitUI() end
    ns.UpdateZone()
end

local pendingCast, clearAt
local f = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_DEAD",
    "UNIT_SPELLCAST_SUCCEEDED" }) do
    f:RegisterEvent(e)
end
f:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == ADDON then load() end
    elseif event == "PLAYER_LOGIN" then
        login()
    elseif not store then
        return
    elseif event == "PLAYER_TARGET_CHANGED" then
        if active then scanUnit("target") end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        if active then scanUnit("mouseover") end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if arg == "player" and not pendingCast then pendingCast = GetTime() end
    elseif event == "PLAYER_DEAD" then
        if lastHit and GetTime() - lastHitTime < 10 then
            lastHit.rec.losses = (lastHit.rec.losses or 0) + 1
        end
        lastHit = nil
    else
        if event == "PLAYER_ENTERING_WORLD" then ns.ClearNearby() end
        if event ~= "ZONE_CHANGED" and event ~= "ZONE_CHANGED_INDOORS" then clearAt = GetTime() + 0.5 end
        ns.UpdateZone()
    end
end)

-- The 3.3.5 client sometimes stops sending the combat log, and clearing it helps.
-- BystanderRec has a better version of this fix, so leave the job to it when present.
local function fixLog(now)
    if ns.otherFix == nil then ns.otherFix = IsAddOnLoaded("BystanderRec") and true or false end
    if ns.otherFix then return end
    if pendingCast then
        if lastLog >= pendingCast - 0.3 then
            pendingCast = nil
        elseif now - pendingCast > 1 then
            pendingCast, clearAt = nil, now
        end
    end
    if clearAt and now >= clearAt then
        clearAt = nil
        CombatLogClearEntries()
    end
end

local acc, ticks = 0, 0
f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.5 or not store then return end
    acc, ticks = 0, ticks + 1
    local now = GetTime()
    fixLog(now)
    if active then
        scanUnit("target")
        scanUnit("focus")
        scanUnit("mouseover")
        if ticks % 2 == 0 then scanGroupTargets() end
        if db.plates then scanPlates() end
    end
    for _, e in pairs(session) do
        if e.near and now - e.last > db.timeout then forget(e) end
    end
end)
