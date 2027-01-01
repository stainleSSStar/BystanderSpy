"""Podglad trzech motywow w prawdziwych oknach dodatku, poza gra."""
from pathlib import Path
import os
import sys

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
NAME = ROOT.name
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "tools")]
from draw import font, strip
import preview

KEYS = ("prismaurora", "prismorbit", "prismwave")


def setup():
    if NAME == "BystanderQuest":
        from lupa.lua51 import LuaRuntime
        lua = LuaRuntime(unpack_returned_tuples=True)
        head = (ROOT / "tests" / "test.lua").read_text(encoding="latin-1").split("local driver")[0]
        lua.execute(head + preview.FRAMES + ' local ns = {} for _, file in ipairs(files) do assert(loadfile(file))("BystanderQuest", ns) end rawset(_G, "NS", ns)'
                    + ' ClassQuestsPLChar = {} class, race, level = "WARRIOR", "Human", 80 known = {[71]=true,[355]=true,[7386]=true,[196]=true}'
                    + ' for index = 1638,1705 do history[index] = true end local state = BystanderQuest state.result = state.audit(history) state.rebuild = noop function state.refresh() end state.show(1)')
        return lua
    if hasattr(preview, "lua"):
        return preview.lua
    from run import start
    lua = start()
    if NAME == "BystanderAuction":
        lua.execute(preview.SCENE + " step(0.3)")
    elif NAME == "BystanderAtlas":
        lua.execute("NS.Toggle() step(0.3)")
    return lua


def show(lua, key):
    lua.execute('NS.Metal.UseTheme({theme = "' + key + '"})')
    if NAME == "BystanderView":
        lua.execute('NS.db.theme = "' + key + '" NS.OpenPage("general")')
        return ["NS.options"]
    if NAME in ("BystanderScore", "BystanderSpy"):
        command = NAME.upper()
        lua.execute('NS.menu:Hide() SlashCmdList.' + command + '("options") NS.win:Show()')
        return ["NS.win", "NS.menu"]
    if NAME == "BystanderRec":
        lua.execute("NS.win:Show() NS.OpenConfig(4) NS.ApplyLook() PLACE()")
        choose_button(lua, "NS.config", key)
        return ["NS.win", "NS.config"]
    if NAME == "BystanderMisc":
        lua.execute('NS.menu:Hide() SlashCmdList.BYSTANDERMISC("opcje") NS.repairWin:Show() NS.sellWin:Show()')
        return ["NS.repairWin", "NS.sellWin", "NS.menu"]
    if NAME == "BystanderQuest":
        lua.execute('NS.Metal.UseTheme({theme = "' + key + '"}) BystanderQuest.window:Show()')
        choose_button(lua, "BystanderQuest.window", key)
        return ["BystanderQuest.window"]
    lua.execute('''
        NS.win:Show()
        if NS.menu then NS.menu:Hide() end
        for _, child in ipairs(NS.win.kids) do
            for _, texture in ipairs(child.kids) do
                if texture.tex and texture.tex:match("options$") and child.scripts.OnClick then
                    child.scripts.OnClick(child)
                    break
                end
            end
        end
    ''')
    return ["NS.win", "NS.menu"]


def choose_button(lua, frame, key):
    lua.execute('''
        NS.Metal.ApplyTheme("classic")
        local function visit(parent)
            for _, child in ipairs(parent.kids) do
                local label = type(child.label) == "table" and child.label or type(child.txt) == "table" and child.txt
                if label and label.text and label.text:find("^Motyw:") and child.scripts.OnClick then
                    while NS.Metal.theme ~= "''' + key + '''" do child.scripts.OnClick(child) end
                    return true
                end
                if visit(child) then return true end
            end
        end
        assert(visit(''' + frame + '''), "theme button missing")
    ''')


def main():
    os.chdir(ROOT)
    lua = setup()
    shots = []
    for key in KEYS:
        frames = show(lua, key)
        snapshot = strip(lua, frames, k=1.5)
        if snapshot.width > 1200:
            snapshot = snapshot.resize((1200, round(snapshot.height * 1200 / snapshot.width)), Image.Resampling.LANCZOS)
        card = Image.new("RGB", (snapshot.width, snapshot.height + 36), (18, 22, 32))
        card.paste(snapshot, (0, 36))
        ImageDraw.Draw(card).text((12, 6), NAME + " / " + lua.eval("NS.Metal.ThemeName()"), font=font(22), fill=(220, 225, 255))
        shots.append(card)
    result = Image.new("RGB", (max(shot.width for shot in shots), sum(shot.height + 8 for shot in shots) - 8), (18, 22, 32))
    offset = 0
    for shot in shots:
        result.paste(shot, (0, offset))
        offset += shot.height + 8
    (ROOT / "docs").mkdir(exist_ok=True)
    result.save(ROOT / "docs" / "prism-windows.png")


if __name__ == "__main__":
    main()
