--!strict

local Types = require(script.Parent.Parent.Types)

local rarityOrder: { Types.SpecialRarity } = {
	"Special" :: Types.SpecialRarity,
	"Mythic",
	"Divine",
}

local rarityWeights: { [Types.SpecialRarity]: number } = {
	Special = 70,
	Mythic = 25,
	Divine = 5,
}

local prices: { [Types.SpecialRarity]: number } = {
	Special = 500,
	Mythic = 5000,
	Divine = 50000,
}

table.freeze(rarityOrder)
table.freeze(rarityWeights)
table.freeze(prices)

local BeltConfig = {
	RarityOrder = rarityOrder,
	RarityCount = #rarityOrder,
	RarityWeights = rarityWeights,
	Prices = prices,
	SpawnIntervalSeconds = 6,
	TravelDurationSeconds = 30,
	BeltLengthStuds = 116,
	MaxConcurrentItems = 6,
	BuyPromptDistance = 18,
	RateLimitSeconds = 0.25,
}

function BeltConfig.GetRarityAt(index: number): Types.SpecialRarity
	return rarityOrder[index]
end

table.freeze(BeltConfig)
return BeltConfig
