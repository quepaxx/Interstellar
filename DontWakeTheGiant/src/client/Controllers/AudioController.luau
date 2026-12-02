--!nonstrict
-- Plays sounds from AudioConfig (ids left empty are skipped -> silent placeholders).
-- Separate Music / SFX volume from saved settings. 3D sounds use parts/attachments.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local Constants = require(ReplicatedStorage.Shared.Constants)
local ClientState = require(script.Parent.Parent.ClientState)

local AudioController = {}

local volumes = { Music = 0.5, SFX = 0.8 }
local groups: { [string]: SoundGroup } = {}
local music: Sound? = nil
local musicKey: string? = nil
local loops: { [string]: Sound } = {}

local function group(name: string): SoundGroup
	local g = groups[name]
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = "DWTG_" .. name
		g.Volume = volumes[name] or 1
		g.Parent = SoundService
		groups[name] = g
	end
	return g
end

local function make(key: string, parent: Instance?): Sound?
	local def = (AudioConfig.Sounds :: any)[key]
	if not def or def.Id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume or 1
	s.Looped = def.Looped == true
	s.SoundGroup = group(def.Group or "SFX")
	s.RollOffMaxDistance = 250
	s.Parent = parent or SoundService
	return s
end

function AudioController.Play(key: string, at: any)
	local parent: Instance? = nil
	local temp: Part? = nil
	if typeof(at) == "Vector3" then
		temp = Instance.new("Part")
		local t = temp :: Part
		t.Anchored = true
		t.CanCollide = false
		t.CanQuery = false
		t.Transparency = 1
		t.Size = Vector3.one
		t.Position = at
		t.Parent = workspace
		parent = t
	elseif typeof(at) == "Instance" then
		parent = at
	end
	local s = make(key, parent)
	if not s then
		if temp then
			temp:Destroy()
		end
		return
	end
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
		if temp then
			temp:Destroy()
		end
	end)
end

function AudioController.SetLoop(key: string, on: boolean, parent: Instance?)
	local s = loops[key]
	if s and not s.Parent then
		loops[key] = nil
		s = nil
	end
	if on and not s then
		local made = make(key, parent)
		if made then
			loops[key] = made
			made:Play()
		end
	elseif not on and s then
		s:Destroy()
		loops[key] = nil
	end
end

function AudioController.SetMusic(key: string?)
	if key == musicKey then
		return
	end
	musicKey = key
	if music then
		music:Destroy()
		music = nil
	end
	if key then
		music = make(key, SoundService)
		if music then
			music:Play()
		end
	end
end

function AudioController.ApplySettings(settings: any)
	volumes.Music = settings.MusicVolume or volumes.Music
	volumes.SFX = settings.SfxVolume or volumes.SFX
	group("Music").Volume = volumes.Music
	group("SFX").Volume = volumes.SFX
end

function AudioController.Start()
	ClientState.ProfileChanged:Connect(function(prof)
		if prof.Settings then
			AudioController.ApplySettings(prof.Settings)
		end
	end)
	-- Music + snoring follow the round/monster state.
	local function update()
		local st = ClientState.RoundState()
		local ms = ClientState.GameState:GetAttribute("MonsterState")
		if ClientState.IsActiveRound() then
			AudioController.SetMusic((ms == "Awake" or ms == "WakingUp" or ms == "Searching" or st == "FinalEscape") and "ChaseMusic" or "BedroomAmbience")
		else
			AudioController.SetMusic("LobbyMusic")
		end
		local monster = CollectionService:GetTagged(Constants.Tags.Monster)[1]
		local head = monster and monster:FindFirstChild("Head")
		local sleeping = ms == "Sleeping" or ms == "Suspicious" or ms == "Disturbed"
		AudioController.SetLoop("Snore", sleeping and head ~= nil and ClientState.IsActiveRound(), head)
	end
	ClientState.GameState:GetAttributeChangedSignal("RoundState"):Connect(update)
	ClientState.GameState:GetAttributeChangedSignal("MonsterState"):Connect(update)
	update()
end

return AudioController
