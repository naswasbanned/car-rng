--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local CarBuilder = require(Shared.Logic.CarBuilder)
local Types = require(Shared.Types)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

type GarageSlot = {
	Index: number,
	Model: Model,
	Anchor: BasePart,
	Trim: BasePart?,
	FasciaStripe: BasePart?,
	PodiumStripe: BasePart?,
	LightBar: BasePart?,
	TitleLabel: TextLabel?,
	SubLabel: TextLabel?,
	Stroke: UIStroke?,
	Prompt: ProximityPrompt?,
	Owner: Player?,
	CarModel: Model?,
}

-- 8 vibrant livery accent colors for Garage_1 .. Garage_8
local GARAGE_ACCENT_COLORS: { Color3 } = {
	Color3.fromRGB(0, 119, 200),
	Color3.fromRGB(220, 38, 38),
	Color3.fromRGB(0, 139, 71),
	Color3.fromRGB(249, 115, 22),
	Color3.fromRGB(20, 184, 166),
	Color3.fromRGB(236, 72, 153),
	Color3.fromRGB(247, 209, 23),
	Color3.fromRGB(168, 85, 247),
}

local UNCLAIMED_TRIM_COLOR = Color3.fromRGB(100, 116, 139)
local UNCLAIMED_SIGN_COLOR = Color3.fromRGB(148, 163, 184)
local DEFAULT_FASCIA_COLOR = Color3.fromRGB(0, 119, 200)
local DEFAULT_PODIUM_COLOR = Color3.fromRGB(0, 139, 71)

local WORLD_FOLDER_NAME = "BuildACarWorld"

local STRAY_IMPORT_NAMES: { [string]: boolean } = {
	F1_Pitstop = true,
	F1_pitstop = true,
	f1_pitstop = true,
	batch1_bodies = true,
	batch2_engines = true,
	batch3_wheels = true,
	batch4_suspensions = true,
	batch5_boosters = true,
	Baseplate = true,
}

local HubService = {}

local started = false
local beltStartCFrame = CFrame.new(0, 5.4, -54)
local beltEndCFrame = CFrame.new(0, 5.4, 54)

local garageSlots: { GarageSlot } = {}
local playerToGarage: { [Player]: GarageSlot } = {}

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

local function findGarageSignRefs(garageModel: Model): (TextLabel?, TextLabel?, UIStroke?)
	local signParent = garageModel:FindFirstChild("RoofPodium")
	if signParent == nil then
		return nil, nil, nil
	end
	local sign = signParent:FindFirstChild("StationSign")
	if sign == nil then
		return nil, nil, nil
	end
	local bg = sign:FindFirstChild("Background")
	if bg == nil then
		return nil, nil, nil
	end
	local title = bg:FindFirstChild("TitleLabel")
	local sub = bg:FindFirstChild("SubLabel")
	local stroke = bg:FindFirstChild("Stroke")
	return if title ~= nil and title:IsA("TextLabel") then title else nil,
		if sub ~= nil and sub:IsA("TextLabel") then sub else nil,
		if stroke ~= nil and stroke:IsA("UIStroke") then stroke else nil
end

local function indexPrebuiltHub()
	table.clear(garageSlots)
	table.clear(playerToGarage)

	local world = Workspace:FindFirstChild(WORLD_FOLDER_NAME)
	assert(world ~= nil, "Missing pre-built Workspace.BuildACarWorld (check default.project.json)")

	local hubFolder = world:FindFirstChild("Hub")
	assert(hubFolder ~= nil, "Missing pre-built Workspace.BuildACarWorld.Hub")

	for _, descendant in ipairs(hubFolder:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "HubWorld"
		end
	end

	local beltStation = hubFolder:FindFirstChild("SpecialBeltStation")
	if beltStation ~= nil then
		local startMarker = beltStation:FindFirstChild("BeltStartMarker")
		local endMarker = beltStation:FindFirstChild("BeltEndMarker")
		if startMarker ~= nil and startMarker:IsA("BasePart") then
			beltStartCFrame = startMarker.CFrame
		end
		if endMarker ~= nil and endMarker:IsA("BasePart") then
			beltEndCFrame = endMarker.CFrame
		end
	end

	local garagesFolder = hubFolder:FindFirstChild("PlayerGarages")
	if garagesFolder ~= nil then
		for _, child in ipairs(garagesFolder:GetChildren()) do
			if child:IsA("Model") then
				local anchor = child:FindFirstChild("TurntableAnchor")
				if anchor ~= nil and anchor:IsA("BasePart") then
					local rawIndex = child:GetAttribute("GarageIndex")
					local garageIndex = if typeof(rawIndex) == "number"
						then rawIndex
						else (#garageSlots + 1)
					local trimInst = child:FindFirstChild("GarageTrim")
					local fasciaInst = child:FindFirstChild("GarageFasciaStripe")
					local podiumInst = child:FindFirstChild("RoofPodiumStripe")
					local lightBarInst = child:FindFirstChild("GantryLightBar")
					local padInst = child:FindFirstChild("GaragePad")
					local promptInst = if padInst ~= nil
						then padInst:FindFirstChildWhichIsA("ProximityPrompt")
						else nil
					local titleLabel, subLabel, stroke = findGarageSignRefs(child)

					table.insert(garageSlots, {
						Index = garageIndex,
						Model = child,
						Anchor = anchor,
						Trim = if trimInst ~= nil and trimInst:IsA("BasePart")
							then trimInst
							else nil,
						FasciaStripe = if fasciaInst ~= nil and fasciaInst:IsA("BasePart")
							then fasciaInst
							else nil,
						PodiumStripe = if podiumInst ~= nil and podiumInst:IsA("BasePart")
							then podiumInst
							else nil,
						LightBar = if lightBarInst ~= nil and lightBarInst:IsA("BasePart")
							then lightBarInst
							else nil,
						TitleLabel = titleLabel,
						SubLabel = subLabel,
						Stroke = stroke,
						Prompt = promptInst,
						Owner = nil,
						CarModel = nil,
					})
				end
			end
		end
	end

	table.sort(garageSlots, function(a: GarageSlot, b: GarageSlot): boolean
		return a.Index < b.Index
	end)
end

local function updateGarageCar(slot: GarageSlot, equipped: Types.EquippedLoadout)
	if slot.CarModel ~= nil then
		slot.CarModel:Destroy()
		slot.CarModel = nil
	end

	local car = CarBuilder.BuildCarModel(equipped, {
		Anchored = true,
		CollisionGroup = "HubWorld",
	})
	car.Name = "GarageCar_" .. tostring(slot.Index)
	car:PivotTo(slot.Anchor.CFrame * CFrame.new(0, 1.8, 0))
	car.Parent = slot.Model
	slot.CarModel = car
end

local function claimGarageForPlayer(player: Player, profile: Types.PlayerProfileData)
	local existing = playerToGarage[player]
	if existing ~= nil then
		updateGarageCar(existing, profile.Equipped)
		return
	end

	local chosen: GarageSlot? = nil
	for _, slot in ipairs(garageSlots) do
		if slot.Owner == nil then
			chosen = slot
			break
		end
	end

	if chosen == nil then
		warn("[HubService] No open Player Garage available for " .. player.Name)
		return
	end

	local slot = chosen :: GarageSlot
	slot.Owner = player
	playerToGarage[player] = slot
	slot.Model:SetAttribute("OwnerUserId", player.UserId)

	local accent = GARAGE_ACCENT_COLORS[((slot.Index - 1) % #GARAGE_ACCENT_COLORS) + 1]
	if slot.Trim ~= nil then
		slot.Trim.Color = accent
	end
	if slot.FasciaStripe ~= nil then
		slot.FasciaStripe.Color = accent
	end
	if slot.PodiumStripe ~= nil then
		slot.PodiumStripe.Color = accent
	end
	if slot.LightBar ~= nil then
		slot.LightBar.Color = accent
	end
	if slot.TitleLabel ~= nil then
		slot.TitleLabel.Text = string.upper(player.DisplayName) .. "'S GARAGE"
		slot.TitleLabel.TextColor3 = accent
	end
	if slot.SubLabel ~= nil then
		slot.SubLabel.Text = string.format("Garage #%d • Live Car Showcase", slot.Index)
	end
	if slot.Stroke ~= nil then
		slot.Stroke.Color = accent
	end
	if slot.Prompt ~= nil then
		slot.Prompt.ObjectText = player.DisplayName .. "'s Garage"
	end

	updateGarageCar(slot, profile.Equipped)
end

local function releaseGarageForPlayer(player: Player)
	local slot = playerToGarage[player]
	if slot == nil then
		return
	end

	playerToGarage[player] = nil
	slot.Owner = nil
	slot.Model:SetAttribute("OwnerUserId", nil)

	if slot.CarModel ~= nil then
		slot.CarModel:Destroy()
		slot.CarModel = nil
	end
	if slot.Trim ~= nil then
		slot.Trim.Color = UNCLAIMED_TRIM_COLOR
	end
	if slot.FasciaStripe ~= nil then
		slot.FasciaStripe.Color = DEFAULT_FASCIA_COLOR
	end
	if slot.PodiumStripe ~= nil then
		slot.PodiumStripe.Color = DEFAULT_PODIUM_COLOR
	end
	if slot.LightBar ~= nil then
		slot.LightBar.Color = DEFAULT_PODIUM_COLOR
	end
	if slot.TitleLabel ~= nil then
		slot.TitleLabel.Text = string.format("GARAGE #%d — OPEN", slot.Index)
		slot.TitleLabel.TextColor3 = UNCLAIMED_SIGN_COLOR
	end
	if slot.SubLabel ~= nil then
		slot.SubLabel.Text = "Auto-Claims on Join • Showcase Car"
	end
	if slot.Stroke ~= nil then
		slot.Stroke.Color = UNCLAIMED_SIGN_COLOR
	end
	if slot.Prompt ~= nil then
		slot.Prompt.ObjectText = string.format("Garage #%d", slot.Index)
	end
end

function HubService.GetBeltEndpoints(): (CFrame, CFrame)
	return beltStartCFrame, beltEndCFrame
end

function HubService.GetPlayerGarage(player: Player): Model?
	local slot = playerToGarage[player]
	return if slot ~= nil then slot.Model else nil
end

local function cleanupStrayWorkspaceImports()
	for _, child in ipairs(Workspace:GetChildren()) do
		if STRAY_IMPORT_NAMES[child.Name] then
			child:Destroy()
		end
	end
end

function HubService.Init()
	cleanupStrayWorkspaceImports()
	registerCollisionGroups()
	indexPrebuiltHub()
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

	DataService.ProfileLoaded:Connect(function(player: Player, profile: Types.PlayerProfileData)
		claimGarageForPlayer(player, profile)
	end)

	InventoryService.LoadoutChanged:Connect(
		function(player: Player, equipped: Types.EquippedLoadout)
			local slot = playerToGarage[player]
			if slot ~= nil then
				updateGarageCar(slot, equipped)
			end
		end
	)

	DataService.BeforeProfileEnd:Connect(function(player: Player)
		releaseGarageForPlayer(player)
	end)
end

return HubService
