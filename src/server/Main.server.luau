--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)

local Services = script.Parent.Services
local AntiExploitService = require(Services.AntiExploitService)
local BeltService = require(Services.BeltService)
local DataService = require(Services.DataService)
local DistanceTestService = require(Services.DistanceTestService)
local HubService = require(Services.HubService)
local InventoryService = require(Services.InventoryService)
local SpinService = require(Services.SpinService)
local TrackService = require(Services.TrackService)
local VehicleService = require(Services.VehicleService)

Remotes.InitServer()

DataService.Init()
InventoryService.Init()
SpinService.Init()
HubService.Init()
TrackService.Init()
VehicleService.Init()
AntiExploitService.Init()
BeltService.Init()
DistanceTestService.Init()

-- Start HubService and BeltService before DataService so ProfileLoaded listeners are ready.
HubService.Start()
TrackService.Start()
VehicleService.Start()
AntiExploitService.Start()
BeltService.Start()
DistanceTestService.Start()
DataService.Start()
InventoryService.Start()
SpinService.Start()

print("[BuildACar] Server services started (M5 — Driving & Distance Test)")
