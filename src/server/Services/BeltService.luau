--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local BeltConfig = require(Shared.Config.BeltConfig)
local BeltLogic = require(Shared.Logic.BeltLogic)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local DataService = require(script.Parent.DataService)
local HubService = require(script.Parent.HubService)
local InventoryService = require(script.Parent.InventoryService)
local RateLimiter = require(script.Parent.RateLimiter)

local BeltService = {}

local serverRng = Random.new()
local activeItems: { [string]: Types.BeltItemRecord } = {}
local nextItemSeq = 0
local started = false

local PROXIMITY_GRACE_STUDS = 12

local function getItemWorldPosition(item: Types.BeltItemRecord, now: number): Vector3
	local startCf, endCf = HubService.GetBeltEndpoints()
	local alpha = math.clamp((now - item.SpawnTime) / math.max(0.01, item.Duration), 0, 1)
	return startCf.Position:Lerp(endCf.Position, alpha)
end

local function isPlayerWithinReach(player: Player, itemPos: Vector3): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp == nil or not hrp:IsA("BasePart") then
		return false
	end
	local dist = (hrp.Position - itemPos).Magnitude
	return dist <= (BeltConfig.BuyPromptDistance + PROXIMITY_GRACE_STUDS)
end

local function countActiveItems(): number
	local count = 0
	for _ in pairs(activeItems) do
		count += 1
	end
	return count
end

local function buildSnapshot(): Types.BeltSnapshotPayload
	local list: { Types.BeltItemRecord } = {}
	for _, item in pairs(activeItems) do
		table.insert(list, item)
	end
	table.sort(list, function(a: Types.BeltItemRecord, b: Types.BeltItemRecord): boolean
		return a.SpawnTime < b.SpawnTime
	end)
	return {
		Items = list,
	}
end

local function removeExpiredItems()
	local now = Workspace:GetServerTimeNow()
	local expiredIds: { string } = {}

	for itemId, item in pairs(activeItems) do
		if now >= (item.SpawnTime + item.Duration) then
			table.insert(expiredIds, itemId)
		end
	end

	local removedRemote = Remotes.GetServerEvent("BeltItemRemoved")
	for _, itemId in ipairs(expiredIds) do
		activeItems[itemId] = nil
		local payload: Types.BeltItemRemovedPayload = {
			ItemId = itemId,
			Reason = "Expired",
		}
		removedRemote:FireAllClients(payload)
	end
end

function BeltService.SpawnNextItem(): Types.BeltItemRecord?
	removeExpiredItems()
	if countActiveItems() >= BeltConfig.MaxConcurrentItems then
		return nil
	end

	-- Belt rarity weights (Special 70 / Mythic 25 / Divine 5) are unaffected by Luck.
	local part = BeltLogic.RollBeltPart(serverRng)
	local specialRarity: Types.SpecialRarity
	if part.Rarity == "Special" then
		specialRarity = "Special"
	elseif part.Rarity == "Mythic" then
		specialRarity = "Mythic"
	else
		specialRarity = "Divine"
	end

	nextItemSeq += 1
	local itemId = "belt_" .. tostring(nextItemSeq)
	local now = Workspace:GetServerTimeNow()

	local record: Types.BeltItemRecord = {
		ItemId = itemId,
		PartId = part.Id,
		Rarity = specialRarity,
		Price = BeltLogic.GetPartPrice(specialRarity),
		SpawnTime = now,
		Duration = BeltConfig.TravelDurationSeconds,
	}

	activeItems[itemId] = record
	Remotes.GetServerEvent("BeltItemSpawned"):FireAllClients(record)
	return record
end

function BeltService.AttemptPurchase(player: Player, itemId: string): Types.PurchaseResultPayload
	if
		not RateLimiter.CheckAndConsume(player, "RequestBuyBeltItem", BeltConfig.RateLimitSeconds)
	then
		return {
			Ok = false,
			Reason = "RATE_LIMITED",
			ItemId = itemId,
		}
	end

	if not DataService.IsLoaded(player) then
		return {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
			ItemId = itemId,
		}
	end

	if InventoryService.IsInActiveRun(player) then
		return {
			Ok = false,
			Reason = "IN_ACTIVE_RUN",
			ItemId = itemId,
		}
	end

	local now = Workspace:GetServerTimeNow()
	local existing = activeItems[itemId]
	if existing == nil or now >= (existing.SpawnTime + existing.Duration) then
		if existing ~= nil then
			activeItems[itemId] = nil
			local expiredPayload: Types.BeltItemRemovedPayload = {
				ItemId = itemId,
				Reason = "Expired",
			}
			Remotes.GetServerEvent("BeltItemRemoved"):FireAllClients(expiredPayload)
		end
		return {
			Ok = false,
			Reason = "ITEM_UNAVAILABLE",
			ItemId = itemId,
		}
	end

	local worldPos = getItemWorldPosition(existing, now)
	if not isPlayerWithinReach(player, worldPos) then
		return {
			Ok = false,
			Reason = "TOO_FAR",
			ItemId = itemId,
			PartId = existing.PartId,
			Price = existing.Price,
		}
	end

	-- Atomic zero-yield check + commit: guarantees at most one winner and one deduction.
	local playerCoins = DataService.GetCoins(player)
	local eligible: boolean, failReason: Types.ErrorCode?, item: Types.BeltItemRecord? =
		BeltLogic.EvaluatePurchase(activeItems, itemId, playerCoins)

	if not eligible or item == nil then
		return {
			Ok = false,
			Reason = failReason or "ITEM_UNAVAILABLE",
			ItemId = itemId,
			PartId = existing.PartId,
			Price = existing.Price,
		}
	end

	-- Remove from shared belt FIRST before mutating currency/inventory (zero yields in block).
	activeItems[itemId] = nil

	local paid = DataService.AddCoins(player, -item.Price)
	if not paid then
		-- Defensive rollback (should never trigger since coins were checked above without yielding)
		activeItems[itemId] = item
		return {
			Ok = false,
			Reason = "INSUFFICIENT_COINS",
			ItemId = itemId,
			PartId = item.PartId,
			Price = item.Price,
		}
	end

	local grantResult = InventoryService.GrantPart(player, item.PartId, 1)

	local removedPayload: Types.BeltItemRemovedPayload = {
		ItemId = itemId,
		Reason = "Purchased",
		BuyerUserId = player.UserId,
	}
	Remotes.GetServerEvent("BeltItemRemoved"):FireAllClients(removedPayload)

	return {
		Ok = true,
		ItemId = itemId,
		PartId = item.PartId,
		Price = item.Price,
		IsNew = if grantResult ~= nil then grantResult.IsNew else nil,
		PreviousLevel = if grantResult ~= nil then grantResult.PreviousLevel else nil,
		NewLevel = if grantResult ~= nil then grantResult.NewLevel else nil,
		Copies = if grantResult ~= nil then grantResult.Record.Copies else nil,
		CopiesNeeded = if grantResult ~= nil then grantResult.CopiesNeeded else nil,
		IsMaxLevel = if grantResult ~= nil then grantResult.IsMaxLevel else nil,
	}
end

local function handleBuyRequest(player: Player, payload: unknown)
	local purchaseRemote = Remotes.GetServerEvent("PurchaseResult")
	if typeof(payload) ~= "table" then
		local resp: Types.PurchaseResultPayload = {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
			ItemId = "",
		}
		purchaseRemote:FireClient(player, resp)
		return
	end

	local tbl = payload :: { [unknown]: unknown }
	local rawId = tbl["ItemId"]
	if not RateLimiter.IsNonEmptyString(rawId) then
		local resp: Types.PurchaseResultPayload = {
			Ok = false,
			Reason = "INVALID_PAYLOAD",
			ItemId = "",
		}
		purchaseRemote:FireClient(player, resp)
		return
	end

	local response = BeltService.AttemptPurchase(player, rawId :: string)
	purchaseRemote:FireClient(player, response)
end

function BeltService.Init()
	DataService.ProfileLoaded:Connect(function(player: Player)
		removeExpiredItems()
		Remotes.GetServerEvent("BeltSnapshot"):FireClient(player, buildSnapshot())
	end)
end

function BeltService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetServerEvent("RequestBuyBeltItem").OnServerEvent:Connect(handleBuyRequest)

	-- Spawn first item right away, then spawn every SpawnIntervalSeconds (6s)
	task.spawn(function()
		BeltService.SpawnNextItem()
		while started do
			task.wait(BeltConfig.SpawnIntervalSeconds)
			BeltService.SpawnNextItem()
		end
	end)

	-- Periodic expiry sweep (0.5s)
	task.spawn(function()
		while started do
			task.wait(0.5)
			removeExpiredItems()
		end
	end)
end

return BeltService
