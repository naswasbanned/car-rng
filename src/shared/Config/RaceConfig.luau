--!strict

local coinRewards: { number } = { 300, 200, 120, 80 }
local luckRewards: { number } = { 20, 14, 8, 4 }

table.freeze(coinRewards)
table.freeze(luckRewards)

local RaceConfig = {
	MinPlayers = 2,
	MaxPlayers = 4,
	CountdownSeconds = 15,
	GridLockSeconds = 3,
	TrackLengthStuds = 3600,
	FinishGraceSeconds = 30,
	MaxRaceHardTimeoutSeconds = 180,
	CoinRewards = coinRewards,
	LuckRewards = luckRewards,
}

return table.freeze(RaceConfig)
