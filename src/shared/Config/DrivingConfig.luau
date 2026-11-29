--!strict

local DrivingConfig = {
	BaseTopSpeedStudsPerSec = 45,
	TopSpeedStatScale = 0.78,
	HardMaxSpeedStudsPerSec = 260,
	BoostMaxSpeedBonusCap = 75,
	BaseAcceleration = 28,
	AccelerationStatScale = 1.15,
	BaseTurnRateDegPerSec = 42,
	HandlingTurnScale = 0.65,
	MaxTurnRateDegPerSec = 125,
	BaseFuelSeconds = 16,
	FuelSecondsPerStat = 0.28,
	CoastingDrag = 0.92,
	StopSpeedThreshold = 1.5,
	StopConfirmSeconds = 0.5,
	RideHeightStuds = 2.6,
	SuspensionStiffness = 140,
	SuspensionDamping = 22,
	MaxPitchRollDeg = 14,
}

return table.freeze(DrivingConfig)
