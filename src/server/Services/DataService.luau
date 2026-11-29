--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Signal)
local Types = require(Shared.Types)

local RateLimiter = require(script.Parent.RateLimiter)

type ProfileConnection = {
	Disconnect: (self: ProfileConnection) -> (),
}

type ProfileSignal = {
	Connect: (self: ProfileSignal, callback: (...unknown) -> ()) -> ProfileConnection,
}

type ProfileHandle = {
	Data: Types.PlayerProfileData,
	OnSessionEnd: ProfileSignal,
	IsActive: (self: ProfileHandle) -> boolean,
	Reconcile: (self: ProfileHandle) -> (),
	EndSession: (self: ProfileHandle) -> (),
	AddUserId: (self: ProfileHandle, userId: number) -> (),
	Save: (self: ProfileHandle) -> (),
}

type StartSessionParams = {
	Cancel: (() -> boolean)?,
	Steal: boolean?,
}

type ProfileStoreInstance = {
	StartSessionAsync: (
		self: ProfileStoreInstance,
		profileKey: string,
		params: StartSessionParams?
	) -> ProfileHandle?,
}

type ProfileStoreModule = {
	New: (storeName: string, template: Types.PlayerProfileData) -> ProfileStoreInstance,
	OnError: ProfileSignal,
}

-- SAFETY: External Wally package lm-loleris/profilestore@1.0.3 does not declare --!strict types.
local ProfileStore: ProfileStoreModule = (
	require(ServerScriptService.ServerPackages.ProfileStore) :: any
) :: ProfileStoreModule

local STORE_NAME = "BuildACar_V1"

local DataService = {}

DataService.ProfileLoaded = Signal.new() :: Signal.Signal<Player, Types.PlayerProfileData>
DataService.BeforeProfileEnd = Signal.new() :: Signal.Signal<Player>

local playerStore: ProfileStoreInstance? = nil
local activeProfiles: { [Player]: ProfileHandle } = {}
local started = false

local function applySanitizedInPlace(
	target: Types.PlayerProfileData,
	sanitized: Types.PlayerProfileData
)
	-- SAFETY: Clearing unknown legacy fields on ProfileStore.Data table while preserving table identity.
	local rawTarget = (target :: any) :: { [string]: unknown }
	for key in pairs(rawTarget) do
		rawTarget[key] = nil
	end

	target.SchemaVersion = sanitized.SchemaVersion
	target.Coins = sanitized.Coins
	target.LuckPoints = sanitized.LuckPoints
	target.BestDistance = sanitized.BestDistance
	target.OwnedParts = sanitized.OwnedParts
	target.Equipped = sanitized.Equipped
end

local function loadPlayerProfile(player: Player)
	local store = playerStore
	if store == nil then
		return
	end

	local key = "Player_" .. tostring(player.UserId)
	local profile = store:StartSessionAsync(key, {
		Cancel = function(): boolean
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		if player.Parent == Players then
			player:Kick("Could not load your save data. Please rejoin in a moment.")
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	-- SAFETY: ProfileStore deserializes untyped DataStore JSON into profile.Data; sanitize immediately.
	local sanitized =
		ProfileSchema.MigrateAndSanitize((profile.Data :: any) :: { [string]: unknown })
	applySanitizedInPlace(profile.Data, sanitized)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	activeProfiles[player] = profile

	profile.OnSessionEnd:Connect(function()
		if activeProfiles[player] == profile then
			activeProfiles[player] = nil
		end
		DataService.BeforeProfileEnd:Fire(player)
		RateLimiter.ClearPlayer(player)
		if player.Parent == Players then
			player:Kick("Your save session ended on this server. Please rejoin.")
		end
	end)

	local snapshot = ProfileSchema.CloneProfile(profile.Data)
	Remotes.GetServerEvent("ProfileSnapshot"):FireClient(player, snapshot)
	DataService.ProfileLoaded:Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	DataService.BeforeProfileEnd:Fire(player)
	RateLimiter.ClearPlayer(player)

	local profile = activeProfiles[player]
	if profile ~= nil then
		activeProfiles[player] = nil
		if profile:IsActive() then
			profile:EndSession()
		end
	end
end

function DataService.Init()
	if playerStore ~= nil then
		return
	end
	playerStore = ProfileStore.New(STORE_NAME, ProfileSchema.CreateDefaultProfile())
	ProfileStore.OnError:Connect(function(message: unknown, storeName: unknown, profileKey: unknown)
		warn(
			string.format(
				"[DataService] ProfileStore error (%s / %s): %s",
				tostring(storeName),
				tostring(profileKey),
				tostring(message)
			)
		)
	end)
end

function DataService.Start()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(loadPlayerProfile, player)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayerProfile, player)
	end
end

function DataService.IsLoaded(player: Player): boolean
	local profile = activeProfiles[player]
	return profile ~= nil and profile:IsActive()
end

function DataService.GetProfile(player: Player): Types.PlayerProfileData?
	local profile = activeProfiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

function DataService.SendDelta(player: Player, delta: Types.ProfileDeltaPayload)
	if player.Parent == Players then
		Remotes.GetServerEvent("ProfileDelta"):FireClient(player, delta)
	end
end

function DataService.GetCoins(player: Player): number
	local data = DataService.GetProfile(player)
	return if data ~= nil then data.Coins else 0
end

function DataService.AddCoins(player: Player, delta: number): boolean
	if not RateLimiter.IsFiniteNumber(delta) then
		return false
	end
	local data = DataService.GetProfile(player)
	if data == nil then
		return false
	end
	local nextCoins = math.floor(data.Coins + delta)
	if nextCoins < 0 then
		return false
	end
	data.Coins = nextCoins
	DataService.SendDelta(player, { Coins = nextCoins })
	return true
end

function DataService.GetLuckPoints(player: Player): number
	local data = DataService.GetProfile(player)
	return if data ~= nil then data.LuckPoints else 0
end

function DataService.AddLuckPoints(player: Player, delta: number): boolean
	if not RateLimiter.IsFiniteNumber(delta) or delta < 0 then
		return false
	end
	local data = DataService.GetProfile(player)
	if data == nil then
		return false
	end
	local nextLuck = math.floor(data.LuckPoints + delta)
	data.LuckPoints = nextLuck
	DataService.SendDelta(player, { LuckPoints = nextLuck })
	return true
end

function DataService.GetBestDistance(player: Player): number
	local data = DataService.GetProfile(player)
	return if data ~= nil then data.BestDistance else 0
end

function DataService.SetBestDistance(player: Player, distance: number): boolean
	if not RateLimiter.IsFiniteNumber(distance) then
		return false
	end
	local data = DataService.GetProfile(player)
	if data == nil then
		return false
	end
	local floored = math.max(0, math.floor(distance))
	if floored <= data.BestDistance then
		return false
	end
	data.BestDistance = floored
	DataService.SendDelta(player, { BestDistance = floored })
	return true
end

function DataService.SetOwnedPart(player: Player, record: Types.OwnedPartRecord): boolean
	local data = DataService.GetProfile(player)
	if data == nil then
		return false
	end
	local copy: Types.OwnedPartRecord = {
		Id = record.Id,
		Level = record.Level,
		Copies = record.Copies,
	}
	data.OwnedParts[record.Id] = copy
	DataService.SendDelta(player, { UpdatedPart = copy })
	return true
end

function DataService.SetEquipped(player: Player, slot: Types.Slot, partId: string): boolean
	local data = DataService.GetProfile(player)
	if data == nil then
		return false
	end
	if slot == "Body" then
		data.Equipped.Body = partId
	elseif slot == "Engine" then
		data.Equipped.Engine = partId
	elseif slot == "Wheels" then
		data.Equipped.Wheels = partId
	elseif slot == "Suspension" then
		data.Equipped.Suspension = partId
	else
		data.Equipped.Booster = partId
	end

	local equippedCopy: Types.EquippedLoadout = {
		Body = data.Equipped.Body,
		Engine = data.Equipped.Engine,
		Wheels = data.Equipped.Wheels,
		Suspension = data.Equipped.Suspension,
		Booster = data.Equipped.Booster,
	}
	DataService.SendDelta(player, { Equipped = equippedCopy })
	return true
end

return DataService
