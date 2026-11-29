--!strict

local Types = require(script.Parent.Parent.Types)

local slotOrder: { Types.Slot } = {
	"Body" :: Types.Slot,
	"Engine",
	"Wheels",
	"Suspension",
	"Booster",
}

local rarityOrder: { Types.NormalRarity } = {
	"Common" :: Types.NormalRarity,
	"Uncommon",
	"Rare",
	"Epic",
	"Legendary",
}

local rarityWeights: { [Types.NormalRarity]: number } = {
	Common = 60,
	Uncommon = 25,
	Rare = 10,
	Epic = 4,
	Legendary = 1,
}

local rarityTierIndex: { [Types.NormalRarity]: number } = {
	Common = 0,
	Uncommon = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
}

table.freeze(slotOrder)
table.freeze(rarityOrder)
table.freeze(rarityWeights)
table.freeze(rarityTierIndex)

local SpinConfig = {
	SlotOrder = slotOrder,
	RarityOrder = rarityOrder,
	SlotCount = #slotOrder,
	RarityCount = #rarityOrder,
	RarityWeights = rarityWeights,
	RarityTierIndex = rarityTierIndex,
	LuckWeightScalePerLevel = 0.05,
	MaxLuckLevel = 50,
	LuckPointsPerSquare = 10,
	WheelAnimationSeconds = 1.5,
	SkipAvailableAfterSeconds = 0.35,
	RateLimitSeconds = 0.5,
}

function SpinConfig.GetSlotAt(index: number): Types.Slot
	return slotOrder[index]
end

function SpinConfig.GetRarityAt(index: number): Types.NormalRarity
	return rarityOrder[index]
end

table.freeze(SpinConfig)
return SpinConfig
