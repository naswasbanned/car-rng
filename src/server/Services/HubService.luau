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

type PitSlot = {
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

-- 8 vibrant F1 Team Livery accent colors for Pit_1 .. Pit_8
local PIT_ACCENT_COLORS: { Color3 } = {
	Color3.fromRGB(0, 119, 200), -- Racing Blue
	Color3.fromRGB(220, 38, 38), -- Scuderia Red
	Color3.fromRGB(0, 139, 71), -- British Racing Green
	Color3.fromRGB(249, 115, 22), -- Papaya Orange
	Color3.fromRGB(20, 184, 166), -- Silver Arrows Teal
	Color3.fromRGB(236, 72, 153), -- Racing Pink
	Color3.fromRGB(247, 209, 23), -- Motorsport Yellow
	Color3.fromRGB(168, 85, 247), -- Apex Purple
}

local UNCLAIMED_TRIM_COLOR = Color3.fromRGB(100, 116, 139)
local UNCLAIMED_SIGN_COLOR = Color3.fromRGB(148, 163, 184)
local DEFAULT_FASCIA_COLOR = Color3.fromRGB(0, 119, 200)
local DEFAULT_PODIUM_COLOR = Color3.fromRGB(0, 139, 71)

local WORLD_FOLDER_NAME = "BuildACarWorld"

local HubService = {}

local started = false
local beltStartCFrame = CFrame.new(0, 5.4, -48)
local beltEndCFrame = CFrame.new(0, 5.4, 48)

local pitSlots: { PitSlot } = {}
local playerToPit: { [Player]: PitSlot } = {}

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

local function findPitSignRefs(pitModel: Model): (TextLabel?, TextLabel?, UIStroke?)
	local signParent = pitModel:FindFirstChild("RoofPodium")
		or pitModel:FindFirstChild("PitBackWall")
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
	table.clear(pitSlots)
	table.clear(playerToPit)

	local world = Workspace:FindFirstChild(WORLD_FOLDER_NAME)
	assert(world ~= nil, "Missing pre-built Workspace.BuildACarWorld (check default.project.json)")

	local hubFolder = world:FindFirstChild("Hub")
	assert(hubFolder ~= nil, "Missing pre-built Workspace.BuildACarWorld.Hub")

	-- Apply HubWorld collision group to all static pre-rendered Hub geometry
	for _, descendant in ipairs(hubFolder:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "HubWorld"
		end
	end

	-- Read Special Belt start/end markers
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

	-- Discover pre-built Player Car Pits
	local pitsFolder = hubFolder:FindFirstChild("PlayerPits")
	if pitsFolder ~= nil then
		for _, child in ipairs(pitsFolder:GetChildren()) do
			if child:IsA("Model") then
				local anchor = child:FindFirstChild("TurntableAnchor")
				if anchor ~= nil and anchor:IsA("BasePart") then
					local rawIndex = child:GetAttribute("PitIndex")
					local pitIndex = if typeof(rawIndex) == "number"
						then rawIndex
						else (#pitSlots + 1)
					local trimInst = child:FindFirstChild("PitTrim")
					local fasciaInst = child:FindFirstChild("GarageFasciaStripe")
					local podiumInst = child:FindFirstChild("RoofPodiumStripe")
					local lightBarInst = child:FindFirstChild("GantryLightBar")
					local padInst = child:FindFirstChild("PitPad")
					local promptInst = if padInst ~= nil
						then padInst:FindFirstChildWhichIsA("ProximityPrompt")
						else nil
					local titleLabel, subLabel, stroke = findPitSignRefs(child)

					table.insert(pitSlots, {
						Index = pitIndex,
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

	table.sort(pitSlots, function(a: PitSlot, b: PitSlot): boolean
		return a.Index < b.Index
	end)
end

local function updatePitCar(pit: PitSlot, equipped: Types.EquippedLoadout)
	if pit.CarModel ~= nil then
		pit.CarModel:Destroy()
		pit.CarModel = nil
	end

	local car = CarBuilder.BuildCarModel(equipped, {
		Anchored = true,
		CollisionGroup = "HubWorld",
	})
	car.Name = "PitCar_" .. tostring(pit.Index)
	-- Sit cleanly above the turntable surface
	car:PivotTo(pit.Anchor.CFrame * CFrame.new(0, 1.85, 0))
	car.Parent = pit.Model
	pit.CarModel = car
end

local function claimPitForPlayer(player: Player, profile: Types.PlayerProfileData)
	local existing = playerToPit[player]
	if existing ~= nil then
		updatePitCar(existing, profile.Equipped)
		return
	end

	local chosen: PitSlot? = nil
	for _, pit in ipairs(pitSlots) do
		if pit.Owner == nil then
			chosen = pit
			break
		end
	end

	if chosen == nil then
		warn("[HubService] No open Player Pit available for " .. player.Name)
		return
	end

	local pit = chosen :: PitSlot
	pit.Owner = player
	playerToPit[player] = pit
	pit.Model:SetAttribute("OwnerUserId", player.UserId)

	local accent = PIT_ACCENT_COLORS[((pit.Index - 1) % #PIT_ACCENT_COLORS) + 1]
	if pit.Trim ~= nil then
		pit.Trim.Color = accent
	end
	if pit.FasciaStripe ~= nil then
		pit.FasciaStripe.Color = accent
	end
	if pit.PodiumStripe ~= nil then
		pit.PodiumStripe.Color = accent
	end
	if pit.LightBar ~= nil then
		pit.LightBar.Color = accent
	end
	if pit.TitleLabel ~= nil then
		pit.TitleLabel.Text = string.upper(player.DisplayName) .. "'S F1 PIT"
		pit.TitleLabel.TextColor3 = accent
	end
	if pit.SubLabel ~= nil then
		pit.SubLabel.Text = string.format("F1 Pit #%d • Live Car Showcase", pit.Index)
	end
	if pit.Stroke ~= nil then
		pit.Stroke.Color = accent
	end
	if pit.Prompt ~= nil then
		pit.Prompt.ObjectText = player.DisplayName .. "'s F1 Pit"
	end

	updatePitCar(pit, profile.Equipped)
end

local function releasePitForPlayer(player: Player)
	local pit = playerToPit[player]
	if pit == nil then
		return
	end

	playerToPit[player] = nil
	pit.Owner = nil
	pit.Model:SetAttribute("OwnerUserId", nil)

	if pit.CarModel ~= nil then
		pit.CarModel:Destroy()
		pit.CarModel = nil
	end
	if pit.Trim ~= nil then
		pit.Trim.Color = UNCLAIMED_TRIM_COLOR
	end
	if pit.FasciaStripe ~= nil then
		pit.FasciaStripe.Color = DEFAULT_FASCIA_COLOR
	end
	if pit.PodiumStripe ~= nil then
		pit.PodiumStripe.Color = DEFAULT_PODIUM_COLOR
	end
	if pit.LightBar ~= nil then
		pit.LightBar.Color = DEFAULT_PODIUM_COLOR
	end
	if pit.TitleLabel ~= nil then
		pit.TitleLabel.Text = string.format("F1 PIT #%d — OPEN", pit.Index)
		pit.TitleLabel.TextColor3 = UNCLAIMED_SIGN_COLOR
	end
	if pit.SubLabel ~= nil then
		pit.SubLabel.Text = "Auto-Claims on Join • Showcase Car"
	end
	if pit.Stroke ~= nil then
		pit.Stroke.Color = UNCLAIMED_SIGN_COLOR
	end
	if pit.Prompt ~= nil then
		pit.Prompt.ObjectText = string.format("F1 Pit #%d", pit.Index)
	end
end

function HubService.GetBeltEndpoints(): (CFrame, CFrame)
	return beltStartCFrame, beltEndCFrame
end

function HubService.GetPlayerPit(player: Player): Model?
	local pit = playerToPit[player]
	return if pit ~= nil then pit.Model else nil
end

function HubService.Init()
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
		claimPitForPlayer(player, profile)
	end)

	InventoryService.LoadoutChanged:Connect(
		function(player: Player, equipped: Types.EquippedLoadout)
			local pit = playerToPit[player]
			if pit ~= nil then
				updatePitCar(pit, equipped)
			end
		end
	)

	DataService.BeforeProfileEnd:Connect(function(player: Player)
		releasePitForPlayer(player)
	end)
end

return HubService
