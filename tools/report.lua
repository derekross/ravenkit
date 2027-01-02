-- Print the gear report RavenKit saved: lua5.1 tools/report.lua [path to RavenKit.lua in SavedVariables]
local path = arg[1]
if not path then
	local find = io.popen('ls -t "$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/WTF/Account/"*/*/*/SavedVariables/RavenKit.lua 2>/dev/null')
	path = find:read("*l")
	find:close()
end
assert(path, "no RavenKit saved variables found")
local env = {}
setfenv(assert(loadfile(path)), env)()
local report = env.RavenKitCharDB and env.RavenKitCharDB.report
if not report then
	print("No gear report yet. In game: /reload, wait 5 seconds, /reload again.")
	return
end
print("Saved " .. os.date("%Y-%m-%d %H:%M", report.time) .. ", level " .. tostring(report.level))
for _, slot in ipairs({ "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet",
	"Ring 1", "Ring 2", "Trinket 1", "Trinket 2", "Weapon", "Off-hand", "Wand" }) do
	local item = report.worn[slot]
	print(("%-10s %s"):format(slot, item and ("%s (%s)"):format(item.name, item.link) or "-"))
end
print("Spare:")
for _, item in ipairs(report.spare) do print(("  %s (%s) %s"):format(item.name, item.link, item.slot)) end
print(("Tailoring %s, Reals %s, Dreadmist pieces %s"):format(tostring(report.tailoring), tostring(report.reals), tostring(report.set)))
for name, value in pairs(report.stats) do print(("  %s: %s"):format(name, value)) end
