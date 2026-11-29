--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local DrivingConfig = require(Shared.Config.DrivingConfig)
local DrivingMath = require(Shared.Logic.DrivingMath)
local Types = require(Shared.Types)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("DrivingMath", function()
	it("computes starter speed/fuel and clamps endgame speed and boost bonuses", function()
		local starter: Types.ComputedCarStats = {
			TopSpeed = 50,
			Acceleration = 38,
			Handling = 42,
			Fuel = 40,
			BoostStrength = 25,
			BoostDuration = 1.5,
			BoostCooldown = 6.0,
		}
		expect(DrivingMath.ComputeCruiseSpeed(starter)).toBeCloseTo(45 + 50 * 0.78, 4)
		expect(DrivingMath.ComputeMaxFuelSeconds(starter)).toBeCloseTo(16 + 40 * 0.28, 4)
		expect(DrivingMath.ComputeBoostSpeedBonus(starter)).toBeCloseTo(25 * 0.65, 4)

		local maxed: Types.ComputedCarStats = {
			TopSpeed = 500,
			Acceleration = 400,
			Handling = 400,
			Fuel = 300,
			BoostStrength = 250,
			BoostDuration = 3.2,
			BoostCooldown = 3.2,
		}
		expect(DrivingMath.ComputeCruiseSpeed(maxed)).toBe(DrivingConfig.HardMaxSpeedStudsPerSec)
		expect(DrivingMath.ComputeBoostSpeedBonus(maxed)).toBe(DrivingConfig.BoostMaxSpeedBonusCap)
	end)

	it("improves bump speed retention with higher Suspension stat", function()
		local lowRet = DrivingMath.ComputeBumpSpeedRetention(12)
		local highRet = DrivingMath.ComputeBumpSpeedRetention(160)
		expect(highRet).toBeGreaterThan(lowRet)
		expect(highRet).toBeLessThanOrEqual(0.985)
	end)

	it("awards LuckPoints only when BestDistance is beaten", function()
		local gain1, best1 = DrivingMath.ComputeDistanceLuckGain(1000, 950)
		expect(gain1).toBe(0)
		expect(best1).toBe(1000)

		local gain2, best2 = DrivingMath.ComputeDistanceLuckGain(1000, 1099)
		expect(gain2).toBe(0)
		expect(best2).toBe(1099)

		local gain3, best3 = DrivingMath.ComputeDistanceLuckGain(1000, 2250)
		expect(gain3).toBe(12)
		expect(best3).toBe(2250)
	end)
end)
