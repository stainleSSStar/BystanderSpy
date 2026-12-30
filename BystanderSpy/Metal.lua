-- Wspolny wyglad okien dodatkow Bystander: ciemna, szczotkowana stal i rozgrzana czerwona krawedz.
-- Ten sam plik lezy w kazdym z nich; wzor i generator tekstur sa w repozytorium BystanderView (tools/build_metal.py).
local ADDON, ns = ...

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\metal_"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local EDGE = 13

local Metal = {
    PLATE = { 0.135, 0.128, 0.132 },     -- stal okna
    FACE = { 0.33, 0.31, 0.32 },         -- przycisk
    LIT = { 0.70, 0.07, 0.05 },          -- przycisk wcisniety albo wybrana zakladka
    WELL = { 0.10, 0.09, 0.095 },        -- wglebienie: pole tekstowe, suwak, lista
    LINE = { 0.055, 0.045, 0.05 },       -- krawedz malych elementow
    HOVER = { 1, 0.24, 0.16 },
}
ns.Metal = Metal

-- Okno: plyta ze stali, a rama lezy na zewnatrz, wiec nie zabiera miejsca zawartosci.
function Metal.Window(f, alpha)
    f:SetBackdrop({ bgFile = MEDIA .. "plate", tile = true, tileSize = 128, insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    local c = Metal.PLATE
    f:SetBackdropColor(c[1], c[2], c[3], alpha or 0.96)
    if not f.metal then
        f.metal = CreateFrame("Frame", nil, f)
        f.metal:SetPoint("TOPLEFT", -8, 8)
        f.metal:SetPoint("BOTTOMRIGHT", 8, -8)
        f.metal:SetBackdrop({ edgeFile = MEDIA .. "edge", edgeSize = EDGE })
    end
end

-- Belka tytulowa i odblask zaru pod nia. Zwraca odblask, zeby okno moglo go przesunac albo zgasic.
function Metal.Head(bar, parent)
    bar:SetTexture(MEDIA .. "head")
    bar:SetVertexColor(1, 1, 1)
    if parent then
        local t = parent:CreateTexture(nil, "BORDER")
        t:SetTexture(MEDIA .. "heat")
        t:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
        t:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        t:SetHeight(26)
        return t
    end
end

-- Maly element (przycisk, pole). Kolor tla to potem zwykle SetBackdropColor.
function Metal.Face(f, c)
    f:SetBackdrop({ bgFile = MEDIA .. "face", edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    c = c or Metal.FACE
    f:SetBackdropColor(c[1], c[2], c[3], 1)
    f:SetBackdropBorderColor(Metal.LINE[1], Metal.LINE[2], Metal.LINE[3], 1)
end

-- Przycisk zakladki: wybrany swieci czerwienia.
function Metal.Lit(b, on)
    local c = on and Metal.LIT or Metal.FACE
    b:SetBackdropColor(c[1], c[2], c[3], 1)
    local v = on and 1 or 0.8
    b.label:SetTextColor(v, v, v)
end

-- Pole wyboru; t to tekstura kwadratu.
function Metal.Box(t, on)
    t:SetWidth(13)
    t:SetHeight(13)
    t:SetTexture(MEDIA .. (on and "on" or "off"))
end

-- Dotychczasowe wolanie z dodatkow: 1 = przycisk albo pole, 0.8 i wiecej = okno albo menu, mniej = wglebienie w oknie.
function Metal.Skin(f, a)
    if a >= 1 then
        Metal.Face(f)
    elseif a >= 0.8 then
        Metal.Window(f)
    else
        Metal.Face(f, Metal.WELL)
        f:SetBackdropColor(Metal.WELL[1], Metal.WELL[2], Metal.WELL[3], 0.8)
    end
end
