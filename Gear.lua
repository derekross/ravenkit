-- RavenKit gear tracker: /ravenkit gear. Shows which pre-raid items (GearData.lua) you have,
-- what's missing and where to get it. It only reads and displays: it never equips, buys,
-- rolls or changes anything RavenKit's setup manages.

local _, ns = ...

local GEAR, PLACES, SET = ns.GEAR, ns.GEAR_PLACES, ns.GEAR_SET
local REAL, REAL_CURRENCY, TAILORING = ns.GEAR_REAL, ns.GEAR_REAL_CURRENCY, ns.GEAR_TAILORING

local issecretvalue = issecretvalue or function() return false end
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount
local GetItemIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon

local GREEN, YELLOW, GREY, PURPLE = "|cff55ff55", "|cffffd100", "|cff999999", "|cffc9a2ff"

local db       -- RavenKitCharDB.gear, set at login for a warlock
local window   -- created the first time it's opened
local Refresh  -- window redraw, defined below

local function Print(...)
	print("|cff9482c9RavenKit:|r", ...)
end

-- itemID -> { entry, isBest }
local byID = {}
for _, entry in ipairs(GEAR) do
	byID[entry.best.id] = { entry = entry, best = true }
	byID[entry.backup.id] = { entry = entry, best = false }
end

-- =====================================================================================
-- Tracking
-- =====================================================================================

local equipped = {}

local function Count(id, bank)
	local n = GetItemCount and GetItemCount(id, bank)
	if issecretvalue(n) or type(n) ~= "number" then return 0 end
	return n
end

local function ReadEquipped()
	wipe(equipped)
	for slot = 1, 18 do
		local id = GetInventoryItemID("player", slot)
		if id and not issecretvalue(id) then equipped[id] = true end
	end
end

-- "equipped", "bags", "bank", "marked" (by hand) or nil. db.seen remembers items found
-- before, since the bank may not be readable away from it.
local function Owned(item)
	local mark = db.marks[item.id]
	if mark == "need" then return nil end
	if equipped[item.id] then return "equipped" end
	if Count(item.id, false) > 0 then return "bags" end
	if db.seen[item.id] or Count(item.id, true) > 0 then return "bank" end
	if mark == "have" then return "marked" end
end

-- Set pieces worn now, and the one in this slot if there is one.
local function SetWorn(slot)
	local n, here = 0, nil
	for id, piece in pairs(SET.pieces) do
		if equipped[id] then
			n = n + 1
			if piece.slot == slot then here = piece end
		end
	end
	return n, here
end

-- "Dreadmist: 3 worn, +18 spell power on"
local function SetText()
	local n = SetWorn()
	if n >= SET.need then
		return ("%s: %d worn, %s+%d spell power on|r"):format(SET.name, n, GREEN, SET.power)
	end
	return ("%s: %d of %d worn, +%d spell power off"):format(SET.name, n, SET.need, SET.power)
end

-- What replacing the set piece worn in this slot does to the bonus, or nil if it's no matter.
local function SetWarning(slot)
	local n, here = SetWorn(slot)
	if not here or n ~= SET.need then return end
	local text = ("Replacing %s turns off the +%d spell power set bonus"):format(here.name, SET.power)
	local spare = SET.pieces[SET.spare]
	if not equipped[SET.spare] and Count(SET.spare, true) > 0 then
		return text .. (", unless you put on %s."):format(spare.name)
	end
	return text .. "."
end

local OWNED_TEXT = {
	equipped = GREEN .. "Equipped|r",
	bags = GREEN .. "In bags|r",
	bank = GREEN .. "In bank|r",
	marked = GREEN .. "Marked|r",
}

local function StatusText(entry)
	local owned = Owned(entry.best)
	if owned then return OWNED_TEXT[owned], true end
	if Owned(entry.backup) then return YELLOW .. "Backup|r", false end
	local _, piece = SetWorn(entry.slot)
	if piece then return YELLOW .. SET.name .. "|r", false end
	return GREY .. "Needed|r", false
end

local function Totals()
	local best, backup = 0, 0
	for _, entry in ipairs(GEAR) do
		if Owned(entry.best) then best = best + 1
		elseif Owned(entry.backup) then backup = backup + 1 end
	end
	return best, backup
end

local function TailoringSkill()
	local info = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(TAILORING)
	if info and (info.rank or 0) > 0 then return info.rank end
	if GetProfessions and GetProfessionInfo then
		for _, index in pairs({ GetProfessions() }) do
			local _, _, level, _, _, _, line = GetProfessionInfo(index)
			if line == TAILORING then return level end
		end
	end
end

-- One line on how to get an item.
local function HowText(item, skill)
	local parts = {}
	if item.skill then
		local color = skill and (skill >= item.skill and GREEN or YELLOW) or ""
		table.insert(parts, color .. "skill " .. item.skill .. (color ~= "" and "|r" or ""))
	end
	if item.real then table.insert(parts, item.real .. " Reals") end
	if item.how then table.insert(parts, item.how) end
	if item.drop then table.insert(parts, ("%s%%"):format(item.drop)) end
	if item.boe then table.insert(parts, "or buy it") end
	return table.concat(parts, ", ")
end

-- Reals held: the currency, or the bag item if the currency reads nothing.
local function RealCount()
	local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(REAL_CURRENCY)
	local n = info and info.quantity
	if not issecretvalue(n) and type(n) == "number" and n > 0 then return n end
	return Count(REAL, true)
end

-- "Reals: 47. Arcanoweave Cloak needs 28 more; everything needs 153 more."
local function RealText()
	local have, total, cheapest = RealCount(), 0, nil
	for _, entry in ipairs(GEAR) do
		local item = entry.best
		if item.real and not Owned(item) then
			total = total + item.real
			if not cheapest or item.real < cheapest.real then cheapest = item end
		end
	end
	if not cheapest then return ("Reals: %d"):format(have), have end
	local text = ("Reals: %d. "):format(have)
	if have >= total then
		text = text .. GREEN .. "Enough for everything with a known price.|r"
	else
		if have >= cheapest.real then
			text = text .. GREEN .. cheapest.name .. " is ready to buy.|r"
		else
			text = text .. ("%s: %d to go."):format(cheapest.name, cheapest.real - have)
		end
		if total > cheapest.real then text = text .. (" All: %d to go."):format(total - have) end
	end
	return text, have
end

-- Missing best items grouped by place, most first. Ties keep GEAR order.
local function MissingByPlace()
	local groups, order = {}, {}
	for _, entry in ipairs(GEAR) do
		if not Owned(entry.best) then
			local key = entry.best.place
			if not groups[key] then
				groups[key] = { place = PLACES[key], entries = {}, index = #order + 1 }
				table.insert(order, groups[key])
			end
			table.insert(groups[key].entries, entry)
		end
	end
	table.sort(order, function(a, b)
		if #a.entries ~= #b.entries then return #a.entries > #b.entries end
		return a.index < b.index
	end)
	return order
end

-- =====================================================================================
-- Gear report: what's worn, spare gear in the bags and a few stats, kept in the saved
-- variables so it can be read outside the game (tools/report.lua). The game writes that
-- file on /reload and logout.
-- =====================================================================================

local SLOTS = { "Head", "Neck", "Shoulders", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrists", "Hands",
	"Ring 1", "Ring 2", "Trinket 1", "Trinket 2", "Back", "Weapon", "Off-hand", "Wand" }
local SHADOW = 6

-- "Name", itemID, "itemID:enchant:..." from an item link. Crafted items have the crafter's GUID
-- ("Player-1234-0ABCDEF0") in theirs, so the data isn't only digits.
local function ParseLink(link)
	if issecretvalue(link) or type(link) ~= "string" then return end
	local data, name = link:match("|Hitem:([^|]+)|h%[(.-)%]|h")
	if data then return name, tonumber(data:match("^%d+")), (data:gsub(":+$", "")) end
end

local function Number(func, ...)
	if not func then return end
	local ok, n = pcall(func, ...)
	if ok and not issecretvalue(n) and type(n) == "number" then return math.floor(n * 100 + 0.5) / 100 end
end

local function SaveReport()
	local report = { time = time(), level = Number(UnitLevel, "player"), worn = {}, spare = {}, stats = {
		shadowPower = Number(GetSpellBonusDamage, SHADOW),
		shadowCrit = Number(GetSpellCritChance, SHADOW),
		spellHit = Number(GetSpellHitModifier),
		health = Number(UnitHealthMax, "player"),
		mana = Number(UnitPowerMax, "player", 0),
	}, tailoring = TailoringSkill(), reals = RealCount(), set = (SetWorn()) }
	for slot, label in ipairs(SLOTS) do
		local name, id, link = ParseLink(GetInventoryItemLink("player", slot))
		if id then report.worn[label] = { name = name, id = id, link = link } end
	end
	local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	if C_Container and C_Container.GetContainerNumSlots and instant then
		for bag = 0, 4 do
			for i = 1, C_Container.GetContainerNumSlots(bag) or 0 do
				local name, id, link = ParseLink(C_Container.GetContainerItemLink(bag, i))
				local equip = id and select(4, instant(id))
				if type(equip) == "string" and equip ~= "" and equip ~= "INVTYPE_BAG" and equip ~= "INVTYPE_NON_EQUIP_IGNORE" then
					table.insert(report.spare, { name = name, id = id, link = link, slot = equip })
				end
			end
		end
	end
	-- At login the gear may not be readable yet: keep the last good report.
	if next(report.worn) then RavenKitCharDB.report = report end
end

-- Remember what's owned and announce new items. The first scan of a character is silent.
local function Scan()
	ReadEquipped()
	local first = not db.scanned
	for id, info in pairs(byID) do
		if not db.seen[id] and (equipped[id] or Count(id, true) > 0) then
			db.seen[id] = true
			if db.marks[id] == "need" then db.marks[id] = nil end
			if not first and db.alerts and info.best then
				Print(("%sGot it:|r %s (%s). %d of %d done."):format(GREEN, info.entry.best.name,
					info.entry.slot, (Totals()), #GEAR))
			end
		end
	end
	db.scanned = true
	SaveReport()
	if window and window:IsShown() then Refresh() end
end

-- =====================================================================================
-- Dungeon reminder
-- =====================================================================================

local function InPlace(place, name, instanceID)
	if not place.dungeon then return false end
	for _, id in ipairs(place.instances) do
		if id == instanceID then return true end
	end
	return type(name) == "string" and name:find(place.zone, 1, true) ~= nil
end

local announcedInstance
local function DungeonReminder()
	local name, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
	if issecretvalue(name) or issecretvalue(instanceID) then return end
	if kind ~= "party" and kind ~= "raid" then
		announcedInstance = nil
		return
	end
	if announcedInstance == instanceID or not db.dungeon then return end
	announcedInstance = instanceID
	local needed, inside = {}, false
	for _, entry in ipairs(GEAR) do
		if not Owned(entry.best) then
			for _, item in ipairs({ entry.best, entry.backup }) do
				if InPlace(PLACES[item.place], name, instanceID) and not Owned(item) then
					table.insert(needed, ("%s%s|r (%s%s)"):format(PURPLE, item.name, item.how or entry.slot,
						item == entry.backup and ", backup" or ""))
				end
			end
		end
	end
	for _, place in pairs(PLACES) do inside = inside or InPlace(place, name, instanceID) end
	if #needed > 0 then
		Print("Still needed here: " .. table.concat(needed, "; "))
	elseif inside then
		Print("Nothing left on your gear list in here.")
	end
end

-- =====================================================================================
-- Item tooltips
-- =====================================================================================

local function AddTooltipLine(tooltip, id)
	if not (db and db.tooltips) or not id or issecretvalue(id) then return end
	local info = byID[id]
	if info then
		tooltip:AddLine(("RavenKit: %s for %s"):format(info.best and "best" or "backup", info.entry.slot), 0.79, 0.64, 1)
	elseif SET.pieces[id] then
		ReadEquipped()
		tooltip:AddLine("RavenKit: " .. SetText(), 0.79, 0.64, 1, true)
	elseif id == REAL then
		tooltip:AddLine((RealText()), 0.79, 0.64, 1, true)
	end
end

local function HookTooltips()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
			if tooltip == GameTooltip or tooltip == ItemRefTooltip then
				AddTooltipLine(tooltip, data and data.id)
			end
		end)
		if Enum.TooltipDataType.Currency then
			TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Currency, function(tooltip, data)
				local id = data and data.id
				if tooltip == GameTooltip and not issecretvalue(id) and id == REAL_CURRENCY then
					AddTooltipLine(tooltip, REAL)
				end
			end)
		end
	end
end

-- =====================================================================================
-- Window
-- =====================================================================================

local WIDTH, ROW, HEADER = 460, 38, 28

local function CycleMark(entry)
	-- Automatic -> the opposite of what tracking says -> automatic.
	local id = entry.best.id
	if db.marks[id] then
		db.marks[id] = nil
	else
		db.marks[id] = Owned(entry.best) and "need" or "have"
	end
	Refresh()
end

local function RowTooltip(row)
	local entry = row.entry
	if not entry then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink("item:" .. entry.best.id)
	local backup = entry.backup
	local how = HowText(backup, TailoringSkill())
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(("Backup: %s"):format(backup.name), 1, 0.82, 0)
	GameTooltip:AddLine(PLACES[backup.place].name .. (how ~= "" and ": " .. how or ""), 1, 1, 1, true)
	local warning = SetWarning(entry.slot)
	if warning then GameTooltip:AddLine(warning, 1, 0.5, 0.25, true) end
	GameTooltip:AddLine(db.marks[entry.best.id] and "Marked by hand. Right-click for automatic."
		or "Right-click to correct this by hand.", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function MakeRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(WIDTH - 52, ROW)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(30, 30)
	row.icon:SetPoint("LEFT", 2, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.status:SetPoint("RIGHT", -4, 0)
	row.status:SetWidth(64)
	row.status:SetJustifyH("RIGHT")
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
	row.name:SetPoint("RIGHT", row.status, "LEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.how = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.how:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
	row.how:SetPoint("RIGHT", row.status, "LEFT", -6, 0)
	row.how:SetJustifyH("LEFT")
	row.how:SetWordWrap(false)
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(0.58, 0.51, 0.79, 0.18)
	row:SetScript("OnEnter", RowTooltip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			CycleMark(self.entry)
			RowTooltip(self)
		elseif IsModifiedClick("CHATLINK") and C_Item and C_Item.GetItemInfo then
			local _, link = C_Item.GetItemInfo(self.entry.best.id)
			if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
		end
	end)
	return row
end

local function MakeHeader(parent)
	local header = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	header:SetWidth(WIDTH - 56)
	header:SetJustifyH("LEFT")
	return header
end

local function MakeTab(parent, text, view)
	local tab = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	tab:SetSize(120, 22)
	tab:SetText(text)
	tab:SetScript("OnClick", function()
		db.view = view
		window.scroll:SetVerticalScroll(0)
		Refresh()
	end)
	return tab
end

local function CreateWindow()
	local f = CreateFrame("Frame", "RavenKitGearFrame", UIParent, "BackdropTemplate")
	f:SetSize(WIDTH, 540)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	f:SetBackdropColor(0.09, 0.05, 0.14, 0.95)
	f:SetBackdropBorderColor(0.58, 0.51, 0.79, 1)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	table.insert(UISpecialFrames, "RavenKitGearFrame") -- Escape closes it

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.title:SetPoint("TOPLEFT", 16, -14)
	f.info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.info:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
	f.info:SetWidth(WIDTH - 32)
	f.info:SetJustifyH("LEFT")
	f.info:SetSpacing(3)

	f.missing = MakeTab(f, "Where to go", "missing")
	f.missing:SetPoint("TOPLEFT", 14, -94)
	f.all = MakeTab(f, "All slots", "all")
	f.all:SetPoint("LEFT", f.missing, "RIGHT", 6, 0)

	f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	f.scroll:SetPoint("TOPLEFT", 14, -124)
	f.scroll:SetPoint("BOTTOMRIGHT", -32, 12)
	f.content = CreateFrame("Frame", nil, f.scroll)
	f.content:SetSize(WIDTH - 48, 10)
	f.scroll:SetScrollChild(f.content)
	f.rows, f.headers = {}, {}
	return f
end

function Refresh()
	if not window then return end
	local best, backup = Totals()
	local skill = TailoringSkill()
	window.title:SetText(("Pre-raid gear: %d of %d"):format(best, #GEAR))
	window.info:SetText((RealText()) .. "\n" .. (skill and ("Tailoring: %d"):format(skill) or "Tailoring: not learned")
		.. (backup > 0 and ("   Backups in use: %d"):format(backup) or "") .. "\n" .. SetText())
	window.missing:SetEnabled(db.view ~= "missing")
	window.all:SetEnabled(db.view ~= "all")

	local y, rows, headers = 0, 0, 0
	local function AddHeader(text)
		headers = headers + 1
		local header = window.headers[headers] or MakeHeader(window.content)
		window.headers[headers] = header
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", 2, -y - 9)
		header:SetText(text)
		header:Show()
		y = y + HEADER
	end
	local function AddRow(entry, withPlace)
		rows = rows + 1
		local row = window.rows[rows] or MakeRow(window.content)
		window.rows[rows] = row
		local item, how = entry.best, HowText(entry.best, skill)
		row.entry = entry
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row.icon:SetTexture(GetItemIcon and GetItemIcon(item.id) or 134400)
		row.name:SetText(("%s  %s%s|r"):format(item.name, GREY, entry.slot))
		if withPlace then how = PLACES[item.place].name .. (how ~= "" and ": " .. how or "") end
		row.how:SetText(how)
		local status, done = StatusText(entry)
		row.status:SetText(status)
		row:SetAlpha(done and 0.65 or 1)
		row:Show()
		y = y + ROW
	end

	if db.view == "all" then
		for _, entry in ipairs(GEAR) do AddRow(entry, true) end
	else
		local groups = MissingByPlace()
		for _, group in ipairs(groups) do
			AddHeader(("%s (%d)"):format(group.place.name, #group.entries))
			for _, entry in ipairs(group.entries) do AddRow(entry) end
		end
		if #groups == 0 then AddHeader("All done. Time to raid.") end
	end
	for i = rows + 1, #window.rows do window.rows[i]:Hide() end
	for i = headers + 1, #window.headers do window.headers[i]:Hide() end
	window.content:SetHeight(math.max(y, 10))
end

local function Toggle()
	if not window then window = CreateWindow() end
	if window:IsShown() then
		window:Hide()
	else
		ReadEquipped()
		window:Show()
		Refresh()
	end
end

-- =====================================================================================
-- Commands (called from RavenKit.lua)
-- =====================================================================================

local function List()
	ReadEquipped()
	local best, backup = Totals()
	local skill = TailoringSkill()
	Print(("Pre-raid gear: %d of %d, %d backups in use."):format(best, #GEAR, backup))
	print("  " .. (RealText()))
	print("  " .. SetText())
	for _, group in ipairs(MissingByPlace()) do
		print(("  %s%s|r"):format(YELLOW, group.place.name))
		for _, entry in ipairs(group.entries) do
			local how = HowText(entry.best, skill)
			print(("    %s: %s%s%s"):format(entry.slot, entry.best.name, how ~= "" and " - " .. how or "",
				Owned(entry.backup) and " (using backup)" or ""))
		end
	end
end

local SWITCHES = { alerts = "\"Got it\" messages", dungeon = "Dungeon reminders", tooltips = "Item tooltip lines" }

function ns.GearCommand(arg)
	if not db then
		Print("The gear list is for warlocks.")
	elseif arg == "" then
		Toggle()
	elseif arg == "list" then
		List()
	elseif arg == "report" then
		Scan()
		Print("Gear report saved. Type /reload to write it to disk.")
	elseif arg == "reset" then
		wipe(db.marks)
		wipe(db.seen)
		db.scanned = nil
		Scan()
		Print("Gear list re-read; hand marks cleared.")
	elseif SWITCHES[arg] then
		db[arg] = not db[arg]
		Print(("%s: %s"):format(SWITCHES[arg], db[arg] and "on" or "off"))
	else
		Print("/ravenkit gear - open the gear window")
		Print("/ravenkit gear list - what's missing, in chat")
		Print("/ravenkit gear report - save what you're wearing to RavenKit's settings file")
		Print("/ravenkit gear alerts | dungeon | tooltips - turn each on or off")
		Print("/ravenkit gear reset - clear hand marks and re-read your gear")
	end
end

-- Global: the TOC's AddonCompartmentFunc names it. Clicking RavenKit in the addon compartment
-- (the minimap's addons button) opens or closes the gear window.
function RavenKit_OnAddonCompartmentClick()
	ns.GearCommand("")
end

-- =====================================================================================
-- Events
-- =====================================================================================

local frame = CreateFrame("Frame")

-- Bag events come in bursts, and at login before the bags are readable.
local scanPending
local function RequestScan(delay)
	if scanPending then return end
	scanPending = true
	C_Timer.After(delay, function()
		scanPending = nil
		Scan()
	end)
end

frame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		local _, class = UnitClass("player")
		if class ~= "WARLOCK" then return end
		RavenKitCharDB = RavenKitCharDB or {}
		db = RavenKitCharDB.gear or { alerts = true, dungeon = true, tooltips = true, view = "missing" }
		RavenKitCharDB.gear = db
		db.seen, db.marks = db.seen or {}, db.marks or {}
		HookTooltips()
		frame:RegisterEvent("PLAYER_ENTERING_WORLD")
		frame:RegisterEvent("BAG_UPDATE_DELAYED")
		frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
		-- Not on every client; registering an unknown event is an error.
		pcall(frame.RegisterEvent, frame, "SKILL_LINES_CHANGED")
		pcall(frame.RegisterEvent, frame, "CURRENCY_DISPLAY_UPDATE")
		pcall(frame.RegisterEvent, frame, "BANKFRAME_OPENED")
	elseif event == "PLAYER_ENTERING_WORLD" then
		RequestScan(4)
		C_Timer.After(5, DungeonReminder)
	else
		RequestScan(0.5)
	end
end)
frame:RegisterEvent("PLAYER_LOGIN")
