--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local SpinConfig = require(Shared.Config.SpinConfig)

local DrivingController = require(script.Parent.Parent.DrivingController)
local GarageController = require(script.Parent.Parent.GarageController)
local SpinController = require(script.Parent.Parent.SpinController)
local StateController = require(script.Parent.Parent.StateController)
local Theme = require(script.Parent.Theme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

local HubHud = {}

function HubHud.Mount(parent: Instance): ScreenGui
	local scope = StateController.Scope

	local isHubVisible = scope:Computed(function(use): boolean
		return use(StateController.ActiveModal) == "None"
			and not use(DrivingController.IsDriving)
			and use(DrivingController.SummaryData) == nil
	end)

	local coinsText = scope:Computed(function(use): string
		return "COINS: " .. Theme.FormatNumber(use(StateController.Coins))
	end)

	local luckText = scope:Computed(function(use): string
		local lvl = use(StateController.LuckLevel)
		local pts = use(StateController.LuckPoints)
		if lvl >= SpinConfig.MaxLuckLevel then
			return string.format("LUCK LV. %d (MAX)", lvl)
		end
		return string.format("LUCK LV. %d  (%s pts)", lvl, Theme.FormatNumber(pts))
	end)

	local luckProgress = scope:Computed(function(use): UDim2
		local lvl = use(StateController.LuckLevel)
		if lvl >= SpinConfig.MaxLuckLevel then
			return UDim2.fromScale(1, 1)
		end
		local pts = use(StateController.LuckPoints)
		local floorPts = lvl * lvl * SpinConfig.LuckPointsPerSquare
		local nextPts = use(StateController.NextLuckPoints)
		local span = math.max(1, nextPts - floorPts)
		local ratio = math.clamp((pts - floorPts) / span, 0, 1)
		return UDim2.fromScale(ratio, 1)
	end)

	local bestText = scope:Computed(function(use): string
		return "BEST DIST: " .. Theme.FormatNumber(use(StateController.BestDistance))
	end)

	local screenGui = scope:New("ScreenGui")({
		Name = "HubHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
		[Children] = {
			-- Top-left resource bar
			scope:New("Frame")({
				Name = "ResourceBar",
				Visible = isHubVisible,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.fromOffset(290, 134),
				[Children] = {
					scope:New("UIListLayout")({
						Padding = UDim.new(0, 8),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					-- Coins pill
					scope:New("Frame")({
						LayoutOrder = 1,
						Size = UDim2.new(1, 0, 0, 42),
						BackgroundColor3 = Theme.BgPanel,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
							scope:New("UIStroke")({ Color = Theme.AccentGold, Thickness = 2 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Size = UDim2.new(1, -20, 1, 0),
								Position = UDim2.fromOffset(12, 0),
								Font = Theme.FontTitle,
								Text = coinsText,
								TextColor3 = Theme.AccentGold,
								TextSize = 22,
								TextXAlignment = Enum.TextXAlignment.Left,
							}),
						},
					}),
					-- Luck pill + bar
					scope:New("Frame")({
						LayoutOrder = 2,
						Size = UDim2.new(1, 0, 0, 50),
						BackgroundColor3 = Theme.BgPanel,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
							scope:New("UIStroke")({ Color = Theme.AccentGreen, Thickness = 2 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Size = UDim2.new(1, -20, 0, 26),
								Position = UDim2.fromOffset(12, 4),
								Font = Theme.FontBody,
								Text = luckText,
								TextColor3 = Theme.AccentGreen,
								TextSize = 15,
								TextXAlignment = Enum.TextXAlignment.Left,
							}),
							scope:New("Frame")({
								Size = UDim2.new(1, -24, 0, 10),
								Position = UDim2.fromOffset(12, 32),
								BackgroundColor3 = Theme.BgDark,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 5) }),
									scope:New("Frame")({
										Size = luckProgress,
										BackgroundColor3 = Theme.AccentGreen,
										[Children] = {
											scope:New("UICorner")({ CornerRadius = UDim.new(0, 5) }),
										},
									}),
								},
							}),
						},
					}),
					-- Best distance badge
					scope:New("Frame")({
						LayoutOrder = 3,
						Size = UDim2.new(1, 0, 0, 30),
						BackgroundColor3 = Theme.BgPanel,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }),
							scope:New("UIStroke")({ Color = Theme.AccentCyan, Thickness = 1.5 }),
							scope:New("TextLabel")({
								BackgroundTransparency = 1,
								Size = UDim2.new(1, -20, 1, 0),
								Position = UDim2.fromOffset(12, 0),
								Font = Theme.FontBody,
								Text = bestText,
								TextColor3 = Theme.TextPrimary,
								TextSize = 14,
								TextXAlignment = Enum.TextXAlignment.Left,
							}),
						},
					}),
				},
			}),

			-- Bottom-center Hub Quick Action Buttons (Garage + Free Spin)
			scope:New("Frame")({
				Name = "QuickActions",
				Visible = isHubVisible,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -18),
				Size = UDim2.fromOffset(332, 56),
				BackgroundTransparency = 1,
				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, 12),
					}),
					scope:New("TextButton")({
						Name = "OpenSpinButton",
						Size = UDim2.fromOffset(160, 56),
						BackgroundColor3 = Theme.AccentGreen,
						Font = Theme.FontTitle,
						Text = "FREE SPIN",
						TextColor3 = Theme.BgDark,
						TextSize = 22,
						Selectable = true,
						[OnEvent("Activated")] = function()
							SpinController.Open()
						end,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
							scope:New("UIStroke")({ Color = Theme.TextPrimary, Thickness = 2 }),
						},
					}),
					scope:New("TextButton")({
						Name = "OpenGarageButton",
						Size = UDim2.fromOffset(160, 56),
						BackgroundColor3 = Theme.AccentBlue,
						Font = Theme.FontTitle,
						Text = "GARAGE",
						TextColor3 = Theme.TextPrimary,
						TextSize = 22,
						Selectable = true,
						[OnEvent("Activated")] = function()
							GarageController.Open()
						end,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
							scope:New("UIStroke")({ Color = Theme.TextPrimary, Thickness = 2 }),
						},
					}),
				},
			}),

			-- Top-center Toast Notification Stack
			scope:New("Frame")({
				Name = "ToastStack",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 16),
				Size = UDim2.fromOffset(380, 200),
				BackgroundTransparency = 1,
				ZIndex = 20,
				[Children] = {
					scope:New("UIListLayout")({
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, 6),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}) :: unknown,
					scope:ForValues(
						StateController.Toasts,
						function(
							_use,
							innerScope: typeof(StateController.Scope),
							toast: StateController.ToastItem
						)
							local accent = Theme.GetToastColor(toast.Kind)
							return innerScope:New("Frame")({
								LayoutOrder = toast.Id,
								Size = UDim2.new(1, 0, 0, 38),
								BackgroundColor3 = Theme.BgDark,
								BackgroundTransparency = 0.08,
								[Children] = {
									innerScope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
									innerScope:New("UIStroke")({ Color = accent, Thickness = 2 }),
									innerScope:New("TextLabel")({
										BackgroundTransparency = 1,
										Size = UDim2.new(1, -20, 1, 0),
										Position = UDim2.fromOffset(10, 0),
										Font = Theme.FontBody,
										Text = toast.Message,
										TextColor3 = Theme.TextPrimary,
										TextSize = 15,
										TextTruncate = Enum.TextTruncate.AtEnd,
									}),
								},
							})
						end
					),
				},
			}),
		},
	}) :: ScreenGui

	return screenGui
end

return HubHud
