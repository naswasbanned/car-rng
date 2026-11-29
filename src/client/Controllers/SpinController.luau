--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local SpinConfig = require(Shared.Config.SpinConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local StateController = require(script.Parent.StateController)

local scope = StateController.Scope

local isSpinning = scope:Value(false)
local canSkip = scope:Value(false)
local wheelRotation = scope:Value(0)
local lastResult = scope:Value(nil :: Types.SpinResultPayload?)
local awaitingServer = false

local animStartTime = 0
local animDuration = SpinConfig.WheelAnimationSeconds
local animStartAngle = 0
local animTargetAngle = 0
local pendingResult: Types.SpinResultPayload? = nil
local renderConn: RBXScriptConnection? = nil
local started = false

-- 5 equal 72-degree slices centered at 0, 72, 144, 216, 288 degrees clockwise on the wheel.
-- Rotating the wheel clockwise by (360 - sliceCenter) places that slice directly under the top pointer (0 deg).
local function getSliceCenterAngle(rarity: Types.NormalRarity): number
	for i = 1, SpinConfig.RarityCount do
		local r: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		if r == rarity then
			return (i - 1) * (360 / SpinConfig.RarityCount)
		end
	end
	return 0
end

local function finishSpinAnimation()
	if renderConn ~= nil then
		renderConn:Disconnect()
		renderConn = nil
	end
	wheelRotation:set(animTargetAngle % 360)
	isSpinning:set(false)
	canSkip:set(false)
	if pendingResult ~= nil then
		lastResult:set(pendingResult)
		pendingResult = nil
	end
end

local function startWheelAnimation(result: Types.SpinResultPayload)
	if renderConn ~= nil then
		renderConn:Disconnect()
		renderConn = nil
	end

	local rarity: Types.NormalRarity = if result.Rarity ~= nil then result.Rarity else "Common"
	local sliceCenter = getSliceCenterAngle(rarity)
	local landingMod = (360 - sliceCenter) % 360

	local currentAngle = Fusion.peek(wheelRotation) % 360
	local deltaToLanding = (landingMod - currentAngle) % 360
	-- 4 full rotations + exact delta so pointer always lands dead-center on server's rarity
	animStartAngle = currentAngle
	animTargetAngle = currentAngle + 360 * 4 + deltaToLanding
	animStartTime = os.clock()
	animDuration = SpinConfig.WheelAnimationSeconds
	pendingResult = result

	isSpinning:set(true)
	canSkip:set(false)

	renderConn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - animStartTime
		if elapsed >= SpinConfig.SkipAvailableAfterSeconds and not Fusion.peek(canSkip) then
			canSkip:set(true)
		end

		local alpha = math.clamp(elapsed / animDuration, 0, 1)
		-- Cubic ease-out for satisfying deceleration
		local eased = 1 - (1 - alpha) ^ 3
		local angle = animStartAngle + (animTargetAngle - animStartAngle) * eased
		wheelRotation:set(angle % 360)

		if alpha >= 1 then
			finishSpinAnimation()
		end
	end)
end

local SpinController = {
	IsSpinning = isSpinning,
	CanSkip = canSkip,
	WheelRotation = wheelRotation,
	LastResult = lastResult,
}

function SpinController.Open()
	StateController.SetActiveModal("Spin")
end

function SpinController.Close()
	if Fusion.peek(isSpinning) then
		finishSpinAnimation()
	end
	StateController.SetActiveModal("None")
end

function SpinController.TriggerSpin()
	if awaitingServer or Fusion.peek(isSpinning) then
		return
	end
	awaitingServer = true
	Remotes.GetClientEvent("RequestSpin"):FireServer()
end

function SpinController.SkipAnimation()
	if Fusion.peek(isSpinning) and Fusion.peek(canSkip) then
		finishSpinAnimation()
	end
end

function SpinController.EquipLastResult()
	local res = Fusion.peek(lastResult)
	if res == nil or not res.Ok or res.Slot == nil or res.PartId == nil then
		return
	end
	Remotes.GetClientEvent("RequestEquipPart"):FireServer({
		Slot = res.Slot,
		PartId = res.PartId,
	})
end

function SpinController.Init()
	-- Nothing needed before Start.
end

function SpinController.Start()
	if started then
		return
	end
	started = true

	Remotes.GetClientEvent("SpinResult").OnClientEvent:Connect(function(payload: unknown)
		awaitingServer = false
		if typeof(payload) ~= "table" then
			return
		end
		local result = payload :: Types.SpinResultPayload
		if not result.Ok then
			if result.Reason == "RATE_LIMITED" then
				StateController.PushToast("Warning", "Slow down a tiny bit!")
			elseif result.Reason == "IN_ACTIVE_RUN" then
				StateController.PushToast("Warning", "Finish your run before spinning.")
			else
				StateController.PushToast("Error", "Spin failed. Please try again.")
			end
			return
		end

		local modal: StateController.ActiveModal = StateController.GetActiveModal()
		if modal == "Spin" then
			startWheelAnimation(result)
		else
			lastResult:set(result)
			if result.PartId ~= nil then
				local def = PartCatalog.GetPart(result.PartId)
				if def ~= nil then
					StateController.PushToast("Success", "Won " .. def.DisplayName .. "!")
				end
			end
		end
	end)
end

return SpinController
