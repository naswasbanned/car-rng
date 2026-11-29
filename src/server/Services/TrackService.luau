--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local DistanceConfig = require(Shared.Config.DistanceConfig)
local HubConfig = require(Shared.Config.HubConfig)

local TrackService = {}

local DISTANCE_TRACK_WIDTH = 64
local CHUNK_LENGTH = 500
local START_Z_OFFSET = 12
local initialized = false

local function makeTrackPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	collisionGroup: string,
	canCollide: boolean,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = canCollide
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CollisionGroup = collisionGroup
	part.Parent = parent
	return part
end

local function addDistanceMarker(parent: Instance, origin: Vector3, zDist: number)
	local xLeft = origin.X - DISTANCE_TRACK_WIDTH * 0.5 - 1
	local xRight = origin.X + DISTANCE_TRACK_WIDTH * 0.5 + 1
	local zWorld = origin.Z + START_Z_OFFSET + zDist

	makeTrackPart(
		"MarkerLeft_" .. tostring(zDist),
		Vector3.new(2, 16, 2),
		CFrame.new(xLeft, origin.Y + 8, zWorld),
		Color3.fromRGB(36, 40, 46),
		Enum.Material.Metal,
		"Guardrails",
		false,
		parent
	)
	makeTrackPart(
		"MarkerRight_" .. tostring(zDist),
		Vector3.new(2, 16, 2),
		CFrame.new(xRight, origin.Y + 8, zWorld),
		Color3.fromRGB(36, 40, 46),
		Enum.Material.Metal,
		"Guardrails",
		false,
		parent
	)

	local banner = makeTrackPart(
		"MarkerBanner_" .. tostring(zDist),
		Vector3.new(DISTANCE_TRACK_WIDTH + 4, 3.2, 1.5),
		CFrame.new(origin.X, origin.Y + 15.5, zWorld),
		Color3.fromRGB(14, 165, 233),
		Enum.Material.Neon,
		"Guardrails",
		false,
		parent
	)

	local archLight = Instance.new("PointLight")
	archLight.Color = Color3.fromRGB(120, 210, 255)
	archLight.Brightness = 1.6
	archLight.Range = 36
	archLight.Shadows = false
	archLight.Parent = banner

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DistanceSign"
	billboard.Size = UDim2.fromOffset(180, 56)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.MaxDistance = 450
	billboard.Parent = banner

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	label.BackgroundTransparency = 0.15
	label.Font = Enum.Font.FredokaOne
	label.Text = tostring(zDist) .. " STUDS"
	label.TextColor3 = Color3.fromRGB(56, 189, 248)
	label.TextScaled = true
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
end

local function buildDistanceTrack(tracksFolder: Folder)
	local existing = tracksFolder:FindFirstChild("DistanceTrack")
	if existing ~= nil then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "DistanceTrack"
	folder.Parent = tracksFolder

	local origin = HubConfig.DistanceTrackOrigin
	local totalLength = DistanceConfig.TrackLengthStuds + 200
	local numChunks = math.ceil(totalLength / CHUNK_LENGTH)

	for i = 1, numChunks do
		local zStart = (i - 1) * CHUNK_LENGTH
		local zCenter = origin.Z + zStart + CHUNK_LENGTH * 0.5
		local isAlt = (i % 2) == 0

		-- Main asphalt road chunk
		makeTrackPart(
			"RoadChunk_" .. tostring(i),
			Vector3.new(DISTANCE_TRACK_WIDTH, 2, CHUNK_LENGTH),
			CFrame.new(origin.X, origin.Y - 1, zCenter),
			if isAlt then Color3.fromRGB(40, 44, 52) else Color3.fromRGB(46, 51, 60),
			Enum.Material.Asphalt,
			"Track",
			true,
			folder
		)

		-- Crisp white shoulder limit lines
		makeTrackPart(
			"EdgeLeft_" .. tostring(i),
			Vector3.new(0.8, 0.1, CHUNK_LENGTH),
			CFrame.new(origin.X - DISTANCE_TRACK_WIDTH * 0.5 + 1.5, origin.Y + 0.05, zCenter),
			Color3.fromRGB(238, 242, 248),
			Enum.Material.SmoothPlastic,
			"Track",
			false,
			folder
		)
		makeTrackPart(
			"EdgeRight_" .. tostring(i),
			Vector3.new(0.8, 0.1, CHUNK_LENGTH),
			CFrame.new(origin.X + DISTANCE_TRACK_WIDTH * 0.5 - 1.5, origin.Y + 0.05, zCenter),
			Color3.fromRGB(238, 242, 248),
			Enum.Material.SmoothPlastic,
			"Track",
			false,
			folder
		)

		-- Center dashed guide line
		makeTrackPart(
			"CenterStripe_" .. tostring(i),
			Vector3.new(1.2, 0.12, CHUNK_LENGTH * 0.8),
			CFrame.new(origin.X, origin.Y + 0.06, zCenter),
			Color3.fromRGB(247, 209, 23),
			Enum.Material.SmoothPlastic,
			"Track",
			false,
			folder
		)

		-- Left & Right concrete FIA guardrails
		local railColor = if isAlt
			then Color3.fromRGB(216, 38, 44)
			else Color3.fromRGB(238, 242, 248)
		makeTrackPart(
			"RailLeft_" .. tostring(i),
			Vector3.new(2.5, 6, CHUNK_LENGTH),
			CFrame.new(origin.X - DISTANCE_TRACK_WIDTH * 0.5 - 1.25, origin.Y + 3, zCenter),
			railColor,
			Enum.Material.Concrete,
			"Guardrails",
			true,
			folder
		)
		makeTrackPart(
			"RailRight_" .. tostring(i),
			Vector3.new(2.5, 6, CHUNK_LENGTH),
			CFrame.new(origin.X + DISTANCE_TRACK_WIDTH * 0.5 + 1.25, origin.Y + 3, zCenter),
			railColor,
			Enum.Material.Concrete,
			"Guardrails",
			true,
			folder
		)
	end

	-- Start Line stripe & Launch Gantry Arch
	makeTrackPart(
		"StartLine",
		Vector3.new(DISTANCE_TRACK_WIDTH, 0.15, 4),
		CFrame.new(origin.X, origin.Y + 0.08, origin.Z + START_Z_OFFSET),
		Color3.fromRGB(34, 197, 94),
		Enum.Material.Neon,
		"Track",
		false,
		folder
	)
	makeTrackPart(
		"StartGantryLeft",
		Vector3.new(2.4, 16, 2.4),
		CFrame.new(
			origin.X - DISTANCE_TRACK_WIDTH * 0.5 - 1.2,
			origin.Y + 8,
			origin.Z + START_Z_OFFSET
		),
		Color3.fromRGB(36, 42, 52),
		Enum.Material.Metal,
		"Guardrails",
		false,
		folder
	)
	makeTrackPart(
		"StartGantryRight",
		Vector3.new(2.4, 16, 2.4),
		CFrame.new(
			origin.X + DISTANCE_TRACK_WIDTH * 0.5 + 1.2,
			origin.Y + 8,
			origin.Z + START_Z_OFFSET
		),
		Color3.fromRGB(36, 42, 52),
		Enum.Material.Metal,
		"Guardrails",
		false,
		folder
	)
	local startBeam = makeTrackPart(
		"StartGantryTop",
		Vector3.new(DISTANCE_TRACK_WIDTH + 5, 2.8, 2.6),
		CFrame.new(origin.X, origin.Y + 16, origin.Z + START_Z_OFFSET),
		Color3.fromRGB(34, 197, 94),
		Enum.Material.Neon,
		"Guardrails",
		false,
		folder
	)
	local startLight = Instance.new("PointLight")
	startLight.Color = Color3.fromRGB(130, 255, 175)
	startLight.Brightness = 2.0
	startLight.Range = 42
	startLight.Shadows = false
	startLight.Parent = startBeam

	-- Mild bump strips every BumpIntervalStuds (tests Suspension stat)
	local bumpStep = math.max(100, DistanceConfig.BumpIntervalStuds)
	local zBump = bumpStep
	while zBump < DistanceConfig.TrackLengthStuds do
		local bumpPart = makeTrackPart(
			"BumpStrip_" .. tostring(zBump),
			Vector3.new(DISTANCE_TRACK_WIDTH - 4, 0.55, 6),
			CFrame.new(origin.X, origin.Y + 0.25, origin.Z + START_Z_OFFSET + zBump),
			Color3.fromRGB(245, 158, 11),
			Enum.Material.DiamondPlate,
			"Track",
			true,
			folder
		)
		bumpPart:SetAttribute("IsBumpStrip", true)
		zBump += bumpStep
	end

	-- Distance marker arches every 1,000 studs
	local zMarker = 1000
	while zMarker <= DistanceConfig.TrackLengthStuds do
		addDistanceMarker(folder, origin, zMarker)
		zMarker += 1000
	end
end

function TrackService.GetDistanceStartCFrame(): CFrame
	local origin = HubConfig.DistanceTrackOrigin
	-- CarBuilder faces -Z locally, so rotate 180 deg around Y to face +Z down the track.
	return CFrame.new(origin.X, origin.Y + 3.2, origin.Z + START_Z_OFFSET)
		* CFrame.Angles(0, math.pi, 0)
end

function TrackService.GetDistanceTrackBounds(): (number, number, number, number)
	local origin = HubConfig.DistanceTrackOrigin
	return origin.X,
		origin.Z + START_Z_OFFSET,
		DistanceConfig.TrackLengthStuds,
		DISTANCE_TRACK_WIDTH * 0.5
end

function TrackService.Init()
	if initialized then
		return
	end
	initialized = true

	local world = Workspace:FindFirstChild("BuildACarWorld")
	assert(world ~= nil, "BuildACarWorld missing before TrackService.Init()")

	local tracksFolder = world:FindFirstChild("Tracks")
	if tracksFolder == nil or not tracksFolder:IsA("Folder") then
		local f = Instance.new("Folder")
		f.Name = "Tracks"
		f.Parent = world
		tracksFolder = f
	end

	buildDistanceTrack(tracksFolder :: Folder)
end

function TrackService.Start()
	-- Track geometry is static once created in Init().
end

return TrackService
