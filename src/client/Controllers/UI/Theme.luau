--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)

local rarityOrderRank: { [Types.Rarity]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Special = 5,
	Legendary = 6,
	Mythic = 7,
	Divine = 8,
}

local toastColors: { [Types.ToastKind]: Color3 } = {
	Info = Color3.fromRGB(56, 189, 248),
	Success = Color3.fromRGB(34, 197, 94),
	Warning = Color3.fromRGB(245, 158, 11),
	Error = Color3.fromRGB(239, 68, 68),
}

local Theme = {
	BgDark = Color3.fromRGB(15, 23, 42),
	BgPanel = Color3.fromRGB(24, 34, 54),
	BgCard = Color3.fromRGB(34, 47, 74),
	BgCardHover = Color3.fromRGB(45, 62, 95),
	BorderSubtle = Color3.fromRGB(71, 85, 105),
	TextPrimary = Color3.fromRGB(248, 250, 252),
	TextSecondary = Color3.fromRGB(148, 163, 184),
	AccentGreen = Color3.fromRGB(34, 197, 94),
	AccentBlue = Color3.fromRGB(59, 130, 246),
	AccentGold = Color3.fromRGB(250, 204, 21),
	AccentRed = Color3.fromRGB(239, 68, 68),
	AccentCyan = Color3.fromRGB(6, 182, 212),
	FontTitle = Enum.Font.FredokaOne,
	FontBody = Enum.Font.GothamBold,
	FontMedium = Enum.Font.GothamMedium,
}

function Theme.GetRarityRank(rarity: Types.Rarity): number
	return rarityOrderRank[rarity] or 0
end

function Theme.GetToastColor(kind: Types.ToastKind): Color3
	return toastColors[kind] or Theme.AccentCyan
end

function Theme.FormatNumber(n: number): string
	local rounded = math.floor(n + 0.5)
	local str = tostring(rounded)
	local formatted = str
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return formatted
end

return table.freeze(Theme)
