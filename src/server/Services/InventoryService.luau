--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local Leveling = require(Shared.Logic.Leveling)
local StatCalculator = require(Shared.Logic.StatCalculator)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Signal)
local Types = require(Shared.Types)

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)

local EQUIP_RATE_LIMIT_SECONDS = 0.15

local InventoryService = {}

InventoryService.PartGranted = Signal.new() :: Signal.Signal<Player, Types.LevelUpResult>
InventoryService.LoadoutChanged = Signal.new() :: Signal.Signal<Player, Types.EquippedLoadout>

local runModes: { [Player]: Types.PlayerRunMode } = {}
local started = false

function InventoryService.GetRunMode(player: Player): Types.PlayerRunMode
	local mode: Types.PlayerRunMode? = runModes[player]
	return if mode ~= nil then mode else "Hub"
end

function InventoryService.SetRunMode(player: Player, mode: Types.PlayerRunMode)
	runModes[player] = mode
end

function InventoryService.IsInActiveRun(player: Player): boolean
	return InventoryService.GetRunMode(player) ~= "Hub"
end

function InventoryService.GrantPart(
	player: Player,
	partId: string,
	copiesToAdd: number?
): Types.LevelUpResult?
	local part = PartCatalog.GetPart(partId)
	if part == nil then
		return nil
	end

	local profile = DataService.GetProfile(player)
	if profile == nil then
		return nil
	end

	local existing = profile.OwnedParts[partId]
	local result = Leveling.AddCopies(existing, partId, copiesToAdd)
	local saved = DataService.SetOwnedPart(player, result.Record)
	if not saved then
		return nil
	end

	InventoryService.PartGranted:Fire(player, result)
	return result
end

function InventoryService.EquipPart(
	player: Player,
	slot: Types.Slot,
	partId: string
): (boolean, Types.ErrorCode?)
	local profile = DataService.GetProfile(player)
	if profile == nil then
		return false, "INVALID_PAYLOAD"
	end

	if InventoryService.IsInActiveRun(player) then
		return false, "IN_ACTIVE_RUN"
	end

	local part = PartCatalog.GetPart(partId)
	if part == nil then
		return false, "INVALID_PAYLOAD"
	end

	if part.Slot ~= slot then
		return false, "WRONG_SLOT"
	end

	if profile.OwnedParts[partId] == nil then
		return false, "PART_NOT_OWNED"
	end

	local ok = DataService.SetEquipped(player, slot, partId)
	if not ok then
		return false, "INVALID_PAYLOAD"
	end

	InventoryService.LoadoutChanged:Fire(player, profile.Equipped)
	return true, nil
end

function InventoryService.GetComputedStats(player: Player): Types.ComputedCarStats?
	local profile = DataService.GetProfile(player)
	if profile == nil then
		return nil
	end
	return StatCalculator.ComputeCarStats(profile.Equipped, profile.OwnedParts)
end

local function handleEquipRequest(player: Player, payload: unknown)
	local equipResultRemote = Remotes.GetServerEvent("EquipResult")

	if not RateLimiter.CheckAndConsume(player, "RequestEquipPart", EQUIP_RATE_LIMIT_SECONDS) then
		local resp: Types.EquipResultPayload = {
			Ok = false,
			Reason = "RATE_LIMITED",
		}
		equipResultRemote:FireClient(player, resp)
		return
	end

	local slot: Types.Slot?, partId: string? = RateLimiter.ParseEquipPayload(payload)
	if slot == nil or partId == nil then
		local resp: Types.EquipResultPayload = {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
		}
		equipResultRemote:FireClient(player, resp)
		return
	end

	local ok: boolean, reason: Types.ErrorCode? = InventoryService.EquipPart(player, slot, partId)
	if not ok then
		local resp: Types.EquipResultPayload = {
			Ok = false,
			Reason = reason,
		}
		equipResultRemote:FireClient(player, resp)
		return
	end

	local profile = DataService.GetProfile(player)
	local resp: Types.EquipResultPayload = {
		Ok = true,
		Slot = slot,
		PartId = partId,
		Equipped = if profile ~= nil then profile.Equipped else nil,
	}
	equipResultRemote:FireClient(player, resp)
end

function InventoryService.Init()
	DataService.ProfileLoaded:Connect(function(player: Player)
		runModes[player] = "Hub"
	end)

	DataService.BeforeProfileEnd:Connect(function(player: Player)
		runModes[player] = nil
	end)
end

function InventoryService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetServerEvent("RequestEquipPart").OnServerEvent:Connect(handleEquipRequest)
end

return InventoryService
