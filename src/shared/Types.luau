--!strict

export type Slot = "Body" | "Engine" | "Wheels" | "Suspension" | "Booster"

export type NormalRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
export type SpecialRarity = "Special" | "Mythic" | "Divine"
export type Rarity = NormalRarity | SpecialRarity
export type PartSource = "Spin" | "Belt"

export type CarStats = {
	TopSpeed: number,
	Acceleration: number,
	Handling: number,
	Fuel: number,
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

local Types = {}

return table.freeze(Types)
