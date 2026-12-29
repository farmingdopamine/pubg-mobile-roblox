-- Presentation layer for the battle royale HUD.
-- Call HudView.new(playerGui, onPauseChanged), then Update with the latest game state.
local HudView = {}
HudView.__index = HudView

local COLORS = {
	Panel = Color3.fromRGB(18, 22, 25),
	PanelSoft = Color3.fromRGB(26, 31, 34),
	Text = Color3.fromRGB(244, 245, 238),
	Muted = Color3.fromRGB(177, 183, 179),
	Accent = Color3.fromRGB(231, 205, 73),
	Green = Color3.fromRGB(85, 196, 110),
	Orange = Color3.fromRGB(235, 151, 57),
	Red = Color3.fromRGB(218, 71, 65),
}

local function make(className, properties, parent)
	local instance = Instance.new(className)
	for key, value in pairs(properties) do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

local function corner(parent, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, parent)
end

local function stroke(parent, color, transparency)
	make("UIStroke", {
		Color = color or Color3.fromRGB(255, 255, 255),
		Transparency = transparency or 0.82,
		Thickness = 1,
	}, parent)
end

local function label(parent, name, text, size, position, anchor, font, color)
	return make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Position = position,
		Size = size,
		AnchorPoint = anchor or Vector2.zero,
		Font = font or Enum.Font.GothamMedium,
		Text = text,
		TextColor3 = color or COLORS.Text,
		TextScaled = true,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	}, parent)
end

local function first(...)
	for index = 1, select("#", ...) do
		local value = select(index, ...)
		if value ~= nil then
			return value
		end
	end
	return nil
end

local function formatClock(seconds)
	local value = math.max(0, math.floor(tonumber(seconds) or 0))
	return string.format("%d:%02d", math.floor(value / 60), value % 60)
end

local function makePanel(parent, name, size, position, anchor)
	local panel = make("Frame", {
		Name = name,
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.16,
		BorderSizePixel = 0,
		Position = position,
		Size = size,
		AnchorPoint = anchor or Vector2.zero,
	}, parent)
	corner(panel, 4)
	stroke(panel)
	return panel
end

function HudView.new(playerGui, onPauseChanged)
	local self = setmetatable({}, HudView)
	-- Game.client currently passes the shared Config module to view constructors;
	-- accept that call shape while also allowing an explicit PlayerGui.
	if typeof(playerGui) ~= "Instance" or not playerGui:IsA("PlayerGui") then
		playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	end
	if type(onPauseChanged) ~= "function" then
		onPauseChanged = nil
	end
	self._onPauseChanged = onPauseChanged
	self._paused = false
	self._resultVisible = false

	local gui = make("ScreenGui", {
		Name = "BattleRoyaleHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)
	self.Gui = gui

	-- Compact top status strip: alive count and current safe-zone phase.
	local status =
		makePanel(gui, "MatchStatus", UDim2.fromOffset(300, 46), UDim2.new(0.5, 0, 0, 18), Vector2.new(0.5, 0))
	status.Size = UDim2.new(0, 300, 0, 46)
	make("Frame", {
		Name = "Divider",
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 0.18, 0),
		Size = UDim2.new(0, 1, 0.64, 0),
	}, status)
	label(
		status,
		"AliveIcon",
		"●",
		UDim2.new(0, 20, 0.6, 0),
		UDim2.new(0, 14, 0.2, 0),
		nil,
		Enum.Font.GothamBold,
		COLORS.Green
	)
	self.AliveText = label(
		status,
		"AliveCount",
		"100 ALIVE",
		UDim2.new(0.38, -28, 0.65, 0),
		UDim2.new(0, 38, 0.17, 0),
		nil,
		Enum.Font.GothamBold
	)
	label(
		status,
		"ZoneIcon",
		"◉",
		UDim2.new(0, 22, 0.6, 0),
		UDim2.new(0.54, 7, 0.2, 0),
		nil,
		Enum.Font.GothamBold,
		COLORS.Accent
	)
	self.ZoneText = label(
		status,
		"ZoneStatus",
		"SAFE ZONE",
		UDim2.new(0.42, -28, 0.65, 0),
		UDim2.new(0.54, 34, 0.17, 0),
		nil,
		Enum.Font.GothamBold
	)
	self.ZoneText.TextColor3 = COLORS.Accent

	-- Pause is a real touch friendly button; keyboard/gamepad input can call TogglePause.
	local pause = make("TextButton", {
		Name = "PauseButton",
		AutoButtonColor = true,
		BackgroundColor3 = COLORS.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Position = UDim2.new(1, -18, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(46, 42),
		Font = Enum.Font.GothamBold,
		Text = "Ⅱ",
		TextColor3 = COLORS.Text,
		TextScaled = true,
	}, gui)
	corner(pause, 4)
	stroke(pause)
	pause.Activated:Connect(function()
		self:TogglePause()
	end)
	self.PauseButton = pause

	-- Health and equipped weapon information sit above the bottom safe area.
	local bottom = makePanel(gui, "PlayerStatus", UDim2.new(0, 360, 0, 92), UDim2.new(0, 22, 1, -22), Vector2.new(0, 1))
	self.HealthText =
		label(bottom, "HealthValue", "100", UDim2.new(0, 43, 0, 24), UDim2.new(0, 12, 0, 10), nil, Enum.Font.GothamBold)
	label(
		bottom,
		"HealthLabel",
		"HP",
		UDim2.new(0, 24, 0, 19),
		UDim2.new(0, 57, 0, 13),
		nil,
		Enum.Font.GothamBold,
		COLORS.Muted
	)
	local barBg = make("Frame", {
		Name = "HealthBarBackground",
		BackgroundColor3 = Color3.fromRGB(58, 62, 59),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 12, 0, 42),
		Size = UDim2.new(1, -24, 0, 10),
	}, bottom)
	corner(barBg, 3)
	self.HealthFill = make("Frame", {
		Name = "HealthFill",
		BackgroundColor3 = COLORS.Green,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, barBg)
	corner(self.HealthFill, 3)
	self.HealthHint = label(
		bottom,
		"HealthHint",
		"HEALTH",
		UDim2.new(0, 72, 0, 16),
		UDim2.new(0, 12, 0, 62),
		nil,
		Enum.Font.GothamBold,
		COLORS.Muted
	)
	self.WeaponText = label(
		bottom,
		"WeaponName",
		"UNARMED",
		UDim2.new(0, 134, 0, 20),
		UDim2.new(0, 100, 0, 61),
		nil,
		Enum.Font.GothamBold
	)
	local ammoPanel = make("Frame", {
		Name = "Ammo",
		BackgroundColor3 = COLORS.PanelSoft,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Position = UDim2.new(1, -12, 0, 9),
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(105, 74),
	}, bottom)
	corner(ammoPanel, 4)
	self.AmmoText = label(
		ammoPanel,
		"AmmoCount",
		"0 / 0",
		UDim2.new(1, -12, 0, 37),
		UDim2.new(0, 6, 0, 8),
		nil,
		Enum.Font.GothamBold
	)
	self.AmmoText.TextXAlignment = Enum.TextXAlignment.Center
	self.AmmoCaption = label(
		ammoPanel,
		"AmmoCaption",
		"AMMO",
		UDim2.new(1, -12, 0, 17),
		UDim2.new(0, 6, 0, 47),
		nil,
		Enum.Font.GothamBold,
		COLORS.Muted
	)
	self.AmmoCaption.TextXAlignment = Enum.TextXAlignment.Center

	-- Pause and end-of-match overlays are hidden until needed.
	local overlay = make("Frame", {
		Name = "Overlay",
		BackgroundColor3 = Color3.fromRGB(5, 7, 8),
		BackgroundTransparency = 0.28,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, gui)
	self.Overlay = overlay
	local card =
		makePanel(overlay, "OverlayCard", UDim2.new(0.72, 0, 0, 190), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	self.OverlayTitle = label(
		card,
		"Title",
		"PAUSED",
		UDim2.new(1, -30, 0, 48),
		UDim2.new(0, 15, 0, 28),
		nil,
		Enum.Font.GothamBlack,
		COLORS.Accent
	)
	self.OverlayTitle.TextXAlignment = Enum.TextXAlignment.Center
	self.OverlaySubtitle = label(
		card,
		"Subtitle",
		"MATCH PAUSED",
		UDim2.new(1, -30, 0, 25),
		UDim2.new(0, 15, 0, 82),
		nil,
		Enum.Font.GothamMedium,
		COLORS.Muted
	)
	self.OverlaySubtitle.TextXAlignment = Enum.TextXAlignment.Center
	local resume = make("TextButton", {
		Name = "ResumeButton",
		AutoButtonColor = true,
		BackgroundColor3 = COLORS.Accent,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 1, -22),
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(0.62, 0, 0, 40),
		Font = Enum.Font.GothamBold,
		Text = "RESUME",
		TextColor3 = Color3.fromRGB(28, 30, 27),
		TextScaled = true,
	}, card)
	corner(resume, 3)
	resume.Activated:Connect(function()
		if self._resultVisible then
			return
		end
		self:SetPaused(false)
	end)

	return self
end

function HudView:SetPaused(paused)
	if self._resultVisible then
		return
	end
	self._paused = paused == true
	self.Overlay.Visible = self._paused
	self.OverlayTitle.Text = "PAUSED"
	self.OverlaySubtitle.Text = "MATCH PAUSED"
	self.PauseButton.Text = self._paused and "▶" or "Ⅱ"
	if self._onPauseChanged then
		self._onPauseChanged(self._paused)
	end
end

function HudView:TogglePause()
	self:SetPaused(not self._paused)
end

function HudView:ShowResult(won, placement)
	self._resultVisible = true
	self._paused = false
	self.Overlay.Visible = true
	self.OverlayTitle.Text = won and "WINNER WINNER" or "MATCH OVER"
	self.OverlaySubtitle.Text = won and "CHICKEN DINNER" or ("PLACEMENT  #" .. tostring(placement or "--"))
	self.OverlayTitle.TextColor3 = won and COLORS.Accent or COLORS.Text
	self.PauseButton.Visible = false
	if self._onPauseChanged then
		self._onPauseChanged(false)
	end
end

function HudView:Update(state)
	if not state then
		return
	end
	local player = state.player or state.Player or {}
	local weapon = first(state.weapon, state.Weapon, player.weapon, player.Weapon) or {}
	local health = tonumber(first(player.health, player.Health, state.health, state.Health))
	local maxHealth = tonumber(first(player.maxHealth, player.MaxHealth, state.maxHealth, state.MaxHealth)) or 100
	if health ~= nil then
		local ratio = math.clamp(health / math.max(maxHealth, 1), 0, 1)
		self.HealthText.Text = tostring(math.floor(health + 0.5))
		self.HealthFill.Size = UDim2.new(ratio, 0, 1, 0)
		local healthColor = ratio <= 0.25 and COLORS.Red or (ratio <= 0.55 and COLORS.Orange or COLORS.Green)
		self.HealthFill.BackgroundColor3 = healthColor
		self.HealthText.TextColor3 = ratio <= 0.25 and COLORS.Red or COLORS.Text
	end

	local ammo = first(weapon.ammo, weapon.Ammo, state.ammo, state.Ammo)
	local reserve = first(weapon.reserveAmmo, weapon.ReserveAmmo, weapon.reserve, state.reserveAmmo, state.ReserveAmmo)
	if ammo ~= nil then
		self.AmmoText.Text = string.format("%d / %d", tonumber(ammo) or 0, tonumber(reserve) or 0)
	else
		self.AmmoText.Text = "— / —"
	end
	self.WeaponText.Text = string.upper(tostring(first(weapon.name, weapon.Name, weapon.id, weapon.Id) or "UNARMED"))

	local alive = first(state.aliveCount, state.AliveCount, state.playersAlive, state.PlayersAlive)
	if alive ~= nil then
		self.AliveText.Text = string.format("%d ALIVE", tonumber(alive) or 0)
	end

	local zone = state.zone or state.Zone or {}
	local zoneState =
		string.lower(tostring(first(zone.status, zone.phase, zone.State, state.zoneStatus, state.zonePhase) or "safe"))
	local zoneTimer = first(zone.timeRemaining, zone.TimeRemaining, zone.timer, zone.Timer, state.zoneTimeRemaining)
	local zoneName = zoneState:find("shrink", 1, true) and "ZONE SHRINKING"
		or (zoneState:find("wait", 1, true) and "NEXT ZONE")
		or (zoneState:find("danger", 1, true) and "OUTSIDE ZONE")
		or "SAFE ZONE"
	if zoneTimer ~= nil then
		zoneName ..= "  " .. formatClock(zoneTimer)
	end
	self.ZoneText.Text = zoneName
	self.ZoneText.TextColor3 = zoneName:find("OUTSIDE", 1, true) and COLORS.Red
		or (zoneName:find("SHRINKING", 1, true) and COLORS.Orange or COLORS.Accent)

	local result = state.result or state.Result
	if result and not self._resultVisible then
		local won = first(result.won, result.Won, result.victory, result.Victory, state.won, state.Won) == true
		self:ShowResult(won, first(result.placement, result.Placement, state.placement, state.Placement))
	elseif state.paused ~= nil and state.paused ~= self._paused and not self._resultVisible then
		self:SetPaused(state.paused)
	end
end

function HudView:Destroy()
	self.Gui:Destroy()
end

return HudView
