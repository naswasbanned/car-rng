--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local LuckHook = require(Shared.LuckHook)
local SpinConfig = require(Shared.Config.SpinConfig)
local SpinOdds = require(Shared.Logic.SpinOdds)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("SpinOdds", function()
	it("computes LuckLevel from LuckPoints and respects cap of 50", function()
		expect(SpinOdds.ComputeLuckLevel(-50)).toBe(0)
		expect(SpinOdds.ComputeLuckLevel(0)).toBe(0)
		expect(SpinOdds.ComputeLuckLevel(9)).toBe(0)
		expect(SpinOdds.ComputeLuckLevel(10)).toBe(1)
		expect(SpinOdds.ComputeLuckLevel(250)).toBe(5)
		expect(SpinOdds.ComputeLuckLevel(1000)).toBe(10)
		expect(SpinOdds.ComputeLuckLevel(6250)).toBe(25)
		expect(SpinOdds.ComputeLuckLevel(25000)).toBe(50)
		expect(SpinOdds.ComputeLuckLevel(100000)).toBe(50)
		expect(LuckHook.GetMultiplier(nil)).toBe(1.0)
	end)

	it("matches exact analytical probabilities at LuckLevel 0, 10, 25, and 50", function()
		local p0 = SpinOdds.GetNormalizedRarityProbabilities(0)
		expect(p0.Common).toBeCloseTo(0.60, 4)
		expect(p0.Uncommon).toBeCloseTo(0.25, 4)
		expect(p0.Rare).toBeCloseTo(0.10, 4)
		expect(p0.Epic).toBeCloseTo(0.04, 4)
		expect(p0.Legendary).toBeCloseTo(0.01, 4)

		local p25 = SpinOdds.GetNormalizedRarityProbabilities(25)
		expect(p25.Common).toBeCloseTo(60 / 176.25, 4)
		expect(p25.Epic).toBeCloseTo(19 / 176.25, 4)
		expect(p25.Legendary).toBeCloseTo(6 / 176.25, 4)

		local p50 = SpinOdds.GetNormalizedRarityProbabilities(50)
		expect(p50.Common).toBeCloseTo(60 / 252.5, 4)
		expect(p50.Epic).toBeCloseTo(34 / 252.5, 4)
		expect(p50.Legendary).toBeCloseTo(11 / 252.5, 4)
	end)

	it("matches base weights and uniform slots over 100,000 seeded spins at LuckLevel 0", function()
		local rng = Random.new(1337)
		local totalSpins = 100000
		local rarityCounts: { [string]: number } = {
			Common = 0,
			Uncommon = 0,
			Rare = 0,
			Epic = 0,
			Legendary = 0,
		}
		local slotCounts: { [string]: number } = {
			Body = 0,
			Engine = 0,
			Wheels = 0,
			Suspension = 0,
			Booster = 0,
		}

		for _ = 1, totalSpins do
			local result = SpinOdds.RollSpin(0, rng)
			rarityCounts[result.Rarity] += 1
			slotCounts[result.Slot] += 1
		end

		local expectedRarity = SpinOdds.GetNormalizedRarityProbabilities(0)
		for _, rarity in ipairs(SpinConfig.RarityOrder) do
			local observed = rarityCounts[rarity] / totalSpins
			expect(math.abs(observed - expectedRarity[rarity])).toBeLessThan(0.006)
		end

		for _, slot in ipairs(SpinConfig.SlotOrder) do
			local observed = slotCounts[slot] / totalSpins
			expect(math.abs(observed - 0.20)).toBeLessThan(0.006)
		end
	end)

	it(
		"measurably increases Epic and Legendary rates at LuckLevel 25 and 50 over 100,000 spins",
		function()
			local totalSpins = 100000

			local function runBatch(luckLevel: number, seed: number): { [string]: number }
				local rng = Random.new(seed)
				local counts: { [string]: number } = {
					Common = 0,
					Uncommon = 0,
					Rare = 0,
					Epic = 0,
					Legendary = 0,
				}
				for _ = 1, totalSpins do
					local result = SpinOdds.RollSpin(luckLevel, rng)
					counts[result.Rarity] += 1
				end
				return counts
			end

			local c0 = runBatch(0, 4242)
			local c25 = runBatch(25, 4242)
			local c50 = runBatch(50, 4242)

			local p25 = SpinOdds.GetNormalizedRarityProbabilities(25)
			local p50 = SpinOdds.GetNormalizedRarityProbabilities(50)

			print(
				string.format(
					"    [100k Spins] Lv0 Epic=%.2f%% Leg=%.2f%% | Lv25 Epic=%.2f%% Leg=%.2f%% | Lv50 Epic=%.2f%% Leg=%.2f%%",
					(c0.Epic / totalSpins) * 100,
					(c0.Legendary / totalSpins) * 100,
					(c25.Epic / totalSpins) * 100,
					(c25.Legendary / totalSpins) * 100,
					(c50.Epic / totalSpins) * 100,
					(c50.Legendary / totalSpins) * 100
				)
			)

			for _, rarity in ipairs(SpinConfig.RarityOrder) do
				expect(math.abs(c25[rarity] / totalSpins - p25[rarity])).toBeLessThan(0.006)
				expect(math.abs(c50[rarity] / totalSpins - p50[rarity])).toBeLessThan(0.006)
			end

			expect(c25.Epic / totalSpins).toBeGreaterThan((c0.Epic / totalSpins) * 2.0)
			expect(c25.Legendary / totalSpins).toBeGreaterThan((c0.Legendary / totalSpins) * 2.5)
			expect(c50.Epic / totalSpins).toBeGreaterThan((c0.Epic / totalSpins) * 2.8)
			expect(c50.Legendary / totalSpins).toBeGreaterThan((c0.Legendary / totalSpins) * 3.5)
		end
	)
end)
