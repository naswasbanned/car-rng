--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local DrivingController = require(script.Parent.DrivingController)
local GarageController = require(script.Parent.GarageController)
local SpinController = require(script.Parent.SpinController)
local StateController = require(script.Parent.StateController)
local DrivingHud = require(script.Parent.UI.DrivingHud)
local GarageModal = require(script.Parent.UI.GarageModal)
local HubHud = require(script.Parent.UI.HubHud)
local SpinModal = require(script.Parent.UI.SpinModal)
local SummaryModal = require(script.Parent.UI.SummaryModal)

local HudController = {}

local started = false

function HudController.Init()
	-- Mounting occurs in Start() after PlayerGui is available.
end

function HudController.Start()
	if started then
		return
	end
	started = true

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	HubHud.Mount(playerGui)
	SpinModal.Mount(playerGui)
	GarageModal.Mount(playerGui)
	DrivingHud.Mount(playerGui)
	SummaryModal.Mount(playerGui)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer then
			return
		end
		local stationType = prompt:GetAttribute("StationType")
		if typeof(stationType) ~= "string" then
			return
		end
		if stationType == "Spin" then
			SpinController.Open()
		elseif stationType == "Garage" then
			GarageController.Open()
		elseif stationType == "DistanceTest" then
			DrivingController.RequestStartDistanceTest()
		elseif stationType == "RaceQueue" then
			StateController.PushToast("Info", "Versus Race unlocks in M6!")
		end
	end)
end

return HudController
