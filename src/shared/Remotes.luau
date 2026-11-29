--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type RemoteName =
	"RequestSpin"
	| "RequestBuyBeltItem"
	| "RequestEquipPart"
	| "RequestStartDistanceTest"
	| "RequestAbortRun"
	| "RequestToggleRaceQueue"
	| "NotifyBoostActivated"
	| "NotifyRunStopped"
	| "ProfileSnapshot"
	| "ProfileDelta"
	| "SpinResult"
	| "EquipResult"
	| "BeltSnapshot"
	| "BeltItemSpawned"
	| "BeltItemRemoved"
	| "PurchaseResult"
	| "DistanceTestState"
	| "RaceQueueState"
	| "RaceState"
	| "ToastNotification"

local REMOTE_FOLDER_NAME = "Remotes"

local ALL_REMOTES: { RemoteName } = {
	"RequestSpin" :: RemoteName,
	"RequestBuyBeltItem",
	"RequestEquipPart",
	"RequestStartDistanceTest",
	"RequestAbortRun",
	"RequestToggleRaceQueue",
	"NotifyBoostActivated",
	"NotifyRunStopped",
	"ProfileSnapshot",
	"ProfileDelta",
	"SpinResult",
	"EquipResult",
	"BeltSnapshot",
	"BeltItemSpawned",
	"BeltItemRemoved",
	"PurchaseResult",
	"DistanceTestState",
	"RaceQueueState",
	"RaceState",
	"ToastNotification",
}

local Remotes = {}

local serverFolder: Folder? = nil
local serverEvents: { [string]: RemoteEvent } = {}

function Remotes.InitServer()
	local existing = ReplicatedStorage:FindFirstChild(REMOTE_FOLDER_NAME)
	local folder: Folder
	if existing ~= nil and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = REMOTE_FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	serverFolder = folder

	for _, name in ipairs(ALL_REMOTES) do
		local found = folder:FindFirstChild(name)
		local remoteEvent: RemoteEvent
		if found ~= nil and found:IsA("RemoteEvent") then
			remoteEvent = found
		else
			remoteEvent = Instance.new("RemoteEvent")
			remoteEvent.Name = name
			remoteEvent.Parent = folder
		end
		serverEvents[name] = remoteEvent
	end
end

function Remotes.GetServerEvent(name: RemoteName): RemoteEvent
	if serverFolder == nil then
		Remotes.InitServer()
	end
	local event: RemoteEvent? = serverEvents[name]
	assert(event ~= nil, "Unknown server RemoteEvent: " .. name)
	return event
end

function Remotes.GetClientEvent(name: RemoteName): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(REMOTE_FOLDER_NAME)
	local remote = folder:WaitForChild(name)
	assert(remote:IsA("RemoteEvent"), "Expected RemoteEvent for: " .. name)
	return remote
end

return table.freeze(Remotes)
