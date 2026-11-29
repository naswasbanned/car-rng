--!strict

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local SpinConfig = require(script.Parent.Parent.Config.SpinConfig)
local Types = require(script.Parent.Parent.Types)

local defaultRng = Random.new()

local SpinOdds = {}

function SpinOdds.ComputeLuckLevel(luckPoints: number, multiplier: number?): number
	local safePoints = math.max(0, luckPoints)
	local baseLevel = math.min(
		SpinConfig.MaxLuckLevel,
		math.floor(math.sqrt(safePoints / SpinConfig.LuckPointsPerSquare))
	)
	local mult = math.max(0, multiplier or 1.0)
	return math.clamp(math.floor(baseLevel * mult), 0, SpinConfig.MaxLuckLevel)
end

function SpinOdds.GetAdjustedRarityWeights(luckLevel: number): { [Types.NormalRarity]: number }
	local clampedLuck = math.clamp(luckLevel, 0, SpinConfig.MaxLuckLevel)
	local weights: { [Types.NormalRarity]: number } = {
		Common = 0,
		Uncommon = 0,
		Rare = 0,
		Epic = 0,
		Legendary = 0,
	}

	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		local baseWeight = SpinConfig.RarityWeights[rarity]
		local tierIndex = SpinConfig.RarityTierIndex[rarity]
		weights[rarity] = baseWeight
			* (1 + SpinConfig.LuckWeightScalePerLevel * clampedLuck * tierIndex)
	end

	return weights
end

function SpinOdds.GetNormalizedRarityProbabilities(
	luckLevel: number
): { [Types.NormalRarity]: number }
	local weights = SpinOdds.GetAdjustedRarityWeights(luckLevel)
	local total = 0
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		total += weights[rarity]
	end

	local probs: { [Types.NormalRarity]: number } = {
		Common = 0,
		Uncommon = 0,
		Rare = 0,
		Epic = 0,
		Legendary = 0,
	}

	if total <= 0 then
		probs["Common" :: Types.NormalRarity] = 1
		return probs
	end

	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		probs[rarity] = weights[rarity] / total
	end

	return probs
end

function SpinOdds.RollSlot(rng: Random?): Types.Slot
	local activeRng = rng or defaultRng
	local index = activeRng:NextInteger(1, SpinConfig.SlotCount)
	return SpinConfig.GetSlotAt(index)
end

function SpinOdds.RollNormalRarity(luckLevel: number, rng: Random?): Types.NormalRarity
	local activeRng = rng or defaultRng
	local weights = SpinOdds.GetAdjustedRarityWeights(luckLevel)
	local total = 0
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		total += weights[rarity]
	end

	local roll = activeRng:NextNumber(0, total)
	local cumulative = 0
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		cumulative += weights[rarity]
		if roll <= cumulative then
			return rarity
		end
	end

	return SpinConfig.GetRarityAt(SpinConfig.RarityCount)
end

function SpinOdds.RollSpin(luckLevel: number, rng: Random?): Types.SpinRollResult
	local slot: Types.Slot = SpinOdds.RollSlot(rng)
	local rarity: Types.NormalRarity = SpinOdds.RollNormalRarity(luckLevel, rng)
	local part = PartCatalog.GetBySlotAndRarity(slot, rarity)
	assert(part ~= nil, string.format("Missing catalog part for slot=%s rarity=%s", slot, rarity))
	return {
		Slot = slot,
		Rarity = rarity,
		PartId = part.Id,
	}
end

return table.freeze(SpinOdds)
