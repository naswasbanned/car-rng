--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

local DrivingController = require(script.Parent.Parent.DrivingController)
local StateController = require(script.Parent.Parent.StateController)
local Theme = require(script.Parent.Theme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

local DrivingHud = {}

function DrivingHud.Mount(parent: Instance): ScreenGui
	local scope = StateController.Scope

	local isVisible = DrivingController.IsDriving

	local isDistanceMode = scope:Computed(function(use): boolean
		return use(DrivingController.DrivingMode) == "DistanceTest"
	end)

	local distanceHeaderText = scope:Computed(function(use): string
		local dist = use(DrivingController.DistanceUnits)
		local best = use(StateController.BestDistance)
		if dist > best then
			return string.format("DISTANCE: %s  •  NEW RECORD!", Theme.FormatNumber(dist))
		end
		return string.format(
			"DISTANCE: %s  /  BEST: %s",
			Theme.FormatNumber(dist),
			Theme.FormatNumber(best)
		)
	end)

	local distanceHeaderColor = scope:Computed(function(use): Color3
		return if use(DrivingController.DistanceUnits) > use(StateController.BestDistance)
			then Theme.AccentGold
			else Theme.AccentCyan
	end)

	local speedText = scope:Computed(function(use): string
		return string.format("%d STUDS/S", use(DrivingController.SpeedStuds))
	end)

	local fuelLabelText = scope:Computed(function(use): string
		local ratio = use(DrivingController.FuelRatio)
		if ratio <= 0 then
			return "OUT OF FUEL — COASTING!"
		end
		return string.format("FUEL  %d%%", math.ceil(ratio * 100))
	end)

	local fuelBarColor = scope:Computed(function(use): Color3
		local ratio = use(DrivingController.FuelRatio)
		if ratio <= 0.2 then
			return Theme.AccentRed
		elseif ratio <= 0.45 then
			return Theme.AccentGold
		end
		return Theme.AccentGreen
	end)

	local fuelFillSize = scope:Computed(function(use): UDim2
		return UDim2.fromScale(math.clamp(use(DrivingController.FuelRatio), 0, 1), 1)
	end)

	local boostText = scope:Computed(function(use): string
		if use(DrivingController.BoostActive) then
			return "BOOSTING!"
		end
		local cd = use(DrivingController.BoostCooldownRemaining)
		if cd > 0.05 then
			return string.format("%.1fs", cd)
		end
		return "BOOST"
	end)

	local boostColor = scope:Computed(function(use): Color3
		if use(DrivingController.BoostActive) then
			return Theme.AccentGold
		end
		if
			use(DrivingController.BoostCooldownRemaining) > 0.05
			or use(DrivingController.FuelRatio) <= 0
		then
			return Theme.BorderSubtle
		end
		return Theme.AccentCyan
	end)

	local showTouchSteer = scope:Computed(function(use): boolean
		return use(StateController.ActiveDevice) == "Touch"
	end)

	local screenGui = scope:New("ScreenGui")({
		Name = "DrivingHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
		[Children] = {
			scope:New("Frame")({
				Name = "DrivingRoot",
				Visible = isVisible,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[Children] = {
					-- Top-Center Distance Banner (Distance Test)
					scope:New("Frame")({
						Name = "DistanceBanner",
						Visible = isDistanceMode,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 14),
						Size = UDim2.fromOffset(390, 50),
						BackgroundColor3 = Theme.BgDark,
						BackgroundTransparency = 0.1,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
							scope:New("UIStroke")({ Color = distanceHeaderColor, Thickness = 2.5 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Size = UDim2.new(1, -20, 1, 0),
								Position = UDim2.fromOffset(10, 0),
								Font = Theme.FontTitle,
								Text = distanceHeaderText,
								TextColor3 = distanceHeaderColor,
								TextScaled = true,
							}),
						},
					}),

					-- Top-Right Exit Button
					scope:New("TextButton")({
						Name = "ExitRunButton",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -16, 0, 14),
						Size = UDim2.fromOffset(132, 48),
						BackgroundColor3 = Theme.AccentRed,
						Font = Theme.FontBody,
						Text = "EXIT TO HUB",
						TextColor3 = Theme.TextPrimary,
						TextSize = 14,
						Selectable = true,
						[OnEvent("Activated")] = function()
							DrivingController.RequestAbortRun()
						end,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
							scope:New("UIStroke")({ Color = Theme.TextPrimary, Thickness = 2 }),
						},
					}),

					-- Bottom-Center Speed & Fuel Gauges
					scope:New("Frame")({
						Name = "GaugeCluster",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.new(0.5, 0, 1, -18),
						Size = UDim2.fromOffset(320, 86),
						BackgroundColor3 = Theme.BgDark,
						BackgroundTransparency = 0.12,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
							scope:New("UIStroke")({ Color = Theme.BorderSubtle, Thickness = 2 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(14, 8),
								Size = UDim2.new(1, -28, 0, 30),
								Font = Theme.FontTitle,
								Text = speedText,
								TextColor3 = Theme.TextPrimary,
								TextSize = 26,
							}),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(14, 40),
								Size = UDim2.new(1, -28, 0, 18),
								Font = Theme.FontBody,
								Text = fuelLabelText,
								TextColor3 = fuelBarColor,
								TextSize = 13,
							}),
							scope:New("Frame")({
								Position = UDim2.fromOffset(14, 62),
								Size = UDim2.new(1, -28, 0, 14),
								BackgroundColor3 = Theme.BgPanel,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 7) }),
									scope:New("Frame")({
										Size = fuelFillSize,
										BackgroundColor3 = fuelBarColor,
										[Children] = {
											scope:New("UICorner")({ CornerRadius = UDim.new(0, 7) }),
										},
									}),
								},
							}),
						},
					}),

					-- Bottom-Left Touch Steer Pads (auto-shown on Touch devices)
					scope:New("Frame")({
						Name = "TouchSteerPads",
						Visible = showTouchSteer,
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.new(0, 20, 1, -22),
						Size = UDim2.fromOffset(180, 82),
						BackgroundTransparency = 1,
						[Children] = {
							scope:New("TextButton")({
								Name = "SteerLeft",
								Size = UDim2.fromOffset(82, 82),
								Position = UDim2.fromOffset(0, 0),
								BackgroundColor3 = Theme.BgPanel,
								BackgroundTransparency = 0.15,
								Font = Theme.FontTitle,
								Text = "<",
								TextColor3 = Theme.TextPrimary,
								TextSize = 40,
								[OnEvent("MouseButton1Down")] = function()
									DrivingController.SetTouchSteer(-1)
								end,
								[OnEvent("MouseButton1Up")] = function()
									DrivingController.SetTouchSteer(0)
								end,
								[OnEvent("MouseLeave")] = function()
									DrivingController.SetTouchSteer(0)
								end,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 18) }),
									scope:New("UIStroke")({
										Color = Theme.AccentCyan,
										Thickness = 2.5,
									}),
								},
							}),
							scope:New("TextButton")({
								Name = "SteerRight",
								Size = UDim2.fromOffset(82, 82),
								Position = UDim2.fromOffset(96, 0),
								BackgroundColor3 = Theme.BgPanel,
								BackgroundTransparency = 0.15,
								Font = Theme.FontTitle,
								Text = ">",
								TextColor3 = Theme.TextPrimary,
								TextSize = 40,
								[OnEvent("MouseButton1Down")] = function()
									DrivingController.SetTouchSteer(1)
								end,
								[OnEvent("MouseButton1Up")] = function()
									DrivingController.SetTouchSteer(0)
								end,
								[OnEvent("MouseLeave")] = function()
									DrivingController.SetTouchSteer(0)
								end,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 18) }),
									scope:New("UIStroke")({
										Color = Theme.AccentCyan,
										Thickness = 2.5,
									}),
								},
							}),
						},
					}),

					-- Bottom-Right Boost Button (works on Touch, Mouse click, Space/Shift, Gamepad A/R2)
					scope:New("TextButton")({
						Name = "BoostButton",
						AnchorPoint = Vector2.new(1, 1),
						Position = UDim2.new(1, -22, 1, -22),
						Size = UDim2.fromOffset(96, 96),
						BackgroundColor3 = boostColor,
						Font = Theme.FontTitle,
						Text = boostText,
						TextColor3 = Theme.BgDark,
						TextSize = 20,
						Selectable = true,
						[OnEvent("Activated")] = function()
							DrivingController.TriggerBoost()
						end,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
							scope:New("UIStroke")({ Color = Theme.TextPrimary, Thickness = 3 }),
						},
					}),
				},
			}),
		},
	}) :: ScreenGui

	return screenGui
end

return DrivingHud
