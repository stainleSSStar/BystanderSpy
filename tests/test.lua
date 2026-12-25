local function eq(a, b, m) if a ~= b then error((m or "") .. " expected " .. tostring(b) .. " got " .. tostring(a), 2) end end
local ns = NS
local FOE, PAL, MEFLAG, MOB, DUEL = 0x548, 0x512, 0x511, 0xa48, 0x548
UNITS = { player = { "ME", "Me", "PRIEST" } }
fire("ADDON_LOADED", "BystanderSpy") fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")
step(1) eq(CLEARS, 1, "log cleared once after entering")
local function e(n) return ns.session[n] end
local function near(n) return e(n) and e(n).near or false end
local function rowOf(n) for i = 1, 20 do local r = _G["BystanderSpyClick" .. i] if r.shown and r.name == n then return i, r end end end

-- detection from the combat log, class from the guid, level from ranks
INFO.G1 = { "MAGE", "Scourge" }
log("SPELL_CAST_START", "G1", "Frosty", FOE, nil, nil, 0x80000000, 42841, "Frostbolt", 16)   -- 75, next rank 79
assert(near("Frosty")) eq(e("Frosty").class, "MAGE") eq(ns.LevelText(e("Frosty")), "75+")
eq(#PLAYED, 1, "sound for a new enemy")
log("SPELL_CAST_SUCCESS", "G1", "Frosty", FOE, "ME", "Me", MEFLAG, 42913, "Ice Lance", 16)     -- 72, next rank 78
eq(ns.LevelText(e("Frosty")), "~75-77") eq(#PLAYED, 1)
log("SPELL_CAST_SUCCESS", "G1", "Frosty", FOE, nil, nil, 0, 116, "Frostbolt", 16)              -- downranking changes nothing
eq(ns.LevelText(e("Frosty")), "~75-77")
log("SPELL_AURA_APPLIED", "G1", "Frosty", FOE, "G1", "Frosty", FOE, 48066, "Power Word: Shield", 2, "BUFF") -- stolen priest buff
eq(ns.LevelText(e("Frosty")), "~75-77")
log("SPELL_CAST_SUCCESS", "G1", "Frosty", FOE, nil, nil, 0, 42842, "Frostbolt", 16)
eq(ns.LevelText(e("Frosty")), "79+")
log("SPELL_CAST_SUCCESS", "G1", "Frosty", FOE, nil, nil, 0, 55342, "Mirror Image", 16)
eq(ns.LevelText(e("Frosty")), "80")

-- class guessed from a cast when the client does not know the guid
log("SPELL_CAST_SUCCESS", "G2", "Unknownguy", FOE, nil, nil, 0, 47486, "Mortal Strike", 1)
eq(e("Unknownguy").class, "WARRIOR") eq(ns.LevelText(e("Unknownguy")), "80")
-- item: potion that needs level 70; death knights are at least 55
log("SPELL_CAST_SUCCESS", "G3", "Potter", FOE, nil, nil, 0, 53908, "Speed", 1)
eq(ns.LevelText(e("Potter")), "70+") eq(e("Potter").class, nil)
INFO.G4 = { "DEATHKNIGHT", "Orc" }
log("SWING_DAMAGE", "G4", "Dk", FOE, "ME", "Me", MEFLAG, 10, 0, 1, 0, 0, 0, nil)
eq(ns.LevelText(e("Dk")), "55+")

-- not enemies: friends, NPCs, own faction (duel), unknown neutral
log("SWING_DAMAGE", "F1", "Friend", PAL, "M1", "Bear", MOB, 1) assert(not e("Friend") and not e("Bear"))
INFO.D1 = { "ROGUE", "Human" }
log("SWING_DAMAGE", "D1", "Duelist", DUEL, "ME", "Me", MEFLAG, 1) assert(not near("Duelist"), "duel")
log("SWING_DAMAGE", "N1", "Neutral", 0x528, "M1", "Bear", MOB, 1) assert(not e("Neutral"))
INFO.N2 = { "DRUID", "Tauren" }
log("SWING_DAMAGE", "N2", "Unflagged", 0x528, "M1", "Bear", MOB, 1) assert(near("Unflagged"))
-- enemy as the target of a friend's spell
log("SPELL_DAMAGE", "F1", "Friend", PAL, "G5", "Victim", FOE, 1, "x", 1, 5) assert(near("Victim"))
-- an expiring dot does not prove that its caster is here
log("SPELL_PERIODIC_DAMAGE", "G6", "Farlock", FOE, "ME", "Me", MEFLAG, 47813, "Corruption", 32, 5) assert(not near("Farlock"))

-- targets give the exact level and guild; skull gives +10
UNITS.target = { "G5", "Victim", "PRIEST", player = 1, faction = "Horde", race = "Troll", level = 74, guild = "Guild" }
fire("PLAYER_TARGET_CHANGED")
eq(ns.LevelText(e("Victim")), "74") eq(e("Victim").guild, "Guild")
log("SPELL_CAST_SUCCESS", "G5", "Victim", FOE, nil, nil, 0, 64843, "Divine Hymn", 1) eq(ns.LevelText(e("Victim")), "74", "exact wins")
MYLEVEL = 60
UNITS.target = { "G7", "Skull", "MAGE", player = 1, faction = "Horde", race = "Troll", level = -1 }
fire("PLAYER_TARGET_CHANGED") eq(ns.LevelText(e("Skull")), "70+") MYLEVEL = 80
UNITS.target = { "F2", "Ally", "MAGE", player = 1, faction = "Alliance", race = "Human", level = 80 }
fire("PLAYER_TARGET_CHANGED") assert(not e("Ally")) UNITS.target = nil

-- nameplates: exact level for a known enemy, new ones only with class colours
plate("Potter", "76", 1, 0, 0) local p2 = plate("Platemage", "71", .41, .8, .94) plate("Mob Name", "80", .41, .8, .94)
step(1) eq(ns.LevelText(e("Potter")), "76") assert(not e("Platemage"))
CVARS.ShowClassColorInNameplate = "1" step(1)
assert(near("Platemage")) eq(e("Platemage").class, "MAGE") eq(ns.LevelText(e("Platemage")), "71") assert(not e("Mob Name"))
for _, p in ipairs(PLATES) do p.shown = false end

-- stealth and kill on sight
INFO.R1 = { "ROGUE", "BloodElf" }
log("SPELL_AURA_APPLIED", "R1", "Sneaky", FOE, "R1", "Sneaky", FOE, 1784, "Stealth", 1, "BUFF")
eq(#WARNED, 1) assert(WARNED[1]:find("Stealth: Sneaky")) assert(e("Sneaky").stealth)
log("SPELL_AURA_REMOVED", "R1", "Sneaky", FOE, "R1", "Sneaky", FOE, 1784, "Stealth", 1, "BUFF") assert(not e("Sneaky").stealth)
SlashCmdList.BYSTANDERSPY("kos victim") eq(e("Victim").rec.kos, true)
step(0.6) eq(rowOf("Victim"), 1, "KOS on top")
ns.Remove("Victim") log("SWING_DAMAGE", "G5", "Victim", FOE, "ME", "Me", MEFLAG, 10)
assert(WARNED[#WARNED]:find("^Kill on Sight: Victim"))
-- kills and deaths
log("PARTY_KILL", "ME", "Me", MEFLAG, "G5", "Victim", FOE) eq(e("Victim").rec.wins, 1)
log("UNIT_DIED", nil, nil, 0x80000000, "G5", "Victim", FOE) assert(e("Victim").dead)
log("SPELL_DAMAGE", "G1", "Frosty", FOE, "ME", "Me", MEFLAG, 42842, "Frostbolt", 16, 999) fire("PLAYER_DEAD") eq(e("Frosty").rec.losses, 1)

-- combat: order frozen, secure buttons untouched (the mock errors otherwise)
step(0.6)
local i, b = rowOf("Frosty") eq(b.attr["*macrotext1"], "/targetexact Frosty") eq(b.attr["*type1"], "macro")
-- left click feedback: silent on success, a message when the game could not target the player
local said = #CHAT
UNITS.target = { "G1", "Frosty", "MAGE", player = 1, faction = "Horde", race = "Scourge", level = 80 }
b.scripts.PostClick(b, "LeftButton") eq(#CHAT, said)
UNITS.target = nil b.scripts.PostClick(b, "LeftButton") eq(#CHAT, said + 1) assert(CHAT[#CHAT]:find("Frosty is too far"))
fire("PLAYER_REGEN_DISABLED") LOCK = true
log("SWING_DAMAGE", "G8", "Late", FOE, "ME", "Me", MEFLAG, 10) step(1)
eq(rowOf("Frosty"), i) assert(not rowOf("Late"))
local rows, last = 0 for _, k in ipairs(ns.win.kids) do if k.index and k.shown then rows = rows + 1 last = k end end
if last.name ~= "Late" then assert(rows == 10, "new enemy is appended") end
last.scripts.OnClick(last, "LeftButton") last.scripts.OnEnter(last) last.scripts.OnLeave(last)
local function matches() for _, k in ipairs(ns.win.kids) do if k.index then local c = _G["BystanderSpyClick" .. k.index]
    if c.shown then eq(k.name, c.name, "visible name differs from click target") end end end end
matches() ns.ClearNearby() step(1) matches()
SlashCmdList.BYSTANDERSPY("") assert(ns.win.shown, "hiding waits for the end of combat")
SlashCmdList.BYSTANDERSPY("reset") step(70)
LOCK = false fire("PLAYER_REGEN_ENABLED") assert(not ns.win.shown) assert(not rowOf("Frosty"), "no invisible click button left")
SlashCmdList.BYSTANDERSPY("") assert(ns.win.shown)
log("SWING_DAMAGE", "G8", "Late", FOE, "ME", "Me", MEFLAG, 10) step(0.6) eq(rowOf("Late"), 1)

-- timeout, menus, lists, ignore
step(61) assert(not near("Late"))
log("SWING_DAMAGE", "G8", "Late", FOE, "ME", "Me", MEFLAG, 10) step(0.6)
MOUSEOVERMENU = true
local _, c = rowOf("Late") c.scripts.PostClick(c, "RightButton") assert(ns.menu.shown)
RAID = 5 ns.menu.items[3].scripts.OnClick(ns.menu.items[3]) eq(#SENT, 1) assert(SENT[1]:find("^RAID:Enemy: Late, %?%? Unknown class")) RAID = 0
c.scripts.PostClick(c, "RightButton") ns.menu.items[2].scripts.OnClick(ns.menu.items[2])
assert(e("Late").rec.ignore and not near("Late"))
log("SWING_DAMAGE", "G8", "Late", FOE, "ME", "Me", MEFLAG, 10) assert(not near("Late"))
SlashCmdList.BYSTANDERSPY("options")
for k = 1, 11 do for _ = 1, 4 do ns.menu.items[k].scripts.OnClick(ns.menu.items[k]) end end
ns.menu:Hide()
local nextB, prevB for _, k in ipairs(ns.win.kids) do if k.kind == "Button" and not k.index then if not nextB and k.pts[1][4] == -20 then nextB = k elseif k.pts[1][4] == -34 then prevB = k end end end
nextB.scripts.OnClick() assert(ns.win.title.text:find("Last Hour")) assert(rowOf("Frosty") and not rowOf("Late"))
nextB.scripts.OnClick() assert(rowOf("Victim") == 1 and not rowOf("Frosty"))
nextB.scripts.OnClick() assert(rowOf("Late") == 1)
nextB.scripts.OnClick() assert(ns.win.title.text:find("Nearby Enemies"))

-- zones: off in raids and sanctuaries, level 80 in a level 80 battleground, own faction can be an enemy there
ZONEPVP = "sanctuary" fire("ZONE_CHANGED") log("SWING_DAMAGE", "G1", "Frosty", FOE, "ME", "Me", MEFLAG, 1) assert(not near("Frosty"))
ZONEPVP = nil INSTTYPE = "raid" fire("PLAYER_ENTERING_WORLD") assert(not ns.active)
INSTTYPE = "pvp" fire("PLAYER_ENTERING_WORLD") assert(ns.active)
log("SWING_DAMAGE", "D1", "Duelist", FOE, "ME", "Me", MEFLAG, 1) assert(near("Duelist")) eq(ns.LevelText(e("Duelist")), "80")
INSTTYPE = "none" fire("PLAYER_ENTERING_WORLD") assert(not near("Duelist"))

-- saved data
local saved = BystanderSpyDB.realms["Icecrown - Alliance"]
eq(saved.Frosty.level, 80) eq(saved.Victim.kos, true) assert(not saved.Friend)
SlashCmdList.BYSTANDERSPY("test") step(1) assert(rowOf("Testmage") and not saved.Testmage)
SlashCmdList.BYSTANDERSPY("nonsense") SlashCmdList.BYSTANDERSPY("clear")

-- red screen edges: on a new enemy only, off by option, in battlegrounds only for Kill on Sight
step(5) assert(not ns.edges.shown, "edges fade out")
local function hit(g, n) log("SWING_DAMAGE", g, n, FOE, "ME", "Me", MEFLAG, 1) end
hit("G1", "Frosty") assert(ns.edges.shown) step(0.5) assert(ns.edges.alpha > 0.9)
step(2) hit("G2", "Unknownguy") step(3) assert(ns.edges.shown, "second enemy makes it longer")
step(2) assert(not ns.edges.shown) hit("G1", "Frosty") assert(not ns.edges.shown, "known enemy")
ns.db.edges = false ns.ClearNearby() hit("G1", "Frosty") assert(not ns.edges.shown) ns.db.edges = true
INSTTYPE = "pvp" fire("PLAYER_ENTERING_WORLD") hit("G1", "Frosty") assert(not ns.edges.shown)
hit("G5", "Victim") assert(ns.edges.shown, "KOS")
INSTTYPE = "none" fire("PLAYER_ENTERING_WORLD") step(5)

-- a silent combat log is cleared after your own cast
local before = CLEARS step(2) fire("UNIT_SPELLCAST_SUCCEEDED", "player") step(2) eq(CLEARS, before + 1, "log unblocked")
print("OK")
