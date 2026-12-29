local Simulation = require("../src/shared/Simulation")

local function expect(condition, message)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

local function near(actual, expected, epsilon, message)
	expect(
		math.abs(actual - expected) <= (epsilon or 1e-6),
		message or (tostring(actual) .. " ~= " .. tostring(expected))
	)
end

local function testLootIsDeterministicAndRangeChecked()
	local sim = Simulation.new({ playerPosition = { x = 0, z = 0 }, seed = 17 })
	local ammo = sim:addLoot({ id = "ammo", kind = "ammo", amount = 12, position = { x = 2, z = 0 } })
	local far = sim:addLoot({ id = "far", kind = "health", amount = 25, position = { x = 10, z = 0 } })
	expect(sim:pickup("far") == false, "far loot must not be picked up")
	expect(sim:pickup("ammo") == true, "near ammo should be picked up")
	expect(sim.player.reserveAmmo == 102, "ammo should enter reserve")
	expect(not ammo.available and far.available, "only collected loot should disappear")
end

local function testHealthAndLastPlayerStanding()
	local sim = Simulation.new({ config = { ShotDamage = 100, FireCooldown = 0.1 } })
	local rival = sim:addRival({ id = "r1", position = { x = 5, z = 0 } })
	local medkit = sim:addLoot({ id = "med", kind = "health", amount = 40 })
	sim.player.health = 60
	expect(sim:pickup(medkit.id), "medkit should heal")
	expect(sim.player.health == 100, "health pickup should cap at max health")
	local shot, hit = sim:shoot(nil, { x = 1, z = 0 })
	expect(shot and hit and not rival.alive, "shot should eliminate the rival")
	expect(sim.state == "won", "player should win once all rivals are eliminated")
	expect(sim.player.kills == 1 and sim:getAliveCount() == 1, "kill and alive count should update")
end

local function testReloadAndVehicle()
	local sim = Simulation.new({ config = { ReloadTime = 0.5, VehicleRadius = 4 } })
	sim:addRival({ id = "r1", position = { x = 100, z = 100 } })
	sim.player.ammo = 2
	sim.player.reserveAmmo = 11
	expect(sim:reload(), "reload should start with ammo in reserve")
	expect(not sim:shoot(nil, { x = 1, z = 0 }), "shooting during reload should fail")
	sim:step(0.5)
	expect(sim.player.ammo == 13 and sim.player.reserveAmmo == 0, "reload should transfer available reserve ammo")
	local vehicle = sim:addVehicle({ id = "car", position = { x = 0, z = 0 } })
	expect(sim:enterVehicle(vehicle.id), "nearby vehicle should be enterable")
	sim:movePlayer(1, 0, 1)
	near(vehicle.position.x, 18, 1e-6, "vehicle should move at configured speed")
	expect(sim:exitVehicle() and sim.player.position.x == vehicle.position.x, "exit should place player at vehicle")
end

local function testZoneShrinksAndEliminates()
	local sim = Simulation.new({
		playerPosition = { x = 20, z = 0 },
		config = { ZoneStartRadius = 10, ZoneEndRadius = 5, ZoneDelay = 1, ZoneDuration = 1, ZoneDamagePerSecond = 40 },
	})
	sim:addRival({ id = "r1", position = { x = 0, z = 0 } })
	sim:step(1)
	near(sim.zone.radius, 10, 1e-6, "zone should wait for the delay")
	sim:step(1)
	near(sim.zone.radius, 5, 1e-6, "zone should finish shrinking")
	expect(sim.player.health < 100, "outside player should take zone damage")
	sim:step(1)
	expect(sim.player.health <= 0 and sim.state == "lost", "zone damage should end the match")
end

local function testAiDeterminism()
	local function run()
		local sim = Simulation.new({ seed = 42 })
		sim:addRival({ id = "b", position = { x = 12, z = 0 } })
		sim:addRival({ id = "a", position = { x = -12, z = 0 } })
		for _ = 1, 8 do
			sim:step(0.2)
		end
		return sim.player.health,
			sim.rivals.a.position.x,
			sim.rivals.b.position.x,
			sim.rivals.a.fireTimer,
			sim.rivals.b.fireTimer
	end
	local a1, a2, a3, a4, a5 = run()
	local b1, b2, b3, b4, b5 = run()
	expect(
		a1 == b1 and a2 == b2 and a3 == b3 and a4 == b4 and a5 == b5,
		"same seed and inputs should produce identical AI state"
	)
end

testLootIsDeterministicAndRangeChecked()
testHealthAndLastPlayerStanding()
testReloadAndVehicle()
testZoneShrinksAndEliminates()
testAiDeterminism()
print("simulation tests passed")
