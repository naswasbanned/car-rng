--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CarBuilder = require(Shared.Logic.CarBuilder)
local Types = require(Shared.Types)

local VehicleService = {}

local activeCarsFolder: Folder? = nil
local playerCars: { [Player]: Model } = {}

local function getCarsFolder(): Folder
	if activeCarsFolder ~= nil and activeCarsFolder.Parent ~= nil then
		return activeCarsFolder
	end
	local world = Workspace:FindFirstChild("BuildACarWorld")
	local parent: Instance = if world ~= nil then world else Workspace
	local existing = parent:FindFirstChild("ActiveCars")
	if existing ~= nil and existing:IsA("Folder") then
		activeCarsFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ActiveCars"
	folder.Parent = parent
	activeCarsFolder = folder
	return folder
end

local function getHubReturnCFrame(): CFrame
	local world = Workspace:FindFirstChild("BuildACarWorld")
	if world ~= nil then
		local hub = world:FindFirstChild("Hub")
		if hub ~= nil then
			local spawn = hub:FindFirstChild("HubSpawn")
			if spawn ~= nil and spawn:IsA("BasePart") then
				return spawn.CFrame * CFrame.new(0, 4.5, 0)
			end
		end
	end
	return CFrame.new(0, 5, 92)
end

function VehicleService.SpawnDrivingCar(
	player: Player,
	equipped: Types.EquippedLoadout,
	spawnCFrame: CFrame
): Model?
	VehicleService.DespawnPlayerCar(player, false)

	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or hrp == nil or not hrp:IsA("BasePart") then
		return nil
	end

	local car = CarBuilder.BuildCarModel(equipped, {
		Anchored = false,
		CollisionGroup = "Cars",
	})
	car.Name = "Car_" .. tostring(player.UserId)

	local chassis = car.PrimaryPart
	if chassis == nil then
		car:Destroy()
		return nil
	end

	-- Standard Seat welded inside cabin (no VehicleSeat physical wheel interference)
	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.CFrame = chassis.CFrame * CFrame.new(0, 1.0, 0.5)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.Massless = true
	seat.CollisionGroup = "Cars"
	seat.Parent = car

	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = chassis
	seatWeld.Part1 = seat
	seatWeld.Parent = seat

	-- Physics rig on Chassis for Hybrid Raycast Spring + LinearVelocity + AlignOrientation
	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "RootAttachment"
	rootAtt.Parent = chassis

	local linearVel = Instance.new("LinearVelocity")
	linearVel.Name = "DriveVelocity"
	linearVel.Attachment0 = rootAtt
	linearVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVel.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linearVel.MaxAxesForce = Vector3.new(150000, 0, 150000)
	linearVel.VectorVelocity = Vector3.zero
	linearVel.Parent = chassis

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "DriveOrientation"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.Responsiveness = 38
	alignOri.MaxTorque = 1500000
	alignOri.CFrame = spawnCFrame
	alignOri.Parent = chassis

	local hoverForce = Instance.new("VectorForce")
	hoverForce.Name = "HoverForce"
	hoverForce.Attachment0 = rootAtt
	hoverForce.RelativeTo = Enum.ActuatorRelativeTo.World
	hoverForce.ApplyAtCenterOfMass = true
	hoverForce.Force = Vector3.zero
	hoverForce.Parent = chassis

	car:PivotTo(spawnCFrame)
	car.Parent = getCarsFolder()

	-- Seat player cleanly inside the car
	hrp.CFrame = seat.CFrame * CFrame.new(0, 1.5, 0)
	seat:Sit(humanoid)

	-- Grant client network ownership for responsive touch/gamepad/PC driving
	pcall(function()
		chassis:SetNetworkOwner(player)
	end)

	playerCars[player] = car
	return car
end

function VehicleService.DespawnPlayerCar(player: Player, returnToHub: boolean)
	local car: Model? = playerCars[player]
	if car ~= nil then
		playerCars[player] = nil
		local character = player.Character
		if character ~= nil then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if
				humanoid ~= nil
				and humanoid.SeatPart ~= nil
				and humanoid.SeatPart:IsDescendantOf(car)
			then
				humanoid.Sit = false
			end
		end
		car:Destroy()
	end

	if returnToHub then
		local character = player.Character
		if character ~= nil then
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if hrp ~= nil and hrp:IsA("BasePart") then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.CFrame = getHubReturnCFrame()
			end
		end
	end
end

function VehicleService.GetPlayerCar(player: Player): Model?
	return playerCars[player]
end

function VehicleService.Init()
	getCarsFolder()
end

function VehicleService.Start()
	-- Driven by DistanceTestService and RaceService.
end

return VehicleService
