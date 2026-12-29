-- Deterministic, presentation-free battle royale simulation.

local Simulation = {}
Simulation.__index = Simulation

local DEFAULTS = {
	PlayerHealth = 100,
	PlayerAmmo = 30,
	MagazineSize = 30,
	ReloadTime = 1.5,
	FireCooldown = 0.12,
	ShotDamage = 25,
	ShotRange = 55,
	RivalHealth = 100,
	RivalDamage = 8,
	RivalFireInterval = 0.8,
	RivalMoveSpeed = 3,
	PlayerMoveSpeed = 10,
	ZoneStartRadius = 100,
	ZoneEndRadius = 8,
	ZoneDelay = 20,
	ZoneDuration = 180,
	ZoneDamagePerSecond = 4,
	LootRadius = 3,
	VehicleHealth = 200,
	VehicleSpeed = 18,
	VehicleDamage = 40,
	VehicleRadius = 3,
	MapRadius = 120,
}

local function copyConfig(overrides)
	local result = table.clone(DEFAULTS)
	for key, value in pairs(overrides or {}) do
		result[key] = value
	end
	return result
end

local function distanceSquared(a, b)
	local dx = a.x - b.x
	local dz = a.z - b.z
	return dx * dx + dz * dz
end

local function clamp(value, low, high)
	return math.max(low, math.min(high, value))
end

local function normalize(x, z)
	local length = math.sqrt(x * x + z * z)
	if length < 1e-9 then
		return 0, 0
	end
	return x / length, z / length
end

local function position(value)
	value = value or {}
	return { x = tonumber(value.x) or 0, z = tonumber(value.z) or 0 }
end

local function alive(entity)
	return entity.alive and entity.health > 0
end

local function makeRng(seed)
	-- Park-Miller generator avoids platform-specific math.random state.
	local state = math.floor(math.abs(tonumber(seed) or 1)) % 2147483647
	if state == 0 then
		state = 1
	end
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

local function sortedKeys(map)
	local keys = {}
	for key in pairs(map) do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end

function Simulation.new(options)
	options = options or {}
	local config = copyConfig(options.config)
	local player = {
		id = "player",
		name = options.playerName or "Player",
		position = position(options.playerPosition),
		health = config.PlayerHealth,
		maxHealth = config.PlayerHealth,
		ammo = config.PlayerAmmo,
		reserveAmmo = options.reserveAmmo or 90,
		magazineSize = config.MagazineSize,
		reloadRemaining = 0,
		fireCooldown = 0,
		alive = true,
		kills = 0,
		vehicleId = nil,
	}
	return setmetatable({
		config = config,
		time = 0,
		state = "active",
		player = player,
		rivals = {},
		loot = {},
		vehicles = {},
		events = {},
		zone = {
			center = position(options.zoneCenter),
			startRadius = config.ZoneStartRadius,
			radius = config.ZoneStartRadius,
			endRadius = config.ZoneEndRadius,
			shrinking = false,
		},
		_rng = makeRng(options.seed or 1),
		_nextId = 0,
	}, Simulation)
end

function Simulation:_id(prefix)
	self._nextId += 1
	return prefix .. tostring(self._nextId)
end

function Simulation:_event(kind, data)
	local event = data or {}
	event.type = kind
	event.time = self.time
	table.insert(self.events, event)
	return event
end

function Simulation:addRival(spec)
	spec = spec or {}
	local id = spec.id or self:_id("rival-")
	assert(self.rivals[id] == nil, "duplicate rival id")
	local rival = {
		id = id,
		name = spec.name or id,
		position = position(spec.position),
		health = spec.health or self.config.RivalHealth,
		maxHealth = spec.health or self.config.RivalHealth,
		alive = true,
		ammo = spec.ammo or self.config.PlayerAmmo,
		targetId = nil,
		fireTimer = spec.fireTimer or 0,
	}
	self.rivals[id] = rival
	return rival
end

function Simulation:addLoot(spec)
	spec = spec or {}
	local id = spec.id or self:_id("loot-")
	assert(self.loot[id] == nil, "duplicate loot id")
	local item = {
		id = id,
		kind = spec.kind or "ammo",
		amount = math.max(0, tonumber(spec.amount) or 30),
		position = position(spec.position),
		available = spec.available ~= false,
	}
	self.loot[id] = item
	return item
end

function Simulation:addVehicle(spec)
	spec = spec or {}
	local id = spec.id or self:_id("vehicle-")
	assert(self.vehicles[id] == nil, "duplicate vehicle id")
	local vehicle = {
		id = id,
		position = position(spec.position),
		health = spec.health or self.config.VehicleHealth,
		maxHealth = spec.health or self.config.VehicleHealth,
		speed = spec.speed or self.config.VehicleSpeed,
		driverId = nil,
		alive = true,
	}
	self.vehicles[id] = vehicle
	return vehicle
end

function Simulation:_checkOutcome()
	if self.state ~= "active" then
		return
	end
	if not alive(self.player) then
		self.state = "lost"
		self:_event("match-ended", { winnerId = nil, reason = "player-eliminated" })
		return
	end
	local count = 0
	local finalId = nil
	for _, id in ipairs(sortedKeys(self.rivals)) do
		local rival = self.rivals[id]
		if alive(rival) then
			count += 1
			finalId = id
		end
	end
	if count == 0 then
		self.state = "won"
		self:_event("match-ended", { winnerId = self.player.id, reason = "last-player-standing" })
	end
	return finalId
end

function Simulation:pickup(lootId)
	if self.state ~= "active" or not alive(self.player) then
		return false, "match-not-active"
	end
	local item = self.loot[lootId]
	if item == nil or not item.available then
		return false, "loot-unavailable"
	end
	if distanceSquared(item.position, self.player.position) > self.config.LootRadius ^ 2 then
		return false, "out-of-range"
	end
	if item.kind == "ammo" then
		self.player.reserveAmmo += item.amount
	elseif item.kind == "health" or item.kind == "medkit" then
		local recovered = math.min(item.amount, self.player.maxHealth - self.player.health)
		self.player.health += recovered
		if recovered <= 0 then
			return false, "health-full"
		end
	elseif item.kind == "weapon" then
		self.player.ammo = math.min(item.amount, self.player.magazineSize)
		self.player.reserveAmmo += math.max(0, item.reserveAmmo or 0)
	else
		return false, "unsupported-loot"
	end
	item.available = false
	self:_event(
		"loot-picked-up",
		{ playerId = self.player.id, lootId = item.id, kind = item.kind, amount = item.amount }
	)
	return true
end

function Simulation:reload()
	local player = self.player
	if self.state ~= "active" or not alive(player) then
		return false, "match-not-active"
	end
	if player.reloadRemaining > 0 then
		return false, "already-reloading"
	end
	local needed = player.magazineSize - player.ammo
	if needed <= 0 then
		return false, "magazine-full"
	end
	if player.reserveAmmo <= 0 then
		return false, "out-of-ammo"
	end
	player.reloadRemaining = self.config.ReloadTime
	self:_event("reload-started", { playerId = player.id })
	return true
end

function Simulation:_finishReload()
	local player = self.player
	local needed = player.magazineSize - player.ammo
	local loaded = math.min(needed, player.reserveAmmo)
	player.ammo += loaded
	player.reserveAmmo -= loaded
	player.reloadRemaining = 0
	self:_event("reload-finished", { playerId = player.id, amount = loaded })
end

function Simulation:_damage(target, amount, attackerId, cause)
	if not alive(target) then
		return false
	end
	target.health = math.max(0, target.health - math.max(0, amount))
	self:_event("damage", {
		targetId = target.id,
		attackerId = attackerId,
		amount = math.min(amount, target.health + amount),
		health = target.health,
		cause = cause,
	})
	if target.health <= 0 then
		target.alive = false
		if target.vehicleId then
			local vehicle = self.vehicles[target.vehicleId]
			if vehicle then
				vehicle.driverId = nil
			end
			target.vehicleId = nil
		end
		if attackerId == self.player.id then
			self.player.kills += 1
		end
		self:_event("eliminated", { targetId = target.id, attackerId = attackerId, cause = cause })
		self:_checkOutcome()
	end
	return true
end

function Simulation:shoot(origin, direction, options)
	options = options or {}
	if self.state ~= "active" or not alive(self.player) then
		return false, "match-not-active"
	end
	local player = self.player
	if player.reloadRemaining > 0 then
		return false, "reloading"
	end
	if player.fireCooldown > 0 then
		return false, "cooldown"
	end
	if player.ammo <= 0 then
		return false, "out-of-ammo"
	end
	local ox, oz = normalize(tonumber(direction and direction.x) or 0, tonumber(direction and direction.z) or 0)
	if ox == 0 and oz == 0 then
		return false, "invalid-direction"
	end
	origin = position(origin or player.position)
	player.ammo -= 1
	player.fireCooldown = self.config.FireCooldown
	local range = options.range or self.config.ShotRange
	local bestId, bestTarget, bestT = nil, nil, range + 1
	for _, id in ipairs(sortedKeys(self.rivals)) do
		local rival = self.rivals[id]
		if alive(rival) then
			local dx, dz = rival.position.x - origin.x, rival.position.z - origin.z
			local t = dx * ox + dz * oz
			local perpendicular = math.abs(dx * oz - dz * ox)
			if t >= 0 and t <= range and perpendicular <= (options.hitRadius or 1.25) and t < bestT then
				bestId, bestTarget, bestT = id, rival, t
			end
		end
	end
	local hit = bestTarget ~= nil
	if bestTarget then
		self:_damage(bestTarget, options.damage or self.config.ShotDamage, player.id, "weapon")
	end
	self:_event("shot-fired", { shooterId = player.id, hitId = bestId, hit = hit, ammo = player.ammo })
	return true, hit, bestId
end

function Simulation:enterVehicle(vehicleId)
	local vehicle = self.vehicles[vehicleId]
	if self.state ~= "active" or not alive(self.player) then
		return false, "match-not-active"
	end
	if vehicle == nil or not vehicle.alive then
		return false, "vehicle-unavailable"
	end
	if self.player.vehicleId then
		return false, "already-in-vehicle"
	end
	if vehicle.driverId then
		return false, "vehicle-occupied"
	end
	if distanceSquared(vehicle.position, self.player.position) > self.config.VehicleRadius ^ 2 then
		return false, "out-of-range"
	end
	vehicle.driverId = self.player.id
	self.player.vehicleId = vehicle.id
	self:_event("vehicle-entered", { playerId = self.player.id, vehicleId = vehicle.id })
	return true
end

function Simulation:exitVehicle()
	local vehicleId = self.player.vehicleId
	if not vehicleId then
		return false, "not-in-vehicle"
	end
	local vehicle = self.vehicles[vehicleId]
	if vehicle then
		vehicle.driverId = nil
		self.player.position = position(vehicle.position)
	end
	self.player.vehicleId = nil
	self:_event("vehicle-exited", { playerId = self.player.id, vehicleId = vehicleId })
	return true
end

function Simulation:movePlayer(dx, dz, deltaTime)
	if self.state ~= "active" or not alive(self.player) then
		return false
	end
	deltaTime = math.max(0, tonumber(deltaTime) or 0)
	local x, z = normalize(tonumber(dx) or 0, tonumber(dz) or 0)
	local vehicle = self.player.vehicleId and self.vehicles[self.player.vehicleId]
	local speed = vehicle and vehicle.speed or self.config.PlayerMoveSpeed
	local target = vehicle and vehicle.position or self.player.position
	target.x = clamp(target.x + x * speed * deltaTime, -self.config.MapRadius, self.config.MapRadius)
	target.z = clamp(target.z + z * speed * deltaTime, -self.config.MapRadius, self.config.MapRadius)
	return true
end

function Simulation:_updateZone()
	local elapsed = self.time - self.config.ZoneDelay
	if elapsed <= 0 then
		self.zone.radius = self.zone.startRadius
		return
	end
	local alpha = clamp(elapsed / self.config.ZoneDuration, 0, 1)
	self.zone.shrinking = alpha < 1
	self.zone.radius = self.zone.startRadius + (self.zone.endRadius - self.zone.startRadius) * alpha
end

function Simulation:_applyZoneDamage(entity, deltaTime)
	if alive(entity) and distanceSquared(entity.position, self.zone.center) > self.zone.radius ^ 2 then
		self:_damage(entity, self.config.ZoneDamagePerSecond * deltaTime, "zone", "zone")
	end
end

function Simulation:_closestTarget(rival)
	if alive(self.player) then
		return self.player, self.player.id
	end
	local best, bestId, bestDistance = nil, nil, math.huge
	for _, id in ipairs(sortedKeys(self.rivals)) do
		local other = self.rivals[id]
		if other ~= rival and alive(other) then
			local d = distanceSquared(rival.position, other.position)
			if d < bestDistance then
				best, bestId, bestDistance = other, id, d
			end
		end
	end
	return best, bestId
end

function Simulation:_updateRivals(deltaTime)
	local ids = sortedKeys(self.rivals)
	for _, id in ipairs(ids) do
		local rival = self.rivals[id]
		if alive(rival) then
			local target, targetId = self:_closestTarget(rival)
			if target then
				rival.targetId = targetId
				local dx, dz = target.position.x - rival.position.x, target.position.z - rival.position.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 14 then
					local nx, nz = normalize(dx, dz)
					rival.position.x += nx * self.config.RivalMoveSpeed * deltaTime
					rival.position.z += nz * self.config.RivalMoveSpeed * deltaTime
				elseif target == self.player then
					rival.fireTimer -= deltaTime
					if rival.fireTimer <= 0 then
						rival.fireTimer = self.config.RivalFireInterval + self._rng() * 0.2
						self:_damage(target, self.config.RivalDamage, rival.id, "rival-weapon")
						self:_event(
							"shot-fired",
							{ shooterId = rival.id, hitId = target.id, hit = true, ammo = rival.ammo }
						)
						rival.ammo = math.max(0, rival.ammo - 1)
					end
				else
					self:_damage(target, self.config.RivalDamage, rival.id, "rival-weapon")
				end
			end
		end
	end
end

function Simulation:step(deltaTime)
	if self.state ~= "active" then
		return self.state
	end
	deltaTime = tonumber(deltaTime) or 0
	if deltaTime < 0 then
		error("deltaTime must be non-negative", 2)
	end
	local remaining = deltaTime
	while remaining > 0 and self.state == "active" do
		local dt = math.min(remaining, 0.05)
		remaining -= dt
		self.time += dt
		local player = self.player
		player.fireCooldown = math.max(0, player.fireCooldown - dt)
		if player.reloadRemaining > 0 then
			player.reloadRemaining -= dt
			if player.reloadRemaining <= 1e-9 then
				self:_finishReload()
			end
		end
		self:_updateZone()
		self:_updateRivals(dt)
		if self.state == "active" then
			local zonePosition = player.position
			if player.vehicleId then
				local vehicle = self.vehicles[player.vehicleId]
				if vehicle then
					zonePosition = vehicle.position
				end
			end
			if alive(player) and distanceSquared(zonePosition, self.zone.center) > self.zone.radius ^ 2 then
				self:_damage(player, self.config.ZoneDamagePerSecond * dt, "zone", "zone")
			end
			for _, id in ipairs(sortedKeys(self.rivals)) do
				self:_applyZoneDamage(self.rivals[id], dt)
			end
			self:_checkOutcome()
		end
	end
	return self.state
end

function Simulation:getAliveCount()
	local count = alive(self.player) and 1 or 0
	for _, rival in pairs(self.rivals) do
		if alive(rival) then
			count += 1
		end
	end
	return count
end

return Simulation
