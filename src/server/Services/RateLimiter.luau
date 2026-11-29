--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local Types = require(Shared.Types)

local RateLimiter = {}

local lastActionTimes: { [Player]: { [string]: number } } = {}

function RateLimiter.CheckAndConsume(
	player: Player,
	action: string,
	cooldownSeconds: number,
	nowOverride: number?
): boolean
	local now = if nowOverride ~= nil then nowOverride else os.clock()
	local bucket = lastActionTimes[player]
	if bucket == nil then
		bucket = {}
		lastActionTimes[player] = bucket
	end

	local prev = bucket[action]
	if prev ~= nil and (now - prev) < cooldownSeconds then
		return false
	end

	bucket[action] = now
	return true
end

function RateLimiter.ClearPlayer(player: Player)
	lastActionTimes[player] = nil
end

function RateLimiter.IsNonEmptyString(value: unknown): boolean
	return typeof(value) == "string" and #(value :: string) > 0
end

function RateLimiter.IsFiniteNumber(value: unknown): boolean
	if typeof(value) ~= "number" then
		return false
	end
	local n = value :: number
	return n == n and math.abs(n) ~= math.huge
end

function RateLimiter.ParseSlot(value: unknown): Types.Slot?
	if typeof(value) ~= "string" then
		return nil
	end
	local s = value :: string
	if s == "Body" then
		return "Body"
	elseif s == "Engine" then
		return "Engine"
	elseif s == "Wheels" then
		return "Wheels"
	elseif s == "Suspension" then
		return "Suspension"
	elseif s == "Booster" then
		return "Booster"
	end
	return nil
end

function RateLimiter.ParseEquipPayload(payload: unknown): (Types.Slot?, string?)
	if typeof(payload) ~= "table" then
		return nil, nil
	end
	local tbl = payload :: { [unknown]: unknown }
	local slot: Types.Slot? = RateLimiter.ParseSlot(tbl["Slot"])
	local partIdRaw = tbl["PartId"]
	if slot == nil or not RateLimiter.IsNonEmptyString(partIdRaw) then
		return nil, nil
	end
	local partId = partIdRaw :: string
	if PartCatalog.GetPart(partId) == nil then
		return nil, nil
	end
	return slot, partId
end

return table.freeze(RateLimiter)
