--!strict

local Controllers = script.Parent.Controllers
local GarageController = require(Controllers.GarageController)
local HudController = require(Controllers.HudController)
local InputController = require(Controllers.InputController)
local SpinController = require(Controllers.SpinController)
local StateController = require(Controllers.StateController)

StateController.Init()
InputController.Init()
SpinController.Init()
GarageController.Init()
HudController.Init()

StateController.Start()
InputController.Start()
SpinController.Start()
GarageController.Start()
HudController.Start()

print("[BuildACar] Client controllers started (M3)")
