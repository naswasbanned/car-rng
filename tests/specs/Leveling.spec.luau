--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local Leveling = require(Shared.Logic.Leveling)
local Types = require(Shared.Types)

local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Leveling", function()
	it("unlocks a brand new part at Level 1 with 0 copies", function()
		local res = Leveling.AddCopies(nil, "engine_rare")
		expect(res.IsNew).toBe(true)
		expect(res.PreviousLevel).toBe(0)
		expect(res.NewLevel).toBe(1)
		expect(res.LeveledUp).toBe(false)
		expect(res.Record.Level).toBe(1)
		expect(res.Record.Copies).toBe(0)
		expect(res.CopiesNeeded).toBe(1)
		expect(res.IsMaxLevel).toBe(false)
	end)

	it(
		"requires N copies to go from Level N to N+1 and reaches Lv 10 in 45 extra copies",
		function()
			local record: Types.OwnedPartRecord = {
				Id = "body_epic",
				Level = 1,
				Copies = 0,
			}

			local totalAdded = 0
			for targetLevel = 2, 10 do
				local expectedNeeded = targetLevel - 1
				for _ = 1, expectedNeeded do
					local step = Leveling.AddCopies(record, "body_epic", 1)
					totalAdded += 1
					record = step.Record
				end
				expect(record.Level).toBe(targetLevel)
				expect(record.Copies).toBe(0)
			end

			expect(totalAdded).toBe(45)
			expect(Leveling.GetLevelMultiplier(10)).toBeCloseTo(1.72, 4)

			-- Extra drop at Lv 10 stays capped cleanly
			local postCap = Leveling.AddCopies(record, "body_epic", 1)
			expect(postCap.NewLevel).toBe(10)
			expect(postCap.Record.Copies).toBe(0)
			expect(postCap.IsMaxLevel).toBe(true)
			expect(postCap.CopiesNeeded).toBe(0)
			expect(postCap.LeveledUp).toBe(false)
		end
	)

	it("handles multi-copy rollover without mutating input table", function()
		local original: Types.OwnedPartRecord = {
			Id = "wheels_common",
			Level = 1,
			Copies = 0,
		}
		-- 1 + 2 + 3 = 6 copies brings Lv 1 -> Lv 4 with 0 leftover; +1 = 7 leaves 1 copy toward Lv 5
		local res = Leveling.AddCopies(original, "wheels_common", 7)
		expect(original.Level).toBe(1)
		expect(original.Copies).toBe(0)
		expect(res.NewLevel).toBe(4)
		expect(res.Record.Copies).toBe(1)
		expect(res.CopiesNeeded).toBe(4)
		expect(res.LeveledUp).toBe(true)
	end)
end)
