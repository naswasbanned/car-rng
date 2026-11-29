--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local DrivingMath = require(Shared.Logic.DrivingMath)
local Leveling = require(Shared.Logic.Leveling)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local AntiExploitService = require(script.Parent.AntiExploitService)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(script.Parent.RateLimiter)
local TrackService = require(script.Parent.TrackService)
local VehicleService = require(script.Parent.VehicleService)

type ActiveDistanceRun = {
	Player: Player,
	StartTime: number,
	MaxFuelSeconds: number,
	TrackStartZ: number,
	TrackLength: number,
	DiedConn: RBXScriptConnection?,
}

local DistanceTestService = {}

local activeRuns: { [Player]: ActiveDistanceRun } = {}
local started = false

local function computeSuspensionStat(profile: Types.PlayerProfileData): number
	local suspId = profile.Equipped.Suspension
	local def = PartCatalog.GetPart(suspId)
	local owned = profile.OwnedParts[suspId]
	if def == nil or owned == nil then
		return 12
	end
	return def.BaseStats.Handling * Leveling.GetLevelMultiplier(owned.Level)
end

local function cleanupRun(player: Player, returnToHub: boolean)
	local run = activeRuns[player]
	if run ~= nil then
		activeRuns[player] = nil
		if run.DiedConn ~= nil then
			run.DiedConn:Disconnect()
		end
	end
	AntiExploitService.StopTracking(player)
	VehicleService.DespawnPlayerCar(player, returnToHub)
	if InventoryService.GetRunMode(player) == "DistanceTest" then
		InventoryService.SetRunMode(player, "Hub")
	end
end

function DistanceTestService.AbortPlayerRun(player: Player, reason: string?, returnToHub: boolean?)
	if activeRuns[player] == nil then
		return
	end
	local shouldReturn = if returnToHub ~= nil then returnToHub else true
	cleanupRun(player, shouldReturn)

	if player.Parent == Players then
		local payload: Types.DistanceTestStatePayload = {
			Phase = "Aborted",
			Reason = reason,
		}
		Remotes.GetServerEvent("DistanceTestState"):FireClient(player, payload)
	end
end

local function finishRun(player: Player)
	local run = activeRuns[player]
	if run == nil then
		return
	end

	-- Server-authoritative distance only (never trusts client-submitted numbers)
	local validatedStuds = AntiExploitService.GetValidatedDistance(player)
	local car = VehicleService.GetPlayerCar(player)
	if car ~= nil and car.PrimaryPart ~= nil then
		local liveZ = math.clamp(car.PrimaryPart.Position.Z - run.TrackStartZ, 0, run.TrackLength)
		if liveZ > validatedStuds and (liveZ - validatedStuds) <= 24 then
			validatedStuds = liveZ
		end
	end

	local measuredDistance = DrivingMath.StudsToDistanceUnits(validatedStuds)
	local oldBest = DataService.GetBestDistance(player)
	local luckGain, newBest = DrivingMath.ComputeDistanceLuckGain(oldBest, measuredDistance)

	if newBest > oldBest then
		DataService.SetBestDistance(player, newBest)
	end
	if luckGain > 0 then
		DataService.AddLuckPoints(player, luckGain)
	end

	cleanupRun(player, true)

	if player.Parent == Players then
		local payload: Types.DistanceTestStatePayload = {
			Phase = "Ended",
			FinalDistance = measuredDistance,
			OldBest = oldBest,
			NewBest = newBest,
			LuckGained = luckGain,
		}
		Remotes.GetServerEvent("DistanceTestState"):FireClient(player, payload)
	end
end

function DistanceTestService.StartRunForPlayer(player: Player)
	if not RateLimiter.CheckAndConsume(player, "RequestStartDistanceTest", 1.0) then
		return
	end

	local profile = DataService.GetProfile(player)
	if profile == nil then
		return
	end

	if InventoryService.IsInActiveRun(player) then
		Remotes.GetServerEvent("ToastNotification"):FireClient(player, {
			Kind = "Warning",
			Message = "You are already in an active run!",
		})
		return
	end

	local stats = InventoryService.GetComputedStats(player)
	if stats == nil then
		return
	end

	local startCFrame = TrackService.GetDistanceStartCFrame()
	local car = VehicleService.SpawnDrivingCar(player, profile.Equipped, startCFrame)
	if car == nil then
		Remotes.GetServerEvent("ToastNotification"):FireClient(player, {
			Kind = "Error",
			Message = "Could not spawn your car. Make sure your character is alive.",
		})
		return
	end

	local centerX, startZ, trackLength, halfWidth = TrackService.GetDistanceTrackBounds()
	local maxFuelSeconds = DrivingMath.ComputeMaxFuelSeconds(stats)
	local suspensionStat = computeSuspensionStat(profile)
	local now = Workspace:GetServerTimeNow()

	InventoryService.SetRunMode(player, "DistanceTest")

	local diedConn: RBXScriptConnection? = nil
	local character = player.Character
	if character ~= nil then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid ~= nil then
			diedConn = humanoid.Died:Connect(function()
				DistanceTestService.AbortPlayerRun(player, "Character reset", false)
			end)
		end
	end

	activeRuns[player] = {
		Player = player,
		StartTime = now,
		MaxFuelSeconds = maxFuelSeconds,
		TrackStartZ = startZ,
		TrackLength = trackLength,
		DiedConn = diedConn,
	}

	AntiExploitService.StartTracking(player, {
		TrackCenterX = centerX,
		TrackStartZ = startZ,
		TrackLength = trackLength,
		TrackHalfWidth = halfWidth,
		Stats = stats,
		EnforceFuelDurationCap = true,
		OnViolation = function(violator: Player, reason: string)
			DistanceTestService.AbortPlayerRun(violator, reason, true)
		end,
		OnDurationCapReached = function(p: Player)
			finishRun(p)
		end,
	})

	local payload: Types.DistanceTestStatePayload = {
		Phase = "Running",
		CarModelName = car.Name,
		TrackStartZ = startZ,
		TrackCenterX = centerX,
		TrackLength = trackLength,
		StartTime = now,
		MaxFuelSeconds = maxFuelSeconds,
		Stats = stats,
		SuspensionStat = suspensionStat,
	}
	Remotes.GetServerEvent("DistanceTestState"):FireClient(player, payload)
end

function DistanceTestService.Init()
	DataService.BeforeProfileEnd:Connect(function(player: Player)
		if activeRuns[player] ~= nil then
			cleanupRun(player, false)
		end
	end)
end

function DistanceTestService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetServerEvent("RequestStartDistanceTest").OnServerEvent
		:Connect(function(player: Player)
			DistanceTestService.StartRunForPlayer(player)
		end)

	Remotes.GetServerEvent("RequestAbortRun").OnServerEvent:Connect(function(player: Player)
		if not RateLimiter.CheckAndConsume(player, "RequestAbortRun", 0.5) then
			return
		end
		if activeRuns[player] ~= nil then
			DistanceTestService.AbortPlayerRun(player, "Returned to Hub", true)
		end
	end)

	Remotes.GetServerEvent("NotifyBoostActivated").OnServerEvent:Connect(function(player: Player)
		if activeRuns[player] ~= nil then
			AntiExploitService.RecordBoost(player)
		end
	end)

	Remotes.GetServerEvent("NotifyRunStopped").OnServerEvent:Connect(function(player: Player)
		if not RateLimiter.CheckAndConsume(player, "NotifyRunStopped", 0.5) then
			return
		end
		local run = activeRuns[player]
		if run == nil then
			return
		end
		local elapsed = AntiExploitService.GetElapsedSeconds(player)
		-- Only accept finish once Fuel has had time to run out (prevents spoofed instant-end)
		if elapsed >= (run.MaxFuelSeconds * 0.90) then
			finishRun(player)
		end
	end)
end

return DistanceTestService
