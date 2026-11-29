--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local SpinConfig = require(Shared.Config.SpinConfig)
local SpinOdds = require(Shared.Logic.SpinOdds)
local Types = require(Shared.Types)

local InputController = require(script.Parent.Parent.InputController)
local SpinController = require(script.Parent.Parent.SpinController)
local StateController = require(script.Parent.Parent.StateController)
local Theme = require(script.Parent.Theme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

local SpinModal = {}

function SpinModal.Mount(parent: Instance): ScreenGui
	local scope = StateController.Scope

	local isVisible = scope:Computed(function(use): boolean
		return use(StateController.ActiveModal) == "Spin"
	end)

	local oddsHeader = scope:Computed(function(use): string
		return string.format("LIVE SPIN ODDS (LUCK LV. %d)", use(StateController.LuckLevel))
	end)

	local oddsRows: { GuiObject } = {}
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		local rarityColor = PartCatalog.GetRarityColor(rarity)
		local pctText = scope:Computed(function(use): string
			local probs = SpinOdds.GetNormalizedRarityProbabilities(use(StateController.LuckLevel))
			return string.format("%.2f%%", probs[rarity] * 100)
		end)

		local row = scope:New("Frame")({
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = Theme.BgCard,
			[Children] = {
				scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				scope:New("Frame")({
					Size = UDim2.new(0, 6, 1, -8),
					Position = UDim2.fromOffset(6, 4),
					BackgroundColor3 = rarityColor,
					[Children] = {
						scope:New("UICorner")({ CornerRadius = UDim.new(0, 3) }),
					},
				}),
				scope:New("TextLabel")({
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(18, 0),
					Size = UDim2.new(0.55, 0, 1, 0),
					Font = Theme.FontBody,
					Text = string.upper(rarity),
					TextColor3 = rarityColor,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				scope:New("TextLabel")({
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -10, 0, 0),
					Size = UDim2.new(0.4, 0, 1, 0),
					Font = Theme.FontBody,
					Text = pctText,
					TextColor3 = Theme.TextPrimary,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
			},
		}) :: GuiObject
		table.insert(oddsRows, row)
	end

	-- 5 radial wheel spokes/segments matching SpinController's 72-degree centers (0, 72, 144, 216, 288)
	local wheelSlices: { GuiObject } = {}
	for i = 1, SpinConfig.RarityCount do
		local rarity: Types.NormalRarity = SpinConfig.GetRarityAt(i)
		local rarityColor = PartCatalog.GetRarityColor(rarity)
		local angleDeg = (i - 1) * (360 / SpinConfig.RarityCount)
		local angleRad = math.rad(angleDeg - 90)
		local radius = 82
		local xOff = math.cos(angleRad) * radius
		local yOff = math.sin(angleRad) * radius

		local sliceBadge = scope:New("Frame")({
			Name = "Slice_" .. rarity,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.floor(xOff + 0.5), 0.5, math.floor(yOff + 0.5)),
			Size = UDim2.fromOffset(88, 44),
			Rotation = angleDeg,
			BackgroundColor3 = rarityColor,
			[Children] = {
				scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				scope:New("UIStroke")({ Color = Theme.BgDark, Thickness = 2 }),
				scope:New("TextLabel")({
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					Font = Theme.FontBody,
					Text = string.upper(rarity),
					TextColor3 = Theme.BgDark,
					TextSize = 12,
				}),
			},
		}) :: GuiObject
		table.insert(wheelSlices, sliceBadge)
	end

	local hasResult = scope:Computed(function(use): boolean
		local res = use(SpinController.LastResult)
		return res ~= nil and res.Ok
	end)

	local resultTitle = scope:Computed(function(use): string
		local res = use(SpinController.LastResult)
		if res == nil or res.PartId == nil then
			return "SPIN TO WIN PARTS!"
		end
		local def = PartCatalog.GetPart(res.PartId)
		return if def ~= nil then def.DisplayName else res.PartId
	end)

	local resultBadgeText = scope:Computed(function(use): string
		local res = use(SpinController.LastResult)
		if res == nil or res.Rarity == nil or res.Slot == nil then
			return "UNLIMITED • FREE"
		end
		return string.format("%s  •  %s", string.upper(res.Rarity), string.upper(res.Slot))
	end)

	local resultColor = scope:Computed(function(use): Color3
		local res = use(SpinController.LastResult)
		if res == nil or res.Rarity == nil then
			return Theme.AccentGreen
		end
		return PartCatalog.GetRarityColor(res.Rarity)
	end)

	local resultProgressText = scope:Computed(function(use): string
		local res = use(SpinController.LastResult)
		if res == nil or not res.Ok then
			return "Duplicates stack to level up your parts (+8% stats/lv)!"
		end
		if res.IsNew then
			return "NEW PART UNLOCKED! (Lv 1)"
		elseif res.IsMaxLevel then
			return "DUPLICATE • MAX LEVEL (Lv 10)"
		elseif
			res.PreviousLevel ~= nil
			and res.NewLevel ~= nil
			and res.NewLevel > res.PreviousLevel
		then
			return string.format(
				"LEVEL UP! Lv %d -> Lv %d (+8%% Stats!)",
				res.PreviousLevel,
				res.NewLevel
			)
		else
			return string.format(
				"DUPLICATE +1 COPY (%d / %d to Lv %d)",
				res.Copies or 0,
				res.CopiesNeeded or 1,
				(res.NewLevel or 1) + 1
			)
		end
	end)

	local spinButtonText = scope:Computed(function(use): string
		return if use(SpinController.IsSpinning) then "SPINNING..." else "FREE SPIN"
	end)

	local spinButtonColor = scope:Computed(function(use): Color3
		return if use(SpinController.IsSpinning) then Theme.BorderSubtle else Theme.AccentGreen
	end)

	local spinButtonRef = scope:New("TextButton")({
		Name = "SpinButton",
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor3 = spinButtonColor,
		Font = Theme.FontTitle,
		Text = spinButtonText,
		TextColor3 = Theme.BgDark,
		TextSize = 26,
		Selectable = true,
		[OnEvent("Activated")] = function()
			SpinController.TriggerSpin()
		end,
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
			scope:New("UIStroke")({ Color = Theme.TextPrimary, Thickness = 2 }),
		},
	}) :: GuiObject

	scope:Observer(isVisible):onChange(function()
		if Fusion.peek(isVisible) then
			InputController.SetModalFocus(spinButtonRef)
		end
	end)

	local screenGui = scope:New("ScreenGui")({
		Name = "SpinModal",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
		[Children] = {
			scope:New("Frame")({
				Name = "Backdrop",
				Visible = isVisible,
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = 0.45,
				[Children] = {
					scope:New("Frame")({
						Name = "Card",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.new(0.92, 0, 0.88, 0),
						BackgroundColor3 = Theme.BgDark,
						[Children] = {
							scope:New("UISizeConstraint")({
								MaxSize = Vector2.new(820, 540),
								MinSize = Vector2.new(300, 320),
							}),
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 18) }),
							scope:New("UIStroke")({ Color = Theme.AccentGreen, Thickness = 3 }),

							-- Header
							scope:New("Frame")({
								Size = UDim2.new(1, 0, 0, 56),
								BackgroundColor3 = Theme.BgPanel,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 16) }),
									scope:New("TextLabel")({
										BackgroundTransparency = 1,
										Position = UDim2.fromOffset(20, 0),
										Size = UDim2.new(0.7, 0, 1, 0),
										Font = Theme.FontTitle,
										Text = "FREE SPIN WHEEL",
										TextColor3 = Theme.AccentGreen,
										TextSize = 28,
										TextXAlignment = Enum.TextXAlignment.Left,
									}),
									scope:New("TextButton")({
										Name = "CloseButton",
										AnchorPoint = Vector2.new(1, 0.5),
										Position = UDim2.new(1, -12, 0.5, 0),
										Size = UDim2.fromOffset(48, 42),
										BackgroundColor3 = Theme.AccentRed,
										Font = Theme.FontTitle,
										Text = "X",
										TextColor3 = Theme.TextPrimary,
										TextSize = 22,
										Selectable = true,
										[OnEvent("Activated")] = function()
											SpinController.Close()
										end,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 10),
											}),
										},
									}),
								},
							}),

							-- Body Container
							scope:New("Frame")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(16, 68),
								Size = UDim2.new(1, -32, 1, -84),
								[Children] = {
									-- Left: Animated Wheel
									scope:New("Frame")({
										Size = UDim2.new(0.5, -10, 1, 0),
										BackgroundColor3 = Theme.BgPanel,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 14),
											}),
											-- Top Pointer
											scope:New("TextLabel")({
												AnchorPoint = Vector2.new(0.5, 0),
												Position = UDim2.new(0.5, 0, 0, 8),
												Size = UDim2.fromOffset(36, 30),
												BackgroundTransparency = 1,
												Font = Theme.FontTitle,
												Text = "V",
												TextColor3 = Theme.AccentGold,
												TextSize = 28,
												ZIndex = 5,
											}),
											-- Rotating Wheel Disc
											scope:New("Frame")({
												Name = "WheelDisc",
												AnchorPoint = Vector2.new(0.5, 0.5),
												Position = UDim2.new(0.5, 0, 0.5, 10),
												Size = UDim2.fromOffset(250, 250),
												Rotation = SpinController.WheelRotation,
												BackgroundColor3 = Theme.BgDark,
												[Children] = {
													scope:New("UICorner")({
														CornerRadius = UDim.new(1, 0),
													}),
													scope:New("UIStroke")({
														Color = Theme.AccentGold,
														Thickness = 4,
													}),
													table.unpack(wheelSlices),
													-- Center cap
													scope:New("Frame")({
														AnchorPoint = Vector2.new(0.5, 0.5),
														Position = UDim2.fromScale(0.5, 0.5),
														Size = UDim2.fromOffset(54, 54),
														BackgroundColor3 = Theme.BgPanel,
														ZIndex = 4,
														[Children] = {
															scope:New("UICorner")({
																CornerRadius = UDim.new(1, 0),
															}),
															scope:New("UIStroke")({
																Color = Theme.AccentGold,
																Thickness = 3,
															}),
															scope:New("TextLabel")({
																BackgroundTransparency = 1,
																Size = UDim2.fromScale(1, 1),
																Font = Theme.FontTitle,
																Text = "GO",
																TextColor3 = Theme.AccentGold,
																TextSize = 18,
															}),
														},
													}),
												},
											}),
											-- Skip button
											scope:New("TextButton")({
												Visible = SpinController.CanSkip,
												AnchorPoint = Vector2.new(0.5, 1),
												Position = UDim2.new(0.5, 0, 1, -10),
												Size = UDim2.fromOffset(120, 36),
												BackgroundColor3 = Theme.BgCard,
												Font = Theme.FontBody,
												Text = "SKIP",
												TextColor3 = Theme.TextPrimary,
												TextSize = 14,
												Selectable = true,
												[OnEvent("Activated")] = function()
													SpinController.SkipAnimation()
												end,
												[Children] = {
													scope:New("UICorner")({
														CornerRadius = UDim.new(0, 8),
													}),
												},
											}),
										},
									}),

									-- Right: Result + Live Odds + Spin CTA
									scope:New("Frame")({
										Position = UDim2.new(0.5, 10, 0, 0),
										Size = UDim2.new(0.5, -10, 1, 0),
										BackgroundTransparency = 1,
										[Children] = {
											scope:New("UIListLayout")({
												Padding = UDim.new(0, 10),
												SortOrder = Enum.SortOrder.LayoutOrder,
											}),
											-- Result Card
											scope:New("Frame")({
												LayoutOrder = 1,
												Size = UDim2.new(1, 0, 0, 146),
												BackgroundColor3 = Theme.BgPanel,
												[Children] = {
													scope:New("UICorner")({
														CornerRadius = UDim.new(0, 12),
													}),
													scope:New("UIStroke")({
														Color = resultColor,
														Thickness = 2.5,
													}),
													scope:New("TextLabel")({
														BackgroundTransparency = 1,
														Position = UDim2.fromOffset(12, 10),
														Size = UDim2.new(1, -24, 0, 22),
														Font = Theme.FontBody,
														Text = resultBadgeText,
														TextColor3 = resultColor,
														TextSize = 14,
														TextXAlignment = Enum.TextXAlignment.Left,
													}),
													scope:New("TextLabel")({
														BackgroundTransparency = 1,
														Position = UDim2.fromOffset(12, 34),
														Size = UDim2.new(1, -24, 0, 32),
														Font = Theme.FontTitle,
														Text = resultTitle,
														TextColor3 = Theme.TextPrimary,
														TextSize = 24,
														TextXAlignment = Enum.TextXAlignment.Left,
														TextTruncate = Enum.TextTruncate.AtEnd,
													}),
													scope:New("TextLabel")({
														BackgroundTransparency = 1,
														Position = UDim2.fromOffset(12, 68),
														Size = UDim2.new(1, -24, 0, 32),
														Font = Theme.FontMedium,
														Text = resultProgressText,
														TextColor3 = Theme.TextSecondary,
														TextSize = 13,
														TextWrapped = true,
														TextXAlignment = Enum.TextXAlignment.Left,
													}),
													scope:New("TextButton")({
														Visible = hasResult,
														Position = UDim2.fromOffset(12, 104),
														Size = UDim2.fromOffset(140, 34),
														BackgroundColor3 = Theme.AccentBlue,
														Font = Theme.FontBody,
														Text = "EQUIP NOW",
														TextColor3 = Theme.TextPrimary,
														TextSize = 14,
														Selectable = true,
														[OnEvent("Activated")] = function()
															SpinController.EquipLastResult()
														end,
														[Children] = {
															scope:New("UICorner")({
																CornerRadius = UDim.new(0, 8),
															}),
														},
													}),
												},
											}),
											-- Live Odds Panel
											scope:New("Frame")({
												LayoutOrder = 2,
												Size = UDim2.new(1, 0, 0, 198),
												BackgroundColor3 = Theme.BgPanel,
												[Children] = {
													scope:New("UICorner")({
														CornerRadius = UDim.new(0, 12),
													}),
													scope:New("TextLabel")({
														BackgroundTransparency = 1,
														Position = UDim2.fromOffset(12, 8),
														Size = UDim2.new(1, -24, 0, 22),
														Font = Theme.FontBody,
														Text = oddsHeader,
														TextColor3 = Theme.TextSecondary,
														TextSize = 13,
														TextXAlignment = Enum.TextXAlignment.Left,
													}),
													scope:New("Frame")({
														BackgroundTransparency = 1,
														Position = UDim2.fromOffset(10, 34),
														Size = UDim2.new(1, -20, 1, -40),
														[Children] = {
															scope:New("UIListLayout")({
																Padding = UDim.new(0, 4),
																SortOrder = Enum.SortOrder.LayoutOrder,
															}),
															table.unpack(oddsRows),
														},
													}),
												},
											}),
											-- Spin CTA
											scope:New("Frame")({
												LayoutOrder = 3,
												Size = UDim2.new(1, 0, 0, 58),
												BackgroundTransparency = 1,
												[Children] = { spinButtonRef },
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

return SpinModal
