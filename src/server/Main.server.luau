--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)

local Services = script.Parent.Services
local BeltService = require(Services.BeltService)
local DataService = require(Services.DataService)
local HubService = require(Services.HubService)
local InventoryService = require(Services.InventoryService)
local SpinService = require(Services.SpinService)

Remotes.InitServer()

DataService.Init()
InventoryService.Init()
SpinService.Init()
HubService.Init()
BeltService.Init()

-- Start HubService and BeltService before DataService so ProfileLoaded listeners are ready.
HubService.Start()
BeltService.Start()
DataService.Start()
InventoryService.Start()
SpinService.Start()

print("[BuildACar] Server services started (M4 — Shared Special Belt)")
