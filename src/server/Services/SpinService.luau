--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local SpinConfig = require(Shared.Config.SpinConfig)
local SpinOdds = require(Shared.Logic.SpinOdds)
local LuckHook = require(Shared.LuckHook)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(script.Parent.RateLimiter)

local SpinService = {}

local serverRng = Random.new()
local started = false

function SpinService.SpinForPlayer(player: Player): Types.SpinResultPayload
	if not RateLimiter.CheckAndConsume(player, "RequestSpin", SpinConfig.RateLimitSeconds) then
		return {
			Ok = false,
			Reason = "RATE_LIMITED",
		}
	end

	if not DataService.IsLoaded(player) then
		return {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
		}
	end

	if InventoryService.IsInActiveRun(player) then
		return {
			Ok = false,
			Reason = "IN_ACTIVE_RUN",
		}
	end

	local luckPoints = DataService.GetLuckPoints(player)
	local luckMultiplier = LuckHook.GetMultiplier(player)
	local effectiveLuck = SpinOdds.ComputeLuckLevel(luckPoints, luckMultiplier)

	local roll = SpinOdds.RollSpin(effectiveLuck, serverRng)
	local grantResult = InventoryService.GrantPart(player, roll.PartId, 1)
	if grantResult == nil then
		return {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
		}
	end

	return {
		Ok = true,
		PartId = roll.PartId,
		Slot = roll.Slot,
		Rarity = roll.Rarity,
		IsNew = grantResult.IsNew,
		PreviousLevel = grantResult.PreviousLevel,
		NewLevel = grantResult.NewLevel,
		Copies = grantResult.Record.Copies,
		CopiesNeeded = grantResult.CopiesNeeded,
		IsMaxLevel = grantResult.IsMaxLevel,
	}
end

local function handleSpinRequest(player: Player)
	local response = SpinService.SpinForPlayer(player)
	Remotes.GetServerEvent("SpinResult"):FireClient(player, response)
end

function SpinService.Init()
	-- No pre-start state required beyond module initialization.
end

function SpinService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetServerEvent("RequestSpin").OnServerEvent:Connect(handleSpinRequest)
end

return SpinService
