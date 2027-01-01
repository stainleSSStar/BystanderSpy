-- Wspolny wyglad okien dodatkow Bystander: ciemna, szczotkowana stal i rozswietlona krawedz.
-- Motywy: klasyczna stal, 3 pryzmatyczne, 25 neonowych i 20 cyberowych.
-- Tekstury: tools/build_metal.py, tools/build_metal_themes.py i tools/build_prism_windows.py (BystanderView).
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\metal_"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local EDGE = 13

local function clamp(v) return v > 1 and 1 or v < 0 and 0 or v end
local function hex(r, g, b) return ("%02x%02x%02x"):format(clamp(r) * 255 + 0.5, clamp(g) * 255 + 0.5, clamp(b) * 255 + 0.5) end

local CLASSIC = {
    PLATE = { 0.135, 0.128, 0.132 },     -- stal okna
    FACE = { 0.33, 0.31, 0.32 },         -- przycisk
    LIT = { 0.70, 0.07, 0.05 },          -- przycisk wcisniety albo wybrana zakladka
    WELL = { 0.10, 0.09, 0.095 },        -- wglebienie: pole tekstowe, suwak, lista
    LINE = { 0.055, 0.045, 0.05 },       -- krawedz malych elementow
    HOVER = { 1, 0.24, 0.16 },
}

-- Paleta z akcentu: "neon" jasniejszy i bardziej kolorowy, "cyber" ciemniejszy, z mocnym kontrastem.
local function palette(a, cyber)
    local k = cyber and 0.55 or 1
    return {
        PLATE = { (0.028 + a[1] * 0.06) * k, (0.028 + a[2] * 0.06) * k, (0.034 + a[3] * 0.06) * k },
        FACE = { (0.05 + a[1] * 0.15) * k, (0.05 + a[2] * 0.15) * k, (0.06 + a[3] * 0.15) * k },
        LIT = { clamp(a[1] * 0.8), clamp(a[2] * 0.8), clamp(a[3] * 0.8) },
        WELL = { 0.015 + a[1] * 0.025 * k, 0.015 + a[2] * 0.025 * k, 0.02 + a[3] * 0.025 * k },
        LINE = { 0.035 + a[1] * 0.22, 0.035 + a[2] * 0.22, 0.045 + a[3] * 0.22 },
        HOVER = { clamp(a[1] + 0.22), clamp(a[2] + 0.22), clamp(a[3] + 0.22) },
    }
end

local THEMES = {
    { key = "classic", name = "Stal i ogien", classic = true, colors = CLASSIC,
      accent = { 1, 0.24, 0.16 }, tint = { 1, 1, 1 }, hex = "ff2a2a", hex2 = "ffb02e" },
}
local function addTheme(key, name, a, cyber)
    local light = { clamp(a[1] * 0.7 + 0.3), clamp(a[2] * 0.7 + 0.3), clamp(a[3] * 0.7 + 0.3) }
    local lighter = { clamp(a[1] + 0.25), clamp(a[2] + 0.25), clamp(a[3] + 0.25) }
    THEMES[#THEMES + 1] = {
        key = key, name = name, accent = a, tint = lighter, glow = light, cyber = cyber,
        colors = palette(a, cyber), hex = hex(a[1], a[2], a[3]), hex2 = hex(light[1], light[2], light[3]),
    }
end
for _, entry in ipairs({
    { "prismaurora", "Pryzmat: Aurora", { 0.9, 0.45, 1 } },
    { "prismorbit", "Pryzmat: Orbity", { 0.35, 0.9, 1 } },
    { "prismwave", "Pryzmat: Fala", { 0.35, 1, 0.8 } },
}) do
    addTheme(entry[1], entry[2], entry[3], false)
    local theme = THEMES[#THEMES]
    theme.prism = true
    theme.colors.PLATE = { 0.07, 0.075, 0.11 }
    theme.colors.FACE = { 0.19, 0.20, 0.27 }
    theme.colors.WELL = { 0.055, 0.06, 0.09 }
    theme.colors.LINE = { 0.6, 0.65, 0.8 }
end
for _, t in ipairs({
    { "cyan", "Neon: Cyjan", { 0.20, 0.95, 1.00 } }, { "pink", "Neon: Roz", { 1.00, 0.25, 0.78 } },
    { "lime", "Neon: Limonka", { 0.55, 1.00, 0.25 } }, { "violet", "Neon: Fiolet", { 0.68, 0.38, 1.00 } },
    { "amber", "Neon: Bursztyn", { 1.00, 0.70, 0.20 } },
    { "n_lod", "Neon: Lod", { 0.55, 0.90, 1.00 } }, { "n_mieta", "Neon: Mieta", { 0.30, 1.00, 0.65 } },
    { "n_magneta", "Neon: Magneta", { 1.00, 0.10, 0.60 } }, { "n_zachod", "Neon: Zachod", { 1.00, 0.45, 0.20 } },
    { "n_szmaragd", "Neon: Szmaragd", { 0.10, 0.95, 0.45 } }, { "n_turkus", "Neon: Turkus", { 0.05, 0.90, 0.85 } },
    { "n_koral", "Neon: Koral", { 1.00, 0.40, 0.45 } }, { "n_lawenda", "Neon: Lawenda", { 0.70, 0.55, 1.00 } },
    { "n_niebo", "Neon: Niebo", { 0.35, 0.65, 1.00 } }, { "n_brzoskwinia", "Neon: Brzoskwinia", { 1.00, 0.65, 0.50 } },
    { "n_indygo", "Neon: Indygo", { 0.35, 0.30, 1.00 } }, { "n_slonce", "Neon: Slonce", { 1.00, 0.88, 0.20 } },
    { "n_rozblysk", "Neon: Rozblysk", { 1.00, 0.55, 0.90 } }, { "n_blekit", "Neon: Blekit", { 0.15, 0.65, 1.00 } },
    { "n_zielen", "Neon: Zielen", { 0.35, 1.00, 0.10 } }, { "n_wisnia", "Neon: Wisnia", { 0.95, 0.15, 0.35 } },
    { "n_zloto", "Neon: Zloto", { 1.00, 0.80, 0.35 } }, { "n_mgla", "Neon: Fioletowa mgla", { 0.60, 0.50, 0.95 } },
    { "n_morska", "Neon: Morska", { 0.10, 0.75, 0.95 } }, { "n_plomien", "Neon: Plomien", { 1.00, 0.30, 0.10 } },
}) do addTheme(t[1], t[2], t[3], false) end
for _, t in ipairs({
    { "c_matrix", "Cyber: Matrix", { 0.20, 1.00, 0.35 } }, { "c_terminal", "Cyber: Terminal", { 0.45, 1.00, 0.55 } },
    { "c_glitch", "Cyber: Glitch", { 1.00, 0.15, 0.45 } }, { "c_holo", "Cyber: Hologram", { 0.35, 0.90, 1.00 } },
    { "c_vhs", "Cyber: VHS", { 0.85, 0.35, 1.00 } }, { "c_laser", "Cyber: Laser", { 1.00, 0.10, 0.15 } },
    { "c_chrome", "Cyber: Chrom", { 0.75, 0.85, 0.95 } }, { "c_noir", "Cyber: Neon Noir", { 0.55, 0.25, 0.95 } },
    { "c_firewall", "Cyber: Firewall", { 1.00, 0.50, 0.10 } }, { "c_darknet", "Cyber: Darknet", { 0.90, 0.20, 0.25 } },
    { "c_binary", "Cyber: Binarny", { 0.30, 0.95, 0.70 } }, { "c_arcade", "Cyber: Arcade", { 1.00, 0.35, 0.75 } },
    { "c_synteza", "Cyber: Synteza", { 0.70, 0.30, 1.00 } }, { "c_netrunner", "Cyber: Netrunner", { 0.10, 0.95, 0.90 } },
    { "c_kwant", "Cyber: Kwant", { 0.45, 0.55, 1.00 } }, { "c_wirus", "Cyber: Wirus", { 0.65, 1.00, 0.15 } },
    { "c_protokol", "Cyber: Protokol", { 0.20, 0.80, 1.00 } }, { "c_implant", "Cyber: Implant", { 1.00, 0.75, 0.20 } },
    { "c_nadzor", "Cyber: Nadzor", { 1.00, 0.25, 0.30 } }, { "c_piksel", "Cyber: Piksel", { 0.80, 0.60, 1.00 } },
}) do addTheme(t[1], t[2], t[3], true) end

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
    return e
end

local function current() return THEMES[Metal.themeIndex] end

local function setPalette(colors)
    for _, k in ipairs({ "PLATE", "FACE", "LIT", "WELL", "LINE", "HOVER" }) do
        local dst, src = Metal[k], colors[k]
        dst[1], dst[2], dst[3] = src[1], src[2], src[3]
    end
end

local function texFor(th, part)
    if th.prism then return MEDIA .. th.key .. "_" .. part end
    return MEDIA .. (th.classic and "" or "w_") .. part
end

local function faceBackdrop(frame, theme)
    frame:SetBackdrop({ bgFile = MEDIA .. (theme.prism and "prism_face" or "face"),
        edgeFile = theme.prism and texFor(theme, "edge") or FLAT, edgeSize = theme.prism and 3 or 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 } })
end

local function paint(e)
    local f, th = e.f, current()
    if e.kind == "window" then
        f:SetBackdrop({ bgFile = MEDIA .. (th.prism and "prism_plate" or "plate"), tile = not th.prism, tileSize = 128,
            insets = { left = 0, right = 0, top = 0, bottom = 0 } })
        f:SetBackdropColor(Metal.PLATE[1], Metal.PLATE[2], Metal.PLATE[3], e.alpha)
        if f.metal then
            f.metal:SetBackdrop({ edgeFile = texFor(th, "edge"), edgeSize = EDGE })
            if th.classic or th.prism then f.metal:SetBackdropBorderColor(1, 1, 1, 1)
            else f.metal:SetBackdropBorderColor(th.tint[1], th.tint[2], th.tint[3], 1) end
        end
    elseif e.kind == "face" then
        faceBackdrop(f, th)
        local c = e.color or Metal.FACE
        f:SetBackdropColor(c[1], c[2], c[3], e.well and 0.8 or 1)
        f:SetBackdropBorderColor(Metal.LINE[1], Metal.LINE[2], Metal.LINE[3], 1)
    elseif e.kind == "head" then
        e.t:SetTexture(texFor(th, "head"))
        local v = (th.classic or th.prism) and { 1, 1, 1 } or th.tint
        e.t:SetVertexColor(v[1], v[2], v[3])
    elseif e.kind == "heat" then
        e.t:SetTexture(texFor(th, "heat"))
        if th.classic or th.prism then e.t:SetVertexColor(1, 1, 1) else e.t:SetVertexColor(th.accent[1], th.accent[2], th.accent[3]) end
    elseif e.kind == "lit" then
        faceBackdrop(f, th)
        local c = e.on and Metal.LIT or Metal.FACE
        f:SetBackdropColor(c[1], c[2], c[3], 1)
        f:SetBackdropBorderColor(Metal.LINE[1], Metal.LINE[2], Metal.LINE[3], 1)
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
        e.t:SetTexture(texFor(th, e.on and "on" or "off"))
        if th.classic or th.prism then e.t:SetVertexColor(1, 1, 1)
        elseif e.on then e.t:SetVertexColor(th.accent[1], th.accent[2], th.accent[3])
        else e.t:SetVertexColor(th.tint[1] * 0.6, th.tint[2] * 0.6, th.tint[3] * 0.6) end
    elseif e.kind == "label" then
        local color = th.prism and th.glow or e.color
        e.t:SetTextColor(color[1], color[2], color[3])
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

function Metal.IsPrism() return current().prism or false end
function Metal.ThemeName() return current().name end
function Metal.Hex(second) return second and current().hex2 or current().hex end

-- Nastepny motyw; zapisuje wybor w tabeli ustawien dodatku.
function Metal.NextTheme(saved)
    local th = THEMES[Metal.themeIndex % #THEMES + 1]
    if type(saved) == "table" then saved.theme = th.key end
    Metal.ApplyTheme(th.key)
    return th.name
end

function Metal.OnTheme(f) watches[#watches + 1] = f end

function Metal.Label(label, red, green, blue)
    local entry = track(label, { kind = "label", t = label, color = { red, green, blue } })
    paint(entry)
end

-- Okno: plyta ze stali, a rama lezy na zewnatrz, wiec nie zabiera miejsca zawartosci.
function Metal.Window(f, alpha)
    local e = track(f, { kind = "window", alpha = alpha or 0.96 })
    if not f.metal then
        f.metal = CreateFrame("Frame", nil, f)
        f.metal:SetPoint("TOPLEFT", -8, 8)
        f.metal:SetPoint("BOTTOMRIGHT", 8, -8)
    end
    paint(e)
end

-- Belka tytulowa i odblask zaru pod nia. Zwraca odblask, zeby okno moglo go przesunac albo zgasic.
function Metal.Head(bar, parent)
    track(bar, { kind = "head", t = bar })
    paint(reg[bar])
    if parent then
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
        t:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        t:SetHeight(26)
        track(t, { kind = "heat", t = t })
        paint(reg[t])
        return t
    end
end

-- Maly element (przycisk, pole). Kolor tla to potem zwykle SetBackdropColor.
function Metal.Face(f, c)
    c = c or Metal.FACE
    local e = track(f, { kind = "face", color = c })
    paint(e)
    return e
end

-- Przycisk zakladki: wybrany swieci kolorem motywu.
function Metal.Lit(b, on)
    local e = reg[b] or track(b, { kind = "lit" })
    e.kind, e.on, e.label = "lit", on, b.label
    paint(e)
end

-- Pole wyboru; t to tekstura kwadratu.
function Metal.Box(t, on)
    t:SetWidth(13)
    t:SetHeight(13)
    local e = reg[t] or track(t, { kind = "box", t = t })
    e.kind, e.on, e.t = "box", on, t
    paint(e)
end

-- Dotychczasowe wolanie z dodatkow: 1 = przycisk albo pole, 0.8 i wiecej = okno albo menu, mniej = wglebienie w oknie.
function Metal.Skin(f, a)
    a = a or 0.8
    if a >= 1 then
        Metal.Face(f)
    elseif a >= 0.8 then
        Metal.Window(f)
    else
        local e = Metal.Face(f, Metal.WELL)
        e.well = true
        paint(e)
    end
end
