-- Cross-platform input adapter for the client composition root.
-- Call Input.new(callbacks) and destroy the returned object when the game closes.
-- onAim receives a screen-space Vector2 for mouse/touch, or a normalized direction
-- Vector2 for a gamepad right stick. onMove is always a normalized Vector2.

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Input = {}
Input.__index = Input

local DEADZONE = 0.16

local function deadzone(value)
	if math.abs(value) < DEADZONE then
		return 0
	end
	return value
end

function Input.new(callbacks)
	local self = setmetatable({}, Input)
	self.callbacks = callbacks or {}
	self.connections = {}
	self.keysDown = {}
	self.gamepadMove = Vector2.zero
	self.gamepadAim = Vector2.zero
	self.touchMove = Vector2.zero
	self.moveTouch = nil
	self.aimTouch = nil
	self.fireHeld = false
	self.destroyed = false

	local function connect(signal, callback)
		table.insert(self.connections, signal:Connect(callback))
	end

	function self._emitMove()
		local x = 0
		local y = 0
		if self.keysDown[Enum.KeyCode.D] or self.keysDown[Enum.KeyCode.Right] then
			x += 1
		end
		if self.keysDown[Enum.KeyCode.A] or self.keysDown[Enum.KeyCode.Left] then
			x -= 1
		end
		if self.keysDown[Enum.KeyCode.S] or self.keysDown[Enum.KeyCode.Down] then
			y += 1
		end
		if self.keysDown[Enum.KeyCode.W] or self.keysDown[Enum.KeyCode.Up] then
			y -= 1
		end
		local keyboard = Vector2.new(x, y)
		local move = self.touchMove.Magnitude > 0 and self.touchMove or self.gamepadMove
		if keyboard.Magnitude > 0 then
			move = keyboard
		end
		if move.Magnitude > 1 then
			move = move.Unit
		end
		if self.callbacks.onMove then
			self.callbacks.onMove(move)
		end
	end

	function self._setFire(held)
		if self.fireHeld == held then
			return
		end
		self.fireHeld = held
		if self.callbacks.onFire then
			self.callbacks.onFire(held)
		end
	end

	function self._emitAim(position)
		if self.callbacks.onAim then
			self.callbacks.onAim(position)
		end
	end

	connect(UserInputService.InputBegan, function(input, processed)
		if self.destroyed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.None and input.UserInputType == Enum.UserInputType.Keyboard then
			return
		end
		if not processed then
			if
				key == Enum.KeyCode.W
				or key == Enum.KeyCode.A
				or key == Enum.KeyCode.S
				or key == Enum.KeyCode.D
				or key == Enum.KeyCode.Up
				or key == Enum.KeyCode.Down
				or key == Enum.KeyCode.Left
				or key == Enum.KeyCode.Right
			then
				self.keysDown[key] = true
				self:_emitMove()
			elseif key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonX then
				if self.callbacks.onReload then
					self.callbacks.onReload()
				end
			elseif key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonB or key == Enum.KeyCode.ButtonA then
				if self.callbacks.onJump then
					self.callbacks.onJump()
				end
			elseif key == Enum.KeyCode.Escape or key == Enum.KeyCode.P or key == Enum.KeyCode.ButtonStart then
				if self.callbacks.onPause then
					self.callbacks.onPause()
				end
			elseif key == Enum.KeyCode.ButtonR2 then
				self:_setFire(true)
			end
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			self:_setFire(true)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			local pos = Vector2.new(input.Position.X, input.Position.Y) - inset
			local camera = workspace.CurrentCamera
			local width = camera and camera.ViewportSize.X or 0
			if pos.X < width * 0.48 and self.moveTouch == nil then
				self.moveTouch = input
				self.touchOrigin = pos
				self.touchMove = Vector2.zero
				self:_emitMove()
			elseif self.aimTouch == nil then
				self.aimTouch = input
				self:_emitAim(pos)
				self:_setFire(true)
			end
		end
	end)

	connect(UserInputService.InputChanged, function(input)
		if self.destroyed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			self:_emitAim(UserInputService:GetMouseLocation())
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local pos = Vector2.new(input.Position.X, input.Position.Y) - GuiService:GetGuiInset()
			if self.moveTouch and input == self.moveTouch then
				local delta = (pos - self.touchOrigin) / 64
				if delta.Magnitude > 1 then
					delta = delta.Unit
				end
				self.touchMove = delta
				self:_emitMove()
			elseif self.aimTouch and input == self.aimTouch then
				self:_emitAim(pos)
			end
		elseif input.UserInputType == Enum.UserInputType.Gamepad1 then
			if input.KeyCode == Enum.KeyCode.Thumbstick1 then
				self.gamepadMove = Vector2.new(deadzone(input.Position.X), -deadzone(input.Position.Y))
				if self.gamepadMove.Magnitude > 1 then
					self.gamepadMove = self.gamepadMove.Unit
				end
				self:_emitMove()
			elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
				self.gamepadAim = Vector2.new(deadzone(input.Position.X), -deadzone(input.Position.Y))
				if self.gamepadAim.Magnitude > 0 and self.callbacks.onAim then
					self.callbacks.onAim(self.gamepadAim)
				end
			end
		end
	end)

	connect(UserInputService.InputEnded, function(input)
		if self.destroyed then
			return
		end
		local key = input.KeyCode
		if self.keysDown[key] then
			self.keysDown[key] = nil
			self:_emitMove()
		end
		if key == Enum.KeyCode.ButtonR2 or input.UserInputType == Enum.UserInputType.MouseButton1 then
			self:_setFire(false)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			if input == self.moveTouch then
				self.moveTouch = nil
				self.touchMove = Vector2.zero
				self:_emitMove()
			elseif input == self.aimTouch then
				self.aimTouch = nil
				self:_setFire(false)
			end
		end
	end)

	connect(UserInputService.WindowFocusReleased, function()
		self.keysDown = {}
		self.touchMove = Vector2.zero
		self:_setFire(false)
		self:_emitMove()
	end)

	return self
end

function Input:Destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
	self.keysDown = {}
	self.touchMove = Vector2.zero
	if self.fireHeld and self.callbacks.onFire then
		self.callbacks.onFire(false)
	end
	self.fireHeld = false
end

return Input
