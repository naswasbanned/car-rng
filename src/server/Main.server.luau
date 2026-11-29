--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local InventoryService = require(Services.InventoryService)
local SpinService = require(Services.SpinService)

Remotes.InitServer()

DataService.Init()
InventoryService.Init()
SpinService.Init()

DataService.Start()
InventoryService.Start()
SpinService.Start()

print("[BuildACar] Server services started (M2)")
