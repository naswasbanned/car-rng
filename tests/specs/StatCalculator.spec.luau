--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local StatCalculator = require(Shared.Logic.StatCalculator)
local Types = require(Shared.Types)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("StatCalculator", function()
	it("sums all 5 Common Lv 1 starter parts accurately", function()
		local equipped: Types.EquippedLoadout = {
			Body = "body_common",
			Engine = "engine_common",
			Wheels = "wheels_common",
			Suspension = "suspension_common",
			Booster = "booster_common",
		}
		local owned: { [string]: Types.OwnedPartRecord } = {
			body_common = { Id = "body_common", Level = 1, Copies = 0 },
			engine_common = { Id = "engine_common", Level = 1, Copies = 0 },
			wheels_common = { Id = "wheels_common", Level = 1, Copies = 0 },
			suspension_common = { Id = "suspension_common", Level = 1, Copies = 0 },
			booster_common = { Id = "booster_common", Level = 1, Copies = 0 },
		}

		local stats = StatCalculator.ComputeCarStats(equipped, owned)
		-- 10+16+12+4+8 = 50 TopSpeed; 6+12+6+4+10 = 38 Accel; 10+2+14+12+4 = 42 Handling; 18+6+4+8+4 = 40 Fuel
		expect(stats.TopSpeed).toBe(50)
		expect(stats.Acceleration).toBe(38)
		expect(stats.Handling).toBe(42)
		expect(stats.Fuel).toBe(40)
		expect(stats.BoostStrength).toBe(25)
		expect(stats.BoostDuration).toBe(1.5)
		expect(stats.BoostCooldown).toBe(6.0)
	end)

	it("applies +8% per level multiplier per slot and scales BoostStrength", function()
		local equipped: Types.EquippedLoadout = {
			Body = "body_divine",
			Engine = "engine_mythic",
			Wheels = "wheels_legendary",
			Suspension = "suspension_rare",
			Booster = "booster_divine",
		}
		local owned: { [string]: Types.OwnedPartRecord } = {
			body_divine = { Id = "body_divine", Level = 10, Copies = 0 }, -- 1.72x
			engine_mythic = { Id = "engine_mythic", Level = 6, Copies = 0 }, -- 1.40x
			wheels_legendary = { Id = "wheels_legendary", Level = 1, Copies = 0 }, -- 1.00x
			suspension_rare = { Id = "suspension_rare", Level = 3, Copies = 0 }, -- 1.16x
			booster_divine = { Id = "booster_divine", Level = 5, Copies = 0 }, -- 1.32x
		}

		local stats = StatCalculator.ComputeCarStats(equipped, owned)
		local expectedTopSpeed = 64 * 1.72 + 68 * 1.40 + 35 * 1.00 + 8 * 1.16 + 44 * 1.32
		local expectedAccel = 40 * 1.72 + 52 * 1.40 + 22 * 1.00 + 8 * 1.16 + 58 * 1.32
		local expectedHandling = 48 * 1.72 + 10 * 1.40 + 44 * 1.00 + 25 * 1.16 + 16 * 1.32
		local expectedFuel = 78 * 1.72 + 18 * 1.40 + 10 * 1.00 + 15 * 1.16 + 16 * 1.32

		expect(stats.TopSpeed).toBeCloseTo(expectedTopSpeed, 4)
		expect(stats.Acceleration).toBeCloseTo(expectedAccel, 4)
		expect(stats.Handling).toBeCloseTo(expectedHandling, 4)
		expect(stats.Fuel).toBeCloseTo(expectedFuel, 4)
		expect(stats.BoostStrength).toBeCloseTo(120 * 1.32, 4)
		expect(stats.BoostDuration).toBe(3.2)
		expect(stats.BoostCooldown).toBe(3.2)
	end)

	it("ignores unowned or wrong-slot equipped part IDs safely", function()
		local equipped: Types.EquippedLoadout = {
			Body = "engine_common", -- wrong slot
			Engine = "missing_part", -- unknown
			Wheels = "wheels_rare", -- unowned
			Suspension = "suspension_common",
			Booster = "booster_common",
		}
		local owned: { [string]: Types.OwnedPartRecord } = {
			engine_common = { Id = "engine_common", Level = 1, Copies = 0 },
			suspension_common = { Id = "suspension_common", Level = 1, Copies = 0 },
			booster_common = { Id = "booster_common", Level = 1, Copies = 0 },
		}

		local stats = StatCalculator.ComputeCarStats(equipped, owned)
		expect(stats.TopSpeed).toBe(12) -- 4 + 8
		expect(stats.Acceleration).toBe(14) -- 4 + 10
		expect(stats.Handling).toBe(16) -- 12 + 4
		expect(stats.Fuel).toBe(12) -- 8 + 4
	end)
end)
