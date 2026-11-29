--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local BeltConfig = require(Shared.Config.BeltConfig)
local CarBuilder = require(Shared.Logic.CarBuilder)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local StateController = require(script.Parent.StateController)
local Theme = require(script.Parent.UI.Theme)

type BeltVisualEntry = {
	Record: Types.BeltItemRecord,
	Model: Model,
}

local BeltController = {}

local visualsFolder: Folder? = nil
local beltStartCFrame = CFrame.new(0, 5.4, -54)
local beltEndCFrame = CFrame.new(0, 5.4, 54)
local activeVisuals: { [string]: BeltVisualEntry } = {}
local started = false

local function resolveBeltEndpoints()
	local world = Workspace:WaitForChild("BuildACarWorld", 15)
	if world == nil then
		return
	end
	local hub = world:WaitForChild("Hub", 15)
	if hub == nil then
		return
	end
	local station = hub:WaitForChild("SpecialBeltStation", 15)
	if station == nil then
		return
	end

	local startMarker = station:FindFirstChild("BeltStartMarker")
	local endMarker = station:FindFirstChild("BeltEndMarker")
	if startMarker ~= nil and startMarker:IsA("BasePart") then
		beltStartCFrame = startMarker.CFrame
	end
	if endMarker ~= nil and endMarker:IsA("BasePart") then
		beltEndCFrame = endMarker.CFrame
	end

	local existing = station:FindFirstChild("BeltClientVisuals")
	if existing ~= nil and existing:IsA("Folder") then
		visualsFolder = existing
	else
		local folder = Instance.new("Folder")
		folder.Name = "BeltClientVisuals"
		folder.Parent = station
		visualsFolder = folder
	end
end

local function attachItemBillboard(root: BasePart, def: Types.PartDefinition, price: number)
	local rarityColor = PartCatalog.GetRarityColor(def.Rarity)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BeltItemInfo"
	billboard.Size = UDim2.fromOffset(236, 108)
	billboard.StudsOffset = Vector3.new(0, 4.8, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 90
	billboard.Parent = root

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Theme.BgDark
	bg.BackgroundTransparency = 0.08
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = rarityColor
	stroke.Thickness = 2.5
	stroke.Parent = bg

	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Position = UDim2.fromOffset(8, 5)
	rarityLabel.Size = UDim2.new(1, -16, 0, 18)
	rarityLabel.Font = Theme.FontBody
	rarityLabel.Text =
		string.format("%s  •  %s", string.upper(def.Rarity), string.upper(def.Slot))
	rarityLabel.TextColor3 = rarityColor
	rarityLabel.TextSize = 13
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Center
	rarityLabel.Parent = bg

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.fromOffset(8, 24)
	nameLabel.Size = UDim2.new(1, -16, 0, 26)
	nameLabel.Font = Theme.FontTitle
	nameLabel.Text = def.DisplayName
	nameLabel.TextColor3 = Theme.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.Parent = bg

	local priceLabel = Instance.new("TextLabel")
	priceLabel.BackgroundTransparency = 1
	priceLabel.Position = UDim2.fromOffset(8, 52)
	priceLabel.Size = UDim2.new(1, -16, 0, 22)
	priceLabel.Font = Theme.FontTitle
	priceLabel.Text = Theme.FormatNumber(price) .. " COINS"
	priceLabel.TextColor3 = Theme.AccentGold
	priceLabel.TextSize = 18
	priceLabel.Parent = bg

	local statsLabel = Instance.new("TextLabel")
	statsLabel.BackgroundTransparency = 1
	statsLabel.Position = UDim2.fromOffset(8, 76)
	statsLabel.Size = UDim2.new(1, -16, 0, 24)
	statsLabel.Font = Theme.FontMedium
	statsLabel.Text = string.format(
		"SPD +%d  ACC +%d  HDL +%d  FUEL +%d",
		def.BaseStats.TopSpeed,
		def.BaseStats.Acceleration,
		def.BaseStats.Handling,
		def.BaseStats.Fuel
	)
	statsLabel.TextColor3 = Theme.TextSecondary
	statsLabel.TextScaled = true
	statsLabel.Parent = bg
end

local function removeVisual(itemId: string)
	local entry = activeVisuals[itemId]
	if entry ~= nil then
		activeVisuals[itemId] = nil
		entry.Model:Destroy()
	end
end

local function spawnVisual(record: Types.BeltItemRecord)
	removeVisual(record.ItemId)

	local parentFolder = visualsFolder
	if parentFolder == nil then
		return
	end

	local def = PartCatalog.GetPart(record.PartId)
	if def == nil then
		return
	end

	local model = CarBuilder.BuildPartPreview(record.PartId)
	model.Name = record.ItemId

	local root = model.PrimaryPart
	if root == nil then
		model:Destroy()
		return
	end

	-- Add a glowing plinth under the part so it reads cleanly on the huge belt
	local plinth = Instance.new("Part")
	plinth.Name = "DisplayPlinth"
	plinth.Shape = Enum.PartType.Cylinder
	plinth.Size = Vector3.new(0.45, 5.2, 5.2)
	plinth.CFrame = root.CFrame * CFrame.new(0, -1.6, 0) * CFrame.Angles(0, 0, math.rad(90))
	plinth.Color = PartCatalog.GetRarityColor(def.Rarity)
	plinth.Material = Enum.Material.Neon
	plinth.Anchored = true
	plinth.CanCollide = false
	plinth.CastShadow = false
	plinth.Parent = model

	attachItemBillboard(root, def, record.Price)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyBeltPartPrompt"
	prompt.ActionText = "Buy"
	prompt.ObjectText =
		string.format("%s (%s Coins)", def.DisplayName, Theme.FormatNumber(record.Price))
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = BeltConfig.BuyPromptDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = root

	local targetItemId = record.ItemId
	prompt.Triggered:Connect(function()
		Remotes.GetClientEvent("RequestBuyBeltItem"):FireServer({
			ItemId = targetItemId,
		})
	end)

	local now = Workspace:GetServerTimeNow()
	local alpha = math.clamp((now - record.SpawnTime) / math.max(0.01, record.Duration), 0, 1)
	local startPos = beltStartCFrame.Position:Lerp(beltEndCFrame.Position, alpha)
	model:PivotTo(CFrame.new(startPos))
	model.Parent = parentFolder

	activeVisuals[record.ItemId] = {
		Record = record,
		Model = model,
	}
end

local function handlePurchaseResult(result: Types.PurchaseResultPayload)
	local def = if result.PartId ~= nil then PartCatalog.GetPart(result.PartId) else nil
	local partName = if def ~= nil then def.DisplayName else "Special Part"

	if result.Ok then
		if result.IsNew then
			StateController.PushToast("Success", string.format("Bought %s! (NEW Lv 1)", partName))
		elseif result.IsMaxLevel then
			StateController.PushToast("Success", string.format("Bought %s! (MAX Lv 10)", partName))
		elseif
			result.PreviousLevel ~= nil
			and result.NewLevel ~= nil
			and result.NewLevel > result.PreviousLevel
		then
			StateController.PushToast(
				"Success",
				string.format(
					"Bought %s! LEVEL UP Lv %d -> Lv %d!",
					partName,
					result.PreviousLevel,
					result.NewLevel
				)
			)
		else
			StateController.PushToast("Success", string.format("Bought %s! (+1 Copy)", partName))
		end
		return
	end

	local reason: Types.ErrorCode? = result.Reason
	if reason == "INSUFFICIENT_COINS" then
		local priceText = if result.Price ~= nil then Theme.FormatNumber(result.Price) else "?"
		StateController.PushToast(
			"Error",
			string.format("Not enough Coins! %s costs %s Coins.", partName, priceText)
		)
	elseif reason == "ITEM_UNAVAILABLE" then
		StateController.PushToast(
			"Warning",
			"Too late! That part was already bought or left the belt."
		)
	elseif reason == "TOO_FAR" then
		StateController.PushToast("Warning", "Move closer to the Special Belt to buy that part!")
	elseif reason == "IN_ACTIVE_RUN" then
		StateController.PushToast("Warning", "Finish your run before buying parts.")
	elseif reason ~= "RATE_LIMITED" then
		StateController.PushToast("Error", "Purchase failed. Please try again.")
	end
end

function BeltController.Init()
	-- Visuals resolve on Start after workspace replicates.
end

function BeltController.Start()
	if started then
		return
	end
	started = true

	task.spawn(resolveBeltEndpoints)

	Remotes.GetClientEvent("BeltSnapshot").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		if visualsFolder == nil then
			resolveBeltEndpoints()
		end
		local snapshot = payload :: Types.BeltSnapshotPayload
		-- Clear stale visuals and rebuild from authoritative snapshot
		for id in pairs(activeVisuals) do
			removeVisual(id)
		end
		for _, record in ipairs(snapshot.Items) do
			spawnVisual(record)
		end
	end)

	Remotes.GetClientEvent("BeltItemSpawned").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		if visualsFolder == nil then
			resolveBeltEndpoints()
		end
		spawnVisual(payload :: Types.BeltItemRecord)
	end)

	Remotes.GetClientEvent("BeltItemRemoved").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local removed = payload :: Types.BeltItemRemovedPayload
		removeVisual(removed.ItemId)
	end)

	Remotes.GetClientEvent("PurchaseResult").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		handlePurchaseResult(payload :: Types.PurchaseResultPayload)
	end)

	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for itemId, entry in pairs(activeVisuals) do
			local record = entry.Record
			local elapsed = now - record.SpawnTime
			local alpha = elapsed / math.max(0.01, record.Duration)
			if alpha >= 1.03 then
				removeVisual(itemId)
			else
				local clampedAlpha = math.clamp(alpha, 0, 1)
				local pos = beltStartCFrame.Position:Lerp(beltEndCFrame.Position, clampedAlpha)
				local bob = math.sin(now * 2.5 + record.SpawnTime) * 0.25
				local spin = CFrame.Angles(0, (now - record.SpawnTime) * 1.25, 0)
				entry.Model:PivotTo(CFrame.new(pos + Vector3.new(0, bob, 0)) * spin)
			end
		end
	end)
end

return BeltController
