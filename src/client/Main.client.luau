--!strict

local Controllers = script.Parent.Controllers
local BeltController = require(Controllers.BeltController)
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
HudController.Init()

StateController.Start()
InputController.Start()
SpinController.Start()
GarageController.Start()
BeltController.Start()
HudController.Start()

print("[BuildACar] Client controllers started (M4 — Shared Special Belt)")
