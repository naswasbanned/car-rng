--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Shared = ReplicatedStorage.Shared
local PartCatalog = require(Shared.Catalog.PartCatalog)
local LevelConfig = require(Shared.Config.LevelConfig)
local SpinConfig = require(Shared.Config.SpinConfig)
local CarBuilder = require(Shared.Logic.CarBuilder)
local Leveling = require(Shared.Logic.Leveling)
local Types = require(Shared.Types)

local GarageController = require(script.Parent.Parent.GarageController)
local InputController = require(script.Parent.Parent.InputController)
local StateController = require(script.Parent.Parent.StateController)
local Theme = require(script.Parent.Theme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

type OwnedCardData = {
	Def: Types.PartDefinition,
	Record: Types.OwnedPartRecord,
	IsEquipped: boolean,
}

local GarageModal = {}

local function getEquippedFromTable(eq: Types.EquippedLoadout, slot: Types.Slot): string
	if slot == "Body" then
		return eq.Body
	elseif slot == "Engine" then
		return eq.Engine
	elseif slot == "Wheels" then
		return eq.Wheels
	elseif slot == "Suspension" then
		return eq.Suspension
	else
		return eq.Booster
	end
end

local function buildStatBar(
	scope: typeof(StateController.Scope),
	label: string,
	maxValue: number,
	barColor: Color3,
	layoutOrder: number,
	getter: (Types.ComputedCarStats) -> number
): GuiObject
	local valueText = scope:Computed(function(use): string
		local baseVal = getter(use(StateController.CarStats))
		local prevVal = getter(use(GarageController.PreviewStats))
		local delta = prevVal - baseVal
		if math.abs(delta) >= 0.05 then
			local sign = if delta > 0 then "+" else ""
			return string.format("%.1f (%s%.1f)", baseVal, sign, delta)
		end
		return string.format("%.1f", baseVal)
	end)

	local valueColor = scope:Computed(function(use): Color3
		local baseVal = getter(use(StateController.CarStats))
		local prevVal = getter(use(GarageController.PreviewStats))
		if prevVal > baseVal + 0.05 then
			return Theme.AccentGreen
		elseif prevVal < baseVal - 0.05 then
			return Theme.AccentRed
		end
		return Theme.TextPrimary
	end)

	local fillSize = scope:Computed(function(use): UDim2
		local val = getter(use(GarageController.PreviewStats))
		return UDim2.fromScale(math.clamp(val / maxValue, 0.03, 1), 1)
	end)

	return scope:New("Frame")({
		LayoutOrder = layoutOrder,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		[Children] = {
			scope:New("TextLabel")({
				BackgroundTransparency = 1,
				Size = UDim2.new(0.45, 0, 0, 16),
				Font = Theme.FontBody,
				Text = label,
				TextColor3 = Theme.TextSecondary,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			scope:New("TextLabel")({
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				Size = UDim2.new(0.55, 0, 0, 16),
				Font = Theme.FontBody,
				Text = valueText,
				TextColor3 = valueColor,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
			scope:New("Frame")({
				Position = UDim2.fromOffset(0, 19),
				Size = UDim2.new(1, 0, 0, 10),
				BackgroundColor3 = Theme.BgDark,
				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 5) }),
					scope:New("Frame")({
						Size = fillSize,
						BackgroundColor3 = barColor,
						[Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 5) }),
						},
					}),
				},
			}),
		},
	}) :: GuiObject
end

function GarageModal.Mount(parent: Instance): ScreenGui
	local scope = StateController.Scope

	local isVisible = scope:Computed(function(use): boolean
		return use(StateController.ActiveModal) == "Garage"
	end)

	-- 5 Slot Tabs (Left Column)
	local slotButtons: { GuiObject } = {}
	local firstSlotButton: GuiObject? = nil
	for i = 1, SpinConfig.SlotCount do
		local slot: Types.Slot = SpinConfig.GetSlotAt(i)
		local isSelected = scope:Computed(function(use): boolean
			return use(GarageController.SelectedSlot) == slot
		end)

		local eqName = scope:Computed(function(use): string
			local eqId = getEquippedFromTable(use(StateController.Equipped), slot)
			local def = PartCatalog.GetPart(eqId)
			local rec = use(StateController.OwnedParts)[eqId]
			local lvl = if rec ~= nil then rec.Level else 1
			return string.format("%s (Lv %d)", if def ~= nil then def.DisplayName else eqId, lvl)
		end)

		local eqColor = scope:Computed(function(use): Color3
			local eqId = getEquippedFromTable(use(StateController.Equipped), slot)
			local def = PartCatalog.GetPart(eqId)
			return if def ~= nil then PartCatalog.GetRarityColor(def.Rarity) else Theme.BorderSubtle
		end)

		local btnBg = scope:Computed(function(use): Color3
			return if use(isSelected) then Theme.BgCardHover else Theme.BgCard
		end)

		local btn = scope:New("TextButton")({
			Name = "SlotTab_" .. slot,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 62),
			BackgroundColor3 = btnBg,
			Text = "",
			Selectable = true,
			[OnEvent("Activated")] = function()
				GarageController.SelectSlot(slot)
			end,
			[Children] = {
				scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				scope:New("UIStroke")({
					Color = scope:Computed(function(use): Color3
						return if use(isSelected) then Theme.AccentBlue else Theme.BorderSubtle
					end),
					Thickness = scope:Computed(function(use): number
						return if use(isSelected) then 3 else 1.5
					end),
				}),
				scope:New("Frame")({
					Size = UDim2.new(0, 6, 1, -12),
					Position = UDim2.fromOffset(6, 6),
					BackgroundColor3 = eqColor,
					[Children] = {
						scope:New("UICorner")({ CornerRadius = UDim.new(0, 3) }),
					},
				}),
				scope:New("TextLabel")({
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(18, 8),
					Size = UDim2.new(1, -24, 0, 20),
					Font = Theme.FontTitle,
					Text = string.upper(slot),
					TextColor3 = Theme.TextPrimary,
					TextSize = 16,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				scope:New("TextLabel")({
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(18, 32),
					Size = UDim2.new(1, -24, 0, 20),
					Font = Theme.FontMedium,
					Text = eqName,
					TextColor3 = eqColor,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
			},
		}) :: GuiObject
		if firstSlotButton == nil then
			firstSlotButton = btn
		end
		table.insert(slotButtons, btn)
	end

	-- Owned Parts List for active slot (Right Column)
	local ownedCards = scope:Computed(function(use): { OwnedCardData }
		local _slotTrack = use(GarageController.SelectedSlot)
		local slot: Types.Slot = GarageController.GetSelectedSlot()
		local owned = use(StateController.OwnedParts)
		local eqId = getEquippedFromTable(use(StateController.Equipped), slot)
		local list: { OwnedCardData } = {}

		for _, def in ipairs(PartCatalog.GetPartsBySlot(slot)) do
			local rec = owned[def.Id]
			if rec ~= nil then
				table.insert(list, {
					Def = def,
					Record = rec,
					IsEquipped = def.Id == eqId,
				})
			end
		end

		table.sort(list, function(a: OwnedCardData, b: OwnedCardData): boolean
			local rankA = Theme.GetRarityRank(a.Def.Rarity)
			local rankB = Theme.GetRarityRank(b.Def.Rarity)
			if rankA ~= rankB then
				return rankA > rankB
			end
			if a.Record.Level ~= b.Record.Level then
				return a.Record.Level > b.Record.Level
			end
			return a.Def.Id < b.Def.Id
		end)

		return list
	end)

	local boosterSummary = scope:Computed(function(use): string
		local st = use(GarageController.PreviewStats)
		return string.format(
			"BOOSTER: +%.0f Power  •  %.1fs Dur  •  %.1fs CD",
			st.BoostStrength,
			st.BoostDuration,
			st.BoostCooldown
		)
	end)

	-- Live 3D ViewportFrame
	local viewport = scope:New("ViewportFrame")({
		Name = "CarViewport",
		Size = UDim2.new(1, 0, 0, 200),
		BackgroundColor3 = Theme.BgDark,
		Ambient = Color3.fromRGB(160, 175, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -0.5),
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
			scope:New("UIStroke")({ Color = Theme.BorderSubtle, Thickness = 2 }),
		},
	}) :: ViewportFrame

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport

	local vpCamera = Instance.new("Camera")
	vpCamera.FieldOfView = 42
	vpCamera.CFrame = CFrame.lookAt(Vector3.new(12, 6.5, -13), Vector3.new(0, 1, 0))
	vpCamera.Parent = viewport
	viewport.CurrentCamera = vpCamera

	local previewCarModel: Model? = nil
	local previewYaw = 0

	local function rebuildPreviewCar()
		if previewCarModel ~= nil then
			previewCarModel:Destroy()
			previewCarModel = nil
		end
		local eq = Fusion.peek(StateController.Equipped)
		local model = CarBuilder.BuildCarModel(eq, { Anchored = true })
		model:PivotTo(CFrame.Angles(0, previewYaw, 0))
		model.Parent = worldModel
		previewCarModel = model
	end

	scope:Observer(StateController.Equipped):onBind(rebuildPreviewCar)

	RunService.RenderStepped:Connect(function(dt: number)
		if Fusion.peek(isVisible) and previewCarModel ~= nil then
			previewYaw += dt * 0.75
			previewCarModel:PivotTo(CFrame.Angles(0, previewYaw, 0))
		end
	end)

	scope:Observer(isVisible):onChange(function()
		if Fusion.peek(isVisible) then
			rebuildPreviewCar()
			InputController.SetModalFocus(firstSlotButton)
		end
	end)

	local screenGui = scope:New("ScreenGui")({
		Name = "GarageModal",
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
						Size = UDim2.new(0.95, 0, 0.9, 0),
						BackgroundColor3 = Theme.BgDark,
						[Children] = {
							scope:New("UISizeConstraint")({
								MaxSize = Vector2.new(980, 580),
								MinSize = Vector2.new(310, 340),
							}),
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 18) }),
							scope:New("UIStroke")({ Color = Theme.AccentBlue, Thickness = 3 }),

							-- Header
							scope:New("Frame")({
								Size = UDim2.new(1, 0, 0, 54),
								BackgroundColor3 = Theme.BgPanel,
								[Children] = {
									scope:New("UICorner")({ CornerRadius = UDim.new(0, 16) }),
									scope:New("TextLabel")({
										BackgroundTransparency = 1,
										Position = UDim2.fromOffset(20, 0),
										Size = UDim2.new(0.7, 0, 1, 0),
										Font = Theme.FontTitle,
										Text = "CAR GARAGE (5 SLOTS)",
										TextColor3 = Theme.AccentBlue,
										TextSize = 26,
										TextXAlignment = Enum.TextXAlignment.Left,
									}),
									scope:New("TextButton")({
										Name = "CloseButton",
										AnchorPoint = Vector2.new(1, 0.5),
										Position = UDim2.new(1, -12, 0.5, 0),
										Size = UDim2.fromOffset(48, 40),
										BackgroundColor3 = Theme.AccentRed,
										Font = Theme.FontTitle,
										Text = "X",
										TextColor3 = Theme.TextPrimary,
										TextSize = 22,
										Selectable = true,
										[OnEvent("Activated")] = function()
											GarageController.Close()
										end,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 10),
											}),
										},
									}),
								},
							}),

							-- 3-Column Body
							scope:New("Frame")({
								BackgroundTransparency = 1,
								Position = UDim2.fromOffset(14, 66),
								Size = UDim2.new(1, -28, 1, -80),
								[Children] = {
									-- Left: 5 Slots
									scope:New("Frame")({
										Size = UDim2.new(0.24, -6, 1, 0),
										BackgroundColor3 = Theme.BgPanel,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 12),
											}) :: unknown,
											scope:New("UIPadding")({
												PaddingTop = UDim.new(0, 10),
												PaddingBottom = UDim.new(0, 10),
												PaddingLeft = UDim.new(0, 10),
												PaddingRight = UDim.new(0, 10),
											}),
											scope:New("UIListLayout")({
												Padding = UDim.new(0, 8),
												SortOrder = Enum.SortOrder.LayoutOrder,
											}),
											table.unpack(slotButtons),
										},
									}),

									-- Center: Live 3D Car Preview + 4 Live Stat Bars
									scope:New("Frame")({
										Position = UDim2.new(0.24, 6, 0, 0),
										Size = UDim2.new(0.38, -12, 1, 0),
										BackgroundColor3 = Theme.BgPanel,
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 12),
											}) :: unknown,
											scope:New("UIPadding")({
												PaddingTop = UDim.new(0, 10),
												PaddingBottom = UDim.new(0, 10),
												PaddingLeft = UDim.new(0, 12),
												PaddingRight = UDim.new(0, 12),
											}),
											scope:New("UIListLayout")({
												Padding = UDim.new(0, 8),
												SortOrder = Enum.SortOrder.LayoutOrder,
											}),
											viewport,
											buildStatBar(
												scope,
												"TOP SPEED",
												300,
												Theme.AccentCyan,
												2,
												function(s)
													return s.TopSpeed
												end
											),
											buildStatBar(
												scope,
												"ACCELERATION",
												220,
												Theme.AccentGold,
												3,
												function(s)
													return s.Acceleration
												end
											),
											buildStatBar(
												scope,
												"HANDLING",
												220,
												Theme.AccentGreen,
												4,
												function(s)
													return s.Handling
												end
											),
											buildStatBar(
												scope,
												"FUEL",
												220,
												Theme.AccentBlue,
												5,
												function(s)
													return s.Fuel
												end
											),
											scope:New("TextLabel")({
												LayoutOrder = 6,
												BackgroundTransparency = 1,
												Size = UDim2.new(1, 0, 0, 22),
												Font = Theme.FontBody,
												Text = boosterSummary,
												TextColor3 = Theme.AccentGold,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
											}),
										},
									}),

									-- Right: Owned Parts List for Active Slot
									scope:New("ScrollingFrame")({
										Position = UDim2.new(0.62, 6, 0, 0),
										Size = UDim2.new(0.38, -6, 1, 0),
										BackgroundColor3 = Theme.BgPanel,
										BorderSizePixel = 0,
										ScrollBarThickness = 6,
										AutomaticCanvasSize = Enum.AutomaticSize.Y,
										CanvasSize = UDim2.fromOffset(0, 0),
										[Children] = {
											scope:New("UICorner")({
												CornerRadius = UDim.new(0, 12),
											}) :: unknown,
											scope:New("UIPadding")({
												PaddingTop = UDim.new(0, 10),
												PaddingBottom = UDim.new(0, 10),
												PaddingLeft = UDim.new(0, 10),
												PaddingRight = UDim.new(0, 14),
											}),
											scope:New("UIListLayout")({
												Padding = UDim.new(0, 8),
												SortOrder = Enum.SortOrder.LayoutOrder,
											}),
											scope:ForValues(
												ownedCards,
												function(
													_use,
													innerScope: typeof(StateController.Scope),
													card: OwnedCardData
												)
													local rarityColor =
														PartCatalog.GetRarityColor(card.Def.Rarity)
													local isMax = card.Record.Level
														>= LevelConfig.MaxLevel
													local needed =
														Leveling.GetCopiesNeededForNextLevel(
															card.Record.Level
														)
													local copyText = if isMax
														then "MAX LEVEL"
														else string.format(
															"Copies: %d / %d",
															card.Record.Copies,
															needed
														)
													local copyRatio = if isMax
														then 1
														else math.clamp(
															card.Record.Copies / math.max(1, needed),
															0,
															1
														)

													return innerScope:New("Frame")({
														Size = UDim2.new(1, 0, 0, 96),
														BackgroundColor3 = Theme.BgCard,
														[Children] = {
															innerScope:New("UICorner")({
																CornerRadius = UDim.new(0, 10),
															}),
															innerScope:New("UIStroke")({
																Color = if card.IsEquipped
																	then Theme.AccentGreen
																	else rarityColor,
																Thickness = if card.IsEquipped
																	then 2.5
																	else 1.5,
															}),
															innerScope:New("TextLabel")({
																BackgroundTransparency = 1,
																Position = UDim2.fromOffset(10, 6),
																Size = UDim2.new(0.65, 0, 0, 18),
																Font = Theme.FontBody,
																Text = string.format(
																	"%s  •  LV %d",
																	string.upper(card.Def.Rarity),
																	card.Record.Level
																),
																TextColor3 = rarityColor,
																TextSize = 12,
																TextXAlignment = Enum.TextXAlignment.Left,
															}),
															innerScope:New("TextLabel")({
																BackgroundTransparency = 1,
																Position = UDim2.fromOffset(10, 24),
																Size = UDim2.new(0.65, 0, 0, 22),
																Font = Theme.FontTitle,
																Text = card.Def.DisplayName,
																TextColor3 = Theme.TextPrimary,
																TextSize = 18,
																TextXAlignment = Enum.TextXAlignment.Left,
																TextTruncate = Enum.TextTruncate.AtEnd,
															}),
															innerScope:New("TextLabel")({
																BackgroundTransparency = 1,
																Position = UDim2.fromOffset(10, 50),
																Size = UDim2.new(0.62, 0, 0, 16),
																Font = Theme.FontMedium,
																Text = copyText,
																TextColor3 = Theme.TextSecondary,
																TextSize = 12,
																TextXAlignment = Enum.TextXAlignment.Left,
															}),
															innerScope:New("Frame")({
																Position = UDim2.fromOffset(10, 72),
																Size = UDim2.new(0.6, 0, 0, 8),
																BackgroundColor3 = Theme.BgDark,
																[Children] = {
																	innerScope:New("UICorner")({
																		CornerRadius = UDim.new(
																			0,
																			4
																		),
																	}),
																	innerScope:New("Frame")({
																		Size = UDim2.fromScale(
																			copyRatio,
																			1
																		),
																		BackgroundColor3 = rarityColor,
																		[Children] = {
																			innerScope:New(
																				"UICorner"
																			)({
																				CornerRadius = UDim.new(
																					0,
																					4
																				),
																			}),
																		},
																	}),
																},
															}),
															innerScope:New("TextButton")({
																AnchorPoint = Vector2.new(1, 0.5),
																Position = UDim2.new(
																	1,
																	-10,
																	0.5,
																	0
																),
																Size = UDim2.fromOffset(92, 48),
																BackgroundColor3 = if card.IsEquipped
																	then Theme.AccentGreen
																	else Theme.AccentBlue,
																Font = Theme.FontBody,
																Text = if card.IsEquipped
																	then "EQUIPPED"
																	else "EQUIP",
																TextColor3 = if card.IsEquipped
																	then Theme.BgDark
																	else Theme.TextPrimary,
																TextSize = 13,
																Selectable = true,
																[OnEvent("MouseEnter")] = function()
																	if not card.IsEquipped then
																		GarageController.SetPreviewPart(
																			card.Def.Id
																		)
																	end
																end,
																[OnEvent("MouseLeave")] = function()
																	GarageController.SetPreviewPart(
																		nil
																	)
																end,
																[OnEvent("SelectionGained")] = function()
																	if not card.IsEquipped then
																		GarageController.SetPreviewPart(
																			card.Def.Id
																		)
																	end
																end,
																[OnEvent("SelectionLost")] = function()
																	GarageController.SetPreviewPart(
																		nil
																	)
																end,
																[OnEvent("Activated")] = function()
																	if not card.IsEquipped then
																		GarageController.EquipPart(
																			card.Def.Slot,
																			card.Def.Id
																		)
																	end
																end,
																[Children] = {
																	innerScope:New("UICorner")({
																		CornerRadius = UDim.new(
																			0,
																			10
																		),
																	}),
																},
															}),
														},
													})
												end
											),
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

return GarageModal
