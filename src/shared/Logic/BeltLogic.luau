--!strict

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local BeltConfig = require(script.Parent.Parent.Config.BeltConfig)
local SpinConfig = require(script.Parent.Parent.Config.SpinConfig)
local Types = require(script.Parent.Parent.Types)

local defaultRng = Random.new()

local BeltLogic = {}

function BeltLogic.GetBeltProbabilities(): { [Types.SpecialRarity]: number }
	local total = 0
	for i = 1, BeltConfig.RarityCount do
		local rarity: Types.SpecialRarity = BeltConfig.GetRarityAt(i)
		total += BeltConfig.RarityWeights[rarity]
	end

	local probs: { [Types.SpecialRarity]: number } = {
		Special = 0,
		Mythic = 0,
		Divine = 0,
	}

	if total <= 0 then
		probs["Special" :: Types.SpecialRarity] = 1
		return probs
	end

	for i = 1, BeltConfig.RarityCount do
		local rarity: Types.SpecialRarity = BeltConfig.GetRarityAt(i)
		probs[rarity] = BeltConfig.RarityWeights[rarity] / total
	end

	return probs
end

function BeltLogic.RollSpecialRarity(rng: Random?): Types.SpecialRarity
	local activeRng = rng or defaultRng
	local total = 0
	for i = 1, BeltConfig.RarityCount do
		local rarity: Types.SpecialRarity = BeltConfig.GetRarityAt(i)
		total += BeltConfig.RarityWeights[rarity]
	end

	local roll = activeRng:NextNumber(0, total)
	local cumulative = 0
	for i = 1, BeltConfig.RarityCount do
		local rarity: Types.SpecialRarity = BeltConfig.GetRarityAt(i)
		cumulative += BeltConfig.RarityWeights[rarity]
		if roll <= cumulative then
			return rarity
		end
	end

	return BeltConfig.GetRarityAt(BeltConfig.RarityCount)
end

function BeltLogic.RollBeltPart(rng: Random?): Types.PartDefinition
	local activeRng = rng or defaultRng
	local slotIndex = activeRng:NextInteger(1, SpinConfig.SlotCount)
	local slot: Types.Slot = SpinConfig.GetSlotAt(slotIndex)
	local rarity: Types.SpecialRarity = BeltLogic.RollSpecialRarity(activeRng)
	local part = PartCatalog.GetBySlotAndRarity(slot, rarity)
	assert(
		part ~= nil,
		string.format("Missing special catalog part for slot=%s rarity=%s", slot, rarity)
	)
	return part
end

function BeltLogic.GetPartPrice(rarity: Types.SpecialRarity): number
	return BeltConfig.Prices[rarity]
end

function BeltLogic.EvaluatePurchase(
	activeItems: { [string]: Types.BeltItemRecord },
	itemId: string,
	playerCoins: number
): (boolean, Types.ErrorCode?, Types.BeltItemRecord?)
	local item = activeItems[itemId]
	if item == nil then
		return false, "ITEM_UNAVAILABLE", nil
	end

	if playerCoins < item.Price then
		return false, "INSUFFICIENT_COINS", nil
	end

	return true, nil, item
end

return table.freeze(BeltLogic)
