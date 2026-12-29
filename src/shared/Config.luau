local Config = {
	Physics = {
		Gravity = 32,
		JumpVelocity = 14,
		MoveSpeed = 10,
		PlayerRadius = 0.75,
		MaxDelta = 0.05,
	},
	Camera = { Height = 36, OffsetZ = 26, FieldOfView = 55 },
	Colors = {
		Background = { 24, 28, 48 },
		Ground = { 70, 90, 70 },
		Enemy = { 255, 92, 122 },
		Ally = { 80, 220, 255 },
		Loot = { 255, 209, 92 },
	},
}

return Config
