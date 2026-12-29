-- Audio routing for original or user-provided Roblox audio assets.
-- Supply your own approved SoundIds in options.cues / options.musicId; the module
-- intentionally ships without third-party game recordings or signature music.

local SoundService = game:GetService("SoundService")

local Audio = {}
Audio.__index = Audio

local DEFAULT_VOLUME = 0.65

function Audio.new(options)
	options = options or {}
	local self = setmetatable({}, Audio)
	self.root = Instance.new("Folder")
	self.root.Name = "ClientAudio"
	self.root.Parent = options.parent or SoundService
	self.cues = options.cues or {}
	self.musicId = options.musicId
	self.volume = math.clamp(options.volume or DEFAULT_VOLUME, 0, 1)
	self.music = nil
	self.destroyed = false
	return self
end

local function normalizeAssetId(value)
	if typeof(value) == "number" then
		return "rbxassetid://" .. tostring(value)
	end
	if typeof(value) == "string" and value ~= "" then
		if string.match(value, "^rbxassetid://") then
			return value
		end
		if string.match(value, "^%d+$") then
			return "rbxassetid://" .. value
		end
		return value
	end
	return nil
end

function Audio:PlayCue(name, settings)
	if self.destroyed then
		return nil
	end
	local asset = normalizeAssetId(self.cues[name])
	if not asset then
		return nil
	end
	settings = settings or {}
	local sound = Instance.new("Sound")
	sound.Name = "Cue_" .. tostring(name)
	sound.SoundId = asset
	sound.Volume = math.clamp(settings.volume or self.volume, 0, 1)
	sound.PlaybackSpeed = math.clamp(settings.playbackSpeed or 1, 0.5, 2)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Parent = settings.parent or self.root
	if settings.position then
		local emitter = Instance.new("Attachment")
		emitter.Name = "AudioEmitter"
		emitter.WorldPosition = settings.position
		emitter.Parent = workspace.Terrain
		sound.Parent = emitter
		sound.Ended:Once(function()
			emitter:Destroy()
		end)
	else
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
	sound:Play()
	return sound
end

function Audio:PlayMusic(assetId, settings)
	if self.destroyed then
		return nil
	end
	assetId = normalizeAssetId(assetId or self.musicId)
	if not assetId then
		return nil
	end
	self:StopMusic()
	settings = settings or {}
	local sound = Instance.new("Sound")
	sound.Name = "ClientMusic"
	sound.SoundId = assetId
	sound.Looped = settings.looped ~= false
	sound.Volume = math.clamp(settings.volume or self.volume, 0, 1)
	sound.Parent = self.root
	self.music = sound
	sound:Play()
	return sound
end

function Audio:StopMusic(fadeSeconds)
	local sound = self.music
	if not sound then
		return
	end
	self.music = nil
	if fadeSeconds and fadeSeconds > 0 then
		local TweenService = game:GetService("TweenService")
		local tween = TweenService:Create(sound, TweenInfo.new(fadeSeconds), { Volume = 0 })
		tween:Play()
		tween.Completed:Once(function()
			sound:Destroy()
		end)
	else
		sound:Stop()
		sound:Destroy()
	end
end

function Audio:SetVolume(volume)
	self.volume = math.clamp(volume, 0, 1)
	if self.music then
		self.music.Volume = self.volume
	end
end

function Audio:Destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	self.music = nil
	self.root:Destroy()
end

return Audio
