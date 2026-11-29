--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)

local Services = script.Parent.Services
local DataService = require(Services.DataService)
local HubService = require(Services.HubService)
local InventoryService = require(Services.InventoryService)
local SpinService = require(Services.SpinService)

Remotes.InitServer()

HubService.Init()
DataService.Init()
InventoryService.Init()
SpinService.Init()

HubService.Start()
DataService.Start()
InventoryService.Start()
SpinService.Start()

print("[BuildACar] Server services started (M3)")
