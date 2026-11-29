--!strict

local DistanceConfig = require(script.Parent.Parent.Config.DistanceConfig)
local DrivingConfig = require(script.Parent.Parent.Config.DrivingConfig)
local Types = require(script.Parent.Parent.Types)

local DrivingMath = {}

function DrivingMath.ComputeCruiseSpeed(stats: Types.ComputedCarStats): number
	local raw = DrivingConfig.BaseTopSpeedStudsPerSec
		+ stats.TopSpeed * DrivingConfig.TopSpeedStatScale
	return math.clamp(
		raw,
		DrivingConfig.BaseTopSpeedStudsPerSec,
		DrivingConfig.HardMaxSpeedStudsPerSec
	)
end

function DrivingMath.ComputeBoostSpeedBonus(stats: Types.ComputedCarStats): number
	local raw = math.max(0, stats.BoostStrength) * 0.65
	return math.min(DrivingConfig.BoostMaxSpeedBonusCap, raw)
end

function DrivingMath.ComputeAcceleration(stats: Types.ComputedCarStats): number
	return DrivingConfig.BaseAcceleration
		+ math.max(0, stats.Acceleration) * DrivingConfig.AccelerationStatScale
end

function DrivingMath.ComputeTurnRateRadPerSec(stats: Types.ComputedCarStats): number
	local deg = math.min(
		DrivingConfig.MaxTurnRateDegPerSec,
		DrivingConfig.BaseTurnRateDegPerSec
			+ math.max(0, stats.Handling) * DrivingConfig.HandlingTurnScale
	)
	return math.rad(deg)
end

function DrivingMath.ComputeMaxFuelSeconds(stats: Types.ComputedCarStats): number
	return DrivingConfig.BaseFuelSeconds
		+ math.max(0, stats.Fuel) * DrivingConfig.FuelSecondsPerStat
end

function DrivingMath.ComputeBumpSpeedRetention(suspensionStat: number): number
	local loss = math.max(0.015, 0.12 - math.max(0, suspensionStat) * 0.0007)
	return 1 - loss
end

function DrivingMath.StudsToDistanceUnits(studs: number): number
	local clamped = math.max(0, studs)
	local perUnit = math.max(0.001, DistanceConfig.StudsPerUnit)
	return math.floor(clamped / perUnit)
end

function DrivingMath.ComputeDistanceLuckGain(
	oldBest: number,
	measuredDistance: number
): (number, number)
	local safeOld = math.max(0, math.floor(oldBest))
	local safeDist = math.max(0, math.floor(measuredDistance))
	if safeDist <= safeOld then
		return 0, safeOld
	end

	local delta = safeDist - safeOld
	local luckGain = math.floor(delta / math.max(1, DistanceConfig.StudsPerLuckPoint))
	return luckGain, safeDist
end

return table.freeze(DrivingMath)
