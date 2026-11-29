--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local HubConfig = require(Shared.Config.HubConfig)
local SpinConfig = require(Shared.Config.SpinConfig)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local SpinOdds = require(Shared.Logic.SpinOdds)
local StatCalculator = require(Shared.Logic.StatCalculator)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

export type ActiveModal = "None" | "Spin" | "Garage"
export type InputDevice = "Keyboard" | "Touch" | "Gamepad"

export type ToastItem = {
	Id: number,
	Kind: Types.ToastKind,
	Message: string,
}

local rootScope = Fusion.scoped(Fusion)
local defaultProfile = ProfileSchema.CreateDefaultProfile()

local loaded = rootScope:Value(false)
local coins = rootScope:Value(defaultProfile.Coins)
local luckPoints = rootScope:Value(defaultProfile.LuckPoints)
local bestDistance = rootScope:Value(defaultProfile.BestDistance)
local ownedParts = rootScope:Value(defaultProfile.OwnedParts)
local equipped = rootScope:Value(defaultProfile.Equipped)
local activeModal = rootScope:Value("None" :: string)
local activeDevice = rootScope:Value("Keyboard" :: string)
local toasts = rootScope:Value({} :: { ToastItem })

local currentModal: ActiveModal = "None"
local currentDevice: InputDevice = "Keyboard"

local luckLevel = rootScope:Computed(function(use): number
	return SpinOdds.ComputeLuckLevel(use(luckPoints), 1.0)
end)

local nextLuckPoints = rootScope:Computed(function(use): number
	local lvl = use(luckLevel)
	if lvl >= SpinConfig.MaxLuckLevel then
		return SpinConfig.MaxLuckLevel * SpinConfig.MaxLuckLevel * SpinConfig.LuckPointsPerSquare
	end
	local nextLvl = lvl + 1
	return nextLvl * nextLvl * SpinConfig.LuckPointsPerSquare
end)

local carStats = rootScope:Computed(function(use): Types.ComputedCarStats
	return StatCalculator.ComputeCarStats(use(equipped), use(ownedParts))
end)

local nextToastId = 0
local started = false

local StateController = {
	Scope = rootScope,
	Loaded = loaded,
	Coins = coins,
	LuckPoints = luckPoints,
	LuckLevel = luckLevel,
	NextLuckPoints = nextLuckPoints,
	BestDistance = bestDistance,
	OwnedParts = ownedParts,
	Equipped = equipped,
	CarStats = carStats,
	ActiveModal = activeModal,
	ActiveDevice = activeDevice,
	Toasts = toasts,
}

function StateController.PushToast(kind: Types.ToastKind, message: string)
	nextToastId += 1
	local id = nextToastId
	local current = table.clone(Fusion.peek(toasts))
	table.insert(current, {
		Id = id,
		Kind = kind,
		Message = message,
	})
	while #current > 4 do
		table.remove(current, 1)
	end
	toasts:set(current)

	task.delay(2.8, function()
		local list = Fusion.peek(toasts)
		local filtered: { ToastItem } = {}
		local changed = false
		for _, item in ipairs(list) do
			if item.Id ~= id then
				table.insert(filtered, item)
			else
				changed = true
			end
		end
		if changed then
			toasts:set(filtered)
		end
	end)
end

function StateController.SetActiveModal(modal: ActiveModal)
	currentModal = modal
	activeModal:set(modal)
end

function StateController.GetActiveModal(): ActiveModal
	return currentModal
end

function StateController.SetActiveDevice(device: InputDevice)
	currentDevice = device
	activeDevice:set(device)
end

function StateController.GetActiveDevice(): InputDevice
	return currentDevice
end

function StateController.GetEquippedForSlot(slot: Types.Slot): string
	local eq = Fusion.peek(equipped)
	if slot == "Body" then
		return eq.Body
	elseif slot == "Engine" then
		return eq.Engine
	elseif slot == "Wheels" then
		return eq.Wheels
	elseif slot == "Suspension" then
		return eq.Suspension
	else
		return eq.Booster
	end
end

local function applySnapshot(snapshot: Types.PlayerProfileData)
	coins:set(snapshot.Coins)
	luckPoints:set(snapshot.LuckPoints)
	bestDistance:set(snapshot.BestDistance)
	ownedParts:set(snapshot.OwnedParts)
	equipped:set(snapshot.Equipped)
	loaded:set(true)
end

local function applyDelta(delta: Types.ProfileDeltaPayload)
	if delta.Coins ~= nil then
		coins:set(delta.Coins)
	end
	if delta.LuckPoints ~= nil then
		luckPoints:set(delta.LuckPoints)
	end
	if delta.BestDistance ~= nil then
		bestDistance:set(delta.BestDistance)
	end
	if delta.UpdatedPart ~= nil then
		local nextOwned = table.clone(Fusion.peek(ownedParts))
		nextOwned[delta.UpdatedPart.Id] = delta.UpdatedPart
		ownedParts:set(nextOwned)
	end
	if delta.Equipped ~= nil then
		equipped:set({
			Body = delta.Equipped.Body,
			Engine = delta.Equipped.Engine,
			Wheels = delta.Equipped.Wheels,
			Suspension = delta.Equipped.Suspension,
			Booster = delta.Equipped.Booster,
		})
	end
end

function StateController.Init()
	-- Ensure starter defaults are initialized cleanly.
	equipped:set(table.clone(HubConfig.StarterEquipped))
end

function StateController.Start()
	if started then
		return
	end
	started = true

	Remotes.GetClientEvent("ProfileSnapshot").OnClientEvent:Connect(function(snapshot: unknown)
		if typeof(snapshot) == "table" then
			applySnapshot(snapshot :: Types.PlayerProfileData)
		end
	end)

	Remotes.GetClientEvent("ProfileDelta").OnClientEvent:Connect(function(delta: unknown)
		if typeof(delta) == "table" then
			applyDelta(delta :: Types.ProfileDeltaPayload)
		end
	end)

	Remotes.GetClientEvent("ToastNotification").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) == "table" then
			local toast = payload :: Types.ToastPayload
			StateController.PushToast(toast.Kind, toast.Message)
		end
	end)
end

return StateController
