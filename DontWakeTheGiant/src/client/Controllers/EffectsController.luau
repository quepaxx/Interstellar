--!nonstrict
-- Client-side juice: camera shake, floating text, particles, knockback, banners.
-- Every temporary object is cleaned up with Debris; nothing persistent is created.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LootConfig = require(ReplicatedStorage.Shared.Config.LootConfig)
local Format = require(ReplicatedStorage.Shared.Utilities.Format)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Parent.UI.Theme)

local C = Theme.Colors
local player = Players.LocalPlayer

local EffectsController = {}
EffectsController.Overlays = nil :: any
EffectsController.Audio = nil :: any
EffectsController.Hud = nil :: any
EffectsController.OnEvent = nil :: ((string, any) -> ())?

local shakeStrength = 0
local shakeEnabled = true

function EffectsController.Shake(strength: number)
	if not shakeEnabled then
		return
	end
	shakeStrength = math.max(shakeStrength, strength)
end

local function myRoot(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function shakeFrom(position: Vector3, radius: number, strength: number)
	local root = myRoot()
	if not root then
		return
	end
	local d = (root.Position - position).Magnitude
	if d < radius * 3 then
		EffectsController.Shake(strength * math.clamp(1 - d / (radius * 3), 0.2, 1))
	end
end

-- Floating 3D text that rises and fades.
function EffectsController.FloatText(position: Vector3, text: string, color: Color3, size: number?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	anchor.Parent = workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, size or 50)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 200
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.Font
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = bb
	TweenService:Create(anchor, TweenInfo.new(1.3, Enum.EasingStyle.Quad), { Position = position + Vector3.new(0, 6, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.4)
end

-- One-shot particle burst at a position.
function EffectsController.Burst(position: Vector3, color: Color3, count: number, speed: number?, size: number?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	anchor.Parent = workspace
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0.4
	pe.Size = NumberSequence.new(size or 0.6, 0)
	pe.Lifetime = NumberRange.new(0.5, 1.1)
	pe.Speed = NumberRange.new((speed or 10) * 0.5, speed or 10)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, -20, 0)
	pe.Rate = 0
	pe.Parent = att
	pe:Emit(count)
	Debris:AddItem(anchor, 1.5)
end

local function confetti(position: Vector3, count: number)
	for _, col in { C.Gold, C.Teal, C.Purple, C.Red, C.Green } do
		EffectsController.Burst(position, col, math.floor(count / 5), 24, 0.5)
	end
end

local function dustRing(position: Vector3, radius: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = Color3.fromRGB(235, 220, 200)
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.5, 2, 2)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.5, radius * 2.4, radius * 2.4), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.6)
	EffectsController.Burst(position + Vector3.new(0, 1, 0), Color3.fromRGB(230, 215, 190), 30, 18, 1.4)
end

local function characterOf(userId: number): Model?
	local p = Players:GetPlayerByUserId(userId)
	return p and p.Character
end

local handlers: { [string]: (any) -> () } = {
	LootPickup = function(d)
		local col = Theme.Rarity[d.Rarity] or C.Text
		EffectsController.FloatText(d.Position, string.format("+%d %s", d.Value, d.Name), col)
		EffectsController.Burst(d.Position, col, 14, 8)
		local order = LootConfig.Rarities[d.Rarity] and LootConfig.Rarities[d.Rarity].Order or 1
		EffectsController.Audio.Play(order >= 4 and "RareLoot" or "LootPickup")
		if order >= 4 then
			EffectsController.Overlays.Banner(string.upper(d.Rarity) .. " LOOT!", col, 1.6)
		end
	end,
	Extract = function(d)
		local root = myRoot()
		if root then
			confetti(root.Position + Vector3.new(0, 3, 0), 60)
		end
		EffectsController.Overlays.Banner("+" .. Format.Number(d.Value) .. " SECURED!", C.Green, 2)
		EffectsController.Audio.Play("Extract")
	end,
	Coins = function(d)
		EffectsController.Overlays.Banner("+" .. Format.Number(d.Amount) .. " coins", C.Gold, 1.6)
		EffectsController.Audio.Play("Coins")
	end,
	LevelUp = function(d)
		EffectsController.Overlays.Banner("LEVEL UP!  Lv " .. tostring(d.Level), C.Teal, 2.5)
		local root = myRoot()
		if root then
			confetti(root.Position, 50)
		end
		EffectsController.Audio.Play("LevelUp")
	end,
	Stomp = function(d)
		dustRing(d.Position, d.Radius)
		shakeFrom(d.Position, d.Radius, 1.2)
		EffectsController.Audio.Play("Stomp", d.Position)
	end,
	SwipeWarn = function(d)
		local wedge = Instance.new("Part")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.Material = Enum.Material.Neon
		wedge.Color = C.Red
		wedge.Transparency = 0.6
		local look = Vector3.new(d.Look.X, 0, d.Look.Z).Unit
		wedge.Size = Vector3.new(d.Range * 1.4, 0.3, d.Range)
		wedge.CFrame = CFrame.lookAt(d.Position, d.Position + look) * CFrame.new(0, -9.6, -d.Range / 2)
		wedge.Parent = workspace
		Debris:AddItem(wedge, 0.8)
	end,
	Roar = function(d)
		shakeFrom(d.Position, d.Radius, 1)
		EffectsController.Overlays.Banner("ROOOAAAR!", C.Red, 1.5)
		EffectsController.Audio.Play("Roar", d.Position)
	end,
	Knockback = function(d)
		local root = myRoot()
		if root then
			root.AssemblyLinearVelocity = d.Velocity
		end
	end,
	Hit = function(d)
		EffectsController.Shake(0.8)
		local root = myRoot()
		if root then
			EffectsController.FloatText(root.Position + Vector3.new(0, 3, 0), "-" .. tostring(d.Damage), C.Red)
			EffectsController.Burst(root.Position, Color3.fromRGB(255, 240, 120), 12, 12)
		end
	end,
	MonsterWake = function()
		EffectsController.Shake(1.4)
		EffectsController.Overlays.Banner("THE GIANT IS AWAKE! RUN!", C.Red, 3)
		EffectsController.Audio.Play("MonsterWake")
	end,
	Warning = function(d)
		EffectsController.Overlays.Toast(d.Text, "warn")
		EffectsController.Audio.Play("Warning")
	end,
	Rumble = function(d)
		EffectsController.Shake(d.Strength or 0.4)
	end,
	Sneeze = function(d)
		shakeFrom(d.Position, 40, 0.9)
		EffectsController.FloatText(d.Position + Vector3.new(0, 10, 0), "AH-CHOO!", C.Gold, 80)
		EffectsController.Burst(d.Position, Color3.fromRGB(200, 255, 220), 40, 25, 1)
		EffectsController.Audio.Play("Sneeze", d.Position)
	end,
	AlarmStart = function(d)
		EffectsController.Audio.SetLoop("AlarmRing", true)
		EffectsController.FloatText(d.Position + Vector3.new(0, 6, 0), "RIIIING!", C.Red, 70)
	end,
	AlarmStop = function()
		EffectsController.Audio.SetLoop("AlarmRing", false)
	end,
	Squeak = function(d)
		EffectsController.FloatText(d.Position + Vector3.new(0, 3, 0), "SQUEAK!", Color3.fromRGB(255, 140, 180))
		EffectsController.Audio.Play("Squeak", d.Position)
	end,
	Slip = function(d)
		EffectsController.FloatText(d.Position + Vector3.new(0, 3, 0), "WHOOPS!", C.Gold)
		EffectsController.Audio.Play("Slip", d.Position)
		local char = characterOf(d.UserId)
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			for i = 1, 3 do
				EffectsController.Burst(root.Position + Vector3.new(0, 3 + i * 0.2, 0), C.Gold, 3, 3, 0.4)
			end
		end
	end,
	Poof = function(d)
		EffectsController.Burst(d.Position, C.Purple, 30, 12, 1)
		EffectsController.FloatText(d.Position + Vector3.new(0, 2, 0), "FAKE!", C.Purple)
		EffectsController.Audio.Play("Poof", d.Position)
	end,
	NoisyObject = function(d)
		EffectsController.FloatText(d.Position + Vector3.new(0, 2, 0), "CREAK!", C.Orange, 40)
	end,
	Victory = function(d)
		local char = characterOf(d.UserId)
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			if d.Effect == "Victory_Fireworks" then
				for i = 1, 4 do
					task.delay(i * 0.3, function()
						confetti(root.Position + Vector3.new(math.random(-6, 6), 10, math.random(-6, 6)), 60)
					end)
				end
			elseif d.Effect == "Victory_Confetti" then
				confetti(root.Position + Vector3.new(0, 4, 0), 100)
			else
				EffectsController.Burst(root.Position + Vector3.new(0, 4, 0), C.Gold, 30, 14)
			end
		end
	end,
	Celebration = function(d)
		EffectsController.Overlays.Banner(tostring(d.Name) .. "'s PARTY!", C.Gold, 3)
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				confetti(root.Position + Vector3.new(0, 6, 0), 60)
			end
		end
	end,
	Celebrate = function(d)
		EffectsController.Overlays.Banner(d.Text or "WOO!", C.Gold, 2.5)
	end,
	Hidden = function(d)
		EffectsController.Overlays.ShowHidden(d.Spot or "Hiding spot", d.Max)
	end,
}

function EffectsController.Start()
	ClientState.Remote("Effect").OnClientEvent:Connect(function(name, data)
		local h = handlers[name]
		if h then
			local ok, err = pcall(h, data or {})
			if not ok then
				warn("[DWTG] effect error", name, err)
			end
		end
		if EffectsController.OnEvent then
			EffectsController.OnEvent(name, data)
		end
	end)
	ClientState.ProfileChanged:Connect(function(prof)
		if prof.Settings then
			shakeEnabled = prof.Settings.CameraShake ~= false
		end
	end)
	-- Camera shake applied after the default camera update.
	RunService:BindToRenderStep("DWTG_Shake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if shakeStrength > 0.01 then
			local cam = workspace.CurrentCamera
			local s = shakeStrength
			local t = os.clock() * 40
			cam.CFrame = cam.CFrame * CFrame.Angles(math.noise(t, 0) * 0.04 * s, math.noise(0, t) * 0.04 * s, 0)
			shakeStrength = math.max(0, shakeStrength - dt * 2.2)
		end
	end)
end

return EffectsController
