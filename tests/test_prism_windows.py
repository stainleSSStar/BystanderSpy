"""Regresje trzech wspolnych motywow okien: python tests/test_prism_windows.py."""
from pathlib import Path
import unittest

from lupa.lua51 import LuaRuntime
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
NAME = ROOT.name
ADDON = ROOT / NAME
KEYS = ("prismaurora", "prismorbit", "prismwave")
MOCK = """
local methods = {}
function CreateFrame(_, _, parent)
    return setmetatable({ parent = parent }, { __index = methods })
end
function methods:SetBackdrop(value) self.backdrop = value end
function methods:SetBackdropColor(...) self.color = {...} end
function methods:SetBackdropBorderColor(...) self.border = {...} end
function methods:SetVertexColor(...) self.vertex = {...} end
function methods:SetTextColor(...) self.textColor = {...} end
function methods:SetTexture(value) self.texture = value end
function methods:SetWidth(value) self.width = value end
function methods:SetHeight(value) self.height = value end
function methods:SetPoint(...) self.point = {...} end
function methods:CreateTexture() return CreateFrame("Texture", nil, self) end
function methods:CreateFontString() return CreateFrame("FontString", nil, self) end
"""
CHECK = """
function verify(metal, addon)
    local prefix = "Interface\\\\AddOns\\\\" .. addon .. "\\\\media\\\\metal_"
    local window = CreateFrame("Frame")
    local head = window:CreateTexture()
    local button = CreateFrame("Button", nil, window)
    button.label = button:CreateFontString()
    local checkbox = button:CreateTexture()
    local title = window:CreateFontString()
    metal.Window(window, 0.87)
    metal.Head(head, window)
    metal.Face(button)
    metal.Lit(button, true)
    metal.Box(checkbox, true)
    metal.Label(title, 1, 0.3, 0.3)
    local seen = {}
    assert(#metal.themes == 49)
    for _, theme in ipairs(metal.themes) do
        assert(not seen[theme.key])
        seen[theme.key] = true
    end
    for _, key in ipairs({"prismaurora", "prismorbit", "prismwave"}) do
        local saved = { theme = key }
        assert(metal.UseTheme(saved) == key and metal.IsPrism())
        assert(window.backdrop.bgFile == prefix .. "prism_plate")
        assert(window.color[4] == 0.87)
        assert(window.metal.backdrop.edgeFile == prefix .. key .. "_edge")
        assert(window.metal.border[1] == 1 and window.metal.border[2] == 1)
        assert(head.texture == prefix .. key .. "_head" and head.vertex[1] == 1)
        assert(button.backdrop.bgFile == prefix .. "prism_face")
        assert(button.backdrop.edgeFile == prefix .. key .. "_edge")
        assert(checkbox.texture == prefix .. key .. "_on" and checkbox.vertex[1] == 1)
        assert(title.textColor[1] ~= 1 or title.textColor[2] ~= 0.3)
        metal.Box(checkbox, false)
        assert(checkbox.texture == prefix .. key .. "_off")
        metal.Box(checkbox, true)
        button:SetBackdropColor(0.1, 0.2, 0.3, 0.4)
        assert(button.color[4] == 0.4)
    end
    local saved = { theme = "classic" }
    metal.UseTheme(saved)
    assert(not metal.IsPrism() and window.backdrop.bgFile == prefix .. "plate")
    assert(button.backdrop.bgFile == prefix .. "face")
    assert(head.texture == prefix .. "head")
    assert(title.textColor[1] == 1 and title.textColor[2] == 0.3)
    metal.NextTheme(saved) assert(saved.theme == "prismaurora")
    metal.NextTheme(saved) assert(saved.theme == "prismorbit")
    metal.NextTheme(saved) assert(saved.theme == "prismwave")
    metal.NextTheme(saved) assert(saved.theme == "cyan")
    saved.theme = "unknown"
    assert(metal.UseTheme(saved) == "classic" and saved.theme == "classic")
    return window, head
end
"""


class PrismWindowTests(unittest.TestCase):
    def runtime(self):
        lua = LuaRuntime(unpack_returned_tuples=True)
        lua.execute(MOCK + CHECK)
        return lua

    def load(self, lua, name):
        return lua.eval('function(source, addon) local namespace = {} assert(loadstring(source))(addon, namespace) return namespace.Metal end')(
            (ADDON / "Metal.lua").read_text(), name)

    def test_theme_selection_live_updates_and_restore(self):
        lua = self.runtime()
        lua.globals().verify(self.load(lua, NAME), NAME)

    def test_addons_keep_separate_themes_and_media_paths(self):
        lua = self.runtime()
        first, second = self.load(lua, NAME), self.load(lua, "BystanderOther")
        window, _ = lua.globals().verify(first, NAME)
        first.ApplyTheme("prismaurora")
        second.ApplyTheme("prismwave")
        self.assertEqual(first.theme, "prismaurora")
        self.assertEqual(second.theme, "prismwave")
        self.assertIn(NAME, window.metal.backdrop.edgeFile)
        self.assertIn("prismaurora", window.metal.backdrop.edgeFile)

    def test_assets_are_rgba_power_of_two_and_multicolor(self):
        signatures = set()
        for key in KEYS:
            for part in ("edge", "head", "heat", "on", "off"):
                with self.subTest(theme=key, part=part), Image.open(ADDON / "media" / ("metal_" + key + "_" + part + ".tga")) as texture:
                    self.assertEqual(texture.mode, "RGBA")
                    self.assertTrue(all(size > 0 and size & (size - 1) == 0 for size in texture.size))
                    pixels = np.asarray(texture)
                    self.assertTrue(np.all(pixels[..., :3].max(axis=(0, 1)) - pixels[..., :3].min(axis=(0, 1)) > 50))
                    if part == "edge":
                        self.assertEqual(texture.width, texture.height * 8)
                        self.assertTrue(np.any(pixels[..., 3] == 0))
                        signatures.add(pixels.tobytes())
        self.assertEqual(len(signatures), 3)
        for part in ("face", "plate"):
            with Image.open(ADDON / "media" / ("metal_prism_" + part + ".tga")) as texture:
                self.assertEqual(texture.mode, "RGBA")


if __name__ == "__main__":
    unittest.main()
