--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

local DrivingController = require(script.Parent.Parent.DrivingController)
local InputController = require(script.Parent.Parent.InputController)
local StateController = require(script.Parent.Parent.StateController)
local Theme = require(script.Parent.Theme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

local SummaryModal = {}

function SummaryModal.Mount(parent: Instance): ScreenGui
	local scope = StateController.Scope

	local isVisible = scope:Computed(function(use): boolean
		return use(DrivingController.SummaryData) ~= nil
	end)

	local titleText = scope:Computed(function(use): string
		local data = use(DrivingController.SummaryData)
		if data ~= nil and (data.NewBest or 0) > (data.OldBest or 0) then
			return "NEW DISTANCE RECORD!"
		end
		return "DISTANCE TEST COMPLETE"
	end)

	local distanceText = scope:Computed(function(use): string
		local data = use(DrivingController.SummaryData)
		return "Distance: "
			.. Theme.FormatNumber(if data ~= nil then (data.FinalDistance or 0) else 0)
			.. " studs"
	end)

	local bestText = scope:Computed(function(use): string
		local data = use(DrivingController.SummaryData)
		if data == nil then
			return ""
		end
		return string.format(
			"Best: %s -> %s",
			Theme.FormatNumber(data.OldBest or 0),
			Theme.FormatNumber(data.NewBest or 0)
		)
	end)

	local rewardText = scope:Computed(function(use): string
		local data = use(DrivingController.SummaryData)
		local gain = if data ~= nil then (data.LuckGained or 0) else 0
		local lvl = use(StateController.LuckLevel)
		if gain > 0 then
			return string.format(
				"+%s LUCK POINTS!  (Now Luck Lv. %d)",
				Theme.FormatNumber(gain),
				lvl
			)
		end
		return string.format("Beat your Best Distance to earn Luck!  (Luck Lv. %d)", lvl)
	end)

	local rewardColor = scope:Computed(function(use): Color3
		local data = use(DrivingController.SummaryData)
		return if data ~= nil and (data.LuckGained or 0) > 0
			then Theme.AccentGreen
			else Theme.TextSecondary
	end)

	local againBtn = scope:New("TextButton")({
		Name = "TestAgainButton",
		Size = UDim2.fromOffset(180, 52),
		BackgroundColor3 = Theme.AccentCyan,
		Font = Theme.FontTitle,
		Text = "TEST AGAIN",
		TextColor3 = Theme.BgDark,
		TextSize = 20,
		Selectable = true,
		[OnEvent("Activated")] = function()
			DrivingController.RequestStartDistanceTest()
		end,
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
		},
	}) :: GuiObject

	scope:Observer(isVisible):onChange(function()
		if Fusion.peek(isVisible) then
			InputController.SetModalFocus(againBtn)
		end
	end)

	local screenGui = scope:New("ScreenGui")({
		Name = "SummaryModal",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 15,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
		[Children] = {
			scope:New("Frame")({
				Visible = isVisible,
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = 0.45,
				[Children] = {
					scope:New("Frame")({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(440, 310),
						BackgroundColor3 = Theme.BgDark,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 18) }),
							scope:New("UIStroke")({ Color = Theme.AccentCyan, Thickness = 3 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(20, 20),
								Size = UDim2.new(1, -40, 0, 40),
								Font = Theme.FontTitle,
								Text = titleText,
								TextColor3 = Theme.AccentGold,
								TextScaled = true,
							}),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(20, 74),
								Size = UDim2.new(1, -40, 0, 36),
								Font = Theme.FontTitle,
								Text = distanceText,
								TextColor3 = Theme.TextPrimary,
								TextSize = 26,
							}),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(20, 118),
								Size = UDim2.new(1, -40, 0, 28),
								Font = Theme.FontBody,
								Text = bestText,
								TextColor3 = Theme.TextSecondary,
								TextSize = 18,
							}),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(20, 158),
								Size = UDim2.new(1, -40, 0, 44),
								Font = Theme.FontBody,
								Text = rewardText,
								TextColor3 = rewardColor,
								TextSize = 17,
								TextWrapped = true,
							}),
							scope:New("Frame")({
								BackgroundTransparency = 1,
								AnchorPoint = Vector2.new(0.5, 1),
								Position = UDim2.new(0.5, 0, 1, -22),
								Size = UDim2.fromOffset(380, 52),
								[Children] = {
									scope:New("UIListLayout")({
										FillDirection = Enum.FillDirection.Horizontal,
										HorizontalAlignment = Enum.HorizontalAlignment.Center,
										Padding = UDim.new(0, 16),
									}),
									againBtn,
									scope:New("TextButton")({
										Name = "BackToHubButton",
										Size = UDim2.fromOffset(180, 52),
										BackgroundColor3 = Theme.BgCard,
										Font = Theme.FontTitle,
										Text = "BACK TO HUB",
										TextColor3 = Theme.TextPrimary,
										TextSize = 20,
										Selectable = true,
										[OnEvent("Activated")] = function()
											DrivingController.DismissSummary()
											InputController.SetModalFocus(nil)
										end,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 12),
											}),
											scope:New("UIStroke")({
												Color = Theme.BorderSubtle,
												Thickness = 2,
											}),
										},
									}),
								},
							}),
						},
					}),
				},
			}),
		},
	}) :: ScreenGui

	return screenGui
end

return SummaryModal
