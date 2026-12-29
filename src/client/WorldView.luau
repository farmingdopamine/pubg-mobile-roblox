-- Client side map, atmosphere, camera, and play-zone presentation.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local WorldView = {}
WorldView.__index = WorldView

local DEFAULT_BOUNDS = Vector2.new(1200, 1200)
local SEA_LEVEL = -7
local GROUND_LEVEL = 0

local function vec2(value, fallback)
	if typeof(value) == "Vector2" then
		return value
	elseif typeof(value) == "Vector3" then
		return Vector2.new(value.X, value.Z)
	elseif type(value) == "table" then
		return Vector2.new(
			tonumber(value.X or value.x or value[1]) or fallback.X,
			tonumber(value.Y or value.y or value[2]) or fallback.Y
		)
	end
	return fallback
end

local function vec3(value, fallback)
	if typeof(value) == "Vector3" then
		return value
	elseif typeof(value) == "Vector2" then
		return Vector3.new(value.X, GROUND_LEVEL, value.Y)
	elseif type(value) == "table" then
		return Vector3.new(
			tonumber(value.X or value.x or value[1]) or fallback.X,
			tonumber(value.Y or value.y or value[2]) or fallback.Y,
			tonumber(value.Z or value.z or value[3]) or fallback.Z
		)
	end
	return fallback
end

local function color(value, fallback)
	if typeof(value) == "Color3" then
		return value
	elseif type(value) == "table" then
		return Color3.fromRGB(value[1] or value.R or 80, value[2] or value.G or 110, value[3] or value.B or 75)
	end
	return fallback
end

local function makePart(parent, name, size, cframe, tint, material, transparency)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = tint
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if transparency then
		part.Transparency = transparency
	end
	part.Parent = parent
	return part
end

local function getBounds(mapData)
	local bounds = mapData and (mapData.Bounds or mapData.Size or mapData.MapSize)
	local parsed = vec2(bounds, DEFAULT_BOUNDS)
	return Vector2.new(math.max(parsed.X, 300), math.max(parsed.Y, 300))
end

local function makeIsland(folder, bounds, mapData)
	local groundColor = color(
		mapData and (mapData.GroundColor or mapData.Colors and mapData.Colors.Ground),
		Color3.fromRGB(82, 111, 70)
	)
	local waterColor = Color3.fromRGB(42, 104, 122)
	local pad = math.max(bounds.X, bounds.Y) * 0.9

	-- A broad water plane and a slightly irregular coastal shelf give the map a readable island silhouette.
	makePart(
		folder,
		"Sea",
		Vector3.new(bounds.X + pad * 2, 8, bounds.Y + pad * 2),
		CFrame.new(0, SEA_LEVEL - 4, 0),
		waterColor,
		Enum.Material.SmoothPlastic
	)
	makePart(
		folder,
		"IslandBase",
		Vector3.new(bounds.X, 14, bounds.Y),
		CFrame.new(0, -3, 0),
		Color3.fromRGB(91, 89, 72),
		Enum.Material.Rock
	)
	makePart(
		folder,
		"Mainland",
		Vector3.new(bounds.X * 0.985, 5, bounds.Y * 0.985),
		CFrame.new(0, -0.5, 0),
		groundColor,
		Enum.Material.Grass
	)

	-- Low color variation breaks up the large play area without putting collision walls between players.
	local seed = math.floor(bounds.X * 7 + bounds.Y * 13)
	local random = Random.new(seed)
	local rows, columns = 6, 6
	local tileX, tileZ = bounds.X / columns, bounds.Y / rows
	for row = 1, rows do
		for column = 1, columns do
			if random:NextNumber() > 0.28 then
				local tint = groundColor:Lerp(Color3.fromRGB(127, 127, 76), random:NextNumber(0.04, 0.18))
				local x = -bounds.X / 2 + tileX * (column - 0.5)
				local z = -bounds.Y / 2 + tileZ * (row - 0.5)
				makePart(
					folder,
					"TerrainPatch",
					Vector3.new(tileX * 0.98, 0.12, tileZ * 0.98),
					CFrame.new(x, 2.08, z),
					tint,
					Enum.Material.Grass,
					0.22
				)
			end
		end
	end

	-- Coastline marker strips are visual only; the arena edge remains open for the shrinking zone.
	for _, sign in ipairs({ -1, 1 }) do
		makePart(
			folder,
			"CoastNorthSouth",
			Vector3.new(5, 0.35, bounds.Y),
			CFrame.new(sign * bounds.X / 2, 2.25, 0),
			Color3.fromRGB(194, 176, 129),
			Enum.Material.Sand,
			0.08
		)
		makePart(
			folder,
			"CoastEastWest",
			Vector3.new(bounds.X, 0.35, 5),
			CFrame.new(0, 2.25, sign * bounds.Y / 2),
			Color3.fromRGB(194, 176, 129),
			Enum.Material.Sand,
			0.08
		)
	end
end

local function addLandmarks(folder, mapData)
	if not mapData then
		return
	end
	local landmarks = mapData.Landmarks or mapData.Buildings or mapData.Regions
	if type(landmarks) ~= "table" then
		return
	end
	for index, item in ipairs(landmarks) do
		if type(item) == "table" then
			local pos = vec3(item.Position or item.Center, Vector3.zero)
			local size = vec3(item.Size, Vector3.new(80, 8, 80))
			local kind = tostring(item.Type or item.Kind or item.Name or "Landmark")
			if kind:lower():find("road") then
				makePart(
					folder,
					item.Name or ("Road_" .. index),
					Vector3.new(math.max(size.X, 12), 0.22, math.max(size.Z, 12)),
					CFrame.new(pos.X, 2.14, pos.Z),
					color(item.Color, Color3.fromRGB(73, 72, 66)),
					Enum.Material.Asphalt
				)
			elseif kind:lower():find("water") or kind:lower():find("river") then
				makePart(
					folder,
					item.Name or ("Water_" .. index),
					Vector3.new(math.max(size.X, 18), 0.3, math.max(size.Z, 18)),
					CFrame.new(pos.X, 2.22, pos.Z),
					Color3.fromRGB(55, 132, 151),
					Enum.Material.SmoothPlastic,
					0.12
				)
			else
				local tint = color(item.Color, Color3.fromRGB(133, 119, 91))
				local block = makePart(
					folder,
					item.Name or ("Area_" .. index),
					size,
					CFrame.new(pos.X, GROUND_LEVEL + size.Y / 2, pos.Z),
					tint,
					Enum.Material.Concrete
				)
				block:SetAttribute("LandmarkType", kind)
			end
		end
	end
end

local function configureLighting()
	Lighting.ClockTime = 15.3
	Lighting.Brightness = 2.2
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.42
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.Ambient = Color3.fromRGB(117, 127, 125)
	Lighting.OutdoorAmbient = Color3.fromRGB(145, 153, 145)
	Lighting.FogColor = Color3.fromRGB(170, 190, 188)
	Lighting.FogStart = 650
	Lighting.FogEnd = 3000

	local function ensure(className, name)
		local existing = Lighting:FindFirstChild(name)
		if existing and existing:IsA(className) then
			return existing
		elseif existing then
			existing:Destroy()
		end
		local instance = Instance.new(className)
		instance.Name = name
		instance.Parent = Lighting
		return instance
	end

	local atmosphere = ensure("Atmosphere", "BattleRoyaleAtmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(199, 218, 211)
	atmosphere.Decay = Color3.fromRGB(104, 130, 132)
	atmosphere.Glare = 0.12
	atmosphere.Haze = 1.35

	local grade = ensure("ColorCorrectionEffect", "BattleRoyaleColorGrade")
	grade.Brightness = 0.015
	grade.Contrast = 0.08
	grade.Saturation = -0.04
	grade.TintColor = Color3.fromRGB(255, 248, 231)

	local bloom = ensure("BloomEffect", "BattleRoyaleBloom")
	bloom.Intensity = 0.12
	bloom.Size = 20
	bloom.Threshold = 1.5
end

function WorldView.new(mapData)
	local self = setmetatable({}, WorldView)
	self.MapData = mapData or {}
	self.Bounds = getBounds(self.MapData)
	self.Folder = Workspace:FindFirstChild("BattleRoyaleWorld")
	if self.Folder then
		self.Folder:Destroy()
	end
	self.Folder = Instance.new("Folder")
	self.Folder.Name = "BattleRoyaleWorld"
	self.Folder.Parent = Workspace
	self.ZoneVisual = nil
	self.ZoneTween = nil
	self.CameraTarget = nil
	self.CameraPosition = nil
	self.CameraHeight = (Config.Camera and Config.Camera.Height) or 36
	self.CameraOffsetZ = (Config.Camera and Config.Camera.OffsetZ) or 26
	self.IsDestroyed = false

	configureLighting()
	makeIsland(self.Folder, self.Bounds, self.MapData)
	addLandmarks(self.Folder, self.MapData)
	self:useCamera()
	return self
end

function WorldView:useCamera()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = (Config.Camera and Config.Camera.FieldOfView) or 55
	local focus = self.CameraTarget and vec3(self.CameraTarget, Vector3.zero) or Vector3.zero
	local height = math.max(self.CameraHeight, 1)
	local position = focus + Vector3.new(0, height, self.CameraOffsetZ)
	camera.CFrame = CFrame.lookAt(position, focus)
	self.CameraPosition = position
end

function WorldView:setCameraTarget(target)
	self.CameraTarget = target
	self:useCamera()
end

function WorldView:update(dt, target)
	if self.IsDestroyed then
		return
	end
	if target ~= nil then
		self.CameraTarget = target
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local focus = self.CameraTarget and vec3(self.CameraTarget, Vector3.zero) or Vector3.zero
	local desired = focus + Vector3.new(0, self.CameraHeight, self.CameraOffsetZ)
	local alpha = 1 - math.exp(-math.max(dt or 0, 0) * 8)
	self.CameraPosition = self.CameraPosition and self.CameraPosition:Lerp(desired, alpha) or desired
	camera.CFrame = CFrame.lookAt(self.CameraPosition, focus)
end

function WorldView:setZone(center, radius, previousRadius)
	if self.IsDestroyed then
		return
	end
	local position = vec3(center, Vector3.zero)
	radius = math.max(tonumber(radius) or 1, 1)
	if not self.ZoneVisual then
		self.ZoneVisual = makePart(
			self.Folder,
			"SafeZoneBoundary",
			Vector3.new(0.22, 0.22, 1),
			CFrame.new(position.X, 3.5, position.Z),
			Color3.fromRGB(76, 190, 255),
			Enum.Material.Neon,
			0.88
		)
		self.ZoneVisual.Shape = Enum.PartType.Cylinder
		self.ZoneVisual.CanCollide = false
		self.ZoneVisual.CastShadow = false
	end
	local diameter = radius * 2
	self.ZoneVisual.Position = Vector3.new(position.X, 3.5, position.Z)
	self.ZoneVisual.Size = Vector3.new(0.22, diameter, diameter)
	self.ZoneVisual.Orientation = Vector3.new(0, 0, 90)
	if previousRadius and previousRadius > radius then
		self.ZoneVisual.Size = Vector3.new(0.22, previousRadius * 2, previousRadius * 2)
		if self.ZoneTween then
			self.ZoneTween:Cancel()
		end
		self.ZoneTween =
			TweenService:Create(self.ZoneVisual, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.22, diameter, diameter),
			})
		self.ZoneTween:Play()
	end
end

function WorldView:destroy()
	if self.IsDestroyed then
		return
	end
	self.IsDestroyed = true
	if self.ZoneTween then
		self.ZoneTween:Cancel()
	end
	if self.Folder then
		self.Folder:Destroy()
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

return WorldView
