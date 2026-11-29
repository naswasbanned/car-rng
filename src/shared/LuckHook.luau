--!strict

-- Non-monetized extension hook for a future Luck multiplier.
-- Returns 1.0 unconditionally in the vertical slice.
local LuckHook = {}

function LuckHook.GetMultiplier(_player: Player?): number
	return 1.0
end

return table.freeze(LuckHook)
