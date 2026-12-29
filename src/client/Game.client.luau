-- Client composition root: simulation state feeds the world, entity, HUD,
-- input, and audio presentation modules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local clientFolder = script.Parent
local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Config = require(sharedFolder:WaitForChild("Config"))
local LevelData = require(sharedFolder:WaitForChild("LevelData"))
local Simulation = require(sharedFolder:WaitForChild("Simulation"))
local WorldView = require(clientFolder:WaitForChild("WorldView"))
local entityViewModule = clientFolder:WaitForChild("EntityView")
local entityViewOk, EntityView = pcall(require, entityViewModule)
if not entityViewOk then
	warn("EntityView failed to load: " .. tostring(EntityView))
	EntityView = nil
end
local HudView = require(clientFolder:WaitForChild("HudView"))
local Input = require(clientFolder:WaitForChild("Input"))
local Audio = require(clientFolder:WaitForChild("Audio"))

local simulation = Simulation.new({
	seed = player.UserId,
	playerName = player.DisplayName,
	config = Config.Simulation,
})

local mapData = LevelData.Maps and (LevelData.Maps.Erangel or LevelData.Maps[1]) or LevelData
local mapRadius = simulation.config.MapRadius
local points = mapData.PointsOfInterest or mapData.Landmarks or {}
local rng = Random.new(player.UserId % 2147483647)
local viewMapData = {
	Name = mapData.Name or "Erangel",
	Bounds = { mapRadius * 2, mapRadius * 2 },
	Landmarks = {},
}

for index, point in ipairs(points) do
	local source = point.Position or point.position or {}
	local x = tonumber(source.X or source.x or source[1]) or 0.5
	local z = tonumber(source.Z or source.z or source[2]) or 0.5
	viewMapData.Landmarks[index] = {
		Name = point.Name or point.Id or ("Location " .. index),
		Position = { (x - 0.5) * mapRadius * 1.7, 0, (z - 0.5) * mapRadius * 1.7 },
		Size = { 28, 10, 28 },
		Type = "building",
	}
end

for index = 1, 23 do
	local point = points[((index - 1) % math.max(#points, 1)) + 1]
	local source = point and (point.Position or point.position) or nil
	local x = source and tonumber(source.X or source.x or source[1]) or rng:NextNumber(0.15, 0.85)
	local z = source and tonumber(source.Z or source.z or source[2]) or rng:NextNumber(0.15, 0.85)
	simulation:addRival({
		name = "Rival " .. tostring(index),
		position = {
			x = (x - 0.5) * mapRadius * 1.7 + rng:NextNumber(-10, 10),
			z = (z - 0.5) * mapRadius * 1.7 + rng:NextNumber(-10, 10),
		},
	})
end

for index = 1, 26 do
	simulation:addLoot({
		kind = index % 5 == 0 and "health" or "ammo",
		amount = index % 5 == 0 and 35 or 24,
		position = {
			x = rng:NextNumber(-mapRadius * 0.8, mapRadius * 0.8),
			z = rng:NextNumber(-mapRadius * 0.8, mapRadius * 0.8),
		},
	})
end

for _ = 1, 8 do
	simulation:addVehicle({
		position = {
			x = rng:NextNumber(-mapRadius * 0.85, mapRadius * 0.85),
			z = rng:NextNumber(-mapRadius * 0.85, mapRadius * 0.85),
		},
	})
end

local world = WorldView.new(viewMapData)
local entities = EntityView and EntityView.new(world.Folder) or {
	Update = function() end,
	Destroy = function() end,
}
local playerGui = player:WaitForChild("PlayerGui")
local moveInput = Vector2.zero
local aimDirection = Vector2.new(1, 0)
local fireHeld = false
local audio = Audio.new(Config.Audio)
audio:PlayMusic()
local processedEventCount = 0

local function setPaused(paused)
	simulation.paused = paused == true
end

local hud = HudView.new(playerGui, setPaused)
local input = Input.new({
	onMove = function(value)
		moveInput = value
	end,
	onAim = function(value)
		if value.Magnitude <= 1.01 then
			aimDirection = value
			return
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local ray = camera:ViewportPointToRay(value.X, value.Y)
		if math.abs(ray.Direction.Y) < 1e-5 then
			return
		end
		local t = (2.5 - ray.Origin.Y) / ray.Direction.Y
		if t <= 0 then
			return
		end
		local target = ray.Origin + ray.Direction * t
		local dx = target.X - simulation.player.position.x
		local dz = target.Z - simulation.player.position.z
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0 then
			aimDirection = Vector2.new(dx / length, dz / length)
		end
	end,
	onFire = function(held)
		fireHeld = held
	end,
	onReload = function()
		simulation:reload()
	end,
	onJump = function() end,
	onPause = function()
		hud:TogglePause()
	end,
})

local function makeState()
	local outcome
	if simulation.state == "won" then
		outcome = { won = true, placement = 1 }
	elseif simulation.state == "lost" then
		outcome = { won = false, placement = simulation:getAliveCount() + 1 }
	end
	return {
		player = simulation.player,
		players = { simulation.player },
		rivals = simulation.rivals,
		loot = simulation.loot,
		vehicles = simulation.vehicles,
		zone = {
			center = simulation.zone.center,
			radius = simulation.zone.radius,
			status = simulation.zone.shrinking and "shrinking" or "safe",
			timeRemaining = math.max(0, simulation.config.ZoneDelay - simulation.time),
		},
		aliveCount = simulation:getAliveCount(),
		weapon = { name = "Assault Rifle", ammo = simulation.player.ammo, reserveAmmo = simulation.player.reserveAmmo },
		result = outcome,
		paused = simulation.paused == true,
	}
end

local function updatePresentation(state, dt)
	local position = state.player and state.player.position
	world:update(dt, position)
	world:setZone(state.zone.center, state.zone.radius)
	entities:Update(state, dt)
	hud:Update(state)
	for index = processedEventCount + 1, #simulation.events do
		local event = simulation.events[index]
		local cueName = ({
			["shot-fired"] = "gunshot",
			["damage"] = "impact",
			["loot-picked-up"] = "pickup",
			["eliminated"] = "elimination",
		})[event.type]
		if cueName then
			audio:PlayCue(cueName)
		end
	end
	processedEventCount = #simulation.events
end

local heartbeatConnection = RunService.Heartbeat:Connect(function(deltaTime)
	local dt = math.min(deltaTime, (Config.Physics and Config.Physics.MaxDelta) or 0.05)
	if not simulation.paused then
		simulation:movePlayer(moveInput.X, moveInput.Y, dt)
		for id, item in pairs(simulation.loot) do
			if item.available then
				simulation:pickup(id)
			end
		end
		if fireHeld then
			simulation:shoot(simulation.player.position, { x = aimDirection.X, z = aimDirection.Y })
		end
		simulation:step(dt)
	end
	updatePresentation(makeState(), dt)
end)

local function shutdown()
	heartbeatConnection:Disconnect()
	input:Destroy()
	hud:Destroy()
	entities:Destroy()
	world:destroy()
	audio:Destroy()
end

script.Destroying:Once(shutdown)
updatePresentation(makeState(), 0)
