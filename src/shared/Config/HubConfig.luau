--!strict

local Types = require(script.Parent.Parent.Types)

local starterEquipped: Types.EquippedLoadout = {
	Body = "body_common",
	Engine = "engine_common",
	Wheels = "wheels_common",
	Suspension = "suspension_common",
	Booster = "booster_common",
}

table.freeze(starterEquipped)

local HubConfig = {
	HubOrigin = Vector3.new(0, 0, 0),
	DistanceTrackOrigin = Vector3.new(600, 0, 0),
	RaceTrackOrigin = Vector3.new(-600, 0, 0),
	StarterCoins = 0,
	StarterLuckPoints = 0,
	StarterEquipped = starterEquipped,
}

return table.freeze(HubConfig)
