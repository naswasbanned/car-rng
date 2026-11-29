--!strict

local LevelConfig = require(script.Parent.Parent.Config.LevelConfig)
local Types = require(script.Parent.Parent.Types)

local Leveling = {}

function Leveling.GetCopiesNeededForNextLevel(level: number): number
	local floored = math.floor(level)
	if floored >= LevelConfig.MaxLevel then
		return 0
	end
	local safeLevel = math.max(1, floored)
	return LevelConfig.BaseCopiesPerLevel * safeLevel
end

function Leveling.GetLevelMultiplier(level: number): number
	local clamped = math.clamp(math.floor(level), 1, LevelConfig.MaxLevel)
	return 1 + LevelConfig.StatBonusPerLevel * (clamped - 1)
end

function Leveling.AddCopies(
	existing: Types.OwnedPartRecord?,
	partId: string,
	copiesToAdd: number?
): Types.LevelUpResult
	local count = math.max(0, math.floor(copiesToAdd or 1))
	local isNew = existing == nil
	local previousLevel = 0
	local level = 1
	local copies = 0

	if existing ~= nil then
		previousLevel = math.clamp(math.floor(existing.Level), 1, LevelConfig.MaxLevel)
		level = previousLevel
		copies = math.max(0, math.floor(existing.Copies)) + count
	else
		-- First copy unlocks the part at Level 1; any extra copies beyond 1 roll into leveling.
		copies = math.max(0, count - 1)
	end

	while level < LevelConfig.MaxLevel do
		local needed = Leveling.GetCopiesNeededForNextLevel(level)
		if needed <= 0 or copies < needed then
			break
		end
		copies -= needed
		level += 1
	end

	if level >= LevelConfig.MaxLevel then
		level = LevelConfig.MaxLevel
		copies = 0
	end

	local record: Types.OwnedPartRecord = {
		Id = partId,
		Level = level,
		Copies = copies,
	}

	local leveledUp = if isNew then level > 1 else level > previousLevel

	return {
		Record = record,
		IsNew = isNew,
		PreviousLevel = previousLevel,
		NewLevel = level,
		LeveledUp = leveledUp,
		CopiesNeeded = Leveling.GetCopiesNeededForNextLevel(level),
		IsMaxLevel = level >= LevelConfig.MaxLevel,
	}
end

return table.freeze(Leveling)
