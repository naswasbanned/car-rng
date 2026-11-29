--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Signal = require(Shared.Signal)

local StateController = require(script.Parent.StateController)

local InputController = {}

InputController.DeviceChanged = Signal.new() :: Signal.Signal<StateController.InputDevice>
InputController.GarageSlotCycleRequested = Signal.new() :: Signal.Signal<number>

local started = false

local function detectDevice(inputType: Enum.UserInputType): StateController.InputDevice?
	if inputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif
		inputType == Enum.UserInputType.Gamepad1
		or inputType == Enum.UserInputType.Gamepad2
		or inputType == Enum.UserInputType.Gamepad3
		or inputType == Enum.UserInputType.Gamepad4
	then
		return "Gamepad"
	elseif
		inputType == Enum.UserInputType.Keyboard
		or inputType == Enum.UserInputType.MouseMovement
		or inputType == Enum.UserInputType.MouseButton1
		or inputType == Enum.UserInputType.MouseButton2
	then
		return "Keyboard"
	end
	return nil
end

local function updateDevice(device: StateController.InputDevice)
	local current: StateController.InputDevice = StateController.GetActiveDevice()
	if current ~= device then
		StateController.SetActiveDevice(device)
		InputController.DeviceChanged:Fire(device)
	end
end

function InputController.SetModalFocus(guiObject: GuiObject?)
	local device: StateController.InputDevice = StateController.GetActiveDevice()
	if device == "Gamepad" then
		GuiService.SelectedObject = guiObject
	elseif guiObject == nil then
		GuiService.SelectedObject = nil
	end
end

function InputController.Init()
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		StateController.SetActiveDevice("Gamepad")
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		StateController.SetActiveDevice("Touch")
	else
		StateController.SetActiveDevice("Keyboard")
	end
end

function InputController.Start()
	if started then
		return
	end
	started = true

	UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
		local detected: StateController.InputDevice? = detectDevice(inputType)
		if detected ~= nil then
			updateDevice(detected)
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		local modal: StateController.ActiveModal = StateController.GetActiveModal()
		if modal == "None" then
			return
		end

		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			StateController.SetActiveModal("None")
			InputController.SetModalFocus(nil)
			return
		end

		if gameProcessed then
			return
		end

		if modal == "Garage" then
			if input.KeyCode == Enum.KeyCode.ButtonL1 then
				InputController.GarageSlotCycleRequested:Fire(-1)
			elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
				InputController.GarageSlotCycleRequested:Fire(1)
			end
		end
	end)
end

return InputController
