--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartCatalog = require(script.Parent.Parent.Catalog.PartCatalog)
local Types = require(script.Parent.Parent.Types)

export type BuildCarOptions = {
	Anchored: boolean?,
	CollisionGroup: string?,
}

local CarBuilder = {}

type AssetEntry = {
	Template: Instance,
	AuthoredPivot: CFrame,
}

local assetCacheBuilt = false
local assetTemplates: { [string]: AssetEntry } = {}

local function computeAuthoredPivot(inst: Instance, batchRoot: Instance?): CFrame
	if inst:IsA("Model") then
		local boxCFrame = inst:GetBoundingBox()
		if batchRoot ~= nil and batchRoot:IsA("Model") then
			local batchPos = batchRoot:GetPivot().Position
			return CFrame.new(boxCFrame.Position.X, batchPos.Y, batchPos.Z)
		end
		return CFrame.new(boxCFrame.Position)
	elseif inst:IsA("BasePart") then
		return CFrame.new(inst.Position)
	end
	return CFrame.new(0, 0, 0)
end

local function getAssetEntry(partId: string): AssetEntry?
	if not assetCacheBuilt then
		assetCacheBuilt = true
		local assetsFolder = ReplicatedStorage:FindFirstChild("CarAssets")
		if assetsFolder ~= nil then
			for _, batchChild in ipairs(assetsFolder:GetChildren()) do
				for _, desc in ipairs(batchChild:GetDescendants()) do
					if
						(desc:IsA("Model") or desc:IsA("BasePart"))
						and PartCatalog.GetPart(desc.Name) ~= nil
					then
						local existing: AssetEntry? = assetTemplates[desc.Name]
						if existing == nil then
							assetTemplates[desc.Name] = {
								Template = desc,
								AuthoredPivot = computeAuthoredPivot(desc, batchChild),
							}
						end
					end
				end
			end
		end
	end
	return assetTemplates[partId]
end

local function styleAndAttachMeshPart(
	part: BasePart,
	root: BasePart?,
	anchored: boolean,
	collisionGroup: string?
)
	local nameLower = string.lower(part.Name)
	local isGlass = string.find(nameLower, "glass", 1, true) ~= nil
	local isGlow = string.find(nameLower, "glow", 1, true) ~= nil
		or string.find(nameLower, "neon", 1, true) ~= nil

	part.Anchored = anchored
	part.CanCollide = false
	part.CanTouch = false
	part.Massless = true
	if collisionGroup ~= nil then
		part.CollisionGroup = collisionGroup
	end

	if isGlass then
		part.Material = Enum.Material.Glass
		part.Transparency = 0.35
		part.Reflectance = 0.25
		part.CastShadow = false
	elseif isGlow then
		part.Material = Enum.Material.Neon
		part.CastShadow = false
	else
		part.Material = Enum.Material.SmoothPlastic
		part.CastShadow = true
	end

	if not anchored and root ~= nil then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
end

local function attachAssetEntry(
	parentModel: Model,
	root: BasePart?,
	entry: AssetEntry,
	targetCFrame: CFrame,
	anchored: boolean,
	collisionGroup: string?,
	centerBounds: boolean?,
	scaleFactor: number?
): Instance
	local clone = entry.Template:Clone()
	if clone:IsA("Model") then
		if centerBounds then
			local boxCFrame = clone:GetBoundingBox()
			clone.WorldPivot = CFrame.new(boxCFrame.Position)
		else
			clone.WorldPivot = entry.AuthoredPivot
		end
		clone:PivotTo(targetCFrame)
		if scaleFactor ~= nil and math.abs(scaleFactor - 1) > 0.01 then
			clone:ScaleTo(scaleFactor)
			clone:PivotTo(targetCFrame)
		end
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				styleAndAttachMeshPart(desc, root, anchored, collisionGroup)
			end
		end
	elseif clone:IsA("BasePart") then
		clone.CFrame = targetCFrame
		styleAndAttachMeshPart(clone, root, anchored, collisionGroup)
	end
	clone.Parent = parentModel
	return clone
end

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

	local entry = getAssetEntry(partId)
	if entry ~= nil then
		local previewRoot = makePart(
			"PreviewRoot",
			Vector3.new(1, 1, 1),
			CFrame.new(0, 0, 0),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Block,
			false,
			true,
			nil,
			false
		)
		previewRoot.Transparency = 1
		previewRoot.Parent = model
		model.PrimaryPart = previewRoot

		local previewScale = 1.0
		if def ~= nil then
			if def.Slot == "Body" then
				previewScale = 0.44
			elseif def.Slot == "Engine" then
				previewScale = 1.25
			elseif def.Slot == "Wheels" then
				previewScale = 1.15
			elseif def.Slot == "Suspension" then
				previewScale = 1.55
			elseif def.Slot == "Booster" then
				previewScale = 1.05
			end
		end

		attachAssetEntry(model, nil, entry, CFrame.new(0, 0, 0), true, nil, true, previewScale)
		return model
	end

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
	local bodyEntry = getAssetEntry(equipped.Body)
	if bodyEntry ~= nil then
		chassis.Transparency = 1
		attachAssetEntry(model, chassis, bodyEntry, origin, anchored, collisionGroup, false, nil)
	else
		local bodyColor = if bodyDef ~= nil
			then PartCatalog.GetRarityColor(bodyDef.Rarity)
			else Color3.fromRGB(156, 163, 175)
		local bodyMat = if bodyDef ~= nil
			then bodyDef.Visual.Material
			else Enum.Material.SmoothPlastic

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
	end

	-- 2. Engine (front hood block)
	local engineDef = PartCatalog.GetPart(equipped.Engine)
	local engineEntry = getAssetEntry(equipped.Engine)
	if engineEntry ~= nil then
		attachAssetEntry(
			model,
			chassis,
			engineEntry,
			origin * CFrame.new(0, 1.15, -3.25),
			anchored,
			collisionGroup,
			false,
			nil
		)
	else
		local engineColor = if engineDef ~= nil
			then PartCatalog.GetRarityColor(engineDef.Rarity)
			else Color3.fromRGB(156, 163, 175)
		local engineMat = if engineDef ~= nil
			then engineDef.Visual.Material
			else Enum.Material.Metal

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
	end

	-- 3. Suspension (4 corner struts)
	local suspDef = PartCatalog.GetPart(equipped.Suspension)
	local suspEntry = getAssetEntry(equipped.Suspension)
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
		local strutPos = origin * CFrame.new(entry.Offset.X * 0.80, -0.15, entry.Offset.Z)
		if suspEntry ~= nil then
			local mirrorYaw = if entry.Offset.X < 0 then math.pi else 0
			attachAssetEntry(
				model,
				chassis,
				suspEntry,
				strutPos * CFrame.Angles(0, mirrorYaw, 0),
				anchored,
				collisionGroup,
				false,
				nil
			)
		else
			local strut = makePart(
				"Strut" .. entry.Name,
				Vector3.new(0.45, 1.15, 0.45),
				strutPos,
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
	end

	-- 4. Wheels (4 corners)
	local wheelDef = PartCatalog.GetPart(equipped.Wheels)
	local wheelEntry = getAssetEntry(equipped.Wheels)
	local wheelColor = if wheelDef ~= nil
		then PartCatalog.GetRarityColor(wheelDef.Rarity)
		else Color3.fromRGB(156, 163, 175)
	local wheelMat = if wheelDef ~= nil
		then wheelDef.Visual.Material
		else Enum.Material.SmoothPlastic

	for _, entry in ipairs(wheelOffsets) do
		if wheelEntry ~= nil then
			local flipYaw = if entry.Offset.X < 0 then math.pi else 0
			attachAssetEntry(
				model,
				chassis,
				wheelEntry,
				origin * CFrame.new(entry.Offset) * CFrame.Angles(0, flipYaw, 0),
				anchored,
				collisionGroup,
				false,
				nil
			)
		else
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
	end

	-- 5. Booster (rear thrusters)
	local boosterDef = PartCatalog.GetPart(equipped.Booster)
	local boosterEntry = getAssetEntry(equipped.Booster)
	if boosterEntry ~= nil then
		attachAssetEntry(
			model,
			chassis,
			boosterEntry,
			origin * CFrame.new(0, 0.45, 5.75),
			anchored,
			collisionGroup,
			false,
			nil
		)
	else
		local boosterColor = if boosterDef ~= nil
			then PartCatalog.GetRarityColor(boosterDef.Rarity)
			else Color3.fromRGB(156, 163, 175)
		local boosterMat = if boosterDef ~= nil
			then boosterDef.Visual.Material
			else Enum.Material.Metal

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
	end

	return model
end

return table.freeze(CarBuilder)
