--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local BeltConfig = require(Shared.Config.BeltConfig)
local HubConfig = require(Shared.Config.HubConfig)
local SpinConfig = require(Shared.Config.SpinConfig)
local CarBuilder = require(Shared.Logic.CarBuilder)
local Types = require(Shared.Types)

local HubService = {}

local WORLD_FOLDER_NAME = "BuildACarWorld"
local started = false

local beltStartCFrame = CFrame.new()
local beltEndCFrame = CFrame.new()

local function registerCollisionGroups()
	local groups = { "Players", "Cars", "Track", "Guardrails", "HubWorld" }
	for _, groupName in ipairs(groups) do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(groupName)
		end)
	end

	PhysicsService:CollisionGroupSetCollidable("Cars", "Cars", false)
	PhysicsService:CollisionGroupSetCollidable("Cars", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Cars", "Track", true)
	PhysicsService:CollisionGroupSetCollidable("Cars", "Guardrails", true)
	PhysicsService:CollisionGroupSetCollidable("Cars", "HubWorld", false)
	PhysicsService:CollisionGroupSetCollidable("Players", "HubWorld", true)
	PhysicsService:CollisionGroupSetCollidable("Players", "Track", true)
	PhysicsService:CollisionGroupSetCollidable("Players", "Guardrails", true)
end

local function assignCharacterCollisionGroup(character: Model)
	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Players"
		end
	end
	character.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Players"
		end
	end)
end

local function makeStaticPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	collisionGroup: string?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = true
	part.CastShadow = false
	if collisionGroup ~= nil then
		part.CollisionGroup = collisionGroup
	end
	part.Parent = parent
	return part
end

local function addSign(
	parent: BasePart,
	title: string,
	subtitle: string,
	accentColor: Color3,
	yOffset: number
)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StationSign"
	billboard.Size = UDim2.fromOffset(260, 74)
	billboard.StudsOffset = Vector3.new(0, yOffset, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 140
	billboard.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
	bg.BackgroundTransparency = 0.12
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 3
	stroke.Parent = bg

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -12, 0.58, 0)
	titleLabel.Position = UDim2.fromOffset(6, 4)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.Text = title
	titleLabel.TextColor3 = accentColor
	titleLabel.TextScaled = true
	titleLabel.Parent = bg

	local subLabel = Instance.new("TextLabel")
	subLabel.Size = UDim2.new(1, -12, 0.36, 0)
	subLabel.Position = UDim2.new(0, 6, 0.6, 0)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.GothamBold
	subLabel.Text = subtitle
	subLabel.TextColor3 = Color3.fromRGB(226, 232, 240)
	subLabel.TextScaled = true
	subLabel.Parent = bg
end

local function addStationPrompt(
	parent: BasePart,
	promptName: string,
	stationType: string,
	actionText: string,
	objectText: string
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt:SetAttribute("StationType", stationType)
	prompt.Parent = parent
	return prompt
end

local function buildHubWorld()
	local existing = Workspace:FindFirstChild(WORLD_FOLDER_NAME)
	if existing ~= nil then
		existing:Destroy()
	end

	local world = Instance.new("Folder")
	world.Name = WORLD_FOLDER_NAME
	world.Parent = Workspace

	local hubFolder = Instance.new("Folder")
	hubFolder.Name = "Hub"
	hubFolder.Parent = world

	local origin = HubConfig.HubOrigin

	-- Plaza Floor
	makeStaticPart(
		"PlazaFloor",
		Vector3.new(160, 2, 160),
		CFrame.new(origin + Vector3.new(0, -1, 0)),
		Color3.fromRGB(45, 55, 72),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)

	-- Decorative center ring
	makeStaticPart(
		"CenterRing",
		Vector3.new(28, 0.2, 28),
		CFrame.new(origin + Vector3.new(0, 0.1, 0)),
		Color3.fromRGB(71, 85, 105),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)

	-- SpawnLocation facing -Z (toward Spin & Belt)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Size = Vector3.new(10, 0.4, 10)
	spawn.CFrame = CFrame.new(origin + Vector3.new(0, 0.25, 0))
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(56, 189, 248)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.CollisionGroup = "HubWorld"
	spawn.Parent = hubFolder

	-- 1. Spin Station (North-West)
	local spinPos = origin + Vector3.new(-32, 0, -34)
	local spinPad = makeStaticPart(
		"SpinStationPad",
		Vector3.new(18, 1, 18),
		CFrame.new(spinPos + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(22, 163, 74),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	local wheelPedestal = makeStaticPart(
		"SpinWheelDisplay",
		Vector3.new(10, 10, 1.5),
		CFrame.new(spinPos + Vector3.new(0, 7.5, -5)),
		Color3.fromRGB(30, 41, 59),
		Enum.Material.Metal,
		hubFolder,
		"HubWorld"
	)
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		local angle = ((i - 1) / SpinConfig.RarityCount) * math.pi * 2
		local slice = makeStaticPart(
			"WheelSlice_" .. rarity,
			Vector3.new(2.2, 3.6, 1.8),
			CFrame.new(
				spinPos + Vector3.new(math.cos(angle) * 2.6, 7.5 + math.sin(angle) * 2.6, -4.8)
			) * CFrame.Angles(0, 0, angle),
			PartCatalog.GetRarityColor(rarity),
			Enum.Material.Neon,
			hubFolder,
			"HubWorld"
		)
		slice.CanCollide = false
	end
	addSign(
		wheelPedestal,
		"FREE SPIN WHEEL",
		"Unlimited • Powered by Luck",
		Color3.fromRGB(74, 222, 128),
		7
	)
	addStationPrompt(spinPad, "SpinStationPrompt", "Spin", "Spin Wheel", "Free Spin Station")

	-- 2. Special Belt Station (North-East)
	local beltCenter = origin + Vector3.new(34, 2.2, -34)
	local beltLen = BeltConfig.BeltLengthStuds
	local beltDeck = makeStaticPart(
		"SpecialBeltDeck",
		Vector3.new(beltLen, 1.2, 10),
		CFrame.new(beltCenter),
		Color3.fromRGB(30, 41, 59),
		Enum.Material.Metal,
		hubFolder,
		"HubWorld"
	)
	local beltStripe = makeStaticPart(
		"SpecialBeltStripe",
		Vector3.new(beltLen - 2, 0.2, 2.2),
		CFrame.new(beltCenter + Vector3.new(0, 0.7, 0)),
		Color3.fromRGB(6, 182, 212),
		Enum.Material.Neon,
		hubFolder,
		"HubWorld"
	)
	beltStripe.CanCollide = false

	beltStartCFrame = CFrame.new(beltCenter + Vector3.new(-beltLen * 0.5 + 2, 2.5, 0))
	beltEndCFrame = CFrame.new(beltCenter + Vector3.new(beltLen * 0.5 - 2, 2.5, 0))
	beltDeck:SetAttribute("BeltStart", beltStartCFrame.Position)
	beltDeck:SetAttribute("BeltEnd", beltEndCFrame.Position)

	makeStaticPart(
		"BeltArchStart",
		Vector3.new(2, 8, 11),
		CFrame.new(beltCenter + Vector3.new(-beltLen * 0.5, 4, 0)),
		Color3.fromRGB(6, 182, 212),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	makeStaticPart(
		"BeltArchEnd",
		Vector3.new(2, 8, 11),
		CFrame.new(beltCenter + Vector3.new(beltLen * 0.5, 4, 0)),
		Color3.fromRGB(244, 63, 94),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	addSign(
		beltDeck,
		"SPECIAL PART BELT",
		"Special • Mythic • Divine (Buy with Coins)",
		Color3.fromRGB(34, 211, 238),
		8
	)

	-- 3. Garage Station (South-West)
	local garagePos = origin + Vector3.new(-32, 0, 28)
	local garagePad = makeStaticPart(
		"GarageStationPad",
		Vector3.new(22, 1, 22),
		CFrame.new(garagePos + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(59, 130, 246),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	local showcaseCar = CarBuilder.BuildCarModel(HubConfig.StarterEquipped, {
		Anchored = true,
	})
	showcaseCar.Name = "GarageShowcaseCar"
	showcaseCar:PivotTo(
		CFrame.new(garagePos + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, math.rad(35), 0)
	)
	showcaseCar.Parent = hubFolder
	addSign(
		garagePad,
		"CAR GARAGE",
		"Build 5 Slots • View Live Stats",
		Color3.fromRGB(96, 165, 250),
		9
	)
	addStationPrompt(garagePad, "GarageStationPrompt", "Garage", "Open Garage", "Car Garage")

	-- 4. Track Entrances (South-East)
	local distPos = origin + Vector3.new(22, 0, 28)
	local distPad = makeStaticPart(
		"DistanceTestPad",
		Vector3.new(18, 1, 18),
		CFrame.new(distPos + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(14, 165, 233),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	addSign(
		distPad,
		"DISTANCE TEST",
		"Solo Auto-Run • Beat Best for Luck",
		Color3.fromRGB(56, 189, 248),
		8
	)
	addStationPrompt(
		distPad,
		"DistanceTestPrompt",
		"DistanceTest",
		"Start Test",
		"Distance Test (Solo)"
	)

	local racePos = origin + Vector3.new(48, 0, 28)
	local racePad = makeStaticPart(
		"VersusRacePad",
		Vector3.new(20, 1, 18),
		CFrame.new(racePos + Vector3.new(0, 0.5, 0)),
		Color3.fromRGB(245, 158, 11),
		Enum.Material.SmoothPlastic,
		hubFolder,
		"HubWorld"
	)
	addSign(
		racePad,
		"VERSUS RACE",
		"2–4 Players • Win Coins & Luck",
		Color3.fromRGB(251, 191, 36),
		8
	)
	addStationPrompt(
		racePad,
		"RaceQueuePrompt",
		"RaceQueue",
		"Join / Leave Queue",
		"Versus Race Queue"
	)
end

function HubService.GetBeltEndpoints(): (CFrame, CFrame)
	return beltStartCFrame, beltEndCFrame
end

function HubService.Init()
	registerCollisionGroups()
	buildHubWorld()
end

function HubService.Start()
	if started then
		return
	end
	started = true

	local function hookPlayer(player: Player)
		if player.Character ~= nil then
			assignCharacterCollisionGroup(player.Character)
		end
		player.CharacterAdded:Connect(assignCharacterCollisionGroup)
	end

	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
end

return HubService
