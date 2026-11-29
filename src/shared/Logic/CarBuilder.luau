--!strict

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local Types = require(script.Parent.Parent.Types)

export type BuildCarOptions = {
	Anchored: boolean?,
	CollisionGroup: string?,
}

local CarBuilder = {}

local function makePart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	canCollide: boolean,
	anchored: boolean,
	collisionGroup: string?,
	castShadow: boolean
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	if shape ~= nil then
		part.Shape = shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = canCollide
	part.Massless = not canCollide
	part.Anchored = anchored
	part.CastShadow = castShadow
	if collisionGroup ~= nil then
		part.CollisionGroup = collisionGroup
	end
	return part
end

local function weldTo(root: BasePart, child: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = child
	weld.Parent = child
end

local function addVisual(model: Model, root: BasePart, part: BasePart, anchored: boolean): BasePart
	part.Parent = model
	if not anchored then
		weldTo(root, part)
	end
	return part
end

function CarBuilder.BuildPartPreview(partId: string): Model
	local def = PartCatalog.GetPart(partId)
	local model = Instance.new("Model")
	model.Name = if def ~= nil then def.Id else "UnknownPart"

	local color = if def ~= nil
		then PartCatalog.GetRarityColor(def.Rarity)
		else Color3.fromRGB(180, 180, 180)
	local material = if def ~= nil then def.Visual.Material else Enum.Material.SmoothPlastic
	local slot: Types.Slot = if def ~= nil then def.Slot else "Body"

	local root: Part
	if slot == "Wheels" then
		root = makePart(
			"PreviewRoot",
			Vector3.new(1.4, 2.6, 2.6),
			CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			Enum.PartType.Cylinder,
			false,
			true,
			nil,
			false
		)
	elseif slot == "Engine" then
		root = makePart(
			"PreviewRoot",
			Vector3.new(2.4, 1.8, 2.8),
			CFrame.new(0, 0, 0),
			color,
			material,
			Enum.PartType.Block,
			false,
			true,
			nil,
			false
		)
	elseif slot == "Suspension" then
		root = makePart(
			"PreviewRoot",
			Vector3.new(1.2, 2.6, 1.2),
			CFrame.new(0, 0, 0),
			color,
			material,
			Enum.PartType.Cylinder,
			false,
			true,
			nil,
			false
		)
	elseif slot == "Booster" then
		root = makePart(
			"PreviewRoot",
			Vector3.new(1.6, 1.6, 2.8),
			CFrame.Angles(0, math.rad(90), 0),
			color,
			material,
			Enum.PartType.Cylinder,
			false,
			true,
			nil,
			false
		)
	else
		root = makePart(
			"PreviewRoot",
			Vector3.new(3.2, 1.4, 4.8),
			CFrame.new(0, 0, 0),
			color,
			material,
			Enum.PartType.Block,
			false,
			true,
			nil,
			false
		)
	end

	root.Parent = model
	model.PrimaryPart = root

	if def ~= nil and def.Visual.AccentNeon then
		local accent = makePart(
			"Accent",
			Vector3.new(root.Size.X * 0.4, 0.35, root.Size.Z * 0.4),
			root.CFrame * CFrame.new(0, root.Size.Y * 0.55, 0),
			color,
			Enum.Material.Neon,
			Enum.PartType.Block,
			false,
			true,
			nil,
			false
		)
		accent.Parent = model
	end

	return model
end

function CarBuilder.BuildCarModel(equipped: Types.EquippedLoadout, options: BuildCarOptions?): Model
	local anchored = if options ~= nil and options.Anchored ~= nil then options.Anchored else false
	local collisionGroup = if options ~= nil then options.CollisionGroup else nil

	local model = Instance.new("Model")
	model.Name = "PlayerCar"

	local origin = CFrame.new(0, 0, 0)

	local chassis = makePart(
		"Chassis",
		Vector3.new(6, 1.4, 11),
		origin,
		Color3.fromRGB(35, 39, 46),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block,
		not anchored,
		anchored,
		collisionGroup,
		false
	)
	chassis.Transparency = 0.25
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.02, 0.0, 1.0, 1.0)
	chassis.Parent = model
	model.PrimaryPart = chassis

	-- 1. Body
	local bodyDef = PartCatalog.GetPart(equipped.Body)
	local bodyColor = if bodyDef ~= nil
		then PartCatalog.GetRarityColor(bodyDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local bodyMat = if bodyDef ~= nil then bodyDef.Visual.Material else Enum.Material.SmoothPlastic

	local shell = makePart(
		"BodyShell",
		Vector3.new(6.2, 1.5, 11.2),
		origin * CFrame.new(0, 0.35, 0),
		bodyColor,
		bodyMat,
		Enum.PartType.Block,
		false,
		anchored,
		collisionGroup,
		true
	)
	addVisual(model, chassis, shell, anchored)

	local cabin = makePart(
		"BodyCabin",
		Vector3.new(4.8, 1.35, 5.2),
		origin * CFrame.new(0, 1.65, 0.5),
		Color3.fromRGB(30, 41, 59),
		Enum.Material.Glass,
		Enum.PartType.Block,
		false,
		anchored,
		collisionGroup,
		false
	)
	cabin.Transparency = 0.25
	addVisual(model, chassis, cabin, anchored)

	if bodyDef ~= nil and bodyDef.Visual.AccentNeon then
		local spoiler = makePart(
			"BodyWing",
			Vector3.new(6.4, 0.3, 1.3),
			origin * CFrame.new(0, 2.25, 4.9),
			bodyColor,
			Enum.Material.Neon,
			Enum.PartType.Block,
			false,
			anchored,
			collisionGroup,
			false
		)
		addVisual(model, chassis, spoiler, anchored)
	end

	-- 2. Engine (front hood block)
	local engineDef = PartCatalog.GetPart(equipped.Engine)
	local engineColor = if engineDef ~= nil
		then PartCatalog.GetRarityColor(engineDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local engineMat = if engineDef ~= nil then engineDef.Visual.Material else Enum.Material.Metal

	local engineBlock = makePart(
		"EngineBlock",
		Vector3.new(2.6, 1.0, 2.8),
		origin * CFrame.new(0, 1.35, -3.4),
		engineColor,
		engineMat,
		Enum.PartType.Block,
		false,
		anchored,
		collisionGroup,
		false
	)
	addVisual(model, chassis, engineBlock, anchored)

	if engineDef ~= nil and engineDef.Visual.AccentNeon then
		local core = makePart(
			"EngineCore",
			Vector3.new(1.2, 0.45, 1.8),
			origin * CFrame.new(0, 1.95, -3.4),
			engineColor,
			Enum.Material.Neon,
			Enum.PartType.Block,
			false,
			anchored,
			collisionGroup,
			false
		)
		addVisual(model, chassis, core, anchored)
	end

	-- 3. Suspension (4 corner struts)
	local suspDef = PartCatalog.GetPart(equipped.Suspension)
	local suspColor = if suspDef ~= nil
		then PartCatalog.GetRarityColor(suspDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local suspMat = if suspDef ~= nil then suspDef.Visual.Material else Enum.Material.Metal

	local wheelOffsets: { { Name: string, Offset: Vector3 } } = {
		{ Name = "FL", Offset = Vector3.new(-3.3, -0.45, -3.5) },
		{ Name = "FR", Offset = Vector3.new(3.3, -0.45, -3.5) },
		{ Name = "RL", Offset = Vector3.new(-3.3, -0.45, 3.5) },
		{ Name = "RR", Offset = Vector3.new(3.3, -0.45, 3.5) },
	}

	for _, entry in ipairs(wheelOffsets) do
		local strut = makePart(
			"Strut" .. entry.Name,
			Vector3.new(0.45, 1.15, 0.45),
			origin * CFrame.new(entry.Offset.X * 0.82, 0.05, entry.Offset.Z),
			suspColor,
			suspMat,
			Enum.PartType.Block,
			false,
			anchored,
			collisionGroup,
			false
		)
		addVisual(model, chassis, strut, anchored)
	end

	-- 4. Wheels (4 cylinders)
	local wheelDef = PartCatalog.GetPart(equipped.Wheels)
	local wheelColor = if wheelDef ~= nil
		then PartCatalog.GetRarityColor(wheelDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local wheelMat = if wheelDef ~= nil
		then wheelDef.Visual.Material
		else Enum.Material.SmoothPlastic

	for _, entry in ipairs(wheelOffsets) do
		local wheel = makePart(
			"Wheel" .. entry.Name,
			Vector3.new(1.2, 2.4, 2.4),
			origin * CFrame.new(entry.Offset),
			wheelColor,
			wheelMat,
			Enum.PartType.Cylinder,
			false,
			anchored,
			collisionGroup,
			false
		)
		addVisual(model, chassis, wheel, anchored)
	end

	-- 5. Booster (twin rear thrusters)
	local boosterDef = PartCatalog.GetPart(equipped.Booster)
	local boosterColor = if boosterDef ~= nil
		then PartCatalog.GetRarityColor(boosterDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local boosterMat = if boosterDef ~= nil then boosterDef.Visual.Material else Enum.Material.Metal

	local nozzleOffsets = { -1.35, 1.35 }
	for i, xOff in ipairs(nozzleOffsets) do
		local nozzle = makePart(
			"BoosterNozzle" .. tostring(i),
			Vector3.new(1.7, 1.15, 1.15),
			origin * CFrame.new(xOff, 0.55, 5.95) * CFrame.Angles(0, math.rad(90), 0),
			boosterColor,
			if boosterDef ~= nil and boosterDef.Visual.AccentNeon
				then Enum.Material.Neon
				else boosterMat,
			Enum.PartType.Cylinder,
			false,
			anchored,
			collisionGroup,
			false
		)
		addVisual(model, chassis, nozzle, anchored)
	end

	return model
end

return table.freeze(CarBuilder)
