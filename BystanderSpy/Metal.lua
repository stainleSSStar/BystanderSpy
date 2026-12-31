-- Wspolny wyglad okien dodatkow Bystander: ciemna, szczotkowana stal i rozswietlona krawedz.
-- Motywy: klasyczna stal z czerwienia oraz piec neonowych (wybor w opcjach dodatku).
-- Wzor i generator tekstur: repozytorium BystanderView (tools/build_metal.py, tools/build_metal_themes.py).
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\metal_"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local EDGE = 13

local CLASSIC = {
    PLATE = { 0.135, 0.128, 0.132 },     -- stal okna
    FACE = { 0.33, 0.31, 0.32 },         -- przycisk
    LIT = { 0.70, 0.07, 0.05 },          -- przycisk wcisniety albo wybrana zakladka
    WELL = { 0.10, 0.09, 0.095 },        -- wglebienie: pole tekstowe, suwak, lista
    LINE = { 0.055, 0.045, 0.05 },       -- krawedz malych elementow
    HOVER = { 1, 0.24, 0.16 },
}

local function clamp(v) return v > 1 and 1 or v < 0 and 0 or v end

-- Neon: ciemna plyta w odcieniu akcentu, swiecaca ramka i podswietlony przycisk.
local function neon(a, plate)
    return {
        PLATE = plate,
        FACE = { 0.07 + a[1] * 0.15, 0.07 + a[2] * 0.15, 0.08 + a[3] * 0.15 },
        LIT = { clamp(a[1] * 0.85), clamp(a[2] * 0.85), clamp(a[3] * 0.85) },
        WELL = { 0.03 + a[1] * 0.03, 0.03 + a[2] * 0.03, 0.04 + a[3] * 0.03 },
        LINE = { 0.04 + a[1] * 0.2, 0.04 + a[2] * 0.2, 0.05 + a[3] * 0.2 },
        HOVER = { clamp(a[1] + 0.2), clamp(a[2] + 0.2), clamp(a[3] + 0.2) },
    }
end

local THEMES = {
    { key = "classic", name = "Stal i ogien", tex = "", colors = CLASSIC, hex = "ff2a2a", hex2 = "ffb02e" },
    { key = "cyan", name = "Neon: Cyjan", tex = "cyan_", colors = neon({ 0.20, 0.95, 1.00 }, { 0.045, 0.075, 0.095 }),
      hex = "33f2ff", hex2 = "9af7ff", glow = { 0.55, 0.97, 1.00 } },
    { key = "pink", name = "Neon: Roz", tex = "pink_", colors = neon({ 1.00, 0.25, 0.78 }, { 0.085, 0.045, 0.075 }),
      hex = "ff45c9", hex2 = "ffa6e6", glow = { 1.00, 0.55, 0.88 } },
    { key = "lime", name = "Neon: Limonka", tex = "lime_", colors = neon({ 0.55, 1.00, 0.25 }, { 0.055, 0.085, 0.045 }),
      hex = "94ff45", hex2 = "ccffa6", glow = { 0.65, 1.00, 0.45 } },
    { key = "violet", name = "Neon: Fiolet", tex = "violet_", colors = neon({ 0.68, 0.38, 1.00 }, { 0.07, 0.05, 0.105 }),
      hex = "b26bff", hex2 = "d7b3ff", glow = { 0.80, 0.60, 1.00 } },
    { key = "amber", name = "Neon: Bursztyn", tex = "amber_", colors = neon({ 1.00, 0.70, 0.20 }, { 0.095, 0.07, 0.04 }),
      hex = "ffc44d", hex2 = "ffe2a6", glow = { 1.00, 0.85, 0.50 } },
}

local Metal = {
    PLATE = { 0.135, 0.128, 0.132 },
    FACE = { 0.33, 0.31, 0.32 },
    LIT = { 0.70, 0.07, 0.05 },
    WELL = { 0.10, 0.09, 0.095 },
    LINE = { 0.055, 0.045, 0.05 },
    HOVER = { 1, 0.24, 0.16 },
    themes = THEMES,
    theme = "classic",
    themeIndex = 1,
}
ns.Metal = Metal

local reg = {}                       -- ramka -> sposob malowania, zeby zmiana motywu odswiezyla otwarte okna
local watches = {}

local function track(f, e)
    e.f = f
    reg[f] = e
    return f
end

local function current() return THEMES[Metal.themeIndex] end

local function setPalette(colors)
    for _, k in ipairs({ "PLATE", "FACE", "LIT", "WELL", "LINE", "HOVER" }) do
        local dst, src = Metal[k], colors[k]
        dst[1], dst[2], dst[3] = src[1], src[2], src[3]
    end
end

local function paint(e)
    local f, th = e.f, current()
    local m = MEDIA .. th.tex
    if e.kind == "window" then
        f:SetBackdrop({ bgFile = m .. "plate", tile = true, tileSize = 128, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
        f:SetBackdropColor(Metal.PLATE[1], Metal.PLATE[2], Metal.PLATE[3], e.alpha)
        if f.metal then f.metal:SetBackdrop({ edgeFile = m .. "edge", edgeSize = EDGE }) end
    elseif e.kind == "face" then
        f:SetBackdrop({ bgFile = m .. "face", edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        local c = e.color or Metal.FACE
        f:SetBackdropColor(c[1], c[2], c[3], e.well and 0.8 or 1)
        f:SetBackdropBorderColor(Metal.LINE[1], Metal.LINE[2], Metal.LINE[3], 1)
    elseif e.kind == "head" then
        e.t:SetTexture(m .. "head")
        e.t:SetVertexColor(1, 1, 1)
    elseif e.kind == "heat" then
        e.t:SetTexture(m .. "heat")
    elseif e.kind == "lit" then
        local c = e.on and Metal.LIT or Metal.FACE
        f:SetBackdropColor(c[1], c[2], c[3], 1)
        if e.label then
            if th.glow then
                local g, v = th.glow, e.on and 1 or 0.8
                e.label:SetTextColor(g[1] * v, g[2] * v, g[3] * v)
            else
                local v = e.on and 1 or 0.8
                e.label:SetTextColor(v, v, v)
            end
        end
    elseif e.kind == "box" then
        e.t:SetTexture(m .. (e.on and "on" or "off"))
    end
end

function Metal.ApplyTheme(key)
    local idx = 1
    for i, th in ipairs(THEMES) do if th.key == key then idx = i end end
    Metal.theme, Metal.themeIndex = THEMES[idx].key, idx
    setPalette(THEMES[idx].colors)
    for _, e in pairs(reg) do paint(e) end
    for i = #watches, 1, -1 do watches[i](Metal.theme) end
end

function Metal.UseTheme(saved)
    local key = type(saved) == "table" and saved.theme or "classic"
    local ok = false
    for _, th in ipairs(THEMES) do if th.key == key then ok = true end end
    if not ok then
        key = "classic"
        if type(saved) == "table" then saved.theme = key end
    end
    Metal.ApplyTheme(key)
    return key
end

function Metal.ThemeName() return current().name end
function Metal.Hex(second) return second and current().hex2 or current().hex end

-- Kolejny motyw; zapisuje wybor w tabeli ustawien dodatku.
function Metal.NextTheme(saved)
    local th = THEMES[Metal.themeIndex % #THEMES + 1]
    if type(saved) == "table" then saved.theme = th.key end
    Metal.ApplyTheme(th.key)
    return th.name
end

function Metal.OnTheme(f) watches[#watches + 1] = f end

-- Okno: plyta ze stali, a rama lezy na zewnatrz, wiec nie zabiera miejsca zawartosci.
function Metal.Window(f, alpha)
    local e = track(f, { kind = "window", alpha = alpha or 0.96 })
    local m = MEDIA .. current().tex
    f:SetBackdrop({ bgFile = m .. "plate", tile = true, tileSize = 128, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    local c = Metal.PLATE
    f:SetBackdropColor(c[1], c[2], c[3], e.alpha)
    if not f.metal then
        f.metal = CreateFrame("Frame", nil, f)
        f.metal:SetPoint("TOPLEFT", -8, 8)
        f.metal:SetPoint("BOTTOMRIGHT", 8, -8)
    end
    f.metal:SetBackdrop({ edgeFile = m .. "edge", edgeSize = EDGE })
end

-- Belka tytulowa i odblask zaru pod nia. Zwraca odblask, zeby okno moglo go przesunac albo zgasic.
function Metal.Head(bar, parent)
    bar:SetTexture(MEDIA .. current().tex .. "head")
    bar:SetVertexColor(1, 1, 1)
    track(bar, { kind = "head", t = bar })
    if parent then
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetTexture(MEDIA .. current().tex .. "heat")
        t:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
        t:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        t:SetHeight(26)
        track(t, { kind = "heat", t = t })
        return t
    end
end

-- Maly element (przycisk, pole). Kolor tla to potem zwykle SetBackdropColor.
function Metal.Face(f, c)
    c = c or Metal.FACE
    local e = track(f, { kind = "face", color = c })
    f:SetBackdrop({ bgFile = MEDIA .. current().tex .. "face", edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    f:SetBackdropColor(c[1], c[2], c[3], 1)
    f:SetBackdropBorderColor(Metal.LINE[1], Metal.LINE[2], Metal.LINE[3], 1)
    return e
end

-- Przycisk zakladki: wybrany swieci kolorem motywu.
function Metal.Lit(b, on)
    local e = reg[b] or track(b, { kind = "lit" })
    e.kind, e.on, e.label = "lit", on, b.label
    local c = on and Metal.LIT or Metal.FACE
    b:SetBackdropColor(c[1], c[2], c[3], 1)
    local th = current()
    if b.label then
        if th.glow then
            local g, v = th.glow, on and 1 or 0.8
            b.label:SetTextColor(g[1] * v, g[2] * v, g[3] * v)
        else
            local v = on and 1 or 0.8
            b.label:SetTextColor(v, v, v)
        end
    end
end

-- Pole wyboru; t to tekstura kwadratu.
function Metal.Box(t, on)
    t:SetWidth(13)
    t:SetHeight(13)
    t:SetTexture(MEDIA .. current().tex .. (on and "on" or "off"))
    track(t, { kind = "box", t = t, on = on })
end

-- Dotychczasowe wolanie z dodatkow: 1 = przycisk albo pole, 0.8 i wiecej = okno albo menu, mniej = wglebienie w oknie.
function Metal.Skin(f, a)
    if a >= 1 then
        Metal.Face(f)
    elseif a >= 0.8 then
        Metal.Window(f)
    else
        local e = Metal.Face(f, Metal.WELL)
        e.well = true
        f:SetBackdropColor(Metal.WELL[1], Metal.WELL[2], Metal.WELL[3], 0.8)
    end
end
