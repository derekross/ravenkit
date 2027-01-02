-- RavenKit gear list: pre-raid gear for a level 60 Horde Affliction warlock. Edit it here.
-- Item IDs and drop chances: Wowhead's WoW Forever data, checked 2026-12-28. No item on
-- the list is known to need Exalted reputation (the Hyjal rank for Demonheart is unconfirmed).

local _, ns = ...

ns.GEAR_REAL_CURRENCY = 3469 -- Tarnished Undermine Real, a currency in Forever
ns.GEAR_REAL = 226404 -- the older bag item of the same name, used if the currency isn't there
ns.GEAR_TAILORING = 197 -- skill line

-- Where items come from.
--   dungeon   shown as a dungeon, and announced when you zone in
--   instances map IDs from GetInstanceInfo. These are the original game's; the English zone
--             name is checked too, in case Forever moved one.
ns.GEAR_PLACES = {
	ubrs = { name = "Upper Blackrock Spire", dungeon = true, instances = { 229 }, zone = "Blackrock Spire" },
	lbrs = { name = "Lower Blackrock Spire", dungeon = true, instances = { 229 }, zone = "Blackrock Spire" },
	scholo = { name = "Scholomance", dungeon = true, instances = { 289 }, zone = "Scholomance" },
	strat = { name = "Stratholme", dungeon = true, instances = { 329 }, zone = "Stratholme" },
	dm = { name = "Dire Maul", dungeon = true, instances = { 429 }, zone = "Dire Maul" },
	brd = { name = "Blackrock Depths", dungeon = true, instances = { 230 }, zone = "Blackrock Depths" },
	tailoring = { name = "Tailoring" },
	pix = { name = "Pix Xizzix, Stranglethorn Vale" },
	darkmoon = { name = "Darkmoon Faire" },
	silithus = { name = "Cenarion Hold, Silithus" },
}

-- Dreadmist Raiment: any three pieces worn give the spell power bonus. Checked 2026-12-29.
--   spare = the piece that costs least to put back on when another one is replaced
ns.GEAR_SET = {
	name = "Dreadmist", need = 3, power = 18, spare = 16701,
	pieces = {
		[16698] = { name = "Dreadmist Mask", slot = "Head" },
		[16701] = { name = "Dreadmist Mantle", slot = "Shoulders" },
		[16700] = { name = "Dreadmist Robe", slot = "Chest" },
		[16703] = { name = "Dreadmist Bracers", slot = "Wrists" },
		[16705] = { name = "Dreadmist Wraps", slot = "Hands" },
		[16702] = { name = "Dreadmist Belt", slot = "Waist" },
		[16699] = { name = "Dreadmist Leggings", slot = "Legs" },
		[16704] = { name = "Dreadmist Sandals", slot = "Feet" },
	},
}

-- One entry per slot, in character pane order.
--   best / backup: id, name, place, how (boss, quest or note), and optionally
--     drop  = percent chance      real  = cost in Reals
--     skill = Tailoring needed    boe   = can be bought instead of made
ns.GEAR = {
	{ key = "head", slot = "Head",
		best = { id = 22267, name = "Spellweaver's Turban", place = "ubrs", how = "General Drakkisath", drop = 22.5 },
		backup = { id = 18727, name = "Crimson Felt Hat", place = "strat", how = "Magistrate Barthilas", drop = 14.5 } },
	{ key = "neck", slot = "Neck",
		best = { id = 18691, name = "Dark Advisor's Pendant", place = "scholo", how = "Vectus", drop = 3.5 },
		backup = { id = 19426, name = "Orb of the Darkmoon", place = "darkmoon", how = "1,200 tickets" } },
	{ key = "shoulders", slot = "Shoulders",
		best = { id = 273942, name = "Demonheart Spaulders", place = "tailoring", skill = 300, boe = true,
			how = "needs Hyjal reputation and a raid material" },
		backup = { id = 14538, name = "Deadwalker Mantle", place = "scholo", how = "Rattlegore", drop = 12.1 } },
	{ key = "back", slot = "Back",
		best = { id = 272411, name = "Arcanoweave Cloak", place = "pix", real = 75 },
		backup = { id = 279269, name = "Fel Cape", place = "tailoring", skill = 300, boe = true } },
	{ key = "chest", slot = "Chest",
		best = { id = 14153, name = "Robe of the Void", place = "tailoring", skill = 295 },
		backup = { id = 14136, name = "Robe of Winter Night", place = "tailoring", skill = 245, boe = true } },
	{ key = "wrists", slot = "Wrists",
		best = { id = 21186, name = "Rockfury Bracers", place = "silithus",
			how = "quest: Stalwart's Battlegear, Cenarion Circle Revered" },
		backup = { id = 18497, name = "Sublime Wristguards", place = "dm", how = "Guard Mol'dar" } },
	{ key = "hands", slot = "Hands",
		best = { id = 18407, name = "Felcloth Gloves", place = "tailoring", skill = 280, boe = true },
		backup = { id = 14146, name = "Gloves of Spell Mastery", place = "tailoring", boe = true } },
	{ key = "waist", slot = "Waist",
		-- Guides disagree on 295 or 300; the higher one is safe.
		best = { id = 18405, name = "Belt of the Archmage", place = "tailoring", skill = 300, boe = true },
		backup = { id = 11662, name = "Ban'thok Sash", place = "brd", how = "Ok'thor the Breaker", drop = 25.7 } },
	{ key = "legs", slot = "Legs",
		best = { id = 22342, name = "Leggings of Torment", place = "ubrs", how = "Lord Valthalak", drop = 22.6 },
		backup = { id = 13170, name = "Skyshroud Leggings", place = "lbrs", how = "Highlord Omokk", drop = 14 } },
	{ key = "feet", slot = "Feet",
		best = { id = 11822, name = "Omnicast Boots", place = "brd", how = "Golem Lord Argelmach", drop = 20.7 },
		backup = { id = 254113, name = "Black Sandals", place = "tailoring", skill = 235 } },
	{ key = "ring1", slot = "Ring 1",
		best = { id = 22339, name = "Rune Band of Wizardry", place = "ubrs", how = "Lord Valthalak", drop = 24.4 },
		backup = { id = 12545, name = "Eye of Orgrimmar", place = "brd", how = "quest: The Princess Saved?" } },
	{ key = "ring2", slot = "Ring 2",
		best = { id = 22433, name = "Don Mauricio's Band of Domination", place = "scholo", how = "Darkmaster Gandling", drop = 12.5 },
		backup = { id = 272406, name = "Channeler's Ring", place = "pix", real = 75 } },
	{ key = "trinket1", slot = "Trinket 1",
		best = { id = 272438, name = "Weakness Analyzer", place = "pix", real = 125 },
		backup = { id = 12930, name = "Briarwood Reed", place = "ubrs", how = "Jed Runewatcher (rare)", drop = 34.6 } },
	{ key = "trinket2", slot = "Trinket 2",
		best = { id = 18467, name = "Royal Seal of Eldre'Thalas", place = "dm", how = "quest: Harnessing Shadows" },
		backup = { id = 13968, name = "Eye of the Beast", place = "ubrs", how = "quest: For The Horde!" } },
	{ key = "staff", slot = "Staff",
		best = { id = 13937, name = "Headmaster's Charge", place = "scholo", how = "Darkmaster Gandling", drop = 1.9 },
		backup = { id = 18534, name = "Rod of the Ogre Magi", place = "dm", how = "Gordok Tribute" } },
	{ key = "wand", slot = "Wand",
		best = { id = 13396, name = "Skul's Ghastly Touch", place = "strat", how = "Skul (rare)", drop = 27.7 },
		backup = { id = 13938, name = "Bonecreeper Stylus", place = "scholo", how = "Darkmaster Gandling", drop = 12.4 } },
}
