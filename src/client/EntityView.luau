-- Presents simulation entities with lightweight, reusable Roblox models.
local Config = require(script.Parent.Parent.shared.Config)

local EntityView = {}
EntityView.__index = EntityView

local COLORS = Config.Colors
local DEFAULT_PLAYER_COLOR = Color3.fromRGB(80, 220, 255)
local DEFAULT_RIVAL_COLOR = Color3.fromRGB(255, 92, 122)
local LOOT_COLOR = Color3.fromRGB(255, 209, 92)

local function colorFrom(value, fallback)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "table" then
		local r = value[1] or value.r or value.R or 255
		local g = value[2] or value.g or value.G or 255
		local b = value[3] or value.b or value.B or 255
		return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
	end
	return fallback
end

local function vectorFrom(value, default)
	if typeof(value) == "Vector3" then
		return value
	end
	if typeof(value) == "CFrame" then
		return value.Position
	end
	if type(value) == "table" then
		local nested = value.Position or value.position or value.Position3
		if nested and nested ~= value then
			return vectorFrom(nested, default)
		end
		local x = value.X or value.x or value[1]
		local y = value.Y or value.y or value[2]
		local z = value.Z or value.z or value[3]
		if type(x) == "number" and type(z) == "number" then
			return Vector3.new(x, type(y) == "number" and y or 0, z)
		end
	end
	return default or Vector3.zero
end

local function getPosition(entity)
	return vectorFrom(
		entity.Position or entity.position or entity.Location or entity.location or entity.CFrame or entity.cframe
	)
end

local function getYaw(entity)
	local yaw = entity.Yaw or entity.yaw or entity.Rotation or entity.rotation or 0
	if typeof(yaw) == "Vector3" then
		return math.rad(yaw.Y)
	end
	if typeof(yaw) == "CFrame" then
		local _, angle = yaw:ToOrientation()
		return angle
	end
	if type(yaw) == "table" then
		yaw = yaw.Y or yaw.y or yaw[2] or 0
	end
	if type(yaw) ~= "number" then
		return 0
	end
	-- Simulation angles are usually radians; degree-sized values are accepted too.
	if math.abs(yaw) > math.pi * 2 then
		return math.rad(yaw)
	end
	return yaw
end

local function makePart(parent, name, size, offset, color, material, transparency)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(offset)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

local function makeModel(parent, name)
	local model = Instance.new("Model")
	model.Name = name
	local root = makePart(
		model,
		"Root",
		Vector3.new(0.2, 0.2, 0.2),
		Vector3.zero,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	model.PrimaryPart = root
	model.Parent = parent
	return model
end

local function makeLabel(parent, text, color)
	local anchor = makePart(
		parent,
		"NameAnchor",
		Vector3.new(0.1, 0.1, 0.1),
		Vector3.new(0, 5.1, 0),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Nameplate"
	billboard.Adornee = anchor
	billboard.Size = UDim2.fromOffset(150, 28)
	billboard.StudsOffset = Vector3.zero
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 350
	billboard.Parent = parent
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.35
	label.TextScaled = true
	label.Parent = billboard
	return label
end

local function makeCharacter(parent, name, color, isRival, displayName)
	local model = makeModel(parent, name)
	makePart(model, "Torso", Vector3.new(1.15, 1.35, 0.62), Vector3.new(0, 2.35, 0), color, Enum.Material.Fabric)
	makePart(
		model,
		"Vest",
		Vector3.new(1.2, 0.74, 0.68),
		Vector3.new(0, 2.48, -0.025),
		isRival and Color3.fromRGB(55, 62, 70) or Color3.fromRGB(52, 76, 72),
		Enum.Material.Fabric
	)
	makePart(
		model,
		"Head",
		Vector3.new(0.72, 0.78, 0.72),
		Vector3.new(0, 3.48, 0),
		Color3.fromRGB(220, 183, 151),
		Enum.Material.SmoothPlastic
	)
	makePart(
		model,
		"Helmet",
		Vector3.new(0.82, 0.4, 0.82),
		Vector3.new(0, 3.82, 0),
		Color3.fromRGB(67, 75, 56),
		Enum.Material.Metal
	)
	makePart(model, "LeftArm", Vector3.new(0.38, 1.22, 0.42), Vector3.new(-0.78, 2.38, 0), color, Enum.Material.Fabric)
	makePart(model, "RightArm", Vector3.new(0.38, 1.22, 0.42), Vector3.new(0.78, 2.38, 0), color, Enum.Material.Fabric)
	makePart(
		model,
		"LeftLeg",
		Vector3.new(0.46, 1.05, 0.48),
		Vector3.new(-0.3, 1.15, 0),
		Color3.fromRGB(45, 48, 47),
		Enum.Material.Fabric
	)
	makePart(
		model,
		"RightLeg",
		Vector3.new(0.46, 1.05, 0.48),
		Vector3.new(0.3, 1.15, 0),
		Color3.fromRGB(45, 48, 47),
		Enum.Material.Fabric
	)
	makePart(
		model,
		"Rifle",
		Vector3.new(0.15, 0.17, 1.35),
		Vector3.new(0.16, 2.48, -0.55),
		Color3.fromRGB(38, 35, 31),
		Enum.Material.Metal
	)
	local label = makeLabel(model, displayName, color)
	return { model = model, label = label }
end

local function makeVehicle(parent, name, color)
	local model = makeModel(parent, name)
	makePart(model, "Chassis", Vector3.new(4.4, 1.15, 2.3), Vector3.new(0, 1.05, 0), color, Enum.Material.Metal)
	makePart(
		model,
		"Cabin",
		Vector3.new(2.45, 1.05, 2),
		Vector3.new(-0.2, 2.02, 0),
		Color3.fromRGB(58, 75, 78),
		Enum.Material.Glass,
		0.25
	)
	makePart(model, "Hood", Vector3.new(1.45, 0.45, 2.22), Vector3.new(1.95, 1.7, 0), color, Enum.Material.Metal)
	for _, x in ipairs({ -1.42, 1.42 }) do
		for _, z in ipairs({ -1.08, 1.08 }) do
			makePart(
				model,
				"Wheel",
				Vector3.new(0.82, 0.82, 0.38),
				Vector3.new(x, 0.58, z),
				Color3.fromRGB(24, 25, 24),
				Enum.Material.Rubber
			)
		end
	end
	makePart(
		model,
		"FrontBumper",
		Vector3.new(0.2, 0.24, 2.5),
		Vector3.new(2.34, 0.82, 0),
		Color3.fromRGB(30, 32, 32),
		Enum.Material.Metal
	)
	return model
end

local function makeLoot(parent, name, color)
	local model = makeModel(parent, name)
	makePart(
		model,
		"Crate",
		Vector3.new(1.15, 0.82, 0.9),
		Vector3.new(0, 0.55, 0),
		Color3.fromRGB(112, 78, 43),
		Enum.Material.Wood
	)
	makePart(model, "Lid", Vector3.new(1.2, 0.15, 0.95), Vector3.new(0, 1.02, 0), color, Enum.Material.Metal)
	return model
end

local function asEntities(value)
	if type(value) ~= "table" then
		return {}
	end
	return value
end

local function entityKey(key, entity)
	if type(entity) == "table" then
		return tostring(entity.Id or entity.id or entity.UserId or entity.userId or key)
	end
	return tostring(key)
end

local function alive(entity)
	return not (
		entity.Dead == true
		or entity.dead == true
		or entity.Alive == false
		or entity.alive == false
		or entity.Destroyed == true
		or entity.Available == false
		or entity.available == false
	)
end

local function setPivot(model, position, yaw, yOffset)
	if model and model.Parent then
		model:PivotTo(CFrame.new(position + Vector3.new(0, yOffset or 0, 0)) * CFrame.Angles(0, yaw, 0))
	end
end

function EntityView.new(parent)
	local self = setmetatable({}, EntityView)
	self.parent = (type(parent) == "table" and (parent.Folder or parent.folder)) or parent or workspace
	self.folder = Instance.new("Folder")
	self.folder.Name = "EntityView"
	self.folder.Parent = self.parent
	self.players = {}
	self.rivals = {}
	self.vehicles = {}
	self.loot = {}
	self.effectPool = {}
	self.liveEffects = {}
	self.nextEffectId = 0
	return self
end

function EntityView:_syncCharacters(source, cache, isRival)
	local seen = {}
	for key, entity in pairs(asEntities(source)) do
		if type(entity) == "table" and alive(entity) then
			local id = entityKey(key, entity)
			seen[id] = true
			local entry = cache[id]
			local name = entity.DisplayName
				or entity.displayName
				or entity.Name
				or entity.name
				or (isRival and ("Rival " .. id) or "Player")
			local tint =
				colorFrom(entity.Color or entity.color, isRival and DEFAULT_RIVAL_COLOR or DEFAULT_PLAYER_COLOR)
			if not entry then
				entry =
					makeCharacter(self.folder, (isRival and "Rival_" or "Player_") .. id, tint, isRival, tostring(name))
				cache[id] = entry
			else
				entry.label.Text = tostring(name)
				entry.label.TextColor3 = tint
			end
			setPivot(entry.model, getPosition(entity), getYaw(entity), 0)
			local health = entity.Health or entity.health
			local maxHealth = entity.MaxHealth or entity.maxHealth
			if type(health) == "number" and type(maxHealth) == "number" and maxHealth > 0 then
				entry.label.Text = string.format(
					"%s  %d%%",
					tostring(name),
					math.clamp(math.floor(health / maxHealth * 100 + 0.5), 0, 100)
				)
			end
		end
	end
	for id, entry in pairs(cache) do
		if not seen[id] then
			entry.model:Destroy()
			cache[id] = nil
		end
	end
end

function EntityView:_syncModels(source, cache, kind)
	local seen = {}
	for key, entity in pairs(asEntities(source)) do
		if type(entity) == "table" and alive(entity) then
			local id = entityKey(key, entity)
			seen[id] = true
			local model = cache[id]
			if not model then
				if kind == "vehicle" then
					model = makeVehicle(
						self.folder,
						"Vehicle_" .. id,
						colorFrom(entity.Color or entity.color, Color3.fromRGB(74, 91, 67))
					)
				else
					model = makeLoot(
						self.folder,
						"Loot_" .. id,
						colorFrom(entity.Color or entity.color, colorFrom(COLORS.Loot, LOOT_COLOR))
					)
				end
				cache[id] = model
			end
			setPivot(model, getPosition(entity), getYaw(entity), 0)
		end
	end
	for id, model in pairs(cache) do
		if not seen[id] then
			model:Destroy()
			cache[id] = nil
		end
	end
end

function EntityView:_spawnEffect(effect)
	local part = table.remove(self.effectPool)
	if not part then
		part = Instance.new("Part")
		part.Name = "PooledEffect"
		part.Shape = Enum.PartType.Ball
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Material = Enum.Material.Neon
		part.Parent = self.folder
	end
	local position = getPosition(effect)
	local tint = colorFrom(effect.Color or effect.color, Color3.fromRGB(255, 211, 102))
	local size = effect.Size or effect.size or 0.65
	local duration = effect.Duration or effect.duration or 0.28
	part.Color = tint
	part.Transparency = 0
	part.Size = Vector3.new(size, size, size)
	part.CFrame = CFrame.new(position)
	part.Parent = self.folder
	self.liveEffects[#self.liveEffects + 1] =
		{ part = part, age = 0, duration = math.max(duration, 0.03), originSize = size }
end

function EntityView:_syncEffects(effects, dt)
	for _, effect in pairs(asEntities(effects)) do
		if type(effect) == "table" then
			local token = effect.Id or effect.id or effect
			if self.seenEffectTokens[token] ~= true then
				self.seenEffectTokens[token] = true
				self.seenEffectOrder[#self.seenEffectOrder + 1] = token
				self:_spawnEffect(effect)
			end
		end
	end
	for index = #self.liveEffects, 1, -1 do
		local active = self.liveEffects[index]
		active.age += dt
		local alpha = math.clamp(active.age / active.duration, 0, 1)
		active.part.Transparency = alpha
		local scale = 1 + alpha * 1.6
		active.part.Size = Vector3.new(active.originSize * scale, active.originSize * scale, active.originSize * scale)
		if alpha >= 1 then
			active.part.Parent = nil
			self.effectPool[#self.effectPool + 1] = active.part
			table.remove(self.liveEffects, index)
		end
	end
	if #self.seenEffectOrder > 256 then
		local token = table.remove(self.seenEffectOrder, 1)
		self.seenEffectTokens[token] = nil
	end
end

function EntityView:Update(state, dt)
	if type(state) ~= "table" or not self.folder.Parent then
		return
	end
	dt = type(dt) == "number" and math.clamp(dt, 0, 0.1) or 1 / 60
	self.seenEffectTokens = self.seenEffectTokens or {}
	self.seenEffectOrder = self.seenEffectOrder or {}
	local localPlayer = state.Player or state.player or state.LocalPlayer or state.localPlayer
	local players = state.Players or state.players or {}
	if localPlayer then
		local merged = table.clone(asEntities(players))
		local localPlayerCopy = table.clone(localPlayer)
		localPlayerCopy.Id = localPlayerCopy.Id or localPlayerCopy.id or "LocalPlayer"
		merged.LocalPlayer = localPlayerCopy
		players = merged
	end
	self:_syncCharacters(players, self.players, false)
	self:_syncCharacters(state.Rivals or state.rivals or state.Enemies or state.enemies, self.rivals, true)
	self:_syncModels(state.Vehicles or state.vehicles, self.vehicles, "vehicle")
	self:_syncModels(state.Loot or state.loot or state.Items or state.items, self.loot, "loot")
	self:_syncEffects(state.Effects or state.effects or state.PooledEffects or state.pooledEffects, dt)
end

EntityView.Render = EntityView.Update

function EntityView:Destroy()
	if self.folder then
		self.folder:Destroy()
	end
	table.clear(self.players)
	table.clear(self.rivals)
	table.clear(self.vehicles)
	table.clear(self.loot)
	table.clear(self.liveEffects)
	table.clear(self.effectPool)
end

return EntityView
