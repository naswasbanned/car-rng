--!strict

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local HubConfig = require(script.Parent.Parent.Config.HubConfig)
local LevelConfig = require(script.Parent.Parent.Config.LevelConfig)
local SpinConfig = require(script.Parent.Parent.Config.SpinConfig)
local Types = require(script.Parent.Parent.Types)

local ProfileSchema = {}

ProfileSchema.CURRENT_SCHEMA_VERSION = 1

local function getStarterIdForSlot(slot: Types.Slot): string
	if slot == "Body" then
		return HubConfig.StarterEquipped.Body
	elseif slot == "Engine" then
		return HubConfig.StarterEquipped.Engine
	elseif slot == "Wheels" then
		return HubConfig.StarterEquipped.Wheels
	elseif slot == "Suspension" then
		return HubConfig.StarterEquipped.Suspension
	else
		return HubConfig.StarterEquipped.Booster
	end
end

local function sanitizeNonNegInt(value: unknown, fallback: number): number
	if typeof(value) ~= "number" then
		return fallback
	end
	if value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.max(0, math.floor(value))
end

function ProfileSchema.CreateDefaultProfile(): Types.PlayerProfileData
	local ownedParts: { [string]: Types.OwnedPartRecord } = {}
	for i = 1, SpinConfig.SlotCount do
		local slot: Types.Slot = SpinConfig.GetSlotAt(i)
		local starterId = getStarterIdForSlot(slot)
		ownedParts[starterId] = {
			Id = starterId,
			Level = 1,
			Copies = 0,
		}
	end

	return {
		SchemaVersion = ProfileSchema.CURRENT_SCHEMA_VERSION,
		Coins = HubConfig.StarterCoins,
		LuckPoints = HubConfig.StarterLuckPoints,
		BestDistance = 0,
		OwnedParts = ownedParts,
		Equipped = {
			Body = HubConfig.StarterEquipped.Body,
			Engine = HubConfig.StarterEquipped.Engine,
			Wheels = HubConfig.StarterEquipped.Wheels,
			Suspension = HubConfig.StarterEquipped.Suspension,
			Booster = HubConfig.StarterEquipped.Booster,
		},
	}
end

function ProfileSchema.CloneProfile(data: Types.PlayerProfileData): Types.PlayerProfileData
	local ownedCopy: { [string]: Types.OwnedPartRecord } = {}
	for partId, record in pairs(data.OwnedParts) do
		ownedCopy[partId] = {
			Id = record.Id,
			Level = record.Level,
			Copies = record.Copies,
		}
	end

	return {
		SchemaVersion = data.SchemaVersion,
		Coins = data.Coins,
		LuckPoints = data.LuckPoints,
		BestDistance = data.BestDistance,
		OwnedParts = ownedCopy,
		Equipped = {
			Body = data.Equipped.Body,
			Engine = data.Equipped.Engine,
			Wheels = data.Equipped.Wheels,
			Suspension = data.Equipped.Suspension,
			Booster = data.Equipped.Booster,
		},
	}
end

local function sanitizeEquippedSlot(
	rawEquipped: { [string]: unknown }?,
	slot: Types.Slot,
	ownedParts: { [string]: Types.OwnedPartRecord }
): string
	local fallback = getStarterIdForSlot(slot)
	if rawEquipped == nil then
		return fallback
	end
	local candidate = rawEquipped[slot]
	if typeof(candidate) ~= "string" then
		return fallback
	end
	local part = PartCatalog.GetPart(candidate)
	if part == nil or part.Slot ~= slot then
		return fallback
	end
	if ownedParts[candidate] == nil then
		return fallback
	end
	return candidate
end

function ProfileSchema.MigrateAndSanitize(raw: { [string]: unknown }?): Types.PlayerProfileData
	if raw == nil or typeof(raw) ~= "table" then
		return ProfileSchema.CreateDefaultProfile()
	end

	-- Future schema migrations run sequentially here while rawVersion < CURRENT_SCHEMA_VERSION.
	local rawVersion = sanitizeNonNegInt(raw["SchemaVersion"], 0)
	local version = if rawVersion < ProfileSchema.CURRENT_SCHEMA_VERSION
		then ProfileSchema.CURRENT_SCHEMA_VERSION
		else rawVersion

	local coins = sanitizeNonNegInt(raw["Coins"], HubConfig.StarterCoins)
	local luckPoints = sanitizeNonNegInt(raw["LuckPoints"], HubConfig.StarterLuckPoints)
	local bestDistance = sanitizeNonNegInt(raw["BestDistance"], 0)

	local ownedParts: { [string]: Types.OwnedPartRecord } = {}
	local rawOwned = raw["OwnedParts"]
	if typeof(rawOwned) == "table" then
		for key, entry in pairs(rawOwned :: { [unknown]: unknown }) do
			if typeof(key) == "string" and typeof(entry) == "table" then
				local part = PartCatalog.GetPart(key)
				if part ~= nil then
					local entryTable = entry :: { [string]: unknown }
					local rawLevel = sanitizeNonNegInt(entryTable["Level"], 1)
					local level = math.clamp(rawLevel, 1, LevelConfig.MaxLevel)
					local rawCopies = sanitizeNonNegInt(entryTable["Copies"], 0)
					local copies = if level >= LevelConfig.MaxLevel then 0 else rawCopies
					ownedParts[key] = {
						Id = key,
						Level = level,
						Copies = copies,
					}
				end
			end
		end
	end

	-- Guarantee all 5 starter Common parts are always owned
	for i = 1, SpinConfig.SlotCount do
		local slot: Types.Slot = SpinConfig.GetSlotAt(i)
		local starterId = getStarterIdForSlot(slot)
		if ownedParts[starterId] == nil then
			ownedParts[starterId] = {
				Id = starterId,
				Level = 1,
				Copies = 0,
			}
		end
	end

	local rawEquipped: { [string]: unknown }? = nil
	if typeof(raw["Equipped"]) == "table" then
		rawEquipped = raw["Equipped"] :: { [string]: unknown }
	end

	local equipped: Types.EquippedLoadout = {
		Body = sanitizeEquippedSlot(rawEquipped, "Body", ownedParts),
		Engine = sanitizeEquippedSlot(rawEquipped, "Engine", ownedParts),
		Wheels = sanitizeEquippedSlot(rawEquipped, "Wheels", ownedParts),
		Suspension = sanitizeEquippedSlot(rawEquipped, "Suspension", ownedParts),
		Booster = sanitizeEquippedSlot(rawEquipped, "Booster", ownedParts),
	}

	return {
		SchemaVersion = version,
		Coins = coins,
		LuckPoints = luckPoints,
		BestDistance = bestDistance,
		OwnedParts = ownedParts,
		Equipped = equipped,
	}
end

return table.freeze(ProfileSchema)
