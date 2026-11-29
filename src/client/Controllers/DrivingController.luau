--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local DrivingConfig = require(Shared.Config.DrivingConfig)
local DrivingMath = require(Shared.Logic.DrivingMath)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local StateController = require(script.Parent.StateController)

export type DrivingSessionConfig = {
	Mode: "DistanceTest" | "VersusRace",
	CarModelName: string,
	TrackStartZ: number,
	TrackLength: number,
	MaxFuelSeconds: number,
	Stats: Types.ComputedCarStats,
	SuspensionStat: number,
	GridLocked: boolean?,
}

local scope = StateController.Scope

local isDriving = scope:Value(false)
local drivingMode = scope:Value("DistanceTest" :: string)
local speedStuds = scope:Value(0)
local fuelRatio = scope:Value(1)
local distanceUnits = scope:Value(0)
local boostReadyRatio = scope:Value(1)
local boostCooldownRemaining = scope:Value(0)
local boostActive = scope:Value(false)
local gridLockedState = scope:Value(false)
local summaryData = scope:Value(nil :: Types.DistanceTestStatePayload?)

local DrivingController = {
	IsDriving = isDriving,
	DrivingMode = drivingMode,
	SpeedStuds = speedStuds,
	FuelRatio = fuelRatio,
	DistanceUnits = distanceUnits,
	BoostReadyRatio = boostReadyRatio,
	BoostCooldownRemaining = boostCooldownRemaining,
	BoostActive = boostActive,
	GridLocked = gridLockedState,
	SummaryData = summaryData,
}

local activeSession: DrivingSessionConfig? = nil
local activeChassis: BasePart? = nil
local driveVelocity: LinearVelocity? = nil
local driveOrientation: AlignOrientation? = nil
local hoverForce: VectorForce? = nil

local currentSpeed = 0
local fuelRemaining = 0
local steerOffset = 0
local touchSteer = 0
local gamepadSteer = 0
local lastBoostTime = -999
local boostEndTime = -999
local lastBumpTime = -999
local lowSpeedAccum = 0
local reportedStop = false
local isGridLocked = false

local heartbeatConn: RBXScriptConnection? = nil
local cameraConn: RBXScriptConnection? = nil
local started = false

local RAY_CORNERS: { Vector3 } = {
	Vector3.new(-2.5, 0, -4.0),
	Vector3.new(2.5, 0, -4.0),
	Vector3.new(-2.5, 0, 4.0),
	Vector3.new(2.5, 0, 4.0),
}

local function getKeyboardSteer(): number
	local steer = 0
	if
		UserInputService:IsKeyDown(Enum.KeyCode.A)
		or UserInputService:IsKeyDown(Enum.KeyCode.Left)
		or UserInputService:IsKeyDown(Enum.KeyCode.DPadLeft)
	then
		steer -= 1
	end
	if
		UserInputService:IsKeyDown(Enum.KeyCode.D)
		or UserInputService:IsKeyDown(Enum.KeyCode.Right)
		or UserInputService:IsKeyDown(Enum.KeyCode.DPadRight)
	then
		steer += 1
	end
	return steer
end

local function getCombinedSteer(): number
	if touchSteer ~= 0 then
		return touchSteer
	end
	local kb = getKeyboardSteer()
	if kb ~= 0 then
		return kb
	end
	if math.abs(gamepadSteer) >= 0.15 then
		return math.clamp(gamepadSteer, -1, 1)
	end
	return 0
end

local function restoreDefaultCamera()
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
	end
end

function DrivingController.EndDrivingSession()
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if cameraConn ~= nil then
		cameraConn:Disconnect()
		cameraConn = nil
	end

	activeSession = nil
	activeChassis = nil
	driveVelocity = nil
	driveOrientation = nil
	hoverForce = nil
	touchSteer = 0
	currentSpeed = 0
	isGridLocked = false

	isDriving:set(false)
	gridLockedState:set(false)
	boostActive:set(false)
	speedStuds:set(0)
	restoreDefaultCamera()
end

function DrivingController.SetGridLocked(locked: boolean)
	isGridLocked = locked
	gridLockedState:set(locked)
	if locked then
		currentSpeed = 0
		if driveVelocity ~= nil then
			driveVelocity.VectorVelocity = Vector3.zero
		end
	end
end

function DrivingController.SetTouchSteer(dir: number)
	touchSteer = math.clamp(dir, -1, 1)
end

function DrivingController.TriggerBoost()
	local session = activeSession
	if session == nil or isGridLocked or fuelRemaining <= 0 then
		return
	end

	local now = os.clock()
	local cooldown = math.max(0.5, session.Stats.BoostCooldown)
	if (now - lastBoostTime) < cooldown then
		return
	end

	lastBoostTime = now
	boostEndTime = now + session.Stats.BoostDuration
	boostActive:set(true)
	Remotes.GetClientEvent("NotifyBoostActivated"):FireServer()
end

function DrivingController.RequestStartDistanceTest()
	summaryData:set(nil)
	StateController.SetActiveModal("None")
	Remotes.GetClientEvent("RequestStartDistanceTest"):FireServer()
end

function DrivingController.RequestAbortRun()
	Remotes.GetClientEvent("RequestAbortRun"):FireServer()
end

function DrivingController.DismissSummary()
	summaryData:set(nil)
end

function DrivingController.BeginDrivingSession(config: DrivingSessionConfig)
	DrivingController.EndDrivingSession()

	-- Close any open Hub modals before driving
	StateController.SetActiveModal("None")
	summaryData:set(nil)

	local world = Workspace:WaitForChild("BuildACarWorld", 5)
	if world == nil then
		return
	end
	local activeCars = world:WaitForChild("ActiveCars", 5)
	if activeCars == nil then
		return
	end
	local carInst = activeCars:WaitForChild(config.CarModelName, 5)
	if carInst == nil or not carInst:IsA("Model") then
		return
	end

	local chassis = carInst.PrimaryPart
	if chassis == nil then
		return
	end

	local vel = chassis:FindFirstChild("DriveVelocity")
	local ori = chassis:FindFirstChild("DriveOrientation")
	local hover = chassis:FindFirstChild("HoverForce")
	if
		vel == nil
		or not vel:IsA("LinearVelocity")
		or ori == nil
		or not ori:IsA("AlignOrientation")
		or hover == nil
		or not hover:IsA("VectorForce")
	then
		return
	end

	activeSession = config
	activeChassis = chassis
	driveVelocity = vel
	driveOrientation = ori
	hoverForce = hover

	currentSpeed = 0
	fuelRemaining = config.MaxFuelSeconds
	steerOffset = 0
	touchSteer = 0
	lastBoostTime = -999
	boostEndTime = -999
	lastBumpTime = -999
	lowSpeedAccum = 0
	reportedStop = false
	isGridLocked = if config.GridLocked ~= nil then config.GridLocked else false

	drivingMode:set(config.Mode)
	gridLockedState:set(isGridLocked)
	fuelRatio:set(1)
	distanceUnits:set(0)
	boostReadyRatio:set(1)
	boostCooldownRemaining:set(0)
	boostActive:set(false)
	isDriving:set(true)

	local cruiseSpeed = DrivingMath.ComputeCruiseSpeed(config.Stats)
	local boostBonus = DrivingMath.ComputeBoostSpeedBonus(config.Stats)
	local baseAccel = DrivingMath.ComputeAcceleration(config.Stats)
	local turnRate = DrivingMath.ComputeTurnRateRadPerSec(config.Stats)
	local bumpRetention = DrivingMath.ComputeBumpSpeedRetention(config.SuspensionStat)

	-- Higher Suspension tightens AlignOrientation upright responsiveness
	ori.Responsiveness = math.clamp(28 + config.SuspensionStat * 0.14, 28, 52)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true

	local function refreshRayFilter()
		local exclude: { Instance } = { activeCars }
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character ~= nil then
				table.insert(exclude, p.Character)
			end
		end
		rayParams.FilterDescendantsInstances = exclude
	end
	refreshRayFilter()

	local totalMass = math.max(1, chassis.AssemblyMass)

	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		local safeDt = math.min(dt, 0.08)
		local ch = activeChassis
		local dv = driveVelocity
		local ao = driveOrientation
		local hf = hoverForce
		local sess = activeSession
		if ch == nil or ch.Parent == nil or dv == nil or ao == nil or hf == nil or sess == nil then
			DrivingController.EndDrivingSession()
			return
		end

		local now = os.clock()
		local isBoostOn = now < boostEndTime and fuelRemaining > 0
		boostActive:set(isBoostOn)

		local cdTotal = math.max(0.5, sess.Stats.BoostCooldown)
		local cdElapsed = now - lastBoostTime
		local cdRem = math.max(0, cdTotal - cdElapsed)
		boostCooldownRemaining:set(cdRem)
		boostReadyRatio:set(math.clamp(cdElapsed / cdTotal, 0, 1))

		-- 4-corner downward Raycast spring suspension
		local hitCount = 0
		local groundYSum = 0
		local hitBump = false
		local rayLength = DrivingConfig.RideHeightStuds + 3.5

		for _, cornerOffset in ipairs(RAY_CORNERS) do
			local worldOrigin = (ch.CFrame * CFrame.new(cornerOffset)).Position
			local result = Workspace:Raycast(worldOrigin, Vector3.new(0, -rayLength, 0), rayParams)
			if result ~= nil then
				hitCount += 1
				groundYSum += result.Position.Y
				if result.Instance:GetAttribute("IsBumpStrip") == true then
					hitBump = true
				end
			end
		end

		if hitCount > 0 then
			local avgGroundY = groundYSum / hitCount
			local targetY = avgGroundY + DrivingConfig.RideHeightStuds
			local heightErr = targetY - ch.Position.Y
			local velY = ch.AssemblyLinearVelocity.Y
			local gravityForce = totalMass * Workspace.Gravity
			local springForce = totalMass
				* (
					heightErr * DrivingConfig.SuspensionStiffness
					- velY * DrivingConfig.SuspensionDamping
				)
			local totalLift = math.clamp(gravityForce + springForce, 0, gravityForce * 2.8)
			hf.Force = Vector3.new(0, totalLift, 0)
		else
			hf.Force = Vector3.zero
		end

		if hitBump and (now - lastBumpTime) > 0.65 and not isGridLocked then
			lastBumpTime = now
			currentSpeed *= bumpRetention
		end

		-- Steering & Orientation (forward = +Z -> yaw = math.pi; positive steerOffset turns right)
		local steerInput = if isGridLocked then 0 else getCombinedSteer()
		local maxSteerRad = math.rad(46)
		if math.abs(steerInput) > 0.01 then
			steerOffset =
				math.clamp(steerOffset + steerInput * turnRate * safeDt, -maxSteerRad, maxSteerRad)
		else
			-- Gentle auto-centering for effortless mobile/kid control
			steerOffset *= math.exp(-3.0 * safeDt)
		end

		local headingYaw = math.pi - steerOffset
		local pitchBump = if (now - lastBumpTime) < 0.2 then math.rad(4) else 0
		local rollLean = math.clamp(
			-steerInput * math.rad(4.5),
			-math.rad(DrivingConfig.MaxPitchRollDeg),
			math.rad(DrivingConfig.MaxPitchRollDeg)
		)
		ao.CFrame = CFrame.Angles(0, headingYaw, 0) * CFrame.Angles(pitchBump, 0, rollLean)

		-- Auto-run propulsion + Fuel drain + Coasting stop
		if isGridLocked then
			currentSpeed = 0
			dv.VectorVelocity = Vector3.zero
		elseif fuelRemaining > 0 then
			fuelRemaining = math.max(0, fuelRemaining - safeDt)
			local targetSpeed = cruiseSpeed + (if isBoostOn then boostBonus else 0)
			local accel = baseAccel * (if isBoostOn then 1.5 else 1.0)
			if currentSpeed < targetSpeed then
				currentSpeed = math.min(targetSpeed, currentSpeed + accel * safeDt)
			else
				-- Smooth bleed back to cruise speed when Booster finishes
				currentSpeed = math.max(targetSpeed, currentSpeed - baseAccel * 0.8 * safeDt)
			end
			lowSpeedAccum = 0
		else
			-- Coast smoothly to a stop when Fuel hits 0
			local dragFactor = DrivingConfig.CoastingDrag ^ (safeDt / 0.1)
			currentSpeed *= dragFactor
			if currentSpeed < 0.25 then
				currentSpeed = 0
			end
			if currentSpeed < DrivingConfig.StopSpeedThreshold then
				lowSpeedAccum += safeDt
				if
					sess.Mode == "DistanceTest"
					and not reportedStop
					and lowSpeedAccum >= DrivingConfig.StopConfirmSeconds
				then
					reportedStop = true
					Remotes.GetClientEvent("NotifyRunStopped"):FireServer()
				end
			end
		end

		local forwardDir = Vector3.new(-math.sin(headingYaw), 0, -math.cos(headingYaw))
		dv.VectorVelocity = forwardDir * currentSpeed

		-- Update Driving HUD reactive atoms
		speedStuds:set(math.floor(currentSpeed + 0.5))
		fuelRatio:set(math.clamp(fuelRemaining / math.max(0.1, sess.MaxFuelSeconds), 0, 1))
		local liveStuds = math.clamp(ch.Position.Z - sess.TrackStartZ, 0, sess.TrackLength)
		distanceUnits:set(DrivingMath.StudsToDistanceUnits(liveStuds))
	end)

	-- Smooth Chase Camera on RenderStepped
	cameraConn = RunService.RenderStepped:Connect(function(dt: number)
		local ch = activeChassis
		local camera = Workspace.CurrentCamera
		if ch == nil or ch.Parent == nil or camera == nil then
			return
		end

		camera.CameraType = Enum.CameraType.Scriptable
		local headingYaw = math.pi - steerOffset * 0.45
		local forward = Vector3.new(-math.sin(headingYaw), 0, -math.cos(headingYaw))
		local desiredPos = ch.Position - forward * 19 + Vector3.new(0, 8.2, 0)
		local lookTarget = ch.Position + forward * 14 + Vector3.new(0, 2.0, 0)
		local desiredCf = CFrame.lookAt(desiredPos, lookTarget)

		local alpha = 1 - math.exp(-10 * math.min(dt, 0.05))
		camera.CFrame = camera.CFrame:Lerp(desiredCf, alpha)

		local targetFov = if Fusion.peek(boostActive) then 82 else 70
		camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * alpha
	end)
end

function DrivingController.Init()
	-- Nothing needed before Start.
end

function DrivingController.Start()
	if started then
		return
	end
	started = true

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not Fusion.peek(isDriving) then
			return
		end
		if gameProcessed and input.UserInputType == Enum.UserInputType.Keyboard then
			return
		end

		if
			input.KeyCode == Enum.KeyCode.Space
			or input.KeyCode == Enum.KeyCode.LeftShift
			or input.KeyCode == Enum.KeyCode.ButtonA
			or input.KeyCode == Enum.KeyCode.ButtonR2
		then
			DrivingController.TriggerBoost()
		elseif input.KeyCode == Enum.KeyCode.Backspace then
			DrivingController.RequestAbortRun()
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			gamepadSteer = input.Position.X
		end
	end)

	Remotes.GetClientEvent("DistanceTestState").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local state = payload :: Types.DistanceTestStatePayload
		local phase: Types.DistanceTestPhase = state.Phase

		if phase == "Running" then
			if
				state.CarModelName ~= nil
				and state.TrackStartZ ~= nil
				and state.TrackLength ~= nil
				and state.MaxFuelSeconds ~= nil
				and state.Stats ~= nil
			then
				DrivingController.BeginDrivingSession({
					Mode = "DistanceTest",
					CarModelName = state.CarModelName,
					TrackStartZ = state.TrackStartZ,
					TrackLength = state.TrackLength,
					MaxFuelSeconds = state.MaxFuelSeconds,
					Stats = state.Stats,
					SuspensionStat = state.SuspensionStat or 12,
					GridLocked = false,
				})
			end
		elseif phase == "Ended" then
			DrivingController.EndDrivingSession()
			summaryData:set(state)
		elseif phase == "Aborted" then
			DrivingController.EndDrivingSession()
			if state.Reason ~= nil and #state.Reason > 0 then
				StateController.PushToast("Info", state.Reason)
			end
		end
	end)
end

return DrivingController
