"""Draws the window without the game: runs the addon on the mock from tests/ and writes docs/preview.png.

    pip install lupa pillow numpy
    python tools/preview.py
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "tools")]
from draw import strip  # noqa: E402
from run import start  # noqa: E402

lua = start()
lua.execute('UNITS = { player = { "ME", "Me", "PRIEST" } } fire("ADDON_LOADED", "BystanderSpy") fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") step(1) SlashCmdList.BYSTANDERSPY("test") step(1) SlashCmdList.BYSTANDERSPY("options")')
if __name__ == "__main__": strip(lua, ["BystanderSpyFrame", "BystanderSpyMenu"]).save(ROOT / "docs" / "preview.png", optimize=True)
