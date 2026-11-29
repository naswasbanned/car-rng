--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)

local _check: Types.Slot = "Body"
print("Build a Car client initialized (M0)", _check)
