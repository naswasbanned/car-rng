--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local PartCatalog = require(Shared.Catalog.PartCatalog)
local HubConfig = require(Shared.Config.HubConfig)
local SpinConfig = require(Shared.Config.SpinConfig)
local Types = require(Shared.Types)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

local SPECIAL_RARITIES: { Types.SpecialRarity } = { "Special", "Mythic", "Divine" }

describe("PartCatalog", function()
	it("contains 40 total parts (25 normal + 15 special)", function()
		expect(#PartCatalog.All).toBe(40)
		expect(#PartCatalog.NormalParts).toBe(25)
		expect(#PartCatalog.SpecialParts).toBe(15)
	end)

	it("indexes every slot x normal rarity and slot x special rarity", function()
		for _, slot in ipairs(SpinConfig.SlotOrder) do
			for _, rarity in ipairs(SpinConfig.RarityOrder) do
				local part = PartCatalog.GetBySlotAndRarity(slot, rarity)
				expect(part).toBeDefined()
				if part ~= nil then
					expect(part.Source).toBe("Spin")
					expect(PartCatalog.GetPart(part.Id)).toBe(part)
				end
			end

			for _, specialRarity in ipairs(SPECIAL_RARITIES) do
				local part = PartCatalog.GetBySlotAndRarity(slot, specialRarity)
				expect(part).toBeDefined()
				if part ~= nil then
					expect(part.Source).toBe("Belt")
				end
			end
		end
	end)

	it("provides BoosterStats for all 8 Booster parts and nil for non-boosters", function()
		local boosters = PartCatalog.GetPartsBySlot("Booster")
		expect(#boosters).toBe(8)
		for _, part in ipairs(PartCatalog.All) do
			if part.Slot == "Booster" then
				expect(part.BoosterStats).toBeDefined()
				if part.BoosterStats ~= nil then
					expect(part.BoosterStats.BoostStrength).toBeGreaterThan(0)
					expect(part.BoosterStats.BoostDuration).toBeGreaterThan(0)
					expect(part.BoosterStats.BoostCooldown).toBeGreaterThanOrEqual(
						part.BoosterStats.BoostDuration
					)
				end
			else
				expect(part.BoosterStats).toBeNil()
			end
		end
	end)

	it("has valid starter equipped parts", function()
		expect(PartCatalog.GetPart(HubConfig.StarterEquipped.Body)).toBeDefined()
		expect(PartCatalog.GetPart(HubConfig.StarterEquipped.Engine)).toBeDefined()
		expect(PartCatalog.GetPart(HubConfig.StarterEquipped.Wheels)).toBeDefined()
		expect(PartCatalog.GetPart(HubConfig.StarterEquipped.Suspension)).toBeDefined()
		expect(PartCatalog.GetPart(HubConfig.StarterEquipped.Booster)).toBeDefined()
	end)
end)
