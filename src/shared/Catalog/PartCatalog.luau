--!strict

local Types = require(script.Parent.Parent.Types)

local rarityColors: { [Types.Rarity]: Color3 } = {
	Common = Color3.fromRGB(156, 163, 175),
	Uncommon = Color3.fromRGB(34, 197, 94),
	Rare = Color3.fromRGB(59, 130, 246),
	Epic = Color3.fromRGB(168, 85, 247),
	Legendary = Color3.fromRGB(245, 158, 11),
	Special = Color3.fromRGB(6, 182, 212),
	Mythic = Color3.fromRGB(244, 63, 94),
	Divine = Color3.fromRGB(253, 224, 71),
}

local rarityMaterials: { [Types.Rarity]: Enum.Material } = {
	Common = Enum.Material.SmoothPlastic,
	Uncommon = Enum.Material.SmoothPlastic,
	Rare = Enum.Material.SmoothPlastic,
	Epic = Enum.Material.Metal,
	Legendary = Enum.Material.Metal,
	Special = Enum.Material.Glass,
	Mythic = Enum.Material.Metal,
	Divine = Enum.Material.Neon,
}

local validSlots: { [string]: Types.Slot } = {
	Body = "Body",
	Engine = "Engine",
	Wheels = "Wheels",
	Suspension = "Suspension",
	Booster = "Booster",
}

local function makePart(
	id: string,
	displayName: string,
	slot: Types.Slot,
	rarity: Types.Rarity,
	source: Types.PartSource,
	topSpeed: number,
	acceleration: number,
	handling: number,
	fuel: number,
	shapeStyle: string,
	accentNeon: boolean,
	boosterStats: Types.BoosterStats?
): Types.PartDefinition
	local baseStats: Types.CarStats = table.freeze({
		TopSpeed = topSpeed,
		Acceleration = acceleration,
		Handling = handling,
		Fuel = fuel,
	})

	local visual: Types.PartVisualRecipe = table.freeze({
		ShapeStyle = shapeStyle,
		AccentNeon = accentNeon,
		Material = rarityMaterials[rarity],
	})

	if boosterStats ~= nil then
		table.freeze(boosterStats)
	end

	return table.freeze({
		Id = id,
		DisplayName = displayName,
		Slot = slot,
		Rarity = rarity,
		Source = source,
		BaseStats = baseStats,
		BoosterStats = boosterStats,
		Visual = visual,
	})
end

local allParts: { Types.PartDefinition } = {
	-- Normal: Body (5)
	makePart(
		"body_common",
		"Boxy Sedan",
		"Body",
		"Common",
		"Spin",
		10,
		6,
		10,
		18,
		"Sedan",
		false,
		nil
	),
	makePart(
		"body_uncommon",
		"Sport Coupe",
		"Body",
		"Uncommon",
		"Spin",
		15,
		9,
		14,
		24,
		"Coupe",
		false,
		nil
	),
	makePart(
		"body_rare",
		"Rally Hatch",
		"Body",
		"Rare",
		"Spin",
		22,
		13,
		19,
		32,
		"Rally",
		false,
		nil
	),
	makePart("body_epic", "Aero GT", "Body", "Epic", "Spin", 30, 18, 25, 40, "Aero", false, nil),
	makePart(
		"body_legendary",
		"Solar Hyperframe",
		"Body",
		"Legendary",
		"Spin",
		40,
		24,
		32,
		50,
		"Hyperframe",
		true,
		nil
	),

	-- Normal: Engine (5)
	makePart(
		"engine_common",
		"Inline-4 Scrap",
		"Engine",
		"Common",
		"Spin",
		16,
		12,
		2,
		6,
		"Inline4",
		false,
		nil
	),
	makePart(
		"engine_uncommon",
		"Twin-Cam V6",
		"Engine",
		"Uncommon",
		"Spin",
		24,
		18,
		3,
		8,
		"V6",
		false,
		nil
	),
	makePart(
		"engine_rare",
		"Turbocharged V8",
		"Engine",
		"Rare",
		"Spin",
		34,
		25,
		4,
		10,
		"TurboV8",
		false,
		nil
	),
	makePart(
		"engine_epic",
		"Twin-Turbo V10",
		"Engine",
		"Epic",
		"Spin",
		46,
		34,
		6,
		12,
		"TwinTurboV10",
		true,
		nil
	),
	makePart(
		"engine_legendary",
		"Fusion V12 Core",
		"Engine",
		"Legendary",
		"Spin",
		60,
		44,
		8,
		15,
		"FusionV12",
		true,
		nil
	),

	-- Normal: Wheels (5)
	makePart(
		"wheels_common",
		"Steel Rollers",
		"Wheels",
		"Common",
		"Spin",
		12,
		6,
		14,
		4,
		"Steel",
		false,
		nil
	),
	makePart(
		"wheels_uncommon",
		"Street Treads",
		"Wheels",
		"Uncommon",
		"Spin",
		16,
		9,
		20,
		5,
		"Tread",
		false,
		nil
	),
	makePart(
		"wheels_rare",
		"Grip Slicks",
		"Wheels",
		"Rare",
		"Spin",
		22,
		13,
		27,
		6,
		"Slick",
		false,
		nil
	),
	makePart(
		"wheels_epic",
		"Carbon Alloys",
		"Wheels",
		"Epic",
		"Spin",
		28,
		17,
		35,
		8,
		"Alloy",
		false,
		nil
	),
	makePart(
		"wheels_legendary",
		"Apex Mag-Tires",
		"Wheels",
		"Legendary",
		"Spin",
		35,
		22,
		44,
		10,
		"Mag",
		true,
		nil
	),

	-- Normal: Suspension (5)
	makePart(
		"suspension_common",
		"Leaf Springs",
		"Suspension",
		"Common",
		"Spin",
		4,
		4,
		12,
		8,
		"Leaf",
		false,
		nil
	),
	makePart(
		"suspension_uncommon",
		"Coil Struts",
		"Suspension",
		"Uncommon",
		"Spin",
		6,
		6,
		18,
		11,
		"Coil",
		false,
		nil
	),
	makePart(
		"suspension_rare",
		"Gas Shocks",
		"Suspension",
		"Rare",
		"Spin",
		8,
		8,
		25,
		15,
		"Gas",
		false,
		nil
	),
	makePart(
		"suspension_epic",
		"Active Hydraulics",
		"Suspension",
		"Epic",
		"Spin",
		11,
		11,
		33,
		20,
		"Hydraulic",
		false,
		nil
	),
	makePart(
		"suspension_legendary",
		"Mag-Lev Dampers",
		"Suspension",
		"Legendary",
		"Spin",
		14,
		14,
		42,
		25,
		"MagLev",
		true,
		nil
	),

	-- Normal: Booster (5)
	makePart(
		"booster_common",
		"Spark Exhaust",
		"Booster",
		"Common",
		"Spin",
		8,
		10,
		4,
		4,
		"SinglePipe",
		false,
		{
			BoostStrength = 25,
			BoostDuration = 1.5,
			BoostCooldown = 6.0,
		}
	),
	makePart(
		"booster_uncommon",
		"Nitro Canister",
		"Booster",
		"Uncommon",
		"Spin",
		12,
		15,
		5,
		5,
		"DualPipe",
		false,
		{
			BoostStrength = 35,
			BoostDuration = 1.8,
			BoostCooldown = 5.5,
		}
	),
	makePart(
		"booster_rare",
		"Twin Afterburner",
		"Booster",
		"Rare",
		"Spin",
		16,
		21,
		6,
		6,
		"Afterburner",
		false,
		{
			BoostStrength = 48,
			BoostDuration = 2.0,
			BoostCooldown = 5.0,
		}
	),
	makePart(
		"booster_epic",
		"Plasma Thruster",
		"Booster",
		"Epic",
		"Spin",
		22,
		28,
		8,
		8,
		"Plasma",
		true,
		{
			BoostStrength = 62,
			BoostDuration = 2.3,
			BoostCooldown = 4.5,
		}
	),
	makePart(
		"booster_legendary",
		"Starlight Jet",
		"Booster",
		"Legendary",
		"Spin",
		28,
		36,
		10,
		10,
		"Starlight",
		true,
		{
			BoostStrength = 80,
			BoostDuration = 2.6,
			BoostCooldown = 4.0,
		}
	),

	-- Special: Body (3)
	makePart(
		"body_special",
		"Prism Roadster",
		"Body",
		"Special",
		"Belt",
		26,
		15,
		22,
		36,
		"Roadster",
		false,
		nil
	),
	makePart(
		"body_mythic",
		"Crimson Phantom",
		"Body",
		"Mythic",
		"Belt",
		46,
		28,
		36,
		58,
		"Phantom",
		true,
		nil
	),
	makePart(
		"body_divine",
		"Celestia Sovereign",
		"Body",
		"Divine",
		"Belt",
		64,
		40,
		48,
		78,
		"Sovereign",
		true,
		nil
	),

	-- Special: Engine (3)
	makePart(
		"engine_special",
		"Cryo Turbine",
		"Engine",
		"Special",
		"Belt",
		40,
		30,
		5,
		11,
		"Cryo",
		false,
		nil
	),
	makePart(
		"engine_mythic",
		"Hellfire Reactor",
		"Engine",
		"Mythic",
		"Belt",
		68,
		52,
		10,
		18,
		"Reactor",
		true,
		nil
	),
	makePart(
		"engine_divine",
		"Aether Singularity",
		"Engine",
		"Divine",
		"Belt",
		94,
		72,
		14,
		24,
		"Singularity",
		true,
		nil
	),

	-- Special: Wheels (3)
	makePart(
		"wheels_special",
		"Glaze Slicks",
		"Wheels",
		"Special",
		"Belt",
		25,
		15,
		31,
		7,
		"Glaze",
		false,
		nil
	),
	makePart(
		"wheels_mythic",
		"Razor Blades",
		"Wheels",
		"Mythic",
		"Belt",
		40,
		26,
		50,
		12,
		"Razor",
		true,
		nil
	),
	makePart(
		"wheels_divine",
		"Halo Gyro-Wheels",
		"Wheels",
		"Divine",
		"Belt",
		56,
		36,
		66,
		16,
		"Halo",
		true,
		nil
	),

	-- Special: Suspension (3)
	makePart(
		"suspension_special",
		"Frost Dampers",
		"Suspension",
		"Special",
		"Belt",
		10,
		10,
		29,
		18,
		"Frost",
		false,
		nil
	),
	makePart(
		"suspension_mythic",
		"Pulse Stabilizers",
		"Suspension",
		"Mythic",
		"Belt",
		17,
		17,
		48,
		29,
		"Pulse",
		true,
		nil
	),
	makePart(
		"suspension_divine",
		"Zero-G Floaters",
		"Suspension",
		"Divine",
		"Belt",
		24,
		24,
		64,
		40,
		"ZeroG",
		true,
		nil
	),

	-- Special: Booster (3)
	makePart(
		"booster_special",
		"Ice-Jet Thruster",
		"Booster",
		"Special",
		"Belt",
		19,
		25,
		7,
		7,
		"IceJet",
		false,
		{
			BoostStrength = 55,
			BoostDuration = 2.2,
			BoostCooldown = 4.8,
		}
	),
	makePart(
		"booster_mythic",
		"Nova Surge",
		"Booster",
		"Mythic",
		"Belt",
		32,
		42,
		12,
		12,
		"Nova",
		true,
		{
			BoostStrength = 92,
			BoostDuration = 2.8,
			BoostCooldown = 3.8,
		}
	),
	makePart(
		"booster_divine",
		"Helios Warp Drive",
		"Booster",
		"Divine",
		"Belt",
		44,
		58,
		16,
		16,
		"Helios",
		true,
		{
			BoostStrength = 120,
			BoostDuration = 3.2,
			BoostCooldown = 3.2,
		}
	),
}

local byId: { [string]: Types.PartDefinition } = {}
local normalParts: { Types.PartDefinition } = {}
local specialParts: { Types.PartDefinition } = {}
local bySlotAndRarity: { [Types.Slot]: { [Types.Rarity]: Types.PartDefinition } } = {
	Body = {},
	Engine = {},
	Wheels = {},
	Suspension = {},
	Booster = {},
}
local bySlot: { [Types.Slot]: { Types.PartDefinition } } = {
	Body = {},
	Engine = {},
	Wheels = {},
	Suspension = {},
	Booster = {},
}

for _, part in ipairs(allParts) do
	assert(byId[part.Id] == nil, "Duplicate part id in PartCatalog: " .. part.Id)
	byId[part.Id] = part
	if part.Source == "Spin" then
		table.insert(normalParts, part)
	else
		table.insert(specialParts, part)
	end
	bySlotAndRarity[part.Slot][part.Rarity] = part
	table.insert(bySlot[part.Slot], part)
end

table.freeze(rarityColors)
table.freeze(rarityMaterials)
table.freeze(validSlots)
table.freeze(allParts)
table.freeze(byId)
table.freeze(normalParts)
table.freeze(specialParts)
for _, slotMap in pairs(bySlotAndRarity) do
	table.freeze(slotMap)
end
table.freeze(bySlotAndRarity)
for _, slotList in pairs(bySlot) do
	table.freeze(slotList)
end
table.freeze(bySlot)

local PartCatalog = {
	RarityColors = rarityColors,
	RarityMaterials = rarityMaterials,
	All = allParts,
	ById = byId,
	NormalParts = normalParts,
	SpecialParts = specialParts,
}

function PartCatalog.GetPart(partId: string): Types.PartDefinition?
	return byId[partId]
end

function PartCatalog.GetBySlotAndRarity(
	slot: Types.Slot,
	rarity: Types.Rarity
): Types.PartDefinition?
	local slotMap = bySlotAndRarity[slot]
	if slotMap == nil then
		return nil
	end
	return slotMap[rarity]
end

function PartCatalog.GetPartsBySlot(slot: Types.Slot): { Types.PartDefinition }
	return bySlot[slot] or {}
end

function PartCatalog.GetRarityColor(rarity: Types.Rarity): Color3
	return rarityColors[rarity]
end

function PartCatalog.IsValidSlot(value: string): boolean
	return validSlots[value] ~= nil
end

return table.freeze(PartCatalog)
