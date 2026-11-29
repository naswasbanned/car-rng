--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local HubConfig = require(Shared.Config.HubConfig)
local ProfileSchema = require(Shared.Logic.ProfileSchema)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("ProfileSchema", function()
	it("creates a valid default starter profile at SchemaVersion 1", function()
		local profile = ProfileSchema.CreateDefaultProfile()
		expect(profile.SchemaVersion).toBe(1)
		expect(profile.Coins).toBe(0)
		expect(profile.LuckPoints).toBe(0)
		expect(profile.BestDistance).toBe(0)

		expect(profile.Equipped.Body).toBe(HubConfig.StarterEquipped.Body)
		expect(profile.Equipped.Engine).toBe(HubConfig.StarterEquipped.Engine)
		expect(profile.Equipped.Wheels).toBe(HubConfig.StarterEquipped.Wheels)
		expect(profile.Equipped.Suspension).toBe(HubConfig.StarterEquipped.Suspension)
		expect(profile.Equipped.Booster).toBe(HubConfig.StarterEquipped.Booster)

		expect(profile.OwnedParts["body_common"].Level).toBe(1)
		expect(profile.OwnedParts["engine_common"].Level).toBe(1)
		expect(profile.OwnedParts["wheels_common"].Level).toBe(1)
		expect(profile.OwnedParts["suspension_common"].Level).toBe(1)
		expect(profile.OwnedParts["booster_common"].Level).toBe(1)
	end)

	it(
		"sanitizes corrupted saves, unknown parts, out-of-range levels, and invalid equipped slots",
		function()
			local raw: { [string]: unknown } = {
				SchemaVersion = 0,
				Coins = -500,
				LuckPoints = 123.9,
				BestDistance = 0 / 0, -- NaN
				OwnedParts = {
					fake_part_999 = { Id = "fake_part_999", Level = 5, Copies = 2 },
					engine_legendary = { Id = "engine_legendary", Level = 99, Copies = 50 },
					wheels_rare = { Id = "wheels_rare", Level = 0, Copies = -3 },
				},
				Equipped = {
					Body = "engine_legendary", -- wrong slot
					Engine = "engine_legendary", -- valid & owned
					Wheels = "wheels_divine", -- not owned
					Suspension = 12345, -- wrong type
					Booster = "nonexistent", -- unknown
				},
			}

			local clean = ProfileSchema.MigrateAndSanitize(raw)
			expect(clean.SchemaVersion).toBe(1)
			expect(clean.Coins).toBe(0)
			expect(clean.LuckPoints).toBe(123)
			expect(clean.BestDistance).toBe(0)

			-- Unknown part stripped; valid owned parts clamped
			expect(clean.OwnedParts["fake_part_999"]).toBeNil()
			expect(clean.OwnedParts["engine_legendary"].Level).toBe(10)
			expect(clean.OwnedParts["engine_legendary"].Copies).toBe(0)
			expect(clean.OwnedParts["wheels_rare"].Level).toBe(1)
			expect(clean.OwnedParts["wheels_rare"].Copies).toBe(0)

			-- Missing starter parts automatically restored
			expect(clean.OwnedParts["body_common"]).toBeDefined()
			expect(clean.OwnedParts["suspension_common"]).toBeDefined()
			expect(clean.OwnedParts["booster_common"]).toBeDefined()

			-- Invalid equipped slots repaired; valid owned slot preserved
			expect(clean.Equipped.Body).toBe("body_common")
			expect(clean.Equipped.Engine).toBe("engine_legendary")
			expect(clean.Equipped.Wheels).toBe("wheels_common")
			expect(clean.Equipped.Suspension).toBe("suspension_common")
			expect(clean.Equipped.Booster).toBe("booster_common")
		end
	)

	it("deep-clones profiles without sharing mutable nested tables", function()
		local original = ProfileSchema.CreateDefaultProfile()
		local copy = ProfileSchema.CloneProfile(original)
		copy.Coins = 999
		copy.OwnedParts["body_common"].Level = 5
		copy.Equipped.Body = "body_divine"

		expect(original.Coins).toBe(0)
		expect(original.OwnedParts["body_common"].Level).toBe(1)
		expect(original.Equipped.Body).toBe("body_common")
	end)
end)
