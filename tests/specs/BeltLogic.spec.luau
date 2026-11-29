--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local BeltConfig = require(Shared.Config.BeltConfig)
local BeltLogic = require(Shared.Logic.BeltLogic)
local SpinConfig = require(Shared.Config.SpinConfig)
local Types = require(Shared.Types)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("BeltLogic", function()
	it("rolls Special 70 / Mythic 25 / Divine 5 independent of Luck", function()
		local rng = Random.new(9001)
		local totalRolls = 50000
		local rarityCounts: { [string]: number } = {
			Special = 0,
			Mythic = 0,
			Divine = 0,
		}
		local slotCounts: { [string]: number } = {
			Body = 0,
			Engine = 0,
			Wheels = 0,
			Suspension = 0,
			Booster = 0,
		}

		for _ = 1, totalRolls do
			local part = BeltLogic.RollBeltPart(rng)
			rarityCounts[part.Rarity] += 1
			slotCounts[part.Slot] += 1
		end

		local expected = BeltLogic.GetBeltProbabilities()
		for _, rarity in ipairs(BeltConfig.RarityOrder) do
			local observed = rarityCounts[rarity] / totalRolls
			expect(math.abs(observed - expected[rarity])).toBeLessThan(0.008)
		end

		for _, slot in ipairs(SpinConfig.SlotOrder) do
			local observed = slotCounts[slot] / totalRolls
			expect(math.abs(observed - 0.20)).toBeLessThan(0.008)
		end
	end)

	it("returns exact prices for Special, Mythic, and Divine", function()
		expect(BeltLogic.GetPartPrice("Special")).toBe(500)
		expect(BeltLogic.GetPartPrice("Mythic")).toBe(5000)
		expect(BeltLogic.GetPartPrice("Divine")).toBe(50000)
	end)

	it("enforces atomic single-winner purchase eligibility", function()
		local activeItems: { [string]: Types.BeltItemRecord } = {
			item_1 = {
				ItemId = "item_1",
				PartId = "booster_mythic",
				Rarity = "Mythic",
				Price = 5000,
				SpawnTime = 100,
				Duration = 30,
			},
		}

		local poorOk, poorErr = BeltLogic.EvaluatePurchase(activeItems, "item_1", 4999)
		expect(poorOk).toBe(false)
		expect(poorErr).toBe("INSUFFICIENT_COINS")

		local ok1, err1, item1 = BeltLogic.EvaluatePurchase(activeItems, "item_1", 6000)
		expect(ok1).toBe(true)
		expect(err1).toBeNil()
		expect(item1).toBeDefined()

		-- Simulate server removing item atomically before second buyer
		activeItems["item_1"] = nil

		local ok2, err2 = BeltLogic.EvaluatePurchase(activeItems, "item_1", 99999)
		expect(ok2).toBe(false)
		expect(err2).toBe("ITEM_UNAVAILABLE")
	end)

	it("deducts coins exactly once when two rich players race to buy the same belt item", function()
		local activeItems: { [string]: Types.BeltItemRecord } = {
			divine_1 = {
				ItemId = "divine_1",
				PartId = "engine_divine",
				Rarity = "Divine",
				Price = 50000,
				SpawnTime = 200,
				Duration = 30,
			},
		}

		local coinsA = 60000
		local coinsB = 60000
		local winners = 0

		local function tryAtomicBuy(buyerCoins: number): (boolean, number, Types.ErrorCode?)
			local ok, reason, item = BeltLogic.EvaluatePurchase(activeItems, "divine_1", buyerCoins)
			if not ok or item == nil then
				return false, buyerCoins, reason
			end
			activeItems["divine_1"] = nil
			winners += 1
			return true, buyerCoins - item.Price, nil
		end

		local winA, nextA, errA = tryAtomicBuy(coinsA)
		coinsA = nextA
		local winB, nextB, errB = tryAtomicBuy(coinsB)
		coinsB = nextB

		expect(winners).toBe(1)
		expect(winA).toBe(true)
		expect(errA).toBeNil()
		expect(coinsA).toBe(10000)

		expect(winB).toBe(false)
		expect(errB).toBe("ITEM_UNAVAILABLE")
		expect(coinsB).toBe(60000)
	end)
end)
