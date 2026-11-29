--!strict

local Controllers = script.Parent.Controllers
local BeltController = require(Controllers.BeltController)
local DrivingController = require(Controllers.DrivingController)
local GarageController = require(Controllers.GarageController)
local HudController = require(Controllers.HudController)
local InputController = require(Controllers.InputController)
local SpinController = require(Controllers.SpinController)
local StateController = require(Controllers.StateController)

StateController.Init()
InputController.Init()
SpinController.Init()
GarageController.Init()
BeltController.Init()
DrivingController.Init()
HudController.Init()

StateController.Start()
InputController.Start()
SpinController.Start()
GarageController.Start()
BeltController.Start()
DrivingController.Start()
HudController.Start()

print("[BuildACar] Client controllers started (M5 — Driving & Distance Test)")
