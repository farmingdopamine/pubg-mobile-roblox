-- Pure movement and collision helpers. Positions and velocities are tables with
-- numeric X, Y, and Z fields so the module can run in Roblox and under Lune.
local Physics = {}

local DEFAULTS = {
	Gravity = 32,
	JumpVelocity = 14,
	MoveSpeed = 10,
	PlayerRadius = 0.75,
	MaxDelta = 0.05,
}

local function settings(config)
	return config or DEFAULTS
end

local function copy3(value)
	return { X = value.X or 0, Y = value.Y or 0, Z = value.Z or 0 }
end

function Physics.clampDelta(deltaTime, maxDelta)
	local limit = maxDelta or DEFAULTS.MaxDelta
	return math.max(0, math.min(deltaTime, limit))
end

function Physics.normalize2D(x, z)
	local length = math.sqrt(x * x + z * z)
	if length == 0 then
		return 0, 0
	end
	return x / length, z / length
end

function Physics.clampMagnitude2D(x, z, maxMagnitude)
	local lengthSquared = x * x + z * z
	local maxSquared = maxMagnitude * maxMagnitude
	if lengthSquared <= maxSquared or lengthSquared == 0 then
		return x, z
	end
	local scale = maxMagnitude / math.sqrt(lengthSquared)
	return x * scale, z * scale
end

-- Advances a player with normalized horizontal input and a grounded jump.
-- Returns newPosition, newVelocity, grounded. Ground is the plane at groundY.
function Physics.stepCharacter(position, velocity, input, deltaTime, jumpPressed, grounded, groundY, config)
	local tuning = settings(config)
	local dt = Physics.clampDelta(deltaTime, tuning.MaxDelta)
	local moveX, moveZ = Physics.normalize2D(input.X or 0, input.Z or 0)
	local nextVelocity = copy3(velocity)
	nextVelocity.X = moveX * tuning.MoveSpeed
	nextVelocity.Z = moveZ * tuning.MoveSpeed

	local floorY = groundY or 0
	local onGround = grounded and position.Y <= floorY
	if onGround then
		nextVelocity.Y = 0
		if jumpPressed then
			nextVelocity.Y = tuning.JumpVelocity
			onGround = false
		end
	else
		nextVelocity.Y = (velocity.Y or 0) - tuning.Gravity * dt
	end

	local nextPosition = {
		X = (position.X or 0) + nextVelocity.X * dt,
		Y = (position.Y or 0) + nextVelocity.Y * dt,
		Z = (position.Z or 0) + nextVelocity.Z * dt,
	}
	if nextPosition.Y <= floorY then
		nextPosition.Y = floorY
		nextVelocity.Y = 0
		onGround = true
	end

	return nextPosition, nextVelocity, onGround
end

-- Separates two overlapping circles evenly in the X/Z plane. Returns both
-- positions and the penetration depth; inputs are never mutated.
function Physics.resolveCircleCollision(positionA, radiusA, positionB, radiusB)
	local dx = (positionA.X or 0) - (positionB.X or 0)
	local dz = (positionA.Z or 0) - (positionB.Z or 0)
	local minDistance = radiusA + radiusB
	local distanceSquared = dx * dx + dz * dz
	if distanceSquared >= minDistance * minDistance then
		return copy3(positionA), copy3(positionB), 0
	end

	local distance
	if distanceSquared == 0 then
		dx, dz = 1, 0
		distance = 1
	else
		distance = math.sqrt(distanceSquared)
	end
	local overlap = minDistance - distance
	local offsetX = dx / distance * overlap * 0.5
	local offsetZ = dz / distance * overlap * 0.5
	local resolvedA = copy3(positionA)
	local resolvedB = copy3(positionB)
	resolvedA.X += offsetX
	resolvedA.Z += offsetZ
	resolvedB.X -= offsetX
	resolvedB.Z -= offsetZ
	return resolvedA, resolvedB, overlap
end

-- Pushes a circle out of an axis-aligned rectangle. The rectangle is defined
-- by inclusive min/max X and Z bounds. Returns a copied position and whether
-- a collision was resolved.
function Physics.resolveCircleAabb(position, radius, minX, minZ, maxX, maxZ)
	local x = position.X or 0
	local z = position.Z or 0
	local closestX = math.max(minX, math.min(x, maxX))
	local closestZ = math.max(minZ, math.min(z, maxZ))
	local dx = x - closestX
	local dz = z - closestZ
	local distanceSquared = dx * dx + dz * dz
	local result = copy3(position)
	if distanceSquared >= radius * radius then
		return result, false
	end

	if distanceSquared > 0 then
		local distance = math.sqrt(distanceSquared)
		local scale = radius / distance
		result.X = closestX + dx * scale
		result.Z = closestZ + dz * scale
		return result, true
	end

	-- The circle center is inside the rectangle; eject through its nearest face.
	local distances = {
		{ x - minX, minX - radius, z },
		{ maxX - x, maxX + radius, z },
		{ z - minZ, x, minZ - radius },
		{ maxZ - z, x, maxZ + radius },
	}
	local nearest = distances[1]
	for index = 2, #distances do
		if distances[index][1] < nearest[1] then
			nearest = distances[index]
		end
	end
	result.X = nearest[2]
	result.Z = nearest[3]
	return result, true
end

function Physics.clampToBounds(position, minX, minZ, maxX, maxZ, radius)
	local inset = radius or 0
	local result = copy3(position)
	result.X = math.max(minX + inset, math.min(result.X, maxX - inset))
	result.Z = math.max(minZ + inset, math.min(result.Z, maxZ - inset))
	return result
end

return Physics
