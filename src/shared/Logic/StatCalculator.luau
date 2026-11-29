--!strict

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local SpinConfig = require(script.Parent.Parent.Config.SpinConfig)
local Leveling = require(script.Parent.Leveling)
local Types = require(script.Parent.Parent.Types)

local StatCalculator = {}

local function getEquippedId(equipped: Types.EquippedLoadout, slot: Types.Slot): string
	if slot == "Body" then
		return equipped.Body
	elseif slot == "Engine" then
		return equipped.Engine
	elseif slot == "Wheels" then
		return equipped.Wheels
	elseif slot == "Suspension" then
		return equipped.Suspension
	else
		return equipped.Booster
	end
end

function StatCalculator.ComputePartStats(part: Types.PartDefinition, level: number): Types.CarStats
	local mult = Leveling.GetLevelMultiplier(level)
	return {
		TopSpeed = part.BaseStats.TopSpeed * mult,
		Acceleration = part.BaseStats.Acceleration * mult,
		Handling = part.BaseStats.Handling * mult,
		Fuel = part.BaseStats.Fuel * mult,
	}
end

function StatCalculator.ComputeCarStats(
	equipped: Types.EquippedLoadout,
	ownedParts: { [string]: Types.OwnedPartRecord }
): Types.ComputedCarStats
	local totalTopSpeed = 0
	local totalAcceleration = 0
	local totalHandling = 0
	local totalFuel = 0
	local boostStrength = 0
	local boostDuration = 0
	local boostCooldown = 0

	for i = 1, SpinConfig.SlotCount do
		local slot: Types.Slot = SpinConfig.GetSlotAt(i)
		local partId = getEquippedId(equipped, slot)
		local part = PartCatalog.GetPart(partId)
		local owned = ownedParts[partId]

		if part ~= nil and owned ~= nil and part.Slot == slot then
			local mult = Leveling.GetLevelMultiplier(owned.Level)
			totalTopSpeed += part.BaseStats.TopSpeed * mult
			totalAcceleration += part.BaseStats.Acceleration * mult
			totalHandling += part.BaseStats.Handling * mult
			totalFuel += part.BaseStats.Fuel * mult

			if slot == "Booster" and part.BoosterStats ~= nil then
				boostStrength = part.BoosterStats.BoostStrength * mult
				boostDuration = part.BoosterStats.BoostDuration
				boostCooldown = part.BoosterStats.BoostCooldown
			end
		end
	end

	return {
		TopSpeed = totalTopSpeed,
		Acceleration = totalAcceleration,
		Handling = totalHandling,
		Fuel = totalFuel,
		BoostStrength = boostStrength,
		BoostDuration = boostDuration,
		BoostCooldown = boostCooldown,
	}
end

return table.freeze(StatCalculator)
