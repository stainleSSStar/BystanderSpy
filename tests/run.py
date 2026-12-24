"""Runs the addon in Lua 5.1 on a mock of the WoW 3.3.5a API.

    pip install lupa
    python tests/run.py
"""
from pathlib import Path

from lupa.lua51 import LuaRuntime

TESTS = Path(__file__).resolve().parent
ADDON = TESTS.parent / "BystanderSpy"
ALLOWED = ["BystanderSpyDB", "SLASH_BYSTANDERSPY1", "SLASH_BYSTANDERSPY2", "BystanderSpyFrame", "BystanderSpyMenu",
           "BystanderSpyMinimapButton", "NS", "ZONEPVP"] + [f"BystanderSpyClick{i}" for i in range(1, 21)]


def start():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute((TESTS / "mock.lua").read_text())
    # Any unexpected global (leak or typo) fails the run.
    lua.execute("""
    function guard(names)
        local allow = {}
        for n in names:gmatch("%S+") do allow[n] = true end
        setmetatable(_G, {
            __newindex = function(t, k, v) if not allow[k] then error("leaked global " .. k, 2) end rawset(t, k, v) end,
            __index = function(_, k) if not allow[k] then error("unknown global " .. tostring(k), 2) end end,
        })
    end""")
    load = lua.eval('function(src, name, ns) local f = assert(loadstring(src, "@" .. name)) NS = ns f("BystanderSpy", ns) end')
    lua.globals().MYLEVEL = 80
    lua.globals().guard(" ".join(ALLOWED))
    ns = lua.table()
    for line in (ADDON / "BystanderSpy.toc").read_text().splitlines():
        if line.endswith(".lua"):
            load((ADDON / line).read_text(), line, ns)
    return lua


if __name__ == "__main__":
    start().execute((TESTS / "test.lua").read_text())
