-- Offline test of the gear tracker against stubbed game functions.
-- Run from the addon folder: lua5.1 tools/gear_test.lua
local out, timers, frames, worn, bags, bank = {}, {}, {}, {}, {}, {}
local realprint = print
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end table.insert(out, table.concat(t, " ")) end
local function widget()
	local w = { shown = true, scripts = {}, events = {} }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(s, n, f) s.scripts[n] = f end end
		if k == "RegisterEvent" then return function(s, e) s.events[e] = true end end
		if k == "Show" then return function(s) s.shown = true end end
		if k == "Hide" then return function(s) s.shown = false end end
		if k == "IsShown" then return function(s) return s.shown end end
		if k == "SetText" then return function(s, t) s.text = t end end
		if k == "CreateTexture" or k == "CreateFontString" then return widget end
		if type(k) == "string" and k:match("^%u") then return function() end end
	end })
end
function CreateFrame() local f = widget() table.insert(frames, f) return f end
UIParent, GameTooltip, ItemRefTooltip, UISpecialFrames, SlashCmdList = widget(), widget(), widget(), {}, {}
local tipLines, tipHook = {}, nil
rawset(GameTooltip, "AddLine", function(_, t) table.insert(tipLines, t) end)
Enum = { TooltipDataType = { Item = 0 } }
TooltipDataProcessor = { AddTooltipPostCall = function(_, f) tipHook = f end }
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
C_Timer = { After = function(_, f) table.insert(timers, f) end }
C_Item = { GetItemCount = function(id, b) return (bags[id] or 0) + (b and bank[id] or 0) end, GetItemIconByID = function() return 1 end }
C_SkillInfo = { GetSkillLineInfoByID = function(l) return l == 197 and { rank = 243 } or nil end }
GetInventoryItemID = function(_, s) return worn[s] end
time = os.time
local linked = {}
GetInventoryItemLink = function(_, s) return linked[s] end
UnitLevel = function() return 60 end
GetSpellBonusDamage = function(school) return school == 6 and 212 or 0 end
GetSpellHitModifier = function() return nil end
C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
	GetContainerItemLink = function(_, i) return i == 1 and "|cnIQ3:|Hitem:16701::::::::60:::::|h[Dreadmist Mantle]|h|r" or "|cnIQ1:|Hitem:14256::::::::60:::::|h[Felcloth]|h|r" end,
}
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, id == 16701 and "INVTYPE_SHOULDER" or "INVTYPE_NON_EQUIP_IGNORE" end
UnitClass = function() return "Warlock", "WARLOCK" end
IsModifiedClick = function() return false end
local zone = { "Stranglethorn Vale", "none", 0 }
GetInstanceInfo = function() return zone[1], zone[2], nil, nil, nil, nil, nil, zone[3] end

local ns = {}
for _, f in ipairs({ "GearData.lua", "Gear.lua" }) do assert(loadfile(f))("RavenKit", ns) end
local ev = frames[1]
local function fire(e) ev.scripts.OnEvent(ev, e) local t = timers timers = {} for _, f in ipairs(t) do f() end end
local function said(s) for _, l in ipairs(out) do if l:find(s, 1, true) then return true end end return false end
local function check(what, ok) realprint((ok and "ok    " or "FAIL  ") .. what) if not ok then for _, l in ipairs(out) do realprint("      " .. l) end os.exit(1) end end

-- data
local ids, n = {}, 0
for _, e in ipairs(ns.GEAR) do for _, i in ipairs({ e.best, e.backup }) do
	assert(not ids[i.id], "duplicate id " .. i.id); ids[i.id] = true; n = n + 1
	assert(ns.GEAR_PLACES[i.place], "bad place " .. i.place) end end
check("16 slots, 32 distinct items, all places known", #ns.GEAR == 16 and n == 32)

bags[226404] = 47; worn[8] = 11822
fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
check("first scan is silent", #out == 0)
check("no report until gear is readable", RavenKitCharDB.report == nil)
linked[1] = "|cnIQ3:|Hitem:22267:2544:::::::60:::::|h[Spellweaver's Turban]|h|r"
linked[5] = "|cnIQ4:|Hitem:14153::::::::60:1490::13::::Player-1234-0ABCDEF0:|h[Robe of the Void]|h|r"
ns.GearCommand("report"); out = {}
local report = RavenKitCharDB.report
check("report reads crafted items", report.worn.Chest and report.worn.Chest.id == 14153)
check("report has worn gear with its enchant", report.worn.Head.id == 22267 and report.worn.Head.name == "Spellweaver's Turban" and report.worn.Head.link:find("^22267:2544"))
check("report lists only spare gear", #report.spare == 1 and report.spare[1].name == "Dreadmist Mantle")
check("report stats survive a missing one", report.stats.shadowPower == 212 and report.stats.spellHit == nil and report.tailoring == 243)
linked = {}; ns.GearCommand("report"); out = {}
check("keeps the last good report", RavenKitCharDB.report == report)
ns.GearCommand("list")
check("counts the equipped boots", said("1 of 16"))
check("Real math at 47", said("Arcanoweave Cloak: 28 to go. All: 153 to go."))
out = {}; bags[22267] = 1; fire("BAG_UPDATE_DELAYED")
check("announces a new item once", said("Got it:") and said("2 of 16")); out = {}
fire("BAG_UPDATE_DELAYED"); check("does not repeat it", #out == 0)
bags[22267] = nil; bank[22267] = 1; ns.GearCommand("list"); check("banked item still counts", said("2 of 16"))
out = {}; zone = { "Blackrock Spire", "party", 229 }; fire("PLAYER_ENTERING_WORLD")
check("Blackrock Spire reminder", said("Leggings of Torment") and said("Rune Band") and not said("Turban"))
out = {}; fire("PLAYER_ENTERING_WORLD"); check("reminder only once per visit", #out == 0)
zone = { "Kalimdor", "none", 1 }; fire("PLAYER_ENTERING_WORLD")
zone = { "Dire Maul", "party", 99999 }; fire("PLAYER_ENTERING_WORLD")
check("falls back to the zone name", said("Sublime Wristguards"))
out = {}; bags[226404] = 94; ns.GearCommand("list"); check("Real math at 94", said("ready to buy") and said("All: 106 to go"))
bags[226404] = nil
C_CurrencyInfo = { GetCurrencyInfo = function(id) return id == 3469 and { quantity = 47 } or nil end }
out = {}; ns.GearCommand("list"); check("Reals read from the currency", said("Reals: 47.") and said("All: 153 to go."))
C_CurrencyInfo = nil; bags[226404] = 94
bags[272411] = 1; bags[226404] = 19; fire("BAG_UPDATE_DELAYED"); out = {}; ns.GearCommand("list")
check("after buying the cloak", said("Weakness Analyzer: 106 to go."))
tipHook(GameTooltip, { id = 13937 }); check("tooltip line", tipLines[#tipLines] == "RavenKit: best for Staff")
-- Dreadmist set bonus: belt, bracers and wraps worn, shoulders in the bags
worn[6], worn[9] = 16702, 16703
out = {}; ns.GearCommand("list"); check("set bonus off at two", said("Dreadmist: 2 of 3 worn, +18 spell power off"))
worn[10] = 16705
out = {}; ns.GearCommand("list"); check("set bonus on at three", said("Dreadmist: 3 worn") and said("+18 spell power on"))
tipHook(GameTooltip, { id = 16701 }); check("set piece tooltip", tipLines[#tipLines]:find("Dreadmist: 3 worn", 1, true))
ns.GearCommand(""); RavenKitCharDB.gear.view = "all"; ns.GearCommand(""); ns.GearCommand("")
local win, rows = nil, 0
for _, f in ipairs(frames) do if rawget(f, "rows") then win = f end end
for _, r in ipairs(win.rows) do if r.shown then rows = rows + 1 end end
check("window lists all 16 slots", rows == 16 and win.title.text == "Pre-raid gear: 3 of 16")
local function hover(slot)
	tipLines = {}
	for _, r in ipairs(win.rows) do if r.entry.slot == slot then r.scripts.OnEnter(r) return table.concat(tipLines, "\n"), r end end
end
local text, row = hover("Hands")
check("hands row warns and shows the set", text:find("turns off the +18", 1, true) and not text:find("unless", 1, true) and row.status.text:find("Dreadmist"))
bags[16701] = 1; check("points to the spare shoulders", hover("Hands"):find("unless you put on Dreadmist Mantle", 1, true))
check("no warning for other slots", not hover("Legs"):find("turns off", 1, true))
worn[3] = 16701; fire("PLAYER_EQUIPMENT_CHANGED"); check("no warning with a fourth piece on", not hover("Hands"):find("turns off", 1, true))
win.rows[2].scripts.OnClick(win.rows[2], "RightButton"); check("hand mark adds one", win.title.text:find("4 of 16"))
win.rows[2].scripts.OnClick(win.rows[2], "RightButton"); check("second click undoes it", win.title.text:find("3 of 16"))
win.rows[1].scripts.OnClick(win.rows[1], "RightButton"); check("can mark an owned item as needed", win.title.text:find("2 of 16"))
local compartment
for line in io.lines("RavenKit.toc") do compartment = compartment or line:match("^## AddonCompartmentFunc: (%S+)") end
local was = win.shown
_G[compartment]("RavenKit", "LeftButton"); check("compartment click toggles the window", win.shown == not was)
_G[compartment]("RavenKit", "LeftButton"); check("and toggles it back", win.shown == was)
out = {}; ns.GearCommand("dungeon"); check("switch off", said("Dungeon reminders: off"))
for _, e in ipairs(ns.GEAR) do bags[e.best.id] = 1 end
ns.GearCommand("reset"); RavenKitCharDB.gear.view = "missing"; ns.GearCommand(""); ns.GearCommand("")
check("all done", win.title.text == "Pre-raid gear: 16 of 16" and win.headers[1].text:find("All done"))
