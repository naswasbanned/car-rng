--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local SpinConfig = require(Shared.Config.SpinConfig)
local StatCalculator = require(Shared.Logic.StatCalculator)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local InputController = require(script.Parent.InputController)
local StateController = require(script.Parent.StateController)

local scope = StateController.Scope

local selectedSlot = scope:Value("Body" :: string)
local currentSelectedSlot: Types.Slot = "Body"
local previewPartId = scope:Value(nil :: string?)

local previewStats = scope:Computed(function(use): Types.ComputedCarStats
	local baseEquipped = use(StateController.Equipped)
	local owned = use(StateController.OwnedParts)
	local candidateId = use(previewPartId)
	if candidateId == nil then
		return StatCalculator.ComputeCarStats(baseEquipped, owned)
	end

	local def = PartCatalog.GetPart(candidateId)
	if def == nil or owned[candidateId] == nil then
		return StatCalculator.ComputeCarStats(baseEquipped, owned)
	end

	local simulated: Types.EquippedLoadout = {
		Body = if def.Slot == "Body" then candidateId else baseEquipped.Body,
		Engine = if def.Slot == "Engine" then candidateId else baseEquipped.Engine,
		Wheels = if def.Slot == "Wheels" then candidateId else baseEquipped.Wheels,
		Suspension = if def.Slot == "Suspension" then candidateId else baseEquipped.Suspension,
		Booster = if def.Slot == "Booster" then candidateId else baseEquipped.Booster,
	}
	return StatCalculator.ComputeCarStats(simulated, owned)
end)

local started = false

local GarageController = {
	SelectedSlot = selectedSlot,
	PreviewPartId = previewPartId,
	PreviewStats = previewStats,
}

function GarageController.Open()
	previewPartId:set(nil)
	StateController.SetActiveModal("Garage")
end

function GarageController.Close()
	previewPartId:set(nil)
	StateController.SetActiveModal("None")
end

function GarageController.GetSelectedSlot(): Types.Slot
	return currentSelectedSlot
end

function GarageController.SelectSlot(slot: Types.Slot)
	currentSelectedSlot = slot
	selectedSlot:set(slot)
	previewPartId:set(nil)
end

function GarageController.CycleSlot(direction: number)
	local current: Types.Slot = currentSelectedSlot
	local currentIdx = 1
	for i = 1, SpinConfig.SlotCount do
		local s: Types.Slot = SpinConfig.GetSlotAt(i)
		if s == current then
			currentIdx = i
			break
		end
	end
	local nextIdx = ((currentIdx - 1 + direction) % SpinConfig.SlotCount) + 1
	local nextSlot: Types.Slot = SpinConfig.GetSlotAt(nextIdx)
	GarageController.SelectSlot(nextSlot)
end

function GarageController.SetPreviewPart(partId: string?)
	previewPartId:set(partId)
end

function GarageController.EquipPart(slot: Types.Slot, partId: string)
	Remotes.GetClientEvent("RequestEquipPart"):FireServer({
		Slot = slot,
		PartId = partId,
	})
end

function GarageController.Init()
	-- Nothing required before Start.
end

function GarageController.Start()
	if started then
		return
	end
	started = true

	InputController.GarageSlotCycleRequested:Connect(function(dir: number)
		GarageController.CycleSlot(dir)
	end)

	Remotes.GetClientEvent("EquipResult").OnClientEvent:Connect(function(payload: unknown)
		if typeof(payload) ~= "table" then
			return
		end
		local result = payload :: Types.EquipResultPayload
		if result.Ok and result.PartId ~= nil then
			local def = PartCatalog.GetPart(result.PartId)
			local label = if def ~= nil then def.DisplayName else result.PartId
			StateController.PushToast("Success", "Equipped " .. label .. "!")
			previewPartId:set(nil)
		elseif not result.Ok then
			if result.Reason == "IN_ACTIVE_RUN" then
				StateController.PushToast("Warning", "Cannot swap parts during a run.")
			elseif result.Reason == "PART_NOT_OWNED" then
				StateController.PushToast("Error", "You don't own that part yet.")
			elseif result.Reason ~= "RATE_LIMITED" then
				StateController.PushToast("Error", "Could not equip part.")
			end
		end
	end)
end

return GarageController
