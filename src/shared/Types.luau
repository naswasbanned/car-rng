--!strict

export type Slot = "Body" | "Engine" | "Wheels" | "Suspension" | "Booster"

export type NormalRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
export type SpecialRarity = "Special" | "Mythic" | "Divine"
export type Rarity = NormalRarity | SpecialRarity
export type PartSource = "Spin" | "Belt"
export type PlayerRunMode = "Hub" | "DistanceTest" | "VersusRace"

export type CarStats = {
	TopSpeed: number,
	Acceleration: number,
	Handling: number,
	Fuel: number,
}

export type BoosterStats = {
	BoostStrength: number,
	BoostDuration: number,
	BoostCooldown: number,
}

export type ComputedCarStats = {
	TopSpeed: number,
	Acceleration: number,
	Handling: number,
	Fuel: number,
	BoostStrength: number,
	BoostDuration: number,
	BoostCooldown: number,
}

export type PartVisualRecipe = {
	ShapeStyle: string,
	AccentNeon: boolean,
	Material: Enum.Material,
}

export type PartDefinition = {
	Id: string,
	DisplayName: string,
	Slot: Slot,
	Rarity: Rarity,
	Source: PartSource,
	BaseStats: CarStats,
	BoosterStats: BoosterStats?,
	Visual: PartVisualRecipe,
}

export type OwnedPartRecord = {
	Id: string,
	Level: number,
	Copies: number,
}

export type EquippedLoadout = {
	Body: string,
	Engine: string,
	Wheels: string,
	Suspension: string,
	Booster: string,
}

export type PlayerProfileData = {
	SchemaVersion: number,
	Coins: number,
	LuckPoints: number,
	BestDistance: number,
	OwnedParts: { [string]: OwnedPartRecord },
	Equipped: EquippedLoadout,
}

export type LevelUpResult = {
	Record: OwnedPartRecord,
	IsNew: boolean,
	PreviousLevel: number,
	NewLevel: number,
	LeveledUp: boolean,
	CopiesNeeded: number,
	IsMaxLevel: boolean,
}

export type SpinRollResult = {
	Slot: Slot,
	Rarity: NormalRarity,
	PartId: string,
}

export type BeltItemRecord = {
	ItemId: string,
	PartId: string,
	Rarity: SpecialRarity,
	Price: number,
	SpawnTime: number,
	Duration: number,
}

export type ErrorCode =
	"INSUFFICIENT_COINS"
	| "ITEM_UNAVAILABLE"
	| "PART_NOT_OWNED"
	| "WRONG_SLOT"
	| "RATE_LIMITED"
	| "IN_ACTIVE_RUN"
	| "NOT_IN_RUN"
	| "TOO_FAR"
	| "QUEUE_FULL"
	| "INVALID_PAYLOAD"

export type ProfileDeltaPayload = {
	Coins: number?,
	LuckPoints: number?,
	BestDistance: number?,
	UpdatedPart: OwnedPartRecord?,
	Equipped: EquippedLoadout?,
}

export type SpinResultPayload = {
	Ok: boolean,
	Reason: ErrorCode?,
	PartId: string?,
	Slot: Slot?,
	Rarity: NormalRarity?,
	IsNew: boolean?,
	PreviousLevel: number?,
	NewLevel: number?,
	Copies: number?,
	CopiesNeeded: number?,
	IsMaxLevel: boolean?,
}

export type EquipResultPayload = {
	Ok: boolean,
	Reason: ErrorCode?,
	Slot: Slot?,
	PartId: string?,
	Equipped: EquippedLoadout?,
}

export type ToastKind = "Info" | "Success" | "Warning" | "Error"

export type ToastPayload = {
	Kind: ToastKind,
	Message: string,
}

export type BeltSnapshotPayload = {
	Items: { BeltItemRecord },
}

export type BeltRemoveReason = "Purchased" | "Expired"

export type BeltItemRemovedPayload = {
	ItemId: string,
	Reason: BeltRemoveReason,
	BuyerUserId: number?,
}

export type PurchaseResultPayload = {
	Ok: boolean,
	Reason: ErrorCode?,
	ItemId: string,
	PartId: string?,
	Price: number?,
	IsNew: boolean?,
	PreviousLevel: number?,
	NewLevel: number?,
	Copies: number?,
	CopiesNeeded: number?,
	IsMaxLevel: boolean?,
}

export type DistanceTestPhase = "Running" | "Ended" | "Aborted"

export type DistanceTestStatePayload = {
	Phase: DistanceTestPhase,
	CarModelName: string?,
	TrackStartZ: number?,
	TrackCenterX: number?,
	TrackLength: number?,
	StartTime: number?,
	MaxFuelSeconds: number?,
	Stats: ComputedCarStats?,
	SuspensionStat: number?,
	FinalDistance: number?,
	OldBest: number?,
	NewBest: number?,
	LuckGained: number?,
	Reason: string?,
}

local Types = {}

return table.freeze(Types)
