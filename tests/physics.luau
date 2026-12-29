local Physics = require("../src/shared/Physics")

local function check(condition, ...)
	assert(condition, ...)
end

local function near(actual, expected, epsilon)
	check(math.abs(actual - expected) <= (epsilon or 1e-6), `expected {expected}, got {actual}`)
end

local function test(name, callback)
	callback()
	print(`PASS {name}`)
end

test("delta is clamped and negative time becomes zero", function()
	check(Physics.clampDelta(0.2, 0.05) == 0.05)
	check(Physics.clampDelta(-1, 0.05) == 0)
end)

test("diagonal input is normalized", function()
	local x, z = Physics.normalize2D(3, 4)
	near(x, 0.6)
	near(z, 0.8)
	local zeroX, zeroZ = Physics.normalize2D(0, 0)
	check(zeroX == 0 and zeroZ == 0)
end)

test("character moves, jumps, and lands on the ground plane", function()
	local tuning = { MoveSpeed = 10, Gravity = 32, JumpVelocity = 14, MaxDelta = 0.05 }
	local p, v, grounded = Physics.stepCharacter(
		{ X = 0, Y = 0, Z = 0 },
		{ X = 0, Y = 0, Z = 0 },
		{ X = 1, Z = 1 },
		0.1,
		true,
		true,
		0,
		tuning
	)
	near(p.X, math.sqrt(0.5) * 0.5)
	near(p.Z, math.sqrt(0.5) * 0.5)
	near(p.Y, 0.7)
	near(v.Y, 14)
	check(not grounded)

	local landedPosition, landedVelocity, landed = Physics.stepCharacter(
		{ X = 0, Y = 0.01, Z = 0 },
		{ X = 0, Y = -20, Z = 0 },
		{ X = 0, Z = 0 },
		0.05,
		false,
		false,
		0,
		tuning
	)
	check(landed and landedPosition.Y == 0 and landedVelocity.Y == 0)
end)

test("circle collision separates equally and leaves distant circles alone", function()
	local a, b, overlap = Physics.resolveCircleCollision({ X = 0, Y = 2, Z = 0 }, 1, { X = 1, Y = 4, Z = 0 }, 1)
	near(overlap, 1)
	near(a.X, -0.5)
	near(b.X, 1.5)
	check(a.Y == 2 and b.Y == 4)
	local _, _, noOverlap = Physics.resolveCircleCollision({ X = 0, Z = 0 }, 1, { X = 3, Z = 0 }, 1)
	check(noOverlap == 0)
end)

test("circle resolves against box faces and corners", function()
	local face, hitFace = Physics.resolveCircleAabb({ X = 1.5, Y = 3, Z = 0.5 }, 1, 0, 0, 1, 1)
	check(hitFace)
	near(face.X, 2)
	check(face.Y == 3)
	local corner, hitCorner = Physics.resolveCircleAabb({ X = 1.5, Z = 1.5 }, 1, 0, 0, 1, 1)
	check(hitCorner)
	near(math.sqrt((corner.X - 1) ^ 2 + (corner.Z - 1) ^ 2), 1)
end)

test("arena bounds preserve vertical position", function()
	local result = Physics.clampToBounds({ X = -5, Y = 8, Z = 12 }, 0, 0, 10, 10, 1)
	check(result.X == 1 and result.Y == 8 and result.Z == 9)
end)
